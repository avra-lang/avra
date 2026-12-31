/* THE LINKER IN THIS PROCESS: lld, carried by the compiler or loaded beside the LLVM it loads, so a link that takes a few objects spends
   no time starting a program. `words` is a file of one word a line, run as lld's driver for WebAssembly where `page` is not 0, else
   as its Mach-O or ELF one; what it says goes to the file `said`. 0 linked, 1 refused, 2 no lld stands here. */
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct { const char* const* data; size_t length; } LldWords;
typedef bool (*LldDriver)(LldWords, void*, void*, bool, bool);
typedef struct { int flavor; LldDriver link; } LldDriverDef;
typedef struct { const LldDriverDef* data; size_t length; } LldDrivers;
typedef struct { int code; bool again; } LldResult;
#define LLD_MAIN "_ZN3lld7lldMainEN4llvm8ArrayRefIPKcEERNS0_11raw_ostreamES6_NS1_INS_9DriverDefEEE"
#define LLD_ERRS "_ZN4llvm4errsEv"
#define LLD_PAGE_DRIVER "_ZN3lld4wasm4linkEN4llvm8ArrayRefIPKcEERNS1_11raw_ostreamES7_bb"
#define LLD_PAGE_FLAVOR 5
#define LLD_PAGE_NAME "wasm-ld"

#ifdef __APPLE__
#define LLD_SUFFIX ".dylib"
#define LLD_DRIVER "_ZN3lld5macho4linkEN4llvm8ArrayRefIPKcEERNS1_11raw_ostreamES7_bb"
#define LLD_FLAVOR 4
#define LLD_NAME "ld64.lld"
#define LLD_FLAVOR_LIB "liblldMachO"
#define LLD_NAMED(name) __asm__("_" name)
#else
#define LLD_SUFFIX ".so"
#define LLD_DRIVER "_ZN3lld3elf4linkEN4llvm8ArrayRefIPKcEERNS1_11raw_ostreamES7_bb"
#define LLD_FLAVOR 1
#define LLD_NAME "ld.lld"
#define LLD_FLAVOR_LIB "liblldELF"
#define LLD_NAMED(name) __asm__(name)
#endif

static bool lld_spent;

#ifdef AVRA_LLVM_INSIDE

#ifdef __APPLE__
/* It is C++, whose library is the system's own. */
__asm__(".linker_option \"-lc++\"");
#endif

/* lld as this image carries it. */
extern LldResult lld_main(LldWords, void*, void*, LldDrivers) LLD_NAMED(LLD_MAIN);
extern bool lld_driver(LldWords, void*, void*, bool, bool) LLD_NAMED(LLD_DRIVER);
extern bool lld_page_driver(LldWords, void*, void*, bool, bool) LLD_NAMED(LLD_PAGE_DRIVER);
extern void* lld_errs(void) LLD_NAMED(LLD_ERRS);

static int lld_loaded(int64_t page) { return 1; }

#else

typedef LldResult (*LldMain)(LldWords, void*, void*, LldDrivers);
typedef void* (*LldStream)(void);

static LldMain lld_main;
static LldDriver lld_driver, lld_page_driver;
static LldStream lld_errs;
static int lld_tried;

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

static int lld_stood(void) {
    if (lld_tried) return lld_main != NULL;
    lld_tried = 1;
    char llvm[1024];
    snprintf(llvm, sizeof llvm, "%s/lib/libLLVM%s", AVRA_LLVM_PREFIX, LLD_SUFFIX);
    void* shared = dlopen(llvm, RTLD_NOW | RTLD_GLOBAL);
    if (!shared) return 0;
    void* common = lld_opened("liblldCommon");
    void* flavor = lld_opened(LLD_FLAVOR_LIB);
    if (!common || !flavor) return 0;
    lld_main = (LldMain)dlsym(common, LLD_MAIN);
    lld_driver = (LldDriver)dlsym(flavor, LLD_DRIVER);
    lld_errs = (LldStream)dlsym(shared, LLD_ERRS);
    if (!lld_driver || !lld_errs) lld_main = NULL;
    return lld_main != NULL;
}

static int lld_loaded(int64_t page) {
    if (!lld_stood()) return 0;
    if (!page || lld_page_driver) return 1;
    void* flavor = lld_opened("liblldWasm");
    if (flavor) lld_page_driver = (LldDriver)dlsym(flavor, LLD_PAGE_DRIVER);
    return lld_page_driver != NULL;
}

#endif

int64_t avra_link_lld(const char* words, const char* said, int64_t page) {
    if (lld_spent || !lld_loaded(page)) return 2;
    FILE* f = fopen(words, "r");
    if (!f) return 2;
    size_t cap = 64, count = 1;
    char** argv = malloc(cap * sizeof *argv);
    argv[0] = strdup(page ? LLD_PAGE_NAME : LLD_NAME);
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
    LldDriverDef d = {page ? LLD_PAGE_FLAVOR : LLD_FLAVOR, page ? lld_page_driver : lld_driver};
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
