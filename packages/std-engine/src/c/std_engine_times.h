/* WHEN A STORE'S FILE WAS CHANGED, WHO MADE IT, WHAT ITS NAME SAYS AND HOW LONG IT IS: what the store asks of a file beside its octets. */
#ifndef STD_ENGINE_TIMES_H
#define STD_ENGINE_TIMES_H

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>

/* Whether the process that made the file `name` is gone: a name begins with it. */
static int maker_gone(const char* name) {
    pid_t by = (pid_t)strtol(name, NULL, 10);
    return by <= 0 || (kill(by, 0) != 0 && errno == ESRCH);
}

/* The hash a blob's file is named by, read from its name: 0 where the name is no hash's. */
static int named_hash(const char* name, int64_t* high, int64_t* low) {
    if (strlen(name) != 32) return 0;
    char half[17] = { 0 }, *end;
    memcpy(half, name, 16);
    unsigned long long h = strtoull(half, &end, 16);
    if (*end) return 0;
    memcpy(half, name + 16, 16);
    unsigned long long l = strtoull(half, &end, 16);
    if (*end) return 0;
    *high = (int64_t)h;
    *low = (int64_t)l;
    return 1;
}

/* When the file or directory of `st` was last changed. */
static struct timespec changed_at(const struct stat* st) {
#ifdef __APPLE__
    return st->st_mtimespec;
#else
    return st->st_mtim;
#endif
}

/* How many seconds a segment that ends in no whole record stands unwritten before nobody is taken to be copying it in. */
enum { TORN_STANDS = 3600 };

/* Whether nobody writes the file open at `fd` any more, whoever holds it. */
static int unwritten_since(int fd) {
    struct stat st;
    return fstat(fd, &st) == 0 && time(NULL) - changed_at(&st).tv_sec > TORN_STANDS;
}

/* How long after a change another may tell the same time. Linux stamps a file with the kernel's tick, 10 ms at its longest: two of
   them, since the tick is read behind the clock. Where a disk tells nanoseconds it costs a listing more and nothing else. */
enum { CLOCK_GRAIN = 20 * 1000000 };

/* Whether a change made from now on tells another time than `changed`. */
static int time_past(struct timespec changed) {
    struct timespec now;
    clock_gettime(CLOCK_REALTIME, &now);
    return ((int64_t)now.tv_sec - changed.tv_sec) * 1000000000 + now.tv_nsec - changed.tv_nsec > CLOCK_GRAIN;
}

/* `file` opened `how`, never for a program this process starts: one that held a lock of the store would hold it for as long as it runs. Its
   descriptor, or -1. */
static int file_opened(const char* file, int how) { return open(file, how | O_CLOEXEC, 0644); }

/* Whether `file` is there and `n` octets long: a file cut short is as gone as one that went. */
static int file_whole(const char* file, int64_t n) {
    struct stat st;
    return stat(file, &st) == 0 && st.st_size == n;
}

/* The octets the files in `dir` hold. */
static int64_t files_octets(const char* dir) {
    DIR* d = opendir(dir);
    int64_t total = 0;
    struct stat st;
    for (struct dirent* e; d && (e = readdir(d));)
        total += e->d_name[0] != '.' && fstatat(dirfd(d), e->d_name, &st, 0) == 0 ? st.st_size : 0;
    if (d) closedir(d);
    return total;
}

#endif
