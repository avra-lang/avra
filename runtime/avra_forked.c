// WHAT A FORKED CHILD PUTS RIGHT, ONE LIST FOR EVERY KIND OF CHILD: what the process it was copied from holds, counts
// and watches is that process's, and the child begins with its own.
#include "avra_fiber.h"
#include "avra_instructions.h"
#include "avra_runtime.h"

// A child that goes on with the program it was copied from. A child that closes descriptors closes them first: the
// scheduler opens its own here, and a close after it would free numbers the tick still reads.
void avra_forked(void) {
    avra_instructions_forked();
    avra_pool_forked();
    avra_mem_forked();
    avra_descriptors_forgotten();
    avra_fiber_forked();
}

// A child that runs a program of its own, which begins with no `once` answered and no context set.
void avra_forked_anew(void) {
    avra_forked();
    avra_once_forked();
    while (avra_ctx_now) avra_ctx_back();
}
