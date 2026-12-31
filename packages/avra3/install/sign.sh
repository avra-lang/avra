#!/bin/sh
# Signs a finished release and names where it is fetched from. Its archive is not touched, so one that was tried is handed out as
# it is, by whichever key.
#
#   sh sign.sh <what release.sh left> <private key> <from>
#
# It leaves each list's signature beside it, a Mac's in SSH's form too (`.sshsig`), and install.sh: the archive's own, with the key's public
# half and <from> in it.
set -eu
made=$1 key=$2 from=$3
public=$(openssl pkey -in "$key" -pubout | sed '1d;$d')
[ -n "$public" ] || { echo "$key is no key to sign with" >&2; exit 1; }

# `$1` as SSH writes a string, one of under 256 octets; and the files `$@` so, each.
word() { printf "\\0\\0\\0\\$(printf %03o ${#1})%s" "$1"; }
held() { for f in "$@"; do printf "\\0\\0\\0\\$(printf %03o "$(wc -c <"$f")")" && cat "$f"; done; }

# The file `$1` signed by the same key in the form a Mac's own ssh-keygen reads, whose openssl reads none of its kind.
sshsig() {
    w=$(mktemp -d)
    { word ssh-ed25519 && printf '\0\0\0\040' && printf '%s' "$public" | openssl base64 -d -A | tail -c 32; } >"$w/public" &&
        openssl dgst -sha512 -binary "$1" >"$w/sum" &&
        { printf SSHSIG && word avra && word '' && word sha512 && held "$w/sum"; } >"$w/said" &&
        openssl pkeyutl -sign -inkey "$key" -rawin -in "$w/said" -out "$w/by" &&
        { word ssh-ed25519 && held "$w/by"; } >"$w/signature" &&
        { printf 'SSHSIG\0\0\0\001' && held "$w/public" && word avra && word '' && word sha512 && held "$w/signature"; } >"$w/whole" &&
        { echo '-----BEGIN SSH SIGNATURE-----' && openssl base64 -in "$w/whole" && echo '-----END SSH SIGNATURE-----'; } >"$1.sshsig"
}
# The archive `$1` as the tar it is.
opened() { case $1 in *.xz) xz -dc "$1" ;; *) zstd -dc --long=27 "$1" ;; esac; }

for list in "$made"/newest/*.list; do
    release=$(sed -n 's/^release //p' "$list") archive=$made/$(sed -n 's/^archive //p' "$list")
    [ "$(openssl dgst -sha256 -r "$archive" | cut -d' ' -f1)" = "$(sed -n 's/^sha256 //p' "$list")" ] ||
        { echo "$archive is not the one its list tells of, so it is not signed" >&2; exit 1; }
    installer=$(opened "$archive" | tar -xOf - ./install.sh)
    printf '%s\n' "$installer" | grep -q "^KEY='@KEY@'\$" ||
        { echo "$archive holds an installer that knows a key already, so no other signs it" >&2; exit 1; }
    openssl pkeyutl -sign -inkey "$key" -rawin -in "$list" -out "$list.sig"
    case $list in */macos-*) sshsig "$list" && cp "$list.sshsig" "$made/$release/" ;; esac
    cp "$list" "$list.sig" "$made/$release/"
done
printf '%s\n' "$installer" | sed -e "s|^KEY='@KEY@'|KEY='$public'|" -e "s|^GIVEN='@FROM@'|GIVEN='$from'|" >"$made/install.sh"
