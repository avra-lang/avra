// RUN HOOKS: a package that keeps process-global state a run can leave behind (a database driver's connections) registers
// a begin/end pair, so what a run opened dies with it: begun in the order they were registered, ended in the other.
#include "avra_fiber.h"
#define RUN_HOOKS 16
static struct { void (*begins)(void); void (*ends)(void); } g_run_hooks[RUN_HOOKS];
static int g_run_hook_count = 0;

void avra_run_hook(void (*begins)(void), void (*ends)(void)) {
    if (g_run_hook_count < RUN_HOOKS) { g_run_hooks[g_run_hook_count].begins = begins; g_run_hooks[g_run_hook_count++].ends = ends; }
}

void avra_run_hooks_begin(void) { for (int i = 0; i < g_run_hook_count; i++) g_run_hooks[i].begins(); }
void avra_run_hooks_end(void) { for (int i = g_run_hook_count - 1; i >= 0; i--) g_run_hooks[i].ends(); }
