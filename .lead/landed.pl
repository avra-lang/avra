# for each patch: share of its added code lines that stand in pipeline-rebuild's version of the same file, or anywhere in packages
use strict; my %all; 
open my $g,"git grep -hI '' pipeline-rebuild -- packages docs tools runtime Makefile |"; while(<$g>){chomp;s/^\s+|\s+$//g;$all{$_}=1 if length>12} close $g;
for my $p (@ARGV){ open my $f,$p or next; my($n,$h)=(0,0); my @m; while(<$f>){ next unless /^\+(?!\+\+)(.*)/; my $l=$1; $l=~s/^\s+|\s+$//g; next if length($l)<=12; $n++; if($all{$l}){$h++}else{push @m,$l} } next unless $n; printf "%3d%% %5d %s\n",100*$h/$n,$n,$p; }
