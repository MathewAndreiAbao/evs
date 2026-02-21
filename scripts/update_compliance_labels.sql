-- ═══════════════════════════════════════════════════════════════
-- Migration: Update Compliance Labels
-- Purpose: Standardize on 'compliant', 'late', 'non-compliant'
-- ═══════════════════════════════════════════════════════════════

-- 1. Update existing data
UPDATE submissions SET compliance_status = 'compliant' WHERE compliance_status = 'on-time';
UPDATE submissions SET compliance_status = 'non-compliant' WHERE compliance_status = 'missing';

-- 2. Update check constraint
ALTER TABLE submissions DROP CONSTRAINT IF EXISTS submissions_compliance_status_check;

ALTER TABLE submissions 
ADD CONSTRAINT submissions_compliance_status_check 
CHECK (compliance_status IN ('compliant', 'late', 'non-compliant'));

-- 3. Update status column for consistency (optional but helpful)
UPDATE submissions SET status = 'Compliant' WHERE compliance_status = 'compliant';
UPDATE submissions SET status = 'Late' WHERE compliance_status = 'late';
UPDATE submissions SET status = 'Non-compliant' WHERE compliance_status = 'non-compliant';
