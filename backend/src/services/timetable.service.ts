import pool from "../config/db";
import { academicWrite } from "./academic-writes";
import { serializeToCsv } from "../utils/csv/csv-serializer";
import {
  ensureLectureSessionsForDate,
  ensureLectureSessionsForDateRange,
} from "./attendance.service";

// ======================== TIMETABLE SLOTS ========================

export async function listSlots(
  collegeId: number,
  options?: {
    termId?: number;
    departmentId?: number;
    facultyId?: number;
    userId?: number;
    studentUserId?: number;
    sectionId?: number;
    dayOfWeek?: number;
    date?: string;
  },
) {
  const { rows } = await pool.query(
    `SELECT ts.id, ts.subject_assignment_id, ts.faculty_id, ts.term_id,
            ts.day_of_week, ts.period_no, ts.start_time, ts.end_time, ts.room,
            sa.subject_id, su.code AS subject_code, su.name AS subject_name, su.subject_type,
            sa.section_id, sec.name AS section_name,
            b.id AS batch_id, b.start_year, b.end_year, p.level AS program_level, p.name AS program_name,
            sa.lab_group_id, lg.name AS lab_group_name,
            f.full_name AS faculty_name, f.employee_code,
            d.id AS department_id, d.name AS department_name,
            t.academic_year, t.term_type
       FROM timetable_slot ts
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN subject su            ON su.id = sa.subject_id
       JOIN faculty f             ON f.id = ts.faculty_id
       JOIN section sec           ON sec.id = sa.section_id
       JOIN batch b               ON b.id = sec.batch_id
       JOIN program p             ON p.id = b.program_id
       LEFT JOIN lab_group lg     ON lg.id = sa.lab_group_id
       JOIN department d          ON d.id = su.department_id
       JOIN academic_term t       ON t.id = ts.term_id
      WHERE d.college_id = $1
        AND (
          ($9::date IS NULL AND ts.retired_on IS NULL)
          OR ($9::date IS NOT NULL AND ts.effective_from <= $9::date AND (ts.retired_on IS NULL OR ts.retired_on > $9::date))
        )
        AND ($2::bigint IS NULL OR ts.term_id = $2)
        AND ($3::bigint IS NULL OR d.id = $3)
        AND ($4::bigint IS NULL OR ts.faculty_id = $4)
        AND ($5::bigint IS NULL OR sa.section_id = $5)
        AND ($6::smallint IS NULL OR ts.day_of_week = $6)
        AND ($7::bigint IS NULL OR f.user_id = $7)
        AND ($8::bigint IS NULL OR EXISTS (
          SELECT 1 FROM student st
          WHERE st.user_id = $8 AND st.section_id = sa.section_id
            AND (sa.lab_group_id IS NULL OR sa.lab_group_id = st.lab_group_id)
        ))
      ORDER BY ts.day_of_week, ts.period_no`,
    [
      collegeId,
      options?.termId ?? null,
      options?.departmentId ?? null,
      options?.facultyId ?? null,
      options?.sectionId ?? null,
      options?.dayOfWeek ?? null,
      options?.userId ?? null,
      options?.studentUserId ?? null,
      options?.date ?? null,
    ],
  );
  return rows;
}

