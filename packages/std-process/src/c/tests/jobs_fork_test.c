// A core forked after the budget's pipe was opened closes it with every descriptor it was not given; its
// next take and give must reach the budget by its name, never whatever file took the number since. The budget is the test's
// own: one it was handed is every build's on the machine, and its tokens may all be out.
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "../../../../../runtime/tests/awaited.h"
int64_t avra_proc_jobs_taken(int64_t want, int64_t width);
int64_t avra_proc_jobs_given(int64_t count);
int64_t avra_cores_group(int64_t n);
int64_t avra_cores_fork(int64_t g, int64_t serving);
int64_t avra_cores_leave(int64_t g, int64_t core, int64_t accepted, int64_t err);
int64_t avra_cores_heard(int64_t g, int64_t core);
int64_t avra_cores_finished(int64_t g);
int main(void) {
    unsetenv("AVRA_JOBS");
    char path[] = "/tmp/avra-jobs-fork-XXXXXX";
    int made = mkstemp(path);
    if (write(made, "data", 4) != 4) return 2;
    close(made);
    avra_proc_jobs_given(avra_proc_jobs_taken(1, 3));
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 0) {
        int fd = open(path, O_RDWR);
        int64_t t = avra_proc_jobs_taken(2, 3);
        if (t != 2) avra_cores_leave(g, 0, 0, 1);
        avra_proc_jobs_given(t);
        char back[8] = {0};
        pread(fd, back, 4, 0);
        avra_cores_leave(g, 0, 0, memcmp(back, "data", 4) != 0);
    }
    AWAIT(avra_cores_heard(g, 0) == 0, "the core to take from the budget and end");
    int clean = avra_cores_finished(g) == 1;
    char back[8] = {0};
    int fd = open(path, O_RDONLY);
    read(fd, back, 4);
    unlink(path);
    printf("jobs_fork_test: %s — a core reaches the budget by its name, and the file it opened reads `%s`\n", clean ? "passed" : "FAILED", back);
    return clean ? 0 : 1;
}
