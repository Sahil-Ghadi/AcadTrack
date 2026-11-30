/**
 * Compute a human-readable year label (FE / SE / TE / BE / ME-1 / ME-2)
 * from a batch's start_year, end_year, and program level.
 */
export function computeYearLabel(
  startYear?: number | null,
  endYear?: number | null,
  programLevel?: string | null,
): string {
  if (!startYear || !endYear) return "";
  const currentCalYear = new Date().getFullYear();
  const yearNum = currentCalYear - startYear + 1;
  const duration = endYear - startYear;

  if (yearNum < 1) return "Upcoming";
  if (yearNum > duration) return "Alumni";

  if (programLevel && /^m\./i.test(programLevel)) {
    return `ME-${yearNum}`;
  }

  const beLabels = ["FE", "SE", "TE", "BE"];
  return beLabels[yearNum - 1] ?? `Year-${yearNum}`;
}

export function formatSectionLabel(sec: {
  name?: string;
  program_level?: string | null;
  department_code?: string | null;
  start_year?: number | null;
  end_year?: number | null;
}): string {
  const yr = computeYearLabel(sec.start_year, sec.end_year, sec.program_level);
  const prefix = [sec.program_level, sec.department_code, yr].filter(Boolean).join(" ");
  const batchRange = sec.start_year && sec.end_year ? `(${sec.start_year}–${sec.end_year})` : "";
  return `${prefix ? `${prefix} ` : ""}${batchRange} • Sec ${sec.name ?? ""}`.trim();
}
