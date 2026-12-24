// Where the pool stands, and a slot swept while held: a forked child finds the pool asking macOS for nothing, a directory
// that is not this user's alone is no pool's, and a run whose slot's file was swept holds another.
#include <dirent.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include "../avra_door.h"

int64_t avra_pool_allowed(int64_t in_use);
int64_t avra_pool_let_go(int64_t in_use);
int64_t avra_pool_held(void);
int64_t avra_pool_free_bytes(void);

enum { SLOT = 256 << 20 };

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "pool_dir_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

// Asked of the system here, the test ends: nothing that finds the user's directory may.
size_t confstr(int name, char* out, size_t cap) {
    (void)name; (void)out; (void)cap;
    static const char said[] = "pool_dir_test: confstr was asked\n";
    (void)!write(2, said, sizeof said - 1);
    _exit(9);
}

// What a forked child of a process that never asked for the pool ends with, its own pool settled by a first slot.
static int child_holds(void) {
    pid_t child = fork();
    if (child == 0) _exit(avra_pool_allowed(avra_pool_free_bytes() + SLOT / 4) > 0 && avra_pool_held() == 1 ? 0 : 1);
    int status = 0;
    waitpid(child, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

// How many of `dir`'s files another process finds locked.
static int locked_in(const char* dir) {
    int locked = 0;
    DIR* d = opendir(dir);
    for (struct dirent* e; d && (e = readdir(d));) {
        if (strncmp(e->d_name, "slot-", 5) != 0) continue;
        char path[512];
        snprintf(path, sizeof path, "%s/%s", dir, e->d_name);
        int fd = open(path, O_RDWR | O_CLOEXEC);
        if (fd < 0) continue;
        if (flock(fd, LOCK_EX | LOCK_NB) != 0) locked++;
        close(fd);
    }
    if (d) closedir(d);
    return locked;
}

static int own(const char* dir) {
    int fd = avra_dir_own(dir);
    if (fd < 0) return 0;
    close(fd);
    return 1;
}

int main(void) {
    setenv("AVRA_MEM_POOL_MB", "262144", 1); // the widest there is, so a slot is free however many the runs beside this one hold
    unsetenv("AVRA_MEM_POOL_DIR");
    CHECK(child_holds() == 0, "a forked child takes a slot of the user's real pool, made wide enough that one is free, and asks the system for no directory");

    char home[] = "/tmp/avra-pool-dir-XXXXXX";
    if (!mkdtemp(home)) return 1;
    char dir[256], link[256], slot[256];
    snprintf(dir, sizeof dir, "%s/user", home);
    snprintf(link, sizeof link, "%s/link", home);
    CHECK(own(dir), "a directory that is absent is made, and is ours");
    CHECK(own(dir), "one that stands and is ours is taken");
    chmod(dir, 0777);
    CHECK(!own(dir), "one another user may write is refused");
    chmod(dir, 0700);
    CHECK(symlink(dir, link) == 0 && !own(link), "a link to one of ours is refused");
    CHECK(!own("/usr"), "one another user owns is refused");

    setenv("AVRA_MEM_POOL_DIR", dir, 1);
    int64_t want = avra_pool_free_bytes() + SLOT / 4;
    CHECK(avra_pool_allowed(want) >= want && avra_pool_held() == 1 && locked_in(dir) == 1, "a run holds a slot");
    snprintf(slot, sizeof slot, "%s/slot-0", dir);
    struct timeval old[2] = { { time(NULL) - 2 * 86400, 0 }, { time(NULL) - 2 * 86400, 0 } };
    utimes(slot, old);
    avra_pool_let_go(want);
    struct stat st;
    CHECK(stat(slot, &st) == 0 && time(NULL) - st.st_mtime < 86400, "a held slot's file is marked as used each time its holder looks");
    unlink(slot);
    CHECK(locked_in(dir) == 0, "a slot whose file is swept is held by nobody, as another run sees it");
    CHECK(avra_pool_allowed(want) >= want && avra_pool_held() == 1, "its holder takes another as it next asks");
    CHECK(locked_in(dir) == 1, "which another run sees as held");

    unlink(slot); unlink(link); rmdir(dir); rmdir(home);
    fprintf(stderr, "pool_dir: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails == 0 ? 0 : 1;
}
