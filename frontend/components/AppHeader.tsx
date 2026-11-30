"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { getStoredUser, clearStoredAuth, subscribeToAuthChange, User } from "@/lib/api";
import { LogOut, ShieldCheck, UserCheck, GraduationCap, BookOpen } from "lucide-react";

export interface NavItem {
  key: string;
  label: string;
  icon?: React.ComponentType<{ className?: string }>;
  badge?: string | number;
}

interface AppHeaderProps {
  navItems?: NavItem[];
  activeTab?: string;
  onTabChange?: (key: string) => void;
  termText?: string;
  statusBadge?: string;
}

export default function AppHeader({
  navItems = [],
  activeTab,
  onTabChange,
  termText = "AY 2026-27 • Active Term",
  statusBadge,
}: AppHeaderProps) {
  const router = useRouter();
  const [user, setUser] = useState<User | null>(null);

  useEffect(() => {
    setUser(getStoredUser());
    const unsubscribe = subscribeToAuthChange((newUser) => {
      setUser(newUser);
    });
    return unsubscribe;
  }, []);

  async function handleLogout() {
    try {
      await fetch("/api/auth/logout", { method: "POST" });
    } catch {}
    clearStoredAuth();
    router.push("/login");
  }

  const roleLabels: Record<string, { label: string; icon: any }> = {
    college_admin: { label: "College Admin", icon: ShieldCheck },
    dept_admin: { label: "HOD / Dept Admin", icon: BookOpen },
    faculty: { label: "Faculty", icon: UserCheck },
    student: { label: "Student", icon: GraduationCap },
  };

  const roleInfo = user ? roleLabels[user.role] || { label: user.role, icon: ShieldCheck } : null;
  const userInitials = user?.email ? user.email.slice(0, 2).toUpperCase() : "AT";

  return (
    <header className="sticky top-0 left-0 w-full z-40 bg-[#F5F6F1]/90 backdrop-blur-md border-b border-[#E7EAE0]">
      <div className="max-w-[1440px] mx-auto px-4 sm:px-6 lg:px-8 flex flex-col justify-between">
        {/* Row 1: Brand & User Identity */}
        <div className="h-16 flex items-center justify-between">
          <div className="flex items-center gap-3 sm:gap-4">
            <div className="w-10 h-10 rounded-full bg-[#111310] flex items-center justify-center text-[#C9F238] font-extrabold text-sm tracking-tight shrink-0 select-none">
              AT
            </div>

            <div className="flex flex-col">
              <div className="flex items-center gap-2">
                <span className="font-bold text-base sm:text-lg text-[#111310] leading-tight tracking-tight">
                  AcadTrack
                </span>
                <span className="hidden md:inline-flex text-[10px] font-bold uppercase tracking-wider bg-[#EDF9B8] text-[#111310] px-2.5 py-0.5 rounded-full border border-[#D8EBA0]">
                  v2.4
                </span>
              </div>
              <span className="text-[11px] sm:text-xs text-[#72796B] font-medium leading-none mt-0.5">
                Attendance &amp; Marks System
              </span>
            </div>

            <div className="h-5 w-px bg-[#E7EAE0] hidden sm:block mx-1"></div>

            <div className="hidden sm:inline-flex items-center gap-2 px-3 py-1.5 rounded-full bg-white text-[#111310] border border-[#E7EAE0]">
              <span className="w-2 h-2 rounded-full bg-[#C9F238] ring-2 ring-[#111310]/15 animate-pulse"></span>
              <span className="text-[11px] font-semibold tracking-wide">
                {termText}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-2 sm:gap-3">
            {user && (
              <div className="flex items-center gap-2.5">
                <div className="hidden md:flex flex-col text-right">
                  <span className="text-xs font-semibold text-[#111310] leading-tight">
                    {user.email}
                  </span>
                  <div className="flex justify-end mt-0.5">
                    <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-bold bg-[#EDF9B8] text-[#111310]">
                      {roleInfo?.label}
                    </span>
                  </div>
                </div>

                <div className="w-9 h-9 rounded-full bg-[#111310] text-[#C9F238] flex items-center justify-center font-bold text-xs select-none">
                  {userInitials}
                </div>
              </div>
            )}

            <button
              onClick={handleLogout}
              className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-full text-xs font-semibold bg-white text-[#72796B] hover:text-red-700 hover:bg-red-50 border border-[#E7EAE0] hover:border-red-200 transition-all cursor-pointer"
              title="Sign out of system"
              type="button"
            >
              <LogOut className="w-3.5 h-3.5" />
              <span className="hidden sm:inline">Sign out</span>
            </button>
          </div>
        </div>

        {/* Row 2: Pill Navigation matching Mobile FloatingPillNavBar */}
        {navItems.length > 0 && (
          <div className="pb-3 flex items-center justify-between overflow-x-auto no-scrollbar">
            <nav className="inline-flex items-center gap-1 p-1.5 bg-white rounded-full border border-[#E7EAE0] shadow-xs">
              {navItems.map((item) => {
                const isActive = activeTab === item.key;
                const Icon = item.icon;
                return (
                  <button
                    key={item.key}
                    type="button"
                    onClick={() => onTabChange && onTabChange(item.key)}
                    className={`inline-flex items-center gap-2 px-4 py-2 rounded-full text-xs font-semibold transition-all duration-200 whitespace-nowrap cursor-pointer select-none ${
                      isActive
                        ? "bg-[#0E1B13] text-white shadow-xs"
                        : "text-[#72796B] hover:text-[#111310] hover:bg-[#F5F6F1]"
                    }`}
                  >
                    {Icon && (
                      <Icon
                        className={`w-3.5 h-3.5 ${
                          isActive ? "text-[#C9F238]" : "text-[#72796B]"
                        }`}
                      />
                    )}
                    <span>{item.label}</span>
                    {item.badge !== undefined && (
                      <span
                        className={`px-1.5 py-0.5 rounded-full text-[10px] font-bold ${
                          isActive
                            ? "bg-[#C9F238] text-[#111310]"
                            : "bg-[#F0F2EA] text-[#111310]"
                        }`}
                      >
                        {item.badge}
                      </span>
                    )}
                  </button>
                );
              })}
            </nav>

            {statusBadge && (
              <div className="hidden lg:flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-[#111310] text-white text-[11px] font-semibold shrink-0 ml-4">
                <span className="w-1.5 h-1.5 rounded-full bg-[#C9F238] animate-pulse"></span>
                <span>{statusBadge}</span>
              </div>
            )}
          </div>
        )}
      </div>
    </header>
  );
}
