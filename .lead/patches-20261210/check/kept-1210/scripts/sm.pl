# self and inclusive samples by name on the main thread of a macOS `sample` file
my (%self,%incl,@st,$on); my $tot;
while(<>){ if(/main-thread/){$on=1; next} if($on && /^\s+\d+ Thread_/){last} last if /^Total number/; next unless $on;
 next unless /^([ +!:|]*)(\d+) (.+?)\s+\(in /; my($d,$n,$f)=(length $1,$2,$3); $tot||=$n;
 while(@st && $st[-1][0]>=$d){ my $p=pop @st; $self{$p->[2]}+=$p->[1]-$p->[3]; }
 $st[-1][3]+=$n if @st; $incl{$f}+=$n unless grep {$_->[2] eq $f} @st; push @st,[$d,$n,$f,0]; }
while(@st){my $p=pop @st; $self{$p->[2]}+=$p->[1]-$p->[3];}
print "total $tot\nSELF\n"; my $i=0; for(sort{$self{$b}<=>$self{$a}}keys %self){printf "%5d %s\n",$self{$_},substr($_,0,130); last if ++$i>22}
print "INCL\n"; $i=0; for(sort{$incl{$b}<=>$incl{$a}}keys %incl){next if $incl{$_}>$tot*0.97; printf "%5d %s\n",$incl{$_},substr($_,0,150); last if ++$i>70}
