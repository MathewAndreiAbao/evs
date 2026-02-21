-- ═══════════════════════════════════════════════════════════════
-- Migration: Enforce One Submission per Load/Deadline
-- Purpose: Prevent duplicate submissions for the same teaching load, 
--          week, and document type.
-- ═══════════════════════════════════════════════════════════════

-- 1. Add unique constraint to submissions table
ALTER TABLE submissions
ADD CONSTRAINT submissions_unique_load_week_type 
UNIQUE(teaching_load_id, week_number, school_year, doc_type);
