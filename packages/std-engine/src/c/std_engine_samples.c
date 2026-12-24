/* WHERE A QUESTION'S OWN TIME GOES, FN BY FN: the instruction the program stands at each SAMPLE_US of processor time a timed
   build spends, and the question it works, so a fn that is no question is named under the question it ran for and never
   billed to that one's name. A sampling profile of flat time in the manner of prof (statistical, by a timer on processor
   time): its cost is a place counted, one in a hundredth of a second, whatever the program calls.

   NOTHING IS READ BUT WHAT THE SIGNAL HANDS OVER: the instruction, out of the registers, and the question, out of a number
   the engine sets as it begins one and puts back as it ends. No stack is walked, so there is none too deep, none of
   another's making and none half laid; a fn's time is its own alone, never what it called. Places are kept with a count
   each in a table the handler alone writes, allocated before the timer starts; names are read once, at the end, from the
   symbol table of each file a place lies in. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if defined(__wasm__)
int64_t avra_engine_samples_begin(int64_t us) { (void)us; return 0; }
int64_t avra_engine_samples_ended(void) { return 0; }
int64_t avra_engine_samples_under(int64_t question) { (void)question; return 0; }
int64_t avra_engine_samples_question(int64_t at) { (void)at; return 0; }
int64_t avra_engine_samples_times(int64_t at) { (void)at; return 0; }
int64_t avra_engine_samples_named(int64_t at) { (void)at; return 0; }
const void* avra_engine_samples_name(void) { return ""; }
#else
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/time.h>
#if defined(__APPLE__)
#include <sys/ucontext.h>
#else
#include <ucontext.h>
#endif
#include <unistd.h>

#define PLACES 65536

/* An instruction stood at under a question, and how many times. */
typedef struct { int64_t times; void* at; int64_t question; } Place;
static Place* g_places = NULL;
static int64_t g_us = 0;
/* The question the engine works, by its number; none at 0. */
static volatile int64_t g_question = 0;

/* The instruction the signal stopped at. */
static void* stopped_at(void* context) {
    ucontext_t* u = context;
#if defined(__APPLE__) && defined(__aarch64__)
    return (void*)__darwin_arm_thread_state64_get_pc(u->uc_mcontext->__ss);
#elif defined(__APPLE__)
    return (void*)u->uc_mcontext->__ss.__rip;
#elif defined(__aarch64__)
    return (void*)u->uc_mcontext.pc;
#else
    return (void*)u->uc_mcontext.gregs[REG_RIP];
#endif
}

static void sampled(int sig, siginfo_t* info, void* context) {
    (void)sig;
    (void)info;
    void* at = stopped_at(context);
    int64_t question = g_question;
    uint64_t k = ((uint64_t)(uintptr_t)at ^ (uint64_t)question << 48) * 0x9e3779b97f4a7c15ull;
    for (uint64_t i = 0; i < 256; i++) {
        Place* p = &g_places[((k >> 40) + i) & (PLACES - 1)];
        if (p->times && (p->at != at || p->question != question)) continue;
        p->at = at;
        p->question = question;
        p->times++;
        return;
    }
}

static void timer_set(int64_t us) {
    struct itimerval every = { { us / 1000000, (suseconds_t)(us % 1000000) }, { us / 1000000, (suseconds_t)(us % 1000000) } };
    setitimer(ITIMER_PROF, &every, NULL);
}

/* The fns of each image a place lies in, by address: where one begins and ends, and its name. An image is the file loaded
   there, each read once: a development image's program is in the files its start loads, none of it in the one it starts as. */
typedef struct { uintptr_t at, to; const char* name; } Symbol;
static Symbol* g_symbols = NULL;
static int64_t g_symbol_count = 0, g_symbol_room = 0;
typedef struct { uintptr_t from, to; } Image;
static Image* g_images = NULL;
static int64_t g_image_count = 0;

static void symbol_kept(uintptr_t at, uintptr_t to, const char* name) {
    if (g_symbol_count == g_symbol_room) {
        int64_t room = g_symbol_room ? g_symbol_room * 2 : 4096;
        Symbol* grown = realloc(g_symbols, (size_t)room * sizeof(Symbol));
        if (!grown) return;
        g_symbols = grown;
        g_symbol_room = room;
    }
    g_symbols[g_symbol_count++] = (Symbol){ at, to, name };
}

/* By address, and by name where two are one fn's: a unit's own (`av_`) after the second its standing file gives it (`_sv_`),
   so the last at an address is the one to say. */
