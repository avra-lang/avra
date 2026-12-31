// The seeded order: a schedule drawn from a number, and one run's kept whole
// while another stands inside it. Included by avra_fiber.c, where the switch,
// its clock and its poller stand.
#ifndef AVRA_ORDER_H
#define AVRA_ORDER_H

void avra_sched_seed(int64_t schedule) {
    g_seeded = 1;
    g_schedule = schedule;
    g_seed_state = (uint64_t)schedule;
    g_choices = 0;
    g_path_last_len = 0;
    // NO SOURCE, AND THE TICK IS HELD: every checked back-edge takes
    // its cold side, where the turn is drawn from the schedule.
    __atomic_store_n(&avra_tick, 1, __ATOMIC_RELAXED);
    __atomic_store_n(&avra_tick_wanted, 0, __ATOMIC_RELAXED);
    g_timer_until = 0;
    poll_counted();
}

// The first unseeded switch after it finds the poller's count spent and
// sets it again. IN PATH MODE the walk moves to the next order here, so
// a caller reads exhaustion before it asks for another.
int64_t avra_sched_settle(void) {
    g_seeded = 0;
    __atomic_store_n(&avra_tick, 0, __ATOMIC_RELAXED);
    if (g_path_mode == PATH_ENUM) path_step();
    return g_choices;
}

// A run inside a run keeps the outer schedule whole, to put it back.
typedef struct { int seeded; int64_t schedule; uint64_t state; int64_t choices; uint8_t tick; } Schedule;
static Schedule* g_outer_schedules = NULL;
static size_t g_runs = 0;
static int run_deadlocked(void) { return g_vnext_asking && g_runs > 0; }
static size_t g_runs_cap = 0;

void avra_sched_run_begins(void) {
    if (g_runs == g_runs_cap) {
        g_runs_cap = g_runs_cap ? g_runs_cap * 2 : 8;
        g_outer_schedules = realloc(g_outer_schedules, g_runs_cap * sizeof(Schedule));
        if (!g_outer_schedules) avra_trap("the scheduler ran out of memory for a run's schedule");
    }
    g_outer_schedules[g_runs++] = (Schedule){ g_seeded, g_schedule, g_seed_state, g_choices, avra_tick };
    g_seeded = 0;
    __atomic_store_n(&avra_tick, 0, __ATOMIC_RELAXED);
    avra_clock_run_begins();
    avra_run_hooks_begin();
}

void avra_sched_run_ends(void) {
    if (g_runs == 0) avra_trap("defect: a run's schedule ended that never began");
    avra_run_hooks_end();
    Schedule outer = g_outer_schedules[--g_runs];
    g_seeded = outer.seeded;
    g_schedule = outer.schedule;
    g_seed_state = outer.state;
    g_choices = outer.choices;
    __atomic_store_n(&avra_tick, outer.tick, __ATOMIC_RELAXED);
    // THE RUN'S SOURCE STANDS DOWN: an evaluated run's tasks are gone,
    // and the host's own stand again exactly as they stood.
    if (!pinned()) avra_tick_stood_down();
    // THE SCHEDULE IS PUT BACK BEFORE THE CLOCK: ending the clock's run
    // asks the switch whether it is pinned, which reads the schedule —
    // the outer one, or the next switches run on the inner run's pin.
    avra_clock_run_ends();
}

// THE TRIPWIRE: a run evaluated inside its host shares the host's one
// scheduler — its timer heap, its poller. Its first task row asks here:
// a host timer or descriptor waiter filed beside a run that will wait
// would be fired by the run's clock, or would hide the run's deadlock.
void avra_sched_guest_waits(void) {
    if (g_runs == 0 || (g_timers_len == 0 && g_parked_fds == 0)) return;
    char words[200];
    avra_fmt(words, sizeof words, "a program waits inside a host that is itself waiting (%lld timer(s), %lld descriptor waiter(s) filed) — the two share one scheduler, so its clock would fire the host's timers", (long long)g_timers_len, (long long)g_parked_fds);
    avra_trap(words);
}

#endif
