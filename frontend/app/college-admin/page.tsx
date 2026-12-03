"use client";

import { useEffect, useState } from "react";
import AppHeader from "@/components/AppHeader";
import { apiFetch } from "@/lib/api";
import {
  Building2,
  Calendar,
  Settings,
  BarChart3,
  Users,
  Plus,
  CheckCircle,
  AlertTriangle,
  Loader2,
  FileSpreadsheet,
  Check,
  TrendingUp,
  Download,
  Filter,
  RefreshCw,
  History,
  ArrowRightLeft,
} from "lucide-react";
import CsvImportWizard from "@/components/CsvImportWizard";
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
  Legend,
  Cell,
} from "recharts";

export default function CollegeAdminDashboard() {
  const [activeTab, setActiveTab] = useState<
    "analytics" | "institution" | "terms" | "settings" | "progression" | "audit" | "import"
  >("analytics");
  const [importType, setImportType] = useState<"student" | "faculty">("student");

  // Analytics state
  const [analytics, setAnalytics] = useState<any[]>([]);
  const [loadingAnalytics, setLoadingAnalytics] = useState(false);
  const [facultyList, setFacultyList] = useState<any[]>([]);

  // Institution state
  const [departments, setDepartments] = useState<any[]>([]);
  const [programs, setPrograms] = useState<any[]>([]);
  const [batches, setBatches] = useState<any[]>([]);
  const [sections, setSections] = useState<any[]>([]);
  const [labGroups, setLabGroups] = useState<any[]>([]);
  const [showAddDept, setShowAddDept] = useState(false);
  const [deptForm, setDeptForm] = useState({ name: "", code: "" });
  const [showAddProgram, setShowAddProgram] = useState(false);
  const [programForm, setProgramForm] = useState({
    department_id: "",
    name: "",
    level: "B.E." as "B.E." | "M.E.",
    duration_years: "4",
  });
  const [showAddBatch, setShowAddBatch] = useState(false);
  const [batchForm, setBatchForm] = useState({
    program_id: "",
    start_year: String(new Date().getFullYear()),
    end_year: String(new Date().getFullYear() + 4),
  });
  const [showAddSection, setShowAddSection] = useState(false);
  const [sectionForm, setSectionForm] = useState({ batch_id: "", name: "A" });
  const [showAddLabGroup, setShowAddLabGroup] = useState(false);
  const [labGroupForm, setLabGroupForm] = useState({ section_id: "", name: "A1" });

  // Terms state
  const [terms, setTerms] = useState<any[]>([]);
  const [showAddTerm, setShowAddTerm] = useState(false);
  const [termForm, setTermForm] = useState({
    academic_year: "2026-2027",
    term_type: "even" as "odd" | "even",
    start_date: "2026-12-15",
    end_date: "2027-04-30",
    is_current: false,
  });

  // Settings & Simulator state
  const [threshold, setThreshold] = useState("75");
  const [savingSettings, setSavingSettings] = useState(false);
  const [simResult, setSimResult] = useState<any | null>(null);
  const [simulating, setSimulating] = useState(false);

  // Progression state
  const [progFromSectionId, setProgFromSectionId] = useState("");
  const [progToSectionId, setProgToSectionId] = useState("");
  const [progTermId, setProgTermId] = useState("");
  const [progPreview, setProgPreview] = useState<any | null>(null);
  const [loadingProg, setLoadingProg] = useState(false);
  const [applyingProg, setApplyingProg] = useState(false);

  // Audit log state
  const [auditLogs, setAuditLogs] = useState<any[]>([]);
  const [loadingAudit, setLoadingAudit] = useState(false);
  const [auditTableFilter, setAuditTableFilter] = useState("");
  const [auditActionFilter, setAuditActionFilter] = useState("");
  const [auditTxidFilter, setAuditTxidFilter] = useState("");

  // Banner
  const [bannerSuccess, setBannerSuccess] = useState<string | null>(null);
  const [bannerError, setBannerError] = useState<string | null>(null);

  useEffect(() => {
    loadAll();
  }, []);

  async function loadAll() {
    setLoadingAnalytics(true);
    try {
      const [anRes, dRes, pRes, bRes, sRes, lgRes, tRes, setRes, fRes] = await Promise.all([
        apiFetch<any[]>("/api/reports/analytics"),
        apiFetch<any[]>("/api/institution/departments"),
        apiFetch<any[]>("/api/institution/programs"),
        apiFetch<any[]>("/api/institution/batches"),
        apiFetch<any[]>("/api/institution/sections"),
        apiFetch<any[]>("/api/institution/lab-groups"),
        apiFetch<any[]>("/api/institution/academic-terms"),
        apiFetch<any>("/api/institution/settings"),
        apiFetch<any[]>("/api/academic/faculty").catch(() => []),
      ]);

      setAnalytics(anRes);
      setDepartments(dRes);
      setPrograms(pRes);
      setBatches(bRes);
      setSections(sRes);
      setLabGroups(lgRes);
      if (dRes.length > 0 && !programForm.department_id) {
        setProgramForm((prev) => ({ ...prev, department_id: String(dRes[0].id), name: dRes[0].name }));
      }
      if (pRes.length > 0 && !batchForm.program_id) {
        const firstProg = pRes[0];
        const dur = Number(firstProg.duration_years || 4);
        const sy = new Date().getFullYear();
        setBatchForm({ program_id: String(firstProg.id), start_year: String(sy), end_year: String(sy + dur) });
      }
      if (bRes.length > 0 && !sectionForm.batch_id) {
        setSectionForm((prev) => ({ ...prev, batch_id: String(bRes[0].id) }));
      }
      if (sRes.length > 0 && !labGroupForm.section_id) {
        setLabGroupForm((prev) => ({ ...prev, section_id: String(sRes[0].id) }));
      }
      setTerms(tRes);
      if (setRes?.attendance_threshold) {
        setThreshold(String(setRes.attendance_threshold));
      }
      if (fRes) {
        setFacultyList(fRes);
      }
    } catch {} finally {
      setLoadingAnalytics(false);
    }
  }

  async function handleAddDept(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/departments", {
        method: "POST",
        body: JSON.stringify(deptForm),
      });
      setBannerSuccess(`Department ${deptForm.name} created!`);
      setShowAddDept(false);
      setDeptForm({ name: "", code: "" });
      const dRes = await apiFetch<any[]>("/api/institution/departments");
      setDepartments(dRes);
    } catch (err: any) {
      setBannerError(err.message || "Failed to create department");
    }
  }

  async function handleAddProgram(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/programs", {
        method: "POST",
        body: JSON.stringify({
          department_id: Number(programForm.department_id),
          name: programForm.name,
          level: programForm.level,
          duration_years: Number(programForm.duration_years),
        }),
      });
      setBannerSuccess(`Program ${programForm.level} ${programForm.name} created!`);
      setShowAddProgram(false);
      await loadAll();
    } catch (err: any) {
      setBannerError(err.message || "Failed to create program");
    }
  }

  async function handleAddBatch(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/batches", {
        method: "POST",
        body: JSON.stringify({
          program_id: Number(batchForm.program_id),
          start_year: Number(batchForm.start_year),
          end_year: Number(batchForm.end_year),
        }),
      });
      setBannerSuccess(`Batch ${batchForm.start_year}-${batchForm.end_year} created!`);
      setShowAddBatch(false);
      await loadAll();
    } catch (err: any) {
      setBannerError(err.message || "Failed to create batch");
    }
  }

  async function handleGenerateAllBatchesForProgram(program: any) {
    setBannerSuccess(null);
    setBannerError(null);
    const duration = Number(program.duration_years || (program.level === "M.E." ? 2 : 4));
    const currentYear = new Date().getFullYear();
    let created = 0;
    for (let i = 0; i < duration; i++) {
      const startYear = currentYear - i;
      const endYear = startYear + duration;
      const exists = batches.some((b) => Number(b.program_id) === Number(program.id) && Number(b.start_year) === startYear);
      if (!exists) {
        try {
          await apiFetch("/api/institution/batches", {
            method: "POST",
            body: JSON.stringify({
              program_id: Number(program.id),
              start_year: startYear,
              end_year: endYear,
            }),
          });
          created++;
        } catch {}
      }
    }
    if (created > 0) {
      setBannerSuccess(`Generated ${created} batch(es) for ${program.level} ${program.name} (${duration}-year course)!`);
      await loadAll();
    } else {
      setBannerSuccess(`All ${duration} active batches already exist for ${program.level} ${program.name}.`);
    }
  }

  async function handleAddSection(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/sections", {
        method: "POST",
        body: JSON.stringify({
          batch_id: Number(sectionForm.batch_id),
          name: sectionForm.name.trim(),
        }),
      });
      setBannerSuccess(`Section ${sectionForm.name} created!`);
      setShowAddSection(false);
      await loadAll();
    } catch (err: any) {
      setBannerError(err.message || "Failed to create section");
    }
  }

  async function handleAddLabGroup(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/lab-groups", {
        method: "POST",
        body: JSON.stringify({
          section_id: Number(labGroupForm.section_id),
          name: labGroupForm.name.trim(),
        }),
      });
      setBannerSuccess(`Lab Group ${labGroupForm.name} created!`);
      setShowAddLabGroup(false);
      await loadAll();
    } catch (err: any) {
      setBannerError(err.message || "Failed to create lab group");
    }
  }

  async function handleAddTerm(e: React.FormEvent) {
    e.preventDefault();
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/academic-terms", {
        method: "POST",
        body: JSON.stringify(termForm),
      });
      setBannerSuccess("Academic term added successfully!");
      setShowAddTerm(false);
      const tRes = await apiFetch<any[]>("/api/institution/academic-terms");
      setTerms(tRes);
    } catch (err: any) {
      setBannerError(err.message || "Failed to create academic term");
    }
  }

  async function handleSetCurrentTerm(termId: number) {
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch(`/api/institution/academic-terms/${termId}`, {
        method: "PATCH",
        body: JSON.stringify({ is_current: true }),
      });
      setBannerSuccess("Current term updated!");
      const tRes = await apiFetch<any[]>("/api/institution/academic-terms");
      setTerms(tRes);
    } catch (err: any) {
      setBannerError(err.message || "Failed to set current term");
    }
  }

  async function handleSaveSettings(e: React.FormEvent) {
    e.preventDefault();
    setSavingSettings(true);
    setBannerSuccess(null);
    setBannerError(null);
    try {
      await apiFetch("/api/institution/settings", {
        method: "PUT",
        body: JSON.stringify({ attendance_threshold: Number(threshold) }),
      });
      setBannerSuccess(`Attendance eligibility threshold updated to ${threshold}%!`);
    } catch (err: any) {
      setBannerError(err.message || "Failed to update settings");
    } finally {
      setSavingSettings(false);
    }
  }

  async function handleSimulateThreshold() {
    setSimulating(true);
    setBannerError(null);
    try {
      const res = await apiFetch<any>(
        `/api/institution/settings/simulate?threshold=${encodeURIComponent(threshold)}`,
      );
      setSimResult(res);
    } catch (err: any) {
      setBannerError(err.message || "Failed to simulate threshold impact");
    } finally {
      setSimulating(false);
    }
  }

  async function handlePreviewProgression(e?: React.FormEvent) {
    if (e) e.preventDefault();
    if (!progFromSectionId || !progToSectionId || !progTermId) return;
    setLoadingProg(true);
    setBannerError(null);
    setBannerSuccess(null);
    try {
      const res = await apiFetch<any>(
        `/api/institution/progression/preview?from_section_id=${progFromSectionId}&to_section_id=${progToSectionId}&target_term_id=${progTermId}`,
      );
      setProgPreview(res);
    } catch (err: any) {
      setBannerError(err.message || "Failed to preview student progression");
    } finally {
      setLoadingProg(false);
    }
  }

  async function handleApplyProgression() {
    if (!progFromSectionId || !progToSectionId || !progTermId) return;
    setApplyingProg(true);
    setBannerError(null);
    setBannerSuccess(null);
    try {
      const res = await apiFetch<any>("/api/institution/progression/apply", {
        method: "POST",
        body: JSON.stringify({
          from_section_id: Number(progFromSectionId),
          to_section_id: Number(progToSectionId),
          target_term_id: Number(progTermId),
        }),
      });
      setBannerSuccess(
        `Promoted ${res.moved_count} student(s) in one atomic transaction (txid: ${res.txid}).`,
      );
      await handlePreviewProgression();
    } catch (err: any) {
      setBannerError(err.message || "Failed to apply student progression");
    } finally {
      setApplyingProg(false);
    }
  }

  async function loadAuditLogs() {
    setLoadingAudit(true);
    setBannerError(null);
    try {
      const qs = new URLSearchParams();
      if (auditTableFilter) qs.set("table_name", auditTableFilter);
      if (auditActionFilter) qs.set("action", auditActionFilter);
      if (auditTxidFilter.trim()) qs.set("txid", auditTxidFilter.trim());
      qs.set("limit", "100");
      const rows = await apiFetch<any[]>(`/api/institution/audit-logs?${qs.toString()}`);
      setAuditLogs(rows);
    } catch (err: any) {
      setBannerError(err.message || "Failed to load audit logs");
    } finally {
      setLoadingAudit(false);
    }
  }

  const currentTerm = terms.find((t) => t.is_current);
  const termDisplay = currentTerm
    ? `AY ${currentTerm.academic_year} • ${currentTerm.term_type === "even" ? "Even" : "Odd"} Semester (Active)`
    : "AY 2026-27 • Active Term";

  const totalStudents = analytics.reduce((acc, d) => acc + Number(d.total_students || 0), 0);
  const totalFaculty =
    facultyList.length > 0
      ? facultyList.length
      : analytics.reduce((acc, d) => acc + Number(d.total_faculty || 0), 0);
  const totalShortage = analytics.reduce(
    (acc, d) => acc + Number(d.below_threshold_count ?? d.below_threshold_students ?? 0),
    0,
  );
  const reportingDeptsWithAtt = analytics.filter(
    (d) => Number(d.total_students || 0) > 0 && Number(d.average_attendance_pct ?? d.avg_attendance_pct ?? 0) > 0,
  );
  const collegeAvgAttendance =
    reportingDeptsWithAtt.length > 0
      ? (
          reportingDeptsWithAtt.reduce(
            (acc, d) => acc + Number(d.average_attendance_pct ?? d.avg_attendance_pct ?? 0),
            0,
          ) / reportingDeptsWithAtt.length
        ).toFixed(1)
      : analytics.length > 0
        ? (
            analytics.reduce(
              (acc, d) => acc + Number(d.average_attendance_pct ?? d.avg_attendance_pct ?? 0),
              0,
            ) / analytics.length
          ).toFixed(1)
        : "0.0";

  return (
    <div className="min-h-screen bg-[#F5F6F1] animate-acad-enter flex flex-col font-sans selection:bg-[#EDF9B8] selection:text-[#0E1B13]">
      {/* ================= SHARED APPLICATION HEADER & HORIZONTAL NAV ================= */}
      <AppHeader
        activeTab={activeTab}
        onTabChange={(tab) => {
          setActiveTab(tab as any);
          if (tab === "analytics") {
            loadAll();
          } else if (tab === "audit") {
            loadAuditLogs();
          }
        }}
        termText={termDisplay}
        statusBadge={`${departments.length} Dept${departments.length === 1 ? "" : "s"} Synced`}
        navItems={[
          { key: "analytics", label: "College Analytics", icon: BarChart3 },
          { key: "institution", label: "Hierarchy & Structure", icon: Building2 },
          { key: "terms", label: "Academic Terms", icon: Calendar },
          { key: "settings", label: "Threshold & Simulator", icon: Settings },
          { key: "progression", label: "Progression", icon: ArrowRightLeft },
          { key: "audit", label: "Audit Log", icon: History },
          { key: "import", label: "CSV Data Import", icon: FileSpreadsheet },
        ]}
      />

      <main className="w-full flex-1 max-w-[1440px] mx-auto px-4 sm:px-6 lg:px-8 py-6">
        {/* Top Breadcrumb Context */}
        <div className="flex items-center justify-between text-xs text-[#72796B] mb-4">
          <div className="flex items-center gap-2">
            <span className="inline-flex items-center gap-1.5 font-medium text-[#111310]">
              <Building2 className="w-4 h-4" /> University Governance
            </span>
            <span>/</span>
            <span className="text-[#111310] font-semibold">Institutional Management</span>
            <span>/</span>
            <span className="px-2 py-0.5 rounded-md bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px]">
              College Administration Console
            </span>
          </div>
          <div className="hidden sm:flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-emerald-500"></span>
            <span className="text-xs font-medium text-[#72796B]">Real-time Academic Database</span>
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

        {/* ================= TAB 1: COLLEGE ANALYTICS ================= */}
        {activeTab === "analytics" && (
          <div className="space-y-6 animate-acad-tab">
            {/* Executive Header Banner */}
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col lg:flex-row lg:items-center justify-between gap-6">
              <div className="max-w-2xl">
                <div className="inline-flex items-center gap-2 mb-2">
                  <span className="px-2.5 py-0.5 rounded-full bg-[#F0F2EA] text-[#111310] font-semibold text-[11px] uppercase tracking-wider">
                    Executive Governance
                  </span>
                  <span className="text-xs text-[#72796B]">&bull; Institutional Performance Metric</span>
                </div>
                <h1 className="text-2xl sm:text-3xl font-bold text-[#111310] tracking-tight">
                  College Academic Analytics
                </h1>
                <p className="text-xs sm:text-sm text-[#72796B] mt-1.5 leading-relaxed">
                  Comprehensive attendance metrics, threshold compliance, and departmental performance overview for {termDisplay}.
                </p>
              </div>

              <div className="flex flex-wrap items-center gap-2.5">
                <button
                  type="button"
                  onClick={() => loadAll()}
                  disabled={loadingAnalytics}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] text-[#111310] hover:bg-[#EDF9B8]/40 text-xs font-semibold transition disabled:opacity-50"
                  title="Force immediate synchronization with database"
                >
                  <RefreshCw className={`w-4 h-4 text-[#111310] ${loadingAnalytics ? "animate-spin" : ""}`} />
                  <span>{loadingAnalytics ? "Syncing..." : "Sync / Refresh Analytics"}</span>
                </button>
                <button
                  type="button"
                  onClick={() => setActiveTab("settings")}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] text-[#111310] hover:bg-[#EDF9B8]/40 text-xs font-semibold transition"
                >
                  <Settings className="w-4 h-4 text-[#111310]" />
                  <span>Threshold Settings ({threshold}%)</span>
                </button>
                <button
                  type="button"
                  onClick={() => setActiveTab("import")}
                  className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-[#111310] hover:bg-[#0E1B13] text-white text-xs font-bold shadow-xs transition"
                >
                  <FileSpreadsheet className="w-4 h-4" />
                  <span>Bulk CSV Import</span>
                </button>
              </div>
            </div>

            {/* KPI Summary Cards Grid */}
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
              {/* KPI 1: Total Departments */}
              <div className="bg-white rounded-2xl p-5 border border-[#E7EAE0] shadow-xs flex flex-col justify-between">
                <div className="flex items-start justify-between">
                  <div>
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B] block">
                      Total Departments
                    </span>
                    <div className="flex items-baseline gap-2 mt-1">
                      <span className="text-3xl font-extrabold text-[#111310]">{departments.length}</span>
                      <span className="text-xs font-semibold text-[#111310]">Active Nodes</span>
                    </div>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-[#EDF9B8] flex items-center justify-center text-[#111310]">
                    <Building2 className="w-5 h-5" />
                  </div>
                </div>
                <div className="mt-4 pt-3 border-t border-[#E7EAE0]/60 flex items-center justify-between text-[11px] text-[#72796B]">
                  <span>Faculty Staff:</span>
                  <span className="font-semibold text-[#111310]">{totalFaculty} Appointed</span>
                </div>
              </div>

              {/* KPI 2: Total Students */}
              <div className="bg-white rounded-2xl p-5 border border-[#E7EAE0] shadow-xs flex flex-col justify-between">
                <div className="flex items-start justify-between">
                  <div>
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B] block">
                      Total Enrolled Students
                    </span>
                    <div className="flex items-baseline gap-2 mt-1">
                      <span className="text-3xl font-extrabold text-[#111310]">{totalStudents}</span>
                      <span className="text-xs font-semibold text-emerald-700 bg-emerald-50 px-1.5 py-0.5 rounded">
                        Active Roster
                      </span>
                    </div>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-[#F0F2EA] flex items-center justify-center text-[#72796B]">
                    <Users className="w-5 h-5" />
                  </div>
                </div>
                <div className="mt-4 pt-3 border-t border-[#E7EAE0]/60 flex items-center justify-between text-[11px] text-[#72796B]">
                  <span>Class Sections:</span>
                  <span className="font-semibold text-[#111310]">{sections.length} Active</span>
                </div>
              </div>

              {/* KPI 3: College Attendance Average */}
              <div className="bg-white rounded-2xl p-5 border border-[#E7EAE0] shadow-xs flex flex-col justify-between">
                <div className="flex items-start justify-between">
                  <div>
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B] block">
                      College Avg Attendance
                    </span>
                    <div className="flex items-baseline gap-2 mt-1">
                      <span className="text-3xl font-extrabold text-[#111310]">{collegeAvgAttendance}%</span>
                      <span className="text-xs font-semibold text-[#72796B]">Cross-dept</span>
                    </div>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-[#EDF9B8] flex items-center justify-center text-[#111310]">
                    <TrendingUp className="w-5 h-5" />
                  </div>
                </div>
                <div className="mt-4 pt-3 border-t border-[#E7EAE0]/60 flex items-center justify-between text-[11px] text-[#72796B]">
                  <span>Compliance Baseline:</span>
                  <span className="font-semibold text-[#111310]">&ge; {threshold}% Statutory</span>
                </div>
              </div>

              {/* KPI 4: Shortage Students */}
              <div className="bg-white rounded-2xl p-5 border border-[#E7EAE0] shadow-xs flex flex-col justify-between">
                <div className="flex items-start justify-between">
                  <div>
                    <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B] block">
                      Students Below Threshold
                    </span>
                    <div className="flex items-baseline gap-2 mt-1">
                      <span className="text-3xl font-extrabold text-[#D96F79]">{totalShortage}</span>
                      <span className="text-xs font-semibold text-red-700 bg-red-50 px-1.5 py-0.5 rounded">
                        &lt; {threshold}%
                      </span>
                    </div>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-red-50 flex items-center justify-center text-[#D96F79]">
                    <AlertTriangle className="w-5 h-5" />
                  </div>
                </div>
                <div className="mt-4 pt-3 border-t border-[#E7EAE0]/60 flex items-center justify-between text-[11px] text-[#72796B]">
                  <span>Action Status:</span>
                  <span className="font-semibold text-red-700">Notice Pending</span>
                </div>
              </div>
            </div>

            {/* Department Comparison Chart */}
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-6">
                <div>
                  <h3 className="text-base font-bold text-[#111310]">
                    Departmental Performance Comparison
                  </h3>
                  <p className="text-xs text-[#72796B] mt-0.5">
                    Average student attendance percentage vs. below-threshold student count by department
                  </p>
                </div>
                <div className="flex items-center gap-3 text-xs">
                  <div className="flex items-center gap-1.5 font-medium text-[#111310]">
                    <span className="w-3 h-3 rounded bg-[#111310]"></span>
                    <span>Avg Attendance %</span>
                  </div>
                  <div className="flex items-center gap-1.5 font-medium text-[#111310]">
                    <span className="w-3 h-3 rounded bg-[#F0F2EA]"></span>
                    <span>Shortage Students</span>
                  </div>
                </div>
              </div>

              <div className="h-72 w-full">
                {loadingAnalytics ? (
                  <div className="h-full flex items-center justify-center text-xs text-[#72796B] gap-2">
                    <Loader2 className="w-4 h-4 animate-spin text-[#111310]" />
                    <span>Loading analytics data...</span>
                  </div>
                ) : analytics.length === 0 ? (
                  <div className="h-full flex items-center justify-center text-xs text-[#72796B]">
                    No departmental analytics records available yet.
                  </div>
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart
                      data={analytics.map((d) => ({
                        name: d.department_code || d.department_name,
                        attendance: Number(d.average_attendance_pct || 0),
                        shortage: Number(d.below_threshold_count || 0),
                      }))}
                      margin={{ top: 10, right: 10, left: -20, bottom: 0 }}
                    >
                      <XAxis dataKey="name" tick={{ fontSize: 11, fill: "#72796B" }} axisLine={{ stroke: "#E7EAE0" }} />
                      <YAxis tick={{ fontSize: 11, fill: "#72796B" }} axisLine={{ stroke: "#E7EAE0" }} />
                      <Tooltip
                        contentStyle={{
                          backgroundColor: "#FFFFFF",
                          borderColor: "#E7EAE0",
                          borderRadius: "0.75rem",
                          boxShadow: "0 4px 16px -2px rgba(41,35,47,0.08)",
                          fontSize: "12px",
                        }}
                      />
                      <Bar dataKey="attendance" fill="#111310" radius={[4, 4, 0, 0]} name="Avg Attendance %" />
                      <Bar dataKey="shortage" fill="#F0F2EA" radius={[4, 4, 0, 0]} name="Below Threshold" />
                    </BarChart>
                  </ResponsiveContainer>
                )}
              </div>
            </div>

            {/* Department Breakdown Table */}
            <div className="bg-white rounded-2xl border border-[#E7EAE0] shadow-xs acad-card-hover overflow-hidden">
              <div className="p-5 border-b border-[#E7EAE0] flex items-center justify-between">
                <div>
                  <h3 className="font-bold text-sm text-[#111310]">Departmental Breakdown &amp; Compliance</h3>
                  <p className="text-xs text-[#72796B] mt-0.5">Status based on {threshold}% threshold policy</p>
                </div>
                <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-[#EDF9B8] text-[#0E1B13]">
                  {analytics.length} Departments Reporting
                </span>
              </div>

              <div className="overflow-x-auto">
                <table className="min-w-full divide-y divide-[#E7EAE0] text-xs">
                  <thead className="bg-[#F5F6F1]">
                    <tr>
                      <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Department
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Code
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Active Students
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Faculty
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Avg Attendance
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Shortage (&lt;{threshold}%)
                      </th>
                      <th className="px-5 py-3 text-right font-bold text-[#72796B] uppercase tracking-wider">
                        Compliance Status
                      </th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E7EAE0]/70 bg-white">
                    {analytics.map((dept) => {
                      const avg = Number(dept.average_attendance_pct ?? dept.avg_attendance_pct ?? 0);
                      const studentCount = Number(dept.total_students || 0);
                      const shortageCount = Number(dept.below_threshold_count ?? dept.below_threshold_students ?? 0);
                      const facultyCount = Number(dept.total_faculty || 0);
                      const hasData = studentCount > 0 && (avg > 0 || shortageCount > 0);

                      let statusBadge;
                      if (!hasData) {
                        statusBadge = (
                          <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-medium bg-gray-100 text-gray-600 border border-gray-200">
                            No Data
                          </span>
                        );
                      } else if (avg >= Number(threshold)) {
                        statusBadge = (
                          <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-emerald-50 text-emerald-800 border border-emerald-200">
                            <Check className="w-3 h-3" /> Compliant
                          </span>
                        );
                      } else if (avg >= Number(threshold) - 10) {
                        statusBadge = (
                          <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-amber-50 text-amber-800 border border-amber-200">
                            <AlertTriangle className="w-3 h-3" /> Warning
                          </span>
                        );
                      } else {
                        statusBadge = (
                          <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-red-50 text-red-800 border border-red-200">
                            <AlertTriangle className="w-3 h-3" /> Critical
                          </span>
                        );
                      }

                      return (
                        <tr key={dept.department_id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                          <td className="px-5 py-3.5 font-semibold text-[#111310]">
                            {dept.department_name}
                          </td>
                          <td className="px-4 py-3.5 text-center font-mono font-bold text-[#111310]">
                            {dept.department_code}
                          </td>
                          <td className="px-4 py-3.5 text-center font-medium text-[#111310]">
                            <div className="font-bold text-[#111310]">{studentCount}</div>
                            {Array.isArray(dept.students_by_year) && dept.students_by_year.length > 0 && (
                              <div className="mt-1 flex flex-wrap items-center justify-center gap-1">
                                {dept.students_by_year.map((yr: any, idx: number) => (
                                  <span
                                    key={`${dept.department_id}-${yr.year_label}-${yr.start_year}-${idx}`}
                                    className="px-1.5 py-0.5 rounded bg-[#F5F6F1] border border-[#E7EAE0] text-[10px] font-semibold text-[#72796B]"
                                    title={`${yr.program_level} (${yr.start_year}–${yr.end_year})`}
                                  >
                                    {yr.year_label}: <span className="text-[#111310] font-bold">{yr.count}</span>
                                  </span>
                                ))}
                              </div>
                            )}
                          </td>
                          <td className="px-4 py-3.5 text-center font-medium text-[#111310]">
                            {facultyCount}
                          </td>
                          <td className="px-4 py-3.5 text-center font-semibold text-[#111310]">
                            <div className="inline-flex items-center gap-2">
                              <span>{hasData ? `${avg}%` : "0.0%"}</span>
                              <div className="w-16 h-1.5 rounded-full bg-[#E7EAE0] overflow-hidden hidden sm:block">
                                <div
                                  className={`h-full rounded-full ${
                                    !hasData
                                      ? "bg-gray-300"
                                      : avg >= Number(threshold)
                                        ? "bg-[#111310]"
                                        : "bg-[#D96F79]"
                                  }`}
                                  style={{ width: `${Math.min(avg, 100)}%` }}
                                ></div>
                              </div>
                            </div>
                          </td>
                          <td className="px-4 py-3.5 text-center">
                            <span
                              className={`font-bold px-2 py-0.5 rounded-md ${
                                shortageCount > 0 ? "text-[#D96F79] bg-red-50" : "text-[#72796B] bg-gray-50"
                              }`}
                            >
                              {shortageCount}
                            </span>
                          </td>
                          <td className="px-5 py-3.5 text-right">
                            {statusBadge}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 2: HIERARCHY & STRUCTURE ================= */}
        {activeTab === "institution" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col lg:flex-row lg:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">Academic Hierarchy &amp; Structure</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Configure Departments &rarr; Programs (B.E. 4-yr / M.E. 2-yr) &rarr; Batches (FE/SE/TE/BE) &rarr; Sections &rarr; Lab Groups.
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={() => setShowAddDept(true)}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs transition"
                >
                  <Plus className="w-3.5 h-3.5" /> Add Department
                </button>
                <button
                  type="button"
                  onClick={() => setShowAddProgram(true)}
                  disabled={departments.length === 0}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 bg-[#EDF9B8] hover:bg-[#E7EAE0] text-[#0E1B13] rounded-xl text-xs font-bold transition disabled:opacity-50"
                >
                  <Plus className="w-3.5 h-3.5" /> Add Program (B.E./M.E.)
                </button>
                <button
                  type="button"
                  onClick={() => setShowAddBatch(true)}
                  disabled={programs.length === 0}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 bg-[#F5F6F1] border border-[#E7EAE0] hover:bg-[#EDF9B8]/40 text-[#111310] rounded-xl text-xs font-bold transition disabled:opacity-50"
                >
                  <Plus className="w-3.5 h-3.5 text-[#111310]" /> Add Batch
                </button>
                <button
                  type="button"
                  onClick={() => setShowAddSection(true)}
                  disabled={batches.length === 0}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 bg-[#F5F6F1] border border-[#E7EAE0] hover:bg-[#EDF9B8]/40 text-[#111310] rounded-xl text-xs font-bold transition disabled:opacity-50"
                >
                  <Plus className="w-3.5 h-3.5 text-[#111310]" /> Add Section
                </button>
                <button
                  type="button"
                  onClick={() => setShowAddLabGroup(true)}
                  disabled={sections.length === 0}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 bg-[#F5F6F1] border border-[#E7EAE0] hover:bg-[#EDF9B8]/40 text-[#111310] rounded-xl text-xs font-bold transition disabled:opacity-50"
                >
                  <Plus className="w-3.5 h-3.5 text-[#111310]" /> Add Lab Group
                </button>
              </div>
            </div>

            {/* Department Cards Grid */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
              {departments.map((dept) => {
                const deptPrograms = programs.filter((p) => Number(p.department_id) === Number(dept.id));
                const deptProgIds = new Set(deptPrograms.map((p) => Number(p.id)));
                const deptBatches = batches.filter((b) => deptProgIds.has(Number(b.program_id)));
                const deptBatchIds = new Set(deptBatches.map((b) => Number(b.id)));
                const deptSections = sections.filter((s) => deptBatchIds.has(Number(s.batch_id)));

                return (
                  <div
                    key={dept.id}
                    className="bg-white rounded-2xl p-6 border border-[#E7EAE0] shadow-xs flex flex-col justify-between hover:border-[#111310]/40 transition"
                  >
                    <div>
                      <div className="flex items-center justify-between mb-3">
                        <div className="flex items-center gap-2">
                          <span className="font-mono text-xs font-bold text-[#111310] bg-[#EDF9B8] px-2.5 py-0.5 rounded-md">
                            {dept.code}
                          </span>
                          <h3 className="font-bold text-base text-[#111310]">{dept.name}</h3>
                        </div>
                        <span className="text-[11px] font-semibold text-emerald-800 bg-emerald-50 px-2 py-0.5 rounded-full border border-emerald-200">
                          Active Node
                        </span>
                      </div>

                      <div className="mt-4 space-y-3">
                        <span className="text-[11px] font-bold uppercase tracking-wider text-[#72796B] block">
                          Degree Programs ({deptPrograms.length})
                        </span>
                        {deptPrograms.length === 0 ? (
                          <div className="p-3 rounded-xl bg-[#F5F6F1] border border-dashed border-[#E7EAE0] flex items-center justify-between">
                            <p className="text-xs text-[#72796B] italic">No B.E. / M.E. programs configured yet</p>
                            <button
                              type="button"
                              onClick={() => {
                                setProgramForm({
                                  department_id: String(dept.id),
                                  name: dept.name,
                                  level: "B.E.",
                                  duration_years: "4",
                                });
                                setShowAddProgram(true);
                              }}
                              className="text-xs font-bold text-[#111310] hover:underline"
                            >
                              + Add Program
                            </button>
                          </div>
                        ) : (
                          <div className="space-y-3">
                            {deptPrograms.map((prog) => {
                              const progBatches = deptBatches
                                .filter((b) => Number(b.program_id) === Number(prog.id))
                                .sort((a, b) => Number(b.start_year) - Number(a.start_year));
                              const expectedBatches = Number(prog.duration_years || (prog.level === "M.E." ? 2 : 4));

                              return (
                                <div
                                  key={prog.id}
                                  className="p-3.5 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0] space-y-2.5"
                                >
                                  <div className="flex items-center justify-between gap-2">
                                    <div className="flex items-center gap-2">
                                      <span className="text-[10px] uppercase font-bold text-[#0E1B13] bg-[#EDF9B8] px-2 py-0.5 rounded">
                                        {prog.level} ({expectedBatches} Yrs)
                                      </span>
                                      <span className="text-xs font-bold text-[#111310]">{prog.name}</span>
                                    </div>
                                    {progBatches.length < expectedBatches && (
                                      <button
                                        type="button"
                                        onClick={() => handleGenerateAllBatchesForProgram(prog)}
                                        className="text-[11px] font-bold text-[#111310] hover:text-[#0E1B13] bg-white px-2 py-0.5 rounded-lg border border-[#E7EAE0] transition"
                                        title={`Create all ${expectedBatches} active year batches`}
                                      >
                                        + Generate {expectedBatches} Yrs
                                      </button>
                                    )}
                                  </div>

                                  {progBatches.length === 0 ? (
                                    <p className="text-[11px] text-[#72796B] italic">No student batches created yet.</p>
                                  ) : (
                                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                                      {progBatches.map((batch) => {
                                        const batchSections = deptSections.filter(
                                          (s) => Number(s.batch_id) === Number(batch.id),
                                        );
                                        return (
                                          <div
                                            key={batch.id}
                                            className="p-2.5 rounded-lg bg-white border border-[#E7EAE0] text-xs"
                                          >
                                            <div className="flex items-center justify-between mb-1">
                                              <span className="font-bold text-[#111310] font-mono">
                                                {batch.start_year}–{batch.end_year}
                                              </span>
                                              <button
                                                type="button"
                                                onClick={() => {
                                                  setSectionForm({ batch_id: String(batch.id), name: "A" });
                                                  setShowAddSection(true);
                                                }}
                                                className="text-[10px] font-bold text-[#111310] hover:underline"
                                              >
                                                + Sec
                                              </button>
                                            </div>
                                            {batchSections.length === 0 ? (
                                              <span className="text-[10px] text-[#72796B] italic">No sections</span>
                                            ) : (
                                              <div className="flex flex-wrap gap-1">
                                                {batchSections.map((sec) => {
                                                  const secLGs = labGroups.filter(
                                                    (lg) => Number(lg.section_id) === Number(sec.id),
                                                  );
                                                  return (
                                                    <span
                                                      key={sec.id}
                                                      className="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-[#EDF9B8]/70 text-[#0E1B13] text-[10px] font-semibold"
                                                      title={
                                                        secLGs.length > 0
                                                          ? `Lab Groups: ${secLGs.map((l) => l.name).join(", ")}`
                                                          : "No lab groups"
                                                      }
                                                    >
                                                      Sec {sec.name}
                                                      {secLGs.length > 0 && (
                                                        <span className="text-[9px] text-[#72796B]">
                                                          ({secLGs.map((l) => l.name).join(",")})
                                                        </span>
                                                      )}
                                                    </span>
                                                  );
                                                })}
                                              </div>
                                            )}
                                          </div>
                                        );
                                      })}
                                    </div>
                                  )}
                                </div>
                              );
                            })}
                          </div>
                        )}
                      </div>
                    </div>

                    <div className="mt-4 pt-3 border-t border-[#E7EAE0] flex items-center justify-between text-[11px] text-[#72796B]">
                      <span>Batches: <strong className="text-[#111310]">{deptBatches.length}</strong></span>
                      <span>Sections: <strong className="text-[#111310]">{deptSections.length}</strong></span>
                      <span>Faculty: <strong className="text-[#111310]">{facultyList.filter((f) => Number(f.department_id) === Number(dept.id)).length}</strong></span>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}

        {/* ================= TAB 3: ACADEMIC TERMS ================= */}
        {activeTab === "terms" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">Academic Terms &amp; Semesters</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Configure academic sessions, statutory term dates, and active semester flags.
                </p>
              </div>
              <button
                type="button"
                onClick={() => setShowAddTerm(true)}
                className="inline-flex items-center gap-1.5 px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs transition"
              >
                <Plus className="w-4 h-4" /> Add Academic Term
              </button>
            </div>

            {/* Terms Table */}
            <div className="bg-white rounded-2xl border border-[#E7EAE0] shadow-xs acad-card-hover overflow-hidden">
              <div className="p-5 border-b border-[#E7EAE0] flex items-center justify-between">
                <h3 className="font-bold text-sm text-[#111310]">Registered Academic Terms</h3>
                <span className="text-xs text-[#72796B] font-medium">Only one term can be active at a time</span>
              </div>

              <div className="overflow-x-auto">
                <table className="min-w-full divide-y divide-[#E7EAE0] text-xs">
                  <thead className="bg-[#F5F6F1]">
                    <tr>
                      <th className="px-5 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Academic Year
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Term Type
                      </th>
                      <th className="px-4 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        Start Date
                      </th>
                      <th className="px-4 py-3 text-left font-bold text-[#72796B] uppercase tracking-wider">
                        End Date
                      </th>
                      <th className="px-4 py-3 text-center font-bold text-[#72796B] uppercase tracking-wider">
                        Status
                      </th>
                      <th className="px-5 py-3 text-right font-bold text-[#72796B] uppercase tracking-wider">
                        Action
                      </th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E7EAE0]/70 bg-white">
                    {terms.map((t) => (
                      <tr key={t.id} className="hover:bg-[#F5F6F1]/70 transition-colors">
                        <td className="px-5 py-3.5 font-bold text-[#111310]">{t.academic_year}</td>
                        <td className="px-4 py-3.5 text-center font-semibold capitalize text-[#111310]">
                          {t.term_type} Semester
                        </td>
                        <td className="px-4 py-3.5 text-[#72796B] font-medium">
                          {t.start_date ? new Date(t.start_date).toLocaleDateString() : "-"}
                        </td>
                        <td className="px-4 py-3.5 text-[#72796B] font-medium">
                          {t.end_date ? new Date(t.end_date).toLocaleDateString() : "-"}
                        </td>
                        <td className="px-4 py-3.5 text-center">
                          {t.is_current ? (
                            <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-[#F0F2EA] text-[#111310]">
                              <span className="w-1.5 h-1.5 rounded-full bg-[#111310] animate-pulse"></span>
                              Active Term
                            </span>
                          ) : (
                            <span className="text-[11px] font-medium text-[#72796B]">Concluded / Inactive</span>
                          )}
                        </td>
                        <td className="px-5 py-3.5 text-right">
                          {!t.is_current && (
                            <button
                              onClick={() => handleSetCurrentTerm(t.id)}
                              className="px-3 py-1 rounded-lg border border-[#E7EAE0] bg-white hover:bg-[#EDF9B8] text-[#111310] font-semibold text-xs transition"
                            >
                              Set as Current
                            </button>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 4: THRESHOLD SETTINGS ================= */}
        {activeTab === "settings" && (
          <div className="space-y-6 max-w-4xl animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover">
              <div className="max-w-xl">
                <span className="px-2.5 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px] uppercase tracking-wider inline-block mb-2">
                  Institutional Policy Control
                </span>
                <h2 className="text-xl font-bold text-[#111310]">Statutory Attendance Threshold</h2>
                <p className="text-xs text-[#72796B] mt-1 leading-relaxed">
                  Defines the minimum attendance percentage required for a student to be eligible for end-semester university examinations. Changes take effect dynamically across all student and faculty views.
                </p>
              </div>

              <form onSubmit={handleSaveSettings} className="mt-8 space-y-6">
                <div className="p-6 rounded-2xl bg-[#F5F6F1] border border-[#E7EAE0]">
                  <div className="flex items-center justify-between mb-4">
                    <label htmlFor="thresholdInput" className="font-bold text-sm text-[#111310]">
                      Eligibility Threshold Percentage
                    </label>
                    <span className="text-2xl font-extrabold text-[#111310] font-mono">{threshold}%</span>
                  </div>

                  <input
                    id="thresholdSlider"
                    type="range"
                    min="50"
                    max="90"
                    step="5"
                    value={threshold}
                    onChange={(e) => setThreshold(e.target.value)}
                    className="w-full accent-[#111310] cursor-pointer"
                  />

                  <div className="flex justify-between text-[11px] text-[#72796B] font-semibold mt-2">
                    <span>50% (Permissive)</span>
                    <span>75% (UGC Standard)</span>
                    <span>85% (Strict)</span>
                  </div>
                </div>

                {/* Real-time Dynamic Impact Preview */}
                <div className="p-5 rounded-2xl bg-white border border-[#E7EAE0] shadow-2xs space-y-4">
                  <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                    <div>
                      <h4 className="text-xs font-bold uppercase tracking-wider text-[#72796B]">
                        What-If Threshold Simulator (Read-Only)
                      </h4>
                      <p className="text-xs text-[#72796B] mt-0.5">
                        Recalculate eligibility across all departments at <strong>{threshold}%</strong> without saving.
                      </p>
                    </div>
                    <button
                      type="button"
                      onClick={handleSimulateThreshold}
                      disabled={simulating}
                      className="px-4 py-2 bg-[#EDF9B8] hover:bg-[#e1f497] text-[#0E1B13] rounded-xl text-xs font-bold transition flex items-center gap-1.5 shrink-0"
                    >
                      {simulating ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : <TrendingUp className="w-3.5 h-3.5" />}
                      <span>Simulate {threshold}% Impact</span>
                    </button>
                  </div>

                  {simResult && (
                    <div className="space-y-4 pt-2 border-t border-[#E7EAE0]">
                      <div className="overflow-x-auto">
                        <table className="w-full text-xs text-left">
                          <thead>
                            <tr className="text-[#72796B] border-b border-[#E7EAE0]">
                              <th className="py-2 pr-3 font-bold">Department</th>
                              <th className="py-2 px-3 font-bold">Enrollments</th>
                              <th className="py-2 px-3 font-bold">Current Eligible</th>
                              <th className="py-2 px-3 font-bold">Proposed ({simResult.proposed_threshold}%)</th>
                              <th className="py-2 pl-3 font-bold">Net Change</th>
                            </tr>
                          </thead>
                          <tbody>
                            {simResult.departments?.map((d: any) => (
                              <tr key={d.department_id} className="border-b border-[#E7EAE0]/60">
                                <td className="py-2 pr-3 font-semibold text-[#111310]">
                                  {d.department_code} — {d.department_name}
                                </td>
                                <td className="py-2 px-3 font-mono">{d.total_enrollments}</td>
                                <td className="py-2 px-3 font-mono">{d.current_eligible_count}</td>
                                <td className="py-2 px-3 font-mono font-bold">{d.proposed_eligible_count}</td>
                                <td className={`py-2 pl-3 font-mono font-bold ${Number(d.net_change) < 0 ? "text-[#D96F79]" : "text-emerald-700"}`}>
                                  {Number(d.net_change) > 0 ? `+${d.net_change}` : d.net_change}
                                </td>
                              </tr>
                            ))}
                          </tbody>
                        </table>
                      </div>

                      <div className="text-xs text-[#72796B]">
                        Affected student-subject enrollments flipping eligibility:{" "}
                        <strong className="text-[#111310]">{simResult.affected_count}</strong>
                      </div>

                      {simResult.affected_students?.length > 0 && (
                        <div className="max-h-56 overflow-y-auto rounded-xl border border-[#E7EAE0]">
                          <table className="w-full text-[11px] text-left">
                            <thead className="bg-[#F5F6F1] sticky top-0">
                              <tr className="text-[#72796B]">
                                <th className="py-2 px-3 font-bold">Roll No</th>
                                <th className="py-2 px-3 font-bold">Student</th>
                                <th className="py-2 px-3 font-bold">Subject</th>
                                <th className="py-2 px-3 font-bold">Attendance</th>
                                <th className="py-2 px-3 font-bold">Impact</th>
                              </tr>
                            </thead>
                            <tbody>
                              {simResult.affected_students.slice(0, 100).map((s: any, i: number) => (
                                <tr key={`${s.student_id}-${s.subject_code}-${i}`} className="border-t border-[#E7EAE0]/60">
                                  <td className="py-1.5 px-3 font-mono">{s.roll_no}</td>
                                  <td className="py-1.5 px-3 font-medium text-[#111310]">{s.full_name}</td>
                                  <td className="py-1.5 px-3">{s.subject_code}</td>
                                  <td className="py-1.5 px-3 font-mono">{s.attendance_pct}%</td>
                                  <td className="py-1.5 px-3">
                                    <span className={`px-2 py-0.5 rounded-full font-semibold ${s.impact === "becomes_ineligible" ? "bg-red-50 text-red-700" : "bg-emerald-50 text-emerald-700"}`}>
                                      {s.impact === "becomes_ineligible" ? "Becomes Ineligible" : "Becomes Eligible"}
                                    </span>
                                  </td>
                                </tr>
                              ))}
                            </tbody>
                          </table>
                        </div>
                      )}
                    </div>
                  )}
                </div>

                <div className="flex justify-end">
                  <button
                    type="submit"
                    disabled={savingSettings}
                    className="px-6 py-2.5 bg-[#111310] hover:bg-[#0E1B13] disabled:opacity-50 text-white rounded-xl text-xs font-bold shadow-xs transition flex items-center gap-2"
                  >
                    {savingSettings ? <Loader2 className="w-4 h-4 animate-spin" /> : <Check className="w-4 h-4" />}
                    <span>Save &amp; Apply Threshold Policy</span>
                  </button>
                </div>
              </form>
            </div>
          </div>
        )}

        {/* ================= TAB: STUDENT PROGRESSION ================= */}
        {activeTab === "progression" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs">
              <div className="max-w-2xl mb-6">
                <span className="px-2.5 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px] uppercase tracking-wider inline-block mb-2">
                  Atomic Cohort Promotion
                </span>
                <h2 className="text-xl font-bold text-[#111310]">Student Progression with Preserved History</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Preview a section promotion, verify lab-group mapping, and move students in a single atomic transaction while preserving all past-term attendance and marks.
                </p>
              </div>

              <form onSubmit={handlePreviewProgression} className="grid grid-cols-1 sm:grid-cols-4 gap-4 items-end">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">From Section</label>
                  <select
                    value={progFromSectionId}
                    onChange={(e) => setProgFromSectionId(e.target.value)}
                    required
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs bg-white text-[#111310]"
                  >
                    <option value="">Select source...</option>
                    {sections.map((s) => (
                      <option key={s.id} value={s.id}>
                        {s.program_name ? `${s.program_name} ` : ""}({s.start_year}-{s.end_year}) — Sec {s.name}
                      </option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">To Section</label>
                  <select
                    value={progToSectionId}
                    onChange={(e) => setProgToSectionId(e.target.value)}
                    required
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs bg-white text-[#111310]"
                  >
                    <option value="">Select target...</option>
                    {sections.map((s) => (
                      <option key={s.id} value={s.id}>
                        {s.program_name ? `${s.program_name} ` : ""}({s.start_year}-{s.end_year}) — Sec {s.name}
                      </option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Target Term</label>
                  <select
                    value={progTermId}
                    onChange={(e) => setProgTermId(e.target.value)}
                    required
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs bg-white text-[#111310]"
                  >
                    <option value="">Select term...</option>
                    {terms.map((t) => (
                      <option key={t.id} value={t.id}>
                        {t.academic_year} ({t.term_type})
                      </option>
                    ))}
                  </select>
                </div>
                <button
                  type="submit"
                  disabled={loadingProg}
                  className="px-4 py-2.5 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold flex items-center justify-center gap-2"
                >
                  {loadingProg ? <Loader2 className="w-4 h-4 animate-spin" /> : <ArrowRightLeft className="w-4 h-4" />}
                  <span>Preview Promotion</span>
                </button>
              </form>

              {progPreview && (
                <div className="mt-6 space-y-4">
                  <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 p-4 rounded-xl bg-[#F5F6F1] border border-[#E7EAE0]">
                    <div className="text-xs text-[#111310]">
                      Ready to promote <strong>{progPreview.total_students}</strong> student(s).
                    </div>
                    <button
                      type="button"
                      onClick={handleApplyProgression}
                      disabled={applyingProg || progPreview.total_students === 0}
                      className="px-5 py-2 bg-[#C9F238] hover:bg-[#bce62d] disabled:opacity-50 text-[#111310] rounded-xl text-xs font-bold flex items-center gap-2"
                    >
                      {applyingProg ? <Loader2 className="w-4 h-4 animate-spin" /> : <Check className="w-4 h-4" />}
                      <span>Apply Atomic Promotion</span>
                    </button>
                  </div>

                  <div className="max-h-80 overflow-y-auto rounded-xl border border-[#E7EAE0]">
                    <table className="w-full text-xs text-left">
                      <thead className="bg-[#F5F6F1] sticky top-0 text-[#72796B]">
                        <tr>
                          <th className="py-2.5 px-3 font-bold">Roll No</th>
                          <th className="py-2.5 px-3 font-bold">Student</th>
                          <th className="py-2.5 px-3 font-bold">Current Lab</th>
                          <th className="py-2.5 px-3 font-bold">Target Lab</th>
                          <th className="py-2.5 px-3 font-bold">Target Term Status</th>
                        </tr>
                      </thead>
                      <tbody>
                        {progPreview.students?.map((st: any) => (
                          <tr key={st.student_id} className="border-t border-[#E7EAE0]/60">
                            <td className="py-2 px-3 font-mono">{st.roll_no}</td>
                            <td className="py-2 px-3 font-semibold text-[#111310]">{st.full_name}</td>
                            <td className="py-2 px-3">{st.from_lab_group_name || "—"}</td>
                            <td className="py-2 px-3">{st.to_lab_group_name || "Unassigned"}</td>
                            <td className="py-2 px-3">
                              {st.already_in_target_term ? (
                                <span className="px-2 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px]">
                                  Recorded
                                </span>
                              ) : (
                                <span className="text-[#72796B]">Pending</span>
                              )}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </div>
          </div>
        )}

        {/* ================= TAB: TIME-TRAVEL AUDIT LOG ================= */}
        {activeTab === "audit" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
                <div>
                  <span className="px-2.5 py-0.5 rounded-full bg-[#EDF9B8] text-[#0E1B13] font-semibold text-[11px] uppercase tracking-wider inline-block mb-2">
                    JSONB Forensic Trail
                  </span>
                  <h2 className="text-xl font-bold text-[#111310]">Time-Travel Audit Log</h2>
                  <p className="text-xs text-[#72796B] mt-1">
                    Every change to marks, attendance, lecture locks, threshold settings, and student progression recorded via PostgreSQL triggers.
                  </p>
                </div>
                <button
                  type="button"
                  onClick={loadAuditLogs}
                  disabled={loadingAudit}
                  className="px-4 py-2 bg-[#111310] text-white rounded-xl text-xs font-bold flex items-center gap-2 self-start"
                >
                  {loadingAudit ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : <RefreshCw className="w-3.5 h-3.5" />}
                  <span>Refresh Logs</span>
                </button>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-4 gap-3 mb-5">
                <select
                  value={auditTableFilter}
                  onChange={(e) => setAuditTableFilter(e.target.value)}
                  className="px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs bg-white text-[#111310]"
                >
                  <option value="">All Tables</option>
                  <option value="marks">marks</option>
                  <option value="attendance">attendance</option>
                  <option value="lecture_session">lecture_session</option>
                  <option value="settings">settings</option>
                  <option value="student">student</option>
                  <option value="student_term_membership">student_term_membership</option>
                </select>
                <select
                  value={auditActionFilter}
                  onChange={(e) => setAuditActionFilter(e.target.value)}
                  className="px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs bg-white text-[#111310]"
                >
                  <option value="">All Actions</option>
                  <option value="INSERT">INSERT</option>
                  <option value="UPDATE">UPDATE</option>
                  <option value="DELETE">DELETE</option>
                </select>
                <input
                  type="text"
                  value={auditTxidFilter}
                  onChange={(e) => setAuditTxidFilter(e.target.value)}
                  placeholder="Filter by txid..."
                  className="px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310]"
                />
                <button
                  type="button"
                  onClick={loadAuditLogs}
                  className="px-4 py-2 bg-[#F5F6F1] hover:bg-[#E7EAE0] border border-[#E7EAE0] rounded-xl text-xs font-bold text-[#111310] flex items-center justify-center gap-1.5"
                >
                  <Filter className="w-3.5 h-3.5" />
                  <span>Apply Filters</span>
                </button>
              </div>

              <div className="max-h-[480px] overflow-auto rounded-xl border border-[#E7EAE0]">
                <table className="w-full text-xs text-left">
                  <thead className="bg-[#F5F6F1] sticky top-0 text-[#72796B]">
                    <tr>
                      <th className="py-2.5 px-3 font-bold">Timestamp</th>
                      <th className="py-2.5 px-3 font-bold">TXID</th>
                      <th className="py-2.5 px-3 font-bold">Actor</th>
                      <th className="py-2.5 px-3 font-bold">Table / ID</th>
                      <th className="py-2.5 px-3 font-bold">Action</th>
                      <th className="py-2.5 px-3 font-bold">Old → New (JSONB)</th>
                    </tr>
                  </thead>
                  <tbody>
                    {auditLogs.length === 0 ? (
                      <tr>
                        <td colSpan={6} className="py-8 text-center text-[#72796B]">
                          No audit log entries match the current filters.
                        </td>
                      </tr>
                    ) : (
                      auditLogs.map((log) => (
                        <tr key={log.id} className="border-t border-[#E7EAE0]/60 align-top">
                          <td className="py-2 px-3 font-mono whitespace-nowrap">
                            {new Date(log.changed_at).toLocaleString()}
                          </td>
                          <td className="py-2 px-3 font-mono">{log.txid}</td>
                          <td className="py-2 px-3">{log.actor_email || "system"}</td>
                          <td className="py-2 px-3 font-mono">
                            {log.table_name} #{log.record_id}
                          </td>
                          <td className="py-2 px-3">
                            <span className="px-2 py-0.5 rounded-full bg-[#F5F6F1] border border-[#E7EAE0] font-semibold text-[11px]">
                              {log.action}
                            </span>
                          </td>
                          <td className="py-2 px-3 font-mono text-[11px] max-w-md break-all">
                            {log.old_data && <div className="text-[#D96F79]">- {JSON.stringify(log.old_data)}</div>}
                            {log.new_data && <div className="text-emerald-700">+ {JSON.stringify(log.new_data)}</div>}
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ================= TAB 5: CSV DATA IMPORT ================= */}
        {activeTab === "import" && (
          <div className="space-y-6 animate-acad-tab">
            <div className="bg-white rounded-2xl p-6 sm:p-8 border border-[#E7EAE0] shadow-xs acad-card-hover flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <h2 className="text-xl font-bold text-[#111310]">College-Wide CSV Data Import</h2>
                <p className="text-xs text-[#72796B] mt-1">
                  Bulk-import verified student rosters and faculty registrations across departments with automated column mapping.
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
              </div>
            </div>

            {/* Unified Dynamic CSV Import Wizard */}
            <CsvImportWizard
              entityType={importType}
              departments={departments}
              batches={batches}
              sections={sections}
              onComplete={() => {
                loadAll();
                setBannerSuccess(`Successfully imported ${importType} records!`);
              }}
            />
          </div>
        )}
      </main>

      {/* ================= ADD DEPARTMENT MODAL ================= */}
      {showAddDept && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Academic Department</h3>
            <p className="text-xs text-[#72796B] mb-4">Create a new organizational department node.</p>
            <form onSubmit={handleAddDept} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Department Name
                </label>
                <input
                  type="text"
                  required
                  value={deptForm.name}
                  onChange={(e) => setDeptForm({ ...deptForm, name: e.target.value })}
                  placeholder="e.g. Mechanical Engineering"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                />
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Department Code
                </label>
                <input
                  type="text"
                  required
                  value={deptForm.code}
                  onChange={(e) => setDeptForm({ ...deptForm, code: e.target.value })}
                  placeholder="e.g. ME"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] font-mono outline-none focus:border-[#111310]"
                />
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddDept(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Create Department
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD TERM MODAL ================= */}
      {showAddTerm && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Academic Term</h3>
            <p className="text-xs text-[#72796B] mb-4">Define a new academic year and semester timeline.</p>
            <form onSubmit={handleAddTerm} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Academic Year
                </label>
                <input
                  type="text"
                  required
                  value={termForm.academic_year}
                  onChange={(e) => setTermForm({ ...termForm, academic_year: e.target.value })}
                  placeholder="e.g. 2026-2027"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                />
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                  Term Type
                </label>
                <select
                  value={termForm.term_type}
                  onChange={(e) => setTermForm({ ...termForm, term_type: e.target.value as any })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310] bg-white"
                >
                  <option value="even">Even Semester</option>
                  <option value="odd">Odd Semester</option>
                </select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                    Start Date
                  </label>
                  <input
                    type="date"
                    required
                    value={termForm.start_date}
                    onChange={(e) => setTermForm({ ...termForm, start_date: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">
                    End Date
                  </label>
                  <input
                    type="date"
                    required
                    value={termForm.end_date}
                    onChange={(e) => setTermForm({ ...termForm, end_date: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddTerm(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Add Term
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD PROGRAM MODAL ================= */}
      {showAddProgram && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Degree Program</h3>
            <p className="text-xs text-[#72796B] mb-4">Add a B.E. (4-year) or M.E. (2-year) course to a department.</p>
            <form onSubmit={handleAddProgram} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Department</label>
                <select
                  required
                  value={programForm.department_id}
                  onChange={(e) => {
                    const dept = departments.find((d) => String(d.id) === e.target.value);
                    setProgramForm({
                      ...programForm,
                      department_id: e.target.value,
                      name: dept ? dept.name : programForm.name,
                    });
                  }}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] bg-white outline-none focus:border-[#111310]"
                >
                  {departments.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name} ({d.code})
                    </option>
                  ))}
                </select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Level</label>
                  <select
                    value={programForm.level}
                    onChange={(e) => {
                      const lvl = e.target.value as "B.E." | "M.E.";
                      setProgramForm({
                        ...programForm,
                        level: lvl,
                        duration_years: lvl === "M.E." ? "2" : "4",
                      });
                    }}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] bg-white outline-none focus:border-[#111310]"
                  >
                    <option value="B.E.">B.E. (4 Years)</option>
                    <option value="M.E.">M.E. (2 Years)</option>
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Duration (Years)</label>
                  <input
                    type="number"
                    min="1"
                    max="6"
                    required
                    value={programForm.duration_years}
                    onChange={(e) => setProgramForm({ ...programForm, duration_years: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Program Name</label>
                <input
                  type="text"
                  required
                  value={programForm.name}
                  onChange={(e) => setProgramForm({ ...programForm, name: e.target.value })}
                  placeholder="e.g. Computer Engineering"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                />
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddProgram(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Create Program
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD BATCH MODAL ================= */}
      {showAddBatch && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Student Batch</h3>
            <p className="text-xs text-[#72796B] mb-4">Create an admission cohort (e.g. 2024–2028 for B.E. or 2025–2027 for M.E.).</p>
            <form onSubmit={handleAddBatch} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Program</label>
                <select
                  required
                  value={batchForm.program_id}
                  onChange={(e) => {
                    const prog = programs.find((p) => String(p.id) === e.target.value);
                    const dur = Number(prog?.duration_years || 4);
                    const sy = Number(batchForm.start_year) || new Date().getFullYear();
                    setBatchForm({
                      program_id: e.target.value,
                      start_year: String(sy),
                      end_year: String(sy + dur),
                    });
                  }}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] bg-white outline-none focus:border-[#111310]"
                >
                  {programs.map((p) => (
                    <option key={p.id} value={p.id}>
                      {p.level} {p.name} ({p.department_code || ""})
                    </option>
                  ))}
                </select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Start Year</label>
                  <input
                    type="number"
                    min="2000"
                    max="2100"
                    required
                    value={batchForm.start_year}
                    onChange={(e) => {
                      const sy = Number(e.target.value);
                      const prog = programs.find((p) => String(p.id) === batchForm.program_id);
                      const dur = Number(prog?.duration_years || 4);
                      setBatchForm({
                        ...batchForm,
                        start_year: e.target.value,
                        end_year: sy ? String(sy + dur) : batchForm.end_year,
                      });
                    }}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">End Year</label>
                  <input
                    type="number"
                    min="2001"
                    max="2106"
                    required
                    value={batchForm.end_year}
                    onChange={(e) => setBatchForm({ ...batchForm, end_year: e.target.value })}
                    className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                  />
                </div>
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddBatch(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Create Batch
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD SECTION MODAL ================= */}
      {showAddSection && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Class Section</h3>
            <p className="text-xs text-[#72796B] mb-4">Add a section (e.g. A, B) to a specific batch/year.</p>
            <form onSubmit={handleAddSection} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Batch</label>
                <select
                  required
                  value={sectionForm.batch_id}
                  onChange={(e) => setSectionForm({ ...sectionForm, batch_id: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] bg-white outline-none focus:border-[#111310]"
                >
                  {batches.map((b) => (
                    <option key={b.id} value={b.id}>
                      {b.program_level || ""} {b.program_name} ({b.start_year}–{b.end_year})
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Section Name</label>
                <input
                  type="text"
                  required
                  maxLength={10}
                  value={sectionForm.name}
                  onChange={(e) => setSectionForm({ ...sectionForm, name: e.target.value })}
                  placeholder="e.g. A"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                />
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddSection(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Create Section
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ================= ADD LAB GROUP MODAL ================= */}
      {showAddLabGroup && (
        <div className="fixed inset-0 z-50 bg-black/50 backdrop-blur-xs flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl border border-[#E7EAE0]">
            <h3 className="text-base font-bold text-[#111310] mb-1">Add Lab Group</h3>
            <p className="text-xs text-[#72796B] mb-4">Create a practical batch/lab group (e.g. A1, A2, A, B) within a section.</p>
            <form onSubmit={handleAddLabGroup} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Section</label>
                <select
                  required
                  value={labGroupForm.section_id}
                  onChange={(e) => setLabGroupForm({ ...labGroupForm, section_id: e.target.value })}
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] bg-white outline-none focus:border-[#111310]"
                >
                  {sections.map((s) => (
                    <option key={s.id} value={s.id}>
                      {s.program_level || ""} {s.program_name} ({s.start_year}–{s.end_year}) • Sec {s.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-bold text-[#72796B] uppercase mb-1">Lab Group Name</label>
                <input
                  type="text"
                  required
                  maxLength={10}
                  value={labGroupForm.name}
                  onChange={(e) => setLabGroupForm({ ...labGroupForm, name: e.target.value })}
                  placeholder="e.g. A1"
                  className="w-full px-3 py-2 border border-[#E7EAE0] rounded-xl text-xs text-[#111310] outline-none focus:border-[#111310]"
                />
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddLabGroup(false)}
                  className="px-4 py-2 border border-[#E7EAE0] rounded-xl text-xs font-semibold text-[#72796B] hover:bg-[#F5F6F1]"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 bg-[#111310] hover:bg-[#0E1B13] text-white rounded-xl text-xs font-bold shadow-xs"
                >
                  Create Lab Group
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
