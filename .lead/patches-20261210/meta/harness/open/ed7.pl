undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('   says it holds it. */
static void gathered_kept(Store* s) {','   says it holds it. 0, or -1 where the disk refused the tier: what was gathered stays. */
static int gathered_kept(Store* s) {');
r('(tier_merged(s, 0) != 0 || tier_kept(s) != 0)) return;','(tier_merged(s, 0) != 0 || tier_kept(s) != 0)) return -1;');
r('        g->scanned = g->covered;
        g->settled = 0;
    }
}','        g->scanned = g->covered;
        g->settled = 0;
    }
    return 0;
}');
r('    int turn = -1;
    for (int64_t i = 0; i < s->count; i++) {
        if (s->segments[i].settled) continue;
        segment_met(s, i);
        if (s->fresh.used < RECORDS_AT_ONCE) continue;
        if (turn < 0) turn = merging(s, LOCK_EX);
        gathered_kept(s);
    }
    if (turn >= 0) close(turn);
    scanned_kept(s);','    int turn = -1, refused = 0;
    for (int64_t i = 0; i < s->count; i++) {
        if (s->segments[i].settled) continue;
        segment_met(s, i);
        if (refused || s->fresh.used < RECORDS_AT_ONCE) continue;
        if (turn < 0) turn = merging(s, LOCK_EX);
        refused = gathered_kept(s) != 0;
    }
    if (turn >= 0) close(turn);
    if (!refused) scanned_kept(s);');
r('   that waits for nobody, looks that no segment was made or grew since the sweep last marked, puts at most `HOLD_MOST` things aside,
   and shares it again, so a store that opens waits for one hold and no longer; what was put aside is let go after it. All else — marking, writing again
   what is kept, the index — is done','   that waits for nobody, looks that no segment was made or grew since the sweep last marked, puts at most `HOLD_MOST`
   things aside, and shares it again, so a store that opens waits for one hold and no longer; what was put aside is let
   go after it. All else — marking, writing again what is kept, the index — is done');
r('   The map of one whose writer is gone is let go again, nothing in it read yet: it is mapped once something is. A segment that cannot be opened is as one gone, until a refresh opens it. */','   The map of one whose writer is gone is let go again, nothing in it read yet: it is mapped once something is. A segment
   that cannot be opened is as one gone, until a refresh opens it. */');
r('   and not over twice as long as it has grown with those before. How many slots and covers they hold with what was scanned, and the largest table. */','   and not over twice as long as it has grown with those before. How many slots they hold with what was scanned, and the
   largest table. */');
print;
