#!/bin/sh
# THE COMPILER'S SOURCE SET, in one place: packages/avra3, every std package its
# `use @std.x` graph reaches (prelude always among them), the runtime it links,
# and any Makefile at the tree root or under those roots. A file there of another
# ending than a source's is in it where a source names it, as an embed must: a
# note or a licence is not. Never a tests/, kept/ or build/ path.
# remote/compiler_key.av (the tree's own avra3 key) and remote/host/there.sh (runner
# package caches) ask here, so a package added to the build moves both. The wisp2 launcher keys its build by the packages
# it reaches itself (`reached`), and asks again only where one of their files moved.
#
#   sh tools/compiler-sources.sh roots <root> [package ...]       # existing roots of the set
#   sh tools/compiler-sources.sh filter <root> [package ...]      # stdin paths; print those in the set
#   sh tools/compiler-sources.sh filter-git <root> [package ...]  # stdin git ls-files -s lines
#   sh tools/compiler-sources.sh filter-warm <root> [package ...] # stdin .warm-list lines `<hash> <path>`
#   sh tools/compiler-sources.sh list <root> [package ...]        # every source file in the set, relative to root
#   sh tools/compiler-sources.sh reached <root> <package ...>     # the packages those alone reach, standing or not
#
# Extra packages are additional entry packages for a tool that builds on the
# compiler (the launcher adds wisp2); the compiler's own set starts at avra3.
#
# THE WALK READS THE WORKING TREE, inside or outside git: a draft under packages/ is in the compiler's source set as
# the build compiles it. filter-git only filters a git ls-files input.
compiler_sources_read_av() { # <src dir, relative to cwd> ...
    find "$@" -name '*.av' -type f ! -path '*/tests/*' -exec cat {} + 2>/dev/null || :
}

# Every package the entries reach by a `use`, themselves among them, whether it stands or not: read a step at a time.
compiler_sources_reached() { # <entry package ...>, from the root
    _cs_seen= _cs_pending=$*
    while [ -n "$_cs_pending" ]; do
        _cs_seen="$_cs_seen $_cs_pending" _cs_dirs=
        for _cs_d in $_cs_pending; do [ ! -d "packages/$_cs_d/src" ] || _cs_dirs="$_cs_dirs packages/$_cs_d/src"; done
        _cs_pending=
        [ -n "$_cs_dirs" ] || break
        for _cs_dep in $(compiler_sources_read_av $_cs_dirs | grep -hoE '^[[:space:]]*(export +)?use +@std\.[A-Za-z0-9_]+' | sed -E 's/^[[:space:]]*(export +)?use +@std\.//' | sort -u); do
            case " $_cs_seen " in *" std-$_cs_dep "*) ;; *) _cs_pending="$_cs_pending std-$_cs_dep" ;; esac
        done
    done
    for _cs_d in $_cs_seen; do printf 'packages/%s\n' "$_cs_d"; done
}

compiler_sources_roots() { # <root> [entry package ...]
    _cs_root=$1; shift
    (
        cd "$_cs_root" || exit 1
        for _cs_d in $(compiler_sources_reached avra3 std-prelude "$@"); do
            [ ! -d "$_cs_d/src" ] || printf '%s\n' "$_cs_d"
        done
        [ -d runtime ] && printf '%s\n' runtime
        [ -f Makefile ] && printf '%s\n' Makefile
        exit 0
    ) | LC_ALL=C sort -u
}

# Whether a source of the set names <file>: by a literal that ends in it. All they name is read once.
compiler_sources_named() { # <file name>; uses $_cs_roots and $_cs_tree
    [ -n "${_cs_named:-}" ] || _cs_named=$(
        for _cs_r in $_cs_roots; do
            [ ! -d "$_cs_tree/$_cs_r" ] || find "$_cs_tree/$_cs_r" \( -name tests -o -name build -o -name kept \) -prune -o -type f \( -name '*.av' -o -name '*.[ch]' -o -name '*.toml' \) -exec grep -hoE '[^/" ]+"' {} +
        done < /dev/null | grep -vE '[.](av|toml|c|h)"$' | LC_ALL=C sort -u
        echo .
    )
    case "
$_cs_named
" in *"
${1##* }\"
"*) return 0 ;; esac
    return 1
}

compiler_sources_file() { # <relative path>; uses $_cs_roots and $_cs_tree
    _cs_p=$1
    case $_cs_p in ./*) _cs_p=${_cs_p#./} ;; esac
    case "/$_cs_p" in */tests/*|*/kept/*|*/build/*) return 1 ;; esac
    for _cs_r in $_cs_roots; do
        case $_cs_r in
            Makefile) [ "$_cs_p" = Makefile ] && return 0 ;;
            *) case $_cs_p in "$_cs_r"/*) compiler_sources_kind; return ;; esac ;;
        esac
    done
    return 1
}

# Whether $_cs_p, under a root, is a source by its ending or named by one.
compiler_sources_kind() {
    case $_cs_p in
        */Makefile|*.av|*.toml|*.c|*.h|*.cc|*.cpp|*.s) return 0 ;;
    esac
    compiler_sources_named "${_cs_p##*/}"
}

if [ "${0##*/}" = compiler-sources.sh ]; then
    _cs_mode=${1:-}
    case $_cs_mode in
        roots|filter|filter-git|filter-warm|list|reached) ;;
        *)
            sed -n '3,17s/^# \{0,1\}//p' "$0" >&2
            exit 2 ;;
    esac
    shift
    _cs_tree=${1:-.}
    [ $# -eq 0 ] || shift
    if [ "$_cs_mode" = reached ]; then
        cd "$_cs_tree" && compiler_sources_reached "$@" | LC_ALL=C sort -u
        exit
    fi
    _cs_roots=$(compiler_sources_roots "$_cs_tree" "$@") || exit 1
    case $_cs_mode in
        roots)
            [ -z "$_cs_roots" ] || printf '%s\n' "$_cs_roots" ;;
        filter)
            while IFS= read -r _cs_line || [ -n "$_cs_line" ]; do
                compiler_sources_file "$_cs_line" && printf '%s\n' "$_cs_line"
            done ;;
        filter-git)
            while IFS= read -r _cs_line || [ -n "$_cs_line" ]; do
                _cs_p=${_cs_line#*	}
                compiler_sources_file "$_cs_p" && printf '%s\n' "$_cs_line"
            done ;;
        filter-warm)
            while IFS= read -r _cs_line || [ -n "$_cs_line" ]; do
                _cs_p=${_cs_line#* }
                compiler_sources_file "$_cs_p" && printf '%s\n' "$_cs_line"
            done ;;
        list)
            (
                cd "$_cs_tree" || exit 1
                for _cs_r in $_cs_roots; do
                    if [ "$_cs_r" = Makefile ]; then
                        printf '%s\n' Makefile
                    else
                        find "$_cs_r" -type f
                    fi
                done
            ) | while IFS= read -r _cs_p; do
                compiler_sources_file "$_cs_p" && printf '%s\n' "$_cs_p"
            done | LC_ALL=C sort -u ;;
    esac
    exit 0
fi
