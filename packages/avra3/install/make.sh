#!/bin/sh
# Makes a Linux release of the tree this script stands in, for this machine's processor, on the oldest system it is for.
#
#   sh make.sh <release> <private key> <from> <out>
#
# In a container of BASE: LLVM and lld by llvm.sh, kept in <out>/llvm and made once; the tree's compiler from its seed; that
# compiler built by itself with both inside; and the release by release.sh. It gives nothing out. DOCKER names what runs a
# container, `docker` where it is not said.
set -eu

BASE=almalinux:9

# What the base lacks to make one.
TOOLS='clang lld lld-devel llvm llvm-devel cmake ninja-build python3 git xz zstd tar openssl findutils procps-ng glibc-devel libstdc++-devel'

# What of the tree a release is made from.
TREE='packages runtime bootstrap tools conjure avra.toml'

here=$(cd "$(dirname "$0")" && pwd)

outside() {
    release=$1 key=$(cd "$(dirname "$2")" && pwd)/$(basename "$2") from=$3
    mkdir -p "$4"
    out=$(cd "$4" && pwd) tree=$(cd "$here/../../.." && pwd)
    ${DOCKER:-docker} run --rm -v "$tree:/tree:ro" -v "$key:/key:ro" -v "$out:/out" $BASE \
        sh /tree/packages/avra3/install/make.sh inside "$release" "$from"
}

began=$(date +%s)
say() { echo "[$(($(date +%s) - began))] $*"; }
# `$2...` run, its words shown only where it fails.
step() {
    what=$1
    shift
    "$@" >/tmp/said 2>&1 || { tail -30 /tmp/said; say "$what: FAILED"; exit 1; }
    say "$what"
}

tools() {
    dnf install -y -q dnf-plugins-core && dnf config-manager --set-enabled crb && dnf install -y -q $TOOLS
}

# The LLVM the release holds, with the base's own tools and shared library beside it: the compiler that makes the release runs
# on those.
prefix() {
    file=$(sh "$here/llvm.sh" /out/llvm /key | tail -1) && [ -f "$file" ] &&
        zstd -dc --long=27 "$file" | tar -xf - -C / && mkdir -p $LLVM_PREFIX/bin &&
        for t in /usr/bin/clang* /usr/bin/llvm-* /usr/bin/ld.lld /usr/bin/lld; do ln -s "$t" $LLVM_PREFIX/bin/; done &&
        for l in /usr/lib64/libLLVM*.so* /usr/lib64/liblld*.so*; do ln -s "$l" $LLVM_PREFIX/lib/; done
}

tree() {
    mkdir /work && for t in $TREE; do cp -R "/tree/$t" /work/ || return 1; done
    find /work -name build -type d -prune -exec rm -rf {} +
    cd /work && git init -q .
}

# The compiler built by itself, LLVM and lld inside, with no name in it that only a debugger reads.
whole() {
    AVRA_LLVM_INSIDE=AVRA_LLVM_INSIDE AVRA_LLVM_ARCHIVES=$LLVM_PREFIX/lib AVRA_LLVM_ARCHIVE=avra_llvm \
        AVRA_STD=/work/packages build/avra3 packages/avra3 link=whole && llvm-strip -o /tmp/avra packages/avra3/build/avra3
}

released() { sh "$here/release.sh" /tmp/avra /work "$1" /key "$2" /out; }

inside() {
    export LLVM_PREFIX=/llvm CC=clang HOME=/root LC_ALL=C NO_COLOR=1 AVRA_MACHINE_STORE_DIR=/tmp/store
    . /etc/os-release
    say "$PRETTY_NAME, $(uname -m), glibc $(getconf GNU_LIBC_VERSION | cut -d' ' -f2)"
    step "what it is made with" tools
    step "LLVM and lld" prefix
    step "the tree" tree
    cd /work
    step "its compiler, from the seed" ./conjure
    step "its compiler with LLVM inside" whole
    say "$(stat -c %s /tmp/avra) octets, needs $(ldd /tmp/avra | awk '{ print $1 }' | tr '\n' ' ')"
    step "the release" released "$1" "$2"
    say "$(tail -1 /tmp/said)"
}

case ${1:-} in
    inside) inside "$2" "$3" ;;
    *) [ $# = 4 ] || { sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 2; }; outside "$@" ;;
esac
