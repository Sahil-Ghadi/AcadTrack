BEGIN;

-- The migration records current enrollment prospectively. Earlier rosters need
-- dated evidence. Account creation and the current section are not that evidence.
CREATE TABLE student_roster_history (
    student_id bigint NOT NULL REFERENCES student(id),
    section_id bigint NOT NULL REFERENCES section(id),
    lab_group_id bigint,
    valid_from date NOT NULL,
    valid_until date,
    PRIMARY KEY (student_id, valid_from),
    FOREIGN KEY (lab_group_id, section_id) REFERENCES lab_group(id, section_id),
    CHECK (valid_until IS NULL OR valid_until > valid_from)
);
CREATE UNIQUE INDEX uq_current_student_roster ON student_roster_history(student_id) WHERE valid_until IS NULL;
CREATE INDEX ix_student_roster_section ON student_roster_history(section_id, valid_from);
INSERT INTO student_roster_history (student_id, section_id, lab_group_id, valid_from)
SELECT id, section_id, lab_group_id, CURRENT_DATE FROM student;

CREATE TABLE elective_roster_history (
    student_id bigint NOT NULL REFERENCES student(id),
    subject_id bigint NOT NULL REFERENCES subject(id),
    term_id bigint NOT NULL REFERENCES academic_term(id),
    valid_from date NOT NULL,
    valid_until date,
    PRIMARY KEY (student_id, subject_id, term_id, valid_from),
    CHECK (valid_until IS NULL OR valid_until > valid_from)
);
CREATE UNIQUE INDEX uq_current_elective_roster ON elective_roster_history(student_id, subject_id, term_id) WHERE valid_until IS NULL;
INSERT INTO elective_roster_history (student_id, subject_id, term_id, valid_from)
SELECT student_id, subject_id, term_id, CURRENT_DATE FROM elective_enrollment;

CREATE OR REPLACE FUNCTION record_student_roster() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(771325, 1);
    IF TG_OP = 'UPDATE' THEN
        DELETE FROM student_roster_history WHERE student_id = OLD.id AND valid_from = CURRENT_DATE;
        UPDATE student_roster_history SET valid_until = CURRENT_DATE
        WHERE student_id = OLD.id AND valid_until IS NULL;
    END IF;
    INSERT INTO student_roster_history VALUES (NEW.id, NEW.section_id, NEW.lab_group_id, CURRENT_DATE, NULL);
    RETURN NEW;
END $$;
CREATE TRIGGER student_roster_insert AFTER INSERT ON student FOR EACH ROW EXECUTE FUNCTION record_student_roster();
CREATE TRIGGER student_roster_move AFTER UPDATE OF section_id, lab_group_id ON student FOR EACH ROW
WHEN ((OLD.section_id, OLD.lab_group_id) IS DISTINCT FROM (NEW.section_id, NEW.lab_group_id))
EXECUTE FUNCTION record_student_roster();

CREATE OR REPLACE FUNCTION record_elective_roster() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(771325, 1);
    IF TG_OP = 'DELETE' THEN
        DELETE FROM elective_roster_history
        WHERE (student_id, subject_id, term_id, valid_from) = (OLD.student_id, OLD.subject_id, OLD.term_id, CURRENT_DATE);
        UPDATE elective_roster_history SET valid_until = CURRENT_DATE
        WHERE (student_id, subject_id, term_id) = (OLD.student_id, OLD.subject_id, OLD.term_id) AND valid_until IS NULL;
        RETURN OLD;
    END IF;
    INSERT INTO elective_roster_history VALUES (NEW.student_id, NEW.subject_id, NEW.term_id, CURRENT_DATE, NULL);
    RETURN NEW;
END $$;
CREATE TRIGGER elective_roster_change AFTER INSERT OR DELETE ON elective_enrollment FOR EACH ROW EXECUTE FUNCTION record_elective_roster();

ALTER TABLE timetable_slot ADD COLUMN effective_from date, ADD COLUMN retired_on date,
    ADD CHECK (effective_from IS NULL OR retired_on IS NULL OR retired_on >= effective_from);
-- Preserve existing keys for active slots and allow the next version of a slot.
ALTER TABLE timetable_slot DROP CONSTRAINT timetable_slot_term_id_day_of_week_period_no_room_key,
    DROP CONSTRAINT timetable_slot_term_id_day_of_week_period_no_faculty_id_key;
