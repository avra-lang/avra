#!/bin/bash
# /w is a file system of its own in one file, so what is put by and laid again is the very same disk: every file keeps its
# number and its times to the nanosecond, which is what a store of kept answers knows a file by.
#   disk.sh lay              the saved disk laid at /w, or an empty one
#   disk.sh cut <dir>        what the disk holds, as parts in <dir>; /w takes no write meanwhile
# It is btrfs, every file held packed: a store takes a third of the room and is mapped as it stands, and one read from the disk
# comes sooner. Packing is forced, since btrfs else judges a file by its first octets and leaves most of a store as it is. `df`
# counts what lies on the disk; `du` what the files say, as every limit on a store's root does.
# A part is zstd, then the pack's key: lines `<offset> <length>`, an empty line, then those bytes.
set -u; T=$(date +%s%N); mark() { echo "  disk: $(( ($(date +%s%N) - T) / 1000000 )) ms $*" >> "$HOME/warm/boot.log"; }
# `WARM_DISK_*` name another disk, to try one beside the runner's own: its file, its loop device's number, where it is mounted, and
# where its parts are taken from; `WARM_DISK_KIND=ext4` makes an empty one as it was before.
IMG=${WARM_DISK_FILE:-/pack/disk.img}; GB=${WARM_DISK_GB:-40}; RAW=$((160 << 20)); NTH=${WARM_DISK_LOOP:-7}; LOOP=/dev/loop$NTH; AT=${WARM_DISK_AT:-/w}
enc() { openssl enc -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY "$@"; }
export -f enc; export IMG; export FROM=${WARM_DISK_FROM:-https://github.com/${REPO:-}/releases/download/warm-pack}
# never flushed to the machine's own disk (nobarrier): the machine ends with its job, and a flush waits for all of it
mounted() {
  local how=noatime,discard,nobarrier
  # a disk saved as ext4 is laid as it was cut
  [ "$(kind)" != btrfs ] || how=noatime,discard=async,nobarrier,compress-force=zstd:1
  sudo mount -o $how $LOOP "$AT" && sudo chown "$(id -un)" "$AT"
}
# What the disk is, as it lies.
kind() { sudo blkid -p -o value -s TYPE $LOOP; }
# An empty one made and mounted: ext4 where btrfs cannot be, so no runner comes up without a disk.
made() {
  if [ "${WARM_DISK_KIND:-btrfs}" = btrfs ]; then
    { command -v mkfs.btrfs || sudo apt-get install -y -qq btrfs-progs; } >/dev/null 2>&1
    mkfs.btrfs -q -f -m single $IMG 2>/dev/null && mounted && return
    mark "btrfs could not be made or mounted here: ext4 instead"; sudo umount "$AT" 2>/dev/null
  fi
  mkfs.ext4 -q -F -m 0 -E lazy_itable_init=1,lazy_journal_init=1 $IMG && mounted
}
case $1 in
  lay)
    sudo mkdir -p "$AT" "${IMG%/*}" && sudo chown "$(id -un)" "${IMG%/*}"
    # the disk is held in memory until the kernel finds time to write it, never waited for
    sudo sysctl -qw vm.dirty_ratio=80 vm.dirty_background_ratio=60 vm.dirty_expire_centisecs=12000
    # a process a signal ends leaves no dump: one of ours reserves hundreds of GB, and its dump holds it, and a core, for a minute
    sudo sysctl -qw kernel.core_uses_pid=0 kernel.core_pattern=
    truncate -s ${GB}G $IMG; [ -e $LOOP ] || sudo mknod $LOOP b 7 "$NTH"
    # attached while empty, since attaching flushes what the file holds; nothing has it open when its parts are written
    sudo losetup $LOOP $IMG || exit 1; sudo udevadm settle
    mark "a file for it"
    if read -r v n < "$2"; then
      export v; seq 0 $((n - 1)) | xargs -P 10 -I{} bash -o pipefail -c 'curl -fsSL --retry 3 "$FROM/$v.{}" | enc -d | zstd -dcq | perl -e '\''
        binmode STDIN; open my $o, "+<", $ENV{IMG} or die; binmode $o; my @at; while (<STDIN>) { last if $_ eq "\n"; push @at, [split] }
        for (@at) { my ($p, $l) = @$_; sysseek $o, $p, 0; while ($l) { my $k = read STDIN, my $b, $l < 1048576 ? $l : 1048576; die "short" unless $k; syswrite($o, $b) == $k or die; $l -= $k } }'\''' || exit 1
      mark "its parts written"; mounted || { mark "it could not be mounted"; exit 1; }
    else made || { mark "no disk could be made"; exit 1; }; fi
    mark "mounted, $(kind)" ;;
  cut)
    mkdir -p "$2"; find "$2" -type f -delete; sync -f "$AT"; sudo fstrim "$AT"; sudo fsfreeze -f "$AT" || exit 1; trap 'sudo fsfreeze -u "$AT"' EXIT; sync $IMG
    perl -e 'open my $f, "<", $ENV{IMG} or die; my ($raw, $at, $n, $end) = ($ARGV[0], 0, 0, -s $f); my (@p, $sum); $sum = 0;
      sub out { return unless @p; print $n++, " ", join(",", @p), "\n"; @p = (); $sum = 0 }
      while (1) { my $d = sysseek $f, $at, 3; last unless defined $d; my $h = sysseek $f, $d, 4; $d += 0; $h += 0;
        while ($d < $h) { my $l = $h - $d; $l = $raw - $sum if $l > $raw - $sum; push @p, "$d:$l"; $sum += $l; $d += $l; out() if $sum >= $raw } $at = $h; last if $at >= $end } out()' $RAW > "$2/list"
    export to=$2; cut -d" " -f1 "$2/list" | xargs -P "$(nproc)" -L 1 bash -o pipefail -c 'perl -e '\''open my $f, "<", $ENV{IMG} or die; binmode STDOUT; open my $w, "<", "$ENV{to}/list"; my ($m) = grep { /^$ARGV[0] / } <$w>; chomp $m; my @at = map { [split /:/] } split /,/, (split / /, $m)[1]; print "$$_[0] $$_[1]\n" for @at; print "\n";
      for (@at) { my ($p, $l) = @$_; sysseek $f, $p, 0; while ($l) { my $k = sysread $f, my $b, $l < 1048576 ? $l : 1048576; die unless $k; print $b; $l -= $k } }'\'' "$0" | zstd -3 -cq | enc > "$to/$0"' ;;
esac
