CREATE TEMP TABLE seed_new_sessions ON COMMIT DROP AS
WITH created AS (
 INSERT INTO lecture_session(timetable_slot_id,session_date,status)
 SELECT slot_id,day,CASE WHEN cancelled THEN 'cancelled' ELSE 'scheduled' END FROM seed_dates
 ON CONFLICT (timetable_slot_id,session_date) DO NOTHING
 RETURNING *
)
SELECT * FROM created;

-- Correlated weekly and daily effects create streaks. Course affinity, lab
-- preference and term trajectory move individual lectures within those streaks.
WITH historical AS (
 SELECT d.code AS dept,count(*) AS total,count(*) FILTER (WHERE a.status='present') AS present
 FROM attendance a JOIN seed_roster r ON r.student_id=a.student_id
 JOIN lecture_session l ON l.id=a.lecture_session_id AND l.status='held'
 JOIN timetable_slot ts ON ts.id=l.timetable_slot_id
 JOIN subject_assignment sa ON sa.id=ts.subject_assignment_id
 JOIN subject sub ON sub.id=sa.subject_id JOIN department d ON d.id=sub.department_id
 GROUP BY d.code
), ranked AS (
 SELECT p.dept,l.id,p.student_id,l.session_date+ts.end_time AS marked_at,
   row_number() OVER (PARTITION BY p.dept ORDER BY (
     p.ability+p.course_effect+p.trend*((l.session_date-p.start_date)/140.0-.5)
     + CASE WHEN p.subject_type='lab' THEN CASE WHEN p.n%4=0 THEN -8 ELSE 6 END ELSE 0 END
     + 24*(('x'||left(md5(p.n||':'||date_trunc('week',l.session_date::timestamp)::date),7))::bit(28)::int/268435456.0-.5)
     + 15*(('x'||left(md5(p.n||':'||l.session_date),7))::bit(28)::int/268435456.0-.5)
     + 14*(('x'||left(md5(p.n||':'||p.subject_code||':'||l.session_date||':'||ts.period_no),7))::bit(28)::int/268435456.0-.5)
   ) DESC,l.id,p.student_id) AS rank,
   count(*) OVER (PARTITION BY p.dept) AS new_total
 FROM seed_new_sessions l JOIN timetable_slot ts ON ts.id=l.timetable_slot_id
 JOIN seed_profiles p ON p.assignment_id=ts.subject_assignment_id
 WHERE l.status='scheduled'
 -- A small cohort has only scattered history in the expanded weeks.
   AND (p.n%83<>0 OR l.session_date < p.start_date+63)
)
INSERT INTO attendance(lecture_session_id,student_id,status,marked_at)
SELECT r.id,r.student_id,
 CASE WHEN r.rank <= least(floor(r.new_total*.98),
      round(target.attendance*(r.new_total+coalesce(h.total,0))/100-coalesce(h.present,0)))
      THEN 'present' ELSE 'absent' END,r.marked_at
FROM ranked r JOIN seed_targets target ON target.code=r.dept LEFT JOIN historical h USING (dept);

UPDATE lecture_session l SET is_locked=true, locked_by=f.user_id,locked_at=l.session_date+ts.end_time
FROM seed_new_sessions n JOIN timetable_slot ts ON ts.id=n.timetable_slot_id JOIN faculty f ON f.id=ts.faculty_id
WHERE l.id=n.id AND n.status='scheduled';
