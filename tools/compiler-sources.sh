#!/bin/sh
# THE COMPILER'S SOURCE SET, in one place: packages/avra3, every std package its
# `use @std.x` graph reaches (prelude always among them), the runtime it links,
# and any Makefile at the tree root or under those roots. A file there of another
# ending than a source's is in it where a source names it, as an embed must: a
# note or a licence is not.
#
# WHAT IS LEFT OUT IS SAID HERE ALONE: a tests/ folder wherever it stands, and the kept/ and build/ that stand at the root, in runtime/ or
# right in a package. A folder of a package's sources is free to have any other name, those two among them.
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
#   sh tools/compiler-sources.sh files <path ...>                 # every file under the paths, from the root, but what is left out
#   sh tools/compiler-sources.sh left-in                          # stdin lines that begin with a path; print those not left out
#
# Extra packages are additional entry packages for a tool that builds on the
# compiler (the launcher adds wisp2); the compiler's own set starts at avra3.
#
# THE WALK READS THE WORKING TREE, inside or outside git: a draft under packages/ is in the compiler's source set as
# the build compiles it. filter-git only filters a git ls-files input. A package that stands there and holds no source is
# refused, by status 2: no list, and so no key, is made of nothing.
compiler_sources_left_out='(^|/)tests/|^(packages/[^/]+/|runtime/)?(kept|build)/'

compiler_sources_left_in() { grep -Ev "$compiler_sources_left_out" || :; }

# Never goes into what is left out: a build folder holds more than all else.
compiler_sources_files() { # <path, relative to the root> ...
    find "$@" -type d \( -name tests -o -path 'packages/*/kept' ! -path 'packages/*/*/kept' -o -path 'packages/*/build' ! -path 'packages/*/*/build' \
        -o -path runtime/kept -o -path runtime/build \) -prune -o \( -type f -o -type l \) -print | compiler_sources_left_in
}

# The sources of each package, its tests left out: what its src holds where that holds code, else what the package does, but for what is
# of a package inside it, its own build and vendor, and a name that begins with a dot or an underscore.
# Says what they `use` of @std, a line each; where a package holds no source it says so and ends by 2, for a key or a build of nothing is
# an older one's.
compiler_sources_used() { # <package dir, relative to cwd> ...
    LC_ALL=C perl -MFile::Find -e '
        my %used;
        for my $package (@ARGV) {
            my ($held, $read) = (0, 0);
            find({ wanted => sub { -d $_ ? $File::Find::prune = m{/(?:build|[.][^/]*)\z} : ($held ||= m{[.](?:av|c)\z}) }, no_chdir => 1 }, "$package/src") if -d "$package/src";
            my $root = $held ? "$package/src" : $package;
            find({ no_chdir => 1, wanted => sub {
                my ($at, $name) = ($_, m{([^/]*)\z});
                if ($at ne $root && -d $at) {
                    $File::Find::prune = 1 if $name eq "tests" || $name =~ /^[._]/ || -f "$at/avra.toml" || $at =~ m{^\Q$package\E/(?:build|vendor)\z};
                    return;
                }
                return unless $name =~ /^[^._].*[.]av\z/ && -f $at && open my $file, "<", $at;
                $read = 1;
                while (<$file>) { $used{$1} = 1 if /^\s*(?:export +)?use +\@std[.](\w+)/ }
            } }, $root);
            next if $read;
            print STDERR "No source found under $package\n";
            exit 2;
        }
        print "$_\n" for sort keys %used;' "$@"
}

