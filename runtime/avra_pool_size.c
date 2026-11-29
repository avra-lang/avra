// THE MEMORY POOL'S SIZE, apart from the pool: how many slots the machine's pool holds is one rule,
// read by the pool that hands them out (runtime/avra_pool.c) and by a program that sizes a loop of
// child processes to it and links no pool of its own.
#include <stdint.h>
#include <stdlib.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <sys/sysctl.h>
#endif
#include "avra_settings.h"
#include "avra_runtime.h"

// The share of the machine's memory the pool hands out; the rest is the system's, and every
// process's free allowance.
enum { POOL_PERCENT = 60 };

static int64_t machine_bytes(void) {
#if defined(__wasm32__)
    return 0;
#elif defined(__APPLE__)
    int64_t bytes = 0;
    size_t size = sizeof bytes;
    return sysctlbyname("hw.memsize", &bytes, &size, NULL, 0) == 0 ? bytes : 0;
#else
    long pages = sysconf(_SC_PHYS_PAGES), page = sysconf(_SC_PAGESIZE);
    return pages > 0 && page > 0 ? (int64_t)pages * page : 0;
#endif
}

// AVRA_MEM_POOL_MB over the slot size when it is set, else the pool's share of the machine, between
// one slot and the most a pool holds; 0 when the pool is turned off or sized to nothing.
int64_t avra_pool_slots_sized(void) {
    const char* sized = getenv(AVRA_SET_MEM_POOL_MB);
    int64_t bytes = sized && *sized ? (int64_t)atoll(sized) << 20 : machine_bytes() / 100 * POOL_PERCENT;
    if (bytes <= 0) return 0;
    int64_t slots = bytes / AVRA_POOL_SLOT_BYTES;
    return slots < 1 ? 1 : slots > AVRA_POOL_MOST_SLOTS ? AVRA_POOL_MOST_SLOTS : slots;
}
