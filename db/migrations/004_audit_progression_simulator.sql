-- =====================================================================
-- Migration 004: Time-Travel Audit Log, Student Progression, and
--                Academic Threshold What-If Simulator
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 1. Time-Travel Audit Log (JSONB + txid_current() + GIN indexes)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS audit_log (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    txid           bigint NOT NULL DEFAULT txid_current(),
    table_name     text NOT NULL,
    record_id      bigint NOT NULL,
    action         varchar(10) NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
    actor_user_id  bigint REFERENCES app_user(id),
    old_data       jsonb,
    new_data       jsonb,
    changed_at     timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ix_audit_log_table_time ON audit_log (table_name, changed_at DESC);
CREATE INDEX IF NOT EXISTS ix_audit_log_actor      ON audit_log (actor_user_id, changed_at DESC);
CREATE INDEX IF NOT EXISTS ix_audit_log_txid       ON audit_log (txid);
CREATE INDEX IF NOT EXISTS ix_audit_log_old_gin    ON audit_log USING gin (old_data);
CREATE INDEX IF NOT EXISTS ix_audit_log_new_gin    ON audit_log USING gin (new_data);

CREATE OR REPLACE FUNCTION trg_audit_log() RETURNS trigger AS $$
DECLARE
    v_actor   bigint;
    v_old     jsonb;
    v_new     jsonb;
    v_rec_id  bigint;
BEGIN
    v_actor := NULLIF(current_setting('acadtrack.actor_id', true), '')::bigint;

    IF TG_OP = 'INSERT' THEN
        v_new := to_jsonb(NEW);
        v_rec_id := NEW.id;
    ELSIF TG_OP = 'UPDATE' THEN
        v_old := to_jsonb(OLD);
        v_new := to_jsonb(NEW);
        IF v_old = v_new THEN
            RETURN NEW;
        END IF;
        v_rec_id := NEW.id;
    ELSIF TG_OP = 'DELETE' THEN
        v_old := to_jsonb(OLD);
        v_rec_id := OLD.id;
    END IF;

    INSERT INTO audit_log (txid, table_name, record_id, action, actor_user_id, old_data, new_data)
    VALUES (txid_current(), TG_TABLE_NAME, v_rec_id, TG_OP, v_actor, v_old, v_new);

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS audit_marks           ON marks;
DROP TRIGGER IF EXISTS audit_attendance      ON attendance;
DROP TRIGGER IF EXISTS audit_lecture_session ON lecture_session;
DROP TRIGGER IF EXISTS audit_settings        ON settings;
DROP TRIGGER IF EXISTS audit_student         ON student;

CREATE TRIGGER audit_marks
    AFTER INSERT OR UPDATE OR DELETE ON marks
    FOR EACH ROW EXECUTE FUNCTION trg_audit_log();

CREATE TRIGGER audit_attendance
    AFTER INSERT OR UPDATE OR DELETE ON attendance
    FOR EACH ROW EXECUTE FUNCTION trg_audit_log();

CREATE TRIGGER audit_lecture_session
    AFTER INSERT OR UPDATE OR DELETE ON lecture_session
    FOR EACH ROW EXECUTE FUNCTION trg_audit_log();

CREATE TRIGGER audit_settings
    AFTER INSERT OR UPDATE OR DELETE ON settings
    FOR EACH ROW EXECUTE FUNCTION trg_audit_log();

CREATE TRIGGER audit_student
    AFTER INSERT OR UPDATE OR DELETE ON student
    FOR EACH ROW EXECUTE FUNCTION trg_audit_log();

-- ---------------------------------------------------------------------
-- 2. Student Progression with Preserved Term Membership History
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS student_term_membership (
    id                        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id                bigint NOT NULL REFERENCES student(id),
    term_id                   bigint NOT NULL REFERENCES academic_term(id),
    section_id                bigint NOT NULL REFERENCES section(id),
    lab_group_id              bigint,
    promoted_from_section_id  bigint REFERENCES section(id),
    promoted_at               timestamptz NOT NULL DEFAULT now(),
    promoted_by               bigint REFERENCES app_user(id),
    FOREIGN KEY (lab_group_id, section_id) REFERENCES lab_group (id, section_id),
    UNIQUE (student_id, term_id)
);

CREATE INDEX IF NOT EXISTS ix_stm_term_section ON student_term_membership (term_id, section_id);

DROP TRIGGER IF EXISTS audit_student_term_membership ON student_term_membership;
CREATE TRIGGER audit_student_term_membership
    AFTER INSERT OR UPDATE OR DELETE ON student_term_membership
    FOR EACH ROW EXECUTE FUNCTION trg_audit_log();

-- Backfill current-term membership for existing students (idempotent)
INSERT INTO student_term_membership (student_id, term_id, section_id, lab_group_id)
SELECT st.id, t.id, st.section_id, st.lab_group_id
FROM student st
JOIN section sec ON sec.id = st.section_id
JOIN batch b ON b.id = sec.batch_id
JOIN program p ON p.id = b.program_id
JOIN department d ON d.id = p.department_id
JOIN academic_term t ON t.college_id = d.college_id AND t.is_current = true
ON CONFLICT (student_id, term_id) DO NOTHING;

CREATE OR REPLACE FUNCTION fn_preview_student_progression(
    p_college_id      bigint,
    p_from_section_id bigint,
    p_to_section_id   bigint,
    p_target_term_id  bigint
) RETURNS TABLE (
    student_id            bigint,
    roll_no               varchar,
    full_name             varchar,
    from_section_id       bigint,
    from_lab_group_id     bigint,
    from_lab_group_name   varchar,
    to_section_id         bigint,
    to_lab_group_id       bigint,
    to_lab_group_name     varchar,
    already_in_target_term boolean
) LANGUAGE sql STABLE AS $$
    SELECT st.id AS student_id,
           st.roll_no,
           st.full_name,
           st.section_id AS from_section_id,
           st.lab_group_id AS from_lab_group_id,
           lg_from.name AS from_lab_group_name,
           p_to_section_id AS to_section_id,
           lg_to.id AS to_lab_group_id,
           lg_to.name AS to_lab_group_name,
           EXISTS (
               SELECT 1 FROM student_term_membership stm
               WHERE stm.student_id = st.id AND stm.term_id = p_target_term_id
           ) AS already_in_target_term
    FROM student st
    JOIN section sec_from ON sec_from.id = st.section_id
    JOIN batch b_from ON b_from.id = sec_from.batch_id
    JOIN program p_from ON p_from.id = b_from.program_id
    JOIN department d_from ON d_from.id = p_from.department_id
    LEFT JOIN lab_group lg_from ON lg_from.id = st.lab_group_id
    LEFT JOIN lab_group lg_to
           ON lg_to.section_id = p_to_section_id
          AND lg_from.name IS NOT NULL
          AND lg_to.name = lg_from.name
    WHERE st.section_id = p_from_section_id
      AND d_from.college_id = p_college_id
      AND EXISTS (
          SELECT 1
          FROM section sec_to
          JOIN batch b_to ON b_to.id = sec_to.batch_id
          JOIN program p_to ON p_to.id = b_to.program_id
          JOIN department d_to ON d_to.id = p_to.department_id
          WHERE sec_to.id = p_to_section_id AND d_to.college_id = p_college_id
      )
      AND EXISTS (
          SELECT 1 FROM academic_term t
          WHERE t.id = p_target_term_id AND t.college_id = p_college_id
      )
    ORDER BY st.roll_no;
$$;

CREATE OR REPLACE FUNCTION fn_apply_student_progression(
    p_college_id      bigint,
    p_from_section_id bigint,
    p_to_section_id   bigint,
    p_target_term_id  bigint,
    p_actor_user_id   bigint
) RETURNS TABLE (
    moved_count int,
    txid        bigint
) LANGUAGE plpgsql AS $$
DECLARE
    v_moved int := 0;
    v_row   record;
BEGIN
    IF p_from_section_id = p_to_section_id THEN
        RAISE EXCEPTION 'Source and target sections must be different';
    END IF;

    IF p_actor_user_id IS NOT NULL THEN
        PERFORM set_config('acadtrack.actor_id', p_actor_user_id::text, true);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM section s
        JOIN batch b ON b.id = s.batch_id
        JOIN program p ON p.id = b.program_id
        JOIN department d ON d.id = p.department_id
        WHERE s.id = p_from_section_id AND d.college_id = p_college_id
    ) THEN
        RAISE EXCEPTION 'Source section % not found in college %', p_from_section_id, p_college_id;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM section s
        JOIN batch b ON b.id = s.batch_id
        JOIN program p ON p.id = b.program_id
        JOIN department d ON d.id = p.department_id
        WHERE s.id = p_to_section_id AND d.college_id = p_college_id
    ) THEN
        RAISE EXCEPTION 'Target section % not found in college %', p_to_section_id, p_college_id;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM academic_term WHERE id = p_target_term_id AND college_id = p_college_id
    ) THEN
        RAISE EXCEPTION 'Target academic term % not found in college %', p_target_term_id, p_college_id;
    END IF;

    FOR v_row IN
        SELECT * FROM fn_preview_student_progression(p_college_id, p_from_section_id, p_to_section_id, p_target_term_id)
    LOOP
        UPDATE student
        SET section_id = p_to_section_id,
            lab_group_id = v_row.to_lab_group_id
        WHERE id = v_row.student_id;

        INSERT INTO student_term_membership (
            student_id, term_id, section_id, lab_group_id, promoted_from_section_id, promoted_by
        )
        VALUES (
            v_row.student_id, p_target_term_id, p_to_section_id, v_row.to_lab_group_id, p_from_section_id, p_actor_user_id
        )
        ON CONFLICT (student_id, term_id)
        DO UPDATE SET
            section_id = EXCLUDED.section_id,
            lab_group_id = EXCLUDED.lab_group_id,
            promoted_from_section_id = EXCLUDED.promoted_from_section_id,
            promoted_at = now(),
            promoted_by = EXCLUDED.promoted_by;

        v_moved := v_moved + 1;
    END LOOP;

    RETURN QUERY SELECT v_moved, txid_current();
