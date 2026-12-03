// Run with node db/scripts/seed-campus.cjs. Uses the backend's existing dependencies.
// The synthetic population is a fixed snapshot as of 2026-12-03.
// Use --refresh-performance to update an existing snapshot after backing it up.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { createRequire } = require('node:module');
const backend = path.resolve(__dirname, '../../backend');
const req = createRequire(path.join(backend, 'package.json'));
const config = req('dotenv').parse(fs.readFileSync(path.join(backend, '.env')));
const bcrypt = req('bcrypt');
const { Client } = req('pg');
const db = new Client({ host: config.DB_HOST, port: Number(config.DB_PORT), user: config.DB_USER,
  database: config.DB_NAME, password: config.DB_PASSWORD });
const domain = 'campus-seed.test';
const units = [
  ['CO','Computer Engineering','Computing','Computer Networks|Operating Systems|Database Systems|Compiler Design|Distributed Systems|Information Security'],
  ['EC','Electronics and Communication','Telecom','Analog Circuits|Digital Electronics|Signal Processing|Communication Systems|RF Engineering|Embedded Systems'],
  ['ME','Mechanical Engineering','Machine','Engineering Mechanics|Thermodynamics|Fluid Mechanics|Machine Design|Heat Transfer|Robotics'],
  ['CE','Civil Engineering','Structures','Engineering Surveying|Construction Materials|Structural Analysis|Soil Mechanics|Hydraulic Engineering|Bridge Design'],
  ['EE','Electrical Engineering','Power','Circuit Analysis|Electrical Machines|Power Electronics|Control Engineering|Power Systems|Smart Grids'],
  ['IT','Information Technology','Systems','Web Engineering|Data Structures|Network Services|Cloud Computing|Information Retrieval|Software Architecture'],
];
const foundations = ['Applied Calculus','Engineering Physics','Engineering Mathematics','Statistical Methods',
  'Numerical Methods','Engineering Economics','Research Methods','Project Management'];
const practice = ['Engineering Graphics','Materials Science','Instrumentation','Systems Modelling',
  'Engineering Design','Reliability Engineering','Professional Practice','Engineering Ethics'];
const first = 'Anavi Tarin Vedika Kairav Ilisha Revan Saanika Arvik Minal Nivaan Arohi Devik Sarika Ishaan Vihana Ayan Kavini Neerav Maahi Ronav'.split(' ');
const middle = 'Mira Ravi Ira Arun Leela Nalin Asha Milan Nila Eshan'.split(' ');
const last = 'Devkar Rautekar Mavlik Sonvale Kelvani Dharvik Nandekar Virekar Talekar Amrani Keshvale Panekar'.split(' ');
function name(n) {
  return [first[n % first.length], middle[Math.floor(n / first.length) % middle.length],
    last[Math.floor(n / (first.length * middle.length)) % last.length]].join(' ');
}
async function rows(sql, args = []) { return (await db.query(sql, args)).rows; }
async function add(table, columns, values) {
  const result = [];
  for (let i = 0; i < values.length; i += 400) {
    const batch = values.slice(i,i+400);
    const tuples = batch.map((row,j) => '(' + row.map((_,k) => '$' + (j*columns.length+k+1)).join(',') + ')');
    result.push(...await rows('insert into '+table+' ('+columns.join(',')+') values '+tuples.join(',')+' returning id', batch.flat()));
  }
  return result.map(r => Number(r.id));
}
async function one(table, fields) { return (await add(table,Object.keys(fields),[Object.values(fields)]))[0]; }
function backup() {
  const dir = path.join(os.homedir(), '.local/state/acadtrack/backups');
  fs.mkdirSync(dir,{recursive:true,mode:0o700});
  const file = path.join(dir,'before-campus-'+new Date().toISOString().replaceAll(':','-')+'.dump');
  const env = { ...process.env, PGHOST:config.DB_HOST, PGPORT:config.DB_PORT, PGUSER:config.DB_USER,
    PGDATABASE:config.DB_NAME, PGPASSWORD:config.DB_PASSWORD };
  execFileSync('pg_dump',['-Fc','-f',file],{env});
  execFileSync('pg_restore',['--list',file],{stdio:'ignore'});
  console.log('Backup:',file);
}
async function runSql(file) {
  return db.query(fs.readFileSync(path.join(__dirname, file + '.sql'), 'utf8'));
}

