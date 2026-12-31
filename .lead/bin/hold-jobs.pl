# Holds the job lock of every store under ~/.avra while it lives, new ones within 5 s, so no compaction starts (avra-8sb5.10.270).
use Fcntl ':flock';
my %held; $| = 1;
while (1) {
  for my $s (glob("$ENV{HOME}/.avra/*store* $ENV{HOME}/.avra/*proof* $ENV{HOME}/.avra/cache")) {
    next unless -d "$s/engine3";
    my $ino = (stat("$s/engine3"))[1];
    next if $held{"$s $ino"};
    open(my $f, '>>', "$s/engine3/job") or next;
    if (flock($f, LOCK_EX | LOCK_NB)) { $held{"$s $ino"} = $f; print "held $s\n" }
  }
  sleep 5;
}
