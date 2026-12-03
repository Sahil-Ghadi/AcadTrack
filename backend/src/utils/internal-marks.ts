export const markComponents = ["IT1", "IT2", "IT3", "ASSIGNMENT"] as const;
export type MarkComponent = typeof markComponents[number];

interface AssessmentScheme {
  subject_type: string;
  max_it_marks: number;
  max_assignment_marks: number;
}

export function internalScheme(subject: AssessmentScheme) {
  const componentCents = Math.round(subject.max_it_marks * 100) + Math.round(subject.max_assignment_marks * 100);
  const lab = subject.subject_type === "lab";
  return {
    max_internal_marks: lab ? 15 : componentCents / 100,
    internal_scheme_pending: lab && componentCents !== 1500,
  };
}

export function calculateInternalMarks(subject: AssessmentScheme, marks: {
  it1?: number | null;
  it2?: number | null;
  it3?: number | null;
  assignment?: number | null;
}) {
  if (internalScheme(subject).internal_scheme_pending) {
    return { best_of_two_it: null, total_internal_marks: null };
  }
  const scores = [marks.it1, marks.it2, marks.it3]
    .filter((score): score is number => score != null)
    .sort((a, b) => b - a);
  // Scores are stored to two decimals. Work in cents to round half up.
  const bestCents = scores.length < 2 ? null :
    Math.round((Math.round(scores[0] * 100) + Math.round(scores[1] * 100)) / 2);
  return {
    best_of_two_it: bestCents === null ? null : bestCents / 100,
    total_internal_marks: bestCents === null || marks.assignment == null
      ? null
      : (bestCents + Math.round(marks.assignment * 100)) / 100,
  };
}
