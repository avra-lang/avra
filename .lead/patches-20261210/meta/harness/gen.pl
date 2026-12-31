use strict; my ($in,$out)=@ARGV; open my $h,'<',$in or die; local $/; my $t=<$h>; close $h;
sub r { my($a,$b)=@_; my $n=()=$t=~/\Q$a\E/g; $n==1 or die "$n of <<$a>>\n"; my $i=index($t,$a); substr($t,$i,length $a)=$b }
sub cut { my($a,$b,$new)=@_; my $i=index($t,$a); $i>=0 or die "no <<$a>>"; my $j=index($t,$b,$i); $j>$i or die "no end <<$b>>"; substr($t,$i,$j-$i)=$new }
cut("   THE LAW OF LETTING GO:", "#include <dirent.h>", <<'X');
   THE STORE STANDS IN GENERATIONS, directories `g1`, `g2`, ... of segments, tiers and blobs, and `current` names one.
   Every open store holds its generation's `standing` shared for as long as it is open, so what it found, and every file
   it handed out, stands until it closes. A sweep waits for no store and none waits for it: beside them all it lays the
   next generation — the records kept of segments mostly dead, written again; links of every other segment, of one still
   written among them, so what its writer appends shows in both; links of the blobs kept; one tier over it all — and
   makes it current by one rename. The one before goes once nobody stands in it.

   WHAT IS MADE AS THE SWEEP RUNS IS IN BOTH. A writer makes a file in its own generation, then reads `next` and `current`
   and links it in each, until it reads the same twice, and only then records anything in or of it. A sweep says `next`
   before it looks for what came to stand since it began, and makes that current only after: a file made before its look
   is found by it, and one made after finds `next` said. So a generation that is current lacks nothing, and an open
   stands in it and does none of the sweep's work. A record kept only by a store that stood open before, of what the sweep
   had let go of, is a miss in the next: worked out again, never a wrong answer.

   A STORE BEFORE GENERATIONS stands in its own directory, as generation 0: its writers read no `next`, so its first sweep
   ends only once no other store stands in it. */
X
r("typedef struct {\n    const char* in;               /* the directory of segments */\n","typedef struct {\n    const char* in;               /* the directory of segments */\n");
r("    int64_t seen;                 /* its length when it was last scanned: longer now, its writer wrote since */\n","");
r("    int fd, own, gone;            /* gone: let go, or not to be opened */\n","    int fd, gone;                 /* gone: let go, or not to be opened */\n");
r("    int doomed, staged;           /* whether the sweep lets it go, and whether it is a copy not yet placed */\n","    int closed;                   /* whether its writer was gone when the sweep began */\n    int64_t kept;                 /* how many octets of it the sweep keeps */\n");
r("    char dir[900], segments_dir[1024], tiers_dir[1024];\n","    char dir[900], segments_dir[1024], tiers_dir[1024], blobs_dir[1024];\n    int64_t generation;           /* the one this store stands in */\n");
cut("    int standing;                 /* `standing`, held shared","static void sealing_filed(Store* s);",<<'X');
    int standing;                 /* its generation's `standing`, held shared while this store is in it */
    pid_t standing_by;            /* the process that opened it */
    int handed;                   /* whether a file of its generation was handed out since its reader last let go */
    int* left;                    /* the locks of generations left whose files a reader still has */
    int left_count;
    int moves;                    /* how often what others wrote was marked again in the sweep under way */
    int64_t went;                 /* how many segments and files the last sweep let go of */
    int sweep;                    /* the lock one process at a time sweeps under, while this store does */
    Stamp began;                  /* when its sweep began, as the disk stamps a file */
    Table kept;                   /* what the sweep keeps, and where it lies */
    pid_t holder;                 /* the process whose own segment this is */
} Store;

X
r("/* A tier's first words, before","/* A moment, as the disk stamps a file made in it. */\ntypedef struct { int64_t s, ns; } Stamp;\n\n/* A tier's first words, before");
r("static void leases_kept(Store* s);\n","");
r("static int64_t segment_added(Store* s, const char* name, int own) {","static int64_t segment_added(Store* s, const char* name) {");
r("    g->own = own;\n","");
# walker
r("/* Every whole record of segment `i` not yet scanned, into the fresh table; a dead writer's torn tail cut. */",<<'X'."/* Every whole record of segment `i` not yet scanned, into the fresh table; a dead writer's torn tail cut. */");
/* The kind of the record at `*at` of `g`, and `*at` moved past it: -1 where no whole record begins there. */
static int64_t record_passed(const Segment* g, int64_t* at) {
    if (!g->map || *at + HEADER > g->length) return -1;
    int64_t n = word(g->map + *at), kind = word(g->map + *at + 8);
    int64_t end = *at + HEADER + (kind == OWN_FILE ? 0 : padded(n));
    if (n < 0 || kind < IN_SEGMENT || kind > SLOTS || end > g->length) return -1;
    *at = end;
    return kind;
}

