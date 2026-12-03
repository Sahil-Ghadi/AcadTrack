import pool from "../config/db";
import { academicWrite, finalizeAttendance, lockAttendanceTarget, requireOpenAttendance } from "./academic-writes";

// ======================== SESSION MATERIALIZATION ========================

/**
 * Concurrency-safe, idempotent materialization of lecture sessions for a date range.
 * Resolves the applicable academic term(s), checks weekdays, and inserts
 * scheduled sessions for all timetable slots matching the day of week.
 *
 * Guarantees:
 * 1. Idempotency: ON CONFLICT (timetable_slot_id, session_date) DO NOTHING prevents duplicate sessions.
 * 2. Concurrency Safety: Managed at the PostgreSQL unique index level.
 * 3. State Preservation: Existing cancelled, held, and locked sessions or sessions with attendance are untouched.
 * 4. Sunday (ISO DOW 7) has no university slots and is automatically skipped.
 */
export async function ensureLectureSessionsForDateRange(
  collegeId: number,
  startDateStr: string,
  endDateStr: string,
): Promise<number> {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(startDateStr) || !/^\d{4}-\d{2}-\d{2}$/.test(endDateStr)) {
    return 0;
  }

  // 1. Find academic terms covering the date range for this college
  const termsRes = await pool.query(
    `SELECT id, academic_year, term_type, start_date, end_date, is_current
       FROM academic_term
      WHERE college_id = $1
        AND (
          (start_date <= $3::date AND end_date >= $2::date)

        )
      ORDER BY
        CASE WHEN start_date <= $3::date AND end_date >= $2::date THEN 0 ELSE 1 END,
        is_current DESC,
        start_date DESC`,
    [collegeId, startDateStr, endDateStr],
  );

  if (termsRes.rows.length === 0) {
    return 0;
  }

  let totalInserted = 0;
  for (const term of termsRes.rows) {
    // Generate dates intersecting the requested range with the term boundaries
    const insertRes = await pool.query(
      `INSERT INTO lecture_session (timetable_slot_id, session_date, status)
       SELECT ts.id, dt::date, 'scheduled'
         FROM timetable_slot ts
         JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
         JOIN subject su            ON su.id = sa.subject_id
         JOIN department dep        ON dep.id = su.department_id,
         generate_series(
           GREATEST($2::date, $4::date),
           LEAST($3::date, $5::date),
           INTERVAL '1 day'
         ) AS dt
        WHERE dep.college_id = $1
          AND ts.term_id = $6
          AND (ts.effective_from IS NULL OR dt::date >= ts.effective_from)
          AND (ts.retired_on IS NULL OR dt::date < ts.retired_on)
          AND EXTRACT(ISODOW FROM dt::date) = ts.day_of_week
          AND EXTRACT(ISODOW FROM dt::date) BETWEEN 1 AND 6
       ON CONFLICT (timetable_slot_id, session_date) DO NOTHING
       RETURNING id`,
      [
        collegeId,
        startDateStr,
        endDateStr,
        term.start_date,
        term.end_date,
        term.id,
      ],
    );
    totalInserted += insertRes.rowCount ?? 0;
  }

  return totalInserted;
}

/**
 * Materialize lecture sessions for a single date.
 */
export async function ensureLectureSessionsForDate(
  collegeId: number,
  dateStr: string,
): Promise<number> {
  return ensureLectureSessionsForDateRange(collegeId, dateStr, dateStr);
}

// ======================== FACULTY'S LECTURES ========================

export async function getFacultyLectures(
  collegeId: number,
  userId: number,
  options?: { date?: string; isLocked?: boolean },
) {
  // If no date provided, default to current date in YYYY-MM-DD
  const dateStr = options?.date ?? new Date().toISOString().split("T")[0];

  // Materialize any recurring timetable slots for this date before querying
  await ensureLectureSessionsForDate(collegeId, dateStr);

  const { rows } = await pool.query(
    `SELECT ls.id, ls.timetable_slot_id, ls.session_date, ls.status,
            ls.is_locked, ls.locked_at, ls.locked_by,
            ts.period_no, ts.start_time, ts.end_time, ts.room,
            ts.subject_assignment_id,
            su.id AS subject_id, su.code AS subject_code, su.name AS subject_name,
            su.subject_type, su.is_elective,
            sec.id AS section_id, sec.name AS section_name,
            lg.id AS lab_group_id, lg.name AS lab_group_name,
            COUNT(a.id) AS attendance_count,
            COUNT(a.id) FILTER (WHERE a.status = 'present') AS present_count
       FROM lecture_session ls
       JOIN timetable_slot ts     ON ts.id = ls.timetable_slot_id
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN subject su            ON su.id = sa.subject_id
       JOIN faculty f             ON f.id = sa.faculty_id
       JOIN section sec           ON sec.id = sa.section_id
       LEFT JOIN lab_group lg     ON lg.id = sa.lab_group_id
       JOIN department d          ON d.id = su.department_id
       LEFT JOIN attendance a     ON a.lecture_session_id = ls.id
      WHERE d.college_id = $1
        AND f.user_id = $2
        AND ls.session_date = $3::date
        AND ($4::boolean IS NULL OR ls.is_locked = $4)
      GROUP BY ls.id, ts.id, sa.id, su.id, sec.id, lg.id
      ORDER BY ts.period_no ASC, ts.start_time ASC`,
    [collegeId, userId, dateStr, options?.isLocked !== undefined ? options.isLocked : null],
  );
  return rows;
}

