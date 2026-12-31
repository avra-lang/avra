# same.sh <what> <a> <b>: says whether two files hold the same octets; a missing, empty or one and the same file is WRONG, never the same
for f in "$2" "$3"; do [ -s "$f" ] || { echo "WRONG $1: nothing in ${f:-no name}"; exit 2; }; done
[ "$2" -ef "$3" ] && { echo "WRONG $1: one file compared to itself"; exit 2; }
cmp -s "$2" "$3" && echo "SAME $1 ($(wc -c < "$2" | tr -d ' ') octets)" || { echo "DIFFERS $1"; exit 1; }
