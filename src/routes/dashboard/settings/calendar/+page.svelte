<script lang="ts">
    import { supabase } from "$lib/utils/supabase";
    import { profile } from "$lib/utils/auth";
    import { onMount } from "svelte";
    import { fly, fade } from "svelte/transition";
    import StatusBadge from "$lib/components/StatusBadge.svelte";
    import { addToast } from "$lib/stores/toast";

    let loading = $state(true);
    let deadlines = $state<any[]>([]);
    let editingId = $state<string | null>(null);

    // Form state
    let form = $state({
        school_year: "2023-2024",
        quarter: 1,
        week_number: 1,
        deadline_date: "",
        description: "",
    });

    onMount(async () => {
        await fetchDeadlines();
        loading = false;
    });

    async function fetchDeadlines() {
        if (!$profile?.district_id) return;

        const { data, error } = await supabase
            .from("academic_calendar")
            .select("*")
            .eq("district_id", $profile.district_id)
            .order("school_year", { ascending: false })
            .order("week_number", { ascending: true });

        if (error) {
            console.error("Error fetching deadlines:", error);
            addToast("error", "Failed to load deadlines");
        } else {
            deadlines = data || [];
        }
    }

    async function handleSubmit() {
        if (!$profile?.district_id) return;

        const payload = {
            ...form,
            district_id: $profile.district_id,
            deadline_date: new Date(form.deadline_date).toISOString(),
        };

        let result;
        if (editingId) {
            result = await supabase
                .from("academic_calendar")
                .update(payload)
                .eq("id", editingId);
        } else {
            result = await supabase.from("academic_calendar").insert([payload]);
        }

        if (result.error) {
            console.error("Error saving deadline:", result.error);
            addToast("error", "Error saving deadline: " + result.error.message);
        } else {
            addToast(
                "success",
                editingId ? "Deadline updated" : "Deadline added",
            );
            resetForm();
            await fetchDeadlines();
        }
    }

    async function deleteDeadline(id: string) {
        if (!confirm("Are you sure you want to delete this deadline?")) return;

        const { error } = await supabase
            .from("academic_calendar")
            .delete()
            .eq("id", id);

        if (error) {
            addToast("error", "Error deleting: " + error.message);
        } else {
            addToast("success", "Deadline removed");
            await fetchDeadlines();
        }
    }

    function resetForm() {
        editingId = null;
        form = {
            school_year: "2023-2024",
            quarter: 1,
            week_number: 1,
            deadline_date: "",
            description: "",
        };
    }

    function editDeadline(d: any) {
        editingId = d.id;
        form = {
            school_year: d.school_year,
            quarter: d.quarter,
            week_number: d.week_number,
            deadline_date: d.deadline_date.split("T")[0],
            description: d.description || "",
        };
        window.scrollTo({ top: 0, behavior: "smooth" });
    }

    function formatDate(dateStr: string) {
        return new Date(dateStr).toLocaleDateString("en-PH", {
            weekday: "long",
            year: "numeric",
            month: "long",
            day: "numeric",
        });
    }
</script>

<svelte:head>
    <title>Calendar Management — Smart E-VISION</title>
</svelte:head>

