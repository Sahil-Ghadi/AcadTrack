function resolveAcademicStartYear(academicYear?: string | number | null): number {
  if (typeof academicYear === "number" && Number.isFinite(academicYear)) {
    return academicYear;
  }
  if (typeof academicYear === "string") {
    const match = academicYear.match(/^(\d{4})/);
    if (match) return Number(match[1]);
  }
  const now = new Date();
  return now.getMonth() < 6 ? now.getFullYear() - 1 : now.getFullYear();
}

/**
 * Compute a human-readable year label (FE / SE / TE / BE / ME-1 / ME-2)
 * from a batch's start_year, end_year, program level, and active academic year.
 */
export function computeYearLabel(
  startYear?: number | null,
  endYear?: number | null,
  programLevel?: string | null,
  academicYear?: string | number | null,
): string {
  if (!startYear || !endYear) return "";
  const refYear = resolveAcademicStartYear(academicYear);
  const yearNum = refYear - startYear + 1;
  const duration = endYear - startYear;

  if (yearNum < 1) return "Upcoming";
  if (yearNum > duration) return "Alumni";

  if (programLevel && /^m\./i.test(programLevel)) {
    return `ME-${yearNum}`;
  }

  const beLabels = ["FE", "SE", "TE", "BE"];
  return beLabels[yearNum - 1] ?? `Year-${yearNum}`;
}

export function formatSectionLabel(
  sec: {
    name?: string;
    program_level?: string | null;
    department_code?: string | null;
    start_year?: number | null;
    end_year?: number | null;
  },
  academicYear?: string | number | null,
): string {
  const yr = computeYearLabel(sec.start_year, sec.end_year, sec.program_level, academicYear);
  const prefix = [sec.program_level, sec.department_code, yr].filter(Boolean).join(" ");
  const batchRange = sec.start_year && sec.end_year ? `(${sec.start_year}–${sec.end_year})` : "";
  return `${prefix ? `${prefix} ` : ""}${batchRange} • Sec ${sec.name ?? ""}`.trim();
}
