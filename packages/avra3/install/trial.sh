#!/bin/sh
# install.sh tried on this machine, a clean one that is nobody's: it lays and lets go under HOME.
#
#   sh trial.sh <what release.sh left, its release called first> <its private key> <a directory on a small disk> <a program to build>
#
# A line says what was tried and whether it came out as it should, the lines under it what the user was told. The last says
# how many went wrong.
set -u
made=$1 key=$2 small=$3 app=$4 served=/tmp/served wrong=0
export AVRA_HOME="$HOME/.avra"
at=http://127.0.0.1:8099

# What is served, made anew where the server stands: two releases of one archive, r2 the newer.
serve() {
    mkdir -p $served
    find $served -mindepth 1 -delete
    mkdir -p $served/r1 $served/r2 $served/newest
    m=$(basename "$made"/newest/*.list .list)
    for r in r1 r2; do
        cp "$made/first/$m.tar.zst" "$served/$r/"
        sed -e "s/^release .*/release $r/" -e "s|^archive .*|archive $r/$m.tar.zst|" -e "s/^made .*/made ${r#r}/" \
            "$made/newest/$m.list" >"$served/$r/$m.list"
        signed $r "$key"
    done
    newest r2
}
signed() { openssl pkeyutl -sign -inkey "$2" -rawin -in "$served/$1/$m.list" -out "$served/$1/$m.list.sig"; }
newest() { cp "$served/$1/$m.list" "$served/$1/$m.list.sig" $served/newest/; }
# r1 alone laid, and r2 to be fetched
again() {
    rm -rf "$AVRA_HOME/versions/r2" "$AVRA_HOME/versions/before"
    serve
}
serving() {
    busybox httpd -f -p 127.0.0.1:8099 -h $served &
    server=$!
    sleep 1
}

install() { AVRA_FROM=$at sh "$made/install.sh" "$@" >/tmp/said 2>&1; }
# the same by a slow line, to be met midway
slowly() { PATH=/tmp/slow:$PATH AVRA_FROM=$at sh "$made/install.sh" >"$1" 2>&1; }
stands() { readlink "$AVRA_HOME/bin/avra" 2>/dev/null | cut -d/ -f3; }
runs() { "$AVRA_HOME/bin/avra" run /tmp/hi 2>&1 | tail -1; }
left() { find "$AVRA_HOME/versions" "$AVRA_HOME/bin" -maxdepth 1 -name '.*' | sed 's|.*/||' | tr '\n' ' '; }

# `$1` was tried and ended `$5`: it should have ended `$2`, `$3` standing and running, nothing left, its words holding `$4`.
held() {
    r=$(runs)
    l=$(left)
    if [ "$5" = "$2" ] && [ "$(stands)" = "$3" ] && [ "$r" = hi ] && [ -z "$l" ] && grep -qF -- "$4" /tmp/said; then
        echo "ok    $1"
    else
        wrong=$((wrong + 1))
        echo "WRONG $1: ended $5, '$(stands)' stands and says '$r', left: $l"
    fi
    sed 's/^/        /' /tmp/said | cut -c1-230
}

mkdir -p /tmp/hi/src /tmp/slow
printf '[package]\nname = "hi"\nversion = "0.0.1"\n' >/tmp/hi/avra.toml
echo 'println("hi")' >/tmp/hi/src/main.av
printf '#!/bin/sh\nexec %s --limit-rate 20M "$@"\n' "$(command -v curl)" >/tmp/slow/curl
chmod 755 /tmp/slow/curl
serve
serving

t=$(date +%s)
install r1
e=$?
echo "      a first install took $(($(date +%s) - t)) s"
# a user's first build: over no store, the C it reaches made by nobody yet
cp -R "$app" /tmp/app
t=$(date +%s%N)
AVRA_MACHINE_STORE_DIR=/tmp/first_store "$AVRA_HOME/bin/avra" build /tmp/app >/tmp/built 2>&1
built=$?
echo "      the first build of $(basename "$app") ended $built after $((($(date +%s%N) - t) / 1000000)) ms"
if [ $built != 0 ]; then
    wrong=$((wrong + 1))
    sed 's/^/        /' /tmp/built
fi
held "a first install" 0 r1 "avra r1 is installed" $e
install
held "the newest over it" 0 r2 "avra r1 is still here" $?
sh "$AVRA_HOME/versions/r2/install.sh" back >/tmp/said 2>&1
held "back" 0 r1 "avra r2 is still here" $?
# the installer a release laid, asked by a user whose key file is gone
mv "$AVRA_HOME/versions/r1/key" /tmp/key
AVRA_FROM=$at sh "$AVRA_HOME/versions/r1/install.sh" >/tmp/said 2>&1
e=$?
mv /tmp/key "$AVRA_HOME/versions/r1/key"
held "an install whose key is gone" 1 r1 "is gone or no key" $e

# a machine that lacks `$@`: every tool of this one stands on its PATH but those
lacking() {
    find /tmp/bare -delete 2>/dev/null
    mkdir /tmp/bare
    for t in /usr/bin/*; do
        case " $* " in *" ${t##*/} "*) ;; *) ln -s "$t" /tmp/bare/ ;; esac
    done
    PATH=/tmp/bare AVRA_FROM=$at sh "$made/install.sh" >/tmp/said 2>&1
}
lacking curl openssl zstd
held "a machine with none of the tools it needs" 1 r1 "it needs curl openssl zstd" $?
lacking zstd
held "a machine with all of them but zstd" 1 r1 "it needs zstd" $?
mv /usr/include/features.h /tmp/features.h
AVRA_FROM=$at sh "$made/install.sh" >/tmp/said 2>&1
e=$?
mv /tmp/features.h /usr/include/features.h
held "a machine without the C library's development files" 1 r1 "it needs libc6-dev" $e

again
sed -i 's/^glibc .*/glibc 99.1/' "$served/r2/$m.list"
signed r2 "$key"
newest r2
lacking zstd
held "a machine of an older C library, told so before what it lacks" 1 r1 "needs glibc 99.1 or later, and this Linux has $(getconf GNU_LIBC_VERSION | cut -d' ' -f2)" $?

# a list whose line of the oldest C library was made `$1` after it was signed
aged() {
    again
    sed -i "s/^glibc .*/glibc $1/" "$served/newest/$m.list"
    install
}
aged 2.0
held "a list whose age is false, and would let it on" 1 r1 "not signed by the key this installer trusts" $?
aged 99.1
held "a list whose age is false, and holds it back" 1 r1 "needs glibc 99.1 or later" $?
for said in 'words of another' '2.35 $(id)' 2.35.1 235 .35 2.; do
    aged "$said"
    held "a list that says \`$said\` for its age" 1 r1 "not signed by the key this installer trusts" $?
done

# an openssl before 3.0: it reads the key and no list
mkdir -p /tmp/old
printf '#!/bin/sh\ncase $1 in pkeyutl) echo "Usage: pkeyutl [options]"; exit 1 ;; version) echo "OpenSSL 1.1.1f" ;; *) exec %s "$@" ;; esac\n' "$(command -v openssl)" >/tmp/old/openssl
chmod 755 /tmp/old/openssl
again
PATH=/tmp/old:$PATH AVRA_FROM=$at sh "$made/install.sh" >/tmp/said 2>&1
held "an openssl too old to check the signature" 1 r1 "OpenSSL 1.1.1f cannot check avra's signature" $?

again
truncate -s 20000000 "$served/r2/$m.tar.zst"
install
held "an archive cut short" 1 r1 "not the one its list tells of" $?
again
printf X | dd of="$served/r2/$m.tar.zst" bs=1 seek=30000000 conv=notrunc 2>/dev/null
install
held "one octet of it another" 1 r1 "not the one its list tells of" $?
again
sed -i 's/^size .*/size 1/' "$served/newest/$m.list"
install
held "a list changed after it was signed" 1 r1 "not signed by the key this installer trusts" $?
again
openssl genpkey -algorithm ed25519 -out /tmp/other.pem 2>/dev/null
signed r2 /tmp/other.pem
newest r2
install
held "a list signed by another key" 1 r1 "not signed by the key this installer trusts" $?
again
rm -f "$served/newest/$m.list.sig"
install
held "no signature" 1 r1 "$m.list.sig\` did not come whole" $?
again
sed -i 's/^made .*/made 0/' "$served/r1/$m.list"
signed r1 "$key"
newest r1
install
held "an older release offered as the newest" 1 r1 "is older than what stands" $?

again
(slowly /tmp/said; echo $? >/tmp/ended) &
one=$!
sleep 1.5
# the server and the child that writes
pkill -9 busybox
wait $one
serving
held "a server that goes away midway" 1 r1 "$m.tar.zst\` did not come whole" "$(cat /tmp/ended)"

again
(slowly /tmp/first; echo $? >/tmp/ended) &
one=$!
sleep 1.5
install
held_by=$?
if [ $held_by = 1 ] && [ "$(stands)" = r1 ] && grep -q "another install is at work" /tmp/said; then
    echo "ok    a second while one runs"
else
    wrong=$((wrong + 1))
    echo "WRONG a second while one runs: ended $held_by, '$(stands)' stands"
fi
sed 's/^/        /' /tmp/said
wait $one
cp /tmp/first /tmp/said
held "the first of the two" 0 r2 "avra r2 is installed" "$(cat /tmp/ended)"

sh "$AVRA_HOME/versions/r2/install.sh" back >/dev/null
again
PATH=/tmp/slow:$PATH AVRA_FROM=$at sh "$made/install.sh" >/dev/null 2>&1 &
one=$!
sleep 1.5
kill -9 $one
pkill -9 -f limit-rate
wait $one 2>/dev/null
echo "      killed midway: '$(stands)' stands and says '$(runs)', left: $(left)"
install
held "one after it was killed" 0 r2 "avra r2 is installed" $?

# a disk with too little room, and one that fills though the list said it would not: as the archive comes where the disk is smaller than
# it, as it is unpacked where it is not
keep=$AVRA_HOME
for disk in little fills; do
    export AVRA_HOME="$small/$disk"
    serve
    if [ $disk = fills ]; then
        sed -i -e 's/^laid .*/laid 1/' -e 's/^size .*/size 1/' "$served/r2/$m.list"
        signed r2 "$key"
        newest r2
    fi
    mkdir -p "$AVRA_HOME/bin" "$AVRA_HOME/versions/r1/bin"
    ln -s "$keep/versions/r2/bin/avra" "$AVRA_HOME/versions/r1/bin/avra"
    ln -s ../versions/r1/bin/avra "$AVRA_HOME/bin/avra"
    install
    e=$?
    [ $disk = little ] && held "a disk with too little room" 1 r1 "make room" $e
    [ $disk = little ] && continue
    grep -q -e "did not come whole: curl: (" -e "did not unpack: tar: " /tmp/said || echo "no reason is told" >/tmp/said
    held "a disk that fills as it is written" 1 r1 "avra is not installed" $e
done

kill $server
echo "$wrong went wrong"
[ $wrong = 0 ]
