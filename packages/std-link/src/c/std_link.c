/* A FILE OR DIRECTORY HELD BY ONE PROCESS. Answers are descriptors, or -errno. No box is minted here. */
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <sys/file.h>
#include <unistd.h>

/* The file or directory at `path` held by this process alone, waited for where `waits`: what lets it go, or -errno. */
int64_t avra_link_locked(const char* path, int64_t waits) {
    int fd = open(path, O_RDONLY | O_CLOEXEC), r;
    if (fd < 0) return -(int64_t)errno;
    do r = flock(fd, waits ? LOCK_EX : LOCK_EX | LOCK_NB); while (r != 0 && errno == EINTR);
    if (r == 0) return fd;
    int why = errno;
    close(fd);
    return -(int64_t)why;
}

int64_t avra_link_unlocked(int64_t fd) { return close((int)fd); }

/* THE LINKER IN THIS PROCESS: lld, loaded beside the LLVM the compiler loads, so a link that takes a few objects spends
   no time starting a program. `words` is a file of one word a line, run as lld's Mach-O or ELF driver; what it says goes
   to the file `said`. 0 linked, 1 refused, 2 no lld stands here. */
#include <dlfcn.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { const char* const* data; size_t length; } LldWords;
typedef bool (*LldDriver)(LldWords, void*, void*, bool, bool);
typedef struct { int flavor; LldDriver link; } LldDriverDef;
typedef struct { const LldDriverDef* data; size_t length; } LldDrivers;
typedef struct { int code; bool again; } LldResult;
typedef LldResult (*LldMain)(LldWords, void*, void*, LldDrivers);
typedef void* (*LldStream)(void);

#ifdef __APPLE__
#define LLD_SUFFIX ".dylib"
#define LLD_DRIVER "_ZN3lld5macho4linkEN4llvm8ArrayRefIPKcEERNS1_11raw_ostreamES7_bb"
#define LLD_FLAVOR 4
#define LLD_NAME "ld64.lld"
#define LLD_FLAVOR_LIB "liblldMachO"
#else
#define LLD_SUFFIX ".so"
#define LLD_DRIVER "_ZN3lld3elf4linkEN4llvm8ArrayRefIPKcEERNS1_11raw_ostreamES7_bb"
#define LLD_FLAVOR 1
#define LLD_NAME "ld.lld"
#define LLD_FLAVOR_LIB "liblldELF"
#endif

static LldMain lld_main;
static LldDriver lld_driver;
static LldStream lld_errs;
static int lld_tried;
static bool lld_spent;

/* `name` loaded from the first of the directories lld stands in beside the LLVM the compiler was built for. */
static void* lld_opened(const char* name) {
    /* beside LLVM, and where LLD_PREFIX says lld stands, where it says so */
    const char* lld = getenv("LLD_PREFIX");
    const char* dirs[] = {AVRA_LLVM_PREFIX, lld && *lld ? lld : AVRA_LLVM_PREFIX};
    char path[1024];
    for (size_t i = 0; i < sizeof dirs / sizeof dirs[0]; i++) {
        snprintf(path, sizeof path, "%s/lib/%s%s", dirs[i], name, LLD_SUFFIX);
        void* h = dlopen(path, RTLD_NOW | RTLD_GLOBAL);
        if (h) return h;
    }
    return NULL;
}

static int lld_loaded(void) {
    if (lld_tried) return lld_main != NULL;
    lld_tried = 1;
    char llvm[1024];
    snprintf(llvm, sizeof llvm, "%s/lib/libLLVM%s", AVRA_LLVM_PREFIX, LLD_SUFFIX);
    void* shared = dlopen(llvm, RTLD_NOW | RTLD_GLOBAL);
    if (!shared) return 0;
    void* common = lld_opened("liblldCommon");
    void* flavor = lld_opened(LLD_FLAVOR_LIB);
    if (!common || !flavor) return 0;
    lld_main = (LldMain)dlsym(common, "_ZN3lld7lldMainEN4llvm8ArrayRefIPKcEERNS0_11raw_ostreamES6_NS1_INS_9DriverDefEEE");
    lld_driver = (LldDriver)dlsym(flavor, LLD_DRIVER);
    lld_errs = (LldStream)dlsym(shared, "_ZN4llvm4errsEv");
    if (!lld_driver || !lld_errs) lld_main = NULL;
    return lld_main != NULL;
}

int64_t avra_link_lld(const char* words, const char* said) {
    if (lld_spent || !lld_loaded()) return 2;
    FILE* f = fopen(words, "r");
    if (!f) return 2;
    size_t cap = 64, count = 1;
    char** argv = malloc(cap * sizeof *argv);
    argv[0] = strdup(LLD_NAME);
    char line[4096];
    while (fgets(line, sizeof line, f)) {
        size_t n = strlen(line);
        if (n && line[n - 1] == '\n') line[--n] = 0;
        if (!n) continue;
        if (count == cap) argv = realloc(argv, (cap *= 2) * sizeof *argv);
        argv[count++] = strdup(line);
    }
    fclose(f);
    fflush(stderr);
    int saved = dup(2), out = open(said, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out >= 0) dup2(out, 2);
    LldDriverDef d = {LLD_FLAVOR, lld_driver};
    LldResult r = lld_main((LldWords){(const char* const*)argv, count}, lld_errs(), lld_errs(), (LldDrivers){&d, 1});
    fflush(stderr);
    if (out >= 0) { dup2(saved, 2); close(out); }
    close(saved);
    if (!r.again) lld_spent = true;
    for (size_t i = 0; i < count; i++) free(argv[i]);
    free(argv);
    return r.code == 0 ? 0 : 1;
}

/* The file at `path` made one a process may be started from: 0, or -errno. */
#include <sys/stat.h>

int64_t avra_link_runnable(const char* path) { return chmod(path, 0755) == 0 ? 0 : -(int64_t)errno; }
