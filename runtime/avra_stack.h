#ifndef AVRA_STACK_H
#define AVRA_STACK_H

#include <stdint.h>

// THE END OF A STACK, TOLD: a fault in a guard ends the process with the words for the stack it bounds, and any other
// fault is whoever's it was before.

// Faults heard from here on, on a stack of their own; once for the process, asked of the thread `main` runs on.
void avra_stack_watched(void);

// Whether `at` stands in the guard of the task now running: the scheduler's to tell, NULL where none is linked.
extern int (*avra_task_guard_holds)(uintptr_t at);

#endif
