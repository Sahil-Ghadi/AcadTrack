"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { setStoredAuth } from "@/lib/api";
import { Lock, Mail, Loader2, Eye, EyeOff, ArrowRight, ShieldCheck } from "lucide-react";

type RoleOption = "admin" | "hod" | "faculty" | "student";

const ROLE_CONFIG: Record<
  RoleOption,
  {
    label: string;
    defaultEmail: string;
    defaultPassword: string;
    placeholder: string;
    redirectRole: string;
  }
> = {
  admin: {
    label: "Admin",
    defaultEmail: "admin@acadtrack.test",
    defaultPassword: "Password@123",
    placeholder: "e.g. admin@acadtrack.test",
    redirectRole: "college_admin",
  },
  hod: {
    label: "HOD",
    defaultEmail: "hod.co@acadtrack.test",
    defaultPassword: "Password@123",
    placeholder: "e.g. hod.co@acadtrack.test",
    redirectRole: "dept_admin",
  },
  faculty: {
    label: "Faculty",
    defaultEmail: "manisha.gaonkar@acadtrack.test",
    defaultPassword: "Staff@EMP-CO-001",
    placeholder: "e.g. manisha.gaonkar@acadtrack.test",
    redirectRole: "faculty",
  },
  student: {
    label: "Student",
    defaultEmail: "24b.co.049@acadtrack.test",
    defaultPassword: "Acad@24B-CO-049",
    placeholder: "e.g. 24b.co.049@acadtrack.test",
    redirectRole: "student",
  },
};

