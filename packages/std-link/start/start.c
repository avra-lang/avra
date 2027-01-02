/* WHAT A DEVELOPMENT IMAGE STARTS AT: its program is in the two files beside it, so one that stands alone says so. */
#define _GNU_SOURCE
#include <stdio.h>

static int alone(const char* image) {
    fprintf(stderr, "`%s` is a development image: it runs only where it was built, beside the files that hold its program. "
                    "Build it with `link=whole` for one that stands alone.\n", image);
    return 2;
}

#ifdef __APPLE__

extern int avra_standing_main(int, char**, char**) __asm__("_sv_main") __attribute__((weak_import));
extern const char avra_moved __attribute__((weak_import));

int main(int argc, char** argv, char** envp) {
    return &avra_standing_main && &avra_moved ? avra_standing_main(argc, argv, envp) : alone(argv[0]);
}

#else

/* Its last line, after the program's own octets, names what moved, which loads the standing file after itself: the
   loader then gives each name to what moved before what stood, the program's own `main` among them. */
#include <dlfcn.h>
#include <fcntl.h>
#include <limits.h>
#include <string.h>
#include <unistd.h>

/* The file named on the last line of this program, beside `image`, its path, written to `path`: whether there is one. The line is
   read of the program that runs, since another build may have put its own at that path. */
static int beside(const char* image, char path[2 * PATH_MAX]) {
    char end[NAME_MAX + 2];
    int fd = open("/proc/self/exe", O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    off_t size = lseek(fd, 0, SEEK_END);
    ssize_t n = size > (off_t)sizeof end - 1 ? pread(fd, end, sizeof end - 1, size - (off_t)(sizeof end - 1)) : -1;
    close(fd);
    if (n <= 0) return 0;
    end[n] = 0;
    const char *name = memrchr(end, '\n', (size_t)n), *last = strrchr(image, '/');
    if (!name || !name[1] || !last) return 0;
    snprintf(path, 2 * PATH_MAX, "%.*s/%s", (int)(last - image), image, name + 1);
    return access(path, R_OK) == 0;
}

/* The program that took this one's place at `image`, run instead: the builds since took with them the files this one names.
   Answers only where none did, `image` its path alone. */
static void replaced(char* image, char** argv, char** envp) {
    static const char gone[] = " (deleted)";
    size_t n = strlen(image), m = sizeof gone - 1;
    if (n <= m || strcmp(image + n - m, gone)) return;
    image[n - m] = 0;
    execve(image, argv, envp);
}

int main(int argc, char** argv, char** envp) {
    char image[PATH_MAX], path[2 * PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", image, sizeof image - 1);
    if (n <= 0) return alone(argv[0]);
    image[n] = 0;
    void* program = beside(image, path) ? dlopen(path, RTLD_LAZY | RTLD_GLOBAL) : NULL;
    int (*entry)(int, char**, char**) = program ? (int (*)(int, char**, char**))dlsym(program, "main") : NULL;
    if (entry) return entry(argc, argv, envp);
    const char* why = dlerror();
    replaced(image, argv, envp);
    if (why) fprintf(stderr, "%s\n", why);
    return alone(argv[0]);
}

#endif
