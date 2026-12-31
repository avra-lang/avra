# homes.pl <packages> <modules...>: each module beside the number of the file that declares the fn it defines, in order of file; said last: how many files, and how many fns no file was found for
use File::Find; my $root = shift; my (%fn, %rcv);
find(sub { return unless /\.av$/ && $File::Find::name !~ m{/tests/}; my $f = $File::Find::name; (my $q = $f) =~ s{^\Q$root\E/}{}; $q =~ s{/.*}{}; $q =~ s/^std-/std./; open my $h, "<", $_; my $in = "";
  while (<$h>) { $in = $1 if /^impl(?:<[^>]*>)? (?:\w+(?:<.*?>)? for )?(\w+)/; $in = $1 if /^(?:export )?(?:syntax|type|enum|component) (\w+)/; $fn{"$q $2"}{$f} = 1, $rcv{"$q " . ($1 ? $in : "") . " $2"} = $f if /^(\s*)(?:export |mut |static |once |extern )*fn (\w+)/; $fn{"$q $1"}{$f} = 1 if /^(?:export )?(?:syntax|const|type|enum) (\w+)/ } }, grep { -d } glob "$root/*/src");
my (@rows, $lost); for my $m (@ARGV) { my ($s) = `/opt/homebrew/opt/llvm/bin/llvm-nm --defined-only --extern-only --format=just-symbols "$m"` =~ /(\S+)\s*$/; $s =~ s/\$([0-9A-F]{2})/chr hex $1/ge; $s =~ s/^_?av_//; my $whole = $s; $s =~ s/~.*//; 1 while $s =~ s/<[^<>]*>//; 
  my ($name, $pkg, $dir, $meth) = $s =~ m{^(\w+)(?:@@?([\w.]+)/([\w/]*))?(?:::(\w+))?}; $pkg //= "std.prelude"; $meth //= ""; my $f = $meth ? ($rcv{"$pkg $name $meth"} // (sort keys %{$fn{"$pkg $meth"} || {}})[0]) : ($rcv{"$pkg  $name"} // (sort keys %{$fn{"$pkg $name"} || {}})[0]);
  $lost++ unless $f; push @rows, [$f // "$pkg?", $whole, $m] }
my (%n, %c); for (sort { $a->[0] cmp $b->[0] || $a->[1] cmp $b->[1] } @rows) { my $g = $n{$_->[0]} //= keys %n; $c{$_->[0]}++; print "$_->[2] $g $_->[0] $_->[1]\n" }
print STDERR scalar(@rows), " units of ", scalar(keys %n), " files, ", $lost + 0, " placed by package alone\n"; 
