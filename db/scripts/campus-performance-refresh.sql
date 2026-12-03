-- Only the campus seed namespace, original generated subjects and synthetic
-- faculty. Mixed sections are excluded from backfill to protect real rosters.
CREATE TEMP TABLE seed_roster ON COMMIT DROP AS
SELECT st.id AS student_id,row_number() OVER (ORDER BY st.id)::int AS n,
       u.created_at::date >= date '2026-12-02' AS late
FROM student st JOIN app_user u ON u.id=st.user_id
WHERE u.college_id=(SELECT id FROM college WHERE code='DCE') AND u.role='student'
  AND u.email=lower(st.roll_no)||'@campus-seed.test'
  AND st.roll_no ~ '^(23|24|25|26)[BM]-(CO|IT|EC|EE|ME|CE)-[ABC]0[0-4][0-9]$';

CREATE TEMP TABLE seed_assign ON COMMIT DROP AS
SELECT sa.*, sub.is_elective
FROM subject_assignment sa JOIN subject sub ON sub.id=sa.subject_id
JOIN faculty f ON f.id=sa.faculty_id
JOIN app_user u ON u.id=f.user_id
JOIN academic_term t ON t.id=sa.term_id
WHERE t.college_id=(SELECT id FROM college WHERE code='DCE')
 AND u.college_id=t.college_id AND u.email=lower(f.employee_code)||'@campus-seed.test'
 AND f.employee_code ~ '^SIM-(CO|IT|EC|EE|ME|CE)-0[01][0-9]$'
 AND sub.code ~ '^(CO|IT|EC|EE|ME|CE)-[UG][1-8]0[1-5]$';

CREATE TEMP TABLE seed_dates ON COMMIT DROP AS
SELECT ts.id AS slot_id,dt::date AS day,
  (('x'||left(md5(ts.id||':'||dt::date),6))::bit(24)::int % 41)=0 AS cancelled
FROM timetable_slot ts JOIN seed_assign a ON a.id=ts.subject_assignment_id
JOIN academic_term t ON t.id=a.term_id
CROSS JOIN LATERAL generate_series((t.start_date+42)::timestamp,
  least(t.end_date,date '2026-12-02')::timestamp,interval '1 day') dt
WHERE t.end_date<date '2026-07-20' AND extract(isodow FROM dt)=ts.day_of_week
  AND NOT EXISTS (SELECT FROM student st WHERE st.section_id=a.section_id
                  AND NOT EXISTS (SELECT FROM seed_roster r WHERE r.student_id=st.id));