static int by_address(const void* a, const void* b) {
    const Symbol *x = a, *y = b;
    return x->at != y->at ? (x->at < y->at ? -1 : 1) : strcmp(x->name, y->name);
}

#if defined(__APPLE__)
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>

/* The image `a` lies in, its fns kept: none where no image holds it. A fn here says no size, so one ends where the next
   begins, and the last where the image's own instructions do. */
static Image image_read(uintptr_t a) {
    for (uint32_t k = 0; k < _dyld_image_count(); k++) {
        const struct mach_header_64* mh = (const struct mach_header_64*)_dyld_get_image_header(k);
        uintptr_t slide = (uintptr_t)_dyld_get_image_vmaddr_slide(k);
        const struct symtab_command* st = NULL;
        const struct segment_command_64 *le = NULL, *text = NULL;
        const char* at = (const char*)(mh + 1);
        for (uint32_t i = 0; mh && i < mh->ncmds; i++) {
            const struct load_command* lc = (const struct load_command*)at;
            const struct segment_command_64* seg = (const struct segment_command_64*)lc;
            if (lc->cmd == LC_SYMTAB) st = (const struct symtab_command*)lc;
            if (lc->cmd == LC_SEGMENT_64 && strcmp(seg->segname, SEG_LINKEDIT) == 0) le = seg;
            if (lc->cmd == LC_SEGMENT_64 && strcmp(seg->segname, SEG_TEXT) == 0) text = seg;
            at += lc->cmdsize;
        }
        if (!text || a < text->vmaddr + slide || a >= text->vmaddr + slide + text->vmsize) continue;
        Image in = { text->vmaddr + slide, text->vmaddr + slide + text->vmsize };
        if (!st || !le) return in;
        const char* base = (const char*)(le->vmaddr + slide - le->fileoff);
        const struct nlist_64* ns = (const struct nlist_64*)(base + st->symoff);
        for (uint32_t i = 0; i < st->nsyms; i++) {
            if ((ns[i].n_type & N_STAB) || (ns[i].n_type & N_TYPE) != N_SECT) continue;
            uintptr_t from = (uintptr_t)ns[i].n_value + slide;
            const char* n = base + st->stroff + ns[i].n_un.n_strx;
            if (from >= in.from && from < in.to) symbol_kept(from, in.to, *n == '_' ? n + 1 : n);
        }
        return in;
    }
    return (Image){ 0, 0 };
}
#else
#include <elf.h>
#include <link.h>

/* The image an address lies in: where it was laid and the file it is, "" for the one the program started as. */
typedef struct { uintptr_t a, bias; Image in; const char* file; } Sought;

static int image_holds(struct dl_phdr_info* info, size_t size, void* to) {
    (void)size;
    Sought* s = to;
    uintptr_t from = UINTPTR_MAX, end = 0;
    int held = 0;
    for (int i = 0; i < info->dlpi_phnum; i++) {
        const ElfW(Phdr)* p = &info->dlpi_phdr[i];
        if (p->p_type != PT_LOAD) continue;
        uintptr_t at = info->dlpi_addr + p->p_vaddr;
        if (at < from) from = at;
        if (at + p->p_memsz > end) end = at + p->p_memsz;
        if (s->a >= at && s->a < at + p->p_memsz) held = 1;
    }
    if (held) { s->bias = info->dlpi_addr; s->in = (Image){ from, end }; s->file = info->dlpi_name; }
    return held;
}

/* The image `a` lies in, its fns kept: none where no image holds it. */
static Image image_read(uintptr_t a) {
    Sought s = { a, 0, { 0, 0 }, NULL };
    if (!dl_iterate_phdr(image_holds, &s)) return s.in;
    int fd = open(s.file && *s.file ? s.file : "/proc/self/exe", O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0) return s.in;
    if (fstat(fd, &st) != 0 || (size_t)st.st_size < sizeof(ElfW(Ehdr))) { close(fd); return s.in; }
    const char* f = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (f == MAP_FAILED) return s.in;
    const ElfW(Ehdr)* eh = (const ElfW(Ehdr)*)f;
    const ElfW(Shdr)* sh = (const ElfW(Shdr)*)(f + eh->e_shoff);
    for (int i = 0; i < eh->e_shnum; i++) {
        if (sh[i].sh_type != SHT_SYMTAB) continue;
        const ElfW(Sym)* y = (const ElfW(Sym)*)(f + sh[i].sh_offset);
        const char* names = f + sh[sh[i].sh_link].sh_offset;
        for (size_t j = 0; j < sh[i].sh_size / sizeof *y; j++)
            if ((y[j].st_info & 0xf) == STT_FUNC && y[j].st_value) symbol_kept(s.bias + y[j].st_value, s.bias + y[j].st_value + y[j].st_size, names + y[j].st_name);
    }
    return s.in;
}
#endif