async function refreshPerformance() {
  backup();
  await db.query('begin isolation level repeatable read');
  await runSql('campus-performance-refresh');
  if ((await rows('select count(*)::int as n from seed_roster'))[0].n !== 34*46)
    throw Error('Synthetic roster could not be identified completely.');
  await runSql('campus-participants');
  await runSql('campus-performance-model');
  console.log('Before:');
  console.table((await runSql('campus-performance-report')).rows);
  await runSql('campus-performance');
  // Original grades were inserted in the same transaction as their assignments.
  // Require both that provenance and the exact original score before updating.
  const changed = await db.query(`
    UPDATE marks m SET marks_obtained=s.score
    FROM seed_scores s JOIN subject_assignment a ON a.id=s.assignment_id
    WHERE (m.student_id,m.subject_assignment_id,m.component)=(s.student_id,s.assignment_id,s.component)
      AND m.entered_by=s.faculty_id AND m.xmin=a.xmin
      AND m.marks_obtained=round(s.maximum*(35+(s.n*17+s.semester*13+s.idx*7+ascii(right(s.subject_code,1)))%66)/100)
      AND m.marks_obtained<>s.score
  `);
  const added = await rows("select count(*)::int as n from seed_new_sessions where status='scheduled'");
  console.log(`Backfilled ${added[0].n} lectures and updated ${changed.rowCount} seed marks.`);
  console.log('After:');
  console.table((await runSql('campus-performance-report')).rows);
  await db.query('commit');
}

