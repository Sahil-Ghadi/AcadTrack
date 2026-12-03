/**
 * Resolve the reference academic start year from an academic_year string
 * (e.g. "2026-2027" -> 2026) or fall back to the current Indian academic year
 * (Jan-Jun belong to the previous calendar year's academic session).
 */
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
 *
 * Returns "Alumni" for graduated batches and "Upcoming" for future batches.
 */
export function computeYearLabel(
  startYear: number,
  endYear: number,
  programLevel?: string | null,
  academicYear?: string | number | null,
): string {
  const refYear = resolveAcademicStartYear(academicYear);
  const yearNum = refYear - startYear + 1;
  const duration = endYear - startYear;

  if (yearNum < 1) return "Upcoming";
  if (yearNum > duration) return "Alumni";

  // M.E. / M.Tech (typically 2 years)
  if (programLevel && /^m\./i.test(programLevel)) {
    return `ME-${yearNum}`;
  }

  // B.E. / B.Tech (typically 4 years)
  const beLabels = ["FE", "SE", "TE", "BE"];
  return beLabels[yearNum - 1] ?? `Year-${yearNum}`;
}
