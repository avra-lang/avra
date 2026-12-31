sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("packages/std-avra/src/tests/package_spec.av",
"clean — laws_placed, names, names","clean — laws_placed",
"keeps `f` private — laws_placed, names","keeps `f` private — laws_placed",
"expected \\\")\\\" — laws_placed, names","expected \\\")\\\" — laws_placed",
"`h` is not defined / clean — laws_placed, names","`h` is not defined / clean — laws_placed, module_names",
'        let one = "fn one() -> int { 1 }\n"
        let _ = woken(ctx.engine, one)','        let one = "fn one() -> int { 1 }\n"
        let last = "fn last() -> int { 4 }\n"
        let _ = woken(ctx.engine, "${one}${last}")',
'"${one}fn quiet() -> int { 2 }\n")','"${one}fn quiet() -> int { 2 }\n${last}")',
'"${one}fn extra() -> int { 3 }\n")','"${one}fn extra() -> int { 3 }\n${last}")',
'let gone = woken(ctx.engine, one)','let gone = woken(ctx.engine, "${one}${last}")',
'"2 judged, 2 lowered", "1 judged, 1 lowered", "1 0 1"','"2 judged, 2 lowered", "0 judged, 0 lowered", "1 0 1"');
