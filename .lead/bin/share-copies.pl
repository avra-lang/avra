#!/usr/bin/perl
# share-copies.pl [--do]: identical files of 1 MB and more under the lanes' folders, held once on disk: each copy is
# replaced by an APFS clone of the first, its bytes, mode and times as they were. Without --do it only says what it
# would share. SHARE_ROOTS names other folders, SHARE_OLDER the least age in seconds. Never a store, a .git, a link, or a file younger than an hour. A clone not used is moved to the aside folder.
use strict; use warnings; use File::Find; use Digest::SHA; use Time::HiRes 'utime';
my $do = @ARGV && $ARGV[0] eq '--do'; my $h = $ENV{HOME};
my $aside = "$h/.avra/aside"; mkdir $aside; my $k = 0;
sub aside { my $t = shift; rename $t, "$aside/unused.$$." . $k++ if -e $t }
my %size;
my $old = $ENV{SHARE_OLDER} // 3600;
for my $root ($ENV{SHARE_ROOTS} ? glob($ENV{SHARE_ROOTS}) : glob("$h/.avra/*")) {
  next if $root =~ m{/(shared-store|shared-builder|front|cache|aside)$} or -l $root or !-d $root;
  find({ no_chdir => 1, wanted => sub {
    if (-d $_ && m{/(\.git|engine3|node_modules|[a-z0-9-]*store[a-z0-9-]*)$}) { $File::Find::prune = 1; return }
    my @s = lstat $_ or return;
    return unless -f _ && $s[7] >= 1e6 && time - $s[9] > $old && $s[3] == 1;
    push @{ $size{$s[7]} }, $_ } }, $root);
}
my ($n, $mb) = (0, 0); my %first;
for my $z (sort { $b <=> $a } keys %size) {
  my @f = @{ $size{$z} }; next if @f < 2;
  for my $f (@f) {
    my $d = eval { Digest::SHA->new(1)->addfile($f, 'b')->hexdigest } or next;
    my $o = $first{"$z $d"} //= $f; next if $o eq $f;
    if ($do) {
      my @s = stat $f or next; my $t = "$f.sharing$$";
      system('cp', '-cp', $o, $t) == 0 or do { aside($t); next };
      chmod $s[2] & 07777, $t; utime $s[8], $s[9], $t;
      my @now = stat $f; if (!@now || $now[9] != $s[9] || $now[7] != $s[7]) { aside($t); next }
      rename $t, $f or do { aside($t); next };
    }
    $n++; $mb += $z / 1048576;
  }
}
printf "%s %d copies, %d MB counted whole (some may be clones already)\n", $do ? "SHARED" : "WOULD SHARE", $n, $mb;