<div in:fade={{ duration: 400 }}>
    <div class="mb-8 overflow-hidden">
        <h1 class="text-2xl font-bold text-text-primary">
            📅 District Calendar Settings
        </h1>
        <p class="text-base text-text-secondary mt-1">
            Manage submission deadlines for all teachers in your district.
        </p>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8 items-start">
        <!-- Form Section -->
        <div class="lg:col-span-1 glass-card-static p-6 sticky top-8">
            <h3 class="text-lg font-bold text-text-primary mb-4">
                {editingId ? "Edit Deadline" : "Add New Deadline"}
            </h3>

            <form
                onsubmit={(e) => {
                    e.preventDefault();
                    handleSubmit();
                }}
                class="space-y-4"
            >
                <div>
                    <label
                        for="sy"
                        class="block text-sm font-semibold text-text-secondary mb-1"
                        >School Year</label
                    >
                    <input
                        id="sy"
                        type="text"
                        bind:value={form.school_year}
                        placeholder="e.g. 2023-2024"
                        class="w-full px-4 py-2 bg-white/50 border border-white/30 rounded-xl focus:ring-2 focus:ring-deped-blue/30 outline-none transition-all"
                        required
                    />
                </div>

                <div class="grid grid-cols-2 gap-4">
                    <div>
                        <label
                            for="q"
                            class="block text-sm font-semibold text-text-secondary mb-1"
                            >Quarter</label
                        >
                        <select
                            id="q"
                            bind:value={form.quarter}
                            class="w-full px-4 py-2 bg-white/50 border border-white/30 rounded-xl focus:ring-2 focus:ring-deped-blue/30 outline-none transition-all"
                        >
                            <option value={1}>Q1</option>
                            <option value={2}>Q2</option>
                            <option value={3}>Q3</option>
                            <option value={4}>Q4</option>
                        </select>
                    </div>
                    <div>
                        <label
                            for="wn"
                            class="block text-sm font-semibold text-text-secondary mb-1"
                            >Week No.</label
                        >
                        <input
                            id="wn"
                            type="number"
                            bind:value={form.week_number}
                            min="1"
                            max="52"
                            class="w-full px-4 py-2 bg-white/50 border border-white/30 rounded-xl focus:ring-2 focus:ring-deped-blue/30 outline-none transition-all"
                            required
                        />
                    </div>
                </div>

                <div>
                    <label
                        for="date"
                        class="block text-sm font-semibold text-text-secondary mb-1"
                        >Deadline Date</label
                    >
                    <input
                        id="date"
                        type="date"
                        bind:value={form.deadline_date}
                        class="w-full px-4 py-2 bg-white/50 border border-white/30 rounded-xl focus:ring-2 focus:ring-deped-blue/30 outline-none transition-all"
                        required
                    />
                    <p
                        class="text-[10px] text-text-muted mt-1 italic italic-style-italic font-italic"
                    >
                        Tip: Standard deadline is usually Monday.
                    </p>
                </div>

                <div>
                    <label
                        for="desc"
                        class="block text-sm font-semibold text-text-secondary mb-1"
                        >Description (Optional)</label
                    >
                    <textarea
                        id="desc"
                        bind:value={form.description}
                        rows="2"
                        placeholder="e.g. Week 1 DLC/DLL Submission"
                        class="w-full px-4 py-2 bg-white/50 border border-white/30 rounded-xl focus:ring-2 focus:ring-deped-blue/30 outline-none transition-all resize-none"
                    ></textarea>
                </div>

                <div class="flex gap-2 pt-2">
                    <button
                        type="submit"
                        class="flex-1 py-3 px-4 bg-deped-blue text-white rounded-xl font-bold shadow-md hover:bg-deped-blue-dark active:scale-[0.98] transition-all"
                    >
                        {editingId ? "Update Deadline" : "Save Deadline"}
                    </button>
                    {#if editingId}
                        <button
                            type="button"
                            onclick={resetForm}
                            class="px-4 py-3 bg-gray-100 text-text-secondary rounded-xl font-bold hover:bg-gray-200 transition-all font-bold-style-bold"
                        >
                            Cancel
                        </button>
                    {/if}
                </div>
            </form>
        </div>

        <!-- List Section -->
        <div class="lg:col-span-2 space-y-4">
            {#if loading}
                <div
                    class="glass-card-static p-10 flex justify-center items-center"
                >
                    <div class="animate-spin text-2xl">⏳</div>
                </div>
            {:else if deadlines.length === 0}
                <div class="glass-card-static p-12 text-center">
                    <div class="text-4xl mb-4">📅</div>
                    <h4 class="text-lg font-bold text-text-primary">
                        No deadlines set yet
                    </h4>
                    <p class="text-text-muted">
                        Fill out the form to start setting up your district's
                        academic calendar.
                    </p>
                </div>
            {:else}
                {#each deadlines as d, i}
                    <div
                        class="glass-card-static p-5 flex items-center justify-between group"
                        in:fly={{ y: 20, duration: 400, delay: i * 50 }}
                    >
                        <div class="flex items-center gap-5">
                            <div
                                class="w-12 h-12 rounded-xl bg-gradient-to-br from-deped-blue/10 to-deped-blue/5 flex flex-col items-center justify-center border border-deped-blue/20"
                            >
                                <span
                                    class="text-[10px] font-bold text-deped-blue uppercase"
                                    >Week</span
                                >
                                <span
                                    class="text-lg font-bold text-deped-blue leading-tight"
                                    >{d.week_number}</span
                                >
                            </div>
                            <div>
                                <h4 class="font-bold text-text-primary">
                                    SY {d.school_year} — Quarter {d.quarter}
                                </h4>
                                <p class="text-sm text-text-secondary mt-0.5">
                                    Deadline: <span
                                        class="font-medium text-deped-blue"
                                        >{formatDate(d.deadline_date)}</span
                                    >
                                </p>
                                {#if d.description}
                                    <p
                                        class="text-xs text-text-muted mt-1 italic italic-style-italic font-italic"
                                    >
                                        "{d.description}"
                                    </p>
                                {/if}
                            </div>
                        </div>
                        <div class="flex gap-2">
                            <button
                                onclick={() => editDeadline(d)}
                                class="p-2.5 rounded-lg bg-blue-50 text-blue-600 hover:bg-blue-100 transition-colors"
                                title="Edit"
                            >
                                ✏️
                            </button>
                            <button
                                onclick={() => deleteDeadline(d.id)}
                                class="p-2.5 rounded-lg bg-red-50 text-red-600 hover:bg-red-100 transition-colors"
                                title="Delete"
                            >
                                🗑️
                            </button>
                        </div>
                    </div>
                {/each}
            {/if}
        </div>
    </div>
</div>