CREATE UNIQUE INDEX uq_active_slot_room ON timetable_slot(term_id, day_of_week, period_no, room) WHERE retired_on IS NULL;
CREATE UNIQUE INDEX uq_active_slot_faculty ON timetable_slot(term_id, day_of_week, period_no, faculty_id) WHERE retired_on IS NULL;

ALTER TABLE lecture_session ADD COLUMN roster_student_ids bigint[];

-- A privileged maintainer may attest a historical roster with external evidence.
-- This records applicability only. It cannot change the locked lecture or attendance.
CREATE TABLE historical_session_roster (
    session_id bigint PRIMARY KEY REFERENCES lecture_session(id),
    student_ids bigint[] NOT NULL CHECK (cardinality(student_ids)>0),
    evidence_reference text NOT NULL CHECK (length(btrim(evidence_reference))>0),
    verified_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    verified_by name NOT NULL DEFAULT current_user
);
CREATE OR REPLACE FUNCTION validate_historical_roster() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (
        SELECT FROM lecture_session ls JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
        JOIN academic_term t ON t.id=ts.term_id
        WHERE ls.id=NEW.session_id AND ls.is_locked AND ls.status='held'
          AND ls.roster_student_ids IS NULL AND ls.session_date BETWEEN t.start_date AND t.end_date
          AND NOT EXISTS (
              SELECT FROM unnest(NEW.student_ids) r(student_id)
              LEFT JOIN student s ON s.id=r.student_id LEFT JOIN app_user u ON u.id=s.user_id
              WHERE u.college_id IS DISTINCT FROM t.college_id
          )
          AND NOT EXISTS (SELECT FROM attendance a WHERE a.lecture_session_id=ls.id
              AND NOT (a.student_id=ANY(NEW.student_ids)))
    ) OR cardinality(NEW.student_ids) <> (SELECT count(DISTINCT id) FROM unnest(NEW.student_ids) r(id)) THEN
        RAISE EXCEPTION 'Historical roster requires same-college students and all documented participants' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER historical_roster_guard BEFORE INSERT OR UPDATE ON historical_session_roster
FOR EACH ROW EXECUTE FUNCTION validate_historical_roster();

CREATE INDEX ix_slot_assignment ON timetable_slot(subject_assignment_id);
CREATE INDEX ix_held_session_slot ON lecture_session(timetable_slot_id) WHERE status = 'held' AND is_locked;

CREATE OR REPLACE FUNCTION assignment_roster(assignment_id bigint, session_day date)
RETURNS TABLE(student_id bigint) LANGUAGE sql STABLE AS $$
    SELECT r.student_id
    FROM subject_assignment sa JOIN subject su ON su.id=sa.subject_id
    JOIN student_roster_history r ON r.section_id=sa.section_id
      AND (sa.lab_group_id IS NULL OR r.lab_group_id=sa.lab_group_id)
    WHERE sa.id=assignment_id AND r.valid_from<=session_day
      AND (r.valid_until IS NULL OR r.valid_until>session_day)
      AND (NOT su.is_elective OR EXISTS (
          SELECT FROM elective_roster_history e
          WHERE (e.student_id,e.subject_id,e.term_id)=(r.student_id,sa.subject_id,sa.term_id)
            AND e.valid_from<=session_day AND (e.valid_until IS NULL OR e.valid_until>session_day)
      ));
$$;

CREATE OR REPLACE FUNCTION guard_session_identity() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE slot timetable_slot%ROWTYPE;
BEGIN
    IF TG_OP = 'INSERT' THEN
        SELECT * INTO STRICT slot FROM timetable_slot WHERE id=NEW.timetable_slot_id FOR SHARE;
        PERFORM FROM academic_term WHERE id=slot.term_id FOR SHARE;
        IF NOT EXISTS (SELECT FROM academic_term t WHERE t.id=slot.term_id AND NEW.session_date BETWEEN t.start_date AND t.end_date)
           OR extract(isodow FROM NEW.session_date)<>slot.day_of_week
           OR NEW.session_date<slot.effective_from OR NEW.session_date>=slot.retired_on THEN
            RAISE EXCEPTION 'Session date is outside the timetable or academic term' USING ERRCODE='23514';
        END IF;
        IF NEW.is_locked OR NEW.status='held' OR NEW.roster_student_ids IS NOT NULL THEN
            RAISE EXCEPTION 'Create a scheduled session before finalizing it' USING ERRCODE='23514';
        END IF;
    ELSIF TG_OP = 'DELETE' THEN
        IF OLD.is_locked THEN
            RAISE EXCEPTION 'Locked sessions cannot be deleted' USING ERRCODE='23514';
        END IF;
        RETURN OLD;
    ELSE
        IF (NEW.id,NEW.timetable_slot_id,NEW.session_date) IS DISTINCT FROM (OLD.id,OLD.timetable_slot_id,OLD.session_date) THEN
            RAISE EXCEPTION 'Session identity cannot be changed' USING ERRCODE='23514';
        END IF;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER session_identity_guard BEFORE INSERT OR UPDATE OR DELETE ON lecture_session
