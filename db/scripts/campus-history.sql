-- Temporary seed tables limit every write to the new population.
CREATE TEMP TABLE seed_assign ON COMMIT DROP AS
SELECT DISTINCT sa.*, su.is_elective
FROM seed_slots ss JOIN timetable_slot ts ON ts.id=ss.slot_id
JOIN subject_assignment sa ON sa.id=ts.subject_assignment_id
JOIN subject su ON su.id=sa.subject_id;

INSERT INTO elective_enrollment(student_id,subject_id,term_id)
SELECT st.id,a.subject_id,a.term_id FROM seed_assign a
JOIN student st ON st.section_id=a.section_id
JOIN seed_roster r ON r.student_id=st.id
WHERE a.is_elective AND r.n%5<>0;

CREATE TEMP TABLE seed_participant ON COMMIT DROP AS
SELECT a.id AS assignment_id,st.id AS student_id,r.n,a.faculty_id
FROM seed_assign a JOIN student st ON st.section_id=a.section_id
JOIN seed_roster r ON r.student_id=st.id
WHERE NOT r.late AND (a.lab_group_id IS NULL OR a.lab_group_id=st.lab_group_id)
AND (NOT a.is_elective OR EXISTS (SELECT FROM elective_enrollment e
 WHERE (e.student_id,e.subject_id,e.term_id)=(st.id,a.subject_id,a.term_id)));

CREATE TEMP TABLE seed_dates ON COMMIT DROP AS
SELECT ss.slot_id,ss.serial,ts.subject_assignment_id,dt::date AS day,
  (ss.serial*37 + (dt::date-date '2024-01-01')*11)%41=0 AS cancelled
FROM seed_slots ss JOIN timetable_slot ts ON ts.id=ss.slot_id
JOIN academic_term t ON t.id=ts.term_id
CROSS JOIN LATERAL generate_series(t.start_date::timestamp,
  least(t.end_date,date '2026-12-02',
    CASE WHEN t.academic_year='2026-2027' THEN t.end_date ELSE t.start_date+41 END)::timestamp,
  interval '1 day') dt
WHERE extract(isodow FROM dt)=ts.day_of_week;

INSERT INTO lecture_session(timetable_slot_id,session_date,status)
SELECT slot_id,day,CASE WHEN cancelled THEN 'cancelled' ELSE 'scheduled' END FROM seed_dates;

INSERT INTO attendance(lecture_session_id,student_id,status,marked_at)
SELECT l.id,p.student_id,
 CASE WHEN (p.n*17+d.serial*31+(d.day-date '2024-01-01')*13)%100 <
  (CASE WHEN p.n%9=0 THEN 54+p.n%18 ELSE 77+p.n%22 END) THEN 'present' ELSE 'absent' END,
 d.day+ts.end_time
FROM seed_dates d JOIN lecture_session l ON (l.timetable_slot_id,l.session_date)=(d.slot_id,d.day)
JOIN timetable_slot ts ON ts.id=d.slot_id
JOIN seed_participant p ON p.assignment_id=d.subject_assignment_id WHERE NOT d.cancelled;

UPDATE lecture_session l SET is_locked=true, locked_by=f.user_id,locked_at=d.day+ts.end_time
FROM seed_dates d JOIN timetable_slot ts ON ts.id=d.slot_id JOIN faculty f ON f.id=ts.faculty_id
WHERE (l.timetable_slot_id,l.session_date)=(d.slot_id,d.day) AND NOT d.cancelled;

INSERT INTO marks(student_id,subject_assignment_id,component,marks_obtained,entered_by)
SELECT p.student_id,a.id,c.component,
 round((CASE WHEN c.component='ASSIGNMENT' THEN sub.max_assignment_marks ELSE sub.max_it_marks END)
 * (35+(p.n*17+sub.semester*13+c.idx*7+ascii(right(sub.code,1)))%66)/100),p.faculty_id
FROM seed_participant p JOIN seed_assign a ON a.id=p.assignment_id
JOIN academic_term t ON t.id=a.term_id JOIN subject sub ON sub.id=a.subject_id
CROSS JOIN (VALUES ('IT1',1),('IT2',2),('IT3',3),('ASSIGNMENT',4)) c(component,idx)
WHERE t.start_date<date '2026-12-03' AND (p.n+c.idx+sub.semester)%19<>0
 AND (c.idx<>3 OR p.n%5<>0);

DO $$
BEGIN
 IF EXISTS (SELECT FROM seed_dates d JOIN lecture_session l ON
 (l.timetable_slot_id,l.session_date)=(d.slot_id,d.day)
 WHERE l.is_locked=d.cancelled OR l.status<>CASE WHEN d.cancelled THEN 'cancelled' ELSE 'held' END)
 OR EXISTS (SELECT FROM attendance a JOIN seed_roster r ON r.student_id=a.student_id WHERE r.late)
 OR (SELECT count(*) FROM seed_slots)<1000
 THEN RAISE EXCEPTION 'Campus seed integrity check failed'; END IF;
END $$;
