"use client";

import { useEffect, useState } from "react";
import AppHeader from "@/components/AppHeader";
import { apiFetch, getStoredUser, User } from "@/lib/api";
import {
  CheckCircle2,
  AlertTriangle,
  BookOpen,
  Clock,
  FileText,
  Loader2,
  GraduationCap,
  Award,
  Layers,
  Calendar,
  ShieldCheck,
  Printer,
  ChevronRight,
  Info,
  User as UserIcon,
  HelpCircle,
  FileSpreadsheet,
  AlertCircle,
  X,
  ExternalLink,
  Flame,
} from "lucide-react";

interface StudentReport {
  student: {
    id: number;
    roll_no: string;
    full_name: string;
    admission_year: number;
    section_name: string;
    lab_group_name: string | null;
    program_name: string;
    department_name: string;
  };
  subjects: Array<{
    subject_assignment_id: number;
    subject_id: number;
    subject_code: string;
    subject_name: string;
    subject_type: "theory" | "lab";
    is_elective: boolean;
    max_it_marks: number;
    max_assignment_marks: number;
    max_internal_marks: number;
    total_internal_marks: number | null;
    best_of_two_it: number | null;
    faculty_name: string;
    total_lectures: number | null;
    present_count: number | null;
    attendance_pct: number | null;
    attendance_threshold: number | null;
    is_eligible: boolean | null;
    it1: number | null;
    it2: number | null;
    it3: number | null;
    assignment: number | null;
  }>;
}