/* The slot of the record of `kind` at `at` of segment `i`. */
static Slot record_slot(const Segment* g, int64_t i, int64_t at, int64_t kind) {
    return (Slot){ word(g->map + at + 16), word(g->map + at + 24), slot_at(i, at), kind == NAMED ? written_at(g, at) : 0 };
}

X
r("    segment_mapped(g);\n    g->seen = g->length;\n    if (g->length <= g->scanned","    segment_mapped(g);\n    if (g->length <= g->scanned");
cut("    int64_t at = g->scanned;\n    while (at + HEADER","    s->scanned_octets += at - g->scanned;",<<'X');
    int64_t at = g->scanned;
    for (int64_t start = at, kind; (kind = record_passed(g, &at)) >= 0; start = at)
        if (kind != SLOTS) table_put(&s->fresh, record_slot(g, i, start, kind));
X
$t=~s{        segment_mapped\(g\);\n        g->seen = g->length;\n}{        segment_mapped(g);\n}g;
r("   The map of one whose writer is gone is let go again, nothing in it read yet: it is mapped once something is.","   The map of one whose writer is gone is let go again where nothing in it was read yet: it is mapped once something is.");
r("    Segment* g = &s->segments[i];\n    g->gone = 0;\n    segment_fd_closed(g);\n","    Segment* g = &s->segments[i];\n    g->gone = 0;\n    if (i == s->writer) return segment_scanned(s, i, 0);\n    int read = g->map != NULL;\n    segment_fd_closed(g);\n");
r("    segment_fd_closed(g);\n    munmap((void*)g->map","    segment_fd_closed(g);\n    if (read) return;\n    munmap((void*)g->map");
r("    s->tiers = NULL;\n    s->tier_count = 0;\n}\n","    s->tiers = NULL;\n    s->tier_count = 0;\n}\n"); 
# generations replace stood..open
cut("/* `standing` locked `how`","/* The store held by this process:", do{ local $/; open my $g,'<','gen_open.c' or die; <$g> });
r("    s->holder = getpid();\n    if (s->writer >= 0) s->segments[s->writer].own = 0;\n    s->writer = -1;\n    s->lease = -1;\n}","    s->holder = getpid();\n    s->writer = -1;\n    s->sweep = -1;\n    s->left_count = 0;\n    if (standing_locked(s) != 0) generation_entered(s);\n}");
cut("/* The store held by this process:","static void held_here",<<'X');
/* The store held by this process: a forked child writes a segment of its own, never its parent's, and stands in its
   generation by a lock of its own, its parent standing there as it takes it. The parent's descriptors are forgotten,
   never closed: a core's fork closes them, and the number may name a file opened since. */
X
r("    flock(fd, LOCK_EX);\n    s->writer = (int)segment_added(s, name, 1);\n","    flock(fd, LOCK_EX);\n    if (carried(s, \"segments\", name) != 0) {\n        unlink(file);\n        close(fd);\n        return -1;\n    }\n    s->writer = (int)segment_added(s, name);\n");
cut("    for (int64_t at = 0; at + HEADER <= g->length;) {\n        int64_t n = word(g->map + at), kind = word(g->map + at + 8);\n        int64_t body = kind == OWN_FILE ? 0 : padded(n);\n        if (n < 0 || kind < IN_SEGMENT || kind > SLOTS || at + HEADER + body > g->length) break;\n        if (kind != SLOTS) {","    int64_t body = count * SLOT_WORDS",<<'X');
    for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
        if (kind == SLOTS) continue;
        if (count == room) {
            room *= 2;
            int64_t* grown = realloc(slots, (size_t)room * SLOT_WORDS * 8);
            if (!grown) { free(slots); return; }
            slots = grown;
        }
        Slot v = record_slot(g, 0, start, kind);
        memcpy(slots + count++ * SLOT_WORDS, &v, sizeof v);
    }
