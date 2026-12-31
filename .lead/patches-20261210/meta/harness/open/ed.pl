undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $n=0; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('    char segments[1024], name[NAME];
    static int64_t made = 0;
    snprintf(segments, sizeof segments, "%s/segments", s->dir);
    snprintf(name, sizeof name, "%d-%lld-%lld.seg", (int)getpid(), (long long)time(NULL), (long long)++made);
    char file[1200];
    snprintf(file, sizeof file, "%s/%s", segments, name);
','    char name[NAME], file[1200];
    static int64_t made = 0;
    snprintf(name, sizeof name, "%d-%lld-%lld.seg", (int)getpid(), (long long)time(NULL), (long long)++made);
    snprintf(file, sizeof file, "%s/%s", s->segments_dir, name);
');
r('    s->writer = (int)segment_added(s, segments, name, fd, 1);
','    s->writer = (int)segment_added(s, name, 1);
    segment_held(&s->segments[s->writer], fd);
');
r('            slot[3] = kind;','            slot[3] = kind == NAMED ? written_at(g, at) : 0;');
r('    table_put(&s->fresh, (Slot){ high, low, i, st.st_size });','    table_put(&s->fresh, (Slot){ high, low, slot_at(i, st.st_size), kind == NAMED ? word(b + 16) : 0 });');
# got / contains
s/    Segment\* g = &s->segments\[at\.segment\];\n    if \(!record_mapped\(g, at\.offset\)\)/    Segment* g = &s->segments[slot_segment(at)];\n    if (!record_mapped(g, slot_offset(at)))/g;
s/    got_length = word\(g->map \+ at\.offset\);\n    if \(word\(g->map \+ at\.offset \+ 8\) != OWN_FILE\) return g->map \+ at\.offset \+ HEADER;/    const uint8_t* record = g->map + slot_offset(at);\n    got_length = word(record);\n    if (word(record + 8) != OWN_FILE) return record + HEADER;/;
s/if \(word\(g->map \+ at\.offset \+ 8\) != OWN_FILE\) return 0;/if (word(g->map + slot_offset(at) + 8) != OWN_FILE) return 0;/;
r('    char segments[1024], name[NAME], file[1200];
    static int64_t made = 0;
    snprintf(segments, sizeof segments, "%s/segments", s->dir);
','    char name[NAME], file[1200];
    static int64_t made = 0;
');
r('    snprintf(file, sizeof file, "%s/%s.staged", segments, name);','    snprintf(file, sizeof file, "%s/%s.staged", s->segments_dir, name);');
r('    s->copy = segment_added(s, segments, name, fd, 1);
','    s->copy = segment_added(s, name, 1);
    segment_held(&s->segments[s->copy], fd);
');
r('/* The record at `at`, `size` octets whole, gathered to be written again as (high, low). */
static int copy_gathered(Store* s, int64_t high, int64_t low, const uint8_t* at, int64_t size) {','/* The record `v` lies at, gathered to be written again. */
static int copy_gathered(Store* s, Slot v) {
    const uint8_t* at = s->segments[slot_segment(v)].map + slot_offset(v);
    int64_t size = HEADER + (word(at + 8) == OWN_FILE ? 0 : padded(word(at)));');
r('    table_put(&s->fresh, (Slot){ high, low, i, g->scanned });','    v.at = slot_at(i, g->scanned);
    table_put(&s->fresh, v);');
r('    Segment* g = &s->segments[at.segment];
    if (!g->doomed) return 0;
    if (!record_mapped(g, at.offset)) return -1;
    int64_t n = word(g->map + at.offset), kind = word(g->map + at.offset + 8);
    return copy_gathered(s, high, low, g->map + at.offset, HEADER + (kind == OWN_FILE ? 0 : padded(n)));
','    Segment* g = &s->segments[slot_segment(at)];
    if (!g->doomed) return 0;
    return record_mapped(g, slot_offset(at)) ? copy_gathered(s, at) : -1;
') if index($_,'if (!record_mapped(g, at.offset)) return -1;
    int64_t n')>=0;
# the old index, gone
my $a=index($_,"static void merged_put("); my $b=index($_,"int64_t avra_engine_store_io_reads("); substr($_,$a,$b-$a)='';
r('        if (s->segments[i].opened_by == getpid()) close(s->segments[i].fd);
    }','        segment_fd_closed(&s->segments[i]);
    }');
r('    if (s->index) munmap((void*)s->index, (size_t)s->index_length);
    free(s->index_to_segment);
','    tiers_closed(s);
    free(s->named);
');
r('/* A NAME: a hash that names another, the newest naming winning. Its record holds the named hash\'s two words and when it
   was written. */
','/* A NAME: a hash that names another, the newest naming winning. Its record holds the named hash\'s two words and when it
   was written: after the one it replaces, whatever the clock says. */
');
r('    int64_t body[3] = { named_high, named_low, (int64_t)now.tv_sec * 1000000000 + now.tv_nsec };
','    int64_t written = (int64_t)now.tv_sec * 1000000000 + now.tv_nsec;
    Slot was;
    if (found(p, high, low, &was) && was.written >= written) written = was.written + 1;
    int64_t body[3] = { named_high, named_low, written };
');
$a=index($_,"/* What other writers appended since this store opened"); $b=index($_,"/* Whether no other store stands open here now"); substr($_,$a,$b-$a)=<<'X';
/* What other writers appended since this store opened taken in: new segments, and what known ones grew by — one whose
   writer is gone only where `all` are looked at. A segment listed that could not be opened before is tried again. */
static int64_t taken_in(Store* s, int all) {
    DIR* d = opendir(s->segments_dir);
    if (!d) return 0;
    int64_t before = s->fresh.used;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (!ends_in(e->d_name, ".seg")) continue;
        int64_t i = segment_known(s, e->d_name);
        if (i >= 0 && i == s->writer) continue;
        if (i < 0 || s->segments[i].gone) {
            segment_met(s, i < 0 ? segment_added(s, e->d_name, 0) : i);
            continue;
        }
        Segment* g = &s->segments[i];
        if (g->settled && !all) continue;
        if (g->settled && segment_size(g) == g->scanned) g->seen = g->scanned; else segment_scanned(s, i, 0);
    }
    closedir(d);
    return s->fresh.used - before;
}

int64_t avra_engine_store_refreshed(void* p) { return taken_in(p, 0); }

/* How many segments stand in the directory, whoever made them. */
static int64_t segments_standing(Store* s) {
    DIR* d = opendir(s->segments_dir);
    if (!d) return -1;
    int64_t n = 0;
    struct dirent* e;
    while ((e = readdir(d))) n += ends_in(e->d_name, ".seg");
    closedir(d);
    return n;
}

/* Whether every segment standing is one this store knows, as long as when it was last scanned: no other store removes
   one, so as many as it knows are those. */
static int unmoved(Store* s) {
    int64_t known = 0;
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->staged) continue;
        known++;
        if (!g->own && segment_size(g) != g->seen) return 0;
    }
    return segments_standing(s) == known;
}

X
r('    return !found(s, high, low, &at) || s->segments[at.segment].gone;','    return !found(s, high, low, &at);');
$a=index($_,"/* Every copy a sweep that died left staged"); $b=index($_,"/* A SWEEP BEGUN:"); substr($_,$a,$b-$a)=<<'X';
/* Every file left staged in `dir` by a process that is gone, gone too: each is named by the process that wrote it. */
static void staged_removed(const char* dir) {
    DIR* d = opendir(dir);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        pid_t by = (pid_t)strtol(e->d_name, NULL, 10);
        if (!ends_in(e->d_name, ".staged") || (by > 0 && (kill(by, 0) == 0 || errno != ESRCH))) continue;
        char file[1200];
        snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
        unlink(file);
    }
    closedir(d);
}

X
r('    avra_engine_store_refreshed(p);
    if (s->writer >= 0) {','    taken_in(s, 1);
    if (s->writer >= 0) {');
r('    staged_removed(s);
','    staged_removed(s->segments_dir);
    staged_removed(s->tiers_dir);
');
r('        char staged[1200];
        snprintf(staged, sizeof staged, "%s.staged", s->segments[s->copy].path);
','        char staged[1200];
        snprintf(staged, sizeof staged, "%s/%s.staged", s->segments_dir, s->segments[s->copy].name);
');
r('    s->index_ready = index_staged(s) == 0;','    s->index_ready = tier_merged(s, 1) == 0;');
r('    char staged[1200];
    snprintf(staged, sizeof staged, "%s.staged", g->path);
    if (rename(staged, g->path) != 0)','    char file[1200], staged[1210];
    segment_path(g, file, sizeof file);
    snprintf(staged, sizeof staged, "%s.staged", file);
    if (rename(staged, file) != 0)');
r('    if (s->index_ready) index_placed(s);','    if (s->index_ready) tier_placed(s);');
r('        if (flock(segment_fd(g), LOCK_EX | LOCK_NB) != 0 || unlink(g->path) != 0) { g->doomed = 0; continue; }
','        char file[1200];
        segment_path(g, file, sizeof file);
        if (flock(segment_fd(g), LOCK_EX | LOCK_NB) != 0 || unlink(file) != 0) { g->doomed = 0; continue; }
        segment_fd_closed(g);
');
r('    avra_engine_store_refreshed(p);
    s->going_count','    taken_in(s, 1);
    s->going_count');
r('        avra_engine_store_merged(p);
        return SWEPT;','        avra_engine_store_merged(p);
        char old[1024];
        snprintf(old, sizeof old, "%s/index", s->dir);
        unlink(old);
        return SWEPT;');
r('(Slot){ high, low, i, at }','(Slot){ high, low, slot_at(i, at), 0 }');
r('        if (!s->segments[i].gone && fstat(segment_fd(&s->segments[i]), &st) == 0) total += st.st_size;
','        int64_t size = s->segments[i].gone ? 0 : segment_size(&s->segments[i]);
        total += size > 0 ? size : 0;
');
print;
