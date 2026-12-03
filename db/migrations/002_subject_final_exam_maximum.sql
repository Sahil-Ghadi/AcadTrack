-- Existing subjects retain their current internal maxima. Final exam maxima
-- are configured explicitly because subject credits are not recorded.
ALTER TABLE subject
  ADD COLUMN IF NOT EXISTS max_final_exam_marks numeric(5,2)
  CHECK (max_final_exam_marks > 0);