FOR EACH ROW EXECUTE FUNCTION guard_session_identity();

CREATE OR REPLACE FUNCTION trg_lecture_session_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    roster bigint[];
    target record;
BEGIN
    IF OLD.is_locked THEN
        IF NEW IS DISTINCT FROM OLD THEN
            RAISE EXCEPTION 'Locked session cannot be changed' USING ERRCODE='23514';
        END IF;
        RETURN OLD;
    END IF;
    IF NOT NEW.is_locked THEN
        IF NEW.status='held' OR NEW.roster_student_ids IS NOT NULL OR NEW.locked_at IS NOT NULL OR NEW.locked_by IS NOT NULL THEN
            RAISE EXCEPTION 'Held attendance must be finalized' USING ERRCODE='23514';
        END IF;
        RETURN NEW;
    END IF;
    PERFORM pg_advisory_xact_lock_shared(771325, 1);
    SELECT sa.id, f.user_id, d.id AS department_id, d.college_id INTO STRICT target
    FROM timetable_slot ts JOIN subject_assignment sa ON sa.id=ts.subject_assignment_id
    JOIN faculty f ON f.id=sa.faculty_id JOIN subject su ON su.id=sa.subject_id JOIN department d ON d.id=su.department_id
    JOIN academic_term t ON t.id=sa.term_id
    WHERE ts.id=OLD.timetable_slot_id AND OLD.session_date BETWEEN t.start_date AND t.end_date;
    IF OLD.status='cancelled' OR NEW.status='cancelled' THEN
        RAISE EXCEPTION 'A cancelled session cannot be locked' USING ERRCODE='23514';
    END IF;
    PERFORM assert_academic_actor(target.college_id, target.department_id, target.user_id);
    IF current_user='acadtrack_app' AND NEW.locked_by IS DISTINCT FROM
        nullif(current_setting('acadtrack.actor_id',true),'')::bigint THEN
        RAISE EXCEPTION 'Lock actor must match the request' USING ERRCODE='42501';
    END IF;
    IF NOT EXISTS (SELECT FROM app_user u WHERE u.id=NEW.locked_by AND u.college_id=target.college_id
        AND (u.role='college_admin' OR (u.role='dept_admin' AND u.department_id=target.department_id)
            OR (u.role='faculty' AND u.id=target.user_id))) THEN
        RAISE EXCEPTION 'Invalid actor for session finalization' USING ERRCODE='23514';
    END IF;
    SELECT array_agg(r.student_id ORDER BY r.student_id) INTO roster
    FROM assignment_roster(target.id, OLD.session_date) r;
    IF roster IS NULL OR roster IS DISTINCT FROM (
        SELECT array_agg(a.student_id ORDER BY a.student_id) FROM attendance a WHERE a.lecture_session_id=OLD.id
    ) THEN
        RAISE EXCEPTION 'Finalization requires a complete verified attendance roster' USING ERRCODE='23514';
    END IF;
    NEW.status := 'held';
    NEW.locked_at := clock_timestamp();
    NEW.roster_student_ids := roster;
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION trg_attendance_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE target record;
BEGIN
    -- All entry paths lock the session before touching its attendance rows.
    IF TG_OP = 'UPDATE' AND (NEW.lecture_session_id, NEW.student_id)
        IS DISTINCT FROM (OLD.lecture_session_id, OLD.student_id) THEN
        RAISE EXCEPTION 'Attendance session and student cannot be reassigned' USING ERRCODE='23514';
    END IF;
    SELECT ls.is_locked, ls.status, ls.session_date, ts.subject_assignment_id, t.start_date, t.end_date, f.user_id, d.id AS dept_id, d.college_id
    INTO STRICT target FROM lecture_session ls JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
        JOIN academic_term t ON t.id=ts.term_id
        JOIN subject_assignment sa ON sa.id=ts.subject_assignment_id
        JOIN faculty f ON f.id=sa.faculty_id JOIN subject su ON su.id=sa.subject_id
        JOIN department d ON d.id=su.department_id
    WHERE ls.id=CASE WHEN TG_OP='DELETE' THEN OLD.lecture_session_id ELSE NEW.lecture_session_id END
    FOR UPDATE OF ls;
    IF target.is_locked THEN
        RAISE EXCEPTION 'Attendance is locked' USING ERRCODE='23514';
    END IF;
    PERFORM assert_academic_actor(target.college_id,target.dept_id,target.user_id);
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    PERFORM pg_advisory_xact_lock_shared(771325, 1);
    IF target.status='cancelled' OR target.session_date NOT BETWEEN target.start_date AND target.end_date
        OR NOT EXISTS (SELECT FROM assignment_roster(target.subject_assignment_id, target.session_date) r WHERE r.student_id=NEW.student_id) THEN
        RAISE EXCEPTION 'Attendance requires an applicable session and dated roster membership' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION academic_write_allowed(actor_id bigint, tenant_id bigint, dept_id bigint, teacher_user_id bigint)