END;
$$;

-- ---------------------------------------------------------------------
-- 3. Academic Threshold "What-If" Simulator
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_simulate_threshold_by_dept(
    p_college_id         bigint,
    p_proposed_threshold numeric
) RETURNS TABLE (
    department_id            bigint,
    department_code          varchar,
    department_name          varchar,
    total_enrollments        bigint,
    current_threshold        numeric,
    proposed_threshold       numeric,
    current_eligible_count   bigint,
    proposed_eligible_count  bigint,
    net_change               bigint
) LANGUAGE sql STABLE AS $$
    SELECT d.id AS department_id,
           d.code AS department_code,
           d.name AS department_name,
           COUNT(*)::bigint AS total_enrollments,
           MAX(v.attendance_threshold) AS current_threshold,
           p_proposed_threshold AS proposed_threshold,
           COUNT(*) FILTER (WHERE v.is_eligible)::bigint AS current_eligible_count,
           COUNT(*) FILTER (WHERE v.attendance_pct >= p_proposed_threshold)::bigint AS proposed_eligible_count,
           (COUNT(*) FILTER (WHERE v.attendance_pct >= p_proposed_threshold)
            - COUNT(*) FILTER (WHERE v.is_eligible))::bigint AS net_change
    FROM v_attendance_summary v
    JOIN subject su ON su.id = v.subject_id
    JOIN department d ON d.id = su.department_id
    WHERE d.college_id = p_college_id
    GROUP BY d.id, d.code, d.name
    ORDER BY d.code;