export default function LoginPage() {
  const router = useRouter();
  const [selectedRole, setSelectedRole] = useState<RoleOption>("student");
  const [email, setEmail] = useState(ROLE_CONFIG.student.defaultEmail);
  const [password, setPassword] = useState(ROLE_CONFIG.student.defaultPassword);
  const [showPassword, setShowPassword] = useState(false);
  const [rememberMe, setRememberMe] = useState(true);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  function handleRoleSelect(role: RoleOption) {
    setSelectedRole(role);
    setEmail(ROLE_CONFIG[role].defaultEmail);
    setPassword(ROLE_CONFIG[role].defaultPassword);
    setError(null);
  }

  async function handleLogin(e?: React.FormEvent) {
    if (e) e.preventDefault();
    setError(null);
    setLoading(true);

    try {
      const res = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: email.trim(), password }),
      });

      const data = await res.json();
      if (!res.ok) {
        throw new Error(data.message || "Invalid credentials or unauthorized access");
      }

      setStoredAuth(data.token, data.user);

      const roleRedirects: Record<string, string> = {
        college_admin: "/college-admin",
        dept_admin: "/dept-admin",
        faculty: "/faculty",
        student: "/student",
      };

      router.push(roleRedirects[data.user.role] || "/");
    } catch (err: any) {
      setError(err.message || "Login failed. Please verify credentials.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="min-h-screen w-full flex flex-col lg:flex-row bg-[#F5F6F1]">
      {/* ================= LEFT HERO PANEL (Obsidian + Electric Lime Glow) ================= */}
      <section className="relative w-full lg:w-[54%] min-h-[360px] lg:min-h-screen flex flex-col justify-between p-8 sm:p-12 lg:p-14 overflow-hidden select-none acad-dark-card border-0">
        <div className="relative z-10 flex items-center gap-3.5 animate-acad-enter">
          <div className="w-11 h-11 rounded-full bg-[#C9F238] flex items-center justify-center shrink-0">
            <span className="font-extrabold text-base tracking-tight text-[#111310]">AT</span>
          </div>
          <div className="flex flex-col">
            <span className="text-xl font-bold tracking-tight text-white leading-tight flex items-center gap-2">
              AcadTrack
              <span className="text-[10px] font-bold uppercase tracking-wider bg-[#23281E] text-[#C9F238] px-2.5 py-0.5 rounded-full border border-[#2A3023]">
                v2.4
              </span>
            </span>
            <span className="text-xs text-[#8D9484] font-medium tracking-wide">
              Attendance &amp; Marks Management System
            </span>
          </div>
        </div>

        <div className="relative z-10 my-auto py-10 lg:py-0 max-w-xl animate-acad-enter" style={{ animationDelay: "80ms" }}>
          <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-[#23281E] border border-[#2A3023] text-[#C9F238] text-xs font-semibold mb-6">
            <span className="w-1.5 h-1.5 rounded-full bg-[#C9F238] animate-pulse"></span>
            Institutional Academic Workspace
          </div>
          <h1 className="text-3xl sm:text-4xl lg:text-[46px] font-bold text-[#F7F9F2] tracking-tight leading-[1.12]">
            Attendance, Marks &amp;{" "}
            <span className="text-[#C9F238]">Eligibility.</span>
          </h1>
          <p className="text-[#8D9484] text-base sm:text-lg font-normal leading-relaxed mt-4 max-w-lg">
            One unified portal for immutable lecture attendance, internal assessment scores, and live 75% exam clearance.
          </p>

          <div className="mt-8 grid grid-cols-3 gap-3 max-w-md">
            <div className="p-3.5 rounded-2xl bg-[#181B15] border border-[#2A3023]">
              <div className="text-xs text-[#8D9484]">Threshold</div>
              <div className="text-xl font-bold text-[#C9F238] mt-0.5">75%</div>
            </div>
            <div className="p-3.5 rounded-2xl bg-[#181B15] border border-[#2A3023]">
              <div className="text-xs text-[#8D9484]">Locking</div>
              <div className="text-xl font-bold text-white mt-0.5">DB Guard</div>
            </div>
            <div className="p-3.5 rounded-2xl bg-[#181B15] border border-[#2A3023]">
              <div className="text-xs text-[#8D9484]">Roles</div>
              <div className="text-xl font-bold text-white mt-0.5">4 Portals</div>
            </div>
          </div>
        </div>

        <footer className="relative z-10 pt-4">
          <p className="text-[#8D9484] text-xs tracking-wider uppercase font-medium flex items-center gap-2">
            <span>© AcadTrack University Portal</span>
            <span>•</span>
            <span>PostgreSQL + Express + Next.js</span>
          </p>
        </footer>
      </section>

      {/* ================= RIGHT AUTHENTICATION PANEL (Minimalistic Light) ================= */}
      <section className="w-full lg:w-[46%] bg-[#F5F6F1] flex items-center justify-center p-6 sm:p-10 lg:p-12 relative">
        <div className="max-w-[420px] w-full mx-auto animate-acad-enter" style={{ animationDelay: "120ms" }}>
          <header className="mb-7">
            <h2 className="text-3xl font-bold text-[#111310] tracking-tight">
              Sign in
            </h2>
            <p className="text-sm text-[#72796B] mt-1.5 font-medium">
              Choose your role or enter institutional credentials.
            </p>
          </header>

          {/* Pill Role Selector matching Mobile Login */}
          <div className="mb-6">
            <div
              aria-label="Account Role Selector"
              className="grid grid-cols-4 gap-1 p-1.5 bg-white rounded-full border border-[#E7EAE0] shadow-xs"
              role="radiogroup"
            >
              {(["student", "faculty", "hod", "admin"] as RoleOption[]).map((r) => {
                const isSelected = selectedRole === r;
                return (
                  <button
                    key={r}
                    type="button"
                    onClick={() => handleRoleSelect(r)}
                    className={`py-2 px-2 rounded-full text-xs font-bold cursor-pointer transition-all duration-200 select-none ${
                      isSelected
                        ? "bg-[#111310] text-[#C9F238] shadow-xs"
                        : "text-[#72796B] hover:text-[#111310]"
                    }`}
                  >
                    {ROLE_CONFIG[r].label}
                  </button>
                );
              })}
            </div>
          </div>

          {error && (
            <div className="mb-5 p-3.5 rounded-2xl bg-red-50 border border-red-200 text-xs font-semibold text-red-700">
              {error}
            </div>
          )}

          <form onSubmit={handleLogin} className="space-y-4">
            <div>
              <label className="block text-xs font-semibold text-[#111310] mb-1.5" htmlFor="identifier">
                Email Address
              </label>
              <div className="relative">
                <div className="pointer-events-none absolute inset-y-0 left-0 pl-4 flex items-center text-[#72796B]">
                  <Mail className="h-4 w-4" />
                </div>
                <input
                  id="identifier"
                  name="identifier"
                  type="email"
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder={ROLE_CONFIG[selectedRole].placeholder}
                  className="block w-full rounded-2xl border border-[#E7EAE0] bg-white pl-11 pr-4 py-3 text-sm text-[#111310] placeholder:text-[#72796B]/60 focus:border-[#111310] focus:ring-2 focus:ring-[#C9F238]/60 transition-all outline-none"
                />
              </div>
            </div>

            <div>
              <div className="flex items-center justify-between mb-1.5">
                <label className="block text-xs font-semibold text-[#111310]" htmlFor="password">
                  Password
                </label>
                <span className="text-[11px] font-semibold text-[#72796B]">
                  Demo: {ROLE_CONFIG[selectedRole].defaultPassword}
                </span>
              </div>
              <div className="relative">
                <div className="pointer-events-none absolute inset-y-0 left-0 pl-4 flex items-center text-[#72796B]">
                  <Lock className="h-4 w-4" />
                </div>
                <input
                  id="password"
                  name="password"
                  type={showPassword ? "text" : "password"}
                  required
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="Enter password"
                  className="block w-full rounded-2xl border border-[#E7EAE0] bg-white pl-11 pr-11 py-3 text-sm text-[#111310] placeholder:text-[#72796B]/60 focus:border-[#111310] focus:ring-2 focus:ring-[#C9F238]/60 transition-all outline-none"
                />
                <button
                  type="button"
                  onClick={() => setShowPassword(!showPassword)}
                  className="absolute inset-y-0 right-0 pr-4 flex items-center text-[#72796B] hover:text-[#111310] transition-colors cursor-pointer"
                  aria-label="Toggle password visibility"
                >
                  {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
            </div>

            <div className="flex items-center pt-0.5">
              <input
                id="remember-me"
                name="remember-me"
                type="checkbox"
                checked={rememberMe}
                onChange={(e) => setRememberMe(e.target.checked)}
                className="h-4 w-4 rounded border-[#E7EAE0] accent-[#111310] cursor-pointer"
              />
              <label
                htmlFor="remember-me"
                className="ml-2.5 block text-xs font-medium text-[#111310] select-none cursor-pointer"
              >
                Keep me signed in
              </label>
            </div>

            <div className="pt-2">
              <button
                type="submit"
                disabled={loading}
                className="w-full flex items-center justify-between bg-[#111310] hover:bg-[#1e221b] active:scale-[0.99] disabled:opacity-60 text-white font-bold text-sm p-2 pr-5 rounded-full shadow-sm transition-all duration-150 cursor-pointer"
              >
                <span className="w-10 h-10 rounded-full bg-[#C9F238] text-[#111310] flex items-center justify-center shrink-0">
                  {loading ? (
                    <Loader2 className="w-4 h-4 animate-spin" />
                  ) : (
                    <ArrowRight className="w-4 h-4" />
                  )}
                </span>
                <span>{loading ? "Signing in..." : "Sign In to AcadTrack"}</span>
                <span className="text-[11px] text-[#8D9484] font-semibold">JWT</span>
              </button>
            </div>

            <div className="flex items-center justify-center gap-1.5 pt-2 text-[11px] text-[#72796B] text-center">
              <ShieldCheck className="w-3.5 h-3.5 text-[#111310]" />
              <span>Role-based institutional access control</span>
            </div>
          </form>
        </div>
      </section>
    </main>
  );
}