RETURNS boolean LANGUAGE sql STABLE AS $$
    SELECT EXISTS (SELECT FROM app_user u WHERE u.id=actor_id AND u.is_active AND u.college_id=tenant_id
        AND (u.role='college_admin' OR (u.role='dept_admin' AND u.department_id=dept_id)
            OR (u.role='faculty' AND u.id=teacher_user_id)));
$$;

CREATE OR REPLACE FUNCTION assert_academic_actor(tenant_id bigint, dept_id bigint, teacher_user_id bigint)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    IF current_user='acadtrack_app' AND NOT academic_write_allowed(
        nullif(current_setting('acadtrack.actor_id',true),'')::bigint, tenant_id, dept_id, teacher_user_id) THEN
        RAISE EXCEPTION 'Academic operation outside actor scope' USING ERRCODE='42501';
    END IF;
END $$;

CREATE OR REPLACE FUNCTION trg_marks_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE target record;
BEGIN
    PERFORM pg_advisory_xact_lock_shared(771325, 1);
    SELECT CASE WHEN NEW.component='ASSIGNMENT' THEN su.max_assignment_marks ELSE su.max_it_marks END AS maximum,
           sa.faculty_id, f.user_id, d.id AS dept_id, d.college_id INTO STRICT target
    FROM subject_assignment sa JOIN subject su ON su.id=sa.subject_id
    JOIN department d ON d.id=su.department_id JOIN faculty f ON f.id=sa.faculty_id
    WHERE sa.id=NEW.subject_assignment_id FOR SHARE OF su;
    PERFORM assert_academic_actor(target.college_id, target.dept_id, target.user_id);
    IF NEW.entered_by<>target.faculty_id OR NOT EXISTS (
        SELECT FROM assignment_roster(NEW.subject_assignment_id,CURRENT_DATE) r WHERE r.student_id=NEW.student_id
    ) THEN
        RAISE EXCEPTION 'Marks require the assigned faculty and applicable roster' USING ERRCODE='23514';
    END IF;
    IF NEW.marks_obtained>target.maximum THEN
        RAISE EXCEPTION 'Marks exceed the component maximum' USING ERRCODE='23514';
    END IF;
    NEW.updated_at:=clock_timestamp();
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION section_department(section_key bigint) RETURNS bigint LANGUAGE sql STABLE AS $$
    SELECT p.department_id FROM section s JOIN batch b ON b.id=s.batch_id JOIN program p ON p.id=b.program_id WHERE s.id=section_key;
$$;

