// Owner-only rollout utility. Never prints database credentials.
const fs = require('node:fs');
const path = require('node:path');
const { promisify } = require('node:util');
const execFile = promisify(require('node:child_process').execFile);
const { Client } = require('pg');
const dotenv = require('dotenv');
const root = path.resolve(__dirname, '../..');
const backend = path.join(root, 'backend');
const directory = path.join(root, '.db-backups');
const receiptPath = path.join(directory, 'integrity-rollout.json');
const config = (file) => dotenv.parse(fs.readFileSync(path.join(backend, file), 'utf8'));
const hosted = config('.env');
function connection(env, database = env.DB_NAME) {
  return { host: env.DB_HOST, port: Number(env.DB_PORT), user: env.DB_USER,
    password: env.DB_PASSWORD, database, connectionTimeoutMillis: 15000,
    ssl: env.DB_SSL_MODE === 'verify-full' ? { rejectUnauthorized: true,
      ...(env.DB_SSL_CA_FILE ? { ca: fs.readFileSync(env.DB_SSL_CA_FILE, 'utf8') } : {}) } : false };
}
async function client(env, database) {
  const db = new Client(connection(env, database));
  await db.connect();
  return db;
}
async function counts(db) {
  return (await db.query(`SELECT (SELECT count(*) FROM student) AS students,
    (SELECT count(*) FROM lecture_session) AS sessions,
    (SELECT count(*) FROM attendance) AS attendance,
    (SELECT count(*) FROM marks) AS marks`)).rows[0];
}
async function inspect(db) {
  await db.query('BEGIN READ ONLY');
  await db.query("SET LOCAL statement_timeout='120s'");
  console.log('Record counts:', JSON.stringify(await counts(db)));
  console.log('Existing session exceptions:', JSON.stringify((await db.query(`
    SELECT count(*) FILTER (WHERE ls.session_date NOT BETWEEN t.start_date AND t.end_date) AS outside_term,
      count(*) FILTER (WHERE extract(isodow FROM ls.session_date)<>ts.day_of_week) AS wrong_weekday,
      count(*) FILTER (WHERE ls.is_locked) AS locked_sessions
    FROM lecture_session ls JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
    JOIN academic_term t ON t.id=ts.term_id`)).rows[0]));
  console.log('Migration installed:', !!(await db.query("SELECT to_regclass('public.student_roster_history') AS installed")).rows[0].installed);
  await db.query('ROLLBACK');
}
function postgresTool(name) {
  const windowsPath = `C:/Program Files/PostgreSQL/18/bin/${name}.exe`;
  return process.platform === 'win32' && fs.existsSync(windowsPath) ? windowsPath : name;
}
async function prepare() {
  fs.mkdirSync(directory, { recursive: true });
  if (fs.existsSync(receiptPath)) throw new Error('An existing rollout receipt is present; reuse it rather than overwrite its backup.');
  const stamp = new Date().toISOString().replace(/[^0-9]/g, '');
  const dump = path.join(directory, `before-integrity-${stamp}.backup`);
  const clone = `acadtrack_integrity_${stamp}`;
  const remote = await client(hosted);
  let before;
  try { await inspect(remote); before = await counts(remote); } finally { await remote.end(); }
  console.log('Backing up hosted public schema and data...');
  await execFile(postgresTool('pg_dump'), ['--format=custom', '--schema=public', '--no-owner', '--no-privileges', '--file', dump], {
    windowsHide: true, maxBuffer: 4 * 1024 * 1024,
    env: { ...process.env, PGHOST: hosted.DB_HOST, PGPORT: hosted.DB_PORT, PGUSER: hosted.DB_USER,
      PGDATABASE: hosted.DB_NAME, PGPASSWORD: hosted.DB_PASSWORD, PGSSLMODE: 'verify-full', PGSSLROOTCERT: hosted.DB_SSL_CA_FILE },
  });
  const local = config('.env.local-backup');
  if (!['localhost', '127.0.0.1', '::1'].includes(local.DB_HOST)) throw new Error('Validation clone must use a local server.');
  const admin = await client(local);
  try { await admin.query(`CREATE DATABASE "${clone}"`); } finally { await admin.end(); }
  fs.writeFileSync(receiptPath, JSON.stringify({ dump, clone, before, prepared: false }, null, 2));
  console.log('Restoring backup into isolated local database:', clone);
  await execFile(postgresTool('pg_restore'), ['--exit-on-error', '--no-owner', '--no-privileges', '--dbname', clone, dump], {
    windowsHide: true, maxBuffer: 4 * 1024 * 1024,
    env: { ...process.env, PGHOST: local.DB_HOST, PGPORT: local.DB_PORT, PGUSER: local.DB_USER,
      PGPASSWORD: local.DB_PASSWORD, PGSSLMODE: 'disable' },
  });
  const db = await client(local, clone);
  try {
    const restored = await counts(db);
    if (JSON.stringify(restored) !== JSON.stringify(before)) throw new Error('Backup counts differ; hosted writes may have occurred.');
    fs.writeFileSync(receiptPath, JSON.stringify({ dump, clone, before, prepared: true }, null, 2));
    console.log('Backup restored and record counts verified.');
  } finally { await db.end(); }
}
async function migrate(target) {
  const receipt = JSON.parse(fs.readFileSync(receiptPath, 'utf8'));
  if (!receipt.prepared) throw new Error('Backup restore must succeed first.');
  if (target === 'hosted' && !receipt.validated) throw new Error('Validate migration and regression tests on the clone first.');
  const db = await client(target === 'hosted' ? hosted : config('.env.local-backup'), target === 'hosted' ? undefined : receipt.clone);
  try {
    const before = await counts(db);
    const sql = fs.readFileSync(path.join(root, 'db/migrations/003_academic_integrity.sql'), 'utf8');
    // Keep the migration uncommitted until its preservation checks pass.
    const body = sql.replace(/^BEGIN;\s*/, '').replace(/COMMIT;\s*$/, '');
    await db.query('BEGIN');
    await db.query("SET LOCAL lock_timeout='10s'");
    await db.query("SET LOCAL statement_timeout='180s'");
    // Prevent writes to the academic model during the transactional rollout.
    await db.query(`LOCK TABLE college,department,program,batch,section,lab_group,academic_term,
      settings,app_user,student,faculty,subject,subject_assignment,elective_enrollment,
      timetable_slot,lecture_session,attendance,marks IN SHARE ROW EXCLUSIVE MODE`);
    await db.query(body);
    if (JSON.stringify(await counts(db)) !== JSON.stringify(before)) throw new Error('Migration changed existing record counts.');
    await db.query('COMMIT');
    console.log(`Migration applied to ${target}; existing record counts preserved.`);
  } catch (error) { await db.query('ROLLBACK'); throw error; }
  finally { await db.end(); }
}
async function main() {
  switch (process.argv[2]) {
    case 'inspect': { const db = await client(hosted); try { await inspect(db); } finally { await db.end(); } break; }
    case 'prepare': await prepare(); break;
    case 'migrate-clone': await migrate('clone'); break;
    case 'apply': await migrate('hosted'); break;
    default: throw new Error('Use inspect, prepare, migrate-clone, or apply.');
  }
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
