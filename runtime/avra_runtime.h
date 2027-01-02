// What the runtime's core (avra_runtime.c) lends the runtime's other
// objects. The core includes this too, so a definition that drifts
// from its declaration stops at the C compiler.
#ifndef AVRA_RUNTIME_H
#define AVRA_RUNTIME_H

#include <stddef.h>
#include <stdint.h>
#include <time.h>

void avra_trap(const char* msg) __attribute__((noreturn));
// The runtime's own words: %s %c %d %lld %llx %p %% under a width and
// `-`, into a buffer cut at `cap`, or whole onto stderr.
void avra_fmt(char* out, size_t cap, const char* fmt, ...) __attribute__((format(printf, 3, 4)));
void avra_say(const char* fmt, ...) __attribute__((format(printf, 1, 2)));
// Whoever asked an instrument of a program that carries none is told so (avra_instruments.c).
void avra_instruments_told(void);
// A number as an env flag spells it; base 0 reads its own prefix.
unsigned long long avra_number(const char* s, unsigned base);
void avra_rc_retain(void* p);
void avra_rc_release(void* p);
void* avra_array_sized(int64_t n);
// A frame's end, for each box laid in it.
void avra_frame_left(void* mem);
void* avra_array_reserved(int64_t n);
void* avra_array_reserved_words(int64_t n);
void avra_array_fit(void* arr);
void avra_array_push(void* arr, int64_t v);
// Told when a read found a descriptor drained — a short read or none;
// set by the scheduler when it opens its poller, NULL until then.
extern void (*avra_fd_drained_hook)(int64_t fd);
// WHAT A TASK CARRIES: a few managed values and its id. The running
// task's stand behind one pointer; `main`'s are the core's own, so a
// program that never spawns has them and links no scheduler.
// A program names the first AVRA_SLOT_KEYS; the LANDED slot is the runtime's own: the bytes the
// task's last descriptor read landed, until its take.
enum { AVRA_SLOT_ASKER = 0, AVRA_SLOT_FLOW = 1, AVRA_SLOT_CTX = 2, AVRA_SLOT_HEARD = 3, AVRA_SLOT_KEYS = 4, AVRA_SLOT_LANDED = 4, AVRA_TASK_SLOTS = 5 };
// `clock_asks`: how often the task has read a frozen clock since it
// last waited; `clock_holds`: the holds on the world it stands in;
// `landed`: the token of the task's last read, 0 before its first.
typedef struct { void* slot[AVRA_TASK_SLOTS]; int64_t id; int64_t clock_asks; int64_t clock_holds; int64_t landed; } AvraTaskLocal;
extern AvraTaskLocal avra_main_local __attribute__((visibility("hidden")));
extern AvraTaskLocal* avra_task_local __attribute__((visibility("hidden")));
void avra_slots_ended(AvraTaskLocal* own); // what an ended task carried, let go: the program's own run is one
static inline void avra_slots_let_go(AvraTaskLocal* own) {
    for (int i = 0; i < AVRA_TASK_SLOTS; i++) { avra_rc_release(own->slot[i]); own->slot[i] = 0; }
}
// THE RUNNING TASK'S UNWIND BIT: set where a cancel meets a cancel
// point, and read after every call that may reach one. A switch saves
// it into the task it leaves and loads the next task's.
extern uint8_t avra_unwinding;
// A scope's id carries this bit; a task's never does.
#define AVRA_SCOPE_IDS ((int64_t)1 << 62)

// WHEN THE PROGRAM'S OWN RUN IS CANCELLED — it awaited a task that ended
// cancelled — the scheduler keeps the request here, 1 + who asked and 0
// for none, and the run's end says so. The words, immortal, for the
// asker `by`: a task's id (0 is the run itself) or a scope's.
extern int64_t avra_main_asker;
const char* avra_main_cancelled_words(int64_t by);
// The program's own run ended and answered `code`: the code — or,
// cancelled, one line on stderr and 1. A verdict; 2 is a trap's.
int32_t avra_main_ended(int32_t code);
int32_t avra_main_cancelled(void);
static inline int32_t avra_main_verdict(int32_t code) {
    avra_slots_let_go(&avra_main_local);
    return __builtin_expect(avra_main_asker != 0, 0) ? avra_main_cancelled() : code;
}

