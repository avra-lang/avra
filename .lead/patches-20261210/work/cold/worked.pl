# worked.pl <name> <logs>: the questions worked out and their own seconds: the reading of a program, its objects, and the most asked
my $name = shift; my (%n, %o); while (<>) { if (/^Q worked (\S*?):?([\w.]+)(?: .*?)? (\d+) (\d+) (\d+)$/) { $n{$2}++; $o{$2} += $5 / 1e6 } $real += $1 if /([\d.]+) real/; $u += $1 if /([\d.]+) user/ }
my ($q, $s); $q += $n{$_}, $s += $o{$_} for keys %n; my @t = (sort { $o{$b} <=> $o{$a} } keys %o)[0..6];
printf "%-34s %.1f s, %.1f user; %d questions; %s\n", $name, $real, $u, $q, join ", ", map { sprintf "%s %d %.1f s", $_, $n{$_}, $o{$_} } @t;
