--
-- PostgreSQL database dump
--

\restrict D43lIytJvdyA4NK6OUZMJkjPvkRWsuJC353AJMEjBktyfldxzmGE4VvyKJEqxkQ

-- Dumped from database version 17.12
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--



--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA public IS 'standard public schema';


--
-- Name: trg_attendance_guard(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_attendance_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    s record;
    sid bigint;
BEGIN
    sid := CASE WHEN TG_OP = 'DELETE' THEN OLD.lecture_session_id ELSE NEW.lecture_session_id END;
    SELECT is_locked, status INTO s FROM lecture_session WHERE id = sid;

    IF s.is_locked THEN
        RAISE EXCEPTION 'Attendance for lecture % is locked and cannot be changed', sid;
    END IF;
    IF TG_OP <> 'DELETE' AND s.status = 'cancelled' THEN
        RAISE EXCEPTION 'Cannot mark attendance for a cancelled lecture';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END $$;


--
-- Name: trg_elective_guard(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_elective_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT (SELECT is_elective FROM subject WHERE id = NEW.subject_id) THEN
        RAISE EXCEPTION 'Subject % is not an elective', NEW.subject_id;
    END IF;
    RETURN NEW;
END $$;


--
-- Name: trg_lecture_session_guard(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_lecture_session_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF OLD.is_locked THEN
        IF NOT NEW.is_locked OR NEW.status <> OLD.status
           OR NEW.session_date <> OLD.session_date
           OR NEW.timetable_slot_id <> OLD.timetable_slot_id THEN
            RAISE EXCEPTION 'Lecture % is locked and cannot be modified', OLD.id;
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.is_locked THEN                      -- being locked right now
        IF NEW.status = 'cancelled' THEN
            RAISE EXCEPTION 'A cancelled lecture cannot be locked';
        END IF;
        NEW.status    := 'held';
        NEW.locked_at := COALESCE(NEW.locked_at, now());
    END IF;
    RETURN NEW;
END $$;


--
-- Name: trg_marks_guard(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_marks_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    mx numeric;
BEGIN
    SELECT CASE WHEN NEW.component = 'ASSIGNMENT' THEN s.max_assignment_marks
                ELSE s.max_it_marks END
      INTO mx
      FROM subject_assignment sa JOIN subject s ON s.id = sa.subject_id
     WHERE sa.id = NEW.subject_assignment_id;

    IF NEW.marks_obtained > mx THEN
        RAISE EXCEPTION '% marks (%) exceed the maximum of %', NEW.component, NEW.marks_obtained, mx;
    END IF;
    NEW.updated_at := now();
    RETURN NEW;
END $$;


--
-- Name: trg_slot_fill(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_slot_fill() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    SELECT faculty_id, term_id INTO NEW.faculty_id, NEW.term_id
    FROM subject_assignment WHERE id = NEW.subject_assignment_id;
    RETURN NEW;
END $$;


--
-- Name: trg_timetable_slot_clash_guard(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_timetable_slot_clash_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    new_section_id   bigint;
    new_lab_group_id bigint;
    conflict_rec     record;
BEGIN
    IF TG_OP = 'INSERT' OR NEW.faculty_id IS NULL OR NEW.term_id IS NULL
       OR (TG_OP = 'UPDATE' AND NEW.subject_assignment_id <> OLD.subject_assignment_id) THEN
        SELECT faculty_id, term_id INTO NEW.faculty_id, NEW.term_id
        FROM subject_assignment WHERE id = NEW.subject_assignment_id;
    END IF;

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
        IF conflict_rec.room = NEW.room THEN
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
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: academic_term; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.academic_term (
    id bigint NOT NULL,
    college_id bigint NOT NULL,
    academic_year character varying(9) NOT NULL,
    term_type character varying(10) NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    is_current boolean DEFAULT false NOT NULL,
    CONSTRAINT academic_term_check CHECK ((end_date > start_date)),
    CONSTRAINT academic_term_term_type_check CHECK (((term_type)::text = ANY (ARRAY[('odd'::character varying)::text, ('even'::character varying)::text])))
);


--
-- Name: academic_term_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.academic_term ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.academic_term_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: app_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_user (
    id bigint NOT NULL,
    college_id bigint NOT NULL,
    department_id bigint,
    email character varying(150) NOT NULL,
    password_hash character varying(255) NOT NULL,
    role character varying(20) NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT app_user_check CHECK ((((role)::text <> 'dept_admin'::text) OR (department_id IS NOT NULL))),
    CONSTRAINT app_user_role_check CHECK (((role)::text = ANY (ARRAY[('college_admin'::character varying)::text, ('dept_admin'::character varying)::text, ('faculty'::character varying)::text, ('student'::character varying)::text])))
);


--
-- Name: app_user_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.app_user ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.app_user_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: attendance; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.attendance (
    id bigint NOT NULL,
    lecture_session_id bigint NOT NULL,
    student_id bigint NOT NULL,
    status character varying(10) NOT NULL,
    marked_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT attendance_status_check CHECK (((status)::text = ANY (ARRAY[('present'::character varying)::text, ('absent'::character varying)::text])))
);


--
-- Name: attendance_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.attendance ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.attendance_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: batch; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.batch (
    id bigint NOT NULL,
    program_id bigint NOT NULL,
    start_year smallint NOT NULL,
    end_year smallint NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT batch_check CHECK ((end_year > start_year))
);


--
-- Name: batch_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.batch ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.batch_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: college; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.college (
    id bigint NOT NULL,
    name character varying(150) NOT NULL,
    code character varying(20) NOT NULL,
    address text,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: college_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.college ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.college_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: department; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.department (
    id bigint NOT NULL,
    college_id bigint NOT NULL,
    name character varying(100) NOT NULL,
    code character varying(10) NOT NULL,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: department_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.department ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.department_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: elective_enrollment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.elective_enrollment (
    id bigint NOT NULL,
    student_id bigint NOT NULL,
    subject_id bigint NOT NULL,
    term_id bigint NOT NULL
);


--
-- Name: elective_enrollment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.elective_enrollment ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.elective_enrollment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: faculty; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.faculty (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    department_id bigint NOT NULL,
    employee_code character varying(20) NOT NULL,
    full_name character varying(100) NOT NULL,
    designation character varying(50)
);


--
-- Name: faculty_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.faculty ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.faculty_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: lab_group; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.lab_group (
    id bigint NOT NULL,
    section_id bigint NOT NULL,
    name character varying(10) NOT NULL
);


--
-- Name: lab_group_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.lab_group ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.lab_group_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: lecture_session; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.lecture_session (
    id bigint NOT NULL,
    timetable_slot_id bigint NOT NULL,
    session_date date NOT NULL,
    status character varying(12) DEFAULT 'scheduled'::character varying NOT NULL,
    is_locked boolean DEFAULT false NOT NULL,
    locked_at timestamp with time zone,
    locked_by bigint,
    CONSTRAINT lecture_session_check CHECK (((NOT is_locked) OR (locked_at IS NOT NULL))),
    CONSTRAINT lecture_session_status_check CHECK (((status)::text = ANY (ARRAY[('scheduled'::character varying)::text, ('held'::character varying)::text, ('cancelled'::character varying)::text])))
);


--
-- Name: lecture_session_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.lecture_session ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.lecture_session_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: marks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.marks (
    id bigint NOT NULL,
    student_id bigint NOT NULL,
    subject_assignment_id bigint NOT NULL,
    component character varying(12) NOT NULL,
    marks_obtained numeric(5,2) NOT NULL,
    entered_by bigint NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT marks_component_check CHECK (((component)::text = ANY (ARRAY[('IT1'::character varying)::text, ('IT2'::character varying)::text, ('IT3'::character varying)::text, ('ASSIGNMENT'::character varying)::text]))),
    CONSTRAINT marks_marks_obtained_check CHECK ((marks_obtained >= (0)::numeric))
);


--
-- Name: marks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.marks ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.marks_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: program; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.program (
    id bigint NOT NULL,
    department_id bigint NOT NULL,
    name character varying(100) NOT NULL,
    level character varying(10) NOT NULL,
    duration_years smallint NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT program_duration_years_check CHECK (((duration_years >= 1) AND (duration_years <= 6))),
    CONSTRAINT program_level_check CHECK (((level)::text = ANY (ARRAY[('B.E.'::character varying)::text, ('M.E.'::character varying)::text])))
);


--
-- Name: program_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.program ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.program_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: section; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.section (
    id bigint NOT NULL,
    batch_id bigint NOT NULL,
    name character varying(10) NOT NULL
);


--
-- Name: section_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.section ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.section_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.settings (
    id bigint NOT NULL,
    college_id bigint NOT NULL,
    attendance_threshold numeric(5,2) DEFAULT 75.00 NOT NULL,
    CONSTRAINT settings_attendance_threshold_check CHECK (((attendance_threshold >= (0)::numeric) AND (attendance_threshold <= (100)::numeric)))
);


--
-- Name: settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.settings ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: student; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.student (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    section_id bigint NOT NULL,
    lab_group_id bigint,
    roll_no character varying(20) NOT NULL,
    full_name character varying(100) NOT NULL,
    admission_year smallint NOT NULL
);


--
-- Name: student_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.student ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.student_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: subject; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.subject (
    id bigint NOT NULL,
    department_id bigint NOT NULL,
    code character varying(20) NOT NULL,
    name character varying(120) NOT NULL,
    subject_type character varying(10) NOT NULL,
    semester smallint NOT NULL,
    is_elective boolean DEFAULT false NOT NULL,
    max_it_marks numeric(5,2) DEFAULT 20 NOT NULL,
    max_assignment_marks numeric(5,2) DEFAULT 10 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    max_final_exam_marks numeric(5,2),
    CONSTRAINT subject_max_assignment_marks_check CHECK ((max_assignment_marks > (0)::numeric)),
    CONSTRAINT subject_max_final_exam_marks_check CHECK ((max_final_exam_marks > (0)::numeric)),
    CONSTRAINT subject_max_it_marks_check CHECK ((max_it_marks > (0)::numeric)),
    CONSTRAINT subject_semester_check CHECK (((semester >= 1) AND (semester <= 12))),
    CONSTRAINT subject_subject_type_check CHECK (((subject_type)::text = ANY (ARRAY[('theory'::character varying)::text, ('lab'::character varying)::text])))
);


--
-- Name: subject_assignment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.subject_assignment (
    id bigint NOT NULL,
    subject_id bigint NOT NULL,
    faculty_id bigint NOT NULL,
    section_id bigint NOT NULL,
    lab_group_id bigint,
    term_id bigint NOT NULL
);


--
-- Name: subject_assignment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.subject_assignment ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.subject_assignment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: subject_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.subject ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.subject_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: timetable_slot; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.timetable_slot (
    id bigint NOT NULL,
    subject_assignment_id bigint NOT NULL,
    faculty_id bigint NOT NULL,
    term_id bigint NOT NULL,
    day_of_week smallint NOT NULL,
    period_no smallint NOT NULL,
    start_time time without time zone NOT NULL,
    end_time time without time zone NOT NULL,
    room character varying(20) NOT NULL,
    CONSTRAINT timetable_slot_check CHECK ((end_time > start_time)),
    CONSTRAINT timetable_slot_day_of_week_check CHECK (((day_of_week >= 1) AND (day_of_week <= 6))),
    CONSTRAINT timetable_slot_period_no_check CHECK (((period_no >= 1) AND (period_no <= 12)))
);


--
-- Name: timetable_slot_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.timetable_slot ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.timetable_slot_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: v_attendance_summary; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_attendance_summary AS
 SELECT a.student_id,
    ts.subject_assignment_id,
    sa.subject_id,
    count(*) AS total_lectures,
    count(*) FILTER (WHERE ((a.status)::text = 'present'::text)) AS present_count,
    round(((100.0 * (count(*) FILTER (WHERE ((a.status)::text = 'present'::text)))::numeric) / (count(*))::numeric), 2) AS attendance_pct,
    st.attendance_threshold,
    (((100.0 * (count(*) FILTER (WHERE ((a.status)::text = 'present'::text)))::numeric) / (count(*))::numeric) >= st.attendance_threshold) AS is_eligible
   FROM ((((((public.attendance a
     JOIN public.lecture_session ls ON (((ls.id = a.lecture_session_id) AND ((ls.status)::text = 'held'::text))))
     JOIN public.timetable_slot ts ON ((ts.id = ls.timetable_slot_id)))
     JOIN public.subject_assignment sa ON ((sa.id = ts.subject_assignment_id)))
     JOIN public.subject su ON ((su.id = sa.subject_id)))
     JOIN public.department d ON ((d.id = su.department_id)))
     JOIN public.settings st ON ((st.college_id = d.college_id)))
  GROUP BY a.student_id, ts.subject_assignment_id, sa.subject_id, st.attendance_threshold;


--
-- Name: v_marks_summary; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_marks_summary AS
 SELECT student_id,
    subject_assignment_id,
    max(marks_obtained) FILTER (WHERE ((component)::text = 'IT1'::text)) AS it1,
    max(marks_obtained) FILTER (WHERE ((component)::text = 'IT2'::text)) AS it2,
    max(marks_obtained) FILTER (WHERE ((component)::text = 'IT3'::text)) AS it3,
    max(marks_obtained) FILTER (WHERE ((component)::text = 'ASSIGNMENT'::text)) AS assignment
   FROM public.marks m
  GROUP BY student_id, subject_assignment_id;


--
-- PostgreSQL database dump complete
--

\unrestrict D43lIytJvdyA4NK6OUZMJkjPvkRWsuJC353AJMEjBktyfldxzmGE4VvyKJEqxkQ

