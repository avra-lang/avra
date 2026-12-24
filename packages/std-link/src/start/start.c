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

/* The file named on the last line of `image`, beside it, written to `path`: whether there is one. */
static int beside(const char* image, char path[2 * PATH_MAX]) {
    char end[NAME_MAX + 2];
    int fd = open(image, O_RDONLY | O_CLOEXEC);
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

int main(int argc, char** argv, char** envp) {
    char image[PATH_MAX], path[2 * PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", image, sizeof image - 1);
    if (n <= 0) return alone(argv[0]);
    image[n] = 0;
    if (!beside(image, path)) return alone(argv[0]);
    void* program = dlopen(path, RTLD_LAZY | RTLD_GLOBAL);
    int (*entry)(int, char**, char**) = program ? (int (*)(int, char**, char**))dlsym(program, "main") : NULL;
    if (entry) return entry(argc, argv, envp);
    fprintf(stderr, "%s\n", dlerror());
    return alone(argv[0]);
}

#endif