// The schedule the case in flight runs under, or -1; a trap says it.
// In path mode, the order it walks, spelled so a trap can replay it.
extern int64_t avra_case_schedule __attribute__((visibility("hidden")));
extern char avra_case_path[128] __attribute__((visibility("hidden")));
// The running task's slot `key`, owned; and `v` kept in it, what it
// held released. A slot past the table is a trap.
void* avra_task_slot(int64_t key);
void avra_task_slot_set(int64_t key, void* v);
void* avra_ctx_read(int64_t key);
void avra_ctx_set(int64_t key, void* cell);
void avra_ctx_set_told(int64_t key, void* cell, int64_t told);
void avra_ctx_back(void);
void* avra_ctx_frame(void);
int64_t avra_ctx_enter(void* frame);
void avra_ctx_frame_pushed(void* box);
void* avra_ctx_reframed(void* box, int64_t at, void* frame);
extern void* avra_ctx_now;
int64_t avra_ctx_entry(int64_t key);
void avra_ctx_heard(int64_t key, int64_t kind, void* cell);
void avra_ctx_listen(void);
void* avra_ctx_listened(void);
int64_t avra_ctx_holds(void* heard);
void avra_ctx_reheard(void* heard);
void* avra_ctx_heard_of(void** slots);
extern void* avra_ctx_heard_now;
// The running task's id; 0 for `main`.
int64_t avra_task_id(void);

void avra_slot_put(void* arr, int64_t i, int64_t v);
void avra_slot_put_owned(void* arr, int64_t i, void* v);
void avra_slot_put_moved(void* arr, int64_t i, void* v);

// A GUARDED RUN: `body` (a closure box answering a bool, called with the box
// at seat 0; the answer is not read) runs under a catch point. Answers 0 when it ran to
// its end, or 1 when a trap on this task ended it, the trap's words being
// `avra_guard_words` (owned text) and the writes the body made standing.
int64_t avra_guard_run(void* body);
// The same over any `code`, handed `on`.
typedef _Bool (*GuardCode)(void*);
int64_t avra_guard_called(GuardCode code, void* on);
int avra_guard_stands(void);
// Whether a trap this task's guard caught is unwinding toward it: a frame it passes cancels the tasks it holds as it
// joins them. Cold: a caller asks only where a guard stands (`avra_guard_chain` not null).
int avra_trap_unwinding(void);
extern struct Guard* avra_guard_chain;
const char* avra_guard_words(void);
// Room for at least `spare` more cells without another grow.
void avra_array_reserve(void* arr, int64_t spare);
void avra_array_push_owned(void* arr, void* v);
int64_t avra_mem_live(void);
// Every mortal byte not held by a `once` cache: what the program still owes.
int64_t avra_mem_owed(void);
// The census's quiet mark opened (1) or closed (0); marks nest.
void avra_census_quiet(int64_t on);

