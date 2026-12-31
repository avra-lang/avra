# grab.pl <units dir> <to>: each bitcode staged there linked to <to> before it is let go; ends where <to>/stop stands
my ($from, $to) = @ARGV; mkdir $to; my %seen; my $n = 0;
while (!-e "$to/stop") {
  if (opendir(my $d, $from)) { for (readdir $d) { next unless /\.bc$/; next if $seen{$_}; last if $ARGV[3] && $n >= $ARGV[3]; if (link("$from/$_", "$to/$_")) { $seen{$_} = 1; $n++ } } closedir $d }
  select undef, undef, undef, ($ARGV[2] || 0.0005);
}
print "grabbed $n\n";
