use strict; use Time::HiRes 'time'; $|=1;
# every token of every construct: deleted, doubled, swapped with the next, replaced by a keyword; one line a case
my $dir="$ENV{HOME}/.avra/par-red"; my %c=(
 fn=>['fn f(a: int) -> int { a }',"println(\"\${f(1)}\")"], type=>['type T = { a: int }',"let t = T { a: 1 }\nprintln(\"\${t.a}\")"],
 enum=>['enum E { A B(n: int) }',"let e = E.B(1)\nprintln(\"x\")"], trait=>['trait Tr { fn m() -> int }',"println(\"x\")"],
 impl=>['impl T { fn m() -> int { self.a } }',"type T = { a: int }\nprintln(\"\${T { a: 1 }.m()}\")"], const=>['const C: int = 1',"println(\"\${C}\")"],
 let=>['let b: int = 1',"println(\"\${b}\")"], use=>['use @std.text.{repeat}',"println(repeat(\"x\", 2))"],
 match=>['let m = match n { 1 -> 2, _ -> 3 }',"println(\"\${m}\")"]);
my ($only,$budget,$mode)=@ARGV; my $sep=" "; my $t0=time; my %done; if(open my $h,'<',"$dir/red-$mode.tsv"){ while(<$h>){ my @f=split /\t/; $done{"$f[0]\t$f[4]"}=1 } }
open my $out,'>>',"$dir/red-$mode.tsv"; $out->autoflush(1);
for my $k ($only eq 'all' ? qw(fn type enum trait impl const let use match) : $only){ my($line,$rest)=@{$c{$k}}; my $pre=$k eq 'match'?"let n = 1\n":"";
 $sep= $k eq "use" ? "" : " "; my @t=$line=~/(?:->|\.\{|"[^"]*"|\@?\w+|\S)/g; @t=("use ",@t[1..$#t]) if $k eq "use"; $line=join($sep,@t); my %seen;
 for my $i(0..$#t){ my @v=(['delete',join($sep,@t[0..$i-1],@t[$i+1..$#t])],['double',join($sep,@t[0..$i],$t[$i],@t[$i+1..$#t])],['keyword',join($sep,@t[0..$i-1],'match',@t[$i+1..$#t])]);
  push @v,['swap',join($sep,@t[0..$i-1],$t[$i+1],$t[$i],@t[$i+2..$#t])] if $i<$#t;
  for(@v){ my($op,$s)=@$_; next if $s eq $line || $seen{$s}++ || $done{"$k\t$s"}; if(time-$t0>$budget){ print "MORE\n"; exit }
   open my $m,'>',"$dir/src/main.av"; print $m "$pre$s\n\n".($mode eq "called"?$rest:"println(\"x\")")."\n"; close $m; my $a=time; my $o=`sh $ENV{HOME}/.avra/par-run.sh $dir 2>&1`; my $rc=$?>>8; my $d=time-$a;
   my @l=grep{/\S/ && !/^\s+help/}split /\n/,$o; my $why= $rc==124?'TIMEOUT': $rc==0?'ACCEPTED': $o=~/^avra: |Segmentation|Abort|Trace|signal/m || $rc>2?'TRAP':'refused'; my $at=grep{/main\.av:\d/}@l; (my $f=$l[0]//'')=~s/par-red\/src\///;
   $f=~s/\t/ /g; print $out join("\t",$k,$why,$op,$t[$i]=~s/^\s+//r,$s,scalar(@l),substr($f,0,170),sprintf('%.1f',$d)),"\n"; } } }
print "DONE\n";
