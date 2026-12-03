import pool from "../config/db";
import { calculateInternalMarks, internalScheme } from "../utils/internal-marks";
import { computeYearLabel } from "../utils/yearLabel";

// ======================== STUDENT'S OWN REPORT ========================

export async function getStudentOwnReport(userId: number, collegeId: number) {
  // 1. Get student identity
  const stRes = await pool.query(
    `SELECT s.id, s.roll_no, s.full_name, s.admission_year,
            s.section_id, sec.name AS section_name,
            s.lab_group_id, lg.name AS lab_group_name,
            b.start_year, b.end_year, p.name AS program_name,
            d.name AS department_name
       FROM student s
       JOIN app_user u        ON u.id = s.user_id
       JOIN section sec       ON sec.id = s.section_id
       LEFT JOIN lab_group lg ON lg.id = s.lab_group_id
       JOIN batch b           ON b.id = sec.batch_id
       JOIN program p         ON p.id = b.program_id
       JOIN department d      ON d.id = p.department_id
      WHERE s.user_id = $1 AND u.college_id = $2`,
    [userId, collegeId],
  );

  if (stRes.rows.length === 0) return null;
  const student = stRes.rows[0];

  // 2. Query attendance & marks from views: v_attendance_summary & v_marks_summary
  const subjectsRes = await pool.query(
    `SELECT sa.id AS subject_assignment_id,
            su.id AS subject_id, su.code AS subject_code, su.name AS subject_name,
            su.subject_type, su.is_elective, su.max_it_marks, su.max_assignment_marks, su.max_final_exam_marks,
            f.full_name AS faculty_name,
            vas.total_lectures,
            vas.present_count,
            vas.attendance_pct,
            vas.attendance_threshold,
            vas.is_eligible,
            vas.missing_count, vas.legacy_recorded_count, vas.legacy_present_count,
            vms.it1,
            vms.it2,
            vms.it3,
            vms.assignment
       FROM subject_assignment sa
       JOIN subject su        ON su.id = sa.subject_id
       JOIN faculty f         ON f.id = sa.faculty_id
       JOIN academic_term t   ON t.id = sa.term_id AND t.is_current = true
       JOIN department d      ON d.id = su.department_id
       LEFT JOIN v_attendance_summary vas
              ON vas.student_id = $1 AND vas.subject_assignment_id = sa.id
       LEFT JOIN v_marks_summary vms
              ON vms.student_id = $1 AND vms.subject_assignment_id = sa.id
      WHERE d.college_id = $2
        AND (sa.section_id = $3)
        AND (sa.lab_group_id IS NULL OR sa.lab_group_id = $4)
        AND (
          su.is_elective = false
          OR EXISTS (
            SELECT 1 FROM elective_enrollment ee
             WHERE ee.student_id = $1 AND ee.subject_id = su.id AND ee.term_id = sa.term_id
          )
        )
      ORDER BY su.code`,
    [student.id, collegeId, student.section_id, student.lab_group_id],
  );

  return {
    student,
    subjects: subjectsRes.rows.map((row) => ({ ...row, ...internalScheme(row), ...calculateInternalMarks(row, row) })),
  };
}

// ======================== SUBJECT ASSIGNMENT REPORT ========================

