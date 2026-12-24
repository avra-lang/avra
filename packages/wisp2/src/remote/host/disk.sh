#!/bin/bash
# /w is a file system of its own in one file, so what is put by and laid again is the very same disk: every file keeps its
# number and its times to the nanosecond, which is what a store of kept answers knows a file by.
#   disk.sh lay              the saved disk laid at /w, or an empty one
#   disk.sh cut <dir>        what the disk holds, as parts in <dir>; /w takes no write meanwhile
#   disk.sh swap             the swap file made and used, which `lay` left room for
# /w IS AS LARGE AS THE MACHINE HAS ROOM FOR, read off the machine as it starts, so a disk saved on a smaller one grows as it is laid.
# A part is zstd, then the pack's key: lines `<offset> <length>`, an empty line, then those bytes.
set -u; T=$(date +%s%N); mark() { echo "  disk: $(( ($(date +%s%N) - T) / 1000000 )) ms $*" >> "$HOME/warm/boot.log"; }
IMG=${WARM_IMG:-/pack/disk.img}; SWAP_MB=${WARM_SWAP_MB:-24576}; RAW=$((160 << 20)); LOOP=/dev/loop7
enc() { openssl enc -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY "$@"; }
# One part of the save <v> laid where it lies, fetched again where it did not come whole: what a place is given twice is the same.
# What holds nothing is not written, since the file reads so where it was never written and a disk is mostly that.
part() { # <n>
  local pause why
  for pause in 0 2 5 10 20 40; do
    sleep "$pause"
    why=$({ curl -fsSL --connect-timeout 20 "https://github.com/$REPO/releases/download/warm-pack/$v.$1" | enc -d | zstd -dcq | perl -e '
      binmode STDIN; open my $o, "+<", $ENV{IMG} or die; binmode $o; my @at; while (<STDIN>) { last if $_ eq "\n"; push @at, [split] } @at or die "no list";
      for (@at) { my ($p, $l) = @$_; while ($l) { my $k = read STDIN, my $b, $l < 1048576 ? $l : 1048576; die "short" unless $k;
        if ($b =~ /[^\0]/) { sysseek $o, $p, 0; syswrite($o, $b) == $k or die } $p += $k; $l -= $k } }'; } 2>&1) && return 0
    mark "part $1 of $v did not come whole: $(echo "$why" | tr '\n' ' ' | cut -c1-200)"
  done
  return 1
}
export -f enc mark part; export IMG T
# never flushed to the machine's own disk (nobarrier): the machine ends with its job, and a flush waits for all of it
mounted() { sudo mount -o noatime,discard,nobarrier $LOOP /w && sudo chown "$(id -un)" /w; }
# How many MB /w may be: what its image holds and what the machine has free, less the swap file still to come and what the
# machine keeps for itself, which `there.sh` says.
most_mb() {
  echo $(($(du -m "$IMG" | cut -f1) + $(df -Pm "${IMG%/*}" | awk 'NR == 2 { print $4 }') - $([ -e /swap.warm ] && echo 0 || echo "$SWAP_MB") - $(bash "$(dirname "$0")/there.sh" keeps)))
}
# /w, mounted, made that large where it is smaller, whatever writes to it meanwhile.
grown() {
  local mb; mb=$(most_mb); [ "$mb" -gt "$(df -Pm /w | awk 'NR == 2 { print $2 + 1024 }')" ] || return 0
  sudo resize2fs $LOOP "${mb}M" > /dev/null 2>&1 || mark "it could not be made $mb MB"
}
case $1 in
  most) most_mb ;;
  swap) sudo fallocate -l "${SWAP_MB}M" /swap.warm && sudo chmod 600 /swap.warm && sudo mkswap -q /swap.warm && sudo swapon /swap.warm ;;
  lay)
    sudo mkdir -p /w /pack && sudo chown "$(id -un)" /pack
    # the disk is held in memory until the kernel finds time to write it, never waited for
    sudo sysctl -qw vm.dirty_ratio=80 vm.dirty_background_ratio=60 vm.dirty_expire_centisecs=12000
    # a process a signal ends leaves no dump: one of ours reserves hundreds of GB, and its dump holds it, and a core, for a minute
    sudo sysctl -qw kernel.core_uses_pid=0 kernel.core_pattern=
    # longer than any disk laid in it, since what a file does not hold takes no room
    truncate -s 1T $IMG; [ -e $LOOP ] || sudo mknod $LOOP b 7 7
    # attached while empty, since attaching flushes what the file holds; nothing has it open when its parts are written
    sudo losetup $LOOP $IMG || exit 1; sudo udevadm settle
    mark "a file for it"
    if read -r v n < "$2"; then
      # the first part given up ends the rest: a disk is laid whole or not at all
      export v; seq 0 $((n - 1)) | xargs -P 10 -I{} bash -o pipefail -c 'part {} || exit 255' || exit 1
    else mkfs.ext4 -q -F -m 0 -E lazy_itable_init=1,lazy_journal_init=1 $IMG "$(most_mb)M"; fi
    mark "its parts written"; mounted; mark mounted; grown; mark "$(df -Pm /w | awk 'NR == 2 { print $2 }') MB" ;;
  cut)
    # what was deleted a moment ago is let go of only once it is written down, and what the file still holds as zeros takes no part
    mkdir -p "$2"; find "$2" -type f -delete; sync -f /w; sudo fstrim /w; sudo fsfreeze -f /w || exit 1; trap 'sudo fsfreeze -u /w' EXIT; sync $IMG; fallocate -d $IMG
    perl -e 'open my $f, "<", $ENV{IMG} or die; my ($raw, $at, $n, $end) = ($ARGV[0], 0, 0, -s $f); my (@p, $sum); $sum = 0;
      sub out { return unless @p; print $n++, " ", join(",", @p), "\n"; @p = (); $sum = 0 }
      while (1) { my $d = sysseek $f, $at, 3; last unless defined $d; my $h = sysseek $f, $d, 4; $d += 0; $h += 0;
        while ($d < $h) { my $l = $h - $d; $l = $raw - $sum if $l > $raw - $sum; push @p, "$d:$l"; $sum += $l; $d += $l; out() if $sum >= $raw } $at = $h; last if $at >= $end } out()' $RAW > "$2/list"
    export to=$2; cut -d" " -f1 "$2/list" | xargs -P "$(nproc)" -L 1 bash -o pipefail -c 'perl -e '\''open my $f, "<", $ENV{IMG} or die; binmode STDOUT; open my $w, "<", "$ENV{to}/list"; my ($m) = grep { /^$ARGV[0] / } <$w>; chomp $m; my @at = map { [split /:/] } split /,/, (split / /, $m)[1]; print "$$_[0] $$_[1]\n" for @at; print "\n";
      for (@at) { my ($p, $l) = @$_; sysseek $f, $p, 0; while ($l) { my $k = sysread $f, my $b, $l < 1048576 ? $l : 1048576; die unless $k; print $b; $l -= $k } }'\'' "$0" | zstd -3 -cq | enc > "$to/$0"' ;;
esac
