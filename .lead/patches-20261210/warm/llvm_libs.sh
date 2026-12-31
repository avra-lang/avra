#!/bin/sh
# llvm_libs.sh <verb> [arch]: LLVM's archives as avra3 links them, made here at -O2: Homebrew ships its own at -O0 (its
# `convert_lto_archive` turns each archive's bitcode into machine code by a clang told no level).
#   fetch             the source of the version Homebrew holds, its hash the recipe's own
#   plan [arch]       configured, nothing compiled: how many files the wanted archives are made of
#   sample [arch] [n] `n` of those files compiled, spread evenly: what the whole would take in minutes and disk
#   build [arch]      the archives, then `same`: only when the lead says so
#   same [arch]       that each archive the manifest names is here, and holds that arch
# arch: arm64 (this machine's), or x86_64, its table generator the arm64 build's. One version, one place: $AT/<version>/<arch>.
set -eu
verb=${1:?fetch, plan, sample, build or same}; arch=${2:-arm64}; n=${3:-12}
tree=${TREE:?the tree whose @std/native manifest names the archives}; AT=${AT:-$HOME/.avra/llvm}; jobs=${JOBS:-4}
recipe=$(ls -d /opt/homebrew/Cellar/llvm/*/.brew/llvm.rb /usr/local/Cellar/llvm/*/.brew/llvm.rb 2>/dev/null | tail -1)
url=$(awk -F'"' '/^ *url ".*llvm-project-.*\.src\.tar\.xz"/{print $2; exit}' "$recipe")
want=$(awk -F'"' '/llvm-project-.*\.src\.tar\.xz"/{f=1; next} f && /sha256/{print $2; exit}' "$recipe")
version=$(echo "$url" | sed 's/.*llvm-project-\(.*\)\.src.*/\1/'); home=$AT/$version; src=$home/src; out=$home/$arch
# the archives and the machines are the manifest's, named nowhere else: a machine is one whose code generator it links
manifest=$tree/packages/std-native/avra.toml
libs=$(sed -n 's/^ *"\(LLVM[A-Za-z0-9]*\)",*$/\1/p' "$manifest")
machines=$(echo "$libs" | sed -n 's/^LLVM\(..*\)CodeGen$/\1/p' | paste -sd';' -)
[ -n "$libs" ] && [ -n "$machines" ] || { echo "no archives named in $manifest"; exit 1; }

fetch() {
  mkdir -p "$home"; t=$home/src.tar.xz
  [ -f "$t" ] || { curl -fL --retry 3 -o "$t.part" "$url"; mv "$t.part" "$t"; }
  got=$(shasum -a 256 "$t" | cut -d' ' -f1); [ "$got" = "$want" ] || { echo "the source's hash is $got, the recipe's $want"; exit 1; }
  [ -d "$src/llvm" ] || { mkdir -p "$src.part"; tar xf "$t" -C "$src.part" --strip-components 1 --exclude '*/test/*' --exclude '*/unittests/*' --exclude '*/docs/*' \
    "llvm-project-$version.src/llvm" "llvm-project-$version.src/cmake" "llvm-project-$version.src/third-party" "llvm-project-$version.src/libc"; mv "$src.part" "$src"; }
  echo "llvm $version, $(du -sm "$src" | cut -f1) MB of source"
}

configured() {
  [ -f "$out/compile_commands.json" ] && return
  [ -d "$src/llvm" ] || fetch
  gen="Unix Makefiles"; command -v ninja >/dev/null && gen=Ninja
  cross=; [ "$arch" = "$(uname -m)" ] || cross="-DLLVM_TABLEGEN=$home/$(uname -m)/bin/llvm-tblgen -DLLVM_HOST_TRIPLE=$arch-apple-darwin"
  cmake -S "$src/llvm" -B "$out" -G "$gen" -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG" -DCMAKE_C_FLAGS_RELEASE="-O2 -DNDEBUG" \
    -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DLLVM_TARGETS_TO_BUILD="$machines" -DLLVM_ENABLE_ASSERTIONS=OFF \
    -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_DOCS=OFF -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON -DLLVM_BUILD_TOOLS=OFF -DLLVM_BUILD_UTILS=OFF \
    -DLLVM_ENABLE_ZSTD=ON -DLLVM_ENABLE_ZLIB=ON -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_BINDINGS=OFF $cross > "$home/$arch.configure.log" 2>&1 ||
    { tail -20 "$home/$arch.configure.log"; exit 1; }
}

# each file the wanted archives are made of, by the archive its object is filed in
files() { perl -MJSON::PP -e 'my %w=map{$_=>1}split /\s+/,shift; local $/; my $c=decode_json(<STDIN>); for(@$c){ my($l)=$_->{command}=~m{CMakeFiles/(LLVM\w+)\.dir}; print "$_->{file}\n" if $l && $w{$l} }' "$libs" < "$out/compile_commands.json"; }

plan() { configured; echo "llvm $version $arch: machines $machines; $(echo "$libs" | wc -l | tr -d ' ') archives of $(files | wc -l | tr -d ' ') files"; }

# the tables LLVM's generator would write are read from Homebrew's headers: a file that needs one it does not ship is passed over
sample() {
  plan; inc=$(dirname "$(dirname "$recipe")")/include; s=$home/sample; mkdir -p "$s"; files > "$s/files"
  perl -MJSON::PP -e 'my($n,$inc,$s,$db)=@ARGV; open F,"$s/files"; chomp(my @f=<F>); open D,$db; local $/; my %c=map{$_->{file}=>$_}@{decode_json(<D>)};
    my($did,$cpu,$oct,$skip,$i)=(0,0,0,0,0); my $step=@f/$n;
    while($i<$n){ my $x=$c{$f[int($step*($i+++0.5))]}; (my $cmd=$x->{command})=~s{ -o \S+}{ -I$inc -o $s/o.o}; my @a=times; chdir $x->{directory};
      if(system("$cmd 2>/dev/null")){ $skip++; next } my @b=times; $cpu+=$b[2]+$b[3]-$a[2]-$a[3]; $oct+=-s "$s/o.o"; $did++; printf "%5.1f s %6d KB %s\n",$b[2]+$b[3]-$a[2]-$a[3],(-s "$s/o.o")/1024,$x->{file}=~m{lib/(.*)} }
    printf "%d compiled, %d passed over: %.1f s and %d KB a file; %d files: %.0f minutes of one core, %.0f MB of objects and as much of archives\n",$did,$skip,$cpu/$did,$oct/$did/1024,scalar @f,$cpu/$did*@f/60,2*$oct/$did*@f/1048576' "$n" "$inc" "$s" "$out/compile_commands.json"
  find "$s" -delete
}

build() { configured; cmake --build "$out" -j "$jobs" --target $(echo "$libs") llvm-tblgen 2>&1 | tail -5; same; }

same() { for l in $libs; do f=$out/lib/lib$l.a; [ -f "$f" ] || { echo "absent: $l"; exit 1; }; lipo -archs "$f" | grep -qw "$arch" || { echo "not $arch: $l"; exit 1; }; done; echo "$out/lib holds every archive, $(du -sm "$out/lib" | cut -f1) MB"; }

case $verb in fetch) fetch ;; plan) plan ;; sample) sample ;; build) build ;; same) same ;; *) echo "no verb $verb"; exit 2 ;; esac