CREATE OR REPLACE FUNCTION validate_account_profile() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE account app_user%ROWTYPE; department_key bigint; uid bigint;
BEGIN
    IF TG_TABLE_NAME='app_user' THEN
        uid:=NEW.id;
    ELSIF TG_OP='DELETE' THEN
        uid:=OLD.user_id;
    ELSE
        uid:=NEW.user_id;
    END IF;
    SELECT * INTO account FROM app_user WHERE id=uid;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF account.department_id IS NOT NULL AND NOT EXISTS (
        SELECT FROM department d WHERE (d.id,d.college_id)=(account.department_id,account.college_id)
    ) THEN
        RAISE EXCEPTION 'Account department belongs to another college' USING ERRCODE='23514';
    END IF;
    IF (account.role='student') <> EXISTS (SELECT FROM student WHERE user_id=uid)
        OR (account.role='faculty') <> EXISTS (SELECT FROM faculty WHERE user_id=uid) THEN
        RAISE EXCEPTION 'Account role and profile must match' USING ERRCODE='23514';
    END IF;
    IF account.role='student' THEN
        SELECT section_department(section_id) INTO department_key FROM student WHERE user_id=uid;
    ELSIF account.role='faculty' THEN
        SELECT department_id INTO department_key FROM faculty WHERE user_id=uid;
    END IF;
    IF department_key IS NOT NULL AND (account.department_id IS DISTINCT FROM department_key OR NOT EXISTS (
        SELECT FROM department d WHERE (d.id,d.college_id)=(department_key,account.college_id)
    )) THEN
        RAISE EXCEPTION 'Profile department and college must match the account' USING ERRCODE='23514';
    END IF;
    RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER account_profile_check AFTER INSERT OR UPDATE ON app_user DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION validate_account_profile();
CREATE CONSTRAINT TRIGGER student_profile_check AFTER INSERT OR UPDATE OR DELETE ON student DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION validate_account_profile();
CREATE CONSTRAINT TRIGGER faculty_profile_check AFTER INSERT OR UPDATE OR DELETE ON faculty DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION validate_account_profile();

DO $$
BEGIN
    IF EXISTS (
        SELECT FROM app_user u LEFT JOIN student s ON s.user_id=u.id LEFT JOIN faculty f ON f.user_id=u.id
        LEFT JOIN department d ON d.id=u.department_id
        WHERE (u.role='student')<>(s.id IS NOT NULL) OR (u.role='faculty')<>(f.id IS NOT NULL)
           OR (d.id IS NOT NULL AND d.college_id<>u.college_id)
           OR (s.id IS NOT NULL AND section_department(s.section_id) IS DISTINCT FROM d.id)
           OR (f.id IS NOT NULL AND f.department_id IS DISTINCT FROM d.id)
    ) THEN
        RAISE EXCEPTION 'Existing account or profile rows need tenant reconciliation';
    END IF;
    IF EXISTS (
        SELECT FROM subject_assignment sa JOIN subject su ON su.id=sa.subject_id
        JOIN department d ON d.id=su.department_id JOIN faculty f ON f.id=sa.faculty_id
        JOIN department fd ON fd.id=f.department_id JOIN academic_term t ON t.id=sa.term_id
        JOIN department sd ON sd.id=section_department(sa.section_id)
        WHERE d.college_id<>fd.college_id OR d.college_id<>t.college_id OR d.college_id<>sd.college_id
    ) OR EXISTS (
        SELECT FROM elective_enrollment e JOIN subject su ON su.id=e.subject_id
        JOIN department d ON d.id=su.department_id JOIN academic_term t ON t.id=e.term_id
        JOIN student s ON s.id=e.student_id JOIN app_user u ON u.id=s.user_id
        WHERE NOT su.is_elective OR d.college_id<>t.college_id OR d.college_id<>u.college_id
    ) THEN
        RAISE EXCEPTION 'Existing academic relationships need tenant reconciliation';
    END IF;
END $$;

CREATE OR REPLACE FUNCTION preserve_relationship_keys() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE key_name text;
BEGIN
    FOREACH key_name IN ARRAY TG_ARGV LOOP
        IF to_jsonb(OLD)->key_name IS DISTINCT FROM to_jsonb(NEW)->key_name THEN
            RAISE EXCEPTION 'Cannot reassign %.% in place',TG_TABLE_NAME,key_name USING ERRCODE='23514';
        END IF;
    END LOOP;
    RETURN NEW;
END $$;
CREATE TRIGGER college_department_identity BEFORE UPDATE ON department FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('college_id');
CREATE TRIGGER program_identity BEFORE UPDATE ON program FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('department_id');
CREATE TRIGGER batch_identity BEFORE UPDATE ON batch FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('program_id');
CREATE TRIGGER section_identity BEFORE UPDATE ON section FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('batch_id');
CREATE TRIGGER term_identity BEFORE UPDATE ON academic_term FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('college_id');
CREATE TRIGGER subject_identity BEFORE UPDATE ON subject FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('department_id');

