<script lang="ts">
    import { profile } from "$lib/utils/auth";
    import { supabase } from "$lib/utils/supabase";
    import StatCard from "$lib/components/StatCard.svelte";
    import ComplianceHeatmap from "$lib/components/ComplianceHeatmap.svelte";
    import ComplianceTrendChart from "$lib/components/ComplianceTrendChart.svelte";
    import DrillDownModal from "$lib/components/DrillDownModal.svelte";
    import { onMount } from "svelte";
    import { fly, fade } from "svelte/transition";
    import {
        calculateCompliance,
        groupSubmissionsByWeek,
        getComplianceClass,
        getComplianceBgClass,
        getTrendDirection,
        getTrendIcon,
        getWeekNumber,
    } from "$lib/utils/useDashboardData";

    // Data
    let schools = $state<any[]>([]);
    let allTeachers = $state<any[]>([]);
    let allSubmissions = $state<any[]>([]);
    let loading = $state(true);

    // KPI
    let kpi = $state({
        schoolCount: 0,
        teacherCount: 0,
        overallRate: 0,
        previousRate: 0,
        submissionCount: 0,
        atRiskSchools: 0,
    });

    // Filters
    let filterSubject = $state("all");
    let filterGrade = $state("all");
    let subjects = $state<string[]>([]);
    let grades = $state<string[]>([]);

    // Heatmap
    let heatmapRows = $state<string[]>([]);
    let heatmapWeeks = $state<{ week: number; label: string }[]>([]);
    let heatmapCells = $state<any[]>([]);

    // Trend chart
    let trendLabels = $state<string[]>([]);
    let trendDatasets = $state<any[]>([]);

    // School rankings
    const rankedSchools = $derived(() => {
        return schools
            .map((s) => {
                const schoolTeachers = allTeachers.filter(
                    (t) => t.school_id === s.id,
                );
                const schoolTeacherIds = new Set(
                    schoolTeachers.map((t) => t.id),
                );
                const schoolLoadsCount = schoolTeachers.reduce(
                    (sum, t) => sum + (t.loadCount || 0),
                    0,
                );

                const subs = allSubmissions.filter((sub) =>
                    schoolTeacherIds.has(sub.user_id),
                );
                const stats = calculateCompliance(subs, schoolLoadsCount);
                return { ...s, ...stats, teacherCount: schoolTeacherIds.size };
            })
            .sort((a, b) => b.rate - a.rate); // highest first
    });

    // Drill-down modal
    let showModal = $state(false);
    let modalTitle = $state("");
    let modalTeachers = $state<any[]>([]);

    onMount(async () => {
        await loadData();
        loading = false;
    });

    async function loadData() {
        const userProfile = $profile;
        if (!userProfile) return;

        // Batch fetch everything
        const [schoolsRes, teachersRes, subsRes, loadsRes] = await Promise.all([
            supabase.from("schools").select("id, name").order("name"),
            supabase
                .from("profiles")
                .select("id, full_name, role, school_id")
                .eq("role", "Teacher"),
            supabase
                .from("submissions")
                .select(
                    "id, user_id, status, compliance_status, created_at, week_number, subject, teaching_loads(subject, grade_level)",
                )
                .order("created_at", { ascending: false }),
            supabase
                .from("teaching_loads")
                .select("id, user_id, profiles!inner(school_id)"),
        ]);

        schools = schoolsRes.data || [];
        allTeachers = teachersRes.data || [];
        allSubmissions = subsRes.data || [];
        const allLoads = loadsRes.data || [];

        // Attach teaching loads to each teacher for easier calculation later
        allTeachers = allTeachers.map((t) => ({
            ...t,
            loadCount: allLoads.filter((l) => l.user_id === t.id).length,
        }));

        // Extract filter options
        const subjectSet = new Set<string>();
        const gradeSet = new Set<string>();
        for (const s of allSubmissions) {
            if (s.subject) subjectSet.add(s.subject);
            const tl = Array.isArray(s.teaching_loads)
                ? s.teaching_loads[0]
                : s.teaching_loads;
            if (tl?.subject) subjectSet.add(tl.subject);
            if (tl?.grade_level) gradeSet.add(tl.grade_level);
        }
        subjects = [...subjectSet].sort();
        grades = [...gradeSet].sort();

        computeKPIs();
        buildHeatmap();
        buildTrendChart();
    }

    function getFilteredSubmissions() {
        let subs = allSubmissions;
        if (filterSubject !== "all") {
            subs = subs.filter((s) => {
                const tl = Array.isArray(s.teaching_loads)
                    ? s.teaching_loads[0]
                    : s.teaching_loads;
                return (
                    s.subject === filterSubject || tl?.subject === filterSubject
                );
            });
        }
        if (filterGrade !== "all") {
            subs = subs.filter((s) => {
                const tl = Array.isArray(s.teaching_loads)
                    ? s.teaching_loads[0]
                    : s.teaching_loads;
                return tl?.grade_level === filterGrade;
            });
        }
        return subs;
    }

    function computeKPIs() {
        const filtered = getFilteredSubmissions();
        const totalDistrictLoads = allTeachers.reduce(
            (sum, t) => sum + (t.loadCount || 0),
            0,
        );
        const overallStats = calculateCompliance(filtered, totalDistrictLoads);
        kpi.schoolCount = schools.length;
        kpi.teacherCount = allTeachers.length;
        kpi.overallRate = overallStats.rate;
        kpi.submissionCount = filtered.length;

        // Previous week
        const currentWeek = getWeekNumber();
        const prevSubs = filtered.filter((s) => {
            const wn = s.week_number || getWeekNumber(new Date(s.created_at));
            return wn === currentWeek - 1;
        });
        kpi.previousRate = calculateCompliance(prevSubs).rate;

        // At-risk schools (<50%)
        kpi.atRiskSchools = schools.filter((s) => {
            const schoolTeachers = allTeachers.filter(
                (t) => t.school_id === s.id,
            );
            const schoolTeacherIds = new Set(schoolTeachers.map((t) => t.id));
            const schoolLoadsCount = schoolTeachers.reduce(
                (sum, t) => sum + (t.loadCount || 0),
                0,
            );

            const subs = filtered.filter((sub) =>
                schoolTeacherIds.has(sub.user_id),
            );
            const stats = calculateCompliance(subs, schoolLoadsCount);
            return stats.rate < 50 && subs.length > 0;
        }).length;
    }

    function buildHeatmap() {
        const currentWeek = getWeekNumber();
        const weeks = [];
        for (let i = 7; i >= 0; i--) {
            const wk = currentWeek - i;
            if (wk >= 1) weeks.push({ week: wk, label: `W${wk}` });
        }
        heatmapWeeks = weeks;

        const filtered = getFilteredSubmissions();
        heatmapRows = schools.map(
            (s) => s.name?.replace(" Elementary School", " ES") || "Unknown",
        );

        const cells: any[] = [];
        for (const school of schools) {
            const teacherIds = new Set(
                allTeachers
                    .filter((t) => t.school_id === school.id)
                    .map((t) => t.id),
            );
            const shortName =
                school.name?.replace(" Elementary School", " ES") || "Unknown";
            for (const w of weeks) {
                const weekSubs = filtered.filter((s) => {
                    if (!teacherIds.has(s.user_id)) return false;
                    const wn =
                        s.week_number || getWeekNumber(new Date(s.created_at));
                    return wn === w.week;
                });
                const stats = calculateCompliance(weekSubs);
                cells.push({
                    row: shortName,
                    week: w.week,
                    weekLabel: w.label,
                    rate: stats.rate,
                    count: weekSubs.length,
                    tooltip: `${shortName} — ${w.label}: ${stats.rate}% (${stats.compliant}✓ ${stats.late}⏰ ${stats.nonCompliant}❌)`,
                });
            }
        }
        heatmapCells = cells;
    }

    function buildTrendChart() {
        const filtered = getFilteredSubmissions();
        const weeklyAll = groupSubmissionsByWeek(filtered, 12);
        trendLabels = weeklyAll.map((w) => w.label);
        trendDatasets = [
            {
                label: "District Compliance",
                data: weeklyAll.map((w) => w.rate),
                color: "#0038A8",
            },
            {
                label: "80% Target",
                data: weeklyAll.map(() => 80),
                color: "#CE1126",
                dashed: true,
            },
        ];
    }

    // Re-compute when filters change
    $effect(() => {
        if (!loading) {
            filterSubject;
            filterGrade; // track
            computeKPIs();
            buildHeatmap();
            buildTrendChart();
        }
    });

    function openSchoolDrillDown(school: any) {
        const schoolTeachers = allTeachers.filter(
            (t) => t.school_id === school.id,
        );
        modalTitle = `🏫 ${school.name} — Teachers`;
        modalTeachers = schoolTeachers
            .map((t) => {
                const subs = allSubmissions.filter((s) => s.user_id === t.id);
                const stats = calculateCompliance(subs, t.loadCount);
                return { ...t, ...stats };
            })
            .sort((a, b) => a.rate - b.rate);
        showModal = true;
    }

    function formatDate(dateStr: string): string {
        return new Date(dateStr).toLocaleDateString("en-PH", {
            month: "short",
            day: "numeric",
        });
    }
