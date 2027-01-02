# THE COMPILER A LINE IS GIVEN: a part of there.sh in a file of its own. Which one that is, how it is told, and how long a line waits for the
# trunk's before it begins.
# The avra3 a line here is given: that of the trunk's commit its <lane> asked for, where it stands, else the trunk's built last, else the saved one.
given() { # [<lane>]
  local c=; [ -z "${1:-}" ] || c=$(cat "$TRUNKS/asked.$1" 2>/dev/null)
  if [ -n "$c" ] && [ -x "$TRUNKS/$c/avra3" ]; then echo "$(readlink -f "$TRUNKS/$c")/avra3"
  elif [ -x "$TRUNKS/current/avra3" ]; then echo "$(readlink -f "$TRUNKS/current")/avra3"; else echo "$FIRST/build/avra3"; fi
}
# <commit>'s compiler asked for by <lane>, whose tree stands on it, until it asks for another.
asks_for() { [ -z "${2:-}" ] || { mkdir -p "$TRUNKS"; echo "$1" > "$TRUNKS/asked.$2.next" && mv "$TRUNKS/asked.$2.next" "$TRUNKS/asked.$2"; }; } # <commit> [<lane>]
# <commit> noted as the trunk's head, or as the `base` a tree stands on, which is laid beside the head's and never in its place.
noted_as() { # <commit> [base]
  if [ "${2:-}" = base ]; then : > "$TRUNKS/$1.base"; else echo "$1" > "$TRUNKS/asked"; find "$TRUNKS/$1.base" -delete 2>/dev/null; fi
}
# Whether <commit>'s compiler comes beside the one built last: it is a tree's base, or stood here before that one. Where none of the trunk's stands it is the first.
is_beside() { ! by_saved && { [ -e "$TRUNKS/$1.base" ] || { [ -x "$TRUNKS/$1/avra3" ] && [ "$(readlink -f "$TRUNKS/$1")" != "$(readlink -f "$TRUNKS/current")" ]; }; }; }
# Whether that is the saved one, days old, which may be too old to read a source of today: it builds no compiler of the trunk.
by_saved() { [ "$(given)" = "$FIRST/build/avra3" ]; }
# That one as `<commit> <seconds>` or `saved <seconds>`, by how long ago it was made, and `pooled` where the store root it
# opens holds what the pool does; nothing where none stands.
given_told() { # [<lane>]
  g=$(given "${1:-}"); [ -x "$g" ] || return 0; b=${g%/avra3}; b=${b##*/}; [ "$g" != "$FIRST/build/avra3" ] || b=saved
  echo "$b $(perl -e 'print time - (stat shift)[9]' "$g")$([ ! -f "${g%/avra3}/pooled" ] || echo " pooled")"
}
# The trunk's compiler <lane> asked for, or the last asked of this runner, where the pool holds it and it does not stand here yet, waited for up to
# AWAITED_S with the place of <lane> held; how many seconds that took is left in `waited`, and none is where nothing is
# awaited: one that has to be built takes minutes, and a line goes on without it, but never by the saved one while the pool holds
# that of a head before it. Where any other stands, a line of a tree's own compiler awaits none, and no head is awaited again that did not
# come in that time.
AWAITED_S=${WARM_AWAITED_S:-120}
trunk_awaited() { # <lane> <store>
  local c began f ll rr lt any=; waited=
  c=$(cat "$TRUNKS/asked.$1" 2>/dev/null || cat "$TRUNKS/asked" 2>/dev/null)
  by_saved || case ${2:-} in own:line-*) return 0 ;; *) [ "$(cat "$TRUNKS/unmet" 2>/dev/null)" != "$c" ] || return 0 ;; esac
  [ -n "$c" ] && case $(trunk_head "$c") in Building|Put) ;; *) false ;; esac || return 0
  pool_has "$c" || { by_saved && [ -n "$(pool_newest "$c")" ] && any=1; } || return 0
  began=$(date +%s); waited=0
  while [ "$(given "$1")" != "$(readlink -f "$TRUNKS")/$c/avra3" ] && { [ -z "$any" ] || by_saved; } && case $(trunk_head "$c") in Failed*|Missing) false ;; esac && [ "$waited" -lt "$AWAITED_S" ]; do
    for f in "$W/claims/$1"/*; do [ ! -f "$f" ] || { read -r ll rr lt _ < "$f"; echo "$ll $rr $lt $(date +%s)" > "$f"; }; done
    sleep 0.2; waited=$(($(date +%s) - began))
  done
  [ "$waited" -lt "$AWAITED_S" ] || echo "$c" > "$TRUNKS/unmet"
}
# What a line is told of its compiler before it begins, on stderr: how long it waited for the trunk's, and that it is given
# the saved one, which is days old, where no compiler of the trunk stands, or none.
given_said() {
  [ -z "$waited" ] || echo "remote: waited $waited s for the trunk's compiler"
  [ ! -s "$TRUNKS/asked" ] || case "$(given_told)" in saved*) echo "remote: GIVEN THE SAVED COMPILER, $(($(given_told | cut -d' ' -f2) / 86400)) days old: the trunk's $(cut -c1-10 "$TRUNKS/asked") does not stand here ($(trunk_head "$(cat "$TRUNKS/asked")" | cut -d' ' -f1))" ;; '') echo "remote: NO COMPILER STANDS HERE: neither the trunk's $(cut -c1-10 "$TRUNKS/asked") nor a saved one" ;; esac
}
