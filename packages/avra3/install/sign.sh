#!/bin/sh
# Signs a finished release and names where it is fetched from. Its archive is not touched, so one that was tried is handed out as
# it is, by whichever key.
#
#   sh sign.sh <what release.sh left> <private key> <from>
#
# It leaves each list's signature beside it, and install.sh: the archive's own, with the key's public half and <from> in it.
set -eu
made=$1 key=$2 from=$3
public=$(openssl pkey -in "$key" -pubout | sed '1d;$d')
[ -n "$public" ] || { echo "$key is no key to sign with" >&2; exit 1; }

for list in "$made"/newest/*.list; do
    release=$(sed -n 's/^release //p' "$list") archive=$made/$(sed -n 's/^archive //p' "$list")
    [ "$(openssl dgst -sha256 -r "$archive" | cut -d' ' -f1)" = "$(sed -n 's/^sha256 //p' "$list")" ] ||
        { echo "$archive is not the one its list tells of, so it is not signed" >&2; exit 1; }
    installer=$(zstd -dc --long=27 "$archive" | tar -xOf - ./install.sh)
    printf '%s\n' "$installer" | grep -q "^KEY='@KEY@'\$" ||
        { echo "$archive holds an installer that knows a key already, so no other signs it" >&2; exit 1; }
    openssl pkeyutl -sign -inkey "$key" -rawin -in "$list" -out "$list.sig"
    cp "$list" "$list.sig" "$made/$release/"
done
printf '%s\n' "$installer" | sed -e "s|^KEY='@KEY@'|KEY='$public'|" -e "s|^GIVEN='@FROM@'|GIVEN='$from'|" >"$made/install.sh"
