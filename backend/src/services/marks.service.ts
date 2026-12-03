import pool from "../config/db";
import { academicWrite, setAcademicActor } from "./academic-writes";
import { calculateInternalMarks, internalScheme } from "../utils/internal-marks";

// ======================== GET MARKS FOR AN ASSIGNMENT ========================

export async function getAssignmentMarks(assignmentId: number, collegeId: number, userId?: number) {
  // 1. Get assignment metadata
  const assignRes = await pool.query(
    `SELECT sa.id, sa.subject_id, sa.faculty_id, sa.section_id, sa.lab_group_id, sa.term_id,
            su.code AS subject_code, su.name AS subject_name, su.subject_type, su.is_elective,
            su.max_it_marks, su.max_assignment_marks, su.max_final_exam_marks,
            f.user_id AS faculty_user_id, f.full_name AS faculty_name,
            sec.name AS section_name,
            lg.name AS lab_group_name,
            t.academic_year, t.term_type
       FROM subject_assignment sa
       JOIN subject su        ON su.id = sa.subject_id
       JOIN faculty f         ON f.id = sa.faculty_id
       JOIN section sec       ON sec.id = sa.section_id
       LEFT JOIN lab_group lg ON lg.id = sa.lab_group_id
       JOIN academic_term t   ON t.id = sa.term_id
       JOIN department d      ON d.id = su.department_id
      WHERE sa.id = $1 AND d.college_id = $2
        AND ($3::bigint IS NULL OR academic_write_allowed($3,d.college_id,d.id,f.user_id))`,
    [assignmentId, collegeId, userId ?? null],
  );

  if (assignRes.rows.length === 0) return null;
  const assignment = assignRes.rows[0];

  // 2. Fetch all eligible students for this assignment with their pivoted marks
  const studentsRes = await pool.query(
    `SELECT s.id AS student_id, s.roll_no, s.full_name,
            vm.it1, vm.it2, vm.it3, vm.assignment
       FROM student s
       LEFT JOIN v_marks_summary vm
              ON vm.student_id = s.id AND vm.subject_assignment_id = $1
      WHERE s.section_id = $2
        AND ($3::bigint IS NULL OR s.lab_group_id = $3)
        AND (
          $4::boolean = false
          OR EXISTS (
            SELECT 1 FROM elective_enrollment ee
             WHERE ee.student_id = s.id
               AND ee.subject_id = $5
               AND ee.term_id = $6
          )
        )
      ORDER BY s.roll_no ASC`,
    [
      assignment.id,
      assignment.section_id,
      assignment.lab_group_id ?? null,
      assignment.is_elective,
      assignment.subject_id,
      assignment.term_id,
    ],
  );

  return {
    assignment: { ...assignment, ...internalScheme(assignment) },
    students: studentsRes.rows.map((row) => ({ ...row, ...calculateInternalMarks(assignment, row) })),
  };
}

// ======================== SUBMIT BULK MARKS ========================

export async function submitBulkMarks(
  assignmentId: number,
  collegeId: number,
  userId: number,
  _userRole: string,
  marks: Array<{
    student_id: number;
    component: "IT1" | "IT2" | "IT3" | "ASSIGNMENT";
    marks_obtained: number;
  }>,
) {
  return academicWrite(async (client) => {
    const { rows: [assignment] } = await client.query(
      `SELECT sa.faculty_id, academic_write_allowed($3,d.college_id,d.id,f.user_id) AS authorized
       FROM subject_assignment sa JOIN subject su ON su.id=sa.subject_id
       JOIN faculty f ON f.id=sa.faculty_id JOIN department d ON d.id=su.department_id
       WHERE sa.id=$1 AND d.college_id=$2 FOR SHARE OF sa`,
      [assignmentId, collegeId, userId],
    );
    if (!assignment) throw Object.assign(new Error("Subject assignment not found"), { status: 404 });
    if (!assignment.authorized) throw Object.assign(new Error("Assignment outside your scope"), { status: 403 });
    await setAcademicActor(client, userId);
    await client.query("SELECT pg_advisory_xact_lock_shared(771325, 1)");

    for (const item of marks) {
      await client.query(
        `INSERT INTO marks (student_id, subject_assignment_id, component, marks_obtained, entered_by)
         VALUES ($1, $2, $3, $4, $5)
         ON CONFLICT (student_id, subject_assignment_id, component)
         DO UPDATE SET marks_obtained=EXCLUDED.marks_obtained, entered_by=EXCLUDED.entered_by`,
        [item.student_id, assignmentId, item.component, item.marks_obtained, assignment.faculty_id],
      );
    }
    return {
      message: `Successfully saved marks for ${marks.length} record(s)`,
      savedCount: marks.length,
    };
  });
}
