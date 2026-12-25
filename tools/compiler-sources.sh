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

# Those of the lines on stdin whose path is in the set, in their order. A path under a root is by its ending, else where a literal of a
# source ends in its name; what the sources name is read once, and only where a line asks for it.
compiler_sources_kept() { # <what stands before a path in its line, a regular expression>; uses $_cs_roots and $_cs_tree
    LC_ALL=C perl -MFile::Find -e '
        my ($before, $tree, @roots) = @ARGV;
        my ($own) = grep { $_ eq "Makefile" } @roots;
        my @dirs = grep { $_ ne "Makefile" } @roots;
        my $under = join "|", map { quotemeta } @dirs;
        my $named;
        my $reads = sub {
            if (-d $_) { $File::Find::prune = 1 if m{/(?:tests|build|kept)\z}; return }
            return unless /[.](?:av|[ch]|toml)\z/ && -f $_ && open my $file, "<", $_;
            while (<$file>) { $named->{$1} = 1 while m{([^/" \n]+)"}g }
        };
        while (<STDIN>) {
            chomp(my $path = $_);
            $path =~ s/$before//; $path =~ s{^[.]/}{};
            next if "/$path" =~ m{/(?:tests|kept|build)/};
            next unless $own && $path eq "Makefile" || $path =~ m{^(?:$under)/};
            if ($path !~ m{(?:^|/)Makefile\z|[.](?:av|toml|c|h|cc|cpp|s)\z}) {
                if (!$named) { $named = {}; find({ wanted => $reads, no_chdir => 1 }, grep { -d } map { "$tree/$_" } @dirs) }
                next unless $named->{$path =~ s{^.*[/ ]}{}r};
            }
            print /\n\z/ ? $_ : "$_\n";
        }' "$1" "$_cs_tree" $_cs_roots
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
        roots) [ -z "$_cs_roots" ] || printf '%s\n' "$_cs_roots" ;;
        filter) compiler_sources_kept '^' ;;
        filter-git) compiler_sources_kept '^[^\t]*\t' ;;
        filter-warm) compiler_sources_kept '^\S* ' ;;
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
            ) | compiler_sources_kept '^' | LC_ALL=C sort -u ;;
    esac
    exit 0
fi
