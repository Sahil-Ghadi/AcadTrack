import pool from "../config/db";

export type StreakSession = {
  day: string;
  subject_id: number;
  subject_code: string;
  subject_name: string;
  outcome: "present" | "absent" | null;
};

const milestones = [5, 10, 25, 50, 100] as const;

class ConfirmedRun {
  current = 0;
  longest = 0;
  private run = 0;

  add(outcome: StreakSession["outcome"]) {
    if (outcome === null) {
      // Keep the last confirmed count visible, but require a fresh run if a
      // later record is confirmed before this gap is resolved.
      this.run = 0;
      return;
    }
    this.run = outcome === "present" ? this.run + 1 : 0;
    this.current = this.run;
    this.longest = Math.max(this.longest, this.run);
  }
}

type DayCounts = { present: number; absent: number; pending: number };

const emptyDay = (): DayCounts => ({ present: 0, absent: 0, pending: 0 });

// The service supplies rows in scheduled session order. Date arithmetic here
// uses calendar dates, independent of the Node server's local timezone.
export function calculateAttendanceStreaks(sessions: readonly StreakSession[], today: string) {
  const lectures = new ConfirmedRun();
  const teachingDays = new ConfirmedRun();
  const subjects = new Map<number, { code: string; name: string; run: ConfirmedRun }>();
  const days = new Map<string, DayCounts>();
  let finalizedSessions = 0;

  for (const session of sessions) {
    lectures.add(session.outcome);
    let subject = subjects.get(session.subject_id);
    if (!subject) {
      subject = { code: session.subject_code, name: session.subject_name, run: new ConfirmedRun() };
      subjects.set(session.subject_id, subject);
    }
    subject.run.add(session.outcome);

    let day = days.get(session.day);
    if (!day) {
      day = emptyDay();
      days.set(session.day, day);
    }
    day[session.outcome ?? "pending"]++;
    if (session.outcome !== null) finalizedSessions++;
  }

  for (const counts of days.values()) {
    teachingDays.add(counts.absent > 0 ? "absent" : counts.pending > 0 ? null : "present");
  }

  const monday = new Date(`${today}T00:00:00Z`);
  monday.setUTCDate(monday.getUTCDate() - (monday.getUTCDay() + 6) % 7);
  const week = Array.from({ length: 7 }, (_, index) => {
    const date = new Date(monday);
    date.setUTCDate(date.getUTCDate() + index);
    const day = date.toISOString().slice(0, 10);
    return { date: day, upcoming: day > today, ...(days.get(day) ?? emptyDay()) };
  });

  return {
    current_lecture_streak: lectures.current,
    longest_lecture_streak: lectures.longest,
    current_daily_streak: teachingDays.current,
    finalized_sessions: finalizedSessions,
    achievements: milestones.map((sessions) => ({ sessions, earned: lectures.longest >= sessions })),
    next_milestone: milestones.find((sessions) => lectures.longest < sessions) ?? null,
    week,
    subjects: [...subjects].sort(([, a], [, b]) => a.code.localeCompare(b.code)).map(([id, subject]) => ({
      subject_id: id,
      subject_code: subject.code,
      subject_name: subject.name,
      current_streak: subject.run.current,
      longest_streak: subject.run.longest,
    })),
  };
}

export async function getStudentAttendanceStreaks(userId: number, collegeId: number) {
  // Read the materialized teaching schedule only. A missing session can be
  // a holiday or free period, so this read never generates timetable sessions.
  const { rows } = await pool.query<StreakSession & { today: string }>(
    `SELECT CURRENT_DATE::text AS today, history.*
       FROM student s
       JOIN app_user u ON u.id = s.user_id
       LEFT JOIN LATERAL (
         SELECT ls.id, ls.session_date::text AS day, ts.start_time, ts.period_no,
                su.id AS subject_id, su.code AS subject_code, su.name AS subject_name,
                CASE WHEN ls.is_locked AND ls.status = 'held' THEN a.status END AS outcome
           FROM subject_assignment sa
           JOIN subject su ON su.id = sa.subject_id
           JOIN academic_term t ON t.id = sa.term_id AND t.college_id = u.college_id
           JOIN timetable_slot ts ON ts.subject_assignment_id = sa.id
           JOIN lecture_session ls ON ls.timetable_slot_id = ts.id
           LEFT JOIN historical_session_roster hr ON hr.session_id=ls.id
           LEFT JOIN attendance a ON a.lecture_session_id = ls.id AND a.student_id = s.id
          WHERE ls.status <> 'cancelled'
            AND ls.session_date BETWEEN t.start_date AND LEAST(t.end_date, CURRENT_DATE)
            AND (
              (ls.is_locked AND s.id=ANY(COALESCE(ls.roster_student_ids,hr.student_ids)))
              OR (NOT ls.is_locked AND EXISTS (
                SELECT FROM assignment_roster(sa.id,ls.session_date) r WHERE r.student_id=s.id
              ))
              OR (ls.is_locked AND ls.roster_student_ids IS NULL AND hr.session_id IS NULL AND (
                a.id IS NOT NULL OR (
                  -- An unverified gap may interrupt a streak but is never an absence.
                  sa.section_id=s.section_id AND (sa.lab_group_id IS NULL OR sa.lab_group_id=s.lab_group_id)
                  AND ls.session_date>=u.created_at::date
                  AND (NOT su.is_elective OR EXISTS (SELECT FROM elective_enrollment e
                    WHERE (e.student_id,e.subject_id,e.term_id)=(s.id,su.id,sa.term_id)))
                )
              ))
            )
       ) history ON true
      WHERE u.id = $1 AND u.college_id = $2
      ORDER BY history.day, history.start_time, history.period_no, history.id`,
    [userId, collegeId],
  );
  if (rows.length === 0) return null;
  return calculateAttendanceStreaks(rows.filter((row) => row.subject_id != null), rows[0].today);
}