export async function createSlot(
  collegeId: number,
  data: {
    subject_assignment_id: number;
    day_of_week: number;
    period_no: number;
    start_time: string;
    end_time: string;
    room: string;
  },
  departmentIdScope?: number,
) {
  // 1. Verify assignment belongs to this college and fetch assignment details
  const check = await pool.query(
    `SELECT sa.id, sa.faculty_id, sa.term_id, sa.section_id, sa.lab_group_id,
            su.code AS subject_code, sec.name AS section_name,
            f.full_name AS faculty_name, lg.name AS lab_group_name,
            d.id AS department_id
       FROM subject_assignment sa
       JOIN subject su        ON su.id = sa.subject_id
       JOIN department d      ON d.id = su.department_id
       JOIN section sec       ON sec.id = sa.section_id
       JOIN faculty f         ON f.id = sa.faculty_id
       LEFT JOIN lab_group lg ON lg.id = sa.lab_group_id
      WHERE sa.id = $1 AND d.college_id = $2`,
    [data.subject_assignment_id, collegeId],
  );
  if (check.rows.length === 0) {
    throw Object.assign(new Error("Subject assignment not found in this college"), { status: 404 });
  }

  const target = check.rows[0];
  if (departmentIdScope && target.department_id !== departmentIdScope) {
    throw Object.assign(new Error("Cannot schedule slots for another department"), { status: 403 });
  }

  // 2. Application-level interval conflict detection
  // Query all overlapping slots in the same academic term and day of week
  const overlapCheck = await pool.query(
    `SELECT ts.id, ts.room, ts.faculty_id, ts.start_time, ts.end_time,
            sa.section_id, sa.lab_group_id,
            f.full_name AS faculty_name,
            su.code AS subject_code,
            lg.name AS lab_group_name
       FROM timetable_slot ts
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN faculty f             ON f.id = ts.faculty_id
       JOIN subject su            ON su.id = sa.subject_id
       LEFT JOIN lab_group lg     ON lg.id = sa.lab_group_id
      WHERE ts.term_id = $1 AND ts.retired_on IS NULL
        AND ts.day_of_week = $2
        AND ts.start_time < $4::time
        AND ts.end_time > $3::time`,
    [target.term_id, data.day_of_week, data.start_time, data.end_time],
  );

  for (const existing of overlapCheck.rows) {
    const existingStart = String(existing.start_time).slice(0, 5);
    const existingEnd = String(existing.end_time).slice(0, 5);

    // Rule 1: Faculty conflict
    if (Number(existing.faculty_id) === Number(target.faculty_id)) {
      throw Object.assign(
        new Error(
          `Faculty clash: ${existing.faculty_name} is already scheduled from ${existingStart} to ${existingEnd}`,
        ),
        { status: 409 },
      );
    }

    // Rule 2: Room conflict
    if (existing.room.trim().toLowerCase() === data.room.trim().toLowerCase()) {
      throw Object.assign(
        new Error(
          `Room clash: Room ${existing.room} is already occupied from ${existingStart} to ${existingEnd}`,
        ),
        { status: 409 },
      );
    }

    // Rule 3, 4, 5: Section and Lab Group conflicts
    if (Number(existing.section_id) === Number(target.section_id)) {
      // 3a. Both are whole section (lab_group_id is null)
      if (!existing.lab_group_id && !target.lab_group_id) {
        throw Object.assign(
          new Error(
            `Section clash: Section ${target.section_name} is already scheduled for lecture (${existing.subject_code}) from ${existingStart} to ${existingEnd}`,
          ),
          { status: 409 },
        );
      }

      // 3b. Whole section vs lab group
      if (
        (!existing.lab_group_id && target.lab_group_id) ||
        (existing.lab_group_id && !target.lab_group_id)
      ) {
        throw Object.assign(
          new Error(
            `Section clash: Cannot schedule concurrent whole-section lecture and lab group for Section ${target.section_name} from ${existingStart} to ${existingEnd}`,
          ),
          { status: 409 },
        );
      }

      // 3c. Same lab group conflict
      if (
        existing.lab_group_id &&
        target.lab_group_id &&
        Number(existing.lab_group_id) === Number(target.lab_group_id)
      ) {
        throw Object.assign(
          new Error(
            `Lab group clash: Lab Group ${existing.lab_group_name || target.lab_group_name} is already scheduled from ${existingStart} to ${existingEnd}`,
          ),
          { status: 409 },
        );
      }

      // Permitted concurrency: existing.lab_group_id !== target.lab_group_id
      // (concurrent labs in different rooms with different faculty are allowed)
    }
  }

  // 3. Insert slot (Trigger trg_slot_fill and trg_timetable_slot_clash_guard will also validate)
  const { rows } = await pool.query(
    `INSERT INTO timetable_slot (subject_assignment_id, faculty_id, term_id, day_of_week, period_no, start_time, end_time, room, effective_from)
     SELECT sa.id, sa.faculty_id, sa.term_id, $2, $3, $4::time, $5::time, $6, CURRENT_DATE
       FROM subject_assignment sa
      WHERE sa.id = $1
     RETURNING id, subject_assignment_id, faculty_id, term_id, day_of_week, period_no, start_time, end_time, room`,
    [
      data.subject_assignment_id,
      data.day_of_week,
      data.period_no,
      data.start_time,
      data.end_time,
      data.room,
    ],
  );

  const newSlot = rows[0];
  try {
    const termRes = await pool.query(
      `SELECT start_date, end_date FROM academic_term WHERE id = $1`,
      [newSlot.term_id],
    );
    if (termRes.rows.length > 0) {
      await ensureLectureSessionsForDateRange(
        collegeId,
        termRes.rows[0].start_date.toISOString().split("T")[0],
        termRes.rows[0].end_date.toISOString().split("T")[0],
      );
    }
  } catch {}

  return newSlot;
}