CREATE OR REPLACE FUNCTION preserve_assigned_subject() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.subject_type,NEW.is_elective) IS DISTINCT FROM (OLD.subject_type,OLD.is_elective)
        AND EXISTS (SELECT FROM subject_assignment WHERE subject_id=OLD.id) THEN
        RAISE EXCEPTION 'Cannot change roster rules for an assigned subject' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER subject_roster_identity BEFORE UPDATE OF subject_type,is_elective ON subject
FOR EACH ROW EXECUTE FUNCTION preserve_assigned_subject();

CREATE TRIGGER account_identity BEFORE UPDATE ON app_user FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('college_id','role');
CREATE TRIGGER student_identity BEFORE UPDATE ON student FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('user_id');
CREATE TRIGGER faculty_identity BEFORE UPDATE ON faculty FOR EACH ROW EXECUTE FUNCTION preserve_relationship_keys('user_id','department_id');
CREATE TRIGGER assignment_identity BEFORE UPDATE ON subject_assignment FOR EACH ROW
EXECUTE FUNCTION preserve_relationship_keys('subject_id','faculty_id','section_id','lab_group_id','term_id');
CREATE TRIGGER elective_identity BEFORE UPDATE ON elective_enrollment FOR EACH ROW
EXECUTE FUNCTION preserve_relationship_keys('student_id','subject_id','term_id');

CREATE OR REPLACE FUNCTION validate_assignment_tenant() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (
        SELECT FROM subject su JOIN department d ON d.id=su.department_id
        JOIN faculty f ON f.id=NEW.faculty_id JOIN department fd ON fd.id=f.department_id AND fd.college_id=d.college_id
        JOIN department sd ON sd.id=section_department(NEW.section_id) AND sd.college_id=d.college_id
        JOIN academic_term t ON t.id=NEW.term_id AND t.college_id=d.college_id WHERE su.id=NEW.subject_id
    ) THEN
        RAISE EXCEPTION 'Assignment relationships must belong to the same college' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER assignment_tenant_guard BEFORE INSERT ON subject_assignment FOR EACH ROW EXECUTE FUNCTION validate_assignment_tenant();

CREATE OR REPLACE FUNCTION trg_elective_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE tenant_id bigint; dept_id bigint;
BEGIN
    IF TG_OP='DELETE' THEN
        SELECT d.college_id,d.id INTO STRICT tenant_id,dept_id
        FROM subject su JOIN department d ON d.id=su.department_id WHERE su.id=OLD.subject_id;
        PERFORM assert_academic_actor(tenant_id,dept_id,NULL);
        RETURN OLD;
    END IF;
    SELECT d.college_id,d.id INTO tenant_id,dept_id FROM subject su JOIN department d ON d.id=su.department_id
    JOIN academic_term t ON t.id=NEW.term_id AND t.college_id=d.college_id
    JOIN student s ON s.id=NEW.student_id JOIN app_user u ON u.id=s.user_id AND u.college_id=d.college_id
    WHERE su.id=NEW.subject_id AND su.is_elective
      AND EXISTS (SELECT FROM subject_assignment sa WHERE (sa.subject_id,sa.term_id,sa.section_id)=(su.id,t.id,s.section_id)
        AND (sa.lab_group_id IS NULL OR sa.lab_group_id=s.lab_group_id));
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Elective enrollment requires a same-college offering for the student' USING ERRCODE='23514';
    END IF;
    PERFORM assert_academic_actor(tenant_id,dept_id,NULL);
    RETURN NEW;
END $$;

CREATE TRIGGER elective_delete_guard BEFORE DELETE ON elective_enrollment
FOR EACH ROW EXECUTE FUNCTION trg_elective_guard();

CREATE OR REPLACE FUNCTION protect_term_history() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT FROM lecture_session ls JOIN timetable_slot ts ON ts.id=ls.timetable_slot_id
        WHERE ts.term_id=OLD.id AND ls.session_date BETWEEN OLD.start_date AND OLD.end_date
          AND ls.session_date NOT BETWEEN NEW.start_date AND NEW.end_date) THEN
        RAISE EXCEPTION 'Term dates cannot exclude existing sessions' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER term_history_guard BEFORE UPDATE OF start_date,end_date ON academic_term
