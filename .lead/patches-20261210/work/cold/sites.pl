# sites.pl: of the pushes in the sample, how many go into a box this same body sized by a constant
my (%s, %n, $f, %made); 
while (<STDIN>) { if (/^define/) { $avail = /available_externally/; %made = (); %cnt = () }
  if (/(%\S+) = .*call ptr \@(avra_array_sized\w*|avra_array_framed)\((.*?)\)/) { my ($r,$w,$a)=($1,$2,$3); $made{$r} = ($a =~ /i64 (?:noundef )?(\d+)$/) ? "$w const" : "$w var"; $n{$made{$r}}++ }
  if (/call \S+ \@(avra_array_push\w*)\(ptr (?:\S+ )*?(%[^\s,]+),/) { my $k = $made{$2} // "another box"; $s{"$1 -> $k"}++; $avail{$avail ? "carried" : "own"}++ } }
print "$s{$_}\t$_\n" for sort { $s{$b} <=> $s{$a} } keys %s; print "made $n{$_}\t$_\n" for sort keys %n; print "$_ $avail{$_}\n" for keys %avail;
