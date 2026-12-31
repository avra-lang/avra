// Guarded runs: a trap below one ends the run and not the process. Included by
// avra_runtime.c, where the box header, `str_owned` and `avra_trap` stand.
#ifndef AVRA_GUARD_H
#define AVRA_GUARD_H

// A CATCH POINT PER OPEN RUN, kept by the task that opened it: a trap
// jumps only to a point its own task opened, since a jump across stacks is
// undefined. Points on one chain, innermost first; a run closes its own
// wherever it stands, so tasks that interleave never close each other's.
typedef struct Guard {
    jmp_buf at;
    int64_t task;
    struct Guard* up;
    // a trap this run caught is unwinding toward it: a trap raised by a
    // deferred call meanwhile has no frame left to be caught by
    int unwinding;
    // whether a box's end trapped under this run, which is told of it when it is done
    int owed;
    // the words of the trap this run caught, or of the one it owes: kept here and in no box, since every program that can trap
    // carries what keeps them
    char words[512];
#ifndef __wasm__
    // the unwind in flight, owned by the run that started it
    struct _Unwind_Exception exc;
#endif
} Guard;

// The open runs, innermost first: read where a cold path asks whether any stands, so a hot one tests one pointer.
struct Guard* avra_guard_chain = NULL;
static char g_guard_text[512];

static void guard_close(Guard* g) {
    for (Guard** at = &avra_guard_chain; *at; at = &(*at)->up) {
        if (*at != g) continue;
        *at = g->up;
        return;
    }
}

#ifndef __wasm__
// THE UNWIND'S STOP: called for each frame the forced unwind reaches, before
// that frame's cleanups run. Frames below the guard's own run theirs and the
// walk goes on; the guard's frame ends it, by a jump to the run's catch point.
static _Unwind_Reason_Code guard_stop(int version, _Unwind_Action actions, _Unwind_Exception_Class cls,
                                      struct _Unwind_Exception* exc, struct _Unwind_Context* ctx, void* arg) {
    (void)version; (void)cls; (void)exc;
    Guard* g = (Guard*)arg;
    if ((actions & _UA_END_OF_STACK) || (uintptr_t)_Unwind_GetCFA(ctx) > (uintptr_t)g) longjmp(g->at, 1);
    return _URC_NO_REASON;
}
#endif

// A trap: the innermost run this task opened takes it, with the words. The
// frames between the trap and the run make their cleanups first (a native
// walk over the unwind tables); where the walk finds no way, the jump is
// direct. A trap raised by a cleanup while its run is unwinding is nobody's to
// catch: it answers the words the process dies with.
static const char* guard_caught(const char* msg) {
    int64_t me = avra_task_id();
    for (Guard* g = avra_guard_chain; g; g = g->up) {
        if (g->task != me) continue;
        if (g->unwinding) {
            static char fatal[600];
            snprintf(fatal, sizeof fatal, "a deferred call trapped while a trap was unwinding: %s", msg);
            return fatal;
        }
        g->unwinding = 1;
        // Kept by the run: a cleanup on the way may wait, and another task trap meanwhile.
        snprintf(g->words, sizeof g->words, "%s", msg);
#ifndef __wasm__
        memset(&g->exc, 0, sizeof g->exc);
        g->exc.exception_class = 0x4156524100000000ULL;
        (void)_Unwind_ForcedUnwind(&g->exc, guard_stop, g);
#endif
        longjmp(g->at, 1);
    }
    return msg;
}

// Whether the running task stands under a run it opened.
__attribute__((noinline, cold))
int avra_guard_stands(void) {
    int64_t me = avra_task_id();
    for (Guard* g = avra_guard_chain; g; g = g->up) {
        if (g->task == me) return 1;
    }
    return 0;
}

__attribute__((noinline, cold))
int avra_trap_unwinding(void) {
    int64_t me = avra_task_id();
    for (Guard* g = avra_guard_chain; g; g = g->up) {
        if (g->task == me) return g->unwinding;
    }
    return 0;
}

static void ctx_restored(void* frame);

#ifdef __wasm__
// A PAGE'S CATCH POINT STANDS APART. What carries a waiting task's frames off a page's stack and back takes no `try` in
// them, so the `try` has a fn to itself, left out of that by its name (packages/std-link/src/module.av): it keeps nothing
// of its own over a wait, and is entered anew when the frames come back. It is called through a pointer, so the frames
// above it are still known to wait.
static int64_t avra_guard_apart(GuardCode code, void* on, Guard* g) {
    if (setjmp(g->at) != 0) return 1;
    (void)code(on); // LICENSED calls.no_unwind: a trap the body raises is caught here
    return 0;
}

static int64_t (*volatile guard_apart)(GuardCode, void*, Guard*) = avra_guard_apart;
#endif

// The words `g` owes, kept where `avra_guard_words` reads them.
static int64_t guard_told(Guard* g) {
    snprintf(g_guard_text, sizeof g_guard_text, "%s", g->words);
    return 1;
}

// `code` run on `on`: whether it trapped, its words kept.
int64_t avra_guard_called(GuardCode code, void* on) {
    Guard g;
    g.unwinding = 0;
    g.owed = 0;
    g.task = avra_task_id();
    g.up = avra_guard_chain;
    avra_guard_chain = &g;
    // The frame the guard is entered under, put back where it catches: a
    // trap leaves no block's end to hand it back.
    void* frame = avra_task_local->slot[AVRA_SLOT_CTX];
    avra_rc_retain(frame);
#ifdef __wasm__
    // entered anew, it leaves the stack where the task before this one stood
    void* mine = shadow_get();
    int64_t caught = guard_apart(code, on, &g);
    shadow_set(mine);
    if (caught) {
#else
    if (setjmp(g.at) != 0) {
#endif
        guard_close(&g);
        ctx_restored(frame);
        avra_rc_release(frame);
        return guard_told(&g);
    }
#ifndef __wasm__
    (void)code(on); // LICENSED calls.no_unwind: a trap the body raises is caught here
#endif
    guard_close(&g);
    avra_rc_release(frame);
    return g.owed ? guard_told(&g) : 0;
}

int64_t avra_guard_run(void* body) { return avra_guard_called((GuardCode)(uintptr_t)((AvraArray*)body)->data[0], body); }

// A box's end: its unit run over it, a box of cells from here on, then the box let go. A trap the unit raises stops
// nothing under way: the innermost run this task opened owes it once done, and with none the process dies.
static void box_ended(void* p) {
    Header* h = hdr(p);
    avra_set_kind(h, KIND_CELLS);
    h->rc = 1;
    AvraArray a = avra_cells_of(p);
    GuardCode code = (GuardCode)(uintptr_t)a.data[a.len - 1];
    if (avra_guard_chain == NULL) {
        (void)code(p); // LICENSED calls.no_unwind: a trap with no run open ends the process
    } else if (avra_guard_called(code, p)) {
        Guard* g = avra_guard_chain;
        while (g && g->task != avra_task_id()) g = g->up;
        if (g == NULL || g->unwinding) avra_trap(g_guard_text);
        if (!g->owed) {
            g->owed = 1;
            snprintf(g->words, sizeof g->words, "%s", g_guard_text);
        }
    }
    avra_rc_release(p);
}

// The box `p`, its last cell a unit's address, marked to end by it.
void avra_box_ends(void* p) {
    avra_box_hook_ended = box_ended;
    avra_set_kind(hdr(p), KIND_ENDS);
}

const char* avra_guard_words(void) { return str_owned(g_guard_text, strlen(g_guard_text)); }

#endif