FOR EACH ROW WHEN ((OLD.start_date, OLD.end_date) IS DISTINCT FROM (NEW.start_date, NEW.end_date))
EXECUTE FUNCTION protect_term_history();

CREATE OR REPLACE FUNCTION protect_slot_history() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE timing_changed boolean;
BEGIN
    timing_changed := (NEW.subject_assignment_id,NEW.day_of_week,NEW.period_no,NEW.start_time,NEW.end_time,
                       NEW.room,NEW.faculty_id,NEW.term_id,NEW.effective_from)
        IS DISTINCT FROM (OLD.subject_assignment_id,OLD.day_of_week,OLD.period_no,OLD.start_time,OLD.end_time,
                          OLD.room,OLD.faculty_id,OLD.term_id,OLD.effective_from);
    IF (timing_changed AND EXISTS (SELECT FROM lecture_session WHERE timetable_slot_id=OLD.id))
        OR (OLD.retired_on IS NOT NULL AND NEW IS DISTINCT FROM OLD) THEN
        RAISE EXCEPTION 'Use a new timetable version for slots with history' USING ERRCODE='23514';
    END IF;
    IF NEW.retired_on IS DISTINCT FROM OLD.retired_on THEN
        PERFORM FROM lecture_session
        WHERE timetable_slot_id=OLD.id AND session_date>=NEW.retired_on
        ORDER BY id FOR UPDATE;
        IF NEW.retired_on<=CURRENT_DATE OR EXISTS (
            SELECT FROM lecture_session ls WHERE ls.timetable_slot_id=OLD.id AND ls.session_date>=NEW.retired_on
                AND (ls.is_locked OR ls.status='held' OR EXISTS (SELECT FROM attendance a WHERE a.lecture_session_id=ls.id))
        ) THEN
            RAISE EXCEPTION 'Cannot retire a slot over existing attendance' USING ERRCODE='23514';
        END IF;
        UPDATE lecture_session SET status='cancelled'
        WHERE timetable_slot_id=OLD.id AND session_date>=NEW.retired_on AND status='scheduled' AND NOT is_locked;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER zz_slot_history_guard BEFORE UPDATE ON timetable_slot FOR EACH ROW EXECUTE FUNCTION protect_slot_history();

-- Copy derived tenant keys for every write, including direct SQL.
DROP TRIGGER slot_fill ON timetable_slot;
CREATE TRIGGER slot_fill BEFORE INSERT OR UPDATE ON timetable_slot
FOR EACH ROW EXECUTE FUNCTION trg_slot_fill();

CREATE OR REPLACE FUNCTION trg_timetable_slot_clash_guard() RETURNS trigger AS $$
DECLARE
    new_section_id   bigint;
    new_lab_group_id bigint;
    conflict_rec     record;