/* Whether the image `a` lies in was read. */
static int image_known(uintptr_t a) {
    for (int64_t i = 0; i < g_image_count; i++) if (a >= g_images[i].from && a < g_images[i].to) return 1;
    return 0;
}

/* The fns of every image the first `n` places lie in, sorted. */
static void symbols_read(int64_t n) {
    int64_t had = g_symbol_count;
    for (int64_t i = 0; i < n; i++) {
        uintptr_t a = (uintptr_t)g_places[i].at;
        if (image_known(a)) continue;
        Image in = image_read(a);
        Image* grown = in.to ? realloc(g_images, (size_t)(g_image_count + 1) * sizeof(Image)) : NULL;
        if (!grown) continue;
        g_images = grown;
        g_images[g_image_count++] = in;
    }
    if (g_symbol_count > had) qsort(g_symbols, (size_t)g_symbol_count, sizeof(Symbol), by_address);
}

/* The fn the instruction `at` lies in. One no fn's bounds hold goes by the name its image exports for it, else by the
   image's file, never by a neighbour's. Empty for one no image holds. */
static const char* fn_at(void* at) {
    uintptr_t a = (uintptr_t)at;
    int64_t lo = 0, hi = g_symbol_count;
    while (lo < hi) {
        int64_t mid = (lo + hi) / 2;
        if (g_symbols[mid].at <= a) lo = mid + 1; else hi = mid;
    }
    if (lo > 0 && a < g_symbols[lo - 1].to) return g_symbols[lo - 1].name;
    Dl_info in;
    if (!dladdr(at, &in)) return "";
    if (in.dli_sname) return in.dli_sname;
    const char* file = strrchr(in.dli_fname, '/');
    return file ? file + 1 : in.dli_fname;
}

/* The places stood at from here on, one each `us` of this process's processor time, none kept from before: a forked core
   begins its own. */
int64_t avra_engine_samples_begin(int64_t us) {
    if (!g_places) g_places = calloc(PLACES, sizeof(Place));
    if (!g_places) return 0;
    timer_set(0);
    for (int64_t i = 0; i < PLACES; i++) g_places[i].times = 0;
    g_us = us;
    struct sigaction act;
    memset(&act, 0, sizeof act);
    act.sa_sigaction = sampled;
    act.sa_flags = SA_SIGINFO | SA_RESTART | SA_ONSTACK;
    sigemptyset(&act.sa_mask);
    sigaction(SIGPROF, &act, NULL);
    timer_set(us);
    return 1;
}

/* The question worked from here on, by its number; the one worked till now. */
int64_t avra_engine_samples_under(int64_t question) {
    int64_t was = g_question;
    g_question = question;
    return was;
}

/* The timer stopped and the places closed up from the table's start; how many. */
int64_t avra_engine_samples_ended(void) {
    if (!g_places || !g_us) return 0;
    timer_set(0);
    g_us = 0;
    int64_t to = 0;
    for (int64_t i = 0; i < PLACES; i++) if (g_places[i].times) { if (i != to) { g_places[to] = g_places[i]; g_places[i].times = 0; } to++; }
    symbols_read(to);
    return to;
}

int64_t avra_engine_samples_question(int64_t at) { return g_places[at].question; }
int64_t avra_engine_samples_times(int64_t at) { return g_places[at].times; }

/* The fn of the place `at`, by the name the compiler gave it: its length, its octets until the next is asked. A symbol spells an octet no symbol takes as `$` and two hexadecimal digits. */
static char g_name[1024];

static int hex(char c) { return c >= '0' && c <= '9' ? c - '0' : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1; }

int64_t avra_engine_samples_named(int64_t at) {
    const char* s = fn_at(g_places[at].at);
    int64_t n = 0;
    /* the prefix the back end links a fn of ours under (std-native's `mangled`) */
    if (strncmp(s, "av_", 3) == 0) s += 3;
    for (; *s && n < (int64_t)sizeof g_name; n++) {
        int high = s[0] == '$' ? hex(s[1]) : -1, low = high < 0 ? -1 : hex(s[2]);
        g_name[n] = low < 0 ? *s : (char)(high * 16 + low);
        s += low < 0 ? 1 : 3;
    }
    return n;
}

const void* avra_engine_samples_name(void) { return g_name; }
#endif
