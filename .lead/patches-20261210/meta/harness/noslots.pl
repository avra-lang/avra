# g.c -> g2.c: a closing store writes a tier of what it knows past the others, in place of slots at its segment's end.
use strict;
my ($in, $out) = @ARGV; open my $h, '<', $in or die; local $/; my $t = <$h>; close $h;
sub r { my ($a, $b) = @_; my $n = () = $t =~ /\Q$a\E/g; $n == 1 or die "$n of <<$a>>"; my $i = index($t, $a); substr($t, $i, length $a) = $b }
sub cut { my ($a, $e, $new) = @_; my $i = index($t, $a); $i >= 0 or die "no <<$a>>"; my $j = index($t, $e, $i); $j > $i or die "no end <<$e>>"; substr($t, $i, $j - $i) = $new }
cut("/* A SEALED SEGMENT ends in its slots", "/* How many records no tier covers", "/* A segment an older compiler wrote may end in a record of kind SLOTS, which says nothing its records do not. */\n\n");
cut("/* A segment read through a window", "/* The kind of the record at `*at`", "");
r("    if (g->length <= g->scanned || sealed_read(s, i)) return;\n", "    if (g->length <= g->scanned) return;\n");
cut("/* This store's own segment sealed — its slots", "/* Every store a process holds its own segment in", <<'X');
/* What this store knows past the tiers made one as its process leaves it, its own segment told as ended: the next open
   reads no record of it. One killed before this leaves a segment read by its records. */
static void own_sealed(Store* s) {
    if (s->holder != getpid() || s->writer < 0) return;
    Segment* g = &s->segments[s->writer];
    segment_mapped(g);
    g->settled = g->scanned == g->length;
    s->writer = -1;
    if (tier_merged(s, 0) == 0) tier_kept(s);
}

X
$t =~ s/int64_t capacity = 1024;\n    while \(n \* 8/int64_t capacity = 16;\n    while (n * 8/ or die;
$t =~ s/    \*capacity = 1024;\n/    *capacity = 16;\n/ or die;
open $h, '>', $out or die; print $h $t;