export async function updateSlot(
  slotId: number,
  collegeId: number,
  data: {
    subject_assignment_id?: number;
    day_of_week?: number;
    period_no?: number;
    start_time?: string;
    end_time?: string;
    room?: string;
  },
  departmentIdScope?: number,
) {
  return academicWrite(async (client) => {
    const { rows: [slot] } = await client.query(
      `SELECT ts.* FROM timetable_slot ts
       JOIN subject_assignment sa ON sa.id=ts.subject_assignment_id
       JOIN subject su ON su.id=sa.subject_id JOIN department d ON d.id=su.department_id
       WHERE ts.id=$1 AND d.college_id=$2 AND ts.retired_on IS NULL
         AND ($3::bigint IS NULL OR d.id=$3) FOR UPDATE OF ts`,
      [slotId, collegeId, departmentIdScope ?? null],
    );
    if (!slot) throw Object.assign(new Error("Active timetable slot not found"), { status: 404 });
    const { rows: [target] } = await client.query(
      `SELECT sa.id,sa.faculty_id,sa.term_id,t.end_date >= CURRENT_DATE+1 AS can_schedule
       FROM subject_assignment sa JOIN academic_term t ON t.id=sa.term_id
       JOIN subject su ON su.id=sa.subject_id JOIN department d ON d.id=su.department_id
       WHERE sa.id=$1 AND d.college_id=$2 AND ($3::bigint IS NULL OR d.id=$3)`,
      [data.subject_assignment_id ?? slot.subject_assignment_id, collegeId, departmentIdScope ?? null],
    );
    if (!target) throw Object.assign(new Error("Subject assignment outside your scope"), { status: 404 });

    const start = data.start_time ?? slot.start_time.slice(0, 5);
    const end = data.end_time ?? slot.end_time.slice(0, 5);
    const day = data.day_of_week ?? slot.day_of_week;
    const period = data.period_no ?? slot.period_no;
    const room = data.room ?? slot.room;
    if (start >= end) throw Object.assign(new Error("Slot end time must be after start time"), { status: 400 });
    if (target.id === slot.subject_assignment_id && start === slot.start_time.slice(0, 5)
        && end === slot.end_time.slice(0, 5) && day === slot.day_of_week && period === slot.period_no && room === slot.room) {
      return slot;
    }
    if (!target.can_schedule) {
      throw Object.assign(new Error("The replacement would fall after the academic term"), { status: 409 });
    }

    await client.query("UPDATE timetable_slot SET retired_on=CURRENT_DATE+1 WHERE id=$1", [slotId]);
    const { rows } = await client.query(
      `INSERT INTO timetable_slot (subject_assignment_id, faculty_id, term_id,
            day_of_week, period_no, start_time, end_time, room, effective_from)
       VALUES ($1,$2,$3,$4,$5,$6::time,$7::time,$8,CURRENT_DATE+1)
       RETURNING id, subject_assignment_id, faculty_id, term_id, day_of_week, period_no, start_time, end_time, room`,
      [target.id, target.faculty_id, target.term_id, day, period, start, end, room],
    );
    return rows[0];
  });
}

