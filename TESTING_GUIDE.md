# Testing Guide - Teaching Load-Based Compliance System

## Prerequisites

Before testing, you MUST execute the database migration script in Supabase:

### Step 1: Execute Migration in Supabase
1. Go to your Supabase project: https://app.supabase.com
2. Navigate to the **SQL Editor**
3. Create a new query and copy-paste the contents of `/scripts/add_teaching_load_compliance.sql`
4. Execute the script
5. Verify success - you should see no errors

**Expected Output:** The script will:
- Add `teaching_load_id` column to submissions table
- Add `compliance_status` column to submissions table
- Create three performance indexes
- Create the `calculate_compliance_status()` function

---

## Test Cases

### Test 1: Teaching Load Selector on Upload Page
**Objective:** Verify that teaching loads are displayed correctly on the upload form

**Steps:**
1. Go to the dashboard: `https://your-app/dashboard/upload`
2. Log in as a teacher
3. Click "Select a file" to choose a document
4. Look for the "Teaching Load" dropdown (should appear first in the form)
5. Click the dropdown - it should display all active teaching loads in format: `Subject - Grade Level`

**Expected Results:**
- Teaching load dropdown is visible and required (marked with red asterisk *)
- Dropdown shows multiple teaching loads if they exist
- Each option displays in format "Subject - Grade Level" (e.g., "Mathematics - 1", "Filipino - 2")
- If no teaching loads exist, show message: "No teaching loads available"
- Teacher can select a teaching load

**Pass Criteria:** ✓ Dropdown displays and allows selection

---

### Test 2: Upload with Teaching Load
**Objective:** Verify that document uploads include the teaching load ID

**Steps:**
1. From Test 1, after selecting a teaching load:
2. Fill in Document Details:
   - Select Document Type (DLL, ISP, or ISR)
   - Optionally fill Week Number
3. Click "Start Upload Pipeline"
4. Wait for upload to complete
5. Note the file hash from the success message

**Expected Results:**
- Upload completes successfully
- File hash is generated and displayed
- Document is stored with the selected teaching load

**Pass Criteria:** ✓ Upload succeeds and returns a hash

---

### Test 3: Compliance Status Calculation
**Objective:** Verify that compliance status is correctly calculated based on day of week

**Steps:**
1. Complete Test 2 and note the file hash
2. Check what day of the week it is today:
   - **Monday** → expect "on-time" status
   - **Tuesday** → expect "late" status
   - **Wednesday-Sunday** → expect "missing" status
3. Go to verification page: `https://your-app/verify/[HASH]` (replace [HASH] with your file hash)
4. Look at the "Compliance" badge

**Expected Results:**

| Day | Badge Color | Text | Status Field |
|-----|------------|------|--------------|
| Monday | Green | ✓ On-Time (Monday) | Compliant |
| Tuesday | Yellow | ⚠ Late (Tuesday) | Late |
| Wed-Sun | Red | ✗ Missing (Wed+) | Non-compliant |

**Pass Criteria:** ✓ Compliance status matches current day of week

---

### Test 4: Verification Page Display
**Objective:** Verify that teaching load information displays on the verification page

**Steps:**
1. Use the hash from Test 2
2. Visit verification page: `https://your-app/verify/[HASH]`
3. Look for the following fields:
   - Document name
   - Document type (DLL/ISP/ISR)
   - Teacher name
   - School name
   - **Teaching Load** (new field)
   - **Compliance** (new field with colored badge)
   - Status
   - Upload date
   - SHA-256 Hash

**Expected Results:**
- All fields display correctly
- Teaching Load shows: "[Subject] - Grade [Level]" (e.g., "Mathematics - Grade 1")
- Compliance badge shows appropriate status and color
- All other fields display as before (backwards compatible)

**Pass Criteria:** ✓ All fields display and teaching load is visible

---

### Test 5: QR Code Verification
**Objective:** Verify that QR codes still contain the correct hash

**Steps:**
1. From Test 2, get your file hash
2. Open the uploaded PDF document in your file manager
3. Scan the QR code embedded in the PDF with your phone or a QR code reader
4. The QR code should point to: `https://your-app/verify/[HASH]`
5. Scanning should take you to the verification page for that document

**Expected Results:**
- QR code is readable and embedded in PDF
- QR code URL contains correct hash
- Verification page loads when QR is scanned
- All document details display correctly

**Pass Criteria:** ✓ QR code works and contains correct hash

---

## Debugging Checklist

If tests fail, check:

- [ ] Migration script executed successfully in Supabase
- [ ] No database errors in Supabase SQL editor
- [ ] Columns exist in submissions table: `teaching_load_id`, `compliance_status`
- [ ] User has at least one active teaching load (check in teaching_loads table)
- [ ] Browser console shows no JavaScript errors (F12 → Console)
- [ ] Network tab shows successful API calls (F12 → Network)
- [ ] Supabase connection details are correct in `.env`

## Troubleshooting

### Teaching Load Dropdown is Empty
- Check database: Are there any teaching loads with `is_active = true` for your user?
- Check Supabase SQL: `SELECT * FROM teaching_loads WHERE user_id = '[your-user-id]' AND is_active = true;`

### Compliance Status Shows Wrong Value
- Check the day of week (use JavaScript: `new Date().getDay()`)
- Monday = 1, Tuesday = 2, Wednesday = 3, etc.
- Verify the calculateComplianceStatus() function in pipeline.ts

### Teaching Load Not Showing on Verification
- Check that teaching_load_id was saved: `SELECT teaching_load_id FROM submissions WHERE file_hash = '[your-hash]';`
- Verify the teaching_loads table has the record

### QR Code Not Working
- Check if QR code is embedded in PDF (open with PDF reader)
- Check if hash in database matches hash in QR code
- Verify verification page route is correct: `/verify/[hash]`

---

## Success Criteria

All tests pass when:
1. ✓ Teaching load selector appears and displays all active teaching loads
2. ✓ Document uploads with teaching load ID
3. ✓ Compliance status is calculated based on current day of week
4. ✓ Verification page displays teaching load details
5. ✓ QR code still works and contains correct hash
6. ✓ All fields display correctly on verification page
7. ✓ Compliance badge shows correct color and status

---

## Submitting Feedback

If you encounter issues:
1. Note the specific test case that failed
2. Check the browser console for errors
3. Check Supabase SQL editor for database issues
4. Provide the error message and steps to reproduce
