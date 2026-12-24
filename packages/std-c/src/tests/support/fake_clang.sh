#!/bin/sh
# A clang of shell alone, for what is kept and asked again. A line holding NO is a fault, and one
# holding DIES ends it; a fault leaves half an object behind. An object is the
# words, then the lines of the file and of each header, in order. It runs in the package, and counts beside it.
[ "$1" = --version ] && { echo 'fake version 1'; echo 'InstalledDir: /nowhere'; exit; }
nl='
'
dirs= made= src=
while [ $# -gt 0 ]; do
    case $1 in
        -I*) dirs="$dirs${1#-I}$nl" ;;
        -D__DATE__* | -D__TIME*) ;; # said of every compile, so no case tells of them
        -D* | -O* | -emit-llvm) [ "$1" = -O2 ] || made="$made$1$nl" ;;
        -o) out=$2; shift ;;
        -MF) dep=$2; shift ;;
        -c) src=$2; shift ;;
    esac
    shift
done
echo x >>../compiled
read=$(echo "$src" | sed 's/ /\\ /g')

# taken <file>: its lines and its headers' into $made, each file read into $read
taken() {
    line=0
    while IFS= read -r row || [ -n "$row" ]; do
        line=$((line + 1))
        case $row in
            *DIES*) kill -9 $$ ;;
            *NO*) echo "$1:$line:16: error: expected expression" >&2; return 1 ;;
            '#include '*) included "${row#\#include ?}" "$1" "$line" || return 1 ;;
            *) made="$made$row$nl" ;;
        esac
    done <"$1"
}

# included <name and its closing mark> <by> <line>
included() {
    name=${1%?} found=
    IFS=$nl
    for d in $dirs; do [ -z "$found" ] && [ -f "$d/$name" ] && found=$d/$name; done
    unset IFS
    [ "$found" ] || { echo "$2:$3:10: fatal error: '$name' file not found" >&2; return 1; }
    read="$read $(echo "$found" | sed 's/ /\\ /g')"
    taken "$found"
}

echo half >"$out"
taken "$src" || exit 1
echo "o: $read" >"$dep"
printf %s "$made" >"$out"
