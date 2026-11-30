/**
 * Compute a human-readable year label (FE / SE / TE / BE / ME-1 / ME-2)
 * from a batch's start_year, end_year, and the program level.
 *
 * Returns "Alumni" for graduated batches and "Upcoming" for future batches.
 */
export function computeYearLabel(
  startYear: number,
  endYear: number,
  programLevel?: string | null,
): string {
  const currentCalYear = new Date().getFullYear();
  const yearNum = currentCalYear - startYear + 1;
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