export default function StudentDashboard() {
  const [data, setData] = useState<StudentReport | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [activeTab, setActiveTab] = useState<"overview" | "marks" | "attendance" | "streaks" | "timetable">("overview");
  const [streaks, setStreaks] = useState<any | null>(null);
  const [timetableSlots, setTimetableSlots] = useState<any[]>([]);
  const [courseFilter, setCourseFilter] = useState<"all" | "theory" | "lab" | "shortage">("all");
  const [showCondonationModal, setShowCondonationModal] = useState(false);
  const [storedUser, setStoredUser] = useState<User | null>(null);
  const [currentTerm, setCurrentTerm] = useState<any | null>(null);

  useEffect(() => {
    setStoredUser(getStoredUser());
    loadReport();
    loadCurrentTerm();
  }, []);

  async function loadCurrentTerm() {
    try {
      const term = await apiFetch<any>("/api/institution/academic-terms/current");
      setCurrentTerm(term);
    } catch {}
  }

  const termDisplay = currentTerm
    ? `AY ${currentTerm.academic_year} • ${currentTerm.term_type === "even" ? "Even" : "Odd"} Semester (Active)`
    : "AY 2026-27 • Active Term";

  async function loadReport() {
    setLoading(true);
    setError(null);
    try {
      const [res, streaksRes, slotsRes] = await Promise.all([
        apiFetch<StudentReport>("/api/reports/my-report"),
        apiFetch<any>("/api/reports/my-streaks").catch(() => null),
        apiFetch<any[]>("/api/timetable/slots").catch(() => []),
      ]);
      setData(res);
      setStreaks(streaksRes);
      setTimetableSlots(slotsRes || []);
    } catch (err: any) {
      setError(err.message || "Failed to load student academic record");
    } finally {
      setLoading(false);
    }
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-[#F5F6F1] animate-acad-enter flex flex-col">
        <AppHeader
          activeTab={activeTab}
          onTabChange={(k) => setActiveTab(k as any)}
          termText={termDisplay}
          statusBadge="Student Portal"
          navItems={[
            { key: "overview", label: "Overview & Progress", icon: GraduationCap },
            { key: "marks", label: "Internal Marks", icon: Award },
            { key: "attendance", label: "Attendance & Clearance", icon: Clock },
          ]}
        />
        <div className="flex-1 flex flex-col items-center justify-center py-32 text-[#72796B]">
          <Loader2 className="w-9 h-9 animate-spin text-[#111310] mb-3" />
          <p className="text-sm font-medium text-[#111310]">Loading your academic records...</p>
          <p className="text-xs text-[#72796B] mt-1">Connecting to university records database</p>
        </div>
      </div>
    );
  }

  if (error || !data) {
    return (
      <div className="min-h-screen bg-[#F5F6F1] animate-acad-enter flex flex-col">
        <AppHeader
          activeTab={activeTab}
          onTabChange={(k) => setActiveTab(k as any)}
          termText={termDisplay}
          statusBadge="Student Portal"
          navItems={[
            { key: "overview", label: "Overview & Progress", icon: GraduationCap },
            { key: "marks", label: "Internal Marks", icon: Award },
            { key: "attendance", label: "Attendance & Clearance", icon: Clock },
          ]}
        />
        <div className="max-w-4xl mx-auto px-4 py-16 w-full">
          <div className="bg-red-50 border border-red-200 text-red-700 p-6 rounded-2xl shadow-xs flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <div className="flex items-center gap-3">
              <AlertCircle className="w-6 h-6 text-red-600 shrink-0" />
              <div>
                <h3 className="text-sm font-bold text-red-900">Academic Records Unavailable</h3>
                <p className="text-xs text-red-700 mt-0.5">{error || "Could not retrieve your student report."}</p>
              </div>
            </div>
            <button
              onClick={loadReport}
              className="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-xl text-xs font-semibold shadow-xs transition-colors shrink-0"
            >
              Retry Connection
            </button>
          </div>
        </div>
      </div>
    );
  }

  const { student, subjects } = data;

  // Initials for avatar monogram
  const initials = student.full_name
    ? student.full_name
        .split(" ")
        .filter(Boolean)
        .slice(0, 2)
        .map((n) => n[0].toUpperCase())
        .join("")
    : "ST";

  // Calculations
  const validAttendance = subjects.filter((s) => s.attendance_pct !== null && s.attendance_pct !== undefined);
  const totalLectures = validAttendance.reduce((acc, s) => acc + (s.total_lectures || 0), 0);
  const totalAttended = validAttendance.reduce((acc, s) => acc + (s.present_count || 0), 0);

  const avgAttendance =
    totalLectures > 0
      ? ((totalAttended / totalLectures) * 100).toFixed(1)
      : validAttendance.length > 0
      ? (validAttendance.reduce((acc, s) => acc + Number(s.attendance_pct), 0) / validAttendance.length).toFixed(1)
      : "0.0";

  const numAvgAttendance = parseFloat(avgAttendance) || 0;
  const defaultThreshold = subjects[0]?.attendance_threshold ? Number(subjects[0].attendance_threshold) : 75;

  // Shortage courses
  const shortageSubjects = subjects.filter((s) => {
    const t = s.attendance_threshold ? Number(s.attendance_threshold) : defaultThreshold;
    if (s.is_eligible === false) return true;
    if (s.attendance_pct !== null && s.attendance_pct !== undefined) {
      return Number(s.attendance_pct) < t;
    }
    return false;
  });

  const hasPendingAttendance = validAttendance.length < subjects.length;
  const allEligible = subjects.length > 0 && !hasPendingAttendance && shortageSubjects.length === 0;

  const scoredSubjects = subjects.filter((subject) => subject.total_internal_marks != null);
  const totalCieEarned = scoredSubjects.reduce((sum, subject) => sum + Number(subject.total_internal_marks), 0);
  const totalCiePossible = scoredSubjects.reduce((sum, subject) => sum + Number(subject.max_internal_marks), 0);
  const ciePercentage = totalCiePossible > 0 ? ((totalCieEarned / totalCiePossible) * 100).toFixed(1) : null;

  // Counts for filter pills
  const theoryCount = subjects.filter((s) => s.subject_type === "theory").length;
  const labCount = subjects.filter((s) => s.subject_type === "lab").length;
  const shortageCount = shortageSubjects.length;

  const filteredSubjects = subjects.filter((s) => {
    if (courseFilter === "theory") return s.subject_type === "theory";
    if (courseFilter === "lab") return s.subject_type === "lab";
    if (courseFilter === "shortage") {
      const t = s.attendance_threshold ? Number(s.attendance_threshold) : defaultThreshold;
      return s.is_eligible === false || (s.attendance_pct !== null && Number(s.attendance_pct) < t);
    }
    return true;
  });

  return (
    <div className="min-h-screen bg-[#F5F6F1] animate-acad-enter text-[#111310] flex flex-col font-sans">
      {/* 2-tier Horizontal Application Header */}
      <AppHeader
        activeTab={activeTab}
        onTabChange={(k) => setActiveTab(k as any)}
        termText={termDisplay}
        statusBadge="Student Portal"
        navItems={[
          { key: "overview", label: "Overview & Progress", icon: GraduationCap },
          { key: "marks", label: "Internal Marks", icon: Award },
          { key: "attendance", label: "Attendance & Clearance", icon: Clock },
          { key: "streaks", label: "Attendance Streaks", icon: Flame },
          { key: "timetable", label: "Weekly Timetable", icon: Calendar },
        ]}
      />

      <main className="w-full flex-1 max-w-[1440px] mx-auto px-4 sm:px-6 lg:px-8 py-6">
        {/* Top Breadcrumb Context */}
        <div className="flex items-center justify-between text-xs text-[#72796B] mb-5">
          <div className="flex items-center gap-2">
            <span className="inline-flex items-center gap-1.5 font-medium text-[#111310]">
              <GraduationCap className="w-4 h-4" /> Student Portal
            </span>
            <span>/</span>
            <span className="text-[#111310] font-semibold">
              {activeTab === "overview"
                ? "Academic Progress & Enrolled Courses"
                : activeTab === "marks"
                ? "Continuous Internal Evaluation (CIE)"
                : activeTab === "streaks"
                ? "Attendance Streaks & Milestones"
                : activeTab === "timetable"
                ? "Weekly Class & Lab Schedule"
                : "Attendance Breakdown & Statutory Standing"}
            </span>
            <span>/</span>
            <span className="px-2 py-0.5 rounded-md bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px]">
              {student.roll_no}
            </span>
          </div>
          <div className="hidden sm:flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-emerald-500 animate-pulse"></span>
            <span className="text-xs font-medium text-[#72796B]">Academic Records Synced</span>
          </div>
        </div>

        {/* Ambient Decorative Student Standing Identity Banner */}
        <div className="relative w-full overflow-hidden rounded-2xl bg-[#FFFFFF] border border-[#E7EAE0] p-6 lg:p-8 shadow-xs mb-8">
          {/* Subtle Decorative Ambient Scrims */}
          <div className="absolute -right-16 -top-16 w-80 h-80 rounded-full bg-[#EDF9B8]/40 blur-3xl pointer-events-none" />
          <div className="absolute -left-16 -bottom-16 w-72 h-72 rounded-full bg-[#F0F2EA]/50 blur-3xl pointer-events-none" />

          <div className="relative z-10 flex flex-col gap-6">
            {/* Top Identity Profile Line */}
            <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-5">
              <div className="flex items-start sm:items-center gap-4">
                <div className="relative shrink-0">
                  <div className="w-16 h-16 rounded-2xl bg-[#F0F2EA] text-[#0E1B13] flex items-center justify-center font-headline text-xl font-bold shadow-inner">
                    {initials}
                  </div>
                  <div
                    className="absolute -bottom-1 -right-1 w-5 h-5 rounded-full bg-white flex items-center justify-center shadow-xs"
                    title="Active Registered Student"
                  >
                    <span className="w-3 h-3 rounded-full bg-emerald-500"></span>
                  </div>
                </div>

                <div className="flex flex-col min-w-0">
                  <div className="flex flex-wrap items-center gap-2">
                    <h1 className="text-2xl font-bold text-[#111310] tracking-tight">{student.full_name}</h1>
                    <span className="inline-flex items-center px-2.5 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] font-mono text-xs font-bold border border-[#E7EAE0]">
                      Roll No: {student.roll_no}
                    </span>
                    <span className="inline-flex items-center px-2.5 py-0.5 rounded-full bg-[#F5F6F1] text-[#72796B] font-medium text-xs border border-[#E7EAE0]">
                      Section {student.section_name}
                      {student.lab_group_name ? ` • Lab ${student.lab_group_name}` : ""}
                    </span>
                  </div>
                  <p className="text-xs sm:text-sm text-[#72796B] mt-1 font-medium">
                    {student.program_name} &bull; {student.department_name} &bull; Admitted {student.admission_year}
                  </p>
                </div>
              </div>

              {/* Academic Progress Pill & Quick Actions */}
              <div className="flex flex-wrap items-center gap-2.5">
                <div className="flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-[#F5F6F1] border border-[#E7EAE0] text-[#72796B] text-xs font-medium">
                  <Calendar className="w-3.5 h-3.5 text-[#111310]" />
                  <span>
                    {termDisplay} &bull;{" "}
                    <strong className="text-[#111310] font-semibold">{subjects.length} Courses Enrolled</strong>
                  </span>
                </div>
                <button
                  onClick={() => window.print()}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-white border border-[#E7EAE0] hover:bg-[#F5F6F1] text-[#111310] text-xs font-semibold shadow-2xs transition-colors"
                >
                  <Printer className="w-3.5 h-3.5 text-[#111310]" />
                  <span>Print Grade Slip</span>
                </button>
              </div>
            </div>

            {/* 3 Key Decision / Metric Answer Cards */}
            <div className="grid grid-cols-1 md:grid-cols-3 gap-4 pt-1">
              {/* Metric 1: Statutory Attendance */}
              <div className="rounded-xl bg-white border border-[#E7EAE0] p-5 shadow-2xs flex flex-col justify-between relative overflow-hidden group hover:border-[#111310]/40 transition-all">
                <div>
                  <div className="flex items-center justify-between mb-3">
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B]">
                      Statutory Attendance
                    </span>
                    {allEligible ? (
                      <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-[#E5F7EE] text-[#1E7D58] text-xs font-bold border border-[#A7E5C8]">
                        <span className="w-1.5 h-1.5 rounded-full bg-[#279B78]"></span>
                        Safe Standing
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-[#FFF4E5] text-[#B25E00] text-xs font-bold border border-[#FED7AA]">
                        <AlertTriangle className="w-3 h-3 text-[#B25E00]" />
                        {shortageCount > 0 ? "Attendance Shortage" : "Attendance Pending"}
                      </span>
                    )}
                  </div>
                  <div className="flex items-baseline gap-2.5 mb-2">
                    <span className="text-3xl font-extrabold text-[#111310] tracking-tight">{validAttendance.length ? `${avgAttendance}%` : "—"}</span>
                    <span className="text-xs text-[#72796B] font-medium">
                      Across {subjects.length} registered courses
                    </span>
                  </div>
                  <div className="w-full bg-[#EDF9B8]/60 rounded-full h-2 mb-3 overflow-hidden">
                    <div
                      className={`h-2 rounded-full transition-all duration-500 ${
                        numAvgAttendance >= defaultThreshold
                          ? "bg-[#279B78]"
                          : numAvgAttendance >= 65
                          ? "bg-[#E68A00]"
                          : "bg-red-500"
                      }`}
                      style={{ width: `${Math.min(numAvgAttendance, 100)}%` }}
                    />
                  </div>
                </div>
                <div className="flex items-center justify-between text-xs text-[#72796B] pt-2 border-t border-[#E7EAE0]/50">
                  <span>Statutory Req: {defaultThreshold}.0%</span>
                  {allEligible ? (
                    <span className="text-[#1E7D58] font-bold flex items-center gap-1">
                      <CheckCircle2 className="w-3.5 h-3.5" /> Exam Eligible
                    </span>
                  ) : (
                    <span className="text-[#B25E00] font-bold flex items-center gap-1">
                      <AlertTriangle className="w-3.5 h-3.5" /> {shortageCount > 0 ? "Shortage Flagged" : "Awaiting verification"}
                    </span>
                  )}
                </div>
              </div>

              {/* Metric 2: Examination Clearance */}
              <div className="rounded-xl bg-white border border-[#E7EAE0] p-5 shadow-2xs flex flex-col justify-between relative overflow-hidden group hover:border-[#111310]/40 transition-all">
                <div>
                  <div className="flex items-center justify-between mb-3">
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B]">
                      Semester Exam Clearance
                    </span>
                    {allEligible ? (
                      <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] text-xs font-bold border border-[#D8EBA0]">
                        Clearance Granted
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-red-50 text-red-700 text-xs font-bold border border-red-200">
                        {shortageCount > 0 ? "Clearance At Risk" : "Clearance Pending"}
                      </span>
                    )}
                  </div>
                  <div className="flex flex-col mb-2">
                    <div className="flex items-center gap-2">
                      <ShieldCheck
                        className={`w-5 h-5 ${allEligible ? "text-[#111310]" : "text-amber-600"}`}
                      />
                      <span className="text-lg font-bold text-[#111310]">
                        {allEligible ? "Unrestricted Access" : shortageCount > 0 ? "Conditionally Restricted" : "Awaiting verification"}
                      </span>
                    </div>
                    <p className="text-xs text-[#72796B] mt-1.5 line-clamp-2">
                      {allEligible
                        ? "End-Term examination hall ticket criteria satisfied across all registered modules."
                        : shortageCount > 0
                          ? `Attendance shortage detected in ${shortageCount} course(s). Requires faculty & HOD clearance.`
                          : "Attendance verification is pending."}
                    </p>
                  </div>
                </div>
                <div className="pt-2 flex items-center justify-between text-xs border-t border-[#E7EAE0]/50 text-[#72796B]">
                  <span>Candidate Token: <strong className="font-mono text-[#111310]">#{student.roll_no}</strong></span>
                  <button
                    onClick={() => setActiveTab("attendance")}
                    className="text-[#111310] hover:text-[#0E1B13] font-bold inline-flex items-center gap-0.5"
                  >
                    View Clearance &rarr;
                  </button>
                </div>
              </div>

              {/* Metric 3: Internal Performance (CIE) */}
              <div className="rounded-xl bg-white border border-[#E7EAE0] p-5 shadow-2xs flex flex-col justify-between relative overflow-hidden group hover:border-[#111310]/40 transition-all">
                <div>
                  <div className="flex items-center justify-between mb-3">
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B]">
                      Internal Performance
                    </span>
                    <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-[#F0F2EA] text-[#0E1B13] text-xs font-bold border border-[#D8EBA0]">
                      CIE Benchmark
                    </span>
                  </div>
                  <div className="flex items-baseline gap-2.5 mb-2">
                    <span className="text-3xl font-extrabold text-[#111310] tracking-tight">
                      {ciePercentage !== null ? `${ciePercentage}%` : "Evaluating"}
                    </span>
                    <span className="text-xs text-[#111310] font-semibold">
                      {totalCiePossible > 0 ? `${totalCieEarned} / ${totalCiePossible} Marks` : "Assessments In Progress"}
                    </span>
                  </div>
                  <p className="text-xs text-[#72796B] mb-2 line-clamp-2">
                    Continuous Internal Evaluation benchmark across theory test cycles and laboratory practicals.
                  </p>
                </div>
                <div className="flex items-center justify-between text-xs text-[#72796B] pt-2 border-t border-[#E7EAE0]/50">
                  <span>Evaluations Recorded: <strong className="text-[#111310]">{scoredSubjects.length} subject totals</strong></span>
                  <button
                    onClick={() => setActiveTab("marks")}
                    className="text-[#111310] hover:text-[#0E1B13] font-bold"
                  >
                    Grade Details &rarr;
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* TAB 1: OVERVIEW & ENROLLED COURSES */}
        {activeTab === "overview" && (
          <div className="space-y-6 animate-acad-tab">
            {/* Filter Bar */}
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <div className="flex items-center gap-2">
                  <span className="w-2.5 h-2.5 rounded-full bg-[#111310]"></span>
                  <h2 className="text-lg font-bold text-[#111310]">Registered Courses & Academic Standing</h2>
                </div>
                <p className="text-xs text-[#72796B] mt-0.5">
                  Detailed real-time metrics for {subjects.length} enrolled subjects in {termDisplay}
                </p>
              </div>

              {/* Quick Filter Pills */}
              <div className="flex items-center gap-1.5 p-1 rounded-xl bg-[#EDF9B8]/50 border border-[#E7EAE0] self-start sm:self-auto">
                <button
                  onClick={() => setCourseFilter("all")}
                  className={`px-3 py-1 rounded-lg text-xs font-semibold transition-all ${
                    courseFilter === "all"
                      ? "bg-white text-[#111310] shadow-2xs border border-[#E7EAE0]"
                      : "text-[#72796B] hover:text-[#111310]"
                  }`}
                >
                  All ({subjects.length})
                </button>
                <button
                  onClick={() => setCourseFilter("theory")}
                  className={`px-3 py-1 rounded-lg text-xs font-semibold transition-all ${
                    courseFilter === "theory"
                      ? "bg-white text-[#111310] shadow-2xs border border-[#E7EAE0]"
                      : "text-[#72796B] hover:text-[#111310]"
                  }`}
                >
                  Theory ({theoryCount})
                </button>
                <button
                  onClick={() => setCourseFilter("lab")}
                  className={`px-3 py-1 rounded-lg text-xs font-semibold transition-all ${
                    courseFilter === "lab"
                      ? "bg-white text-[#111310] shadow-2xs border border-[#E7EAE0]"
                      : "text-[#72796B] hover:text-[#111310]"
                  }`}
                >
                  Laboratory ({labCount})
                </button>
                {shortageCount > 0 && (
                  <button
                    onClick={() => setCourseFilter("shortage")}
                    className={`px-3 py-1 rounded-lg text-xs font-semibold transition-all ${
                      courseFilter === "shortage"
                        ? "bg-amber-100 text-amber-900 shadow-2xs border border-amber-300"
                        : "text-amber-700 hover:text-amber-900"
                    }`}
                  >
                    Shortage ({shortageCount})
                  </button>
                )}
              </div>
            </div>

            {/* Courses Bento Grid (2 Columns on Desktop) */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
              {filteredSubjects.map((subj) => {
                const pct =
                  subj.attendance_pct !== null && subj.attendance_pct !== undefined
                    ? Number(subj.attendance_pct)
                    : null;
                const threshold = subj.attendance_threshold ? Number(subj.attendance_threshold) : defaultThreshold;
                const isEligible = subj.is_eligible ?? (pct !== null && pct >= threshold);

                // Margin calculations
                const held = subj.total_lectures || 0;
                const present = subj.present_count || 0;

                let marginText = "";
                let marginColor = "text-[#1E7D58]";

                if (held > 0 && pct !== null) {
                  if (pct >= threshold) {
                    const safeToMiss = Math.floor((present - (threshold / 100) * held) / (threshold / 100));
                    marginText = safeToMiss > 0 ? `+${safeToMiss} Classes Safe Margin` : "On Statutory Threshold";
                  } else {
                    const needed = Math.ceil(((threshold / 100) * held - present) / (1 - threshold / 100));
                    marginText = `-${needed > 0 ? needed : 1} Class Shortage Deficit`;
                    marginColor = "text-[#B25E00]";
                  }
                } else {
                  marginText = "Awaiting attendance verification";
                }

                // Progress Bar styling
                let barColor = "bg-[#279B78]";
                if (pct !== null) {
                  if (pct < 65) barColor = "bg-red-500";
                  else if (pct < threshold) barColor = "bg-[#E68A00]";
                }

                return (
                  <div
                    key={subj.subject_assignment_id}
                    className="flex flex-col justify-between rounded-2xl bg-white border border-[#E7EAE0] p-6 shadow-xs hover:shadow-md transition-all group"
                  >
                    <div>
                      {/* Course Header */}
                      <div className="flex items-start justify-between gap-3 mb-4">
                        <div className="flex flex-col min-w-0">
                          <div className="flex items-center gap-2 mb-1">
                            <span className="px-2 py-0.5 rounded-md bg-[#EDF9B8] text-[#0E1B13] font-mono text-xs font-bold border border-[#E7EAE0]">
                              {subj.subject_code}
                            </span>
                            <span className="text-xs text-[#72796B] font-medium capitalize">
                              {subj.subject_type === "lab" ? "Practical / Lab" : "Theory Course"}
                            </span>
                            {subj.is_elective && (
                              <span className="px-2 py-0.5 rounded-md bg-[#F0F2EA] text-[#0E1B13] text-[11px] font-semibold border border-[#D8EBA0]">
                                Elective
                              </span>
                            )}
                          </div>
                          <h3 className="text-base font-bold text-[#111310] truncate">{subj.subject_name}</h3>
                          <span className="text-xs text-[#72796B] mt-0.5 flex items-center gap-1.5">
                            <UserIcon className="w-3.5 h-3.5 text-[#111310]" />
                            Faculty: {subj.faculty_name}
                          </span>
                        </div>

                        {/* Eligibility Status Pill */}
                        <div className="shrink-0">
                          {pct === null ? (
                            <span className="text-xs text-[#72796B]">Pending</span>
                          ) : isEligible ? (
                            <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#E5F7EE] text-[#1E7D58] text-xs font-bold border border-[#A7E5C8]">
                              <CheckCircle2 className="w-3.5 h-3.5" /> Eligible
                            </span>
                          ) : (
                            <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#FFF4E5] text-[#B25E00] text-xs font-bold border border-[#FED7AA]">
                              <AlertTriangle className="w-3.5 h-3.5" /> Below {threshold}%
                            </span>
                          )}
                        </div>
                      </div>

                      {/* Attendance Meter */}
                      <div className="rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] p-4 mb-4">
                        <div className="flex items-center justify-between text-xs mb-2">
                          <span className="text-[#72796B] font-medium flex items-center gap-1.5">
                            <Clock className="w-3.5 h-3.5 text-[#111310]" /> Attendance Record
                          </span>
                          <span className="font-bold text-[#111310]">
                            {subj.present_count ?? 0} / {subj.total_lectures ?? 0} Sessions{" "}
                            <span className={pct !== null && pct >= threshold ? "text-[#1E7D58]" : "text-[#B25E00]"}>
                              ({pct !== null ? `${pct}%` : "No sessions held"})
                            </span>
                          </span>
                        </div>
                        <div className="w-full bg-[#EDF9B8]/80 rounded-full h-2.5 overflow-hidden">
                          <div
                            className={`h-full transition-all duration-500 rounded-full ${barColor}`}
                            style={{ width: `${Math.min(pct ?? 0, 100)}%` }}
                          />
                        </div>
                        <div className="flex justify-between items-center mt-2.5 text-[11px] text-[#72796B]">
                          <span>Threshold: {threshold}% ({Math.ceil((threshold / 100) * (subj.total_lectures || 0))} sessions)</span>
                          <span className={`font-semibold ${marginColor}`}>{marginText}</span>
                        </div>
                      </div>
                    </div>

                    {/* Internal Marks Breakdown */}
                    <div className="mt-2 pt-3 border-t border-[#E7EAE0]">
                      <div className="flex items-center justify-between mb-2.5">
                        <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B] flex items-center gap-1.5">
                          <FileText className="w-3.5 h-3.5 text-[#111310]" /> Continuous Assessment
                        </span>
                        <span className="text-xs font-semibold text-[#111310]">
                          IT Max: {subj.max_it_marks} | Assign: {subj.max_assignment_marks}
                        </span>
                      </div>

                      <div className="grid grid-cols-4 gap-2 text-center">
                        <div className="p-2.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] flex flex-col">
                          <span className="text-[11px] font-semibold text-[#72796B]">IT 1</span>
                          <span className="text-sm font-bold text-[#111310] mt-0.5">
                            {subj.it1 !== null ? subj.it1 : <span className="text-gray-300 font-normal italic">Pending</span>}
                          </span>
                          <span className="text-[10px] text-[#72796B]">/{subj.max_it_marks}</span>
                        </div>

                        <div className="p-2.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] flex flex-col">
                          <span className="text-[11px] font-semibold text-[#72796B]">IT 2</span>
                          <span className="text-sm font-bold text-[#111310] mt-0.5">
                            {subj.it2 !== null ? subj.it2 : <span className="text-gray-300 font-normal italic">Pending</span>}
                          </span>
                          <span className="text-[10px] text-[#72796B]">/{subj.max_it_marks}</span>
                        </div>

                        <div className="p-2.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] flex flex-col">
                          <span className="text-[11px] font-semibold text-[#72796B]">IT 3</span>
                          <span className="text-sm font-bold text-[#111310] mt-0.5">
                            {subj.it3 !== null ? subj.it3 : <span className="text-gray-300 font-normal italic">Pending</span>}
                          </span>
                          <span className="text-[10px] text-[#72796B]">/{subj.max_it_marks}</span>
                        </div>

                        <div className="p-2.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] flex flex-col">
                          <span className="text-[11px] font-semibold text-[#72796B]">Assign.</span>
                          <span className="text-sm font-bold text-[#111310] mt-0.5">
                            {subj.assignment !== null ? subj.assignment : <span className="text-gray-300 font-normal italic">Pending</span>}
                          </span>
                          <span className="text-[10px] text-[#72796B]">/{subj.max_assignment_marks}</span>
                        </div>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Bottom Support & Advisory Grid */}
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-6 pt-2">
              {/* Card 1: Examination Advisory */}
              <div className="rounded-2xl bg-white border border-[#E7EAE0] p-6 shadow-xs flex flex-col justify-between">
                <div>
                  <div className="flex items-center justify-between mb-4">
                    <div className="flex items-center gap-2">
                      <ShieldCheck className="w-5 h-5 text-[#111310]" />
                      <h3 className="text-sm font-bold text-[#111310]">Hall Ticket Eligibility</h3>
                    </div>
                    <span className="px-2 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] text-[11px] font-semibold">
                      COE Verified
                    </span>
                  </div>
                  <div className="p-3.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] mb-3 text-xs space-y-1.5">
                    <div className="flex items-center justify-between">
                      <span className="text-[#72796B]">Candidate Reg No.</span>
                      <span className="font-mono font-semibold text-[#111310]">{student.roll_no}</span>
                    </div>
                    <div className="flex items-center justify-between">
                      <span className="text-[#72796B]">Academic Program</span>
                      <span className="font-semibold text-[#111310]">{student.program_name}</span>
                    </div>
                    <div className="flex items-center justify-between">
                      <span className="text-[#72796B]">Eligible Modules</span>
                      <span className="font-semibold text-[#1E7D58]">
                        {subjects.filter((subject) => subject.is_eligible === true).length} of {subjects.length} Cleared
                      </span>
                    </div>
                  </div>
                  <p className="text-xs text-[#72796B] leading-relaxed">
                    {allEligible
                      ? "All courses satisfy university statutory regulations. Your end-semester hall ticket is cleared for generation."
                      : shortageCount > 0
                        ? "Attendance deficit in one or more subjects may prevent issuance of end-term hall ticket without approved condonation."
                        : "Attendance verification is pending."}
                  </p>
                </div>
                <div className="mt-4 pt-4 border-t border-[#E7EAE0]">
                  <button
                    onClick={() => setShowCondonationModal(true)}
                    className="w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-[#EDF9B8] hover:bg-[#E7EAE0] text-[#0E1B13] text-xs font-semibold transition-colors"
                  >
                    <Info className="w-4 h-4 text-[#111310]" />
                    <span>Condonation Guidelines</span>
                  </button>
                </div>
              </div>

              {/* Card 2: Academic Department & Section */}
              <div className="rounded-2xl bg-white border border-[#E7EAE0] p-6 shadow-xs flex flex-col justify-between">
                <div>
                  <div className="flex items-center justify-between mb-4">
                    <div className="flex items-center gap-2">
                      <BookOpen className="w-5 h-5 text-[#111310]" />
                      <h3 className="text-sm font-bold text-[#111310]">Curriculum Cohort</h3>
                    </div>
                    <span className="px-2 py-0.5 rounded-full bg-[#F0F2EA] text-[#0E1B13] text-[11px] font-semibold">
                      Department
                    </span>
                  </div>
                  <div className="p-3.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] mb-3 text-xs space-y-2">
                    <div>
                      <p className="text-[11px] text-[#72796B]">Department</p>
                      <p className="font-semibold text-[#111310]">{student.department_name}</p>
                    </div>
                    <div className="grid grid-cols-2 gap-2 pt-1">
                      <div>
                        <p className="text-[11px] text-[#72796B]">Assigned Section</p>
                        <p className="font-semibold text-[#111310]">Section {student.section_name}</p>
                      </div>
                      <div>
                        <p className="text-[11px] text-[#72796B]">Lab Group</p>
                        <p className="font-semibold text-[#111310]">
                          {student.lab_group_name ? `Group ${student.lab_group_name}` : "General"}
                        </p>
                      </div>
                    </div>
                  </div>
                  <p className="text-xs text-[#72796B] leading-relaxed">
                    Subject assignments, timetable schedules, and laboratory allocations are managed by your Department Head.
                  </p>
                </div>
                <div className="mt-4 pt-4 border-t border-[#E7EAE0]">
                  <button
                    onClick={() => setActiveTab("marks")}
                    className="w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-white border border-[#E7EAE0] hover:bg-[#F5F6F1] text-[#111310] text-xs font-semibold transition-colors"
                  >
                    <span>View All Internal Marks</span>
                    <ChevronRight className="w-4 h-4 text-[#72796B]" />
                  </button>
                </div>
              </div>

              {/* Card 3: Quick Action & Self-Service Utility */}
              <div className="rounded-2xl bg-white border border-[#E7EAE0] p-6 shadow-xs flex flex-col justify-between">
                <div>
                  <div className="flex items-center justify-between mb-4">
                    <div className="flex items-center gap-2">
                      <FileSpreadsheet className="w-5 h-5 text-[#111310]" />
                      <h3 className="text-sm font-bold text-[#111310]">Student Self-Service</h3>
                    </div>
                    <span className="px-2 py-0.5 rounded-full bg-[#E5F7EE] text-[#1E7D58] text-[11px] font-semibold">
                      Online
                    </span>
                  </div>
                  <p className="text-xs text-[#72796B] mb-4 leading-relaxed">
                    Official academic records are updated in real-time by your subject faculty after each session and internal test.
                  </p>
                  <div className="space-y-2">
                    <button
                      onClick={() => window.print()}
                      className="w-full inline-flex items-center justify-between p-3 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] hover:border-[#111310]/40 text-xs font-semibold text-[#111310] transition-all"
                    >
                      <span className="flex items-center gap-2">
                        <Printer className="w-4 h-4 text-[#111310]" /> Download Semester Grade Slip (.pdf)
                      </span>
                      <ChevronRight className="w-4 h-4 text-[#72796B]" />
                    </button>
                    <button
                      onClick={() => setActiveTab("attendance")}
                      className="w-full inline-flex items-center justify-between p-3 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] hover:border-[#111310]/40 text-xs font-semibold text-[#111310] transition-all"
                    >
                      <span className="flex items-center gap-2">
                        <Clock className="w-4 h-4 text-[#111310]" /> Full Attendance Clearance Audit
                      </span>
                      <ChevronRight className="w-4 h-4 text-[#72796B]" />
                    </button>
                  </div>
                </div>
                <div className="mt-4 pt-4 border-t border-[#E7EAE0] text-[11px] text-[#72796B] text-center">
                  University Academic ERP &bull; AcadTrack
                </div>
              </div>
            </div>
          </div>
        )}

        {/* TAB 2: INTERNAL MARKS BREAKDOWN */}
        {activeTab === "marks" && (
          <div className="space-y-6 animate-acad-tab">
            {/* Header info */}
            <div className="bg-white border border-[#E7EAE0] rounded-2xl p-6 shadow-xs flex flex-col md:flex-row items-start md:items-center justify-between gap-4">
              <div>
                <h2 className="text-lg font-bold text-[#111310] flex items-center gap-2">
                  <Award className="w-5 h-5 text-[#111310]" /> Continuous Internal Evaluation (CIE) Marks
                </h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Full assessment record across Internal Tests (IT1, IT2, IT3) and Coursework Assignments
                </p>
              </div>
              <div className="flex items-center gap-3">
                <div className="bg-[#F5F6F1] border border-[#E7EAE0] px-3.5 py-2 rounded-xl text-right">
                  <p className="text-[10px] text-[#72796B] font-semibold uppercase">Total CIE Aggregate</p>
                  <p className="text-lg font-bold text-[#111310]">
                    {totalCieEarned} <span className="text-xs text-[#72796B] font-normal">/ {totalCiePossible}</span>
                  </p>
                </div>
                <button
                  onClick={() => window.print()}
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white text-xs font-semibold rounded-xl transition-colors shadow-2xs inline-flex items-center gap-1.5"
                >
                  <Printer className="w-3.5 h-3.5" />
                  <span>Print Marks</span>
                </button>
              </div>
            </div>

            {/* Marks Table */}
            <div className="bg-white border border-[#E7EAE0] rounded-2xl shadow-xs overflow-hidden">
              <div className="overflow-x-auto">
                <table className="w-full text-left border-collapse text-xs">
                  <thead>
                    <tr className="bg-[#F5F6F1] border-b border-[#E7EAE0] text-[#72796B] uppercase tracking-wider font-semibold text-[11px]">
                      <th className="py-3.5 px-4">Subject</th>
                      <th className="py-3.5 px-3">Type</th>
                      <th className="py-3.5 px-3">Faculty</th>
                      <th className="py-3.5 px-3 text-center">IT 1</th>
                      <th className="py-3.5 px-3 text-center">IT 2</th>
                      <th className="py-3.5 px-3 text-center">IT 3</th>
                      <th className="py-3.5 px-3 text-center">Assignment</th>
                      <th className="py-3.5 px-4 text-right">Course Total</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E7EAE0]">
                    {subjects.map((subj) => {
                      const totalEarned = subj.total_internal_marks;
                      const totalMax = subj.max_internal_marks;

                      return (
                        <tr key={subj.subject_assignment_id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                          <td className="py-4 px-4">
                            <div className="flex items-center gap-2">
                              <span className="font-mono font-bold text-[#0E1B13] bg-[#EDF9B8] px-2 py-0.5 rounded border border-[#E7EAE0]">
                                {subj.subject_code}
                              </span>
                              <span className="font-bold text-[#111310]">{subj.subject_name}</span>
                            </div>
                          </td>
                          <td className="py-4 px-3">
                            <span className="capitalize px-2 py-0.5 rounded-full text-[11px] font-semibold bg-[#F5F6F1] text-[#72796B] border border-[#E7EAE0]">
                              {subj.subject_type}
                            </span>
                          </td>
                          <td className="py-4 px-3 text-[#72796B]">{subj.faculty_name}</td>
                          <td className="py-4 px-3 text-center">
                            {subj.it1 !== null ? (
                              <span className="font-bold text-[#111310]">
                                {subj.it1} <span className="text-[#72796B] font-normal text-[10px]">/{subj.max_it_marks}</span>
                              </span>
                            ) : (
                              <span className="text-gray-300 italic">Pending</span>
                            )}
                          </td>
                          <td className="py-4 px-3 text-center">
                            {subj.it2 !== null ? (
                              <span className="font-bold text-[#111310]">
                                {subj.it2} <span className="text-[#72796B] font-normal text-[10px]">/{subj.max_it_marks}</span>
                              </span>
                            ) : (
                              <span className="text-gray-300 italic">Pending</span>
                            )}
                          </td>
                          <td className="py-4 px-3 text-center">
                            {subj.it3 !== null ? (
                              <span className="font-bold text-[#111310]">
                                {subj.it3} <span className="text-[#72796B] font-normal text-[10px]">/{subj.max_it_marks}</span>
                              </span>
                            ) : (
                              <span className="text-gray-300 italic">Pending</span>
                            )}
                          </td>
                          <td className="py-4 px-3 text-center">
                            {subj.assignment !== null ? (
                              <span className="font-bold text-[#111310]">
                                {subj.assignment}{" "}
                                <span className="text-[#72796B] font-normal text-[10px]">/{subj.max_assignment_marks}</span>
                              </span>
                            ) : (
                              <span className="text-gray-300 italic">Pending</span>
                            )}
                          </td>
                          <td className="py-4 px-4 text-right">
                            {totalEarned != null ? (
                              <span className="font-bold text-[#111310]">
                                {totalEarned}{" "}
                                <span className="text-[#72796B] font-normal text-[10px]">/ {totalMax}</span>
                              </span>
                            ) : (
                              <span className="text-gray-300 italic">Pending</span>
                            )}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>

            {/* Assessment Regulations Note */}
            <div className="bg-[#F5F6F1] border border-[#E7EAE0] rounded-2xl p-5 flex items-start gap-3 text-xs text-[#72796B]">
              <Info className="w-5 h-5 text-[#111310] shrink-0 mt-0.5" />
              <div>
                <p className="font-bold text-[#111310]">Continuous Assessment Regulations</p>
                <p className="mt-1 leading-relaxed">
                  Internal tests (IT1, IT2, IT3) and Assignments are evaluated as per institutional academic council guidelines.
                  For queries regarding missing or disputed marks, please contact your respective course faculty member.
                </p>
              </div>
            </div>
          </div>
        )}

        {/* TAB 3: ATTENDANCE BREAKDOWN & CLEARANCE */}
        {activeTab === "attendance" && (
          <div className="space-y-6 animate-acad-tab">
            {/* Header info */}
            <div className="bg-white border border-[#E7EAE0] rounded-2xl p-6 shadow-xs flex flex-col md:flex-row items-start md:items-center justify-between gap-4">
              <div>
                <h2 className="text-lg font-bold text-[#111310] flex items-center gap-2">
                  <Clock className="w-5 h-5 text-[#111310]" /> Attendance Audit & Statutory Examination Standing
                </h2>
                <p className="text-xs text-[#72796B] mt-1">
                  University attendance requirement: {defaultThreshold}% mandatory attendance in each course for final exam clearance.
                </p>
              </div>
              <div className="flex items-center gap-3">
                <span
                  className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-bold ${
                    allEligible
                      ? "bg-[#E5F7EE] text-[#1E7D58] border border-[#A7E5C8]"
                      : "bg-[#FFF4E5] text-[#B25E00] border border-[#FED7AA]"
                  }`}
                >
                  {allEligible ? (
                    <>
                      <CheckCircle2 className="w-4 h-4" /> All Subjects Cleared
                    </>
                  ) : (
                    <>
                      <AlertTriangle className="w-4 h-4" /> {shortageCount > 0 ? `${shortageCount} Subject Shortage` : "Clearance Pending"}
                    </>
                  )}
                </span>
                <button
                  onClick={() => setShowCondonationModal(true)}
                  className="px-3.5 py-1.5 rounded-xl bg-[#EDF9B8] text-[#0E1B13] text-xs font-semibold hover:bg-[#E7EAE0] transition-colors"
                >
                  Leave / Condonation
                </button>
              </div>
            </div>

            {/* Attendance Table */}
            <div className="bg-white border border-[#E7EAE0] rounded-2xl shadow-xs overflow-hidden">
              <div className="overflow-x-auto">
                <table className="w-full text-left border-collapse text-xs">
                  <thead>
                    <tr className="bg-[#F5F6F1] border-b border-[#E7EAE0] text-[#72796B] uppercase tracking-wider font-semibold text-[11px]">
                      <th className="py-3.5 px-4">Subject</th>
                      <th className="py-3.5 px-3">Type</th>
                      <th className="py-3.5 px-3">Faculty</th>
                      <th className="py-3.5 px-3 text-center">Sessions Held</th>
                      <th className="py-3.5 px-3 text-center">Sessions Attended</th>
                      <th className="py-3.5 px-4 text-center">Attendance %</th>
                      <th className="py-3.5 px-3 text-center">Threshold</th>
                      <th className="py-3.5 px-4 text-right">Clearance Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E7EAE0]">
                    {subjects.map((subj) => {
                      const pct =
                        subj.attendance_pct !== null && subj.attendance_pct !== undefined
                          ? Number(subj.attendance_pct)
                          : null;
                      const threshold = subj.attendance_threshold ? Number(subj.attendance_threshold) : defaultThreshold;
                      const isEligible = subj.is_eligible ?? (pct !== null && pct >= threshold);

                      return (
                        <tr key={subj.subject_assignment_id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                          <td className="py-4 px-4">
                            <div className="flex items-center gap-2">
                              <span className="font-mono font-bold text-[#0E1B13] bg-[#EDF9B8] px-2 py-0.5 rounded border border-[#E7EAE0]">
                                {subj.subject_code}
                              </span>
                              <span className="font-bold text-[#111310]">{subj.subject_name}</span>
                            </div>
                          </td>
                          <td className="py-4 px-3">
                            <span className="capitalize px-2 py-0.5 rounded-full text-[11px] font-semibold bg-[#F5F6F1] text-[#72796B] border border-[#E7EAE0]">
                              {subj.subject_type}
                            </span>
                          </td>
                          <td className="py-4 px-3 text-[#72796B]">{subj.faculty_name}</td>
                          <td className="py-4 px-3 text-center font-semibold text-[#111310]">
                            {subj.total_lectures ?? 0}
                          </td>
                          <td className="py-4 px-3 text-center font-semibold text-[#111310]">
                            {subj.present_count ?? 0}
                          </td>
                          <td className="py-4 px-4 text-center">
                            <div className="flex flex-col items-center">
                              <span
                                className={`font-extrabold text-sm ${
                                  pct !== null && pct >= threshold
                                    ? "text-[#1E7D58]"
                                    : pct !== null
                                    ? "text-[#B25E00]"
                                    : "text-gray-400"
                                }`}
                              >
                                {pct !== null ? `${pct}%` : "N/A"}
                              </span>
                              <div className="w-16 bg-[#EDF9B8] rounded-full h-1.5 mt-1 overflow-hidden">
                                <div
                                  className={`h-full rounded-full ${
                                    pct !== null && pct >= threshold ? "bg-[#279B78]" : "bg-[#E68A00]"
                                  }`}
                                  style={{ width: `${Math.min(pct ?? 0, 100)}%` }}
                                />
                              </div>
                            </div>
                          </td>
                          <td className="py-4 px-3 text-center font-medium text-[#72796B]">{threshold}%</td>
                          <td className="py-4 px-4 text-right">
                            {pct === null ? (
                              <span className="text-xs text-[#72796B]">Pending</span>
                            ) : isEligible ? (
                              <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#E5F7EE] text-[#1E7D58] font-bold text-xs border border-[#A7E5C8]">
                                <CheckCircle2 className="w-3.5 h-3.5" /> Eligible
                              </span>
                            ) : (
                              <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#FFF4E5] text-[#B25E00] font-bold text-xs border border-[#FED7AA]">
                                <AlertTriangle className="w-3.5 h-3.5" /> Shortage
                              </span>
                            )}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>

            {/* Attendance Rules Accordion / Guide */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div className="p-5 rounded-2xl bg-[#FFFFFF] border border-[#E7EAE0]">
                <h4 className="text-xs font-bold uppercase tracking-wider text-[#111310] mb-2 flex items-center gap-1.5">
                  <ShieldCheck className="w-4 h-4" /> Examination Eligibility Criteria
                </h4>
                <p className="text-xs text-[#72796B] leading-relaxed">
                  Students must secure minimum {defaultThreshold}% attendance in every registered theory and laboratory subject.
                  Students falling between 65% - 74.9% due to medical or approved university duties may apply for condonation.
                </p>
              </div>

              <div className="p-5 rounded-2xl bg-[#FFFFFF] border border-[#E7EAE0]">
                <h4 className="text-xs font-bold uppercase tracking-wider text-[#111310] mb-2 flex items-center gap-1.5">
                  <Clock className="w-4 h-4" /> Attendance Freeze & Review
                </h4>
                <p className="text-xs text-[#72796B] leading-relaxed">
                  Attendance is locked and submitted directly by subject faculty after each class slot. Discrepancies must be
                  reported to the course instructor within 48 hours of session recording.
                </p>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 4: ATTENDANCE STREAKS ================= */}
        {activeTab === "streaks" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
              <div className="bg-[#111310] text-white rounded-2xl p-6 border border-[#2A3023]">
                <div className="text-xs text-[#8D9484] font-semibold uppercase">Current Lecture Streak</div>
                <div className="text-3xl font-extrabold text-[#C9F238] mt-1">
                  {streaks?.current_lecture_streak ?? 0} lectures
                </div>
              </div>
              <div className="bg-white rounded-2xl p-6 border border-[#E7EAE0]">
                <div className="text-xs text-[#72796B] font-semibold uppercase">Longest Lecture Streak</div>
                <div className="text-3xl font-extrabold text-[#111310] mt-1">
                  {streaks?.longest_lecture_streak ?? 0} lectures
                </div>
              </div>
              <div className="bg-white rounded-2xl p-6 border border-[#E7EAE0]">
                <div className="text-xs text-[#72796B] font-semibold uppercase">Daily Teaching Streak</div>
                <div className="text-3xl font-extrabold text-[#111310] mt-1">
                  {streaks?.current_daily_streak ?? 0} days
                </div>
              </div>
            </div>

            {streaks?.achievements?.length > 0 && (
              <div className="bg-white rounded-2xl p-6 border border-[#E7EAE0]">
                <h3 className="text-sm font-bold text-[#111310] mb-3">Streak Milestones</h3>
                <div className="flex flex-wrap gap-2">
                  {streaks.achievements.map((a: any) => (
                    <span
                      key={a.sessions}
                      className={`px-3 py-1.5 rounded-full text-xs font-bold border ${
                        a.earned
                          ? "bg-[#C9F238] text-[#111310] border-[#111310]"
                          : "bg-[#F5F6F1] text-[#72796B] border-[#E7EAE0]"
                      }`}
                    >
                      {a.sessions} Sessions {a.earned ? "✓" : ""}
                    </span>
                  ))}
                </div>
              </div>
            )}

            <div className="bg-white rounded-2xl p-6 border border-[#E7EAE0]">
              <h3 className="text-sm font-bold text-[#111310] mb-4">Subject-Wise Streaks</h3>
              <div className="overflow-x-auto">
                <table className="w-full text-xs text-left">
                  <thead className="text-[#72796B] border-b border-[#E7EAE0]">
                    <tr>
                      <th className="py-2 pr-3 font-bold">Subject</th>
                      <th className="py-2 px-3 font-bold">Current Streak</th>
                      <th className="py-2 pl-3 font-bold">Longest Streak</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(streaks?.subjects || []).map((s: any) => (
                      <tr key={s.subject_id} className="border-b border-[#E7EAE0]/60">
                        <td className="py-2.5 pr-3 font-semibold text-[#111310]">
                          <span className="font-mono bg-[#EDF9B8] px-2 py-0.5 rounded mr-2">{s.subject_code}</span>
                          {s.subject_name}
                        </td>
                        <td className="py-2.5 px-3 font-mono font-bold">{s.current_streak}</td>
                        <td className="py-2.5 pl-3 font-mono">{s.longest_streak}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 5: WEEKLY TIMETABLE ================= */}
        {activeTab === "timetable" && (
          <div className="bg-white rounded-2xl p-6 border border-[#E7EAE0] animate-acad-tab">
            <h3 className="text-base font-bold text-[#111310] mb-4">Weekly Class &amp; Lab Schedule</h3>
            {timetableSlots.length === 0 ? (
              <p className="text-xs text-[#72796B]">No timetable slots found for your section.</p>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                {[1, 2, 3, 4, 5, 6].map((day) => {
                  const dayNames = ["", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
                  const daySlots = timetableSlots
                    .filter((s) => Number(s.day_of_week) === day)
                    .sort((a, b) => Number(a.period_no) - Number(b.period_no));
                  return (
                    <div key={day} className="p-4 rounded-2xl bg-[#F5F6F1] border border-[#E7EAE0] space-y-2.5">
                      <div className="text-xs font-bold uppercase tracking-wider text-[#111310]">
                        {dayNames[day]}
                      </div>
                      {daySlots.length === 0 ? (
                        <div className="text-xs text-[#72796B]">No classes</div>
                      ) : (
                        daySlots.map((slot) => (
                          <div key={slot.id} className="p-3 rounded-xl bg-white border border-[#E7EAE0] text-xs">
                            <div className="flex items-center justify-between font-bold text-[#111310]">
                              <span>{slot.subject_code}</span>
                              <span className="font-mono text-[11px] text-[#72796B]">
                                {String(slot.start_time).slice(0, 5)}–{String(slot.end_time).slice(0, 5)}
                              </span>
                            </div>
                            <div className="text-[#72796B] mt-0.5">{slot.subject_name}</div>
                            <div className="text-[11px] text-[#72796B] mt-1">
                              Room {slot.room} • {slot.faculty_name}
                            </div>
                          </div>
                        ))
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}
      </main>

      {/* Condonation & Leave Guidelines Modal */}
      {showCondonationModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/40 backdrop-blur-xs">
          <div className="w-full max-w-lg rounded-2xl bg-white p-6 shadow-xl border border-[#E7EAE0] flex flex-col space-y-4 animate-in fade-in zoom-in-95 duration-150">
            <div className="flex items-center justify-between pb-3 border-b border-[#E7EAE0]">
              <div className="flex items-center gap-2.5">
                <div className="w-9 h-9 rounded-xl bg-[#EDF9B8] text-[#0E1B13] flex items-center justify-center">
                  <Info className="w-5 h-5 text-[#111310]" />
                </div>
                <div>
                  <h3 className="text-sm font-bold text-[#111310]">Attendance Condonation Guidelines</h3>
                  <p className="text-[11px] text-[#72796B]">Dean of Academic Affairs Official Regulations</p>
                </div>
              </div>
              <button
                onClick={() => setShowCondonationModal(false)}
                className="p-1 rounded-lg text-[#72796B] hover:bg-[#F5F6F1] transition-colors"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="text-xs text-[#72796B] space-y-3 leading-relaxed">
              <p>
                Under university statutory regulations, candidates with aggregate attendance below {defaultThreshold}%
                may seek condonation on grounds of:
              </p>
              <ul className="list-disc list-inside space-y-1 pl-1 text-[#111310]">
                <li>Medical hospitalisation or medical leave with authorized medical officer certificate.</li>
                <li>Participation in inter-university cultural, sports, or NCC / NSS authorized events.</li>
                <li>University-sanctioned research project visits or conferences.</li>
              </ul>
              <div className="p-3 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] text-[#111310]">
                <p className="font-semibold text-[#0E1B13] mb-1">Condonation Threshold Limit:</p>
                <p className="text-[11px] text-[#72796B]">
                  Condonation cannot be granted if attendance is below 65% under any circumstances as mandated by the Academic Council.
                </p>
              </div>
              <p className="text-[11px]">
                Submit the original documentation along with a signed recommendation from your Department Head to the Office of the Controller of Examinations within 5 working days.
              </p>
            </div>

            <div className="pt-3 border-t border-[#E7EAE0] flex justify-end">
              <button
                onClick={() => setShowCondonationModal(false)}
                className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-semibold transition-colors"
              >
                Understood
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
