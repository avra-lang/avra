/* How idle the machine is: the hundredths of its cores' time nothing used over the next `ms` milliseconds, -1 where the
   system does not tell. */
#include <stdint.h>
#include <unistd.h>

#ifdef __APPLE__
#include <mach/mach.h>

static int ticks(uint64_t* idle, uint64_t* all) {
    host_cpu_load_info_data_t now;
    mach_msg_type_number_t n = HOST_CPU_LOAD_INFO_COUNT;
    if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&now, &n) != KERN_SUCCESS) return 0;
    *idle = now.cpu_ticks[CPU_STATE_IDLE];
    *all = 0;
    for (int i = 0; i < CPU_STATE_MAX; i++) *all += now.cpu_ticks[i];
    return 1;
}
#else
static int ticks(uint64_t* idle, uint64_t* all) {
    (void)idle;
    (void)all;
    return 0;
}
#endif

int64_t wisp_idle_hundredths(int64_t ms) {
    uint64_t idle, all, idle_then, all_then;
    if (!ticks(&idle_then, &all_then)) return -1;
    usleep((useconds_t)ms * 1000);
    if (!ticks(&idle, &all) || all <= all_then) return -1;
    return (int64_t)((idle - idle_then) * 100 / (all - all_then));
}
