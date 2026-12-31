use strict; sub slurp{ open my $h,'<',$_[0] or die $_[0]; local $/; <$h> } sub put{ open my $h,'>',$_[0] or die; print $h $_[1] }
my $b=slurp('gen_base.c'); my $o=slurp('gen_open.c'); my $w=slurp('gen_sweep.c');
sub cut { my($t,$a,$e,$new)=@_; my $i=index($$t,$a); $i>=0 or die "no <<$a>>"; my $j=$e eq '' ? length $$t : index($$t,$e,$i); $j>$i or die "no end <<$e>>"; substr($$t,$i,$j-$i)=$new }
cut(\$b,"/* What a generation owes","static int before","");
cut(\$b,"/* The generation `current` names",'/* The hash a blob',<<'X');
/* The generation `name` says: `current`, or `next`, the one a sweep is about to make so. 0 where it says none. */
static int64_t generation_named(const Store* s, const char* name) {
    char at[1100], to[64];
    snprintf(at, sizeof at, "%s/%s", s->dir, name);
    ssize_t n = readlink(at, to, sizeof to - 1);
    if (n < 2 || to[0] != 'g') return 0;
    to[n] = 0;
    return strtoll(to + 1, NULL, 10);
}

static int64_t current(const Store* s) { return generation_named(s, "current"); }

/* `name` made to say generation `n`, where it said none: 0, or -1. */
static int generation_told(const Store* s, const char* name, int64_t n) {
    char at[1100], to[64];
    snprintf(at, sizeof at, "%s/%s", s->dir, name);
    snprintf(to, sizeof to, "g%lld", (long long)n);
    return symlink(to, at);
}

/* A file of generation `from` linked in `to`: 0 where it is there, or where either is gone; -1 where the disk refused. */
static int linked(const Store* s, int64_t from, int64_t to, const char* kind, const char* name) {
    char at[1300], as[1300], what[200];
    snprintf(what, sizeof what, "%s/%s", kind, name);
    below(s, from, what, at, sizeof at);
    below(s, to, what, as, sizeof as);
    return access(as, F_OK) == 0 || link(at, as) == 0 || errno == EEXIST || errno == ENOENT ? 0 : -1;
}

/* A file this store made in its generation linked in the one that is current and the one about to be, until both are
   read and neither is new: what is recorded after is recorded of a file each holds. 0, or -1 where the disk refused. */
static int carried(const Store* s, const char* kind, const char* name) {
    for (int64_t in[2] = { s->generation, s->generation };;) {
        int64_t next = generation_named(s, "next"), now = current(s);
        if ((!next || next == s->generation || next == in[0]) && (now == s->generation || now == in[0] || now == in[1])) return 0;
        if (linked(s, s->generation, now, kind, name) != 0) return -1;
        if (next && linked(s, s->generation, next, kind, name) != 0) return -1;
        in[0] = next ? next : now;
        in[1] = now;
    }
}

X
$b =~ s/0, or -1 where it is gone, or held alone by who lets go of it — never\n   waited for, since another is current by then\./0, or -1 where it is gone, or held alone by who lets go of it:\n   never waited for, since another is current by then./;
# open
cut(\$o,"/* What this store's generation owes","/* This store standing in the generation that is current, all","");
$o =~ s/all it holds known, and what that owes the one before paid\.\n/all it holds known.\n/ or die 1;
$o =~ s/    Owed o;\n    standing_taken/    standing_taken/ or die 2;
$o =~ s/    int owes = owed_read.*?\n// or die 3;
cut(\$o,"    if (owes && ","    segments_met(s);","");
$o =~ s/            snprintf\(old, sizeof old, "%s\/current", s->dir\);\n            int made = symlink\("g1", old\);\n            \(void\)made;\n            below\(s, 0, "segments", old, sizeof old\);\n/            generation_told(s, "current", 1);\n/ or die 4;
# sweep
cut(\$w,"    char file[1100];\n    below(s, s->generation, \"owed\"","    int64_t* all","    char file[1100];\n    if (!s->generation) return;\n    snprintf(file, sizeof file, \"%s/next\", s->dir);\n    unlink(file);\n");
cut(\$w,"/* A file of `n` octets","/* Now, as the disk stamps","");
$w =~ s/    if \(!s->generation && first_generation.*?\n    \}\n//s or die 5;
$w =~ s/1; 0 where another process sweeps, or where a store from\n   before generations stands open\. \*\//1; 0 where another process sweeps. *\// or die 6;
put('gen_base.c',$b); put('gen_open.c',$o); put('gen_sweep.c',$w);