async function main() {
  process.umask(0o077);
  if (!['127.0.0.1','localhost','::1'].includes(config.DB_HOST) || config.DB_NAME !== 'acadtrack')
    throw Error('Expected local acadtrack database');
  await db.connect();
  await db.query("select pg_advisory_lock(hashtext('acadtrack-campus-seed-v1'))");
  const [campus] = await rows("select id from college where code='DCE'");
  if (!campus) throw Error('DCE college missing');
  const college = campus.id;
  const owned = await rows("select count(*)::int as n from app_user where email like $1",['%@'+domain]);
  // A completed transaction creates this entire namespace together. Refuse a partial/colliding namespace.
  if (owned[0].n) {
    const [check] = await rows("select count(*)::int as n from app_user where college_id=$1 and email=$2 and role='dept_admin'",[college,'hod.ec@'+domain]);
    if (owned[0].n !== 34*46+96+5 || !check.n) throw Error('Unexpected existing seed namespace. No changes made.');
    if (process.argv.includes('--refresh-performance')) return refreshPerformance();
    console.log('Campus snapshot already present.'); return;
  }
  if (process.argv.includes('--refresh-performance')) throw Error('No campus snapshot to refresh.');
  backup();
  await db.query('begin');
  const people=[], sections=[], staff=[], subjects=new Map(), terms=[];
  const email = local => local.toLowerCase()+'@'+domain;
  const oldHod = await rows("select 1 from app_user u join department d on d.id=u.department_id where d.college_id=$1 and d.code='CO' and u.role='dept_admin' and u.is_active",[college]);
  if (!oldHod.length) throw Error('Expected existing CO HOD');
  for (let year=2024;year<=2026;year++) for (const half of ['odd','even']) {
    const ay=year+'-'+(year+1);
    const [existing]=await rows('select id from academic_term where college_id=$1 and academic_year=$2 and term_type=$3',[college,ay,half]);
    const odd=half==='odd';
    const id=existing?.id ?? await one('academic_term',{college_id:college,academic_year:ay,term_type:half,
      start_date:odd?year+'-07-20':(year+1)+'-01-04',end_date:odd?year+'-11-30':(year+1)+'-05-21'});
    terms.push({id,year,odd});
  }
  for (const [i,[code,title,lab,topics]] of units.entries()) {
    const [existing]=await rows('select id from department where college_id=$1 and code=$2 and name=$3',[college,code,title]);
    const dept=existing?.id ?? await one('department',{college_id:college,code,name:title});
    if (code!=='CO') people.push({dept,role:'dept_admin',email:email('hod.'+code),pass:'Password@123'});
    for (let j=0;j<16;j++) {
      const emp='SIM-'+code+'-'+String(j+1).padStart(3,'0');
      const f={dept,role:'faculty',email:email(emp),pass:'Staff@'+emp,emp,name:name(1920+i*16+j),
        designation:['Professor','Associate Professor','Assistant Professor','Assistant Professor'][j%4]};
      people.push(f);staff.push(f);
    }
    for (const pg of (i<2?[false,true]:[false])) {
      const level=pg?'M.E.':'B.E.', duration=pg?2:4;
      const programName=pg?(i===0?'Advanced Computing':'Communication Engineering'):title;
      const [existingProgram]=await rows('select id from program where department_id=$1 and name=$2 and level=$3',[dept,programName,level]);
      const program=existingProgram?.id ?? await one('program',{department_id:dept,name:programName,level,duration_years:duration});
      for (let sem=1;sem<=duration*2;sem++) {
        const focus=topics.split('|')[Math.min(5,Math.max(0,sem-3)+(pg?3:0))];
        const primary=pg?'Advanced '+topics.split('|')[sem+1]:sem<3?['Introduction to '+lab+' Engineering','Engineering Computation'][sem-1]:focus;
        const titles=[primary, (pg?'Graduate ':'')+foundations[sem-1], (pg?'Advanced ':'')+practice[sem-1],
          (pg?'Research Seminar in ':'Topics in ')+lab, primary+' Laboratory'];
        const indices=sem%2?[0,1,2,3,4]:[0,1,4];
        for(const k of indices) {
          const sub=await one('subject',{department_id:dept,code:code+'-'+(pg?'G':'U')+sem+'0'+(k+1),
            name:titles[k],subject_type:k===4?'lab':'theory',semester:sem,is_elective:k===3});
          subjects.set([program,sem,k].join('/'),sub);
        }
      }
      for(let age=0;age<duration;age++){
        const year=2026-age;
        const [b]=await rows('select id from batch where program_id=$1 and start_year=$2',[program,year]);
        const batch=b?.id ?? await one('batch',{program_id:program,start_year:year,end_year:year+duration});
        for(const sectionName of (!pg && age===0?['A','B']:['A'])){
          const section=await one('section',{batch_id:batch,name:sectionName});
          const batchLabels = sectionName === 'A' ? ['A','B'] : ['C','D'];
          const groups=await add('lab_group',['section_id','name'],batchLabels.map(x=>[section,x]));
          const idx=sections.length;
          sections.push({id:section,idx,program,duration,year,dept,code,lab,groups});
          for(let n=1;n<=46;n++){
            const roll=String(year).slice(-2)+(pg?'M':'B')+'-'+code+'-'+sectionName+String(n).padStart(3,'0');
            people.push({dept,role:'student',email:email(roll),pass:'Acad@'+roll,section,group:groups[(n-1)%groups.length],
              year,roll,name:name(idx*46+n-1),late:age===0 && n===46});
          }
        }
      }
    }
  }
  if(sections.length!==33) throw Error('Unexpected cohort count');
  console.log('Creating individual bcrypt password hashes');
  for(let i=0;i<people.length;i+=32){
    const chunk=people.slice(i,i+32);
    const hashes=await Promise.all(chunk.map(p=>bcrypt.hash(p.pass,10)));
    const ids=await add('app_user',['college_id','department_id','role','email','password_hash','created_at'],
      chunk.map((p,j)=>[college,p.dept,p.role,p.email,hashes[j],p.late?'2026-12-02':(p.year??2023)+'-07-01']));
    chunk.forEach((p,j)=>p.uid=ids[j]);
  }
  const facultyIds=await add('faculty',['user_id','department_id','employee_code','full_name','designation'],
    staff.map(f=>[f.uid,f.dept,f.emp,f.name,f.designation]));
  staff.forEach((f,i)=>f.id=facultyIds[i]);
  const students=people.filter(p=>p.role==='student');
  const studentIds=await add('student',['user_id','section_id','lab_group_id','roll_no','full_name','admission_year'],
    students.map(p=>[p.uid,p.section,p.group,p.roll,p.name,p.year]));
  await db.query('create temp table seed_roster(student_id bigint primary key, n int, late boolean) on commit drop');
  await db.query('insert into seed_roster select * from unnest($1::bigint[],$2::int[],$3::boolean[])',
    [studentIds,students.map((_,i)=>i+1),students.map(p=>p.late)]);
  await db.query('create temp table seed_slots(slot_id bigint primary key, serial int) on commit drop');
  const clocks=[['09:00','11:00',1],['11:15','12:15',3],['12:15','13:15',4],['14:00','15:00',5],['15:00','16:00',6],['16:00','17:00',7]];
  for(const term of terms){
    const busy=new Set(), loads=new Map(), plan=[], allocations=[];
    function reserve(sec,sem,k,group,times){
      const teachers=staff.filter(f=>f.dept===sec.dept && times.every(time=>!busy.has(f.id+'/'+time)));
      teachers.sort((a,b)=>(loads.get(a.id)??0)-(loads.get(b.id)??0) || a.id-b.id);
      const teacher=teachers[0];
      if(!teacher) throw Error('No available instructor for '+sec.code);
      const sub=subjects.get([sec.program,sem,k].join('/'));
      const index=allocations.length;
      allocations.push([sub,teacher.id,sec.id,group,term.id]);
      loads.set(teacher.id,(loads.get(teacher.id)??0)+times.length*(group?2:1));
      for(const time of times){
        busy.add(teacher.id+'/'+time);
        const [day,block]=time.split(':').map(Number),[start,end,period]=clocks[block];
        let room=sec.code+'-R'+(101+sec.idx);
        if(group) {
          let labNo=1;
          while(busy.has(sec.code+'-L'+labNo+'/'+time)) labNo++;
          busy.add(sec.code+'-L'+labNo+'/'+time);
          room=sec.lab+' Lab '+labNo;
        }
        plan.push([index,day,period,start,end,room]);
      }
    }
    for(const sec of sections){
      const sem=2*(term.year-sec.year)+(term.odd?1:2);
      if(sem<1||sem>sec.duration*2) continue;
      const theory=term.odd?4:2;
      for(let k=0;k<theory;k++){
        const times=[];
        for(let day=1;day<=5;day++) for(let block=1;block<=5;block++){
          if(block===5 && day%2===0) continue;
          if((day+block+sec.idx)%theory===k) times.push(day+':'+block);
        }
        reserve(sec,sem,k,null,times);
      }
      for(const g of sec.groups) reserve(sec,sem,4,g,[1+sec.idx%5,1+(sec.idx+2)%5].map(day=>day+':0'));
    }
    const ids=await add('subject_assignment',['subject_id','faculty_id','section_id','lab_group_id','term_id'],allocations);
    const slots=await add('timetable_slot',['subject_assignment_id','day_of_week','period_no','start_time','end_time','room'],
      plan.map(([idx,...rest])=>[ids[idx],...rest]));
    await db.query('insert into seed_slots select * from unnest($1::bigint[],$2::int[])',[slots,slots.map((_,i)=>i+1)]);
  }
  if (Number((await rows('select count(*) as n from seed_slots'))[0].n) < 1000)
    throw Error('Campus snapshot has too few timetable slots.');
  await runSql('campus-history');
  await runSql('campus-participants');
  await runSql('campus-performance-model');
  await runSql('campus-performance');
  await db.query(`
    INSERT INTO marks(student_id,subject_assignment_id,component,marks_obtained,entered_by)
    SELECT student_id,assignment_id,component,score,faculty_id FROM seed_scores
    WHERE (n+idx+semester)%19<>0 AND (idx<>3 OR n%5<>0)
  `);
  await db.query('commit');
  console.log('Campus snapshot committed.');
}
main().catch(e=>{console.error(e.message);process.exitCode=1}).finally(()=>db.end());
