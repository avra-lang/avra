#!/bin/sh
# LLVM and lld for a release, made of their source: this processor's part and WebAssembly's, to be linked into the compiler; and what
# a page's module is made with beside them, WebAssembly's C library and `wasm-opt`.
#
#   sh llvm.sh <where made ones are kept> <private key>
#
# Run on the oldest system the release is for, with its clang, lld, llvm-ar, cmake and ninja. What it makes is one file, named by
# all it is made of, and signed; one that stands by that name with a good signature is made no second time. The last line it
# says is that file. Unpacked, it is an LLVM_PREFIX: LLVM's headers, lib/libavra_llvm.a, which holds LLVM, lld and the C++ library
# they are built over, and beside it LLVM's start files, builtins and unwinder. Its `page` holds the C library's headers and
# archives, WebAssembly's builtins, `wasm-opt`, and the licence of each.
set -eu
kept=$1 key=$2

VERSION=22.1.8
SOURCE=922f1817a0df7b1489272d18134ee0087a8b068828f87ac63b9861b1a9965888
FROM=https://github.com/llvm/llvm-project/releases/download/llvmorg-$VERSION/llvm-project-$VERSION.src.tar.xz

WASI=wasi-sdk-33
WASI_SOURCE=d6ad9eb089fc00b4fe980556125c133406668d23562e32fa273b5c4955eeefc3
WASI_FROM=https://github.com/WebAssembly/wasi-libc/archive/refs/tags/$WASI.tar.gz

BINARYEN=version_134
BINARYEN_SOURCE=009e0f68a5a9a688f56c78e0af1610b47cfb7439d7e2eee7791deb63c8eddbcd
BINARYEN_FROM=https://github.com/WebAssembly/binaryen/archive/refs/tags/$BINARYEN.tar.gz

say() { echo "$*" >&2; }
# `$2...` run, its words shown only where it fails.
step() {
    what=$1 began=$(date +%s)
    shift
    "$@" >"$work/said" 2>&1 || { tail -30 "$work/said" >&2; say "llvm: $what failed"; exit 1; }
    say "llvm: $what, $(($(date +%s) - began)) s"
}
sha() { openssl dgst -sha256 -r "$@" | cut -d' ' -f1; }

