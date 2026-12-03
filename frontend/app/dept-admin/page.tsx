"use client";

import { useEffect, useState } from "react";
import AppHeader from "@/components/AppHeader";
import { apiFetch, getStoredUser } from "@/lib/api";
import { computeYearLabel, formatSectionLabel } from "@/lib/yearLabel";
import {
  BookOpen,
  Calendar,
  Users,
  Plus,
  AlertTriangle,
  CheckCircle,
  Clock,
  Layers,
  Loader2,
  Trash2,
  FileSpreadsheet,
  Download,
  Check,
  ShieldAlert,
  ChevronDown,
  GraduationCap,
} from "lucide-react";
import CsvImportWizard from "@/components/CsvImportWizard";

export default function DeptAdminDashboard() {
  const [activeTab, setActiveTab] = useState<"timetable" | "subjects" | "assignments" | "students" | "import">("timetable");
  const [importType, setImportType] = useState<"student" | "faculty" | "timetable">("student");
  const [showImportTimetableModal, setShowImportTimetableModal] = useState(false);

  // Timetable state
  const [slots, setSlots] = useState<any[]>([]);
  const [loadingSlots, setLoadingSlots] = useState(false);
  const [showAddSlot, setShowAddSlot] = useState(false);
  const [selectedSectionFilter, setSelectedSectionFilter] = useState<string>("all");
  const [slotForm, setSlotForm] = useState({
    subject_assignment_id: "",
    day_of_week: "1",
    period_no: "1",
    duration_periods: "1" as "1" | "2",
    start_time: "09:00",
    end_time: "10:00",
    room: "R204",
  });

  // Subjects & Departments state
  const [departments, setDepartments] = useState<any[]>([]);
  const [selectedDeptId, setSelectedDeptId] = useState<string>("");
  const [subjects, setSubjects] = useState<any[]>([]);
  const [loadingSubjects, setLoadingSubjects] = useState(false);
  const [showAddSubject, setShowAddSubject] = useState(false);
  const [generatingSessions, setGeneratingSessions] = useState(false);
  const [subjectForm, setSubjectForm] = useState({
    code: "",
    name: "",
    subject_type: "theory" as "theory" | "lab",
    semester: "5",
    is_elective: false,
    max_it_marks: "20",
    max_assignment_marks: "10",
  });

  // Assignments & Faculty state
  const [assignments, setAssignments] = useState<any[]>([]);
  const [facultyList, setFacultyList] = useState<any[]>([]);
  const [sections, setSections] = useState<any[]>([]);
  const [batches, setBatches] = useState<any[]>([]);
  const [students, setStudents] = useState<any[]>([]);
  const [loadingStudents, setLoadingStudents] = useState(false);
  const [selectedBatchFilter, setSelectedBatchFilter] = useState<string>("all");
  const [selectedStudentSectionFilter, setSelectedStudentSectionFilter] = useState<string>("all");
  const [currentTerm, setCurrentTerm] = useState<any | null>(null);
  const [showAddAssign, setShowAddAssign] = useState(false);
  const [sectionLabGroups, setSectionLabGroups] = useState<any[]>([]);
  const [exportingCsv, setExportingCsv] = useState(false);
  const [assignForm, setAssignForm] = useState({
    subject_id: "",
    faculty_id: "",
    section_id: "",
    lab_group_id: "",
  });

  // Notification banners
  const [bannerSuccess, setBannerSuccess] = useState<string | null>(null);
  const [bannerError, setBannerError] = useState<string | null>(null);

  useEffect(() => {
    loadAllData();
  }, []);

  useEffect(() => {
    loadStudents();
  }, [selectedBatchFilter, selectedStudentSectionFilter]);

  async function loadStudents() {
    setLoadingStudents(true);
    try {
      const params = new URLSearchParams();
      if (selectedBatchFilter !== "all") params.set("batch_id", selectedBatchFilter);
      if (selectedStudentSectionFilter !== "all") params.set("section_id", selectedStudentSectionFilter);
      const qs = params.toString();
      const stRes = await apiFetch<any[]>(`/api/academic/students${qs ? `?${qs}` : ""}`);
      setStudents(stRes);
    } catch {
      setStudents([]);
    } finally {
      setLoadingStudents(false);
    }
  }

  async function loadSectionLabGroups(sectionId: string | number) {
    if (!sectionId) {
      setSectionLabGroups([]);
      return;
    }
    try {
      const lgs = await apiFetch<any[]>(`/api/institution/lab-groups?section_id=${sectionId}`);
      setSectionLabGroups(lgs);
    } catch {
      setSectionLabGroups([]);
    }
  }

  async function loadAllData() {
    setLoadingSlots(true);
    setLoadingSubjects(true);
    try {
      const [sRes, subRes, aRes, fRes, secRes, batchRes, tRes, dRes] = await Promise.all([
        apiFetch<any[]>("/api/timetable/slots"),
        apiFetch<any[]>("/api/academic/subjects"),
        apiFetch<any[]>("/api/academic/assignments"),
        apiFetch<any[]>("/api/academic/faculty"),
        apiFetch<any[]>("/api/institution/sections"),
        apiFetch<any[]>("/api/institution/batches").catch(() => []),
        apiFetch<any>("/api/institution/academic-terms/current").catch(() => null),
        apiFetch<any[]>("/api/institution/departments").catch(() => []),
      ]);

      setSlots(sRes);
      setSubjects(subRes);
      setAssignments(aRes);
      setFacultyList(fRes);
      setSections(secRes);
      setBatches(batchRes);
      setCurrentTerm(tRes);
      setDepartments(dRes);

      const stored = getStoredUser();
      if (stored?.departmentId) {
        setSelectedDeptId(String(stored.departmentId));
      } else if (dRes.length > 0) {
        setSelectedDeptId(String(dRes[0].id));
      }

      if (aRes.length > 0) {
        const firstAssign = aRes[0];
        const isLab = firstAssign.subject_type === "lab" || Boolean(firstAssign.lab_group_id);
        setSlotForm((prev) => ({
          ...prev,
          subject_assignment_id: String(firstAssign.id),
          duration_periods: isLab ? "2" : "1",
          start_time: "09:00",
          end_time: isLab ? "11:00" : "10:00",
        }));
      }
      if (subRes.length > 0 && fRes.length > 0 && secRes.length > 0) {
        setAssignForm({
          subject_id: String(subRes[0].id),
          faculty_id: String(fRes[0].id),
          section_id: String(secRes[0].id),
          lab_group_id: "",
        });
        loadSectionLabGroups(secRes[0].id);
      }
    } catch {} finally {
      setLoadingSlots(false);
      setLoadingSubjects(false);
    }
  }

  // Add Timetable Slot with Clash Detection
  async function handleAddSlot(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);

    try {
      await apiFetch<any>("/api/timetable/slots", {
        method: "POST",
        body: JSON.stringify({
          subject_assignment_id: Number(slotForm.subject_assignment_id),
          day_of_week: Number(slotForm.day_of_week),
          period_no: Number(slotForm.period_no),
          start_time: slotForm.start_time,
          end_time: slotForm.end_time,
          room: slotForm.room,
        }),
      });

      setBannerSuccess("Timetable slot scheduled successfully!");
      setShowAddSlot(false);
      const updated = await apiFetch<any[]>("/api/timetable/slots");
      setSlots(updated);
    } catch (err: any) {
      setBannerError(err.message || "Failed to schedule slot (possible timetable clash)");
    }
  }

  async function handleDeleteSlot(id: number) {
    if (!confirm("Are you sure you want to remove this timetable slot?")) return;
    try {
      await apiFetch(`/api/timetable/slots/${id}`, { method: "DELETE" });
      setBannerSuccess("Slot deleted successfully");
      const updated = await apiFetch<any[]>("/api/timetable/slots");
      setSlots(updated);
    } catch (err: any) {
      setBannerError(err.message || "Cannot delete slot (it may have scheduled lecture sessions)");
    }
  }

  const [editingSubject, setEditingSubject] = useState<any | null>(null);
  const [editSubjectForm, setEditSubjectForm] = useState({
    max_it_marks: "20",
    max_assignment_marks: "10",
    max_final_exam_marks: "",
  });

  // Add Subject
  async function handleAddSubject(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);

    try {
      const targetDeptId = user?.departmentId || Number(selectedDeptId) || departments[0]?.id || 1;
      await apiFetch<any>("/api/academic/subjects", {
        method: "POST",
        body: JSON.stringify({
          department_id: targetDeptId,
          code: subjectForm.code.toUpperCase(),
          name: subjectForm.name,
          subject_type: subjectForm.subject_type,
          semester: Number(subjectForm.semester),
          is_elective: subjectForm.is_elective,
          max_it_marks: Number(subjectForm.max_it_marks),
          max_assignment_marks: Number(subjectForm.max_assignment_marks),
        }),
      });

      setBannerSuccess("Subject added successfully!");
      setShowAddSubject(false);
      const subRes = await apiFetch<any[]>("/api/academic/subjects");
      setSubjects(subRes);
    } catch (err: any) {
      setBannerError(err.message || "Failed to add subject");
    }
  }

  async function handleUpdateSubject(e: React.FormEvent) {
    e.preventDefault();
    if (!editingSubject) return;
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch(`/api/academic/subjects/${editingSubject.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          max_it_marks: Number(editSubjectForm.max_it_marks),
          max_assignment_marks: Number(editSubjectForm.max_assignment_marks),
          max_final_exam_marks: editSubjectForm.max_final_exam_marks.trim()
            ? Number(editSubjectForm.max_final_exam_marks)
            : null,
        }),
      });
      setBannerSuccess(`Updated ${editingSubject.code} maxima!`);
      setEditingSubject(null);
      const subRes = await apiFetch<any[]>("/api/academic/subjects");
      setSubjects(subRes);
    } catch (err: any) {
      setBannerError(err.message || "Failed to update subject");
    }
  }

  // Add Assignment
  async function handleAddAssignment(e: React.FormEvent) {
    e.preventDefault();
    if (!currentTerm) return;
    setBannerSuccess(null);
    setBannerError(null);

    try {
      await apiFetch<any>("/api/academic/assignments", {
        method: "POST",
        body: JSON.stringify({
          subject_id: Number(assignForm.subject_id),
          faculty_id: Number(assignForm.faculty_id),
          section_id: Number(assignForm.section_id),
          lab_group_id: assignForm.lab_group_id ? Number(assignForm.lab_group_id) : null,
          term_id: currentTerm.id,
        }),
      });

      setBannerSuccess("Subject assigned to faculty successfully!");
      setShowAddAssign(false);
      const aRes = await apiFetch<any[]>("/api/academic/assignments");
      setAssignments(aRes);
    } catch (err: any) {
      setBannerError(err.message || "Failed to assign subject");
    }
  }

  // Export Timetable CSV
  async function handleExportCsv() {
    if (!currentTerm) {
      setBannerError("No active academic term selected for timetable export");
      return;
    }
    setExportingCsv(true);
    setBannerError(null);
    try {
      const token = typeof window !== "undefined" ? localStorage.getItem("acadtrack_token") : null;
      const query = new URLSearchParams({
        term_id: String(currentTerm.id),
      });
      const res = await fetch(
        `${process.env.NEXT_PUBLIC_API_URL || "http://localhost:5000"}/api/timetable/slots/export-csv?${query.toString()}`,
        {
          headers: {
            ...(token ? { Authorization: `Bearer ${token}` } : {}),
          },
        },
      );
      if (!res.ok) {
        const errJson = await res.json().catch(() => ({ message: "Export failed" }));
        throw new Error(errJson.message || `Export failed with status ${res.status}`);
      }
      const blob = await res.blob();
      const url = window.URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `timetable_${currentTerm.academic_year}_${currentTerm.term_type}.csv`;
      document.body.appendChild(a);
      a.click();
      window.URL.revokeObjectURL(url);
      document.body.removeChild(a);
      setBannerSuccess("Timetable CSV downloaded successfully!");
    } catch (err: any) {
      setBannerError(err.message || "Failed to download timetable CSV");
    } finally {
      setExportingCsv(false);
    }
  }

  const days = [
    { num: 1, name: "Monday" },
    { num: 2, name: "Tuesday" },
    { num: 3, name: "Wednesday" },
    { num: 4, name: "Thursday" },
    { num: 5, name: "Friday" },
    { num: 6, name: "Saturday" },
  ];

  const periodSchedule: Record<number, { start: string; end: string; label: string }> = {
    1: { start: "09:00", end: "10:00", label: "09:00 - 10:00" },
    2: { start: "10:00", end: "11:00", label: "10:00 - 11:00" },
    3: { start: "11:15", end: "12:15", label: "11:15 - 12:15" },
    4: { start: "12:15", end: "13:15", label: "12:15 - 13:15" },
    5: { start: "14:00", end: "15:00", label: "14:00 - 15:00" },
    6: { start: "15:00", end: "16:00", label: "15:00 - 16:00" },
    7: { start: "16:00", end: "17:00", label: "16:00 - 17:00" },
  };

  // Filter slots by selected section
  const filteredSlots = selectedSectionFilter === "all"
    ? slots
    : slots.filter((s) => String(s.section_id) === selectedSectionFilter);

  const basePeriods = [1, 2, 3, 4, 5, 6, 7];
  const extraPeriods = Array.from(
    new Set(
      filteredSlots
        .map((s) => Number(s.period_no))
        .filter((p) => p > 7),
    ),
  ).sort((a, b) => a - b);
  const periods = [...basePeriods, ...extraPeriods];

  function computeSlotTimes(periodNo: number, duration: "1" | "2") {
    const start = periodSchedule[periodNo]?.start || "09:00";
    const endPeriod = duration === "2" ? periodNo + 1 : periodNo;
    const end = periodSchedule[endPeriod]?.end || periodSchedule[periodNo]?.end || "10:00";
    return { start, end };
  }

  function openAddSlotModal(dayNum?: number, periodNum?: number) {
    const p = periodNum ?? Number(slotForm.period_no || 1);
    const assign = assignments.find((a) => String(a.id) === slotForm.subject_assignment_id) || assignments[0];
    const isLab = assign ? assign.subject_type === "lab" || Boolean(assign.lab_group_id) : false;
    const dur: "1" | "2" = isLab ? "2" : "1";
    const { start, end } = computeSlotTimes(p, dur);
    setSlotForm((prev) => ({
      ...prev,
      subject_assignment_id: assign ? String(assign.id) : prev.subject_assignment_id,
      day_of_week: dayNum ? String(dayNum) : prev.day_of_week,
      period_no: String(p),
      duration_periods: dur,
      start_time: start,
      end_time: end,
    }));
    setShowAddSlot(true);
  }

  function getSlotPeriodSpan(slot: any): number {
    if (!slot.start_time || !slot.end_time) return 1;
    const [sh, sm] = String(slot.start_time).split(":").map(Number);
    const [eh, em] = String(slot.end_time).split(":").map(Number);
    const mins = (eh * 60 + em) - (sh * 60 + sm);
    if (mins >= 100) return 2;
    return 1;
  }

  async function handleGenerateSessions() {
    if (!currentTerm) {
      setBannerError("No active academic term found.");
      return;
    }
    setGeneratingSessions(true);
    setBannerSuccess(null);
    setBannerError(null);
    try {
      const start = String(currentTerm.start_date).slice(0, 10);
      const end = String(currentTerm.end_date).slice(0, 10);
      const res = await apiFetch<any>("/api/timetable/sessions/generate", {
        method: "POST",
        body: JSON.stringify({
          start_date: start,
          end_date: end,
          term_id: currentTerm.id,
        }),
      });
      setBannerSuccess(res.message || "Lecture sessions generated for the active term!");
    } catch (err: any) {
      setBannerError(err.message || "Failed to generate lecture sessions");
    } finally {
      setGeneratingSessions(false);
    }
  }

  const user = getStoredUser();
  const activeDeptName =
    departments.find((d) => String(d.id) === String(user?.departmentId || selectedDeptId))?.name ||
    subjects[0]?.department_name ||
    "Department";
  const termDisplay = currentTerm
    ? `AY ${currentTerm.academic_year} • ${currentTerm.term_type === "even" ? "Even" : "Odd"} Semester (Active)`
    : "AY 2026-27 • Active Term";

  return (
    <div className="min-h-screen bg-[#F5F6F1] animate-acad-enter flex flex-col font-sans selection:bg-[#EDF9B8] selection:text-[#0E1B13]">
      {/* ================= SHARED APPLICATION HEADER & HORIZONTAL NAV (NO SIDEBAR) ================= */}
      <AppHeader
        activeTab={activeTab}
        onTabChange={(tab) => setActiveTab(tab as any)}
        termText={termDisplay}
        statusBadge="Clash Engine Active"
        navItems={[
          { key: "timetable", label: "Timetable Grid", icon: Calendar },
          { key: "subjects", label: "Subjects Curriculum", icon: BookOpen },
          { key: "assignments", label: "Faculty Assignments", icon: Users },
          { key: "students", label: "Students Roster", icon: GraduationCap },
          { key: "import", label: "CSV Data Import", icon: FileSpreadsheet },
        ]}
      />

      <main className="w-full flex-1 max-w-[1440px] mx-auto px-4 sm:px-6 lg:px-8 py-6">
        {/* Top Breadcrumb Context */}
        <div className="flex items-center justify-between text-xs text-[#72796B] mb-4">
          <div className="flex items-center gap-2">
            <span className="inline-flex items-center gap-1.5 font-medium text-[#111310]">
              <Layers className="w-4 h-4" /> Department Administration
            </span>
            <span>/</span>
            <span className="text-[#111310] font-semibold">
              {activeTab === "timetable"
                ? "Weekly Master Timetable"
                : activeTab === "subjects"
                ? "Curriculum & Syllabi"
                : activeTab === "assignments"
                ? "Teaching Allocations"
                : activeTab === "students"
                ? "Students by Year & Batch"
                : "Departmental Data Import"}
            </span>
            <span>/</span>
            <span className="px-2 py-0.5 rounded-md bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px]">
              {activeDeptName}
            </span>
          </div>
          <div className="hidden sm:flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-emerald-500"></span>
            <span className="text-xs font-medium text-[#72796B]">Trigger Clash Guard Enabled</span>
          </div>
        </div>

        {/* Global Notifications */}
        {bannerSuccess && (
          <div className="mb-6 p-4 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs font-semibold flex items-center justify-between shadow-2xs">
            <div className="flex items-center gap-2">
              <CheckCircle className="w-4 h-4 text-emerald-600 shrink-0" />
              <span>{bannerSuccess}</span>
            </div>
            <button
              onClick={() => setBannerSuccess(null)}
              className="text-emerald-700 hover:text-emerald-900 text-sm font-bold"
            >
              ✕
            </button>
          </div>
        )}

        {bannerError && (
          <div className="mb-6 p-4 rounded-xl bg-red-50 border border-red-200 text-red-800 text-xs font-semibold flex items-center justify-between shadow-2xs">
            <div className="flex items-center gap-2">
              <AlertTriangle className="w-4 h-4 text-red-600 shrink-0" />
              <span>{bannerError}</span>
            </div>
            <button
              onClick={() => setBannerError(null)}
              className="text-red-700 hover:text-red-900 text-sm font-bold"
            >
              ✕
            </button>
          </div>
        )}

        {/* ================= TAB 1: TIMETABLE GRID & CLASH PREVENTION ================= */}
        {activeTab === "timetable" && (
          <div className="space-y-6 animate-acad-tab">
            {/* Operational Header & Controls Strip */}
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col lg:flex-row lg:items-center justify-between gap-6">
              <div className="max-w-2xl">
                <div className="inline-flex items-center gap-2 mb-2">
                  <span className="px-2.5 py-0.5 rounded-full bg-[#F0F2EA] text-[#111310] font-semibold text-[11px] uppercase tracking-wider">
                    Timetable Management
                  </span>
                  <span className="text-xs text-[#72796B]">&bull; Interval Overlap Guard</span>
                </div>
                <h1 className="text-2xl sm:text-3xl font-bold text-[#111310] tracking-tight">
                  Weekly Master Timetable &amp; Clash Prevention
                </h1>
                <p className="text-xs sm:text-sm text-[#72796B] mt-1.5 leading-relaxed">
                  Schedule lectures and laboratory sessions with automatic trigger-enforced room, faculty, section, and lab-group clash detection.
                </p>
              </div>

              {/* Action Toolbar */}
              <div className="flex flex-wrap items-center gap-2.5">
                <button
                  type="button"
                  onClick={handleGenerateSessions}
                  disabled={generatingSessions || !currentTerm}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 hover:bg-emerald-100 text-xs font-bold shadow-2xs transition disabled:opacity-50"
                  title="Generate lecture sessions for the active term"
                >
                  {generatingSessions ? <Loader2 className="w-4 h-4 animate-spin" /> : <Clock className="w-4 h-4" />}
                  <span>Generate Sessions</span>
                </button>
                <button
                  type="button"
                  onClick={handleExportCsv}
                  disabled={exportingCsv}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] text-[#111310] hover:bg-[#EDF9B8]/40 text-xs font-semibold shadow-2xs transition disabled:opacity-50"
                >
                  {exportingCsv ? <Loader2 className="w-4 h-4 animate-spin text-[#111310]" /> : <Download className="w-4 h-4 text-[#111310]" />}
                  <span>Export Timetable CSV</span>
                </button>
                <button
                  type="button"
                  onClick={() => setShowImportTimetableModal(true)}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl bg-[#EDF9B8] border border-[#E7EAE0] text-[#0E1B13] hover:bg-[#E7EAE0] text-xs font-bold shadow-2xs transition"
                >
                  <FileSpreadsheet className="w-4 h-4 text-[#111310]" />
                  <span>Import Timetable CSV</span>
                </button>
                <button
                  type="button"
                  onClick={() => openAddSlotModal()}
                  className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-[#111310] hover:bg-[#0E1B13] text-white text-xs font-bold shadow-xs transition"
                >
                  <Plus className="w-4 h-4" />
                  <span>Add Timetable Slot</span>
                </button>
              </div>
            </div>

            {/* Filter Strip & Clash Guard Indicator */}
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 p-3 rounded-2xl bg-[#FFFFFF] border border-[#E7EAE0] shadow-xs">
              {/* Section Filter */}
              <div className="flex items-center justify-between px-3.5 py-2 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0]">
                <div className="flex flex-col">
                  <span className="text-[10px] uppercase font-bold text-[#72796B] tracking-wider">
                    Section Filter
                  </span>
                  <select
                    value={selectedSectionFilter}
                    onChange={(e) => setSelectedSectionFilter(e.target.value)}
                    className="bg-transparent text-xs font-bold text-[#111310] outline-none cursor-pointer mt-0.5"
                  >
                    <option value="all">All Sections ({slots.length} Slots)</option>
                    {sections.map((sec) => (
                      <option key={sec.id} value={String(sec.id)}>
                        {formatSectionLabel(sec)}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              {/* View Scope Indicator */}
              <div className="flex items-center justify-between px-3.5 py-2 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0]">
                <div className="flex flex-col">
                  <span className="text-[10px] uppercase font-bold text-[#72796B] tracking-wider">
                    Scheduling Scope
                  </span>
                  <span className="text-xs font-bold text-[#111310] mt-0.5">
                    Theory &bull; Labs &bull; Electives
                  </span>
                </div>
                <Layers className="w-4 h-4 text-[#111310]" />
              </div>

              {/* Clash Engine Status */}
              <div className="flex items-center justify-between px-3.5 py-2 rounded-xl bg-[#EDF9B8] border border-[#111310]/20">
                <div className="flex items-center gap-2">
                  <ShieldAlert className="w-4 h-4 text-[#111310]" />
                  <div className="flex flex-col">
                    <span className="text-[10px] uppercase font-bold text-[#0E1B13] tracking-wider">
                      Clash Guard Status
                    </span>
                    <span className="text-xs font-bold text-[#111310]">
                      Active &bull; Trigger Enforced
                    </span>
                  </div>
                </div>
                <span className="px-2 py-0.5 rounded-full text-[10px] font-bold bg-white text-[#111310] shadow-2xs">
                  Zero Clashes
                </span>
              </div>
            </div>

            {/* Weekly Timetable Matrix Canvas (Grouped per Section so 2-hr Labs & Parallel Batches align cleanly) */}
            {(() => {
              const sectionGroups: Array<{ key: string; title: string; subtitle: string; sectionSlots: any[] }> = [];
              if (selectedSectionFilter !== "all") {
                const sec = sections.find((s) => String(s.id) === selectedSectionFilter);
                const yrLabel = sec ? computeYearLabel(sec.start_year, sec.end_year, sec.program_level, currentTerm?.academic_year) : "";
                sectionGroups.push({
                  key: selectedSectionFilter,
                  title: sec ? `Section ${sec.name}` : "Selected Section",
                  subtitle: sec
                    ? `${sec.program_level || ""} ${sec.program_name || ""} ${yrLabel ? `• ${yrLabel}` : ""} (${sec.start_year}–${sec.end_year})`
                    : "",
                  sectionSlots: filteredSlots,
                });
              } else {
                const secIdsWithSlots = Array.from(new Set(slots.map((s) => String(s.section_id))));
                if (secIdsWithSlots.length === 0) {
                  sectionGroups.push({
                    key: "empty",
                    title: "Department Timetable",
                    subtitle: "No timetable slots scheduled yet",
                    sectionSlots: [],
                  });
                } else {
                  for (const secId of secIdsWithSlots) {
                    const secSlots = slots.filter((s) => String(s.section_id) === secId);
                    const sample = secSlots[0];
                    const secMeta = sections.find((s) => String(s.id) === secId);
                    const yrLabel = sample?.start_year
                      ? computeYearLabel(sample.start_year, sample.end_year, sample.program_level, currentTerm?.academic_year)
                      : secMeta
                      ? computeYearLabel(secMeta.start_year, secMeta.end_year, secMeta.program_level, currentTerm?.academic_year)
                      : "";
                    sectionGroups.push({
                      key: secId,
                      title: `Section ${sample?.section_name || secMeta?.name || secId}`,
                      subtitle: sample?.start_year
                        ? `${sample.program_level || ""} ${sample.program_name || ""} ${yrLabel ? `• ${yrLabel}` : ""} (${sample.start_year}–${sample.end_year})`
                        : secMeta
                        ? `${secMeta.program_level || ""} ${secMeta.program_name || ""} ${yrLabel ? `• ${yrLabel}` : ""} (${secMeta.start_year}–${secMeta.end_year})`
                        : "",
                      sectionSlots: secSlots,
                    });
                  }
                }
              }

              return (
                <div className="space-y-6">
                  {sectionGroups.map((group) => (
                    <div key={group.key} className="w-full overflow-x-auto rounded-2xl bg-white border border-[#E7EAE0] shadow-xs">
                      <div className="px-5 py-3.5 bg-[#F5F6F1] border-b border-[#E7EAE0] flex items-center justify-between">
                        <div className="flex items-center gap-2.5">
                          <span className="px-2.5 py-1 rounded-lg bg-[#111310] text-white text-xs font-bold">
                            {group.title}
                          </span>
                          {group.subtitle && (
                            <span className="text-xs font-semibold text-[#72796B]">{group.subtitle}</span>
                          )}
                        </div>
                        <span className="text-[11px] font-semibold text-[#72796B]">
                          {group.sectionSlots.length} Slot{group.sectionSlots.length === 1 ? "" : "s"} Scheduled
                        </span>
                      </div>

                      <table className="w-full min-w-[1180px] border-collapse">
                        <thead>
                          <tr className="bg-[#FFFFFF] border-b border-[#E7EAE0] text-xs font-bold text-[#72796B]">
                            <th className="w-28 min-w-[112px] p-3.5 border-r border-[#E7EAE0] text-left uppercase tracking-wider text-[#111310]">
                              Day \ Period
                            </th>
                            {periods.map((p) => (
                              <th key={p} className="min-w-[148px] p-3 text-center border-r last:border-r-0 border-[#E7EAE0]">
                                <span className="block font-bold text-[#111310]">Period {p}</span>
                                <span className="text-[10px] font-medium text-[#72796B] whitespace-nowrap">
                                  {periodSchedule[p]?.label || `Period ${p}`}
                                </span>
                              </th>
                            ))}
                          </tr>
                        </thead>
                        <tbody>
                          {days.map((d) => {
                            const cells: React.ReactNode[] = [];
                            let pIdx = 0;

                            while (pIdx < periods.length) {
                              const p = periods[pIdx];
                              const periodSlots = group.sectionSlots.filter(
                                (s) => Number(s.day_of_week) === d.num && Number(s.period_no) === p,
                              );

                              const desiredSpan = periodSlots.reduce(
                                (mx, s) => Math.max(mx, getSlotPeriodSpan(s)),
                                1,
                              );
                              const canSpanNext =
                                desiredSpan > 1 &&
                                pIdx + 1 < periods.length &&
                                periods[pIdx + 1] === p + 1;
                              const nextPeriodSlots = canSpanNext
                                ? group.sectionSlots.filter(
                                    (s) => Number(s.day_of_week) === d.num && Number(s.period_no) === p + 1,
                                  )
                                : [];

                              const span = canSpanNext && nextPeriodSlots.length === 0 ? 2 : 1;

                              cells.push(
                                <td
                                  key={p}
                                  colSpan={span}
                                  className={`p-2 border-r last:border-r-0 border-[#E7EAE0] align-middle ${
                                    span > 1 ? "bg-amber-50/25" : ""
                                  }`}
                                >
                                  {periodSlots.length === 0 ? (
                                    <button
                                      type="button"
                                      onClick={() => openAddSlotModal(d.num, p)}
                                      className="w-full py-4 text-[11px] text-[#72796B]/40 hover:text-[#111310] hover:bg-[#EDF9B8]/30 rounded-lg text-center transition group/empty"
                                      title={`Schedule slot on ${d.name} Period ${p}`}
                                    >
                                      <span className="group-hover/empty:hidden">—</span>
                                      <span className="hidden group-hover/empty:inline font-bold">+ Add</span>
                                    </button>
                                  ) : (
                                    <div
                                      className={`grid gap-1.5 ${
                                        periodSlots.length > 1 && span > 1 ? "grid-cols-2" : "grid-cols-1"
                                      }`}
                                    >
                                      {periodSlots.map((s) => {
                                        const isLab =
                                          s.subject_type === "lab" ||
                                          Boolean(s.lab_group_name) ||
                                          getSlotPeriodSpan(s) > 1;
                                        const timeRange = `${String(s.start_time).slice(0, 5)}–${String(s.end_time).slice(0, 5)}`;

                                        return (
                                          <div
                                            key={s.id}
                                            className={`group/card p-2.5 rounded-xl text-left border shadow-2xs relative transition hover:shadow-xs ${
                                              isLab
                                                ? "bg-[#FFFFFF] border-amber-300"
                                                : "bg-white border-[#E7EAE0]"
                                            }`}
                                          >
                                            <div className="flex items-center justify-between gap-1 pr-4">
                                              <div className="flex items-center gap-1 flex-wrap">
                                                <span className="font-mono font-bold text-xs text-[#111310]">
                                                  {s.subject_code}
                                                </span>
                                                {isLab && (
                                                  <span className="text-[9px] font-bold uppercase px-1.5 py-0.2 rounded bg-amber-100 text-amber-900 border border-amber-200">
                                                    LAB
                                                  </span>
                                                )}
                                              </div>
                                              {s.lab_group_name ? (
                                                <span className="text-[9px] font-bold px-1.5 py-0.2 rounded bg-amber-200/80 text-amber-950 border border-amber-300 whitespace-nowrap shrink-0">
                                                  Batch {s.lab_group_name}
                                                </span>
                                              ) : (
                                                <span className="text-[9px] font-bold px-1.5 py-0.2 rounded bg-[#EDF9B8] text-[#0E1B13] whitespace-nowrap shrink-0">
                                                  Sec {s.section_name}
                                                </span>
                                              )}
                                            </div>

                                            <p
                                              className="text-[11px] text-[#111310] font-semibold truncate mt-0.5"
                                              title={s.subject_name}
                                            >
                                              {s.subject_name}
                                            </p>

                                            <div className="flex items-center justify-between text-[10px] text-[#72796B] mt-1 pt-1 border-t border-[#E7EAE0]/50 gap-1">
                                              <span className="truncate">{s.faculty_name}</span>
                                              <span className="font-mono font-bold text-[#111310] whitespace-nowrap shrink-0">
                                                {s.room}
                                              </span>
                                            </div>

                                            <div className="flex items-center justify-between text-[9px] text-[#72796B] mt-0.5 gap-1">
                                              <span className="font-mono whitespace-nowrap">{timeRange}</span>
                                              {s.start_year && (
                                                <span className="whitespace-nowrap">
                                                  {s.program_level || ""} {String(s.start_year).slice(-2)}–{String(s.end_year).slice(-2)}
                                                </span>
                                              )}
                                            </div>

                                            <button
                                              type="button"
                                              onClick={() => handleDeleteSlot(s.id)}
                                              className="absolute top-1.5 right-1.5 opacity-0 group-hover/card:opacity-100 p-1 text-red-500 hover:text-red-700 bg-white/90 rounded transition"
                                              title="Delete slot"
                                            >
                                              <Trash2 className="w-3 h-3" />
                                            </button>
                                          </div>
                                        );
                                      })}
                                    </div>
                                  )}
                                </td>
                              );

                              pIdx += span;
                            }

                            return (
                              <tr
                                key={d.num}
                                className="border-b last:border-b-0 border-[#E7EAE0] hover:bg-[#F5F6F1]/30 transition-colors"
                              >
                                <td className="p-3.5 border-r border-[#E7EAE0] bg-[#F5F6F1]/60 align-middle">
                                  <span className="font-bold text-xs text-[#111310] block">{d.name}</span>
                                  <span className="text-[10px] text-[#72796B]">Day {d.num}</span>
                                </td>
                                {cells}
                              </tr>
                            );
                          })}
                        </tbody>
                      </table>
                    </div>
                  ))}
                </div>
              );
            })()}
          </div>
        )}

        {/* ================= TAB 2: SUBJECTS CURRICULUM ================= */}
        {activeTab === "subjects" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">Curriculum &amp; Course Syllabi</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Manage departmental theory subjects, laboratory modules, assessment maximum marks, and elective courses.
                </p>
              </div>
              <button
                type="button"
                onClick={() => setShowAddSubject(true)}
                className="inline-flex items-center gap-1.5 px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs transition"
              >
                <Plus className="w-4 h-4" /> Add Subject
              </button>
            </div>

            {/* Subjects Table */}
            <div className="bg-white rounded-2xl border border-[#E7EAE0] shadow-xs acad-card-hover overflow-hidden">
              <div className="p-5 border-b border-[#E7EAE0] flex items-center justify-between">
                <h3 className="font-bold text-sm text-[#111310]">Curriculum Modules</h3>
                <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-[#EDF9B8] text-[#0E1B13]">
                  {subjects.length} Subjects Registered
                </span>
              </div>

              <div className="overflow-x-auto">
                <table className="min-w-full divide-y divide-[#E7EAE0] text-xs">
                  <thead className="bg-[#F5F6F1]">
                    <tr>
                      <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Code
                      </th>
                      <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Subject Name
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Type
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Semester
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Category
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Max IT Marks
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Max Assign Marks
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Max Final Exam
                      </th>
                      <th className="px-4 py-3 text-right font-bold text-[#72796B] uppercase tracking-wider">
                        Action
                      </th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E7EAE0]/70 bg-white">
                    {subjects.map((sub) => (
                      <tr key={sub.id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                        <td className="px-5 py-3.5 font-mono font-bold text-[#111310]">{sub.code}</td>
                        <td className="px-5 py-3.5 font-bold text-[#111310]">{sub.name}</td>
                        <td className="px-4 py-3.5 text-center">
                          {sub.subject_type === "lab" ? (
                            <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-[10px] font-bold bg-[#F0F2EA] text-[#111310]">
                              Laboratory
                            </span>
                          ) : (
                            <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-[10px] font-bold bg-[#EDF9B8] text-[#0E1B13]">
                              Theory
                            </span>
                          )}
                        </td>
                        <td className="px-4 py-3.5 text-center font-semibold text-[#111310]">
                          Sem {sub.semester}
                        </td>
                        <td className="px-4 py-3.5 text-center">
                          {sub.is_elective ? (
                            <span className="text-[10px] font-semibold text-purple-700 bg-purple-50 px-2 py-0.5 rounded border border-purple-200">
                              Elective
                            </span>
                          ) : (
                            <span className="text-[10px] text-[#72796B]">Core Subject</span>
                          )}
                        </td>
                        <td className="px-4 py-3.5 text-center font-mono font-bold text-[#111310]">
                          {sub.max_it_marks}
                        </td>
                        <td className="px-4 py-3.5 text-center font-mono font-bold text-[#111310]">
                          {sub.max_assignment_marks}
                        </td>
                        <td className="px-4 py-3.5 text-center font-mono font-bold text-[#111310]">
                          {sub.max_final_exam_marks ?? "—"}
                        </td>
                        <td className="px-4 py-3.5 text-right">
                          <button
                            type="button"
                            onClick={() => {
                              setEditingSubject(sub);
                              setEditSubjectForm({
                                max_it_marks: String(sub.max_it_marks ?? 20),
                                max_assignment_marks: String(sub.max_assignment_marks ?? 10),
                                max_final_exam_marks:
                                  sub.max_final_exam_marks !== null && sub.max_final_exam_marks !== undefined
                                    ? String(sub.max_final_exam_marks)
                                    : "",
                              });
                            }}
                            className="px-3 py-1 rounded-lg border border-[#E7EAE0] hover:bg-[#F5F6F1] text-[11px] font-bold text-[#111310]"
                          >
                            Edit
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 3: FACULTY ASSIGNMENTS ================= */}
        {activeTab === "assignments" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">Faculty Teaching Allocations</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Assign instructors to course sections and laboratory batches for AY 2026-27.
                </p>
              </div>
              <button
                type="button"
                onClick={() => setShowAddAssign(true)}
                className="inline-flex items-center gap-1.5 px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs transition"
              >
                <Plus className="w-4 h-4" /> Assign Faculty
              </button>
            </div>

            {/* Assignments Table */}
            <div className="bg-white rounded-2xl border border-[#E7EAE0] shadow-xs acad-card-hover overflow-hidden">
              <div className="p-5 border-b border-[#E7EAE0] flex items-center justify-between">
                <h3 className="font-bold text-sm text-[#111310]">Active Subject Assignments</h3>
                <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-[#EDF9B8] text-[#0E1B13]">
                  {assignments.length} Allocations
                </span>
              </div>

              <div className="overflow-x-auto">
                <table className="min-w-full divide-y divide-[#E7EAE0] text-xs">
                  <thead className="bg-[#F5F6F1]">
                    <tr>
                      <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Subject
                      </th>
                      <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Faculty Instructor
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Section
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Target Allocation
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Subject Type
                      </th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E7EAE0]/70 bg-white">
                    {assignments.map((a) => (
                      <tr key={a.id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                        <td className="px-5 py-3.5">
                          <span className="font-mono font-bold text-[#111310] block">{a.subject_code}</span>
                          <span className="font-semibold text-[#111310]">{a.subject_name}</span>
                        </td>
                        <td className="px-5 py-3.5 font-bold text-[#111310]">
                          {a.faculty_name}
                        </td>
                        <td className="px-4 py-3.5 text-center font-semibold text-[#111310]">
                          Section {a.section_name}
                        </td>
                        <td className="px-4 py-3.5 text-center">
                          {a.lab_group_name ? (
                            <span className="inline-flex items-center px-2 py-0.5 rounded-md text-[10px] font-bold bg-amber-100 text-amber-800 border border-amber-200">
                              {a.lab_group_name}
                            </span>
                          ) : (
                            <span className="inline-flex items-center px-2 py-0.5 rounded-md text-[10px] font-semibold bg-[#EDF9B8] text-[#0E1B13]">
                              Entire Section
                            </span>
                          )}
                        </td>
                        <td className="px-4 py-3.5 text-center capitalize text-[#72796B]">
                          {a.subject_type}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 4: STUDENTS ROSTER BY YEAR & BATCH ================= */}
        {activeTab === "students" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col lg:flex-row lg:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">Departmental Student Roster</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  View and filter students across academic years (FE, SE, TE, BE) and postgraduate cohorts (ME-1, ME-2).
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <select
                  value={selectedBatchFilter}
                  onChange={(e) => {
                    setSelectedBatchFilter(e.target.value);
                    setSelectedStudentSectionFilter("all");
                  }}
                  className="px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs font-bold text-[#111310] bg-[#F5F6F1] outline-none focus:border-[#111310]"
                >
                  <option value="all">All Years &amp; Programs</option>
                  {batches.map((b) => {
                    const yr = computeYearLabel(b.start_year, b.end_year, b.program_level, currentTerm?.academic_year);
                    return (
                      <option key={b.id} value={String(b.id)}>
                        {b.program_level || ""} {b.program_name || ""} • {yr} ({b.start_year}–{b.end_year})
                      </option>
                    );
                  })}
                </select>
                <select
                  value={selectedStudentSectionFilter}
                  onChange={(e) => setSelectedStudentSectionFilter(e.target.value)}
                  className="px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs font-bold text-[#111310] bg-[#F5F6F1] outline-none focus:border-[#111310]"
                >
                  <option value="all">All Sections</option>
                  {sections
                    .filter((sec) => selectedBatchFilter === "all" || String(sec.batch_id) === selectedBatchFilter)
                    .map((sec) => (
                      <option key={sec.id} value={String(sec.id)}>
                        {formatSectionLabel(sec)}
                      </option>
                    ))}
                </select>
              </div>
            </div>

            {/* Year/Batch Quick Summary Pills */}
            {batches.length > 0 && (
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    setSelectedBatchFilter("all");
                    setSelectedStudentSectionFilter("all");
                  }}
                  className={`px-3 py-1.5 rounded-xl text-xs font-bold border transition ${
                    selectedBatchFilter === "all"
                      ? "bg-[#111310] text-white border-[#111310]"
                      : "bg-white text-[#72796B] border-[#E7EAE0] hover:text-[#111310]"
                  }`}
                >
                  All Cohorts
                </button>
                {batches.map((b) => {
                  const yr = computeYearLabel(b.start_year, b.end_year, b.program_level, currentTerm?.academic_year);
                  const active = selectedBatchFilter === String(b.id);
                  return (
                    <button
                      key={b.id}
                      type="button"
                      onClick={() => {
                        setSelectedBatchFilter(String(b.id));
                        setSelectedStudentSectionFilter("all");
                      }}
                      className={`px-3 py-1.5 rounded-xl text-xs font-bold border transition ${
                        active
                          ? "bg-[#EDF9B8] text-[#0E1B13] border-[#111310]"
                          : "bg-white text-[#111310] border-[#E7EAE0] hover:bg-[#F5F6F1]"
                      }`}
                    >
                      {b.program_level} • {yr} ({b.start_year}–{String(b.end_year).slice(-2)})
                    </button>
                  );
                })}
              </div>
            )}

            {/* Students Table */}
            <div className="bg-white rounded-2xl border border-[#E7EAE0] shadow-xs acad-card-hover overflow-hidden">
              <div className="p-5 border-b border-[#E7EAE0] flex items-center justify-between">
                <h3 className="font-bold text-sm text-[#111310]">Enrolled Students</h3>
                <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-[#EDF9B8] text-[#0E1B13]">
                  {students.length} Student{students.length === 1 ? "" : "s"}
                </span>
              </div>

              {loadingStudents ? (
                <div className="p-10 flex items-center justify-center gap-2 text-xs text-[#72796B]">
                  <Loader2 className="w-4 h-4 animate-spin text-[#111310]" />
                  <span>Loading student roster...</span>
                </div>
              ) : students.length === 0 ? (
                <div className="p-10 text-center text-xs text-[#72796B]">
                  No students found for the selected year/section filter.
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="min-w-full divide-y divide-[#E7EAE0] text-xs">
                    <thead className="bg-[#F5F6F1]">
                      <tr>
                        <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                          Roll No
                        </th>
                        <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                          Student Name
                        </th>
                        <th className="px-4 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                          Program &amp; Year
                        </th>
                        <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                          Section
                        </th>
                        <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                          Lab Group
                        </th>
                        <th className="px-4 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                          Email
                        </th>
                        <th className="px-5 py-3 text-right font-bold text-[#72796B] uppercase tracking-wider">
                          Status
                        </th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#E7EAE0]/70 bg-white">
                      {students.map((st) => {
                        const yrLabel =
                          st.current_year_label ||
                          computeYearLabel(st.start_year, st.end_year, st.program_level, currentTerm?.academic_year);
                        return (
                          <tr key={st.id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                            <td className="px-5 py-3.5 font-mono font-bold text-[#111310]">
                              {st.roll_no}
                            </td>
                            <td className="px-5 py-3.5 font-bold text-[#111310]">
                              {st.full_name}
                            </td>
                            <td className="px-4 py-3.5">
                              <div className="flex items-center gap-1.5">
                                <span className="px-2 py-0.5 rounded-md bg-[#EDF9B8] text-[#0E1B13] font-bold text-[10px]">
                                  {yrLabel}
                                </span>
                                <span className="text-[#72796B] font-medium">
                                  {st.program_level || ""} {st.program_name} ({st.start_year}–{String(st.end_year).slice(-2)})
                                </span>
                              </div>
                            </td>
                            <td className="px-4 py-3.5 text-center font-semibold text-[#111310]">
                              Sec {st.section_name}
                            </td>
                            <td className="px-4 py-3.5 text-center">
                              {st.lab_group_name ? (
                                <span className="px-2 py-0.5 rounded-md bg-amber-50 text-amber-800 border border-amber-200 font-semibold text-[10px]">
                                  {st.lab_group_name}
                                </span>
                              ) : (
                                <span className="text-[#72796B]">—</span>
                              )}
                            </td>
                            <td className="px-4 py-3.5 text-[#72796B]">{st.email}</td>
                            <td className="px-5 py-3.5 text-right">
                              {st.is_active ? (
                                <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-bold bg-emerald-50 text-emerald-800 border border-emerald-200">
                                  Active
                                </span>
                              ) : (
                                <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-bold bg-gray-100 text-gray-600 border border-gray-200">
                                  Inactive
                                </span>
                              )}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          </div>
        )}

        {/* ================= TAB 5: DEPARTMENTAL CSV IMPORT ================= */}
        {activeTab === "import" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">Departmental CSV Data Import</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Bulk-import verified student rosters, faculty records, or weekly timetable schedules strictly scoped to Computer Engineering.
                </p>
              </div>

              {/* Entity Type Toggle */}
              <div className="flex items-center gap-1.5 p-1 bg-[#F5F6F1] rounded-xl border border-[#E7EAE0]">
                <button
                  type="button"
                  onClick={() => setImportType("student")}
                  className={`px-3 py-1.5 rounded-lg text-xs font-bold transition ${
                    importType === "student"
                      ? "bg-[#111310] text-white shadow-2xs"
                      : "text-[#72796B] hover:text-[#111310]"
                  }`}
                >
                  Import Students
                </button>
                <button
                  type="button"
                  onClick={() => setImportType("faculty")}
                  className={`px-3 py-1.5 rounded-lg text-xs font-bold transition ${
                    importType === "faculty"
                      ? "bg-[#111310] text-white shadow-2xs"
                      : "text-[#72796B] hover:text-[#111310]"
                  }`}
                >
                  Import Faculty
                </button>
                <button
                  type="button"
                  onClick={() => setImportType("timetable")}
                  className={`px-3 py-1.5 rounded-lg text-xs font-bold transition ${
                    importType === "timetable"
                      ? "bg-[#111310] text-white shadow-2xs"
                      : "text-[#72796B] hover:text-[#111310]"
                  }`}
                >
                  Import Timetable
                </button>
              </div>
            </div>

            {/* Department-Scoped Dynamic CSV Import Wizard */}
            <CsvImportWizard
              key={importType}
              entityType={importType}
              departmentId={user?.departmentId || undefined}
              batches={batches}
              sections={sections}
              termId={currentTerm?.id}
              templateUrl={
                importType === "timetable"
                  ? `/api/import/template/timetable?department_id=${user?.departmentId || ""}`
                  : undefined
              }
              templateFilename={
                importType === "timetable"
                  ? "timetable_template.csv"
                  : undefined
              }
              onComplete={() => {
                loadAllData();
                setBannerSuccess(`Successfully imported ${importType} records into department!`);
              }}
            />
          </div>
        )}
      </main>

      {/* ================= ADD TIMETABLE SLOT MODAL ================= */}
      {showAddSlot && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Timetable Slot</h3>
            <p className="text-xs text-[#72796B] mb-4">
              Schedule a period with automatic interval clash checking.
            </p>
            <form onSubmit={handleAddSlot} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Subject Assignment
                </label>
                <select
                  required
                  value={slotForm.subject_assignment_id}
                  onChange={(e) => {
                    const assign = assignments.find((a) => String(a.id) === e.target.value);
                    const p = Number(slotForm.period_no) || 1;
                    const isLab = assign?.subject_type === "lab" || Boolean(assign?.lab_group_id);
                    const dur: "1" | "2" = isLab ? "2" : "1";
                    const { start, end } = computeSlotTimes(p, dur);
                    setSlotForm({
                      ...slotForm,
                      subject_assignment_id: e.target.value,
                      duration_periods: dur,
                      start_time: start,
                      end_time: end,
                    });
                  }}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                >
                  <option value="">Select subject assignment</option>
                  {assignments.map((a) => (
                    <option key={a.id} value={a.id}>
                      {a.subject_code} - {a.subject_name} ({a.faculty_name}) [{a.program_level || ""} {a.start_year ? `${String(a.start_year).slice(-2)}-${String(a.end_year).slice(-2)} ` : ""}Sec {a.section_name}
                      {a.lab_group_name ? ` - Batch ${a.lab_group_name}` : ""}]
                    </option>
                  ))}
                </select>
              </div>

              <div className="grid grid-cols-3 gap-2">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Day</label>
                  <select
                    value={slotForm.day_of_week}
                    onChange={(e) => setSlotForm({ ...slotForm, day_of_week: e.target.value })}
                    className="w-full px-2.5 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                  >
                    {days.map((d) => (
                      <option key={d.num} value={d.num}>
                        {d.name}
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Start Period</label>
                  <select
                    value={slotForm.period_no}
                    onChange={(e) => {
                      const p = Number(e.target.value);
                      const { start, end } = computeSlotTimes(p, slotForm.duration_periods);
                      setSlotForm({ ...slotForm, period_no: e.target.value, start_time: start, end_time: end });
                    }}
                    className="w-full px-2.5 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                  >
                    {basePeriods.map((p) => (
                      <option key={p} value={p}>
                        Period {p}
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Duration</label>
                  <select
                    value={slotForm.duration_periods}
                    onChange={(e) => {
                      const dur = e.target.value as "1" | "2";
                      const { start, end } = computeSlotTimes(Number(slotForm.period_no) || 1, dur);
                      setSlotForm({ ...slotForm, duration_periods: dur, start_time: start, end_time: end });
                    }}
                    className="w-full px-2.5 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                  >
                    <option value="1">1 Hr (Theory)</option>
                    <option value="2">2 Hrs (Lab)</option>
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-3 gap-2">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Start</label>
                  <input
                    type="time"
                    required
                    value={slotForm.start_time}
                    onChange={(e) => setSlotForm({ ...slotForm, start_time: e.target.value })}
                    className="w-full px-2 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">End</label>
                  <input
                    type="time"
                    required
                    value={slotForm.end_time}
                    onChange={(e) => setSlotForm({ ...slotForm, end_time: e.target.value })}
                    className="w-full px-2 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Room</label>
                  <input
                    type="text"
                    required
                    value={slotForm.room}
                    onChange={(e) => setSlotForm({ ...slotForm, room: e.target.value })}
                    placeholder="e.g. L101"
                    className="w-full px-2 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddSlot(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Schedule Slot
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD SUBJECT MODAL ================= */}
      {showAddSubject && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Curriculum Subject</h3>
            <p className="text-xs text-[#72796B] mb-4">Define a new course module with assessment criteria.</p>
            <form onSubmit={handleAddSubject} className="space-y-4">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Code</label>
                  <input
                    type="text"
                    required
                    value={subjectForm.code}
                    onChange={(e) => setSubjectForm({ ...subjectForm, code: e.target.value })}
                    placeholder="e.g. CS501"
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] font-mono outline-none focus:border-[#111310]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Semester</label>
                  <input
                    type="number"
                    min="1"
                    max="8"
                    required
                    value={subjectForm.semester}
                    onChange={(e) => setSubjectForm({ ...subjectForm, semester: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
              </div>

              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Subject Name</label>
                <input
                  type="text"
                  required
                  value={subjectForm.name}
                  onChange={(e) => setSubjectForm({ ...subjectForm, name: e.target.value })}
                  placeholder="e.g. Database Management Systems"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Type</label>
                  <select
                    value={subjectForm.subject_type}
                    onChange={(e) => setSubjectForm({ ...subjectForm, subject_type: e.target.value as any })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                  >
                    <option value="theory">Theory</option>
                    <option value="lab">Laboratory</option>
                  </select>
                </div>

                <div className="flex items-center pt-5">
                  <input
                    type="checkbox"
                    id="isElectiveCheckbox"
                    checked={subjectForm.is_elective}
                    onChange={(e) => setSubjectForm({ ...subjectForm, is_elective: e.target.checked })}
                    className="h-4 w-4 rounded border-[#E7EAE0] text-[#111310] focus:ring-[#111310]/30 cursor-pointer"
                  />
                  <label htmlFor="isElectiveCheckbox" className="ml-2 text-xs font-bold text-[#111310] cursor-pointer">
                    Is Elective Course
                  </label>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Max IT Marks</label>
                  <input
                    type="number"
                    min="1"
                    required
                    value={subjectForm.max_it_marks}
                    onChange={(e) => setSubjectForm({ ...subjectForm, max_it_marks: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Max Assign Marks</label>
                  <input
                    type="number"
                    min="1"
                    required
                    value={subjectForm.max_assignment_marks}
                    onChange={(e) => setSubjectForm({ ...subjectForm, max_assignment_marks: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddSubject(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Add Subject
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {editingSubject && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">
              Edit {editingSubject.code} Marks Scheme
            </h3>
            <p className="text-xs text-[#72796B] mb-4">{editingSubject.name}</p>
            <form onSubmit={handleUpdateSubject} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Max IT Marks</label>
                <input
                  type="number"
                  min="1"
                  required
                  value={editSubjectForm.max_it_marks}
                  onChange={(e) => setEditSubjectForm({ ...editSubjectForm, max_it_marks: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310]"
                />
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Max Assignment Marks</label>
                <input
                  type="number"
                  min="1"
                  required
                  value={editSubjectForm.max_assignment_marks}
                  onChange={(e) => setEditSubjectForm({ ...editSubjectForm, max_assignment_marks: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310]"
                />
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Max Final Exam Marks (optional)
                </label>
                <input
                  type="number"
                  min="1"
                  placeholder="Leave blank if unset"
                  value={editSubjectForm.max_final_exam_marks}
                  onChange={(e) => setEditSubjectForm({ ...editSubjectForm, max_final_exam_marks: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310]"
                />
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setEditingSubject(null)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] text-white rounded-xl text-xs font-bold"
                >
                  Save Changes
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD FACULTY ASSIGNMENT MODAL ================= */}
      {showAddAssign && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Assign Subject to Faculty</h3>
            <p className="text-xs text-[#72796B] mb-4">Allocate teaching duties for the active term.</p>
            <form onSubmit={handleAddAssignment} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Subject</label>
                <select
                  required
                  value={assignForm.subject_id}
                  onChange={(e) => setAssignForm({ ...assignForm, subject_id: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                >
                  {subjects.map((sub) => (
                    <option key={sub.id} value={sub.id}>
                      {sub.code} - {sub.name} ({sub.subject_type})
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Faculty Member</label>
                <select
                  required
                  value={assignForm.faculty_id}
                  onChange={(e) => setAssignForm({ ...assignForm, faculty_id: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                >
                  {facultyList.map((f) => (
                    <option key={f.id} value={f.id}>
                      {f.full_name} ({f.employee_code})
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Class Section</label>
                <select
                  required
                  value={assignForm.section_id}
                  onChange={(e) => {
                    const secId = e.target.value;
                    setAssignForm({ ...assignForm, section_id: secId, lab_group_id: "" });
                    loadSectionLabGroups(secId);
                  }}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                >
                  {sections.map((sec) => (
                    <option key={sec.id} value={sec.id}>
                      {formatSectionLabel(sec)}
                    </option>
                  ))}
                </select>
              </div>

              {/* Lab Group Allocation */}
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Lab Group Allocation (Optional)
                </label>
                <select
                  value={assignForm.lab_group_id}
                  onChange={(e) => setAssignForm({ ...assignForm, lab_group_id: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                >
                  <option value="">Entire Section (All Groups / Theory)</option>
                  {sectionLabGroups.map((lg) => (
                    <option key={lg.id} value={lg.id}>
                      {lg.name}
                    </option>
                  ))}
                </select>
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddAssign(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Create Assignment
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
      {/* ================= IMPORT TIMETABLE CSV MODAL ================= */}
      {showImportTimetableModal && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4 overflow-y-auto">
          <div className="relative w-full max-w-4xl my-8">
            <CsvImportWizard
              entityType="timetable"
              departmentId={user?.departmentId || undefined}
              termId={currentTerm?.id}
              templateUrl={`/api/import/template/timetable?department_id=${user?.departmentId || ""}`}
              templateFilename="timetable_template.csv"
              onCancel={() => setShowImportTimetableModal(false)}
              onComplete={() => {
                loadAllData();
                setShowImportTimetableModal(false);
                setBannerSuccess("Timetable CSV imported and validated successfully!");
              }}
            />
          </div>
        </div>
      )}
    </div>
  );
}