export async function getAssignmentReport(
  assignmentId: number,
  collegeId: number,
  options?: { belowThresholdOnly?: boolean; facultyUserId?: number; departmentId?: number },
) {
  const assignRes = await pool.query(
    `SELECT sa.id, sa.subject_id, su.code AS subject_code, su.name AS subject_name, su.subject_type,
            su.max_it_marks, su.max_assignment_marks, su.max_final_exam_marks,
            sec.name AS section_name, lg.name AS lab_group_name,
            f.full_name AS faculty_name, f.user_id AS faculty_user_id,
            st.attendance_threshold
       FROM subject_assignment sa
       JOIN subject su        ON su.id = sa.subject_id
       JOIN faculty f         ON f.id = sa.faculty_id
       JOIN section sec       ON sec.id = sa.section_id
       LEFT JOIN lab_group lg ON lg.id = sa.lab_group_id
       JOIN department d      ON d.id = su.department_id
       JOIN settings st       ON st.college_id = d.college_id
      WHERE sa.id = $1 AND d.college_id = $2
        AND ($3::bigint IS NULL OR f.user_id = $3)
        AND ($4::bigint IS NULL OR d.id = $4)`,
    [assignmentId, collegeId, options?.facultyUserId ?? null, options?.departmentId ?? null],
  );

  if (assignRes.rows.length === 0) return null;
  const assignment = assignRes.rows[0];

  const studentsRes = await pool.query(
    `SELECT s.id AS student_id, s.roll_no, s.full_name,
            COALESCE(vas.total_lectures, 0) AS total_lectures,
            COALESCE(vas.present_count, 0)  AS present_count,
            vas.attendance_pct, vas.is_eligible,
            vas.missing_count, vas.legacy_recorded_count, vas.legacy_present_count,
            vms.it1, vms.it2, vms.it3, vms.assignment
       FROM student s
       LEFT JOIN v_attendance_summary vas
              ON vas.student_id = s.id AND vas.subject_assignment_id = $1
       LEFT JOIN v_marks_summary vms
              ON vms.student_id = s.id AND vms.subject_assignment_id = $1
       JOIN subject_assignment sa ON sa.id = $1
       JOIN subject su            ON su.id = sa.subject_id
      WHERE s.section_id = sa.section_id
        AND (sa.lab_group_id IS NULL OR s.lab_group_id = sa.lab_group_id)
        AND (
          su.is_elective = false
          OR EXISTS (
            SELECT 1 FROM elective_enrollment ee
             WHERE ee.student_id = s.id AND ee.subject_id = su.id AND ee.term_id = sa.term_id
          )
        )
        AND ($2::boolean IS NULL OR $2 = false OR vas.is_eligible = false)
      ORDER BY s.roll_no`,
    [assignmentId, options?.belowThresholdOnly ?? null],
  );

  return {
    assignment: { ...assignment, ...internalScheme(assignment) },
    students: studentsRes.rows.map((row) => ({ ...row, ...calculateInternalMarks(assignment, row) })),
  };
}

// ======================== CLASS STATISTICS ========================

export async function getClassStatistics(assignmentId: number, collegeId: number) {
  const report = await getAssignmentReport(assignmentId, collegeId);
  if (!report) return null;

  const students = report.students;
  const totalStudents = students.length;

  if (totalStudents === 0) {
    return {
      assignment: report.assignment,
      totalStudents: 0,
      eligibleCount: 0,
      belowThresholdCount: 0,
      pendingCount: 0,
      averageAttendancePct: null,
      distribution: { under50: 0, fiftyTo75: 0, seventyFiveTo85: 0, above85: 0 },
      marksAverages: { it1: null, it2: null, it3: null, assignment: null, best_of_two_it: null, total_internal_marks: null },
    };
  }

  let totalPct = 0;
  let eligibleCount = 0;
  let belowThresholdCount = 0;
  let assessed = 0;
  let under50 = 0;
  let fiftyTo75 = 0;
  let seventyFiveTo85 = 0;
  let above85 = 0;

  const it1List: number[] = [];
  const it2List: number[] = [];
  const it3List: number[] = [];
  const assignList: number[] = [];
  const bestOfTwo: number[] = [];
  const internalTotals: number[] = [];

  for (const s of students) {
    if (s.attendance_pct != null) {
      const pct = Number(s.attendance_pct);
      totalPct += pct;
      assessed++;
      if (s.is_eligible === true) eligibleCount++;
      if (s.is_eligible === false) belowThresholdCount++;
      if (pct < 50) under50++;
      else if (pct < 75) fiftyTo75++;
      else if (pct < 85) seventyFiveTo85++;
      else above85++;
    }

    if (s.it1 !== null && s.it1 !== undefined) it1List.push(Number(s.it1));
    if (s.it2 !== null && s.it2 !== undefined) it2List.push(Number(s.it2));
    if (s.it3 !== null && s.it3 !== undefined) it3List.push(Number(s.it3));
    if (s.best_of_two_it != null) bestOfTwo.push(s.best_of_two_it);
    if (s.total_internal_marks != null) internalTotals.push(s.total_internal_marks);
    if (s.assignment !== null && s.assignment !== undefined) assignList.push(Number(s.assignment));
  }

  const avg = (list: number[]) =>
    list.length > 0 ? Number((list.reduce((a, b) => a + b, 0) / list.length).toFixed(2)) : null;

  return {
    assignment: report.assignment,
    totalStudents,
    eligibleCount,
    belowThresholdCount,
    pendingCount: totalStudents - assessed,
    averageAttendancePct: assessed ? Number((totalPct / assessed).toFixed(2)) : null,
    distribution: {
      under50,
      fiftyTo75,
      seventyFiveTo85,
      above85,
    },
    marksAverages: {
      it1: avg(it1List),
      it2: avg(it2List),
      it3: avg(it3List),
      assignment: avg(assignList),
      best_of_two_it: avg(bestOfTwo),
      total_internal_marks: avg(internalTotals),
    },
  };
}

