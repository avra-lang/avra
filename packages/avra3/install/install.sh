#!/bin/sh
# Lays a release of Avra under ~/.avra, and nothing anywhere else.
#
#   sh install.sh             the newest release
#   sh install.sh <release>   that one, an older one too
#   sh install.sh back        the one that stood before, which is still here
#
# A release is a list and an archive. The list, signed by the key below, says what the archive weighs and sums to; nothing
# of the archive is unpacked before both hold. It is unpacked aside, started once, and named by one rename, so what stands
# is a whole release at every moment: whatever goes wrong before that, the one before stands untouched.
#
#   AVRA_FROM   where releases are fetched from
#   AVRA_HOME   where they are laid, ~/.avra where it is not said
set -u
umask 022

# The key's public half and where releases are fetched from, as whoever signed the release wrote them here. The installer inside an
# archive holds neither, and reads what the one that laid it wrote beside it.
KEY='@KEY@'
GIVEN='@FROM@'
HOME_AT=${AVRA_HOME:-${HOME:-}/.avra}

say() { printf '%s\n' "$*"; }

# Ends it: what went wrong, then what to do. What stood stands.
fail() {
    printf 'avra is not installed: %s\n  = help: %s\n' "$1" "$2" >&2
    stands=$(standing)
    [ -z "$stands" ] || printf '  avra %s stands as it did\n' "$stands" >&2
    exit 1
}

# The key and the address this runs by. Without the key nothing is fetched: what cannot be checked is not laid.
trusted() {
    beside=$(dirname "$0")
    case $KEY in @*) KEY=$(cat "$beside/key" 2>/dev/null) GIVEN=$(cat "$beside/from" 2>/dev/null) ;; esac
    # an Ed25519 key's public half is so long, whoever's it is
    [ ${#KEY} = 60 ] || fail "avra's key, which stood in \`$beside/key\`, is gone or no key, so nothing it fetches could be checked" "fetch this script again from where you first did, and run that"
    FROM=${AVRA_FROM:-$GIVEN}
    [ -n "$FROM" ] || fail "\`$beside/from\`, which says where avra is fetched from, is gone" "fetch this script again from where you first did, and run that"
}

# The release `~/.avra/bin/avra` names; nothing where none does.
standing() {
    to=$(readlink "$HOME_AT/bin/avra" 2>/dev/null) || return 0
    to=${to#../versions/}
    printf '%s' "${to%/bin/avra}"
}

# The machine as a release names it.
machine() {
    case $(uname -m) in
        aarch64 | arm64) cpu=arm64 ;;
        x86_64 | amd64)
            cpu=x86_64
            # a shell of Intel's on Apple's processor says it is Intel's
            [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" != 1 ] || cpu=arm64
            ;;
        *) fail "no release is made for a $(uname -m)" "a release is made for arm64 and x86_64" ;;
    esac
    case $(uname -s) in
        Linux) ;;
        Darwin)
            [ $cpu = arm64 ] || fail "no release is made for a Mac of Intel's" "a release is made for Macs of Apple's own processors"
            printf 'macos-%s' $cpu
            return
            ;;
        *) fail "no release is made for $(uname -s)" "a release is made for Linux and macOS" ;;
    esac
    [ -n "$(glibc)" ] || fail "this Linux has no glibc, which avra is linked to" "use a Linux that has it: Ubuntu, Debian or Fedora"
    printf 'linux-%s' $cpu
}

# The version of this machine's glibc; nothing where it has none.
glibc() { getconf GNU_LIBC_VERSION 2>/dev/null | cut -d' ' -f2; }

mac() { [ "$(uname -s)" = Darwin ]; }

# The words that add `$@` to this system.
adds() {
    if command -v apt-get >/dev/null; then say "sudo apt-get install --no-install-recommends $*"
    elif command -v dnf >/dev/null; then say "sudo dnf install $*"
    else say "install $*"; fi
}

