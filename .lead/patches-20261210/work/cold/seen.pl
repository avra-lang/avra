# seen.pl <tree.txt> <step s>: CPU used and processes running, a stretch of time at a time, by depth below the asker
my ($f,$step)=@ARGV; open F,$f; my (%last,%cpu,%live,%names,%born); my $t0=0;
while(<F>){ my ($t,$d,$pid,$pp,$time,$rss,$st,$c)=split; next unless defined $c; my ($m,$s)=$time=~/(\d+):([\d.]+)/; my $v=$m*60+$s;
 my $b=int($t/$step); my $k=$d==0?"asker":($c=~/clang|ld/?"clang":"d$d"); my $inc=$v-($last{$pid}//0); $last{$pid}=$v; $cpu{$b}{$k}+=$inc; $tot{$k}+=$inc; $n{$b}{$t}++ if $st=~/^R/; $looks{$b}{$t}=1; $born{$b}{$pid}=1 unless $seen{$pid}++; $rss{$b}{$t}+=$rss/1024;}
my @k=sort keys %tot; print join("\t","from",@k,"cpu/s","new"),"\n";
for my $b (sort {$a<=>$b} keys %cpu){ my $s=0; $s+=$_ for values %{$cpu{$b}}; printf "%d\t%s\t%.2f\t%d\t%d MB\n",$b*$step,join("\t",map {sprintf "%.1f",$cpu{$b}{$_}//0} @k),$s/$step,scalar keys %{$born{$b}//{}}, (sort {$b<=>$a} values %{$rss{$b}})[0]}
print join("  ",map {sprintf "%s %.1f",$_,$tot{$_}} @k),"\n";