export async function exportSlotsCsv(
  collegeId: number,
  options?: {
    termId?: number;
    departmentId?: number;
    sectionId?: number;
    date?: string;
  },
): Promise<string> {
  // If departmentId is specified, verify it strictly belongs to this authenticated college
  if (options?.departmentId) {
    const deptCheck = await pool.query(
      `SELECT id FROM department WHERE id = $1 AND college_id = $2`,
      [options.departmentId, collegeId],
    );
    if (deptCheck.rows.length === 0) {
      throw Object.assign(new Error("Department not found in this college"), { status: 404 });
    }
  }

  // If termId is specified, verify it strictly belongs to this authenticated college
  if (options?.termId) {
    const termCheck = await pool.query(
      `SELECT id FROM academic_term WHERE id = $1 AND college_id = $2`,
      [options.termId, collegeId],
    );
    if (termCheck.rows.length === 0) {
      throw Object.assign(new Error("Academic term not found in this college"), { status: 404 });
    }
  }
  const { rows } = await pool.query(
    `SELECT ts.id, ts.day_of_week, ts.period_no, ts.start_time, ts.end_time, ts.room,
            su.code AS subject_code, su.name AS subject_name, su.subject_type,
            f.full_name AS faculty_name, f.employee_code,
            d.name AS department_name,
            t.academic_year, t.term_type,
            sec.id AS section_id, sec.name AS section_name,
            lg.name AS lab_group_name
       FROM timetable_slot ts
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN subject su            ON su.id = sa.subject_id
       JOIN faculty f             ON f.id = ts.faculty_id
       JOIN section sec           ON sec.id = sa.section_id
       JOIN batch b               ON b.id = sec.batch_id
       JOIN program p             ON p.id = b.program_id
       LEFT JOIN lab_group lg     ON lg.id = sa.lab_group_id
       JOIN department d          ON d.id = su.department_id
       JOIN academic_term t       ON t.id = ts.term_id
      WHERE d.college_id = $1
        AND (
          ($5::date IS NULL AND ts.retired_on IS NULL)
          OR ($5::date IS NOT NULL AND ts.effective_from <= $5::date AND (ts.retired_on IS NULL OR ts.retired_on > $5::date))
        )
        AND ($2::bigint IS NULL OR ts.term_id = $2)
        AND ($3::bigint IS NULL OR d.id = $3)
        AND ($4::bigint IS NULL OR sa.section_id = $4)
      ORDER BY ts.day_of_week, ts.period_no, sec.name, lg.name NULLS FIRST`,
    [collegeId, options?.termId ?? null, options?.departmentId ?? null, options?.sectionId ?? null, options?.date ?? null],
  );

  const dayNames: Record<number, string> = {
    1: "Monday",
    2: "Tuesday",
    3: "Wednesday",
    4: "Thursday",
    5: "Friday",
    6: "Saturday",
    7: "Sunday",
  };

  const headers = [
    "Subject Code",
    "Subject Name",
    "Subject Type",
    "Faculty Name",
    "Faculty Code",
    "Department",
    "Academic Year",
    "Term Type",
    "Academic Term",
    "Section ID",
    "Section",
    "Lab Group",
    "Day",
    "Period",
    "Start Time",
    "End Time",
    "Room",
  ];

  const csvRows = rows.map((r) => [
    r.subject_code,
    r.subject_name,
    r.subject_type,
    r.faculty_name,
    r.employee_code,
    r.department_name,
    r.academic_year,
    r.term_type,
    `${r.academic_year} ${r.term_type}`,
    r.section_id,
    r.section_name,
    r.lab_group_name ?? "",
    dayNames[r.day_of_week] || String(r.day_of_week),
    r.period_no,
    String(r.start_time).slice(0, 5),
    String(r.end_time).slice(0, 5),
    r.room,
  ]);

  return serializeToCsv(headers, csvRows);
}

export async function deleteSlot(slotId: number, collegeId: number, departmentIdScope?: number) {
  const { rowCount } = await pool.query(
    `DELETE FROM timetable_slot ts
      USING subject_assignment sa, subject su, department d
      WHERE ts.id = $1
        AND sa.id = ts.subject_assignment_id
        AND su.id = sa.subject_id
        AND d.id = su.department_id
        AND d.college_id = $2
        AND ($3::bigint IS NULL OR d.id = $3)`,
    [slotId, collegeId, departmentIdScope ?? null],
  );
  return (rowCount ?? 0) > 0;
}

// ======================== LECTURE SESSIONS ========================

