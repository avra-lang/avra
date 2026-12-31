#!/bin/sh
# grow.sh <sizes…>: a program of N definitions built cold over a store of its own, then one body edited: each question
# family's own time by size, so what grows faster than the program is seen. The rule of `wisp2 scaling`, with an edit beside it.
G=$HOME/.avra/growth; . $HOME/.avra/warm-lane/env9.sh; export AVRA_STD=$HOME/projects/tristanMatthias/avra/packages NO_COLOR=1; cd "$G" || exit 1
B=${B:-$HOME/.avra/shared-builder}
for n in "$@"; do d=$G/p$n; mkdir -p $d/src $d/store; find $d/store -type f -delete; find $d/build $d/.avra-cache -type f -delete 2>/dev/null
  printf '[package]\nname = "scaled"\nversion = "0.0.1"\n\n[bin]\nname = "scaled"\npath = "src/main.av"\n' > $d/avra.toml
  perl -e 'my $n=shift; print "fn f0<T>(xs: List<T>) -> int { xs.length }\n\n"; for (1..$n-1) { print "fn f$_<T>(xs: List<T>) -> int { [x for x in xs].length + f".($_-1)."(xs) }\n\n" } print "if f".($n-1)."([1, 2, 3]) > 0 { println(\"built\") }\n"' $n > $d/src/main.av
  export AVRA_MACHINE_STORE_DIR=$d/store AVRA_ENGINE_TRACE=1
  for k in cold first edit; do
    [ $k = first ] && perl -pi -e 's/\+ f49\(xs\)/+ 1 + f49(xs)/' $d/src/main.av
    [ $k = edit ] && perl -pi -e 's/\+ f49\(xs\)/+ 1 + f49(xs)/' $d/src/main.av
    /usr/bin/time -l $B $d 2> $G/$k.$n > $G/$k.$n.out || { echo "$k $n DID NOT BUILD"; grep -v "^Q " $G/$k.$n | head -5 | cut -c1-200; }
    echo "$k $n: $(awk '/ real /{print $1" s"} /peak memory/{print int($1/1048576)" MB"}' $G/$k.$n | tr '\n' ' ') worked $(grep -c '^Q worked' $G/$k.$n)"; done
  find $d/store -type f -delete; done
perl -e 'my ($k,@n)=@ARGV; for my $k (qw(cold edit)) { my (%t,%c); for my $n (@n) { open my $f,"<","$k.$n"; while(<$f>){ next unless /^Q worked /; my @w=split; my $q=(split /:/,$w[2])[-1]; $t{$q}{$n}+=$w[5]; $c{$q}{$n}++ } }
 print "\n$k: own ms by size (times worked)\n"; my $l=$n[-1]; my $i=0; for my $q (sort { ($t{$b}{$l}//0) <=> ($t{$a}{$l}//0) } keys %t) { last if $i++ >= 22; printf "  %-34s %s  x%.1f\n", $q, join(" ", map { sprintf "%8.1f (%d)", ($t{$q}{$_}//0)/1000, $c{$q}{$_}//0 } @n), ($t{$q}{$l}//0)/(($t{$q}{$n[-2]}//0)||1) } }' x "$@"
