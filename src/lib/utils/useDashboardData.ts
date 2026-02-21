/**
 * Dashboard Data Utilities
 * Shared compliance calculation helpers for all 4 dashboards.
 */

const ACADEMIC_YEAR_START = new Date('2025-08-01');

export interface ComplianceStats {
    compliant: number;
    late: number;
    nonCompliant: number;
    totalUploaded: number;
    expected: number;
    rate: number; // 0-100
}

export interface WeeklyData {
    week: number;
    label: string;
    compliant: number;
    late: number;
    nonCompliant: number;
    rate: number;
}

export function calculateCompliance(
    submissions: { status?: string; compliance_status?: string }[],
    teachingLoadsCount: number = 0,
    targetWeek?: number
): ComplianceStats {
    const currentWeek = targetWeek || getWeekNumber();
    const expected = teachingLoadsCount > 0 ? teachingLoadsCount * currentWeek : submissions.length;

    if (!submissions || submissions.length === 0) {
        return { compliant: 0, late: 0, nonCompliant: 0, totalUploaded: 0, expected, rate: 0 };
    }

    let compliant = 0;
    let late = 0;
    let nonCompliant = 0;

    for (const s of submissions) {
        const cs = s.compliance_status || mapStatusToCompliance(s.status);
        if (cs === 'compliant' || cs === 'on-time') compliant++;
        else if (cs === 'late') late++;
        else nonCompliant++;
    }

    const totalUploaded = submissions.length;
    // Compliance Rate is Compliant / Expected
    const rate = expected > 0 ? Math.round((compliant / expected) * 100) : 0;

    return { compliant, late, nonCompliant, totalUploaded, expected, rate };
}

/** Fallback: derive compliance from status column if compliance_status is absent */
function mapStatusToCompliance(status?: string): string {
    if (status === 'Compliant') return 'compliant';
    if (status === 'Late') return 'late';
    return 'non-compliant';
}

export function getWeekNumber(date: Date = new Date()): number {
    const diff = date.getTime() - ACADEMIC_YEAR_START.getTime();
    const week = Math.ceil(diff / (1000 * 60 * 60 * 24 * 7));
    return Math.max(1, week);
}

export function getComplianceColor(rate: number): string {
    if (rate >= 80) return '#008751'; // green
    if (rate >= 50) return '#FCD116'; // yellow
    return '#CE1126'; // red
}

export function getComplianceClass(rate: number): string {
    if (rate >= 80) return 'text-deped-green';
    if (rate >= 50) return 'text-deped-gold-dark';
    return 'text-deped-red';
}

export function getComplianceBgClass(rate: number): string {
    if (rate >= 80) return 'bg-deped-green/15';
    if (rate >= 50) return 'bg-deped-gold/15';
    return 'bg-deped-red/15';
}

export function getTrendDirection(current: number, previous: number): 'up' | 'down' | 'stable' {
    const diff = current - previous;
    if (diff > 2) return 'up';
    if (diff < -2) return 'down';
    return 'stable';
}

export function getTrendIcon(dir: 'up' | 'down' | 'stable'): string {
    if (dir === 'up') return '↑';
    if (dir === 'down') return '↓';
    return '→';
}

export function groupSubmissionsByWeek(
    submissions: { created_at: string; status?: string; compliance_status?: string; week_number?: number }[],
    weekCount = 8
): WeeklyData[] {
    const currentWeek = getWeekNumber();
    const weeks: WeeklyData[] = [];

    for (let i = weekCount - 1; i >= 0; i--) {
        const wk = currentWeek - i;
        if (wk < 1) continue;
        const weekSubs = submissions.filter(s => {
            if (s.week_number) return s.week_number === wk;
            return getWeekNumber(new Date(s.created_at)) === wk;
        });
        const stats = calculateCompliance(weekSubs);
        weeks.push({
            week: wk,
            label: `W${wk}`,
            compliant: stats.compliant,
            late: stats.late,
            nonCompliant: stats.nonCompliant,
            rate: stats.rate,
        });
    }

    return weeks;
}

export function formatComplianceRate(rate: number): string {
    return `${Math.round(rate)}%`;
}