export async function listLectureSessions(
  collegeId: number,
  options?: {
    startDate?: string;
    endDate?: string;
    date?: string;
    facultyId?: number;
    userId?: number;
    sectionId?: number;
    status?: string;
    isLocked?: boolean;
    subjectAssignmentId?: number;
  },
) {
  if (options?.date) {
    await ensureLectureSessionsForDate(collegeId, options.date);
  } else if (options?.startDate && options?.endDate) {
    await ensureLectureSessionsForDateRange(collegeId, options.startDate, options.endDate);
  }

  const { rows } = await pool.query(
    `SELECT ls.id, ls.timetable_slot_id, ls.session_date, ls.status,
            ls.is_locked, ls.locked_at, ls.locked_by,
            ts.day_of_week, ts.period_no, ts.start_time, ts.end_time, ts.room,
            ts.subject_assignment_id,
            sa.subject_id, su.code AS subject_code, su.name AS subject_name, su.subject_type, su.is_elective,
            sa.section_id, sec.name AS section_name,
            b.id AS batch_id, b.start_year, b.end_year, p.level AS program_level, p.name AS program_name,
            sa.lab_group_id, lg.name AS lab_group_name,
            f.id AS faculty_id, f.full_name AS faculty_name, f.employee_code
       FROM lecture_session ls
       JOIN timetable_slot ts     ON ts.id = ls.timetable_slot_id
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN subject su            ON su.id = sa.subject_id
       JOIN faculty f             ON f.id = ts.faculty_id
       JOIN section sec           ON sec.id = sa.section_id
       JOIN batch b               ON b.id = sec.batch_id
       JOIN program p             ON p.id = b.program_id
       LEFT JOIN lab_group lg     ON lg.id = sa.lab_group_id
       JOIN department d          ON d.id = su.department_id
      WHERE d.college_id = $1
        AND ($2::date IS NULL OR ls.session_date >= $2)
        AND ($3::date IS NULL OR ls.session_date <= $3)
        AND ($4::date IS NULL OR ls.session_date = $4)
        AND ($5::bigint IS NULL OR ts.faculty_id = $5)
        AND ($6::bigint IS NULL OR sa.section_id = $6)
        AND ($7::varchar IS NULL OR ls.status = $7)
        AND ($8::boolean IS NULL OR ls.is_locked = $8)
        AND ($9::bigint IS NULL OR sa.id = $9)
        AND ($10::bigint IS NULL OR f.user_id = $10)
      ORDER BY ls.session_date, ts.period_no`,
    [
      collegeId,
      options?.startDate ?? null,
      options?.endDate ?? null,
      options?.date ?? null,
      options?.facultyId ?? null,
      options?.sectionId ?? null,
      options?.status ?? null,
      options?.isLocked !== undefined ? options.isLocked : null,
      options?.subjectAssignmentId ?? null,
      options?.userId ?? null,
    ],
  );
  return rows;
}

export async function generateLectureSessions(
  collegeId: number,
  data: {
    start_date: string;
    end_date: string;
    term_id?: number;
    slot_id?: number;
    section_id?: number;
  },
  departmentIdScope?: number,
) {
  const { rows } = await pool.query(
    `INSERT INTO lecture_session (timetable_slot_id, session_date)
     SELECT ts.id, d::date
       FROM timetable_slot ts
       JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
       JOIN subject su            ON su.id = sa.subject_id
       JOIN department dep        ON dep.id = su.department_id
       JOIN academic_term term    ON term.id = ts.term_id
       CROSS JOIN LATERAL generate_series(
         GREATEST($1::date, term.start_date, ts.effective_from),
         LEAST($2::date, term.end_date, ts.retired_on - 1),
         INTERVAL '1 day') AS d
      WHERE dep.college_id = $3
        AND ($4::bigint IS NULL OR ts.term_id = $4)
        AND ($5::bigint IS NULL OR ts.id = $5)
        AND ($6::bigint IS NULL OR sa.section_id = $6)
        AND ($7::bigint IS NULL OR dep.id = $7)
        AND EXTRACT(ISODOW FROM d::date) = ts.day_of_week
     ON CONFLICT (timetable_slot_id, session_date) DO NOTHING
     RETURNING id, timetable_slot_id, session_date, status, is_locked`,
    [
      data.start_date,
      data.end_date,
      collegeId,
      data.term_id ?? null,
      data.slot_id ?? null,
      data.section_id ?? null,
      departmentIdScope ?? null,
    ],
  );
  return rows;
}

export async function cancelLectureSession(sessionId: number, collegeId: number) {
  // DB trigger `lecture_session_guard` ensures locked lecture cannot be modified
  const { rows } = await pool.query(
    `UPDATE lecture_session ls
        SET status = 'cancelled'
       FROM timetable_slot ts, subject_assignment sa, subject su, department d
      WHERE ls.id = $1
        AND ts.id = ls.timetable_slot_id
        AND sa.id = ts.subject_assignment_id
        AND su.id = sa.subject_id
        AND d.id = su.department_id
        AND d.college_id = $2
      RETURNING ls.id, ls.timetable_slot_id, ls.session_date, ls.status, ls.is_locked`,
    [sessionId, collegeId],
  );
  return rows[0] || null;
}
