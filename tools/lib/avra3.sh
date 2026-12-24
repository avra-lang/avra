# THE COMPILER A TOOL ASKS, sourced by the tools that make or run a program (`. "$(dirname "$0")/lib/avra3.sh"`).

# The avra3 that stands: this tree's, the main checkout's, or the one on the PATH; 1 and why where none does.
# Its tree is the one the caller stands in.
standing_avra3() {
    main=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || main=
    for c in "$PWD/packages/avra3/build/avra3" "${main%/.git}/packages/avra3/build/avra3" "$(command -v avra3)"; do
        [ ! -x "$c" ] || { echo "$c"; return 0; }
    done
    echo "$0: no avra3 stands in this tree, in the main checkout or on the PATH: build packages/avra3 first" >&2
    return 1
}

# The program of the package or file $1 made by the compiler $2, else by the one that stands, as one file that holds
# all it runs: its path on stdout. A build that fails says why on stderr.
made() {
    by=${2:-$(standing_avra3)} && [ -n "$by" ] || return 1
    said=$(AVRA_STD=$PWD/packages "$by" build "$PWD/$1" link=whole 2>&1) || {
        printf '%s\n' "$said" | tail -n 20 >&2
        echo "$0: $by did not build $1" >&2
        return 1
    }
    printf '%s\n' "$said" | grep '^/' | tail -n 1
}
