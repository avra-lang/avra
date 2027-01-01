# THE POOL'S PACKS: a part of there.sh in a file of its own. A tree's there.sh reads it from beside itself; the one a runner starts with holds
# it (`remote/publish.av`), so a runner is given no file more.
# Whoever reads this file alone has no there.sh to say where it stands.
SELF=${SELF:-$BASH_SOURCE}
. "${SELF%/*}/release.sh" || { echo "packs.sh: its part release.sh cannot be read, so it answers nothing" >&2; exit 1; }
# Of how many packs a root is made at the most before the next put is whole, which their size mostly says first; and how long a part that nothing names is taken for one of a put under way, in seconds.
PACKS_MOST=${WARM_PACKS_MOST:-16}; PART_UNNAMED_S=3600
# What each pack laid here brought, by its name.
PACKS=${LANES%/*}/packs
# <count> times `<command...> <n>`, n from 0 on, POOL_AT_ONCE at once; it fails where one did.
at_once() { # <count> <command...>
  local n=0 s=0 count=$1 on=(); shift
  while [ $n -lt "$count" ]; do
    "$@" "$n" & on+=($!); n=$((n + 1))
    [ ${#on[@]} -lt "$POOL_AT_ONCE" ] || { wait "${on[0]}" || s=1; on=("${on[@]:1}"); }
  done
  for n in "${on[@]}"; do wait "$n" || s=1; done
  return $s
}
# The part <n> of the pack <pack> put from <dir>, or brought there; one that did not go up whole is put again, PART_TRIES times in all.
PART_TRIES=4
part_up() { local p t; p=$(printf '%s/part.%03d' "$1" "$3"); for t in $(seq $PART_TRIES); do ! pool_up "$p" "$2.$3" || return 0; pool_off "$2.$3"; done; return 1; }
part_down() { pool_down "$2.$3" "$(printf '%s/part.%03d' "$1" "$3")"; }
# A ROOT IS PUT AS PACKS: each holds the files no pack before it does, the full one first, so what a landing brought is all it sends.
# Every pack holds the compiler of its commit too. What the pool says of <commit>, as `trunk-<commit>`: `packs <root> <MB> <sha256>`,
# the compiler's, then a line a pack, `<pack> <parts> <MB>`. An older script put one pack and a line, `<stamp> <parts> <root> <MB>
# <sha256> [<commit it was put as>]`, which is said the same.
packs_told() { # <commit>
  pool_down "trunk-$1" | awk -v c="$1" 'NR == 1 && (NF == 5 || NF == 6) { print "packs", $3, $4, $5; print "trunk-" (NF == 6 ? $6 : c) "." $1, $2, $4; exit } NR == 1 && ($1 != "packs" || NF != 4) { exit } { print }'
}
# Whether this runner's store holds the pack <name> whole: the names each brought here lie under PACKS, behind a line of the pack and its
# root.
pack_stands() { [ -s "$PACKS/$1" ] && linked_whole "$PACKS/$1" "$MACHINE" 2>/dev/null; }
# How many MB of what <told> tells of do not stand here.
lacked_mb() { sed 1d <<< "$1" | while read -r p; do pack_stands "${p%% *}" || echo "$p"; done | awk '{ mb += $3 } END { print mb + 0 }'; }
# The packs on stdin laid as the root <root> of <dir>, one after another: one that stands here by links, any other brought from the
# pool. Where the last was brought its compiler is left as <dir>/avra3.
packs_laid() { # <root> <dir>
  local p; while read -r p; do
    if pack_stands "${p%% *}"; then linked_whole "$PACKS/${p%% *}" "$MACHINE" "$2" || return 1; find "$2/avra3" -delete 2>/dev/null
    else pack_brought "$p" "$1" "$2" || return 1; fi
  done; return 0
}
# The pack <line> tells of brought from the pool into <dir>: its compiler, and but for [only] its files of the root <root>, whose names are
# kept once all of them came. It writes over no file: one of a name that stands there already refuses it.
pack_brought() { # <line> <root> <dir> [only]
  local p n; read -r p n _ <<< "$1"; mkdir -p "$PACKS" "$3"; find "$3/avra3" -delete 2>/dev/null
  at_once "$n" part_down "$3" "$p" < /dev/null && ( set -o pipefail; cat "$3"/part.* | penc -d | zstd -dcq | tar xvkf - -C "$3" ${4:+avra3} > "$3/came" ) || return 1
  find "$3" -maxdepth 1 -name 'part.*' -delete
  [ -n "${4:-}" ] || { { echo "$p $2"; sed -n "s|^engine3/$2/\(.*[^/]\)$|\1|p" "$3/came" | LC_ALL=C sort; } > "$PACKS/$p.next" && mv "$PACKS/$p.next" "$PACKS/$p"; }
}
# Every name of the packs on stdin, behind a line of the last one's stamp and their root <root>.
chain_names() { # <root>
  local l; l=$(cat); echo "$(tail -n 1 <<< "$l" | cut -d' ' -f1 | sed 's/.*[.]//') $1"; while read -r p _; do tail -n +2 "$PACKS/$p"; done <<< "$l"
}
# The compiler in <dir> known here as what the one pack that <chain> tells of holds, whose files <names> says.
pack_known() { # <dir> <chain> <root> <names>
  local p; p=$(cut -d' ' -f1 "$2"); mkdir -p "$PACKS"; { echo "$p $3"; cat "$4"; } > "$PACKS/$p"
  chain_names "$3" < "$2" > "$1/pooled.names"; cp "$2" "$1/pooled"
}
# The files of the store root <root> that are whole for good linked into the store <dir>, which takes no room, no sweep
# letting one of them go meanwhile. A segment is whole once its writer ended, waited for up to SETTLED_S, or as long as it works where that is
# `ended`: one is left out whose writer is gone while what that began keeps the lock, or has stood still for STALLED_S, the segment no longer
# and no processor time used by it or by what it began. One begun since the segments were looked at is left out too, for it goes on being
# written and would name blobs laid after those linked. Who is waited for past TOLD_S is told on stderr, and what is left out and why.
# A file two stores hold is written by neither again, so it may be written by none.
# The index's tiers are left out: a store reads the segments no tier covers as it opens, and writes a tier of its own.
settled() { # <root> <dir>
  perl -MFcntl=:flock -e '
    my ($store, $root, $out) = @ARGV; my $d = "$store/engine3/$root"; my $to = "$out/engine3/$root"; my @held;
    my $ended = $ENV{SETTLED_S} eq "ended"; my $began = time; my $tells = $began + $ENV{TOLD_S}; my ($looked, %seen, %gone, %left) = (0);
    # who locks each of the files and lives: the file, the process and its command
    sub lockers {
      my %at = map { (stat $_)[1] => $_ } @_; open my $l, "<", "/proc/locks" or return;
      map { my ($p, $i) = (split)[4, 5]; my $f = /WRITE/ && $at{(split /:/, $i)[2]}; my $c = ""; if ($f && open my $h, "<", "/proc/$p/cmdline") { local $/; ($c = <$h> // "") =~ tr/\0/ / } $c ? [$f, $p, $c] : () } <$l>;
    }
    sub writers { join "; ", map { "$$_[1] $$_[2]" } lockers(@_) }
    # the processor time of each process, and which one began it
    sub worked {
      my (%by, %used);
      for (glob "/proc/[0-9]*/stat") { open my $h, "<", $_ or next; (<$h> // "") =~ /^(\d+) .*\) \S (\d+) (?:\S+ ){9}(\d+) (\d+) (\d+) (\d+) / or next; $by{$1} = $2; $used{$1} = $3 + $4 + $5 + $6 }
      delete $used{$$}; return (\%by, \%used);
    }
    # what <pid> and all it began have used
    sub used_by { my ($p, $by, $used) = @_; join " ", map { my $q = $_; $q = $$by{$q} while $q && $q != $p; $q ? "$_:$$used{$_}" : () } sort keys %$used }
    # one turn of the wait for who locks the files; whether any is worth another
    sub waits_for {
      select undef, undef, undef, 0.2; my $now = time;
      if ($now != $looked) {
        $looked = $now; my @who = lockers(@_); my @worked = worked(); my %lives = map { $$_[0] => 1 } @who;
        for my $f (@_) { if ($lives{$f}) { delete $gone{$f} } elsif ($now - ($gone{$f} //= $now) > 1) { $left{$f} = "who locked it is gone" } }
        for (@who) {
          my ($f, $p, $c) = @$_; my $as = (-s $f // 0) . " " . used_by($p, @worked); my $was = $seen{"$p $f"};
          if (!$was || $$was[0] ne $as) { $seen{"$p $f"} = [$as, $now] } elsif ($now - $$was[1] >= $ENV{STALLED_S}) { $left{$f} = "who writes it stood still for $ENV{STALLED_S} s: $p $c" }
        }
        if (@who && $now >= $tells) { $tells = $now + 60; print STDERR "waited ", $now - $began, " s so far for who writes the store: ", join("; ", map { "$$_[1] $$_[2]" } @who), "\n" }
      }
      return grep { !$left{$_} } @_;
    }
    my ($newest) = sort { $b <=> $a } grep { /^\d+$/ } map { s{.*/}{}r } glob "$d/leaving/*";
    for my $f ("$d/standing", defined $newest ? "$d/leaving/$newest" : ()) {
      open my $h, "<", $f or next; push @held, $h;
      until (flock $h, LOCK_SH | LOCK_NB) { waits_for($f) or print(STDERR "goes on without the lock of $f: $left{$f}\n"), last }
    }
    sub linked { my ($f, $as) = @_; chmod((stat $f)[2] & 07555, $f) or die "$f: $!\n"; link $f, "$to/$as" or die "$f: $!\n" }
    mkdir $_ for $out, "$out/engine3", $to, "$to/segments", "$to/blobs";
    my $until = $ended || time + $ENV{SETTLED_S}; my (@stood, %written);
    sub held_by_writer { my $f = shift; open my $h, "<", $f or return 0; return !flock $h, LOCK_SH | LOCK_NB }
    while (1) { @stood = glob "$d/segments/*.seg"; %written = map { $_ => 1 } grep { held_by_writer($_) } @stood; last if !%written || !$ended && time >= $until || !waits_for(keys %written) && $ended }
    print STDERR scalar(keys %written), " segment(s) still written left out", $ended ? ": " . join("; ", map { $left{$_} // () } sort keys %written) : " after $ENV{SETTLED_S} s: " . writers(keys %written), "\n" if %written;
    for (@stood) { linked($_, "segments/" . s{.*/}{}r) if !$written{$_} && -s $_ }
    opendir my $in, "$d/blobs" or exit; for (sort readdir $in) { linked("$d/blobs/$_", "blobs/$_") if !/^\./ && !/\.staged$/ && -s "$d/blobs/$_" }' "$STORE" "$@"
}
# The store <dir> begun as links to the packs of the compiler a line is given, and to nothing else that stands here, so that all a run
# adds is what a put over it sends: `based` says which they are, and `based.names` what they hold. Where they do not stand here it
# begins as the whole root, and what is put of it is whole.
store_based() { # <dir>
  local g root; g=$(given); root=$(root_of "$g"); g=${g%/avra3}; mkdir -p "$1"; [ -n "$root" ] || return 0
  if awk 'NF != 3 { bad = 1 } END { exit bad || !NR }' "$g/pooled" 2>/dev/null && linked_whole "$g/pooled.names" "$STORE" "$1"; then
    tail -n +2 "$g/pooled.names" > "$1/based.names"; { echo "$root"; cat "$g/pooled"; } > "$1/based"
    echo "a store begun with $(wc -l < "$g/pooled") pack(s) of $root"
  else
    echo "a store begun with all of $root that stands here: its packs do not" >&2; emptied "$1/engine3"; SETTLED_S=0 settled "$root" "$1"
  fi
}
# The store <dir> begun as links to all the store <store> answered: what is asked over it adds nothing to that one. What is still being
# written is waited for <secs>, and as long as its writer lives where none are said.
store_beside() { # <store> <dir> [<secs>]
  local r; mkdir -p "$2"; for r in "$1"/engine3/*/; do r=${r%/}; STORE=$1 SETTLED_S=${3:-ended} settled "${r##*/}" "$2" || return 1; done
}
# Whether the pool holds every part of the packs on stdin.
packs_stand() { local l; l=$(pool_names | cut -d' ' -f2); awk 'NR == FNR { has[$1]; next } { for (i = 0; i < $2; i++) if (!(($1 "." i) in has)) exit 1 }' <(echo "$l") -; }
# Whether <mb> more beside the packs on stdin come to over half the full one, or to more than the <most> MB a runner lays: one full pack
# then sends less than the small ones and the full one after them.
packs_due() { awk -v more="$1" -v most="${2:-$POOL_MOST}" '{ mb += $3 } NR == 1 { full = $3 } END { exit !(mb - full + more > full / 2 || mb + more > most) }'; }
# The files stdin names of the root <root> in <dir>, and its `avra3`, packed, encrypted and cut into parts there.
packed() { # <dir> <root>
  ( set -o pipefail; cd "$1" && { sed "s|^|engine3/$2/|"; echo avra3; } | tar cf - -T - | zstd -T0 -3 -q | penc | split -d -a 3 -b "$POOL_PART" - part. )
}
# A record a package's kept build reaches and the root in <dir> has not is a fault of what wrote it or of what compacted it, and the
# first runner to compact would let that build go; what a tool of one lacks is told, and refuses nothing.
verified() { # <compiler> <dir>
  local s; alone "$2" env AVRA_MACHINE_STORE_DIR="$2" "$1" --verify > "$2/verified" 2>&1; s=$?; [ $s = 0 ] || cat "$2/verified" >&2
  [ $s -le 1 ] && ! grep -q "^build $TREE/packages/[^/]*, laid as " "$2/verified"
}
# The parts in <dir> sent as the last of <commit>'s packs, <chain> before it, and named by nobody: `$w/told` is what will tell of them and
# `$pack` the pack, called by <word> where one is given. <check> is a process that must end well too: where it does not, or a part did not go up, they go again.
pack_sent() { # <commit> <dir> <root> <mb> <chain> <check> [<word>]
  local c=$1 n why=; pack=trunk-$c.${7:-$(date +%s)-$$}; n=$(ls "$2" | grep -c '^part\.')
  at_once "$n" part_up "$2" "$pack" || why="its parts did not go up"
  wait "$6" || why=${why:-"what was sent of it does not hold"}
  [ -n "$why" ] || [ -z "$5" ] || packs_stand <<< "$5" || why="a pack it stands on is gone from the pool"
  [ -z "$why" ] || { pool_off $(seq -f "$pack.%g" 0 $((n - 1))); echo "a pack of $c: $why" >&2; return 1; }
  { [ -z "$5" ] || echo "$5"; echo "$pack $n $4"; } > "$2/chain"
  { echo "packs $3 $(awk '{ mb += $3 } END { print mb }' "$2/chain") $(sha256sum "$2/avra3" | cut -d' ' -f1)"; cat "$2/chain"; } > "$2/told"
}
# What the file <told> tells of given the name <commit>, whose claim goes, and so does what no kept commit is made of then.
pack_named() { # <commit> <told>
  sed 1d "$2" > "$2.chain"
  pool_off "trunk-$1"; pool_up "$2" "trunk-$1" || { echo "what tells of $1 did not go up" >&2; return 1; }
  pool_off "trunk-$1.claim"; packs_swept "$1" "$2.chain"
}
# What the pool holds of the trunk's gone, but the commits that stay as <commit> is put, the packs they are made of, <chain> its own,
# and a part no name tells of yet while it is young. Nothing goes where what one of them is made of could not be read.
packs_swept() { # <commit> <chain>
  local l=$2.pool k n; pool_told "$l" || { echo "$UNTOLD"; return 0; }
  : > "$l.sums"; cut -d' ' -f1 "$2" > "$l.packs"
  for n in $(grep -x 'trunk-[^.]*' "$l" | cut -d- -f2); do
    packs_told "$n" > "$l.$n"; [ -s "$l.$n" ] || { echo "what the pool tells of $n did not come, so nothing in it was let go of"; return 0; }
    echo "$n $(head -n 1 "$l.$n" | cut -d' ' -f4)" >> "$l.sums"
  done
  k=$(pool_stays "$l" "$1")
  for n in $k; do [ "$n" = "$1" ] || [ ! -s "$l.$n" ] || sed 1d "$l.$n" | cut -d' ' -f1 >> "$l.packs"; done
  # the names first, so none tells of a part that is gone
  pool_off $(awk -v k=" $k" -v c="$1" -v old=$(($(date +%s) - PART_UNNAMED_S)) 'FILENAME == ARGV[1] { pack[$1]; next } !/^trunk-/ || /[.]claim$/ { next }
    { split(substr($0, 7), w, "."); of = w[1]; stays = index(k, " " of " ") }
    w[2] == "" || w[2] == "landed" { if (w[2] == "") told[of]; if (!stays && of != c) print; next }
    { p = $0; sub(/[.]([0-9]+|told)$/, "", p); if (!(p in pack)) { part[$0] = of; at[$0] = w[2] + 0 } }
    END { for (p in part) if (part[p] == c || part[p] in told || at[p] < old) print p }' "$l.packs" "$l")
}
# The files of the root at <dir> that no pack holds which the asking run's store was begun with, and their MB.
added_names() { ( cd "$1" && find blobs segments -type f | LC_ALL=C sort ) | awk 'NR == FNR { has[$1]; next } !($1 in has)' "$STORE/based.names" -; }
added_mb() { echo $(( ($(added_names "$1" | (cd "$1" && tr '\n' '\0' | du -cb --files0-from=- 2>/dev/null) | tail -n 1 | cut -f1) + 1048575) / 1048576 )); }
# As what <mb> more beside the packs the asking run's store was begun with are sent for <commit>: nothing is said where the trunk may be given
# them. Where it may only be given a whole pack, since a runner lays no more, they go <apart> if the asker takes that: for a table alone, which
# lays them once, and no name is ever given them. It fails where that is not taken, and where they come to over half a whole one.
sent_as() { # <commit> <mb> [<apart>]
  local chain; chain=$(sed 1d "$STORE/based")
  packs_due "$2" <<< "$chain" || return 0
  [ -z "${3:-}" ] || packs_due "$2" 1e9 <<< "$chain" || { echo ".$3"; return 0; }
  echo "trunk-ready $1: $2 MB are new, too much for a pack beside the others: a whole one is to be put" >&2; return 1
}
# What tells of the packs sent last for <commit> that nobody has named, apart or not.
packs_sent() { # <commit>
  local n; n=$(pool_names | cut -d' ' -f2 | grep -E "^trunk-$1[.][0-9]+-[0-9]+([.]apart)?[.]told\$" | sort -t. -k2,2n | tail -n 1)
  [ -z "$n" ] || packs_told "${n#trunk-}"
}
# <commit>'s compiler <dir>/avra3 and what its proof answered over the packs its store was begun with, sent as one pack more: what else a
# root is to hold is built over it first, and nothing is compacted. It is looked at while it is sent.
trunk_grown() { # <commit> <dir> <root> [<apart>]
  local c=$1 w=$2 root=$3 mb check pack as
  sent_as "$c" "$(added_mb "$STORE/engine3/$root")" "${4:-}" > /dev/null || return 1
  put_built "trunk-ready $c" "$w/avra3" "$STORE" "$root" "$w" || return 1
  stepped "what it is to hold built"
  SETTLED_S=ended settled "$root" "$w" || { echo "trunk-ready $c: its root could not be linked" >&2; return 1; }
  added_names "$w/engine3/$root" > "$w/new"
  mb=$(added_mb "$w/engine3/$root"); as=$(sent_as "$c" "$mb" "${4:-}") || return 1
  # before anything is asked of it, since an answer may have it let go of a file
  packed "$w" "$root" < "$w/new" || { echo "trunk-ready $c: not packed" >&2; return 1; }; stepped "linked and packed"
  ( held_whole "$w/avra3" "$root" "$w" > "$w/held" || { cat "$w/held" >&2; echo "trunk-ready $c: what is packed of $STORE/engine3/$root does not hold what it is to" >&2; exit 1; }
    left_alone "AVRA_MACHINE_STORE_DIR=$w" && verified "$w/avra3" "$w" || { echo "trunk-ready $c: a kept build of its root reaches what lies nowhere in it" >&2; exit 1; } ) & check=$!
  pack_sent "$c" "$w" "$root" "$mb" "$(sed 1d "$STORE/based")" "$check" || return 1
  pool_up "$w/told" "$pack$as.told" || { echo "trunk-ready $c: what tells of its pack did not go up" >&2; return 1; }
  stepped "sent, asked again and verified"; cat "$w/held"; echo "$steps"
  [ -z "$as" ] || echo "sent for a table alone: with it a runner would lay more than $POOL_MOST MB, so the trunk is to be given a whole one"
  echo "ready $mb MB as $(( $(cat "$w"/part.* | wc -c) >> 20 )) MB in $(($(date +%s) - t0)) s, the last of $(wc -l < "$w/chain") packs: $root"
}
# What a pooled root holds of the tree at $TREE, built over the store <dir>: the compiler and std-avra, each checked, and the compiler linked whole and as a development
# build, whose objects an edit's build links; and of each package the lanes ask most of one spec, the one of the whole package
# where it has it, else the first; and each tool that runs a generator for the compiler's build. A tool's build is kept by where
# the tool stands, and a build with nothing edited asks for none; a compiler of other bytes asks each tool its codes again, so
# one build by a copy that ends in <word> asks for all of them. A FN ADDED AND CALLED asks what no build of the tree as it stands does, some
# 5,000 questions, so one is put at the end of FN_IN, under a name of <word>'s, and taken back: whoever adds the first finds them, and a build that asks
# after what is packed adds another, which would work them all again were they let go of. Each image leaves its library in the store, for a tree
# that has none of its own; one that looks whether a root holds all (`held`) asks as a lane does. It fails at the first that does not build.
FN_IN=packages/avra3/src/objects.av
pooled_built() { # <compiler> <dir> <scratch> <word>
  mkdir -p "$3"; env HELD_BY="$1" HELD_IN="$2" HELD_AT="$3" HELD_WORD="$4" FN_IN="$FN_IN" HELD_BY_ALL="$SETTINGS" bash -c '
    eval "$HELD_BY_ALL"
    [ ! -d /w/lld ] || export LLD_PREFIX=/w/lld
    cd "$1" || exit 1; [ ! -f tools/toolchain.env ] || . tools/toolchain.env
    export AVRA_STD="$1/packages" AVRA_MACHINE_STORE_DIR="$HELD_IN" AVRA_CACHE_DIR="$HELD_AT/cache" TMPDIR="$HELD_AT"
    [ "$HELD_WORD" = held ] || export AVRA_LIBRARIES_KEPT=1
    built() { echo "== $1"; shift; "$HELD_BY" "$@" --time || exit 1; }
    # a table has the compiler before a change check the tree after it: what it refuses there is for the table to judge, and one that came to
    # its count has filled the store
    judged() {
      [ -n "${WARM_PUT_LETS:-}" ] || { built "$@"; return; }
      echo "== $1"; shift; local s=0; "$HELD_BY" "$@" --time > "$HELD_AT/judged-${2##*/}" 2>&1 || s=$?; cat "$HELD_AT/judged-${2##*/}"
      [ $s = 0 ] || { [ $s = 1 ] && grep -q "^[0-9]* packages, .* refused" "$HELD_AT/judged-${2##*/}"; } || exit 1
    }
    # where the sources of a package stand: its src where it has one, else the package
    sources() { if [ -d "packages/$1/src" ]; then echo "packages/$1/src"; else echo "packages/$1"; fi; }
    specs() { find "$(sources "$1")" \( -name build -o -name vendor -o -name "[._]*" \) -prune -o -name "$2" -print | LC_ALL=C sort; }
    built packages/avra3 packages/avra3 link=whole
    # the longest of them goes on beside the rest: it reads nothing of packages/avra3, where a fn is added, and the two hold 4 GB. Whatever
    # fails, it is waited for: it writes the store its caller empties
    trap wait EXIT; [ ! -d packages/std-avra ] || { ( judged check-of-packages/std-avra check packages/std-avra ) > "$HELD_AT/checked" 2>&1 & checks=$!; }
    if [ -f "$FN_IN" ]; then
      cp -p "$FN_IN" "$HELD_AT/stood"; trap "cp -p \"\$HELD_AT/stood\" \"\$FN_IN\"; wait" EXIT
      printf "\nfn added_%s() -> int { called_%s() }\n\nfn called_%s() -> int { 0 }\n" "$HELD_WORD" "$HELD_WORD" "$HELD_WORD" >> "$FN_IN"
      built a-fn-added-to-packages/avra3 packages/avra3 link=whole
      cp -p "$HELD_AT/stood" "$FN_IN"; trap wait EXIT; built packages/avra3 packages/avra3 link=whole
    fi
    built packages/avra3 packages/avra3
    cp "$HELD_BY" "$HELD_AT/other"; printf "\n# %s\n" "$HELD_WORD" >> "$HELD_AT/other"
    HELD_BY=$HELD_AT/other built tools-of-packages/avra3 packages/avra3
    built packages/avra3 packages/avra3
    judged check-of-packages/avra3 check packages/avra3
    [ -z "${checks:-}" ] || { wait "$checks"; s=$?; cat "$HELD_AT/checked"; [ $s = 0 ] || exit 1; }
    for p in std-avra std-engine wisp2; do
      [ -d "packages/$p" ] || continue
      s=$({ specs "$p" package_spec.av; specs "$p" "*_spec.av"; } | head -n 1); [ -n "$s" ] || { echo "packages/$p has no spec to build" >&2; exit 1; }
      built "$s" "$1/$s"
    done
    # THE C OF EACH STD PACKAGE THAT HAS SOME: a build keeps only what it links, and a check asks for none, so the first of a runner to need it
    # would compile it, half a minute for SQLite. One whose manifest names no `avra3` is judged by another compiler
    for p in packages/std-*; do
      [ -d "$(sources "${p#packages/}")/c" ] || [ -d "$p/vendor" ] || continue
      ! grep -qE "^by *= *\"avra3\"" "$p/avra.toml" || "$HELD_BY" --c-beside "$AVRA_STD" "@std.${p#packages/std-}" "$1/$p" || exit 1
    done' pooled_built "$TREE"
}
# The packages of the tree at $TREE whose kept build a compaction, by the words on stdin, let go whole; a tool of one is none.
packages_lost() { sed -n 's/.*lies nowhere: //p' | tr ',' '\n' | sed -n "s|^ *build $TREE/packages/\([^/]*\)\$|\1|p" | paste -sd ' ' -; }
# How many questions a build with nothing edited may still work out from a packed root: an object is asked outside every kept
# build, so a compaction keeps none of the few hundred a test image has, and each takes milliseconds. A package whose own kept
# build is missing works out a hundred thousand.
WORKED_MOST=${WARM_WORKED_MOST:-2000}
# Whether <compiler> finds in the store <dir> all of that, by what each build there says it worked out again; one that is not done
# within ASKED_S found too little. A command over many programs says a count for each process, and all are added. What it says, the builds and their questions, is on stdout: where one worked too much, that one's
# ten dearest. It ends by 2 where a build of it failed, which says nothing of what the store holds.
held_whole() { # <compiler> <root> <dir>
  alone "$3" timeout "$ASKED_S" bash -c "$(declare -f pooled_built; declare -p SETTINGS FN_IN); TREE=\$1; pooled_built \"\$2\" \"\$3\" \"\$3/scratch\" held" held "$TREE" "$1" "$3" > "$3/held.log" 2>&1
  held_told "$?" "$WORKED_MOST" < "$3/held.log"
}
held_told() { # <status> <most>
  awk -v status="$1" -v most="$2" -v secs="$ASKED_S" '
    function told() { if (name != "") { printf "%s%s worked out %d", (said++ ? "; " : "asked again: "), name, worked; if (worked > most) { short = 1; dear = dear "\n" name " worked out " worked " questions again, most of them:" rows } } }
    /^== / { told(); name = $2; worked = 0; rows = ""; n = 0; on = 0; next }
    / worked +found +again +query/ { on = 1; next }
    on && $2 ~ /%$/ && n < 10 { n++; rows = rows "\n  " $0; next }
    / CPU s / { on = 0 }
    /^[0-9]+ questions worked out/ { worked += $1 }
    { last = $0 }
    END { told(); printf "\n"; if (status != 0) { print name " did not end well: " (status == 124 ? "past " secs " s" : "status " status ", " last); exit status == 124 ? 1 : 2 } if (short) { print substr(dear, 2); exit 1 } }'
}
# What a put of <commit> begins by, in its caller's names: its compiler at $t, the store root $root that opens, and the folder $w to work in.
put_begun() { # <commit> [<avra3>]
  local verb=${FUNCNAME[1]//_/-}
  # one that no trunk is yet stands apart while it is put, where `alone` hides nothing: a lane is given it once the trunk's head
  # is asked for and laid
  [ -z "${2:-}" ] || { [ -x "$2" ] || { echo "$verb $c: what was proven of it does not stand here" >&2; return 1; }; t=$W/proven; trap "emptied '$t'" EXIT; mkdir -p "$t"; cp "$2" "$t/avra3"; }
  [ -x "$t/avra3" ] || { echo "$verb $c: its compiler does not stand here" >&2; return 1; }
  pool_there || { echo "$verb $c: this runner's boot holds no pool" >&2; return 1; }
  ! lays_tree || [ -d "$TREE/packages" ] || { echo "$verb $c: no tree stands at $TREE, so nothing says what its root is to hold: ask from a run" >&2; return 1; }
  root=$(root_of "$t/avra3"); [ -n "$root" ] || { echo "$verb $c: its compiler names no store root" >&2; return 1; }
  t0=$(date +%s); step_at=$t0; steps=; mkdir -p "$TEMP" "$STORE/engine3/$root"; w=$(mktemp -d "$TEMP/put.XXXXXX"); cp "$t/avra3" "$w/avra3"
}
# Every graph the store <store> keeps a build or a check of the tree at $TREE by laid in columns anew by <compiler> where that is owed, the tools' among them, whose builds start
# no job for it: what the runs since learned over a graph is played back by each run after them, and past a share of it an edit
# walks the whole. <dir> is a scratch of the caller's. A build whose program
# stands no more is let go of by the compaction, so those that stand are all. Said: how many, and which were laid; it fails, naming it, where one is owed it still.
graphs_laid() ( # <compiler> <store> <root> <dir>
  # a compaction owed after each is not begun meanwhile: the caller compacts what it takes of the store
  exec 9>> "$2/engine3/$3/job"; flock -ns 9 || :
  local n=0 laid= owed= d of word log=$2/engine3/$3/laying.log
  for d in "$TREE"/packages/*/.avra-cache "$TREE"/packages/*/.avra-cache/tool/*; do
    d=${d%/.avra-cache}; case $d in */run-*) continue ;; esac; [ -d "$d" ] || continue
    # a check's is `check` in a store of an older compiler: a name nothing is kept under owes nothing
    for of in build check checked; do
      n=$((n + 1)); : > "$log"
      TMPDIR=$4 AVRA_MACHINE_STORE_DIR=$2 "$1" --graph-aside $of "$d" > /dev/null 2>&1 < /dev/null
      left_alone "TMPDIR=$4" || return 1
      # a tool's is the second line, and the one line there is of an older compiler
      case $d in */.avra-cache/tool/*) word=$(sed -n 2p "$log") ;; *) word=$(sed -n 1p "$log") ;; esac; word=${word:-$(cat "$log")}
      case $word in laid|"laid, after "*) laid="$laid $of:${d#"$TREE"/packages/}" ;; *"none is owed"*) ;; *) owed="$owed $of:${d#"$TREE"/packages/}: ${word:-it said nothing};" ;; esac
    done
  done
  [ -z "$owed" ] || { echo "a graph is still dear to play back, so each run that takes it up would walk the whole:$owed" >&2; return 1; }
  echo "graphs: $n, laid anew $(wc -w <<< "$laid" | tr -d ' ')${laid:+:$laid}; none is owed it"
)
# What the asking run's store added to the packs it was begun with, sent as one pack more beside them that nobody names yet: `ready`. It
# fails and leaves nothing where that is too much, where they are too many, or where the pool holds them no more: a store begun with them holds what every compiler before
# this one answered too, so the whole one is put from another.
trunk_ready() { # <commit> <avra3> [<apart>]
  if ! over_copy; then over_run trunk_ready "$@"; return; fi
  local c=$1 t=$TRUNKS/$1 root w s t0 chain
  local STORE=${AVRA_MACHINE_STORE_DIR:-$STORE}
  put_begun "$@" || return 1
  chain=$(sed 1d "$STORE/based" 2>/dev/null)
  if [ -z "$chain" ]; then echo "trunk-ready $c: its store was begun with no packs" >&2; s=1
  elif [ "$(head -n 1 "$STORE/based")" != "$root" ]; then echo "trunk-ready $c: its store was begun with the packs of $(head -n 1 "$STORE/based"), and its compiler opens $root, where they answer nothing" >&2; s=1
  elif [ "$(wc -l <<< "$chain")" -ge "$PACKS_MOST" ]; then echo "trunk-ready $c: it stands on $(wc -l <<< "$chain") packs already" >&2; s=1
  elif ! packs_stand <<< "$chain"; then echo "trunk-ready $c: a pack it stands on is gone from the pool" >&2; s=1
  else trunk_grown "$c" "$w" "$root" "${3:-}"; s=$?; fi
  emptied "$w"; return $s
}
# What was last sent for <commit> and left without a name given it, or what was sent by <word>, however much was sent since, whose compiler
# has to be <sha256>'s: `named`, and so where the pool tells of it as that already, since whoever asks gives one runner up and asks the next.
# It fails, and names nothing, where none was, or where the pool holds a part of it or of what it stands on no more.
trunk_name() { # <commit> [<word> <sha256>]
  local n w s=1; pool_there || { echo "trunk-name $1: this runner's boot holds no pool" >&2; return 1; }
  n=$(pool_names | cut -d' ' -f2 | grep "^trunk-$1[.]${2:-[0-9]*-[0-9]*}[.]told\$" | sort -t. -k2,2n | tail -n 1)
  if [ -z "$n" ]; then w=$(packs_told "$1" | head -n 1 | cut -d' ' -f4); if [ -n "$w" ] && { [ -z "${2:-}" ] || [ "$w" = "${3:-}" ]; }; then echo named; return 0; fi; fi
  [ -n "$n" ] || { echo "trunk-name $1: nothing was sent for it that waits for a name" >&2; return 1; }
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/name.XXXXXX"); pool_down "$n" > "$w/told"
  if [ ! -s "$w/told" ] || ! sed 1d "$w/told" | packs_stand; then echo "trunk-name $1: a part of it is gone from the pool" >&2
  elif [ -n "${2:-}" ] && [ "$(head -n 1 "$w/told" | cut -d' ' -f4)" != "${3:-}" ]; then echo "trunk-name $1: what was sent by $2 is another compiler than the one that was proven" >&2
  else pack_named "$1" "$w/told" && pool_off "$n" && echo named; s=$?; fi
  emptied "$w"; return $s
}
# A <word> has it end as `trunk_ready` does: sent, and named by nobody.
# All that a put holds of the tree at $TREE worked out by <compiler> over <root> of the store <store>, its jobs ended, since a segment one
# of them still writes is a build the root does not hold, and its graphs laid. <dir> is a scratch of the caller's; <as> says what failed.
put_built() { # <as> <compiler> <store> <root> <dir>
  pooled_built "$2" "$3" "$5/scratch" put > "$5/built.log" 2>&1 || { tail -n 5 "$5/built.log" >&2; echo "$1: what its root is to hold does not build at $TREE" >&2; return 1; }
  left_alone "TMPDIR=$5/scratch" || { echo "$1: a job of what was built for its root did not end in $HELD_S s" >&2; return 1; }
  graphs_laid "$2" "$3" "$4" "$5/scratch" || { echo "$1: its graphs are not laid" >&2; return 1; }
}
# The store <store> filled as a put fills the one it packs, and compacted as that is: EACH SIDE OF A LANDING'S TABLE IS FILLED BY THIS, so
# none reads how its store came to be.
store_filled() { # <as> <compiler> <store> <dir>
  local root; root=$(root_of "$2"); [ -n "$root" ] || { echo "$1: its compiler names no store root" >&2; return 1; }
  put_built "$1" "$2" "$3" "$root" "$4" || return 1; emptied "$4/scratch"
  leaned "$2" "$root" "$3" > "$4/leaned" || { echo "$1: its store was not compacted" >&2; return 1; }
}
trunk_put() { # <commit> [<avra3> [<word>]]
  if ! over_copy; then over_run trunk_put "$@"; return; fi
  local c=$1 t=$TRUNKS/$1 root w s mb was t0 lost check pack own=$STORE
  local STORE=${AVRA_MACHINE_STORE_DIR:-$STORE}
  put_begun "$@" || return 1
  # what the pool is to hold is built here first, so no script that asks for a put can leave it out
  put_built "trunk-put $c" "$t/avra3" "$STORE" "$root" "$w" || { emptied "$w"; return 1; }
  stepped "what it is to hold built"
  # no other lane writes a store of the asking run's own, so whoever still does is waited for
  [ "$STORE" = "$own" ] || SETTLED_S=ended
  was=$(du -sm "$STORE/engine3/$root" | cut -f1)
  settled "$root" "$w" && leaned "$t/avra3" "$root" "$w" > "$w/leaned" || { emptied "$w"; echo "trunk-put $c: its root could not be linked and compacted" >&2; return 1; }
  mb=$(tail -n 1 "$w/leaned"); echo "of $was MB: $(head -n 1 "$w/leaned")"
  lost=$(packages_lost < "$w/leaned"); [ -z "$lost" ] || { emptied "$w"; echo "trunk-put $c: the compaction let go of what was kept of $lost, since records it reaches lie nowhere: build it again at $TREE, then ask again" >&2; return 1; }
  stepped "linked and compacted"
  [ "$mb" -le "$POOL_MOST" ] || { emptied "$w"; echo "trunk-put $c: $mb MB is more than the $POOL_MOST MB a runner lays" >&2; return 1; }
  [ "$(free_mb)" -ge $((mb / 3 + 512)) ] || { emptied "$w"; echo "trunk-put $c: $(free_mb) MB free, too few to pack $mb MB" >&2; return 1; }
  # before anything is asked of it, since an answer keeps what it learned there
  ( cd "$w/engine3/$root" && find blobs segments -type f | LC_ALL=C sort ) > "$w/new"; packed "$w" "$root" < "$w/new" || { emptied "$w"; echo "trunk-put $c: not packed" >&2; return 1; }
  stepped packed
  held_whole "$t/avra3" "$root" "$w" > "$w/told"; s=$?
  [ $s != 2 ] || { cat "$w/told" >&2; emptied "$w"; echo "trunk-put $c: a build that asks what is packed of $STORE/engine3/$root, $was MB, FAILED, so nothing says whether it holds what it is to" >&2; return 1; }
  [ $s = 0 ] || { cat "$w/told" >&2; emptied "$w"; echo "trunk-put $c: what is packed of $STORE/engine3/$root, $was MB, does not hold what it is to" >&2; return 1; }
  cat "$w/told"
  left_alone "AVRA_MACHINE_STORE_DIR=$w" || { emptied "$w"; echo "trunk-put $c: a job of its root did not end in $HELD_S s, so it cannot be packed whole" >&2; return 1; }
  stepped "asked again"
  ( verified "$t/avra3" "$w" || { echo "trunk-put $c: a kept build of its root reaches what lies nowhere in it" >&2; exit 1; } ) & check=$!
  pack_sent "$c" "$w" "$root" "$mb" "" "$check" "${3:-}" && if [ -n "${3:-}" ]; then pool_up "$w/told" "$pack.told"; else pack_named "$c" "$w/told"; fi || { emptied "$w"; return 1; }
  stepped "sent and verified"; echo "$steps"
  # this runner's own root holds it only where it was put from there and nothing was compacted for it: else it is brought as any is
  [ "$STORE" != "$own" ] || ! { echo "- $root"; cat "$w/new"; } > "$w/names" || ! linked_whole "$w/names" "$own" 2>/dev/null || pack_known "$t" "$w/chain" "$root" "$w/new"
  echo "$mb MB as $(( $(cat "$w"/part.* | wc -c) >> 20 )) MB in $(($(date +%s) - t0)) s: $root"; emptied "$w"
}
# THE PACK OF A PROOF GOES ON ONCE THAT HAS ENDED, by itself. <dir> is where the proof keeps what it came to, and all it answered stands there
# as `ahead`. The run that began it may end and another begin meanwhile: it works over a copy of the tree and a /tmp of its own, and holds
# `ahead.lock` until it is through. What did not go up is begun once more, over what was built for it. `ahead.ended` says how it ended.
trunk_ahead() { # <commit> <avra3> <dir> <word>
  local c=$1 d word=$4 t s=1 n over=(); d=$(readlink -f "$3"); t=$d/ahead.tmp
  find "$d/ahead.begun" "$d/ahead.ended" -delete 2>/dev/null; mkdir -p "$t/tree" "$t/$SHARED_TMP" && cp -p "$2" "$t/avra3" || return 1
  if lays_tree; then
    find "$TREE" -mindepth 1 -maxdepth 1 ! -name build ! -name .git -exec cp -Rp {} "$t/tree/" ';' || return 1
    mkdir -p "$t/tree/build"; over=(env PUT_OVER=1)
  fi
  : > "$d/ahead.begun"
  for n in 1 2; do
    OWN_TMP=$t in_tree "$t/tree" "${over[@]}" env PATH="$PATH" TMPDIR="$t" AVRA_MACHINE_STORE_DIR="$d/ahead" bash "$SELF" trunk-put "$c" "$t/avra3" "$word" && { s=0; break; }
  done
  emptied "$t"; echo "$s" > "$d/ahead.ended"; return "$s"
}
# How that stands in <dir>: `none` was begun, or it is `going`, or `up`, with what each step took and how large it is, or `failed` and its last words.
ahead_at() { # <dir>
  if [ ! -e "$1/ahead.lock" ]; then echo none
  elif ! perl -MFcntl=:flock -e 'open my $f, "<", shift or exit 1; exit !flock $f, LOCK_SH | LOCK_NB' "$1/ahead.lock"; then echo going
  elif [ "$(cat "$1/ahead.ended" 2>/dev/null)" = 0 ]; then echo "up $(tail -n 2 "$1/ahead.said" 2>/dev/null | paste -sd ';' -)"
  else echo "failed $(tail -n 2 "$1/ahead.said" 2>/dev/null | tr '\n' ' ')"; fi
}
# Whoever goes on from what stands in <dir> waits for that, AHEAD_S at the most, and hears how it stands where any was begun.
AHEAD_S=${WARM_AHEAD_S:-900}
ahead_awaited() { # <dir>
  local n=0 at; at=$(ahead_at "$1")
  while [ "$at" = going ] && [ "$n" -lt "$AHEAD_S" ]; do sleep 1; n=$((n + 1)); at=$(ahead_at "$1"); done
  [ "$at" = none ] || echo "    the pack of what the proof answered, waited for $n s: $at"
}
# What the pool holds as <as>'s told as <commit>'s too, whose claim goes: the packs stay under the names they were put by. It fails, and
# names nothing, where a part of one is there no more.
trunk_named() { # <commit> <as>
  local told
  pool_there || { echo "trunk-named $1: this runner's boot holds no pool" >&2; return 1; }
  told=$(packs_told "$2"); [ -n "$told" ] || { echo "trunk-named $1: the pool holds none of $2" >&2; return 1; }
  sed 1d <<< "$told" | packs_stand || { echo "trunk-named $1: a part of $2 is gone from the pool" >&2; return 1; }
  pool_off "trunk-$1"; pool_up <(echo "$told") "trunk-$1" || { echo "trunk-named $1: what tells of it did not go up" >&2; return 1; }
  pool_off "trunk-$1.claim"; echo named
}
# The packs <told> tells of laid in <dir> with the compiler they are of, or that compiler alone: it fails where they did not come whole.
trunk_unpacked() { # <told> <dir> [only]
  local root sum chain; read -r _ root _ sum <<< "$1"; chain=$(sed 1d <<< "$1")
  { [ -n "${3:-}" ] || packs_laid "$root" "$2" <<< "$chain"; } && { [ -x "$2/avra3" ] || pack_brought "$(tail -n 1 <<< "$chain")" "$root" "$2" only; } &&
    [ "$(sha256sum "$2/avra3" | cut -d' ' -f1)" = "$sum" ]
}
# Whether a line here would be given a compiler older than LATE_S while the pool holds <commit>'s, which is laid in seconds: what kept it
# from here is a fault, and a line judged by one so old is judged wrong.
LATE_S=${WARM_LATE_S:-10800}
given_late() { # <commit> [<lane>]
  local g; g=$(given "${2:-}"); [ -x "$g" ] && [ ! -x "$TRUNKS/$1/avra3" ] && [ $(($(date +%s) - $(stat -c %Y "$g"))) -gt "$LATE_S" ] && pool_has "$1"
}
# The store <dir> gone in one step for whoever looks for it, and then what it held: a run that begins as it goes finds it whole or not at all.
# LET_GO says its name.
shed() { # <dir>
  local to=$TEMP/shed-${1##*/}.$$; mkdir -p "$TEMP"
  # the shared stores laid since name one of an older store by a link, which would name nothing
  [ -z "${STORES:-}" ] || find "$STORES" -mindepth 2 -maxdepth 2 -type l -lname "$(readlink -f "$1")" -delete 2>/dev/null
  mv "$1" "$to" 2>/dev/null && { LET_GO="${LET_GO:-} ${1##*/}"; emptied "$to"; }
}
# Whether no run at work may still want the folder <dir>, which one made by hand and no live line names as its store: none is older than it,
# none says its name in its line, in what that reads or in a script of its tree one of them calls, and no process stands in it, holds it
# open or was told of it. Where that cannot be read, one may.
unwanted() { # <dir>
  local as=; ! lays_tree || as="sudo -n"
  [ "$(echo "$1" | $as perl -e '
    my ($w, $lanes, $tree) = @ARGV; chomp(my $d = <STDIN>); my ($name) = $d =~ m{([^/]+)$}; my $made = (stat $d)[9] or exit;
    my $named = qr{/\Q$name\E(?![\w.-])};
    sub said { my $f = shift; return "" if !-f $f || -s _ > 1 << 21; open my $h, "<", $f or return ""; local $/; <$h> // "" }
    for my $f (glob "$w/live/*") {
      my $since = (stat $f)[9]; exit if !$since || $since <= $made;
      my ($run) = $f =~ m{([^/]+)$}; my ($lane) = said($f) =~ /^(\S+)/; my %read;
      my @text = map { said("$w/runs/$run/$_") } "line", "in";
      while (@text) {
        my $t = shift @text; exit if $t =~ $named;
        for ($t =~ m{[\w./+-]+}g) { s{^\Q$tree\E/|^\./}{}; push @text, said("$lanes/$lane/$_") if m{^[^/].*\.(?:sh|in|js|pl)$} && !$read{$_}++ }
      }
    }
    for my $p (glob "/proc/[0-9]*") {
      my $told = join "\n", map { readlink($_) // "" } "$p/cwd", "$p/root", "$p/exe", glob "$p/fd/*";
      for my $f ("maps", "environ", "cmdline") { open my $h, "<", "$p/$f" or next; local $/; $told .= "\n" . (<$h> // "") }
      exit if $told =~ m{/(?:own|store|stores/[^/\s]+)$named};
    }
    print "unwanted"' "$W" "$LANES" "$TREE")" = unwanted ]
}
# The stores of a run's own that no live run names, and nothing wrote for OWN_MINUTES, gone, a landing's line's after LINE_MINUTES: each run
# touches its own as it begins and ends. So do the folders lanes made by hand, there or beside what the tools keep in a shared store,
# never before HAND_MINUTES, since none of them comes back by itself.
HAND_MINUTES=30
stale_stores() {
  local live d name old
  live=$(awk '$4 ~ /^own:/ { sub(/^own:/, "", $4); print $4 }' "$W"/live/* 2>/dev/null)
  for d in "$NAMED"/* ${STORES:+"$STORES"/*/*}; do
    [ -d "$d" ] && [ ! -L "$d" ] || continue
    name=${d##*/}; old=$OWN_MINUTES
    case $d in "$NAMED"/*) ! printf '%s\n' "$live" | grep -qxF "$name" || continue ;; *) case $name in engine*|answers|wisp2-*) continue ;; esac ;; esac
    case $name in line-*) old=$LINE_MINUTES ;; beside-*) ;; *) [ "$old" -ge "$HAND_MINUTES" ] || old=$HAND_MINUTES ;; esac
    [ -z "$(find "$d" -mmin -"$old" -print -quit 2>/dev/null)" ] || continue
    case $name in line-*|beside-*) ;; *) unwanted "$d" || continue ;; esac
    shed "$d"
  done
}
# The named store of the live run <run> marked used, so its wait is counted from the end of the last run there.
own_used() { # <run>
  local o; o=$(own_dir "$1" "$(cut -d' ' -f4 "$W/live/$1")"); [ -z "$o" ] || [ ! -d "$o" ] || touch "$o"
}
# Where fewer than <mb> MB stand free: those stores gone by shorter and shorter waits, until as many do.
# Each begins as links to what the shared store holds, so one that comes back costs its next run a colder start alone, and a
# lane that was here in the last half hour finds its own, as it does its home.
OWN_WAITS="180 60 30"
own_shed() { # <mb>
  local OWN_MINUTES; for OWN_MINUTES in $OWN_WAITS; do [ "$(free_mb)" -ge "$1" ] || stale_stores; done
}
# The same while the run <run> is at work, once its disk has less than a run begins with, at most once a minute: it is told what went.
own_lacking() { # <run>
  local LET_GO= was; was=$(free_mb)
  [ "$was" -lt "$FLOOR" ] && [ -z "$(find "$W/runs/$1/cleared" -mmin -1 2>/dev/null)" ] || return 0
  touch "$W/runs/$1/cleared"; own_shed "$ROOMY"
  [ -z "$LET_GO" ] || echo "remote: this runner's disk had $was MB left, so it let go of what no live run names and nothing wrote for a while:$LET_GO; $(free_mb) MB are free now" >> "$W/runs/$1/err"
}
