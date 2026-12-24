// The instructions a process ran, and those of the children it waited for: what a run costs, told the same on a busy
// machine as on an idle one.
#ifndef AVRA_INSTRUCTIONS_H
#define AVRA_INSTRUCTIONS_H

#include <stdint.h>
#include <sys/types.h>

// `waitpid`, asked again where a signal broke it off, the child's instructions counted before it is gone.
pid_t avra_reaped(pid_t pid, int* status, int options);

// Those of this process and of each child `avra_reaped` took, by now; -1 where the system does not count them.
int64_t avra_instructions_run(void);

// Those of the children alone; what a core's own children ran, counted with this process's; and, in a process just
// forked, none yet.
int64_t avra_instructions_of_children(void);
void avra_instructions_joined(int64_t children);
void avra_instructions_forked(void);

#endif
