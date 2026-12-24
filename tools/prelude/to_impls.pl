# usage: perl toimpl.pl KIND OWNER < file  (KIND: verbs|props|statics)
my ($kind, $owner) = @ARGV;
local $/; my $t = <STDIN>;
my @lines = split /\n/, $t, -1;
my (@head, @items); my $pending = ""; my $i = 0;
# module doc lines first
while ($i < @lines && $lines[$i] =~ m{^(//!|use |\s*$)}) { push @head, $lines[$i++]; }
while ($i < @lines) {
  my $l = $lines[$i];
  if ($l =~ /^\s*$/) { $i++; next; }
  if ($l =~ m{^(///|@)}) { $pending .= "$l\n"; $i++; next; }
  if ($l =~ /^fn /) {
    my $text = $l; my $depth = () = $l =~ /\{/g; $depth -= () = $l =~ /\}/g; $i++;
    while ($depth > 0) { my $n = $lines[$i++]; $text .= "\n$n"; $depth += () = $n =~ /\{/g; $depth -= () = $n =~ /\}/g; }
    push @items, [$pending, $text]; $pending = ""; next;
  }
  die "unexpected: $l\n";
}
my (%blocks, @order);
for my $it (@items) {
  my ($pre, $text) = @$it;
  $text =~ /^fn (\w+)(?:<([^>(]*)>)?\((.*)$/s or die "bad fn: $text\n";
  my ($name, $tps, $rest) = ($1, $2 // "", $3);
  my ($recv, $rtype, $mut, $after);
  if ($kind eq "statics") { $rtype = $owner; $after = $rest; }
  else {
    # first param up to top-level comma or ')'
    my $d = 0; my $k = 0;
    for ($k = 0; $k < length $rest; $k++) { my $c = substr($rest,$k,1); $d++ if $c =~ /[<(]/; $d-- if $c =~ /[>)]/ && $d > 0 || ($c eq ')' && $d == 0 && last); last if $c eq ',' && $d == 0; }
    my $first = substr($rest, 0, $k); my $tail = substr($rest, $k);
    $tail =~ s/^,\s*//;
    $first =~ /^(mut\s+)?(\w+):\s*(.*)$/ or die "bad recv: $first\n";
    ($mut, $recv, $rtype) = ($1, $2, $3);
    $after = $tail;
  }
  my @rwords = $rtype =~ /\b([A-Z]\w*|\w+)\b/g;
  my %rw = map { $_ => 1 } @rwords;
  my @own = grep { my $p = $_; $p =~ s/^\s+|\s+$//g; !$rw{$p} } split /,/, $tps;
  @own = map { s/^\s+|\s+$//gr } @own;
  my $sig = "fn $name" . (@own ? "<" . join(", ", @own) . ">" : "") . "(" . $after;
  if (defined $recv) { $sig =~ s/\b\Q$recv\E\b(?!:)/self/g; }
  $sig = "static $sig" if $kind eq "statics";
  $sig = "mut $sig" if $mut;
  my $marks = $pre; $marks .= "\@property\n" if $kind eq "props";
  my $body = join "\n", map { "    $_" } split /\n/, ($marks . $sig);
  push @order, $rtype unless exists $blocks{$rtype};
  push @{$blocks{$rtype}}, $body;
}
print join("\n", @head), "\n\n" if @head;
print join("\n\n", map { "impl $_ {\n" . join("\n", @{$blocks{$_}}) . "\n}" } @order), "\n";
