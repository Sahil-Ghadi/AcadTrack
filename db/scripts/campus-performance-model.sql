-- Shared scoring model for first-time seeds and historical backfills.
CREATE TEMP TABLE seed_targets(code text, attendance numeric, marks numeric)
ON COMMIT DROP;
INSERT INTO seed_targets VALUES
 ('CO',93,88), ('IT',88,81), ('EC',81,73), ('EE',77,69), ('ME',72,63), ('CE',67,59);

CREATE TEMP TABLE seed_profiles ON COMMIT DROP AS
SELECT p.*, sub.subject_type, sub.semester, sub.code AS subject_code, d.code AS dept,
       sub.max_it_marks, sub.max_assignment_marks, t.start_date,
       22 * (('x'||left(md5(p.n||':ability'),7))::bit(28)::int / 268435456.0 - .5)
       + CASE WHEN p.n%11=0 THEN -19 WHEN p.n%7=0 THEN 10 ELSE 0 END AS ability,
       CASE p.n%5 WHEN 0 THEN -12 WHEN 1 THEN 12 ELSE 0 END AS trend,
       13 * (('x'||left(md5(p.n||':'||sub.code),7))::bit(28)::int / 268435456.0 - .5)
         + (sub.semester%3-1)*2 + (st.section_id%5-2)*1.5 AS course_effect
FROM seed_participant p
JOIN seed_assign a ON a.id=p.assignment_id
JOIN student st ON st.id=p.student_id
JOIN subject sub ON sub.id=a.subject_id
JOIN department d ON d.id=sub.department_id
JOIN academic_term t ON t.id=a.term_id;

CREATE TEMP VIEW seed_scores AS
SELECT p.*, c.component, c.idx, mx.maximum,
       round(mx.maximum * greatest(0,least(100,
         CASE WHEN p.n%149=0 AND c.idx=2 THEN 0 ELSE
           target.marks+p.ability+p.course_effect+p.trend*(c.idx-2)*.24
           + CASE c.idx WHEN 1 THEN -2 WHEN 2 THEN 0 WHEN 3 THEN -3 ELSE 6 END
           + (('x'||left(md5(p.n||':'||p.subject_code||':'||c.idx),6))::bit(24)::int / 16777216.0-.5)*14
         END))/100,2) AS score
FROM seed_profiles p JOIN seed_targets target ON target.code=p.dept
CROSS JOIN (VALUES ('IT1',1),('IT2',2),('IT3',3),('ASSIGNMENT',4)) c(component,idx)
CROSS JOIN LATERAL (SELECT CASE WHEN c.idx=4 THEN p.max_assignment_marks ELSE p.max_it_marks END AS maximum) mx
WHERE p.start_date<date '2026-12-03';
