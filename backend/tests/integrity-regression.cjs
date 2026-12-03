// Runs only against the isolated local clone produced by integrity-rollout.cjs.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { Client } = require('pg');
const backend = path.resolve(__dirname, '..');
const receiptPath = path.join(backend, '../.db-backups/integrity-rollout.json');
const receipt = JSON.parse(fs.readFileSync(receiptPath, 'utf8'));
const config = require('dotenv').parse(fs.readFileSync(path.join(backend, '.env.local-backup')));
if (!receipt.clone?.startsWith('acadtrack_integrity_') || !['localhost','127.0.0.1','::1'].includes(config.DB_HOST)) {
  throw new Error('Regression fixtures may only be written to an isolated local clone.');
}
Object.assign(process.env, config, { DB_NAME: receipt.clone, DB_SSL_MODE: 'disable' });
const pool = require('../dist/config/db.js').default;
const timetable = require('../dist/services/timetable.service.js');
const attendanceService = require('../dist/services/attendance.service.js');
const marksService = require('../dist/services/marks.service.js');
const db = new Client({host:config.DB_HOST,port:Number(config.DB_PORT),user:config.DB_USER,password:config.DB_PASSWORD,database:receipt.clone});
let passed=0;
async function test(name, operation) { await operation(); passed++; console.log('PASS:', name); }
async function insert(sql,args=[]) { return (await db.query(sql+' RETURNING id',args)).rows[0].id; }
async function rejected(sql,args=[],pattern=/./) {
  await db.query('SAVEPOINT rejection');
  let error;
  try { await db.query(sql,args); } catch(e) { error=e; }
  await db.query('ROLLBACK TO SAVEPOINT rejection');
  assert.ok(error,'Expected the database to reject the operation');
  assert.match(error.message,pattern);
}
async function main() {
  await db.connect();
  const tag='R'+Date.now();
  await db.query('BEGIN');
  const college=await insert('INSERT INTO college(name,code) VALUES($1,$1)',[tag]);
  const department=await insert("INSERT INTO department(college_id,name,code) VALUES($1,'Regression','REG')",[college]);
  const program=await insert("INSERT INTO program(department_id,name,level,duration_years) VALUES($1,'Regression','B.E.',4)",[department]);
  const batch=await insert('INSERT INTO batch(program_id,start_year,end_year) VALUES($1,2026,2030)',[program]);
  const section=await insert("INSERT INTO section(batch_id,name) VALUES($1,'A')",[batch]);
  const otherSection=await insert("INSERT INTO section(batch_id,name) VALUES($1,'B')",[batch]);
  await db.query('INSERT INTO settings(college_id) VALUES($1)',[college]);
  const term=await insert("INSERT INTO academic_term(college_id,academic_year,term_type,start_date,end_date,is_current) VALUES($1,'2026-2027','odd',CURRENT_DATE-60,CURRENT_DATE+60,true)",[college]);
  async function account(role,suffix) {return insert("INSERT INTO app_user(college_id,department_id,email,password_hash,role) VALUES($1,$2,$3,'test-fixture',$4)",[college,department,tag+suffix+'@example.test',role]);}
  const teacherUser=await account('faculty','teacher');
  const teacher=await insert("INSERT INTO faculty(user_id,department_id,employee_code,full_name) VALUES($1,$2,$3,'Regression Teacher')",[teacherUser,department,tag]);
  async function student(suffix,sectionId) {
    const user=await account('student',suffix);
    return insert("INSERT INTO student(user_id,section_id,roll_no,full_name,admission_year) VALUES($1,$2,$3,'Regression Student',2026)",[user,sectionId,tag+suffix]);
  }
  const first=await student('s1',section);
  const second=await student('s2',section);
  const outsider=await student('s3',otherSection);
  async function subject(suffix,elective=false) {return insert("INSERT INTO subject(department_id,code,name,subject_type,semester,is_elective) VALUES($1,$2,$2,'theory',1,$3)",[department,tag+suffix,elective]);}
  const subjectA=await subject('A');
  const subjectB=await subject('B');
  const elective=await subject('E',true);
  async function assignment(subjectId) {return insert('INSERT INTO subject_assignment(subject_id,faculty_id,section_id,term_id) VALUES($1,$2,$3,$4)',[subjectId,teacher,section,term]);}
  const a=await assignment(subjectA), b=await assignment(subjectB), e=await assignment(elective);
  // Adjacent versions have no date overlap, even though faculty/room/time match.
  const old=await insert("INSERT INTO timetable_slot(subject_assignment_id,day_of_week,period_no,start_time,end_time,room,effective_from,retired_on) VALUES($1,1,1,'08:00','09:00','RegressionRoom',CURRENT_DATE-14,CURRENT_DATE+1)",[a]);
  const replacement=await insert("INSERT INTO timetable_slot(subject_assignment_id,day_of_week,period_no,start_time,end_time,room,effective_from) VALUES($1,1,1,'08:00','09:00','RegressionRoom',CURRENT_DATE+1)",[b]);
  // Choose a weekday on/after today, within the fixture term and roster history.
  const {rows:[dates]}=await db.query("SELECT CURRENT_DATE::text today,(CURRENT_DATE+1)::text tomorrow,(CURRENT_DATE+((1-extract(isodow FROM CURRENT_DATE)::int+7)%7))::text monday");
  const slot=await insert("INSERT INTO timetable_slot(subject_assignment_id,day_of_week,period_no,start_time,end_time,room,effective_from) VALUES($1,1,2,'10:00','11:00','AttendanceRoom',CURRENT_DATE)",[a]);
  const session=await insert('INSERT INTO lecture_session(timetable_slot_id,session_date) VALUES($1,$2)',[slot,dates.monday]);
  await db.query('COMMIT');
  await test('today lists the old version and excludes tomorrow replacement',async()=>{
    const slots=await timetable.listSlots(college,{date:dates.today});
    assert.ok(slots.some(s=>s.id===Number(old)));assert.ok(!slots.some(s=>s.id===Number(replacement)));
  });
  await test('tomorrow lists replacement and excludes retired version',async()=>{
    const slots=await timetable.listSlots(college,{date:dates.tomorrow});
    assert.ok(slots.some(s=>s.id===Number(replacement)));assert.ok(!slots.some(s=>s.id===Number(old)));
  });
  await test('CSV export uses the requested date',async()=>{
    const today=await timetable.exportSlotsCsv(college,{date:dates.today});
    const tomorrow=await timetable.exportSlotsCsv(college,{date:dates.tomorrow});
    assert.ok(today.includes(tag+'A'));assert.ok(!today.includes(tag+'B'));
    assert.ok(tomorrow.includes(tag+'B'));
  });
  await db.query('BEGIN');
  await test('dated conflicting slot rejected instead of bypassing clash guard',()=>rejected(
    "INSERT INTO timetable_slot(subject_assignment_id,day_of_week,period_no,start_time,end_time,room,effective_from,retired_on) VALUES($1,1,3,'08:30','09:30','RegressionRoom',CURRENT_DATE+2,CURRENT_DATE+4)",[a],/clash/i));
  await test('nonoverlapping historical slot allowed',async()=>{
    await db.query("INSERT INTO timetable_slot(subject_assignment_id,day_of_week,period_no,start_time,end_time,room,effective_from,retired_on) VALUES($1,1,3,'08:00','09:00','RegressionRoom',CURRENT_DATE-30,CURRENT_DATE-15)",[a]);
  });
  await test('wrong-section attendance rejected',()=>rejected('INSERT INTO attendance(lecture_session_id,student_id,status) VALUES($1,$2,\'present\')',[session,outsider],/roster/i));
  await test('wrong-section marks rejected',()=>rejected("INSERT INTO marks(student_id,subject_assignment_id,component,marks_obtained,entered_by) VALUES($1,$2,'IT1',10,$3)",[outsider,a,teacher],/roster/i));
  await test('unenrolled elective marks rejected',()=>rejected("INSERT INTO marks(student_id,subject_assignment_id,component,marks_obtained,entered_by) VALUES($1,$2,'IT1',10,$3)",[first,e,teacher],/roster/i));
  await db.query('ROLLBACK');
  await test('API save rejects outsider and rolls back attendance batch',async()=>{
    await assert.rejects(attendanceService.submitAttendance(Number(session),Number(college),Number(teacherUser),'faculty',[
      {student_id:Number(first),status:'present'},{student_id:Number(outsider),status:'present'}],false),/roster/i);
    assert.equal(Number((await db.query('SELECT count(*) FROM attendance WHERE lecture_session_id=$1',[session])).rows[0].count),0);
  });
  await test('API marks save enforces membership',async()=>{
    await assert.rejects(marksService.submitBulkMarks(Number(a),Number(college),Number(teacherUser),'faculty',[
      {student_id:Number(outsider),component:'IT1',marks_obtained:10}]),/roster/i);
  });
  await attendanceService.submitAttendance(Number(session),Number(college),Number(teacherUser),'faculty',[{student_id:Number(first),status:'present'}],false);
  await test('cannot finalize incomplete attendance roster',async()=>{
    await assert.rejects(attendanceService.lockSession(Number(session),Number(college),Number(teacherUser),'faculty'),/complete verified/i);
  });
  await attendanceService.submitAttendance(Number(session),Number(college),Number(teacherUser),'faculty',[{student_id:Number(second),status:'absent'}],true);
  await test('complete finalization freezes roster and computes correct outcome',async()=>{
    const {rows:[locked]}=await db.query('SELECT status,is_locked,roster_student_ids FROM lecture_session WHERE id=$1',[session]);
    assert.equal(locked.status,'held');assert.equal(locked.is_locked,true);assert.equal(locked.roster_student_ids.length,2);
    const {rows}=await db.query('SELECT student_id,attendance_pct,total_lectures FROM v_attendance_summary WHERE subject_assignment_id=$1',[a]);
    assert.equal(Number(rows.find(r=>Number(r.student_id)===Number(first)).attendance_pct),100);
    assert.equal(Number(rows.find(r=>Number(r.student_id)===Number(second)).attendance_pct),0);
  });
  await db.query('BEGIN');
  await test('locked attendance cannot be updated or deleted',async()=>{
    await rejected("UPDATE attendance SET status='absent' WHERE lecture_session_id=$1",[session],/locked/i);
    await rejected('DELETE FROM attendance WHERE lecture_session_id=$1',[session],/locked/i);
  });
  await test('locked attendance cannot be moved to another session',()=>rejected('UPDATE attendance SET lecture_session_id=0 WHERE lecture_session_id=$1',[session],/reassigned/i));
  await test('historical timetable identity cannot be changed',()=>rejected("UPDATE timetable_slot SET room='Changed' WHERE id=$1",[slot],/history/i));
  await test('locked lecture cannot be unlocked or deleted',async()=>{
    await rejected('UPDATE lecture_session SET is_locked=false WHERE id=$1',[session],/locked/i);
    await rejected('DELETE FROM lecture_session WHERE id=$1',[session],/locked/i);
  });
  await db.query('ROLLBACK');
  const migration=fs.readFileSync(path.join(backend,'../db/migrations/003_academic_integrity.sql'));
  receipt.validated=true;receipt.migrationHash=crypto.createHash('sha256').update(migration).digest('hex');
  fs.writeFileSync(receiptPath,JSON.stringify(receipt,null,2));
  console.log(`${passed} integrity regression checks passed on the isolated clone.`);
}
main().catch(error=>{console.error(error);process.exitCode=1;}).finally(async()=>{await db.end();await pool.end();});
