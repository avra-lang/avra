undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('    if (s->standing < 0 || stood(s, LOCK_EX | LOCK_NB) != 0) {
        if (s->standing >= 0) stood(s, LOCK_SH);
        return STANDS;
    }
    int64_t began','    /* What the hold is to let go of opened before it, so that nothing waits for the disk in it. */
    int64_t next = doomed_after(s, 0);
    for (int n = 0; n < HOLD_MOST && next >= 0; n++, next = doomed_after(s, next + 1)) segment_fd(&s->segments[next]);
    if (s->standing < 0 || stood(s, LOCK_EX | LOCK_NB) != 0) {
        if (s->standing >= 0) stood(s, LOCK_SH);
        return STANDS;
    }
    int64_t began');
print;
