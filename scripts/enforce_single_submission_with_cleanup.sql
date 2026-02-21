-- ═══════════════════════════════════════════════════════════════
-- Migration: Enforce One Submission per Load/Deadline (with Cleanup)
-- Purpose: Remove existing duplicates and prevent future ones.
-- ═══════════════════════════════════════════════════════════════

-- 1. Identify and remove duplicates (keeping only the most recent submission)
DELETE FROM submissions
WHERE id IN (
    SELECT id
    FROM (
        SELECT id,
               ROW_NUMBER() OVER (
                   PARTITION BY teaching_load_id, week_number, school_year, doc_type 
                   ORDER BY created_at DESC
               ) as row_num
        FROM submissions
        -- Only target records where teaching_load_id is set
        WHERE teaching_load_id IS NOT NULL
    ) t
    WHERE t.row_num > 1
);

-- 2. Now add the unique constraint
-- We use a name that describes the constraint
ALTER TABLE submissions
DROP CONSTRAINT IF EXISTS submissions_unique_load_week_type;

ALTER TABLE submissions
ADD CONSTRAINT submissions_unique_load_week_type 
UNIQUE(teaching_load_id, week_number, school_year, doc_type);