# Whether a package stands at a directory: it has a manifest, or the sources of one.
compiler_sources_stands() { [ -f "$1/avra.toml" ] || [ -d "$1/src" ] || { set -- "$1"/*.av; [ -f "$1" ]; }; }

# Every package the entries reach by a `use`, themselves among them, whether it stands or not: read a step at a time.
compiler_sources_reached() { # <entry package ...>, from the root
    _cs_seen= _cs_pending=$*
    while [ -n "$_cs_pending" ]; do
        _cs_seen="$_cs_seen $_cs_pending" _cs_dirs=
        for _cs_d in $_cs_pending; do ! compiler_sources_stands "packages/$_cs_d" || _cs_dirs="$_cs_dirs packages/$_cs_d"; done
        _cs_pending=
        [ -n "$_cs_dirs" ] || break
        _cs_used=$(compiler_sources_used $_cs_dirs) || return 2
        for _cs_dep in $_cs_used; do
            case " $_cs_seen " in *" std-$_cs_dep "*) ;; *) _cs_pending="$_cs_pending std-$_cs_dep" ;; esac
        done
    done
    for _cs_d in $_cs_seen; do printf 'packages/%s\n' "$_cs_d"; done
}

compiler_sources_roots() { # <root> [entry package ...]
    _cs_root=$1; shift
    (
        cd "$_cs_root" || exit 1
        _cs_all=$(compiler_sources_reached avra3 std-prelude "$@") || exit 2
        {
            for _cs_d in $_cs_all; do ! compiler_sources_stands "$_cs_d" || printf '%s\n' "$_cs_d"; done
            [ ! -d runtime ] || printf '%s\n' runtime
            [ ! -f Makefile ] || printf '%s\n' Makefile
        } | LC_ALL=C sort -u
    )
}

# Those of the lines on stdin whose path is in the set, in their order. A path under a root is by its ending, else where a literal of a
# source ends in its name; what the sources name is read once, and only where a line asks for it.
compiler_sources_kept() { # <what stands before a path in its line, a regular expression>; uses $_cs_roots and $_cs_tree
    LC_ALL=C perl -MFile::Find -e '
        my ($before, $tree, $left_out, @roots) = @ARGV;
        my ($own) = grep { $_ eq "Makefile" } @roots;
        my @dirs = grep { $_ ne "Makefile" } @roots;
        my $under = join "|", map { quotemeta } @dirs;
        my $named;
        my $reads = sub {
            if (-d $_) { my $at = substr $_, 1 + length $tree; $File::Find::prune = 1 if "$at/" =~ m{$left_out}; return }
            return unless /[.](?:av|[ch]|toml)\z/ && -f $_ && open my $file, "<", $_;
            while (<$file>) { $named->{$1} = 1 while m{([^/" \n]+)"}g }
        };
        while (<STDIN>) {
            chomp(my $path = $_);
            $path =~ s/$before//; $path =~ s{^[.]/}{};
            next if $path =~ m{$left_out};
            next unless $own && $path eq "Makefile" || $path =~ m{^(?:$under)/};
            if ($path !~ m{(?:^|/)Makefile\z|[.](?:av|toml|c|h|cc|cpp|s)\z}) {
                if (!$named) { $named = {}; find({ wanted => $reads, no_chdir => 1 }, grep { -d } map { "$tree/$_" } @dirs) }
                next unless $named->{$path =~ s{^.*[/ ]}{}r};
            }
            print /\n\z/ ? $_ : "$_\n";
        }' "$1" "$_cs_tree" "$compiler_sources_left_out" $_cs_roots
}

if [ "${0##*/}" = compiler-sources.sh ]; then
    _cs_mode=${1:-}
    case $_cs_mode in
        roots|filter|filter-git|filter-warm|list|reached|files|left-in) ;;
        *)
            sed -n '3,17s/^# \{0,1\}//p' "$0" >&2
            exit 2 ;;
    esac
    shift
    case $_cs_mode in
        files) compiler_sources_files "$@"; exit ;;
        left-in) compiler_sources_left_in; exit ;;
    esac
    _cs_tree=${1:-.}
    [ $# -eq 0 ] || shift
    if [ "$_cs_mode" = reached ]; then
        _cs_all=$(cd "$_cs_tree" && compiler_sources_reached "$@") || exit
        printf '%s\n' "$_cs_all" | LC_ALL=C sort -u
        exit
    fi
    _cs_roots=$(compiler_sources_roots "$_cs_tree" "$@") || exit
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