// ======================== COLLEGE / DEPT ANALYTICS ========================

export async function getDepartmentAnalytics(collegeId: number, departmentId?: number) {
  const { rows } = await pool.query(
    `WITH current_term AS (
        SELECT id FROM academic_term
         WHERE college_id = $1
         ORDER BY is_current DESC, start_date DESC
         LIMIT 1
    ),
    dept_students AS (
        SELECT COALESCE(p.department_id, u.department_id) AS department_id,
               COUNT(DISTINCT s.id) AS student_count
          FROM student s
          JOIN app_user u ON u.id = s.user_id AND u.is_active = true
          LEFT JOIN section sec ON sec.id = s.section_id
          LEFT JOIN batch b ON b.id = sec.batch_id
          LEFT JOIN program p ON p.id = b.program_id
         WHERE u.college_id = $1
         GROUP BY COALESCE(p.department_id, u.department_id)
    ),
    dept_faculty AS (
        SELECT f.department_id, COUNT(DISTINCT f.id) AS faculty_count
          FROM faculty f
          JOIN app_user u ON u.id = f.user_id AND u.is_active = true
          JOIN department d ON d.id = f.department_id
         WHERE d.college_id = $1
         GROUP BY f.department_id
    ),
    dept_assignments AS (
        SELECT su.department_id, COUNT(DISTINCT sa.id) AS assignment_count
          FROM subject_assignment sa
          JOIN subject su ON su.id = sa.subject_id
          JOIN department d ON d.id = su.department_id
         WHERE d.college_id = $1
           AND (sa.term_id = (SELECT id FROM current_term) OR (SELECT id FROM current_term) IS NULL)
         GROUP BY su.department_id
    ),
    student_att AS (
        SELECT su.department_id, st.id AS student_id,
               AVG(vas.attendance_pct) AS attendance_pct,
               CASE WHEN bool_or(vas.is_eligible = false) THEN false
                    WHEN bool_and(vas.is_eligible IS TRUE) THEN true END AS is_eligible
          FROM subject_assignment sa
          JOIN subject su ON su.id = sa.subject_id
          JOIN department d ON d.id = su.department_id
          JOIN student st ON st.section_id = sa.section_id AND (sa.lab_group_id IS NULL OR st.lab_group_id=sa.lab_group_id)
          LEFT JOIN v_attendance_summary vas ON (vas.student_id,vas.subject_assignment_id)=(st.id,sa.id)
         WHERE d.college_id = $1 AND sa.term_id = (SELECT id FROM current_term)
           AND (NOT su.is_elective OR EXISTS (SELECT FROM elective_enrollment e
                WHERE (e.student_id,e.subject_id,e.term_id)=(st.id,su.id,sa.term_id)))
         GROUP BY su.department_id,st.id
    ),
    dept_att_agg AS (
        SELECT department_id,
               ROUND(AVG(attendance_pct), 2) AS avg_attendance_pct,
               COUNT(*) FILTER (WHERE is_eligible = false) AS below_threshold_students,
               COUNT(*) FILTER (WHERE is_eligible = true) AS eligible_students,
               COUNT(*) FILTER (WHERE is_eligible IS NULL) AS pending_students
          FROM student_att
         GROUP BY department_id
    ),
    dept_marks_agg AS (
        SELECT su.department_id,
               COUNT(DISTINCT m.student_id) AS assessed_students,
               ROUND(AVG(m.marks_obtained), 2) AS avg_marks
          FROM marks m
          JOIN subject_assignment sa ON sa.id = m.subject_assignment_id
          JOIN subject su ON su.id = sa.subject_id
          JOIN department d ON d.id = su.department_id
         WHERE d.college_id = $1
           AND (sa.term_id = (SELECT id FROM current_term) OR (SELECT id FROM current_term) IS NULL)
         GROUP BY su.department_id
    )
    SELECT d.id AS department_id,
           d.name AS department_name,
           d.code AS department_code,
           COALESCE(ds.student_count, 0)::int AS total_students,
           COALESCE(df.faculty_count, 0)::int AS total_faculty,
           COALESCE(da.assignment_count, 0)::int AS total_subject_assignments,
           daa.avg_attendance_pct AS average_attendance_pct,
           daa.avg_attendance_pct,
           COALESCE(daa.pending_students, 0)::int AS pending_students,
           COALESCE(daa.below_threshold_students, 0)::int AS below_threshold_count,
           COALESCE(daa.below_threshold_students, 0)::int AS below_threshold_students,
           COALESCE(daa.eligible_students, 0)::int AS eligible_count,
           COALESCE(daa.eligible_students, 0)::int AS eligible_students,
           COALESCE(dma.assessed_students, 0)::int AS assessed_students,
           dma.avg_marks
      FROM department d
      LEFT JOIN dept_students ds ON ds.department_id = d.id
      LEFT JOIN dept_faculty df ON df.department_id = d.id
      LEFT JOIN dept_assignments da ON da.department_id = d.id
      LEFT JOIN dept_att_agg daa ON daa.department_id = d.id
      LEFT JOIN dept_marks_agg dma ON dma.department_id = d.id
     WHERE d.college_id = $1
       AND ($2::bigint IS NULL OR d.id = $2)
     ORDER BY d.name`,
    [collegeId, departmentId ?? null],
  );

  // Fetch year-wise student breakdown per department
  const yearRes = await pool.query(
    `SELECT p.department_id,
            b.start_year,
            b.end_year,
            p.level AS program_level,
            (SELECT academic_year FROM academic_term WHERE college_id = $1 ORDER BY is_current DESC, start_date DESC LIMIT 1) AS current_academic_year,
            COUNT(DISTINCT s.id)::int AS student_count
       FROM student s
       JOIN app_user u   ON u.id = s.user_id AND u.is_active = true
       JOIN section sec  ON sec.id = s.section_id
       JOIN batch b      ON b.id = sec.batch_id
       JOIN program p    ON p.id = b.program_id
       JOIN department d ON d.id = p.department_id
      WHERE d.college_id = $1
        AND ($2::bigint IS NULL OR d.id = $2)
      GROUP BY p.department_id, b.start_year, b.end_year, p.level
      ORDER BY p.department_id, b.start_year`,
    [collegeId, departmentId ?? null],
  );

  const yearMap = new Map<
    number,
    { year_label: string; count: number; start_year: number; end_year: number; program_level: string }[]
  >();
  for (const yr of yearRes.rows) {
    const deptId = yr.department_id;
    if (!yearMap.has(deptId)) yearMap.set(deptId, []);
    yearMap.get(deptId)!.push({
      year_label: computeYearLabel(yr.start_year, yr.end_year, yr.program_level, yr.current_academic_year),
      count: yr.student_count,
      start_year: yr.start_year,
      end_year: yr.end_year,
      program_level: yr.program_level ?? "B.E.",
    });
  }

  return rows.map((r: any) => ({
    ...r,
    students_by_year: yearMap.get(r.department_id) ?? [],
  }));
}

// ======================== CSV FORMATTER HELPER ========================

export function formatCsv(headers: string[], rows: (string | number | boolean | null | undefined)[][]): string {
  const escapeCol = (val: string | number | boolean | null | undefined) => {
    if (val === null || val === undefined) return "";
    const str = String(val);
    if (str.includes(",") || str.includes('"') || str.includes("\n")) {
      return `"${str.replace(/"/g, '""')}"`;
    }
    return str;
  };

  const headerLine = headers.map(escapeCol).join(",");
  const dataLines = rows.map((r) => r.map(escapeCol).join(","));
  return [headerLine, ...dataLines].join("\r\n");
}