// THE CLOCK, ONE FOR THE PROCESS: every reader asks here. FLOWING it is
// the monotonic clock plus a skew; FROZEN it is one reading. VIRTUAL, it
// is frozen — time moves only when every task waits, and then jumps to
// the earliest timer — except while the world is HELD, when it flows at
// wall rate. Each change keeps the present reading, so it never goes
// back.
typedef struct {
    int64_t skew;       // flowing: what is added to the monotonic clock
    int64_t at;         // frozen: the reading
    int32_t virtual;
    int32_t frozen;     // virtual and not held
    int32_t held;
} AvraClock;
extern AvraClock avra_clock __attribute__((visibility("hidden")));
// What a program reads. A task that reads a frozen clock AVRA_CLOCK_ASKS
// times without waiting between is waiting on a time that cannot come,
// and traps by name; 0 turns that off.
int64_t avra_now_ns(void);
void avra_clock_virtual(int64_t on);
// The scheduler's own read, in line: never counted as a task's waiting.
static inline int64_t avra_clock_read(void) {
    if (__builtin_expect(avra_clock.frozen, 0)) return avra_clock.at;
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec + avra_clock.skew;
}
// The scheduler's, called when the clock becomes virtual or real again.
extern void (*avra_clock_turned_hook)(void);
// The scheduler's, called with the watchdog's words when a task waits on
// a frozen clock without sleeping: inside a case it fails that case and
// never returns; outside one it returns, and the process traps.
extern void (*avra_clock_spun_hook)(const char* words);
// Frozen: the clock set to `at` when that is later, and 1. Flowing: 0.
int64_t avra_clock_jumped(int64_t at);
// THE WORLD IS HELD while something waits on it in real time: the
// poller with a descriptor waiter filed, and every blocking call in C
// (`make clock-holds` finds each). A count, charged to the task that
// takes it; giving back more than was taken traps, and a task that
// waited on the world has waited — its count of clock reads begins
// again.
void avra_clock_hold(int64_t by);
void avra_mem_forked(void);
void avra_once_forked(void);
// The memory pool's slots this process no longer fills, given back.
void avra_mem_settle(void);
void avra_descriptors_forgotten(void);
void avra_pool_forked(void);
// What a forked child calls first, one that goes on with this program or one that runs another (avra_forked.c).
void avra_forked(void);
void avra_forked_anew(void);
// This process admitted, once, as the compile its command word and `where` name: the pool held for
// the peak that compile was measured at, every process it forks counted among it; what it holds in
// bytes, 0 with no pool.
int64_t avra_pool_admitted(const char* where);
// THE LOCKS ANOTHER PROCESS MAY SLEEP ON are taken and let go of by this pair alone. While this process holds one it never
// waits for the pool, so none that holds memory sleeps on one that waits for it. Taken is 0, 1 where another open file holds it,
// or -errno; `again` where the asker holds it by `fd` already, which counts once. Only who took a lock ends it: a forked child
// ends none of its parent's.
int avra_lock_taken(int fd, int how, int again);
void avra_lock_ended(int fd);
int avra_locks_held(void);
// A group of `n` cores about to be forked, counted toward this process's peak.
void avra_pool_cores(int64_t n);
// THE MACHINE'S MEMORY POOL as the runtime asks it: the pool's member installs its table when a
// build links it (`avra_pool_linked` names it), and a process with none answers to its own
// ceiling alone.
typedef struct {
    int64_t (*allowed)(int64_t in_use);
    int64_t (*let_go)(int64_t in_use);
    int64_t (*spare_at)(void);
    int64_t (*held)(void);
    int64_t (*free_bytes)(void);
    void (*forked)(void);
    int64_t (*admitted)(const char* where);
    void (*cores)(int64_t n);
    void (*locks)(void);
    // The words of a refusal `allowed` answered (a negative code), one format over the MB in use.
    const char* (*refused)(int64_t code);
} AvraPool;
void avra_pool_install(const AvraPool* pool);
// THE POOL'S SIZE: the bytes a slot covers, the most slots a pool holds, and how many this machine's
// pool holds (runtime/avra_pool_size.c) — 0 when the pool is turned off.
enum { AVRA_POOL_SLOT_BYTES = 256 << 20, AVRA_POOL_MOST_SLOTS = 1024 };
int64_t avra_pool_slots_sized(void);
// The machine's available memory in MB (runtime/avra_pool_size.c); -1 where the machine says nothing of it.
int64_t avra_memory_available_mb(void);
// What tasks abandoned while holding the world held, let go: only that
// share, never the holds a live task stands in.
void avra_clock_holds_let_go(int64_t n);
// Every hold given up at once, for a run whose holders are gone: how many.
int64_t avra_clock_holds_dropped(void);
// A RUN INSIDE ANOTHER PROGRAM: it begins on its host's clock with no
// hold, and whatever it does to the clock — turns it virtual, jumps it,
// holds it — ends with it: its end puts the outer clock back exactly as
// it was.
void avra_clock_run_begins(void);
void avra_clock_run_ends(void);
// How many runs' clocks stand open.
int64_t avra_clock_run_depth(void);
int64_t avra_clock_jumps(void);
// The suite case in flight, else NULL — what a trap names first.
void avra_case_begin(const char* label);
const char* avra_case_now(void);

#endif
