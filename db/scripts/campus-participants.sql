CREATE TEMP TABLE seed_participant ON COMMIT DROP AS
SELECT a.id AS assignment_id,st.id AS student_id,r.n,a.faculty_id
FROM seed_assign a JOIN student st ON st.section_id=a.section_id
JOIN seed_roster r ON r.student_id=st.id
WHERE NOT r.late AND (a.lab_group_id IS NULL OR a.lab_group_id=st.lab_group_id)
AND (NOT a.is_elective OR EXISTS (SELECT FROM elective_enrollment e
 WHERE (e.student_id,e.subject_id,e.term_id)=(st.id,a.subject_id,a.term_id)));