$$;

CREATE OR REPLACE FUNCTION fn_simulate_threshold_affected_students(
    p_college_id         bigint,
    p_proposed_threshold numeric,
    p_department_id      bigint DEFAULT NULL
) RETURNS TABLE (
    student_id        bigint,
    roll_no           varchar,
    full_name         varchar,
    department_code   varchar,
    subject_code      varchar,
    subject_name      varchar,
    attendance_pct    numeric,
    current_eligible  boolean,
    proposed_eligible boolean,
    impact            text
) LANGUAGE sql STABLE AS $$
    SELECT st.id AS student_id,
           st.roll_no,
           st.full_name,
           d.code AS department_code,
           su.code AS subject_code,
           su.name AS subject_name,
           v.attendance_pct,
           v.is_eligible AS current_eligible,
           (v.attendance_pct >= p_proposed_threshold) AS proposed_eligible,
           CASE
               WHEN v.is_eligible AND v.attendance_pct < p_proposed_threshold THEN 'becomes_ineligible'
               ELSE 'becomes_eligible'
           END AS impact
    FROM v_attendance_summary v
    JOIN student st ON st.id = v.student_id
    JOIN subject su ON su.id = v.subject_id
    JOIN department d ON d.id = su.department_id
    WHERE d.college_id = p_college_id
      AND (p_department_id IS NULL OR d.id = p_department_id)
      AND v.is_eligible IS DISTINCT FROM (v.attendance_pct >= p_proposed_threshold)
    ORDER BY d.code, st.roll_no, su.code;
