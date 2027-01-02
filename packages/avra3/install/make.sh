#!/bin/sh
# Makes a release of the tree this script stands in, for this machine's system and processor, to run on the oldest system it is for.
#
#   sh make.sh <release> <private key> <from> <out>
#
# LLVM and lld by llvm.sh, kept in <out>/llvm and made once; the tree's compiler from its seed; that compiler built by itself with
# both inside; and the release by release.sh. It gives nothing out. On Linux all of it is in a container of BASE, which DOCKER names
# what runs, `docker` where it is not said. On a Mac it is on the machine itself, with Apple's tools and Homebrew's `BREWED`, for the
# least macOS llvm.sh names.
set -eu

BASE=almalinux:9

# What the base lacks to make one.
TOOLS='clang lld lld-devel llvm llvm-devel cmake ninja-build python3 git xz zstd tar openssl findutils procps-ng glibc-devel libstdc++-devel'

# What a Mac makes one with, beside Apple's tools: LLVM of the version llvm.sh makes.
BREWED='llvm@22 lld@22 cmake ninja zstd xz openssl@3'

# What of the tree a release is made from and tried by, and all that the making of one is given. A change in any of it is a release to make:
# wisp2's landing (packages/wisp2/commands/land_release.av) and the runner that makes one (packages/wisp2/remote/host/release.sh) read it
# here. The rest moves none, since none holds it or is made or tried by it: wisp2 and the other packages, docs/, and the rest of tools/.
# One is made from nothing but these, so a folder forgotten here fails the release, and is never passed over in silence.
TREE='packages/avra3 packages/std-* packages/new-tool packages/new-web packages/pack packages/dev tools/wasm-node.mjs runtime bootstrap conjure avra.toml'
# Of those, whose tests move none: a release holds no test of them. What a project is begun from keeps its own there.
TESTLESS='packages/avra3 packages/std-* packages/pack packages/dev'

here=$(cd "$(dirname "$0")" && pwd)

in_container() {
    release=$1 key=$(cd "$(dirname "$2")" && pwd)/$(basename "$2") from=$3
    mkdir -p "$4"
    out=$(cd "$4" && pwd) tree=$(cd "$here/../../.." && pwd)
    ${DOCKER:-docker} run --rm -v "$tree:/tree:ro" -v "$key:/key:ro" -v "$out:/out" $BASE \
        sh /tree/packages/avra3/install/make.sh inside "$release" "$from"
}

. "$here/step.sh"

tools() {
    dnf install -y -q dnf-plugins-core && dnf config-manager --set-enabled crb && dnf install -y -q $TOOLS
}

# The LLVM the release holds, with the tools and shared libraries `$@` beside it: the compiler that makes the release runs on those.
prefix() {
    file=$(sh "$here/llvm.sh" "$out/llvm" $llvm_key | tail -1) && [ -f "$file" ] &&
        zstd -dc --long=27 "$file" | tar -xf - -C "$(dirname "$LLVM_PREFIX")" && mkdir -p "$LLVM_PREFIX/bin" || return 1
    for f in "$@"; do
        case $f in */lib*/lib*) ln -sf "$f" "$LLVM_PREFIX/lib/" ;; *) ln -sf "$f" "$LLVM_PREFIX/bin/" ;; esac || return 1
    done
}

tree() {
    mkdir "$built_in" && for t in $(cd "$tree" && echo $TREE); do
        mkdir -p "$(dirname "$built_in/$t")" && cp -R "$tree/$t" "$built_in/$t" || return 1
    done
    find "$built_in" -name build -type d -prune -exec rm -rf {} +
    cd "$built_in" && git init -q .
}

# The compiler built by itself, LLVM and lld inside, with no name in it that only a debugger reads.
whole() {
    AVRA_LLVM_INSIDE=AVRA_LLVM_INSIDE AVRA_LLVM_ARCHIVES=$LLVM_PREFIX/lib AVRA_LLVM_ARCHIVE=avra_llvm \
        AVRA_STD=$built_in/packages build/avra3 packages/avra3 link=whole && llvm-strip -o "$made" packages/avra3/build/avra3
}

released() { sh "$here/release.sh" "$made" "$built_in" "$1" "$key" "$2" "$out"; }

# The libraries the compiler made asks of the system it runs on.
needs() { if [ "$(uname -s)" = Darwin ]; then /usr/bin/otool -L "$made" | sed 1d; else ldd "$made"; fi | awk '{ print $1 }' | tr '\n' ' '; }

# The release `$1`, to be fetched from `$2`, once what makes it stands; the rest is what `prefix` lays beside its LLVM. No name here is one
# `step` holds: `most`, `what`, `from`, `told`, `work`, `gone`.
made() {
    release=$1 served=$2
    shift 2
    export CC=clang LC_ALL=C NO_COLOR=1
    step 9000 "LLVM and lld" prefix "$@"
    step 1800 "the tree" tree
    cd "$built_in"
    step 1800 "its compiler, from the seed" ./conjure
    step 1800 "its compiler with LLVM inside" whole
    say "$(wc -c <"$made" | tr -d ' ') octets, needs $(needs)"
    step 1800 "the release" released "$release" "$served"
    say "$(tail -1 "$SAID")"
}

inside() {
    tree=/tree out=/out key=/key built_in=/work made=/tmp/avra llvm_key=/key
    export LLVM_PREFIX=/llvm HOME=/root AVRA_MACHINE_STORE_DIR=/tmp/store
    . /etc/os-release
    say "$PRETTY_NAME, $(uname -m), glibc $(getconf GNU_LIBC_VERSION | cut -d' ' -f2)"
    step 1800 "what it is made with" tools
    made "$1" "$2" /usr/bin/clang* /usr/bin/llvm-* /usr/bin/ld.lld /usr/bin/lld /usr/lib64/libLLVM*.so* /usr/lib64/liblld*.so*
}

on_mac() {
    key=$(cd "$(dirname "$2")" && pwd)/$(basename "$2") tree=$(cd "$here/../../.." && pwd) llvm_key=
    [ -f "$here/llvm.macos" ] || { echo "make.sh: no sha256 names the LLVM a Mac's release holds: $here/llvm.macos is gone" >&2; exit 2; }
    mkdir -p "$4"
    out=$(cd "$4" && pwd) at=$(cd "$(mktemp -d)" && pwd -P)
    trap 'rm -rf "$at"' EXIT
    built_in=$at/work made=$at/avra SAID=$at/said
    export LLVM_PREFIX="$at/llvm" AVRA_MACHINE_STORE_DIR="$at/store"
    MACOSX_DEPLOYMENT_TARGET=$(sed -n 's/^MACOS=\([0-9.]*\).*/\1/p' "$here/llvm.sh")
    export MACOSX_DEPLOYMENT_TARGET
    for t in $BREWED; do
        [ -d "$(brew --prefix "$t")/bin" ] || { echo "make.sh: brew install $BREWED" >&2; exit 2; }
        PATH=$(brew --prefix "$t")/bin:$PATH
    done
    say "macOS $(sw_vers -productVersion), $(uname -m), for macOS $MACOSX_DEPLOYMENT_TARGET and later"
    llvm=$(brew --prefix llvm@22) lld=$(brew --prefix lld@22)
    made "$1" "$3" "$llvm"/bin/* "$lld"/bin/* "$llvm"/lib/libLLVM*.dylib "$lld"/lib/liblld*.dylib
}

case ${1:-} in
    inside) inside "$2" "$3" ;;
    *)
        [ $# = 4 ] || { sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2; }
        if [ "$(uname -s)" = Darwin ]; then on_mac "$@"; else in_container "$@"; fi
        ;;
esac