BEGIN
    IF NEW.retired_on IS NOT NULL THEN RETURN NEW; END IF;

    -- Transaction-level advisory lock scoped to academic term and day of week.
    -- Serializes concurrent timetable insertions and updates for the same term and day,
    -- preventing race conditions and phantom bypasses under READ COMMITTED transactions.
    PERFORM pg_advisory_xact_lock(hashtext('timetable_slot_clash_' || NEW.term_id::text || '_' || NEW.day_of_week::text));

    SELECT section_id, lab_group_id INTO new_section_id, new_lab_group_id
    FROM subject_assignment WHERE id = NEW.subject_assignment_id;

    FOR conflict_rec IN
        SELECT ts.id, ts.room, ts.faculty_id, ts.start_time, ts.end_time,
               sa.section_id, sa.lab_group_id,
               f.full_name AS faculty_name,
               su.code AS subject_code
        FROM timetable_slot ts
        JOIN subject_assignment sa ON sa.id = ts.subject_assignment_id
        JOIN faculty f             ON f.id = ts.faculty_id
        JOIN subject su            ON su.id = sa.subject_id
        WHERE ts.term_id = NEW.term_id
          AND daterange(ts.effective_from,ts.retired_on,'[)') && daterange(NEW.effective_from,NEW.retired_on,'[)')
          AND ts.day_of_week = NEW.day_of_week
          AND ts.start_time < NEW.end_time
          AND ts.end_time > NEW.start_time
          AND (NEW.id IS NULL OR ts.id <> NEW.id)
    LOOP
        -- Faculty conflict
        IF conflict_rec.faculty_id = NEW.faculty_id THEN
            RAISE EXCEPTION 'Faculty clash: Faculty % is already scheduled from % to %',
                conflict_rec.faculty_name, conflict_rec.start_time, conflict_rec.end_time;
        END IF;

        -- Room conflict
        IF lower(btrim(conflict_rec.room)) = lower(btrim(NEW.room)) THEN
            RAISE EXCEPTION 'Room clash: Room % is already occupied from % to %',
                conflict_rec.room, conflict_rec.start_time, conflict_rec.end_time;
        END IF;

        -- Section conflicts
        IF conflict_rec.section_id = new_section_id THEN
            -- Both are whole-section
            IF conflict_rec.lab_group_id IS NULL AND new_lab_group_id IS NULL THEN
                RAISE EXCEPTION 'Section clash: Section is already scheduled for lecture (%) from % to %',
                    conflict_rec.subject_code, conflict_rec.start_time, conflict_rec.end_time;
            END IF;

            -- Whole-section vs lab group
            IF (conflict_rec.lab_group_id IS NULL AND new_lab_group_id IS NOT NULL)
               OR (conflict_rec.lab_group_id IS NOT NULL AND new_lab_group_id IS NULL) THEN
                RAISE EXCEPTION 'Section clash: Cannot schedule concurrent whole-section lecture and lab group for the same section from % to %',
                    conflict_rec.start_time, conflict_rec.end_time;
            END IF;

            -- Same lab group conflict
            IF conflict_rec.lab_group_id IS NOT NULL
               AND new_lab_group_id IS NOT NULL
               AND conflict_rec.lab_group_id = new_lab_group_id THEN
                RAISE EXCEPTION 'Lab group clash: Lab group is already scheduled from % to %',
                    conflict_rec.start_time, conflict_rec.end_time;
            END IF;
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Legacy attendance is evidence of recorded outcomes only. Eligibility is
-- provisional until the roster for those historical sessions is reconciled.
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
    count(*) FILTER (WHERE o.verified) AS total_lectures,
    count(*) FILTER (WHERE o.verified AND o.status='present') AS present_count,
    CASE WHEN count(*) FILTER (WHERE NOT o.verified)=0 AND count(*) FILTER (WHERE o.status IS NULL)=0
         THEN round(100.0*count(*) FILTER (WHERE o.status='present')/nullif(count(*),0),2) END AS attendance_pct,
    st.attendance_threshold,
    CASE WHEN count(*) FILTER (WHERE NOT o.verified)=0 AND count(*) FILTER (WHERE o.status IS NULL)=0
         THEN 100.0*count(*) FILTER (WHERE o.status='present')>=st.attendance_threshold*count(*) END AS is_eligible,
    count(*) FILTER (WHERE o.verified AND o.status IS NULL) AS missing_count,
    count(*) FILTER (WHERE NOT o.verified) AS legacy_recorded_count,
    count(*) FILTER (WHERE NOT o.verified AND o.status='present') AS legacy_present_count
FROM outcomes o JOIN subject_assignment sa ON sa.id=o.subject_assignment_id
JOIN academic_term t ON t.id=sa.term_id JOIN settings st ON st.college_id=t.college_id
GROUP BY o.student_id,o.subject_assignment_id,sa.subject_id,st.attendance_threshold;

-- History is written only by the roster triggers. The runtime can read it.
ALTER FUNCTION record_student_roster() SECURITY DEFINER SET search_path TO public,pg_temp;
ALTER FUNCTION record_elective_roster() SECURITY DEFINER SET search_path TO public,pg_temp;
REVOKE ALL ON student_roster_history,elective_roster_history,historical_session_roster FROM PUBLIC;
DO $$
DECLARE role_name text;
BEGIN
    FOREACH role_name IN ARRAY ARRAY['anon','authenticated','service_role','acadtrack_app'] LOOP
        IF EXISTS (SELECT FROM pg_roles WHERE rolname=role_name) THEN
            EXECUTE format('REVOKE ALL ON student_roster_history,elective_roster_history,historical_session_roster FROM %I',role_name);
        END IF;
    END LOOP;
    IF EXISTS (SELECT FROM pg_roles WHERE rolname='acadtrack_app') THEN
        GRANT SELECT ON student_roster_history,elective_roster_history,historical_session_roster TO acadtrack_app;
    END IF;
END $$;

COMMIT;