// ======================== SESSION DETAILS & ELIGIBLE STUDENTS ========================

export async function getSessionStudents(sessionId: number, collegeId: number, userId?: number) {
  // 1. Get session info
  const sessionRes = await pool.query(
    `SELECT ls.id, ls.session_date, ls.status, ls.is_locked, ls.locked_at, ls.locked_by,
            ts.id AS timetable_slot_id, ts.period_no, ts.start_time, ts.end_time, ts.room,
            sa.id AS subject_assignment_id, sa.faculty_id, sa.term_id,
            sa.section_id, sec.name AS section_name,
            sa.lab_group_id, lg.name AS lab_group_name,
            su.id AS subject_id, su.code AS subject_code, su.name AS subject_name,
            su.subject_type, su.is_elective,
            f.user_id AS faculty_user_id, f.full_name AS faculty_name
       FROM lecture_session ls
       JOIN timetable_slot ts     ON ts.id = ls.timetable_slot_id
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN subject su            ON su.id = sa.subject_id
       JOIN faculty f             ON f.id = ts.faculty_id
       JOIN section sec           ON sec.id = sa.section_id
       LEFT JOIN lab_group lg     ON lg.id = sa.lab_group_id
       JOIN department d          ON d.id = su.department_id
      WHERE ls.id = $1 AND d.college_id = $2
        AND ($3::bigint IS NULL OR academic_write_allowed($3,d.college_id,d.id,f.user_id))`,
    [sessionId, collegeId, userId ?? null],
  );

  if (sessionRes.rows.length === 0) return null;
  const session = sessionRes.rows[0];

  const studentsRes = await pool.query(
    `SELECT s.id, s.roll_no, s.full_name, s.admission_year, s.section_id, s.lab_group_id,
            lg.name AS lab_group_name, a.id AS attendance_id, a.status AS attendance_status, a.marked_at
     FROM lecture_session ls
     LEFT JOIN historical_session_roster hr ON hr.session_id=ls.id
     JOIN LATERAL (
       SELECT r.student_id FROM assignment_roster($2,ls.session_date) r WHERE NOT ls.is_locked
       UNION ALL
       SELECT unnest(COALESCE(ls.roster_student_ids,hr.student_ids)) WHERE ls.is_locked
       UNION ALL
       SELECT a.student_id FROM attendance a WHERE a.lecture_session_id=ls.id AND ls.is_locked AND ls.roster_student_ids IS NULL AND hr.session_id IS NULL
     ) roster ON true
     JOIN student s ON s.id=roster.student_id LEFT JOIN lab_group lg ON lg.id=s.lab_group_id
     LEFT JOIN attendance a ON (a.lecture_session_id,a.student_id)=(ls.id,s.id)
     WHERE ls.id=$1 ORDER BY s.roll_no`,
    [sessionId, session.subject_assignment_id],
  );

  return {
    session,
    students: studentsRes.rows,
  };
}

// ======================== SUBMIT ATTENDANCE ========================

export async function submitAttendance(
  sessionId: number,
  collegeId: number,
  userId: number,
  _userRole: string,
  records: Array<{ student_id: number; status: "present" | "absent" }>,
  lockSession: boolean,
) {
  return academicWrite(async (client) => {
    const session = await lockAttendanceTarget(client, sessionId, collegeId, userId);
    requireOpenAttendance(session);
    const studentIds = records.map((record) => record.student_id);
    if (new Set(studentIds).size !== records.length) {
      throw Object.assign(new Error("Duplicate students in attendance"), { status: 422 });
    }
    await client.query(
      `INSERT INTO attendance (lecture_session_id, student_id, status, marked_at)
       SELECT $1, student_id, status, clock_timestamp()
       FROM unnest($2::bigint[], $3::varchar[]) AS records(student_id,status)
       ON CONFLICT (lecture_session_id, student_id)
       DO UPDATE SET status=EXCLUDED.status, marked_at=EXCLUDED.marked_at`,
      [sessionId, studentIds, records.map((record) => record.status)],
    );
    return {
      message: lockSession ? "Attendance submitted and lecture locked" : "Attendance saved",
      markedCount: records.length,
      session: lockSession ? await finalizeAttendance(client, sessionId, userId) : session,
    };
  });
}

export async function lockSession(sessionId: number, collegeId: number, userId: number, _userRole?: string) {
  return academicWrite(async (client) => {
    const session = await lockAttendanceTarget(client, sessionId, collegeId, userId);
    if (session.is_locked) return session;
    requireOpenAttendance(session);
    return finalizeAttendance(client, sessionId, userId);
  });
}
