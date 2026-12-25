// THE LEAVE HOOKS: a core is a copy of its parent, and the handlers its parent armed to run as it ends — a store's
// scratch removed, a terminal restored, a report printed — are the parent's, so a core never runs them. What a core
// settles of its own as it leaves (a store's segment sealed) is registered here, run by `avra_cores_leave` alone.
#include "avra_cores.h"
#define LEAVE_HOOKS 16
static void (*g_leave_hooks[LEAVE_HOOKS])(void);
static int g_leave_hook_count = 0;

void avra_cores_leave_hook(void (*leave)(void)) {
    for (int i = 0; i < g_leave_hook_count; i++) if (g_leave_hooks[i] == leave) return;
    if (g_leave_hook_count < LEAVE_HOOKS) g_leave_hooks[g_leave_hook_count++] = leave;
}

void avra_leave_hooks_run(void) { for (int i = 0; i < g_leave_hook_count; i++) g_leave_hooks[i](); }
