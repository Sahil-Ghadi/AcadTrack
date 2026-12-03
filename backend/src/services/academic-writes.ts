import type { PoolClient } from "pg";
import pool from "../config/db";

export async function academicWrite<T>(operation: (client: PoolClient) => Promise<T>): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await operation(client);
    await client.query("COMMIT");
    return result;
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

export async function setAcademicActor(client: PoolClient, userId: number) {
  await client.query("SELECT set_config('acadtrack.actor_id', $1, true)", [String(userId)]);
}

export async function lockAttendanceTarget(client: PoolClient, sessionId: number, collegeId: number, userId: number) {
  const { rows: [session] } = await client.query(
    `SELECT ls.id, ls.status, ls.is_locked, ls.timetable_slot_id, ls.session_date, ls.locked_by, ls.locked_at,
            academic_write_allowed($3, d.college_id, d.id, f.user_id) AS authorized,
            ls.session_date BETWEEN t.start_date AND t.end_date AS in_term
     FROM lecture_session ls JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
     JOIN subject_assignment sa ON sa.id=ts.subject_assignment_id
     JOIN subject su ON su.id=sa.subject_id JOIN department d ON d.id=su.department_id
     JOIN faculty f ON f.id=sa.faculty_id JOIN academic_term t ON t.id=sa.term_id
     WHERE ls.id=$1 AND d.college_id=$2 FOR UPDATE OF ls`,
    [sessionId, collegeId, userId],
  );
  if (!session) throw Object.assign(new Error("Lecture session not found"), { status: 404 });
  if (!session.authorized) throw Object.assign(new Error("Lecture session outside your scope"), { status: 403 });
  await setAcademicActor(client, userId);
  await client.query("SELECT pg_advisory_xact_lock_shared(771325, 1)");
  return session;
}

export function requireOpenAttendance(session: { is_locked: boolean; status: string; in_term: boolean }) {
  if (session.is_locked || session.status === "cancelled" || !session.in_term) {
    throw Object.assign(new Error("Session is finalized, cancelled, or outside its academic term"), { status: 409 });
  }
}

export async function finalizeAttendance(client: PoolClient, sessionId: number, userId: number) {
  const { rows } = await client.query(
    `UPDATE lecture_session SET is_locked=true, locked_by=$2 WHERE id=$1
      RETURNING id, timetable_slot_id, session_date, status, is_locked, locked_at, locked_by`,
    [sessionId, userId],
  );
  return rows[0];
}