$$;

-- ---------------------------------------------------------------------
-- 4. Include pre-migration locked attendance rows in v_attendance_summary
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_attendance_summary AS
WITH outcomes AS (
    SELECT r.student_id, ts.subject_assignment_id, a.status, true AS verified
    FROM lecture_session ls JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
    CROSS JOIN LATERAL unnest(ls.roster_student_ids) r(student_id)
    LEFT JOIN attendance a ON (a.lecture_session_id,a.student_id)=(ls.id,r.student_id)
    WHERE ls.status='held' AND ls.is_locked AND ls.roster_student_ids IS NOT NULL
    UNION ALL
    SELECT r.student_id, ts.subject_assignment_id, a.status, true
    FROM historical_session_roster h JOIN lecture_session ls ON ls.id=h.session_id
    JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
    CROSS JOIN LATERAL unnest(h.student_ids) r(student_id)
    LEFT JOIN attendance a ON (a.lecture_session_id,a.student_id)=(ls.id,r.student_id)
    UNION ALL
    SELECT a.student_id, ts.subject_assignment_id, a.status, false
    FROM attendance a JOIN lecture_session ls ON ls.id=a.lecture_session_id
    JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
    WHERE ls.status='held' AND ls.is_locked AND ls.roster_student_ids IS NULL
      AND NOT EXISTS (SELECT FROM historical_session_roster h WHERE h.session_id=ls.id)
)
SELECT o.student_id, o.subject_assignment_id, sa.subject_id,
    count(*) AS total_lectures,
    count(*) FILTER (WHERE o.status='present') AS present_count,
    CASE WHEN count(*) FILTER (WHERE o.status IS NULL)=0
         THEN round(100.0*count(*) FILTER (WHERE o.status='present')/nullif(count(*),0),2) END AS attendance_pct,
    st.attendance_threshold,
    CASE WHEN count(*) FILTER (WHERE o.status IS NULL)=0
         THEN 100.0*count(*) FILTER (WHERE o.status='present')>=st.attendance_threshold*count(*) END AS is_eligible,
    count(*) FILTER (WHERE o.verified AND o.status IS NULL) AS missing_count,
    count(*) FILTER (WHERE NOT o.verified) AS legacy_recorded_count,
    count(*) FILTER (WHERE NOT o.verified AND o.status='present') AS legacy_present_count
FROM outcomes o JOIN subject_assignment sa ON sa.id=o.subject_assignment_id
JOIN academic_term t ON t.id=sa.term_id JOIN settings st ON st.college_id=t.college_id
GROUP BY o.student_id,o.subject_assignment_id,sa.subject_id,st.attendance_threshold;

COMMIT;
