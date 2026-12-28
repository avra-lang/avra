#ifndef AVRA_STACK_H
#define AVRA_STACK_H

#include <stdint.h>

// THE END OF A STACK, TOLD: a fault in a guard ends the process with the words for the stack it bounds, and any other
// fault is whoever's it was before.

// Faults heard from here on, on a stack of their own; once for the process, asked of the thread `main` runs on.
void avra_stack_watched(void);

// Whether `at` stands in the guard of the task now running: the scheduler's to tell, NULL where none is linked.
extern int (*avra_task_guard_holds)(uintptr_t at);

#if defined(__wasm__)
// Where the C frames of the task now running stand in linear memory, read and put back.
static inline void* shadow_get(void) {
    void* p;
    __asm__ volatile("global.get __stack_pointer\n\tlocal.set %0" : "=r"(p));
    return p;
}

static inline void shadow_set(void* p) { __asm__ volatile("local.get %0\n\tglobal.set __stack_pointer" ::"r"(p)); }

// NO PAGE GUARDS A STACK IN A MODULE'S MEMORY, so each fn of the program's holds the frame it takes there to this floor
// before it writes a word (@std/native's floors.av). It is the running stack's: whoever hands the thread over sets it.
extern char* avra_stack_floor;

// The floor of the stack whose lowest address is `low`, the program's own where that is NULL: what is under it is left to
// the runtime's own frames.
char* avra_stack_floor_of(const void* low);
#endif

#endif