# What this machine lacks, looked for at once: told now where the list cannot be fetched without it, else once the list says
# that the release runs here at all. A Mac comes with all of it.
needs() {
    lacks=
    if mac; then by=ssh-keygen; else by=zstd; fi
    for t in curl openssl tar $by; do command -v $t >/dev/null || lacks="$lacks $t"; done
    # what a program is linked with: the C library's development files
    if ! mac && [ ! -e /usr/include/features.h ]; then
        if command -v dnf >/dev/null; then lacks="$lacks glibc-devel"; else lacks="$lacks libc6-dev"; fi
    fi
    # the authorities an https address is held to: without its recommended packages, apt's curl comes with none
    ! command -v apt-get >/dev/null || [ -e /etc/ssl/certs/ca-certificates.crt ] || lacks="$lacks ca-certificates"
    case "$lacks " in *' curl '* | *' openssl '* | *' ca-certificates '*) lacking ;; esac
}

lacking() { [ -z "$lacks" ] || fail "it needs$lacks" "run \`$(adds$lacks)\`, then this again"; }

# `$1` fetched to `$2`, over https alone but from this machine.
fetched() {
    case $FROM in
        https://*) only='=https' ;;
        http://127.0.0.1:* | http://localhost:*) only='=http' ;;
        *) fail "a release is fetched over https, and \`$FROM\` is not" "give AVRA_FROM an https address" ;;
    esac
    # its words are held here, not on a disk that may be the one that is full
    why=$(curl --proto "$only" --proto-redir "$only" -fsSL --retry 2 --speed-limit 1000 --speed-time 60 -o "$2" "$FROM/$1" 2>&1) ||
        fail "\`$FROM/$1\` did not come whole: $(printf '%s\n' "$why" | tail -1)" "see that this machine reaches it and has room on its disk, then run this again"
}

# What the list says of `$1`.
told() { sed -n "s/^$1 //p" "$NEW/list" | head -1; }

# This process's turn: one install at a time over one home. A turn whose process is gone is nobody's.
begun() {
    mkdir -p "$HOME_AT/bin" "$HOME_AT/versions" 2>/dev/null || fail "\`$HOME_AT\` cannot be written" "make it yours, or name another by AVRA_HOME"
    TURN=$HOME_AT/versions/.turn
    if ! ln -s $$ "$TURN" 2>/dev/null; then
        by=$(readlink "$TURN" 2>/dev/null) || fail "\`$HOME_AT/versions\` cannot be written" "see that it is yours and its disk has room"
        ! kill -0 "$by" 2>/dev/null || fail "another install is at work, process $by" "wait for it to end, then run this again"
        mv "$TURN" "$HOME_AT/versions/.old-turn.$$" 2>/dev/null
        ln -s $$ "$TURN" 2>/dev/null || fail "another install began just now" "wait for it to end, then run this again"
    fi
    NEW=$HOME_AT/versions/.new.$$
    trap ended EXIT
    trap 'exit 130' HUP INT TERM
    # what installs that were stopped left
    for left in "$HOME_AT"/versions/.new.* "$HOME_AT"/versions/.old-turn.* "$HOME_AT"/bin/.avra.*; do gone "$left"; done
    mkdir "$NEW" 2>/dev/null || fail "\`$HOME_AT/versions\` cannot be written" "see that its disk has room"
}

gone() { rm -rf "$1"; }

ended() {
    gone "$NEW"
    [ "$(readlink "$TURN" 2>/dev/null)" != $$ ] || rm -f "$TURN"
}

unsigned() { fail "the list of \`$FROM\` is not signed by the key this installer trusts" "do not use what it offers; fetch this script again from where you first did, and say so to avra if it stays"; }

held_key() { printf '%s\n' '-----BEGIN PUBLIC KEY-----' "$KEY" '-----END PUBLIC KEY-----'; }

# This machine's openssl held to what checks a signature of this kind: one before 3.0 reads no list.
signature_read() {
    held_key | openssl pkey -pubin -noout 2>/dev/null && openssl pkeyutl -help 2>&1 | grep -q -e -rawin ||
        fail "$(openssl version) cannot check avra's signature, which takes OpenSSL 3.0 or later" "run \`$(adds openssl)\`, and have it found before that one"
}

