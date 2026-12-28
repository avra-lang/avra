// A STACK RUN OUT IS SAID. Every stack ends in pages nothing may touch: the system's below the program's own, the
// scheduler's below each task's. The code that faults there has no stack left to speak on, so what hears it has one of
// its own.
#if defined(__linux__)
#define _GNU_SOURCE
#endif
#include "avra_stack.h"

int (*avra_task_guard_holds)(uintptr_t at) = 0;

#if defined(__wasm32__)
#include "avra_runtime.h"

// A hosted stack is the host's own, with its own limit and its own trap; what a frame keeps in memory is on ours.
void avra_stack_watched(void) {}

extern char __stack_low[];

// Six times the deepest chain of the runtime's frames on the pages there are: an index past a list, told with its place.
#define RUNTIME_FRAMES 16384

char* avra_stack_floor = __stack_low + RUNTIME_FRAMES;

char* avra_stack_floor_of(const void* low) { return (low ? (char*)low : __stack_low) + RUNTIME_FRAMES; }

// A frame of the program's that would lie under the floor ends the run, as a guard page does: said from the floor up, and
// by no guard contained.
__attribute__((noinline, cold, noreturn))
void avra_stack_overflowed(void) {
    const char* words = avra_stack_floor == avra_stack_floor_of(NULL) ? "the program's own stack overflowed" : "a task's stack overflowed";
    __asm__ volatile(".globaltype __stack_pointer, i32\n\tlocal.get %0\n\tglobal.set __stack_pointer" ::"r"(avra_stack_floor));
    avra_guard_chain = NULL;
    avra_trap(words);
    __builtin_unreachable();
}
#else
#include <pthread.h>
#include <signal.h>
#include <string.h>
#include <unistd.h>
#include "avra_platform.h"
#include "avra_runtime.h"

static char g_signal_stack[64 * 1024] __attribute__((aligned(16)));
static struct sigaction g_prior_segv;
static struct sigaction g_prior_bus;

// The lowest address of the program's own stack, 0 where the system does not say; and how far below it an address still
// is its guard: no less than either system leaves unmapped there.
static uintptr_t g_main_low = 0;
#define MAIN_GUARD ((uintptr_t)1 << 20)

static uintptr_t main_low(void) {
#if defined(__APPLE__)
    return (uintptr_t)pthread_get_stackaddr_np(pthread_self()) - pthread_get_stacksize_np(pthread_self());
#elif defined(__linux__)
    pthread_attr_t attr;
    void* low = NULL;
    size_t size = 0;
    if (pthread_getattr_np(pthread_self(), &attr) != 0) return 0;
    pthread_attr_getstack(&attr, &low, &size);
    pthread_attr_destroy(&attr);
    return (uintptr_t)low;
#else
    return 0;
#endif
}

static int in_main_guard(uintptr_t at) { return at < g_main_low && g_main_low - at <= MAIN_GUARD; }

// `words` on stderr, as a signal handler may: no stdio.
static void said(const char* words, size_t length) {
    ssize_t w = write(2, words, length);
    (void)w;
}

// avra_trap's words and its status, for the stack `words` names.
static void ended(const char* words, size_t length) {
    const char* in_case = avra_case_now();
    if (in_case) {
        static const char running[] = "avra: while running ";
        said(running, sizeof running - 1);
        said(in_case, strlen(in_case));
        said("\n", 1);
    }
    said(words, length);
    _exit(2);
}

static void faulted(int sig, siginfo_t* info, void* ctx) {
    (void)ctx;
    static const char task[] = "avra: a task's stack overflowed\n";
    static const char own[] = "avra: the program's own stack overflowed\n";
    uintptr_t at = (uintptr_t)info->si_addr;
    if (avra_task_guard_holds && avra_task_guard_holds(at)) ended(task, sizeof task - 1);
    if (in_main_guard(at)) ended(own, sizeof own - 1);
    // Not ours: the prior disposition takes the fault as it would have.
    sigaction(sig, sig == SIGSEGV ? &g_prior_segv : &g_prior_bus, NULL);
}

void avra_stack_watched(void) {
    static int watched = 0;
    if (watched++) return;
    stack_t alt = { .ss_sp = g_signal_stack, .ss_size = sizeof g_signal_stack, .ss_flags = 0 };
    if (sigaltstack(&alt, NULL) != 0) avra_trap("the signal stack could not be set");
    g_main_low = main_low();
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_sigaction = faulted;
    sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
    sigemptyset(&sa.sa_mask);
    sigaction(SIGSEGV, &sa, &g_prior_segv);
    sigaction(SIGBUS, &sa, &g_prior_bus);
}
#endif
