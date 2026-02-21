-- ═══════════════════════════════════════════════════════════════
-- Migration: District-based Calendar Management
-- Purpose: Allow each district to have its own submission deadlines
-- ═══════════════════════════════════════════════════════════════

-- 1. Add district_id to academic_calendar
ALTER TABLE academic_calendar 
ADD COLUMN IF NOT EXISTS district_id UUID REFERENCES districts(id) ON DELETE CASCADE;

-- 2. Update unique constraint
-- Remove old constraint
ALTER TABLE academic_calendar DROP CONSTRAINT IF EXISTS academic_calendar_school_year_quarter_week_number_key;

-- Add new district-aware unique constraint
ALTER TABLE academic_calendar 
ADD CONSTRAINT academic_calendar_district_unique 
UNIQUE(district_id, school_year, quarter, week_number);

-- 3. Update RLS Policies for academic_calendar
DROP POLICY IF EXISTS "All authenticated users can view calendar" ON academic_calendar;

-- Teachers and School Heads can see their own district's calendar
CREATE POLICY "Users can view their district calendar"
ON academic_calendar FOR SELECT TO authenticated
USING (
    district_id = (SELECT district_id FROM profiles WHERE id = auth.uid())
);

-- District Supervisors can manage their district's calendar
CREATE POLICY "Supervisors can manage their district calendar"
ON academic_calendar FOR ALL TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM profiles 
        WHERE id = auth.uid() 
        AND role = 'District Supervisor' 
        AND profiles.district_id = academic_calendar.district_id
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1 FROM profiles 
        WHERE id = auth.uid() 
        AND role = 'District Supervisor' 
        AND profiles.district_id = academic_calendar.district_id
    )
);
