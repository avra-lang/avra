/* WHEN A STORE'S FILE WAS CHANGED, AND WHO MADE IT: what the store asks of a file beside its octets. */
#ifndef STD_ENGINE_TIMES_H
#define STD_ENGINE_TIMES_H

#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>

/* Whether the process that made the file `name` is gone: a name begins with it. */
static int maker_gone(const char* name) {
    pid_t by = (pid_t)strtol(name, NULL, 10);
    return by <= 0 || (kill(by, 0) != 0 && errno == ESRCH);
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

#endif
