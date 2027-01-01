#!/bin/sh
# Makes a release for the machine it runs on: what install.sh fetches.
#
#   sh release.sh <compiler> <tree> <release> <private key> <from> <out>
#
# <compiler> is an image with everything inside, <tree> the checkout it was made of, <private key> an Ed25519 key's file,
# <from> the address install.sh is to fetch from. In <out> it leaves install.sh, and <release>/ and newest/ with the list
# and its signature, the archive beside the first. LLVM_PREFIX's `page` holds what a page's module is made with
# (packages/std-link/src/module.av); on Linux it says too where LLVM's start files, builtins and unwinder stand, which a program is linked
# with where the release is laid (packages/std-link/src/gnu.av). On a Mac MACOSX_DEPLOYMENT_TARGET is the oldest macOS it is for.
set -eu
MOST_PACKED=58000000
compiler=$1 tree=$2 release=$3 key=$4 from=$5 out=$6
here=$(cd "$(dirname "$0")" && pwd)
laid=$(mktemp -d)
# the archive's own folder is this one, and a release root lays is for every user of the machine
chmod 755 "$laid"
trap 'rm -rf "$laid"' EXIT

case $(uname -s) in Linux) system=linux ;; Darwin) system=macos ;; *) exit 2 ;; esac
case $(uname -m) in aarch64 | arm64) machine=$system-arm64 ;; x86_64) machine=$system-x86_64 ;; *) exit 2 ;; esac

mkdir -p "$laid/bin" "$laid/packages" "$out/$release" "$out/newest"
cp "$compiler" "$laid/bin/avra"
cp -R "$tree/runtime" "$laid/runtime"
for p in "$tree"/packages/std-* "$tree"/packages/new-tool "$tree"/packages/new-web; do cp -R "$p" "$laid/packages/"; done
# std goes without its tests; what a project is begun from (packages/avra3/src/shapes.av) keeps its own
find "$laid/packages" -type d \( -path "*/std-*/tests" -o -name build -o -name .avra-cache \) -prune -exec rm -rf {} +
if [ $system = linux ]; then
    m=$(uname -m) near=$laid/packages/std-link/llvm
    # the newest of a name where LLVM keeps its runtime's files, by either way it lays them out
    of() { find "$LLVM_PREFIX/lib/clang/" -name "$1-$m$2" -path "*linux*" -o -path "*/$m-*linux*" -name "$1$2" | sort | tail -1; }
    cp -L "$(of clang_rt.crtbegin .o)" "$near/begin.o"
    cp -L "$(of clang_rt.crtend .o)" "$near/end.o"
    cp -L "$(of libclang_rt.builtins .a)" "$near/builtins.a"
    cp -L "$LLVM_PREFIX/lib/libunwind.a" "$near/unwind.a"
fi
mkdir "$laid/packages/std-link/page"
for f in include lib wasm-opt LICENSE.TXT; do cp -R "$LLVM_PREFIX/page/$f" "$laid/packages/std-link/page/"; done
# as it stands, with no key and no address in it: the archive is one, whoever signs its list
cp "$here/install.sh" "$laid/install.sh"

# the pack is made by the compiler as it is laid, of std as it is laid and the programs that say what of it ships; what its docs show
# of its specs, which it holds none of, is read in the checkout
cp -R "$tree/packages/pack" "$tree/packages/dev" "$laid/packages/"
AVRA_MACHINE_STORE_DIR="$laid/store" AVRA_STD_SPECS="$tree/packages" "$laid/bin/avra" build "$laid/packages" link=shipped
# What is alike of a folder's files together, by how a name ends.
alike() { find "$@" ! -type d | awk -F/ '{ end = $NF; if (!sub(/.*[.]/, "", end)) end = ""; print end "\t" $0 }' | sort | cut -f2-; }
# How many octets a folder of what is laid weighs, packed by itself as hard as a release is on Linux.
weight() (
    cd "$laid" && export LC_ALL=C && { find "$1" -type d | sort && alike "$1"; } |
        COPYFILE_DISABLE=1 tar --no-recursion -cf - -T - | zstd -T0 --ultra -22 --long=27 -q | wc -c | tr -d ' '
)
# std's answers and what a page is made with are most of what a user waits for, so the two together are held to a weight
answers=$(weight ./bin/avra.pack) page=$(weight ./packages/std-link/page)
echo "std's answers $answers and a page's files $page: $((answers + page)) octets packed, of at most $MOST_PACKED"
[ "$((answers + page))" -le $MOST_PACKED ] || { echo "release.sh: std's answers and a page's files are heavier than a release may carry" >&2; exit 1; }
# the dev server, which `avra dev` runs, stands beside the compiler; AVRA_ALONE: nothing writes to the store once it is built
cp "$(AVRA_ALONE=1 AVRA_MACHINE_STORE_DIR="$laid/store" "$laid/bin/avra" build "$laid/packages/dev" link=whole | tail -1)" "$laid/bin/avra-dev"
rm -rf "$laid/store" "$laid/packages/pack" "$laid/packages/dev"

# One order of the files, whatever the directory lists: the directories, what is alike together, by how its name ends, and the pack's own
# last, by name. A tenth smaller than in the directory's order at -19, and an install reads it back as fast, through the same window.
ordered() (
    cd "$laid" && export LC_ALL=C && find . -type d | sort
    alike . ! -path './bin/avra.pack/*'
    find ./bin/avra.pack ! -type d | sort
)
# The oldest system it runs on, and its C stands compiled for: on Linux the C library it is made on. Each is packed as its own system
# unpacks it, and a Mac brings no zstd.
if [ $system = linux ]; then
    oldest="glibc $(getconf GNU_LIBC_VERSION | cut -d' ' -f2)" archive=$release/$machine.tar.zst
    ordered | tar --no-recursion -cf - -C "$laid" -T - | zstd -T0 ${LEVEL:---ultra -22} --long=27 -q >"$out/$archive"
else
    oldest="macos $MACOSX_DEPLOYMENT_TARGET" archive=$release/$machine.tar.xz
    ordered | COPYFILE_DISABLE=1 tar --no-recursion -cf - -C "$laid" -T - | xz -T0 ${LEVEL:---lzma2=preset=9,dict=128MiB} >"$out/$archive"
fi
list=$out/$release/$machine.list
cat >"$list" <<END
release $release
machine $machine
made $(date +%s)
$oldest
archive $archive
size $(wc -c <"$out/$archive" | tr -d ' ')
sha256 $(openssl dgst -sha256 -r "$out/$archive" | cut -d' ' -f1)
laid $(($(du -sk "$laid" | cut -f1) * 1024))
END
cp "$list" "$out/newest/"
sh "$here/sign.sh" "$out" "$key" "$from"
echo "$release for $machine: $(sed -n 's/^size //p' "$list") octets, $(sed -n 's/^laid //p' "$list") laid"
