# What moved since a library was laid, told three ways over random worlds: by every unit (as link/04), by file with ROWS (04b),
# and by file with no rows (the form 04b refuses). A world is file -> name -> object; a name has one home.
srand(shift // 1); my ($worlds,$apart,$simple,%seen)=(shift // 20000,0,0);
sub same { my ($a,$b)=@_; join(",",map{"$_=$a->{$_}"}sort keys %$a) eq join(",",map{"$_=$b->{$_}"}sort keys %$b) }
for (1..$worlds) {
  my (%home,%obj); for my $n (1..12) { next if rand()<.2; $home{$n}=int rand 4; $obj{$n}=int rand 3 }
  my %laid=(home=>{%home},obj=>{%obj}); my @kinds;
  for (1..1+int rand 5) {
    my $n=1+int rand 12; my $k=int rand 5; my $stands=exists $home{$n};
    if    ($k==0 && $stands) { delete $home{$n}; delete $obj{$n}; push @kinds,"deleted" }
    elsif ($k==1) { $home{$n}//=int rand 4; $obj{$n}=int rand 3; push @kinds,$stands?"changed":"written" }
    elsif ($k==2 && $stands) { $home{$n}=int rand 4; push @kinds,"home changed alone" }
    elsif ($k==3 && $stands) { $home{$n}=int rand 4; $obj{$n}=int rand 3; push @kinds,"moved and changed" }
    elsif ($k==4 && exists $laid{home}{$n}) { $home{$n}=$laid{home}{$n}; $obj{$n}=$laid{obj}{$n}; push @kinds,"taken back" }
  }
  $seen{$_}++ for @kinds;
  my %file=sub { my %f; $f{$_[0]{$_}}{$_}=$_[1]{$_} for keys %{$_[0]}; %f }->(\%home,\%obj);
  my %was =sub { my %f; $f{$_[0]{$_}}{$_}=$_[1]{$_} for keys %{$_[0]}; %f }->($laid{home},$laid{obj});
  my $whole=join " ",map { exists $laid{obj}{$_}?"$_ replaces":"$_ added" } grep { !exists $laid{obj}{$_} || $laid{obj}{$_}!=$obj{$_} } sort { $a<=>$b } keys %obj;
  my @open=grep { !same($file{$_},$was{$_}//{}) } keys %file;
  my $rows=join " ",map { exists $laid{obj}{$_}?"$_ replaces":"$_ added" } sort { $a<=>$b } grep { !exists $laid{obj}{$_} || $laid{obj}{$_}!=$obj{$_} } map { keys %{$file{$_}} } @open;
  my $plain=join " ",map { s/^(\d+) (\d+)$//; my($f,$n)=($1,$2); exists $was{$f}{$n}?"$n replaces":"$n added" } sort { (split / /,$a)[1]<=>(split / /,$b)[1] }
            map { my $f=$_; map {"$f $_"} grep { !exists $was{$f}{$_} || $was{$f}{$_}!=$file{$f}{$_} } keys %{$file{$f}} } @open;
  $apart++ if $whole ne $rows; $simple++ if $whole ne $plain;
}
print "$worlds worlds: by file with rows apart from every unit in $apart; with no rows, apart in $simple\n"; print "  $_: $seen{$_}\n" for sort keys %seen;
