# Teaching Load-Based Compliance System - Implementation Summary

## Overview
This implementation ties document submissions to specific teaching loads and automatically calculates compliance status based on the day of submission (Monday = on-time, Tuesday = late, Wednesday+ = missing).

## Database Changes (SQL)

### 1. Add Columns to `submissions` Table
```sql
ALTER TABLE submissions 
ADD COLUMN IF NOT EXISTS teaching_load_id UUID REFERENCES teaching_loads(id) ON DELETE SET NULL;

ALTER TABLE submissions 
ADD COLUMN IF NOT EXISTS compliance_status TEXT DEFAULT 'on-time' 
CHECK (compliance_status IN ('on-time', 'late', 'missing'));
```

### 2. Create Indexes for Performance
```sql
CREATE INDEX IF NOT EXISTS idx_submissions_teaching_load 
ON submissions(teaching_load_id);

CREATE INDEX IF NOT EXISTS idx_submissions_compliance_status 
ON submissions(compliance_status);

CREATE INDEX IF NOT EXISTS idx_submissions_user_teaching_load 
ON submissions(user_id, teaching_load_id);
```

### 3. Compliance Status Calculation Function
```sql
CREATE OR REPLACE FUNCTION calculate_compliance_status(submission_date TIMESTAMPTZ)
RETURNS TEXT AS $$
DECLARE
  day_of_week INTEGER;
  status TEXT;
BEGIN
  day_of_week := EXTRACT(DOW FROM submission_date);
  
  CASE day_of_week
    WHEN 1 THEN status := 'on-time';      -- Monday
    WHEN 2 THEN status := 'late';         -- Tuesday
    ELSE status := 'missing';              -- Wednesday to Sunday
  END CASE;
  
  RETURN status;
END;
$$ LANGUAGE plpgsql IMMUTABLE;
```

## Code Changes

### 1. Upload Page (`src/routes/dashboard/upload/+page.svelte`)
- **Added:** Teaching load selector dropdown
- **Behavior:** Fetches active teaching loads for the logged-in teacher
- **Display:** Shows as "Subject - Grade Level" format
- **Requirement:** Must select a teaching load before uploading (mandatory field)
- **Integration:** Passes `teachingLoadId` to the pipeline

### 2. Pipeline (`src/lib/utils/pipeline.ts`)
- **Added:** `teachingLoadId` to `PipelineOptions` interface
- **Added:** `calculateComplianceStatus()` function that determines status based on current day
- **Logic:**
  - Monday (dayOfWeek === 1) → "on-time"
  - Tuesday (dayOfWeek === 2) → "late"
  - Wednesday-Sunday → "missing"
- **Database Insert:** Now includes `teaching_load_id` and `compliance_status` fields
- **Status Mapping:** Maps compliance_status to submission status field

### 3. Verification Page (`src/routes/verify/[hash]/+page.svelte`)
- **Added:** Teaching load subject and grade level to query results
- **Display:** Shows "Teaching Load" field with "Subject - Grade Level" format
- **Added:** Compliance status badge with visual indicators:
  - Green "✓ On-Time (Monday)" for on-time submissions
  - Yellow "⚠ Late (Tuesday)" for late submissions
  - Red "✗ Missing (Wed+)" for missing submissions
- **Query Update:** Joins with `teaching_loads` table to fetch teaching load details

## Compliance Logic

The compliance status is calculated at submission time based on the current day of the week:

| Day | Status | Description |
|-----|--------|-------------|
| Monday | on-time | Submitted on the deadline day |
| Tuesday | late | Submitted one day late |
| Wednesday-Sunday | missing | Not submitted by Tuesday |

## Database Schema
The `submissions` table now has these new columns:
- `teaching_load_id` (UUID): Foreign key to the `teaching_loads` table
- `compliance_status` (TEXT): One of 'on-time', 'late', or 'missing'

## Flow Diagram
```
Teacher selects Teaching Load
         ↓
Upload Document with Teaching Load
         ↓
Pipeline calculates Compliance Status (based on day of week)
         ↓
Document stored with teaching_load_id & compliance_status
         ↓
QR code generated & embedded
         ↓
Verification page shows:
  - Teaching Load (Subject - Grade Level)
  - Compliance Status (On-time/Late/Missing)
```

## Migration File Location
The migration script is located at: `/scripts/add_teaching_load_compliance.sql`

Execute this script in Supabase SQL editor before deploying the application.

## Testing Checklist
- [ ] Migration script executed successfully
- [ ] Teaching load dropdown appears on upload page
- [ ] Can select teaching load and upload document
- [ ] Compliance status is calculated correctly based on day of week
- [ ] Verification page displays teaching load details
- [ ] Compliance status badge shows correct status and colors
- [ ] QR code still functions and contains correct hash
- [ ] Documents without teaching loads still work (backwards compatible)
