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

CREATE TEMP TABLE seed_dates ON COMMIT DROP AS
SELECT ss.slot_id,dt::date AS day,
  (ss.serial*37 + (dt::date-date '2024-01-01')*11)%41=0 AS cancelled
FROM seed_slots ss JOIN timetable_slot ts ON ts.id=ss.slot_id
JOIN academic_term t ON t.id=ts.term_id
CROSS JOIN LATERAL generate_series(t.start_date::timestamp,
  least(t.end_date,date '2026-12-02')::timestamp,
  interval '1 day') dt
WHERE extract(isodow FROM dt)=ts.day_of_week;