X
r('    snprintf(out, room, "%s/blobs/%016llx%016llx", s->dir,','    snprintf(out, room, "%s/%016llx%016llx", s->blobs_dir,');
r("    if (done != n || rename(staged, file) != 0) {\n        unlink(staged);\n        return -1;\n    }\n","    if (done != n || rename(staged, file) != 0) {\n        unlink(staged);\n        return -1;\n    }\n    if (carried(s, \"blobs\", strrchr(file, '/') + 1) != 0) return -1;\n");
r("/* (high, low) as a file of its own, named by the hash: written once where its octets lie in a segment, so placing a\n   blob twice is one file. 0;","/* (high, low) as a file of its own, named by the hash: written once where its octets lie in a segment, so placing a\n   blob twice is one file, which stands until this store's reader lets go or the store closes. 0;");
r("int64_t avra_engine_store_placed(void* p, int64_t high, int64_t low) {\n    Slot at;\n","int64_t avra_engine_store_placed(void* p, int64_t high, int64_t low) {\n    Slot at;\n    ((Store*)p)->handed = 1;\n");
cut("/* How many octets a sweep gathers of what","int64_t avra_engine_store_io_reads","");
cut("    if (s->standing >= 0 && s->standing_by == getpid()) close(s->standing);\n","    free(s->fresh.slots);",<<'X');
    if (s->standing >= 0 && s->standing_by == getpid()) close(s->standing);
    if (s->sweep >= 0 && s->holder == getpid()) close(s->sweep);
    tiers_closed(s);
    free(s->named);
    free(s->kept.slots);
    free(s->left);
X
r("    free(s->going);\n    free(s->aside);\n","");
cut("/* After a fork: the child","/* A TURN every store",do{ local $/; open my $g,'<','gen_sweep.c' or die; <$g> });
cut("    Table seen = { 0 };\n    int64_t lost = 0;","    free(seen.slots);\n    return lost;",<<'X');
    Table seen = { 0 };
    int64_t lost = 0;
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone) continue;
        segment_mapped(g);
        for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
            Slot v = record_slot(g, i, start, kind);
            Slot told;
            if (kind != OWN_FILE || probe(seen.slots, seen.capacity, v.high, v.low) || !found(s, v.high, v.low, &told)) continue;
            table_put(&seen, v);
            char file[1100];
            blob_path(s, v.high, v.low, file, sizeof file);
            lost += access(file, F_OK) != 0;
        }
    }
X
cut("/* The octets the store's files hold","/* A MEMORY STORE'S FILES",<<'X');
/* The octets the files of the current generation hold: its segments and its blobs' own files. */
int64_t avra_engine_store_octets(void* p) {
    Store* s = p;
    int64_t total = 0;
    for (int k = 0; k < 2; k++) {
        char dir[1024], file[1300];
        below(s, current(s), k ? "blobs" : "segments", dir, sizeof dir);
        DIR* d = opendir(dir);
        struct dirent* e;
        struct stat st;
        while (d && (e = readdir(d))) {
            snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
            if (e->d_name[0] != '.' && stat(file, &st) == 0) total += st.st_size;
        }
        if (d) closedir(d);
    }
    return total;
}

/* Whether the process that locked the file open at `fd` is gone: its lock is then taken here, and held. */
static int owner_gone(int fd) { return flock(fd, LOCK_EX | LOCK_NB) == 0; }

X
r("    return appended(s, high, low, NULL, n, OWN_FILE);","    /* Carried again once recorded: a sweep that ran whole between the two read the record of neither. */\n    return appended(s, high, low, NULL, n, OWN_FILE) == 0 ? carried(s, \"blobs\", strrchr(file, '/') + 1) : -1;");
r("/* How many big blobs the segments standing record whose file is gone: none in a whole store. Nothing is written. */","/* How many big blobs the store finds whose file is gone: none in a whole store. A record a sweep did not keep, in a segment\n   it linked, is found by none. Nothing is written. */");
r("#include <signal.h>\n","");
# scratch_removed moves up
my $i=index($t,"/* The directory `dir` gone, with the files it holds. */"); my $j=index($t,"/* Every directory this process still holds, gone as it exits. */"); my $sr=substr($t,$i,$j-$i); substr($t,$i,$j-$i)='';
$sr=~s/scratch_removed/dir_removed/g; $t=~s/scratch_removed\(/dir_removed(/g;
r("/* ── Tiers ── */","/* ── Generations ── */\n\n".$sr.do{ local $/; open my $g,'<','gen_base.c' or die; <$g> }."/* ── Tiers ── */");
cut("/* How long `g` is now","/* The segment's length taken again","");
open $h,">",$out; print $h $t;
