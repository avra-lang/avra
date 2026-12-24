// THE MACHINE'S MEMORY, apart from the pool: how many slots the machine's pool holds is one rule,
// read by the pool that hands them out (runtime/avra_pool.c) and by a program that sizes a loop of
// child processes to it and links no pool of its own. What the machine has AVAILABLE is one rule
// too, read by a program sizing how many processes it runs and by tools/watch.sh's floors (this
// file built alone with AVRA_MEMORY_MAIN): the free, inactive and speculative pages — what the
// system hands out without taking it from anyone; a compressed page is in use. On Linux,
// MemAvailable.
#include <stdint.h>
#include <stdlib.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <mach/mach.h>
#include <sys/sysctl.h>
#endif
#if defined(__linux__) || defined(AVRA_MEMORY_MAIN)
#include <stdio.h>
#include <string.h>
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

// MB of `pages` pages of `page` bytes each.
static int64_t mb_of(uint64_t pages, uint64_t page) { return (int64_t)(pages * page / 1048576u); }

// What is available, in MB: the free, inactive and speculative pages, each of `page` bytes.
static int64_t available_of(uint64_t page, uint64_t free, uint64_t inactive, uint64_t speculative) {
    return mb_of(free + inactive + speculative, page);
}

#if defined(__APPLE__)
// The machine's page counts: false where the kernel answers nothing. `free` is the free pages that
// are not speculative, as vm_stat says them.
static int vm_counts(uint64_t* page, uint64_t* free, uint64_t* inactive, uint64_t* speculative, uint64_t* compressed) {
    mach_port_t host = mach_host_self();
    vm_size_t size = 0;
    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    int ok = host_page_size(host, &size) == KERN_SUCCESS &&
             host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&vm, &count) == KERN_SUCCESS;
    mach_port_deallocate(mach_task_self(), host);
    if (!ok) return 0;
    *page = size;
    *free = vm.free_count - vm.speculative_count;
    *inactive = vm.inactive_count;
    *speculative = vm.speculative_count;
    *compressed = vm.compressor_page_count;
    return 1;
}
#endif

#if defined(__linux__)
// /proc/meminfo's line `key`, in kB; -1 where it says nothing of it.
static int64_t meminfo_kb(const char* key) {
    FILE* f = fopen("/proc/meminfo", "r");
    if (!f) return -1;
    char line[256];
    int64_t kb = -1;
    size_t n = strlen(key);
    while (fgets(line, sizeof line, f)) {
        if (strncmp(line, key, n) == 0 && line[n] == ':') {
            kb = strtoll(line + n + 1, NULL, 10);
            break;
        }
    }
    fclose(f);
    return kb;
}
#endif

// The machine's available memory in MB; -1 where the machine says nothing of it.
int64_t avra_memory_available_mb(void) {
#if defined(__APPLE__)
    uint64_t page, free, inactive, speculative, compressed;
    if (!vm_counts(&page, &free, &inactive, &speculative, &compressed)) return -1;
    return available_of(page, free, inactive, speculative);
#elif defined(__linux__)
    int64_t kb = meminfo_kb("MemAvailable");
    return kb < 0 ? -1 : kb / 1024;
#else
    return -1;
#endif
}

#if defined(AVRA_MEMORY_MAIN)
// `<available MB> <compressor MB>` of the machine; or, handed `<page> <free> <inactive> <speculative>`,
// the MB those counts make available.
int main(int argc, char** argv) {
    if (argc == 5) {
        printf("%lld\n", (long long)available_of(strtoull(argv[1], NULL, 10), strtoull(argv[2], NULL, 10),
                                                 strtoull(argv[3], NULL, 10), strtoull(argv[4], NULL, 10)));
        return 0;
    }
    int64_t compressed_mb = 0;
#if defined(__APPLE__)
    uint64_t page, free, inactive, speculative, compressed;
    if (vm_counts(&page, &free, &inactive, &speculative, &compressed)) compressed_mb = mb_of(compressed, page);
#endif
    int64_t available = avra_memory_available_mb();
    if (available < 0) return 1;
    printf("%lld %lld\n", (long long)available, (long long)compressed_mb);
    return 0;
}
#endif
