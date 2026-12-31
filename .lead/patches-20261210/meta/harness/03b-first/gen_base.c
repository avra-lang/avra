/* What a generation owes the one before it: which that is, and since when. A `from` of 0 is the store's own directory,
   whose segments and blobs are moved whole. */
typedef struct { int64_t from; Stamp since; } Owed;

static int before(Stamp a, Stamp b) { return a.s < b.s || (a.s == b.s && a.ns < b.ns); }

/* When the file of `st` was last made, renamed or written. */
static Stamp changed_at(const struct stat* st) {
#ifdef __APPLE__
    return (Stamp){ st->st_ctimespec.tv_sec, st->st_ctimespec.tv_nsec };
#else
    return (Stamp){ st->st_ctim.tv_sec, st->st_ctim.tv_nsec };
#endif
}

/* `what` of generation `n`. */
static void below(const Store* s, int64_t n, const char* what, char* out, size_t room) {
    if (n) snprintf(out, room, "%s/g%lld/%s", s->dir, (long long)n, what);
    else snprintf(out, room, "%s/%s", s->dir, what);
}

/* The generation `current` names: 0 where the store has none. */
static int64_t current(const Store* s) {
    char at[1100], to[64];
    snprintf(at, sizeof at, "%s/current", s->dir);
    ssize_t n = readlink(at, to, sizeof to - 1);
    if (n < 2 || to[0] != 'g') return 0;
    to[n] = 0;
    return strtoll(to + 1, NULL, 10);
}

/* Generation `n` made current at once: 0, or -1. */
static int made_current(const Store* s, int64_t n) {
    char at[1100], staged[1200], to[64];
    snprintf(at, sizeof at, "%s/current", s->dir);
    snprintf(staged, sizeof staged, "%s.%d", at, (int)getpid());
    snprintf(to, sizeof to, "g%lld", (long long)n);
    unlink(staged);
    if (symlink(to, staged) == 0 && rename(staged, at) == 0) return 0;
    unlink(staged);
    return -1;
}

/* A file this store made in its generation linked in the one that is current, until that is the same read twice: what
   is recorded after is recorded of a file both hold. 0, or -1 where the disk refused it. */
static int carried(const Store* s, const char* kind, const char* name) {
    char from[1300], to[1300], what[200];
    snprintf(what, sizeof what, "%s/%s", kind, name);
    below(s, s->generation, what, from, sizeof from);
    for (int64_t in = s->generation, now; (now = current(s)) != in; in = now) {
        below(s, now, what, to, sizeof to);
        if (link(from, to) != 0 && errno != EEXIST && current(s) == now) return -1;
    }
    return 0;
}

/* The hash a blob's file is named by, read from its name: 0 where the name is no hash's. */
static int named_hash(const char* name, int64_t* high, int64_t* low) {
    if (strlen(name) != 32) return 0;
    char half[17] = { 0 }, *end;
    memcpy(half, name, 16);
    *high = (int64_t)strtoull(half, &end, 16);
    if (*end) return 0;
    memcpy(half, name + 16, 16);
    *low = (int64_t)strtoull(half, &end, 16);
    return !*end;
}

/* Generation `n`, or a part of it, made where none stands, empty. */
static void generation_made(const Store* s, int64_t n) {
    char dir[1100];
    const char* parts[] = { "", "segments", "tiers", "blobs" };
    for (int k = n ? 0 : 1; k < 4; k++) {
        below(s, n, parts[k], dir, sizeof dir);
        mkdir(dir, 0755);
    }
    below(s, n, "standing", dir, sizeof dir);
    int fd = open(dir, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (fd >= 0) close(fd);
}

/* Generation `n` gone, every file of it; of the store's own directory, what a generation holds. */
static void generation_removed(const Store* s, int64_t n) {
    char dir[1100];
    const char* parts[] = { "segments", "tiers", "blobs", "leases", "" };
    for (int k = 0; k < (n ? 5 : 4); k++) {
        below(s, n, parts[k], dir, sizeof dir);
        dir_removed(dir);
    }
}

static int flocked(int fd, int how) {
    int r;
    do r = flock(fd, how); while (r != 0 && errno == EINTR);
    return r;
}

/* This store's generation held shared by this process: 0, or -1 where it is gone, or held alone by who lets go of it — never
   waited for, since another is current by then. */
static int standing_locked(Store* s) {
    char file[1100];
    below(s, s->generation, "standing", file, sizeof file);
    s->standing = open(file, O_RDWR | O_CLOEXEC);
    s->standing_by = getpid();
    if (s->standing < 0) return -1;
    if (flock(s->standing, LOCK_SH | LOCK_NB) == 0) return 0;
    close(s->standing);
    s->standing = -1;
    return -1;
}

