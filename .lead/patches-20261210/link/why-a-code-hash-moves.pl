# The shortest chain of names from each question given to a fn, over the objects the program links: who names whom.
my $at="$ENV{HOME}/.avra/link-lane/image-edit/packages/avra3/build"; open U,"$at/avra3.units"; chomp(my @u=<U>); open O,"$at/avra3.objects"; chomp(my @o=<O>); s/"//g for @o;
my (%refs,%def); my %unit=map{$_=>1}@u; my %path; for my $i (0..$#o){ $path{$o[$i]}=$u[$i]//"main" }
sub plain { my $s=shift; $s=~s/^_//; $s=~s/^av_//; $s=~s/\$([0-9A-F]{2})/chr hex $1/ge; $s }
my @files=@o; while (my @some=splice @files,0,300) { my $of; open N,"-|","nm",@some; while(<N>){ chomp; if(/^(\/.*):$/){ $of=$path{$1}; next } next unless /(?:\s|^)([A-Za-z]) (_av_\S+)$/; my ($k,$s)=($1,plain($2)); $k eq "U" ? ($refs{$of}{$s}=1) : ($def{$s}=$of) } close N }
for my $to ("linked\@avra3/") { for my $from (@ARGV) { my %from=($from=>undef); my @q=($from); while (defined(my $n=shift @q)) { last if $n eq $to; for my $r (sort keys %{$refs{$n}}) { my $m=$def{$r}//$r; next if exists $from{$m}; $from{$m}=$n; push @q,$m } }
 if (!exists $from{$to}) { print "$from: no chain, ",scalar(keys %from)," reached\n"; next } my @c; for (my $n=$to;defined $n;$n=$from{$n}) { unshift @c,$n } print join("\n   -> ",@c),"\n"; } }
# how much each question reaches with the one edge to default_engine's registry cut
my ($cut)=grep { /^definitions\@\@std\.engine/ } keys %refs; print "cut: $cut\n"; my @qs=grep { m{_coded\@[^~]*$} } @u; my ($with,$without)=(0,0);
for my $gone (0,1) { my $n=0; my @sizes; for my $q (@qs) { my $f=$q; my %s=($f=>1); my @t=($f); while(defined(my $x=pop @t)){ next if $gone && $x eq $cut; for (keys %{$refs{$x}}){ my $m=$def{$_}//$_; $s{$m}++ or push @t,$m } } push @sizes,scalar keys %s; $n++ if $s{"linked\@avra3/"} } @sizes=sort{$a<=>$b}@sizes; print $gone?"edge cut":"as it is",": ",scalar(@qs)," questions, $n reach image.av's `linked`; units reached, half under $sizes[$#sizes/2], most $sizes[-1]\n" }
