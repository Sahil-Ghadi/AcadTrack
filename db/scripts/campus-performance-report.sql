-- Attendance is pooled over held lectures. Eligibility is per student and
-- subject assignment, matching the application view and its policy threshold.
WITH attendance AS (
 SELECT d.code,round(100*sum(v.present_count)/sum(v.total_lectures),2) AS attendance,
   count(*) FILTER (WHERE v.is_eligible) AS eligible,
   count(*) FILTER (WHERE NOT v.is_eligible) AS below,
   count(*) FILTER (WHERE abs(v.attendance_pct-v.attendance_threshold)<=3) AS near,
   count(DISTINCT v.student_id) AS with_history
 FROM v_attendance_summary v JOIN seed_roster r ON r.student_id=v.student_id
 JOIN subject sub ON sub.id=v.subject_id JOIN department d ON d.id=sub.department_id
 GROUP BY d.code
), marks AS (
 SELECT dept,round(avg(100*m.marks_obtained/s.maximum),2) AS marks,
   count(*) FILTER (WHERE m.marks_obtained=0) AS zeros,
   count(*) FILTER (WHERE m.student_id IS NULL) AS pending
 FROM seed_scores s LEFT JOIN marks m ON
 (m.student_id,m.subject_assignment_id,m.component)=(s.student_id,s.assignment_id,s.component)
 GROUP BY dept
), roster AS (
 SELECT d.code,count(*) AS students
 FROM seed_roster r JOIN student st ON st.id=r.student_id
 JOIN app_user u ON u.id=st.user_id JOIN department d ON d.id=u.department_id
 GROUP BY d.code
)
SELECT roster.code,attendance.attendance,marks.marks,eligible,below,near,
 students-coalesce(with_history,0) AS no_history,zeros,pending
FROM roster LEFT JOIN attendance USING(code) LEFT JOIN marks ON marks.dept=roster.code
ORDER BY attendance.attendance DESC;
