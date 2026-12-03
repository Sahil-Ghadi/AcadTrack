import assert from "node:assert/strict";
import test from "node:test";
import { calculateAttendanceStreaks, type StreakSession } from "../src/services/streaks.service";

function session(day: string, outcome: StreakSession["outcome"], subject = 1): StreakSession {
  return { day, outcome, subject_id: subject, subject_code: `S${subject}`, subject_name: `Subject ${subject}` };
}

test("pending sessions hold the last count but cannot bridge finalized runs", () => {
  const rows = [
    session("2026-11-16", "present"),
    session("2026-11-16", null),
    session("2026-11-18", "present", 2),
    session("2026-11-19", "present"),
    session("2026-11-20", null),
  ];
  const result = calculateAttendanceStreaks(rows, "2026-11-20");
  assert.equal(result.current_lecture_streak, 2);
  assert.equal(result.longest_lecture_streak, 2);
  assert.equal(result.current_daily_streak, 2);
  assert.deepEqual(result.subjects.map((s) => s.current_streak), [1, 1]);
  assert.deepEqual(result.week[1], {
    date: "2026-11-17", upcoming: false, pending: 0, present: 0, absent: 0,
  });
  assert.equal(result.week[4].pending, 1);

  rows[1].outcome = "present";
  const finalized = calculateAttendanceStreaks(rows, "2026-11-20");
  assert.equal(finalized.current_lecture_streak, 4);
  assert.equal(finalized.current_daily_streak, 3);
  assert.deepEqual(finalized.subjects.map((s) => s.current_streak), [3, 1]);
});

test("an absence resets the active streak and preserves earned achievements", () => {
  const attended = Array.from({ length: 10 }, () => session("2026-11-16", "present"));
  const result = calculateAttendanceStreaks([
    ...attended, session("2026-11-18", "absent"), session("2026-11-18", null),
  ], "2026-11-19");
  assert.equal(result.current_lecture_streak, 0);
  assert.equal(result.current_daily_streak, 0);
  assert.equal(result.longest_lecture_streak, 10);
  assert.deepEqual(result.achievements.filter((a) => a.earned).map((a) => a.sessions), [5, 10]);
  assert.equal(result.next_milestone, 25);
});