# Whether the key signed the list, by the signature beside it that this machine reads: a Mac's own openssl reads no key of this kind, and
# its ssh-keygen does, in SSH's form.
signed() {
    if mac; then
        blob=$({ printf '\0\0\0\013ssh-ed25519\0\0\0\040'; printf '%s\n' "$KEY" | openssl base64 -d -A | tail -c 32; } | openssl base64 -A)
        printf 'avra namespaces="avra" ssh-ed25519 %s\n' "$blob" >"$NEW/key"
        ssh-keygen -Y verify -f "$NEW/key" -I avra -n avra -s "$NEW/list.sig" <"$NEW/list" >/dev/null 2>&1
    else
        signature_read
        held_key >"$NEW/key"
        openssl pkeyutl -verify -pubin -inkey "$NEW/key" -rawin -in "$NEW/list" -sigfile "$NEW/list.sig" >/dev/null 2>&1
    fi
}

# The list of the release `$1` for this machine, held to its signature.
listed() {
    if mac; then kind=sshsig; else kind=sig; fi
    fetched "$1/$MACHINE.list" "$NEW/list"
    fetched "$1/$MACHINE.list.$kind" "$NEW/list.sig"
    runs_here
    signed || unsigned
    RELEASE=$(told release)
    [ "$(told machine)" = "$MACHINE" ] || fail "the list is $(told machine)'s, and this machine is $MACHINE" "run this again; say so to avra if it stays"
    case $RELEASE in '' | .* | */* | *[!A-Za-z0-9._-]*) fail "the list names no release" "run this again; say so to avra if it stays" ;; esac
    # a list signed once stays signed: an older one is no newest one
    [ "$1" != newest ] && [ "$1" != "$RELEASE" ] && fail "asked for $1, it was given $RELEASE" "run this again; say so to avra if it stays"
    was=$(sed -n 's/^made //p' "$HOME_AT/versions/$(standing)/list" 2>/dev/null | head -1)
    [ "$1" != newest ] || [ "$(told made)" -ge "${was:-0}" ] ||
        fail "what is offered as the newest, $RELEASE, is older than what stands" "name it to have it all the same: \`sh install.sh $RELEASE\`"
}

# The listed release held to this machine's glibc, or to its macOS: it runs on the one it was made for, which its list names, and on later ones.
# Before the signature is, since an older system's openssl reads none: a list not yet trusted can do no more here than refuse, and one
# that says anything but a version there is no list of avra's.
runs_here() {
    if mac; then
        oldest=$(told macos) here=$(sw_vers -productVersion) wants="macOS $(told macos) or later, and this Mac has"
        help="update it in System Settings, under General"
    else
        oldest=$(told glibc) here=$(glibc) wants="glibc $(told glibc) or later, and this Linux has"
        help="use a later system: Ubuntu 22.04 has 2.35, Debian 12 has 2.36"
    fi
    case $oldest in
        '') return ;;
        *[!0-9.]* | .* | *. | *.*.*) unsigned ;;
        *.*) ;;
        *) unsigned ;;
    esac
    [ "$(printf '%s\n%s\n' "$oldest" "$here" | sort -V | head -1)" = "$oldest" ] || fail "avra needs $wants $here" "$help"
}

# The archive of the listed release, held to its sum and unpacked aside.
unpacked() {
    room=$(df -Pk "$HOME_AT/versions" | awk 'NR == 2 { print $4 }')
    want=$((($(told size) + $(told laid)) / 1024))
    [ "$room" -ge "$want" ] || fail "it wants $((want / 1024)) MB, and the disk of \`$HOME_AT\` has $((room / 1024)) MB" "make room, or name another disk by AVRA_HOME"
    say "avra $RELEASE: $(($(told size) / 1000000)) MB"
    fetched "$(told archive)" "$NEW/archive"
    [ "$(openssl dgst -sha256 -r "$NEW/archive" | cut -d' ' -f1)" = "$(told sha256)" ] ||
        fail "the archive is not the one its list tells of: $(wc -c <"$NEW/archive" | tr -d ' ') octets of $(told size), or others" "run this again; say so to avra if it stays"
    mkdir "$NEW/laid"
    # its files are the installing user's (`o`), never those of a user here whose number the archive's maker had.
    # held here and not in a file: the disk that is full takes no word of it
    why=$({ if mac; then tar -xof "$NEW/archive" -C "$NEW/laid"; else zstd -dc --long=27 "$NEW/archive" | tar -xof - -C "$NEW/laid"; fi; } 2>&1) ||
        fail "the archive did not unpack: $(printf '%s\n' "$why" | head -n 1)" "see that the disk of \`$HOME_AT\` has room, then run this again"
    [ -x "$NEW/laid/bin/avra" ] || fail "no program may be run from the disk of \`$HOME_AT\`" "name another disk by AVRA_HOME, or have that one mounted without \`noexec\`"
    cp "$NEW/list" "$NEW/laid/list" && printf '%s\n' "$KEY" >"$NEW/laid/key" && printf '%s\n' "$GIVEN" >"$NEW/laid/from" || fail "\`$HOME_AT\` cannot be written" "see that its disk has room, then run this again"
    "$NEW/laid/bin/avra" --help >/dev/null 2>"$NEW/tar" || fail "it does not start here: $(head -1 "$NEW/tar")" "say so to avra, with that line and what \`uname -a\` says"
}

# `~/.avra/bin/avra` made to name the release `$1`, by one rename. The one it named is told as the one before.
pointed() {
    before=$(standing)
    ln -s "../versions/$1/bin/avra" "$HOME_AT/bin/.avra.$$" && mv -f "$HOME_AT/bin/.avra.$$" "$HOME_AT/bin/avra" ||
        fail "\`$HOME_AT/bin\` cannot be written" "see that it is yours and its disk has room, then run this again"
    [ -z "$before" ] || [ "$before" = "$1" ] || { printf '%s\n' "$before" >"$NEW/before" && mv -f "$NEW/before" "$HOME_AT/versions/before"; }
}

# Every release but the one that stands and the one before it, let go.
tidied() {
    for v in "$HOME_AT"/versions/*/; do
        v=$(basename "$v")
        [ "$v" = "$(standing)" ] || [ "$v" = "$(cat "$HOME_AT/versions/before" 2>/dev/null)" ] || [ "$v" = '*' ] || gone "$HOME_AT/versions/$v"
    done
}