case $(uname -m) in aarch64) cpu=AArch64 ;; x86_64) cpu=X86 ;; *) say "llvm: no release is made for a $(uname -m)"; exit 2 ;; esac
triple=$(clang -print-target-triple)
name=llvm-$VERSION-$(printf '%s\n' "$SOURCE" "$triple" "$(getconf GNU_LIBC_VERSION)" "$(clang --version | head -1)" "$(sha "$0")" | openssl dgst -sha256 -r | cut -c1-16)
file=$kept/$name.tar.zst
signed() {
    openssl pkey -in "$key" -pubout -out "$work/public"
    openssl pkeyutl -verify -pubin -inkey "$work/public" -rawin -in "$file" -sigfile "$file.sig" >/dev/null 2>&1
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$kept"
if [ -f "$file.sig" ] && signed; then
    say "llvm: $name stands"
    echo "$file"
    exit 0
fi

prefix=$work/llvm source=$work/llvm-project-$VERSION.src
wasi=$work/wasi-libc-$WASI binaryen=$work/binaryen-$BINARYEN
# The source at `$1`, whose sha256 is `$2`, unpacked.
fetched() {
    curl -fsSL -o "$work/source" "$1" &&
    { [ "$(sha "$work/source")" = "$2" ] || { echo "$1 is not the source this script names"; false; }; } &&
    tar -xf "$work/source" -C "$work"
}
step "its source" fetched "$FROM" $SOURCE
step "the source of WebAssembly's C library" fetched "$WASI_FROM" $WASI_SOURCE
step "the source of wasm-opt" fetched "$BINARYEN_FROM" $BINARYEN_SOURCE

# The source in the folder `$1` built in `$1.made` and laid in the prefix, the rest its own settings.
built() {
    part=$1
    shift
    cmake -G Ninja -S "$part" -B "$part.made" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" \
        -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_POSITION_INDEPENDENT_CODE=ON "$@" &&
    ninja -C "$part.made" install
}
# What makes a program of C++ that needs no C++ library where it runs.
over="-nostdinc++ -isystem $prefix/include/c++/v1" with="-nostdlib++ -L$prefix/lib -lc++ -lc++abi -lunwind"

step "the C++ library and the unwinder" built "$source/runtimes" "-DLLVM_ENABLE_RUNTIMES=libunwind;libcxxabi;libcxx" \
    -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=OFF -DLIBUNWIND_ENABLE_SHARED=OFF -DLIBUNWIND_INCLUDE_TESTS=OFF \
    -DLIBCXXABI_ENABLE_SHARED=OFF -DLIBCXXABI_USE_LLVM_UNWINDER=ON -DLIBCXXABI_INCLUDE_TESTS=OFF \
    -DLIBCXX_ENABLE_SHARED=OFF -DLIBCXX_INCLUDE_TESTS=OFF -DLIBCXX_INCLUDE_BENCHMARKS=OFF

step "LLVM and lld" built "$source/llvm" "-DLLVM_TARGETS_TO_BUILD=$cpu;WebAssembly" -DLLVM_ENABLE_PROJECTS=lld -DLLVM_ENABLE_LLD=ON \
    "-DCMAKE_CXX_FLAGS=$over" "-DCMAKE_EXE_LINKER_FLAGS=$with" \
    -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF \
    -DLLVM_ENABLE_BINDINGS=OFF -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF \
    -DLLVM_INCLUDE_DOCS=OFF -DLLVM_BUILD_TOOLS=OFF -DLLVM_BUILD_UTILS=OFF -DLLD_BUILD_TOOLS=OFF \
    -DLLVM_TOOL_LTO_BUILD=OFF -DLLVM_TOOL_REMARKS_SHLIB_BUILD=OFF

step "its start files and builtins" built "$source/compiler-rt" -DCOMPILER_RT_INSTALL_PATH="$prefix/lib/clang/${VERSION%%.*}" \
    -DLLVM_CMAKE_DIR="$prefix/lib/cmake/llvm" -DCMAKE_C_COMPILER_TARGET="$triple" -DCMAKE_CXX_COMPILER_TARGET="$triple" \
    -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON -DCOMPILER_RT_BUILD_CRT=ON -DCOMPILER_RT_BUILD_SANITIZERS=OFF -DCOMPILER_RT_BUILD_XRAY=OFF \
    -DCOMPILER_RT_BUILD_LIBFUZZER=OFF -DCOMPILER_RT_BUILD_PROFILE=OFF -DCOMPILER_RT_BUILD_MEMPROF=OFF -DCOMPILER_RT_BUILD_ORC=OFF \
    -DCOMPILER_RT_BUILD_GWP_ASAN=OFF -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF

# What a page's module is made with, for the system its C is compiled for, and no part of it for a library shared between modules.
page=$prefix/page system=wasm32-wasi
step "WebAssembly's C library" built "$wasi" -DCMAKE_INSTALL_PREFIX="$page" -DTARGET_TRIPLE=$system -DCMAKE_AR="$(command -v llvm-ar)" \
    -DCMAKE_RANLIB="$(command -v llvm-ranlib)" -DCMAKE_POSITION_INDEPENDENT_CODE=OFF -DBUILD_SHARED=OFF \
    -DBUILTINS_LIB="$work/no-module-is-linked-here"

step "WebAssembly's builtins" built "$source/compiler-rt/lib/builtins" -DCOMPILER_RT_INSTALL_PATH="$work/builtins" \
    -DCMAKE_SYSTEM_NAME=Generic -DCMAKE_C_COMPILER_TARGET=$system -DCMAKE_ASM_COMPILER_TARGET=$system -DCMAKE_SYSROOT="$page" -DCMAKE_C_COMPILER_WORKS=ON \
    -DCMAKE_AR="$(command -v llvm-ar)" -DCMAKE_RANLIB="$(command -v llvm-ranlib)" -DCMAKE_POSITION_INDEPENDENT_CODE=OFF \
    -DCOMPILER_RT_BAREMETAL_BUILD=ON -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON -DCOMPILER_RT_HAS_FPIC_FLAG=OFF

# with LLVM's own builtins in place of a compiler's library, which a system may lack
step "wasm-opt" built "$binaryen" -DCMAKE_INSTALL_PREFIX="$work/binaryen" -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTS=OFF \
    -DBUILD_EMSCRIPTEN_TOOLS_ONLY=ON -DINSTALL_LIBS=OFF -DENABLE_WERROR=OFF "-DCMAKE_CXX_FLAGS=$over" \
    "-DCMAKE_EXE_LINKER_FLAGS=-fuse-ld=lld -nodefaultlibs $with $(find "$prefix/lib/clang" -name 'libclang_rt.builtins*.a') -lm -lc"

# The licences of the files in `page`, each under the name of what it is for.
licences() {
    for of in "WebAssembly's C library|$wasi/LICENSE" "WebAssembly's C library, of musl|$wasi/libc-top-half/musl/COPYRIGHT" \
        "WebAssembly's C library, of cloudlibc|$wasi/libc-bottom-half/cloudlibc/LICENSE" \
        "WebAssembly's builtins|$source/llvm/LICENSE.TXT" "wasm-opt|$binaryen/LICENSE"; do
        printf '==== %s\n\n' "${of%%|*}" && cat "${of#*|}" && echo || return 1
    done
}
paged() {
    cp "$(find "$work/builtins" -name 'libclang_rt.builtins*.a')" "$page/lib/$system/builtins.a" &&
    llvm-strip -o "$page/wasm-opt" "$work/binaryen/bin/wasm-opt" &&
    licences >"$page/LICENSE.TXT"
}
step "what a page is made with" paged

# Every archive a compiler links made one, and no more kept than a release takes.
gathered() {
    llvm-ar qLcs "$prefix/lib/libavra_llvm.a" "$prefix"/lib/libLLVM*.a "$prefix"/lib/liblld*.a "$prefix/lib/libc++.a" "$prefix/lib/libc++abi.a" &&
    find "$prefix/lib" -name 'libLLVM*.a' -delete -o -name 'liblld*.a' -delete -o -name 'libc++*.a' -delete &&
    cp "$source/llvm/LICENSE.TXT" "$prefix/LICENSE.TXT" &&
    tar -C "$work" -cf - llvm/include/llvm llvm/include/llvm-c llvm/lib/clang llvm/lib/libavra_llvm.a llvm/lib/libunwind.a llvm/LICENSE.TXT \
        llvm/page/include llvm/page/lib llvm/page/wasm-opt llvm/page/LICENSE.TXT |
        zstd -T0 -19 --long=27 -q >"$file.new"
}
step "one file" gathered
mv "$file.new" "$file"
openssl pkeyutl -sign -inkey "$key" -rawin -in "$file" -out "$file.sig"
say "llvm: $name made, $(wc -c <"$file") octets"
echo "$file"
