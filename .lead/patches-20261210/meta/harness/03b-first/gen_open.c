/* ── Opening ── */

/* This store standing in the generation that is current, and only where it is so still once held: one let go of while
   this store waited for it is not stood in. A store that has none, and holds nothing from before there were any, is
   given its first. */
static void standing_taken(Store* s) {
    char old[1100];
    below(s, 0, "segments", old, sizeof old);
    for (int tries = 0; tries < 4000; tries++) {
        s->generation = current(s);
        if (!s->generation && access(old, F_OK) != 0) {
            generation_made(s, 1);
            snprintf(old, sizeof old, "%s/current", s->dir);
            int made = symlink("g1", old);
            (void)made;
            below(s, 0, "segments", old, sizeof old);
            s->generation = current(s);
        }
        if (!s->generation) generation_made(s, 0);
        int held = standing_locked(s) == 0;
        if (held && current(s) == s->generation) return;
        if (held) close(s->standing);
        s->standing = -1;
        if (!held && current(s) == s->generation) usleep(500);
    }
}

/* What this store's generation owes the one before: 0 where it owes nothing. */
static int owed_read(const Store* s, Owed* o) {
    char file[1100];
    below(s, s->generation, "owed", file, sizeof file);
    int fd = s->generation ? open(file, O_RDONLY | O_CLOEXEC) : -1;
    if (fd < 0) return 0;
    int whole = read(fd, o, sizeof *o) == (ssize_t)sizeof *o;
    close(fd);
    return whole;
}

/* `name` of `kind` linked from generation `from` into this store's: a file there already is as good, and one gone there
   was linked by whoever finished first. 0, or -1 where the disk refused it. */
static int brought(const Store* s, int64_t from, const char* kind, const char* name) {
    char at[1300], to[1300], what[200];
    snprintf(what, sizeof what, "%s/%s", kind, name);
    below(s, from, what, at, sizeof at);
    below(s, s->generation, what, to, sizeof to);
    return link(at, to) == 0 || errno == EEXIST || errno == ENOENT ? 0 : -1;
}

/* Every segment and blob that came to stand in the generation before since the sweep began, linked; the store's own
   directory moved whole, each part as it stands or already gone. 0, or -1. What the sweep linked is told by the names there: a link stamps its
   file anew, so when it changed does not say. */
static int late_brought(const Store* s, Owed o) {
    const char* kinds[] = { "segments", "blobs" };
    int refused = 0;
    for (int k = 0; k < 2; k++) {
        char dir[1024], to[1024], file[1300];
        below(s, o.from, kinds[k], dir, sizeof dir);
        below(s, s->generation, kinds[k], to, sizeof to);
        if (!o.from) {
            refused |= rename(dir, to) != 0 && errno != ENOENT && errno != ENOTEMPTY && errno != EEXIST;
            continue;
        }
        Table there = { 0 };
        DIR* d = opendir(to);
        struct dirent* e;
        struct stat st;
        int64_t high, low;
        while (d && (e = readdir(d))) table_put(&there, (Slot){ name_hash(e->d_name), 1, 0, 0 });
        if (d) closedir(d);
        d = opendir(dir);
        while (d && (e = readdir(d))) {
            if (k ? !named_hash(e->d_name, &high, &low) : !ends_in(e->d_name, ".seg")) continue;
            if (probe(there.slots, there.capacity, name_hash(e->d_name), 1)) continue;
            snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
            if (stat(file, &st) == 0 && !before(changed_at(&st), o.since)) refused |= brought(s, o.from, kinds[k], e->d_name);
        }
        if (d) closedir(d);
        free(there.slots);
    }
    return refused ? -1 : 0;
}

/* Every blob a segment no tier covers records, linked from generation `from`: those of one still written as the sweep
   began are known by its records alone. 0, or -1. */
static int recorded_brought(Store* s, int64_t from) {
    int refused = 0;
    for (int64_t i = 0; from && i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->covered_settled) continue;
        segment_mapped(g);
        for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
            char name[40];
            if (kind != OWN_FILE) continue;
            snprintf(name, sizeof name, "%016llx%016llx", (unsigned long long)word(g->map + start + 16), (unsigned long long)word(g->map + start + 24));
            refused |= brought(s, from, "blobs", name);
        }
        if (i != s->writer) segment_fd_closed(g);
    }
    return refused;
}

/* This store standing in the generation that is current, all it holds known, and what that owes the one before paid.
   What was mapped stays so: a segment in both is the same file, and one left behind may still be read. */
static void generation_entered(Store* s) {
    Owed o;
    standing_taken(s);
    below(s, s->generation, "segments", s->segments_dir, sizeof s->segments_dir);
    below(s, s->generation, "tiers", s->tiers_dir, sizeof s->tiers_dir);
    below(s, s->generation, "blobs", s->blobs_dir, sizeof s->blobs_dir);
    int owes = owed_read(s, &o), refused = owes && late_brought(s, o) != 0;
    generation_made(s, s->generation);
    free(s->fresh.slots);
    s->fresh = (Table){ 0 };
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        g->gone = 1;
        g->settled = 0;
        g->scanned = 0;
        if (i != s->writer) segment_fd_closed(g);
    }
    /* The tiers before the segments: a segment one covers and no list names is gone. */
    tiers_opened(s);
    DIR* d = opendir(s->segments_dir);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (!ends_in(e->d_name, ".seg")) continue;
        int64_t i = segment_known(s, e->d_name);
        if (i < 0) i = segment_added(s, e->d_name);
        s->segments[i].gone = 0;
    }
    closedir(d);
    segments_covered(s);
    if (owes && recorded_brought(s, o.from) == 0 && !refused) {
        char file[1100];
        below(s, s->generation, "owed", file, sizeof file);
        unlink(file);
    }
    segments_met(s);
}

/* This store's generation left for the one that is current: held still where its reader was handed a file of it, until
   the reader lets go. */
static void generation_left(Store* s) {
    if (s->standing < 0) return;
    if (s->handed) {
        s->left = realloc(s->left, (size_t)(s->left_count + 1) * sizeof(int));
        s->left[s->left_count++] = s->standing;
    } else close(s->standing);
    s->handed = 0;
    s->standing = -1;
}

void* avra_engine_store_open(const char* dir) {
    Store* s = calloc(1, sizeof(Store));
    snprintf(s->dir, sizeof s->dir, "%s", dir);
    s->writer = -1;
    s->standing = -1;
    s->sweep = -1;
    s->holder = getpid();
    mkdir(dir, 0755);
    generation_entered(s);
    return s;
}