</script>

<svelte:head>
    <title>District Monitoring — Smart E-VISION</title>
</svelte:head>

<div>
    <!-- Header -->
    <div class="mb-8 flex items-start justify-between flex-wrap gap-4">
        <div>
            <h1 class="text-2xl font-bold text-text-primary">
                🌐 District Compliance Monitor
            </h1>
            <p class="text-base text-text-secondary mt-1">
                Real-time district-wide KPIs and school performance tracking
            </p>
        </div>
        <!-- Filters -->
        <div class="flex gap-3">
            <select
                bind:value={filterSubject}
                class="px-3 py-2 text-sm bg-white/60 border border-gray-200 rounded-xl min-h-[40px]"
            >
                <option value="all">All Subjects</option>
                {#each subjects as sub}
                    <option value={sub}>{sub}</option>
                {/each}
            </select>
            <select
                bind:value={filterGrade}
                class="px-3 py-2 text-sm bg-white/60 border border-gray-200 rounded-xl min-h-[40px]"
            >
                <option value="all">All Grades</option>
                {#each grades as gr}
                    <option value={gr}>{gr}</option>
                {/each}
            </select>
        </div>
    </div>

    {#if loading}
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
            {#each Array(4) as _}
                <div class="glass-card-static p-6 animate-pulse">
                    <div class="h-4 bg-gray-200 rounded w-24 mb-3"></div>
                    <div class="h-8 bg-gray-200 rounded w-16"></div>
                </div>
            {/each}
        </div>
    {:else}
        <!-- KPI Cards -->
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
            <div in:fly={{ y: 20, duration: 400 }}>
                <StatCard icon="🏫" value={kpi.schoolCount} label="Schools" />
            </div>
            <div in:fly={{ y: 20, duration: 400, delay: 100 }}>
                <div class="glass-card-static p-5">
                    <div class="flex items-center gap-2 mb-1">
                        <span class="text-xl">📊</span>
                        {#if kpi.previousRate > 0}
                            {@const dir = getTrendDirection(
                                kpi.overallRate,
                                kpi.previousRate,
                            )}
                            <span
                                class="text-xs font-semibold {dir === 'up'
                                    ? 'text-deped-green'
                                    : dir === 'down'
                                      ? 'text-deped-red'
                                      : 'text-text-muted'}"
                            >
                                {getTrendIcon(dir)}
                                {Math.abs(kpi.overallRate - kpi.previousRate)}%
                                vs last wk
                            </span>
                        {/if}
                    </div>
                    <p class="text-2xl font-bold text-text-primary">
                        {kpi.overallRate}%
                    </p>
                    <p class="text-xs text-text-muted mt-1">
                        District Compliance
                    </p>
                </div>
            </div>
            <div in:fly={{ y: 20, duration: 400, delay: 200 }}>
                <StatCard
                    icon="👩‍🏫"
                    value={kpi.teacherCount}
                    label="Total Teachers"
                    color="from-deped-blue to-deped-blue-dark"
                />
            </div>
            <div in:fly={{ y: 20, duration: 400, delay: 300 }}>
                <StatCard
                    icon="🔴"
                    value={kpi.atRiskSchools}
                    label="At-Risk Schools"
                    color="from-deped-red to-red-700"
                />
            </div>
        </div>

        <!-- Heatmap + Trend Chart -->
        <div class="grid grid-cols-1 xl:grid-cols-2 gap-6 mb-8">
            <div
                class="glass-card-static p-6"
                in:fly={{ y: 20, duration: 500, delay: 400 }}
            >
                <h3 class="text-lg font-bold text-text-primary mb-4">
                    🔥 School Heatmap
                </h3>
                <ComplianceHeatmap
                    rows={heatmapRows}
                    weeks={heatmapWeeks}
                    cells={heatmapCells}
                    onCellClick={(row, week) => {
                        const school = schools.find(
                            (s) =>
                                (s.name?.replace(" Elementary School", " ES") ||
                                    "Unknown") === row,
                        );
                        if (school) openSchoolDrillDown(school);
                    }}
                />
            </div>

            <div
                class="glass-card-static p-6"
                in:fly={{ y: 20, duration: 500, delay: 500 }}
            >
                <h3 class="text-lg font-bold text-text-primary mb-4">
                    📈 12-Week District Trend
                </h3>
                {#if trendLabels.length > 0}
                    <ComplianceTrendChart
                        labels={trendLabels}
                        datasets={trendDatasets}
                        height={300}
                    />
                {:else}
                    <div
                        class="flex items-center justify-center h-[300px] text-text-muted"
                    >
                        <p>No trend data available</p>
                    </div>
                {/if}
            </div>
        </div>

        <!-- School Rankings -->
        <div
            class="glass-card-static overflow-hidden"
            in:fade={{ duration: 500, delay: 600 }}
        >
            <div class="px-6 py-4 border-b border-gray-100">
                <h3 class="text-lg font-bold text-text-primary">
                    🏆 School Rankings
                </h3>
                <p class="text-xs text-text-muted mt-0.5">
                    Ranked by compliance rate — click any school to see teacher
                    details
                </p>
            </div>

            {#if rankedSchools().length === 0}
                <div class="p-10 text-center text-text-muted">
                    No schools found
                </div>
            {:else}
                <div class="overflow-x-auto">
                    <table class="w-full text-sm">
                        <thead>
                            <tr class="border-b border-gray-100">
                                <th
                                    class="px-6 py-3 text-center text-xs font-semibold text-text-muted uppercase w-16"
                                    >#</th
                                >
                                <th
                                    class="px-4 py-3 text-left text-xs font-semibold text-text-muted uppercase"
                                    >School</th
                                >
                                <th
                                    class="px-4 py-3 text-center text-xs font-semibold text-text-muted uppercase"
                                    >Teachers</th
                                >
                                <th
                                    class="px-4 py-3 text-center text-xs font-semibold text-text-muted uppercase"
                                    >Compliant</th
                                >
                                <th
                                    class="px-4 py-3 text-center text-xs font-semibold text-text-muted uppercase"
                                    >Late</th
                                >
                                <th
                                    class="px-4 py-3 text-center text-xs font-semibold text-text-muted uppercase"
                                    >Non-compliant</th
                                >
                                <th
                                    class="px-4 py-3 text-left text-xs font-semibold text-text-muted uppercase w-40"
                                    >Compliance</th
                                >
                            </tr>
                        </thead>
                        <tbody class="divide-y divide-gray-50">
                            {#each rankedSchools() as school, i}
                                <tr
                                    class="hover:bg-white/40 transition-colors cursor-pointer"
                                    onclick={() => openSchoolDrillDown(school)}
                                >
                                    <td class="px-6 py-3 text-center">
                                        <span
                                            class="w-7 h-7 inline-flex items-center justify-center rounded-full text-xs font-bold {i <
                                            3
                                                ? 'bg-deped-green/15 text-deped-green'
                                                : i >=
                                                    rankedSchools().length - 3
                                                  ? 'bg-deped-red/15 text-deped-red'
                                                  : 'bg-gray-100 text-text-muted'}"
                                        >
                                            {i + 1}
                                        </span>
                                    </td>
                                    <td
                                        class="px-4 py-3 font-medium text-text-primary"
                                        >{school.name}</td
                                    >
                                    <td
                                        class="px-4 py-3 text-center text-text-secondary"
                                        >{school.teacherCount}</td
                                    >
                                    <td
                                        class="px-4 py-3 text-center text-deped-green font-semibold"
                                        >{school.compliant}</td
                                    >
                                    <td
                                        class="px-4 py-3 text-center text-deped-gold-dark font-semibold"
                                        >{school.late}</td
                                    >
                                    <td
                                        class="px-4 py-3 text-center text-deped-red font-semibold"
                                        >{school.nonCompliant}</td
                                    >
                                    <td class="px-4 py-3">
                                        <div class="flex items-center gap-2">
                                            <div
                                                class="flex-1 h-2.5 rounded-full bg-gray-100 overflow-hidden"
                                            >
                                                <div
                                                    class="h-full rounded-full transition-all duration-700"
                                                    style="width: {school.rate}%; background-color: {school.rate >=
                                                    80
                                                        ? '#008751'
                                                        : school.rate >= 50
                                                          ? '#FCD116'
                                                          : '#CE1126'}"
                                                ></div>
                                            </div>
                                            <span
                                                class="text-xs font-bold {getComplianceClass(
                                                    school.rate,
                                                )} w-10 text-right"
                                                >{school.rate}%</span
                                            >
                                        </div>
                                    </td>
                                </tr>
                            {/each}
                        </tbody>
                    </table>
                </div>
            {/if}
        </div>
    {/if}
</div>

<!-- School Drill-Down Modal -->
<DrillDownModal
    isOpen={showModal}
    title={modalTitle}
    onClose={() => {
        showModal = false;
    }}
>
    {#if modalTeachers.length === 0}
        <p class="text-center text-text-muted py-6">No teachers found</p>
    {:else}
        <div class="overflow-x-auto">
            <table class="w-full text-sm">
                <thead>
                    <tr class="border-b border-gray-100">
                        <th
                            class="px-4 py-2 text-left text-xs font-semibold text-text-muted"
                            >Teacher</th
                        >
                        <th
                            class="px-3 py-2 text-center text-xs font-semibold text-text-muted"
                            >Compliant</th
                        >
                        <th
                            class="px-3 py-2 text-center text-xs font-semibold text-text-muted"
                            >Late</th
                        >
                        <th
                            class="px-3 py-2 text-center text-xs font-semibold text-text-muted"
                            >Non-compliant</th
                        >
                        <th
                            class="px-3 py-2 text-center text-xs font-semibold text-text-muted"
                            >Rate</th
                        >
                    </tr>
                </thead>
                <tbody class="divide-y divide-gray-50">
                    {#each modalTeachers as t}
                        <tr class="hover:bg-white/30 transition-colors">
                            <td class="px-4 py-2 font-medium text-text-primary"
                                >{t.full_name}</td
                            >
                            <td
                                class="px-3 py-2 text-center text-deped-green font-semibold"
                                >{t.compliant}</td
                            >
                            <td
                                class="px-3 py-2 text-center text-deped-gold-dark font-semibold"
                                >{t.late}</td
                            >
                            <td
                                class="px-3 py-2 text-center text-deped-red font-semibold"
                                >{t.nonCompliant}</td
                            >
                            <td class="px-3 py-2 text-center">
                                <span
                                    class="inline-block px-2 py-0.5 rounded-full text-xs font-bold {getComplianceBgClass(
                                        t.rate,
                                    )} {getComplianceClass(t.rate)}"
                                >
                                    {t.rate}%
                                </span>
                            </td>
                        </tr>
                    {/each}
                </tbody>
            </table>
        </div>
    {/if}
</DrillDownModal>