# What this machine still wants, said and never done for its user.
after() {
    say "avra $(standing) is installed: $HOME_AT/bin/avra"
    case :$PATH: in *":$HOME_AT/bin:"*) ;; *) say "to call it by name: export PATH=\"$HOME_AT/bin:\$PATH\"" ;; esac
    was=$(cat "$HOME_AT/versions/before" 2>/dev/null)
    [ -z "$was" ] || say "avra $was is still here: \`sh $HOME_AT/versions/$(standing)/install.sh back\` goes back to it"
}

main() {
    [ $# -le 1 ] || fail "it takes one word" "\`sh install.sh\`, \`sh install.sh <release>\` or \`sh install.sh back\`"
    [ "$HOME_AT" != /.avra ] || fail "HOME is not set" "set it, or name a directory by AVRA_HOME"
    if [ "${1:-}" = back ]; then
        begun
        was=$(cat "$HOME_AT/versions/before" 2>/dev/null)
        [ -n "$was" ] && [ -x "$HOME_AT/versions/$was/bin/avra" ] || fail "no release stood before this one" "name the one you want: \`sh install.sh <release>\`"
        pointed "$was"
        after
        return
    fi
    trusted
    needs
    MACHINE=$(machine) || exit 1
    begun
    listed "${1:-newest}"
    lacking
    if [ ! -x "$HOME_AT/versions/$RELEASE/bin/avra" ]; then
        unpacked
        mv "$NEW/laid" "$HOME_AT/versions/$RELEASE" || fail "\`$HOME_AT/versions\` cannot be written" "see that it is yours, then run this again"
    fi
    pointed "$RELEASE"
    tidied
    after
}

# the last line, so a script that came in part does nothing
main "$@"
