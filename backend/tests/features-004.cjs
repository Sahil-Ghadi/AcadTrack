const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { Client } = require('pg');
const dotenv = require('dotenv');

const backend = path.resolve(__dirname, '..');
const root = path.resolve(backend, '..');
const receipt = JSON.parse(fs.readFileSync(path.join(root, '.db-backups/integrity-rollout.json'), 'utf8'));
const local = dotenv.parse(fs.readFileSync(path.join(backend, '.env.local-backup')));

if (!receipt.clone?.startsWith('acadtrack_integrity_') || !['localhost', '127.0.0.1', '::1'].includes(local.DB_HOST)) {
  throw new Error('Test must only run against the isolated local clone.');
}

Object.assign(process.env, local, { DB_NAME: receipt.clone, DB_SSL_MODE: 'disable' });
const pool = require('../dist/config/db.js').default;
const institutionService = require('../dist/services/institution.service.js');

const db = new Client({
  host: local.DB_HOST,
  port: Number(local.DB_PORT),
  user: local.DB_USER,
  password: local.DB_PASSWORD,
  database: receipt.clone,
});

async function main() {
  await db.connect();

  // 1. Apply migration 004 to the isolated clone
  const sql = fs.readFileSync(path.join(root, 'db/migrations/004_audit_progression_simulator.sql'), 'utf8');
  await db.query(sql);
  console.log('PASS: Migration 004 applied to isolated clone');

  // Verify backfill populated student_term_membership
  const stmCount = (await db.query('SELECT COUNT(*)::int AS cnt FROM student_term_membership')).rows[0].cnt;
  assert.ok(stmCount > 0, 'Expected student_term_membership backfill > 0');
  console.log(`PASS: student_term_membership backfilled (${stmCount} rows)`);

  // Find a college, admin user, two sections in the same batch/college, and an even term
  const admin = (await db.query("SELECT id, college_id FROM app_user WHERE role = 'college_admin' LIMIT 1")).rows[0];
  assert.ok(admin, 'Expected a college_admin user');

  // Test Feature 1: Time-Travel Audit Log on settings change (and restore original threshold)
  const origSettings = await institutionService.getSettings(admin.college_id);
  const origThreshold = Number(origSettings.attendance_threshold);
  const testThreshold = origThreshold === 75 ? 80 : 75;

  await institutionService.upsertSettings(admin.college_id, { attendance_threshold: testThreshold }, admin.id);
  const logsAfterUpdate = await institutionService.listAuditLogs(admin.college_id, {
    tableName: 'settings',
    actorUserId: admin.id,
    limit: 5,
  });
  assert.ok(logsAfterUpdate.length >= 1, 'Expected audit_log entry for settings update');
  assert.equal(Number(logsAfterUpdate[0].new_data.attendance_threshold), testThreshold);
  assert.equal(Number(logsAfterUpdate[0].old_data.attendance_threshold), origThreshold);
  assert.equal(logsAfterUpdate[0].actor_email !== null, true);

  // Restore original threshold
  await institutionService.upsertSettings(admin.college_id, { attendance_threshold: origThreshold }, admin.id);
  console.log('PASS: Time-Travel Audit Log captured settings old/new JSONB and actor_user_id');

  // Test Feature 3: Academic Threshold What-If Simulator (does NOT mutate settings)
  const sim = await institutionService.simulateAttendanceThreshold(admin.college_id, 85);
  assert.equal(sim.proposed_threshold, 85);
  assert.ok(sim.departments.length > 0, 'Expected department breakdown in threshold simulation');
  assert.ok(Array.isArray(sim.affected_students), 'Expected affected_students array');
  const settingsAfterSim = await institutionService.getSettings(admin.college_id);
  assert.equal(Number(settingsAfterSim.attendance_threshold), origThreshold, 'Simulator must not mutate settings');
  console.log(`PASS: Threshold What-If Simulator (${sim.departments.length} depts, ${sim.affected_count} affected rows)`);

  // Test Feature 2: Student Progression Preview + Atomic Apply (inside a rolled-back test or dedicated fixture)
  // Pick a section with students and another section in the same college, plus a non-current term
  const secPair = (await db.query(`
    SELECT s1.id AS from_sec, s2.id AS to_sec
    FROM section s1
    JOIN section s2 ON s1.batch_id = s2.batch_id AND s1.id <> s2.id
    WHERE EXISTS (SELECT 1 FROM student st WHERE st.section_id = s1.id)
    LIMIT 1
  `)).rows[0];
  const targetTerm = (await db.query(`
    SELECT id FROM academic_term WHERE college_id = $1 AND is_current = false ORDER BY id DESC LIMIT 1
  `, [admin.college_id])).rows[0];

  assert.ok(secPair && targetTerm, 'Expected two sections in same batch and a target term');

  const preview = await institutionService.previewStudentProgression(
    admin.college_id,
    secPair.from_sec,
    secPair.to_sec,
    targetTerm.id,
  );
  assert.ok(preview.total_students > 0, 'Expected students in source section for progression preview');
  console.log(`PASS: Student Progression Preview (${preview.total_students} students)`);

  const applied = await institutionService.applyStudentProgression(
    admin.college_id,
    secPair.from_sec,
    secPair.to_sec,
    targetTerm.id,
    admin.id,
  );
  assert.equal(Number(applied.moved_count), preview.total_students);
  assert.ok(applied.txid, 'Expected txid from atomic progression');

  const progLogs = await institutionService.listAuditLogs(admin.college_id, {
    txid: Number(applied.txid),
    tableName: 'student',
    limit: 500,
  });
  assert.equal(progLogs.length, preview.total_students, 'Expected one audit_log row per moved student under same txid');
  console.log(`PASS: Student Progression Applied atomically (${applied.moved_count} moved, txid=${applied.txid})`);
}

main()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    await db.end();
    await pool.end();
  });
