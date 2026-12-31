use strict;
open my $h, '<', 'gena.c' or die; local $/; my $t = <$h>; close $h;
my $i = index($t, "/* Two opens finish what a sweep"); my $j = index($t, "/* One builder: opens, writes"); die unless $i > 0 && $j > $i;
substr($t, $i, $j - $i) = <<'X';
/* A writer held still at each step it takes while a whole sweep runs, then a sweep held still at each of its own while
   writers run whole: every blob a writer said it kept is found by the open after. */
static void write_some(Store* s, int64_t k) { put(s, k); bigput(s, k + 1); put(s, k + 2); bigput(s, k + 3); }
static int wrote_some(Store* s, int64_t k) { return has(s, k) && bighas(s, k + 1) && has(s, k + 2) && bighas(s, k + 3); }

static int held_still(const char* B) {
    int wrong = 0, ended[2] = { 0, 0 };
    for (int who = 0; who < 2; who++) for (int at = 1; at < 400 && !ended[who]; at++) {
        setup(B, "still");
        Store* w = avra_engine_store_open(D);
        write_some(w, 9000);
        int st;
        pid_t p = fork();
        if (!p) {
            /* The writer opens before the sweep, and so writes in the generation it lets go of. */
            Store* s = avra_engine_store_open(D);
            calls = 0;
            stop_at = at;
            if (who) _exit(sweep(s, 0, 1200) != 1);
            write_some(s, 7000);
            write_some(s, 7100);
            _exit(0);
        }
        waitpid(p, &st, WUNTRACED);
        int stopped = WIFSTOPPED(st);
        if (!stopped) ended[who] = at - 1;
        if (who) {
            write_some(w, 7000);
            Store* l = avra_engine_store_open(D);
            write_some(l, 7100);
            avra_engine_store_close(l);
        } else for (int k = 0; k < 2; k++) {
            Store* s = avra_engine_store_open(D);
            if (sweep(s, 0, 1200) != 1) printf("      at %d no sweep\n", at);
            avra_engine_store_close(s);
        }
        if (stopped) { kill(p, SIGCONT); waitpid(p, &st, 0); }
        Store* x = avra_engine_store_open(D);
        int r = st == 0 && wrote_some(x, 7000) && wrote_some(x, 7100) && wrote_some(x, 9000) && holds(x, 0, 1200) && !avra_engine_store_files_lost(x);
        if (!r) { wrong++; printf("      %s held at %d: wrong (ended %d, the writes %d %d %d, lost %lld)\n", who ? "sweep" : "writer", at, st, wrote_some(x, 7000), wrote_some(x, 7100), wrote_some(x, 9000), (long long)avra_engine_store_files_lost(x)); }
        avra_engine_store_close(x);
        avra_engine_store_close(w);
    }
    printf("a writer held at each of %d steps, a sweep at each of %d: %d wrong\n", ended[0], ended[1], wrong);
    return wrong != 0 || !ended[0] || !ended[1];
}

X
$t =~ s/owed_twice\(v/held_still(v/;
$t =~ s/static long calls, die_at = -1;\nstatic void step\(void\) \{ if \(\+\+calls == die_at\) _exit\(9\); \}/#include <signal.h>\nstatic long calls, die_at = -1, stop_at = -1;\nstatic void step(void) { calls++; if (calls == die_at) _exit(9); if (calls == stop_at) raise(SIGSTOP); }/ or die;
$t =~ s/(static int h_symlink.*?\n)/$1static ssize_t h_readlink(const char* a, char* b, size_t n) { step(); return readlink(a, b, n); }\nstatic ssize_t h_write(int fd, const void* b, size_t n) { step(); return write(fd, b, n); }\n/ or die;
$t =~ s/(#define symlink h_symlink\n)/$1#define readlink h_readlink\n#define write h_write\n/ or die;
$t =~ s/(#undef symlink\n)/$1#undef readlink\n#undef write\n/ or die;
open $h, '>', 'gena.c' or die; print $h $t;
