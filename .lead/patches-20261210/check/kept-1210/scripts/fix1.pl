sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("packages/std-syntax/src/tests/patterns_spec.av",
 'then "a pattern gathering more than once is found in each way it stands"', 'then "a pattern gathering more than once within a part of it is found once, the first way it stands"',
 '"0: f(a, b, c, b) head=a rest=c, b / 0: f(a, b, c, b) head=a, b, c rest="', '"0: f(a, b, c, b) rest=c, b head=a"');
ed("packages/std-avra/src/idioms.av", <<'A', <<'B');
            when {
                w == "(" -> calls.push(called(before))
                w == ")" -> { let _ = calls.pop() }
                w == name && before != "." && calls.any(it) -> { return true }
                _ -> {}
            }
A
            if w == name && before != "." && calls.any(it) { return true }
            if w == "(" { calls.push(called(before)) }
            if w == ")" { let _ = calls.pop() }
B
ed("packages/std-avra/src/dropped.av", "use \@std.syntax.{NULLABLE, SyntaxHead, SyntaxType}", "use \@std.syntax.{NULLABLE, SyntaxHead, SyntaxType, VOID}", "use layouts.{VOID}\n", "", "CLOSES_ROLE, avra_lowering}", "CLOSES_ROLE}", "use items.{AvraSaid, AvraVoice, voiced_at}", "use items.{AvraSaid, AvraVoice, avra_lowering, voiced_at}");
