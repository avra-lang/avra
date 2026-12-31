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
            generation_told(s, "current", 1);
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

/* This store standing in the generation that is current, all it holds known.
   What was mapped stays so: a segment in both is the same file, and one left behind may still be read. */
static void generation_entered(Store* s) {
    standing_taken(s);
    below(s, s->generation, "segments", s->segments_dir, sizeof s->segments_dir);
    below(s, s->generation, "tiers", s->tiers_dir, sizeof s->tiers_dir);
    below(s, s->generation, "blobs", s->blobs_dir, sizeof s->blobs_dir);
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

