# HOW MANY WORDS EACH VERB TAKES AFTER ITS NAME: a part of there.sh in a file of its own, read where its verbs begin. One given another
# count, or that is none of these, does nothing and ends by 2, so a word a newer client says is never dropped unheard.
counted() { # <verb> <words...>
  local n=$(($# - 1)) least most verbs
  while read -r least most verbs; do
    [[ " $verbs " == *" $1 "* ]] || continue
    [ "$n" -lt "$least" ] || [ "$n" -gt "$most" ] || return 0
    [ "$most" -lt 999 ] || most="any number of"
    [ "$least" = "$most" ] || least="$least to $most"
    echo "there.sh: $1 takes $least word(s), and was given $n" >&2; return 2
  done <<'END'
0 0 up tight stands-down stands_down roomy-asked tmp-left host protocol floor keeps settings free status pool-swept place-lines
0 0 trunk-first trunk_first store_first stores stores_looked
0 1 roomy roomy_held stop llvm-laid release-laid
1 1 answers-off cancel checked_own compiler compilers-shared ended files made own-down pack-up save store-have store-put took
1 1 store-based store_based trunk-headed trunk-left trunk_left trunk_later trunk_locked trunk_built release-made llvm-brought ahead-at ahead-awaited store-filled
1 2 answers-sent answers-up release-tried trunk trunk-make trunk-met trunk_got
1 3 trunk_claimed trunk-put trunk_put trunk-name trunk-name-of
2 2 changed_own goes_live leave level_own own-is promise promise_held take take_locked take_own
2 2 linked_beside store-clean store-get store-warm-take store-warm-restore
2 2 trunk-await trunk-more trunk-named trunk-ready trunk-soon
2 3 trunk_ready own-up store-beside store-install
2 999 cancel-named
3 3 begins check follow linked_line pack-down put_back set_by store_anew store-warm-save store-warm-save-key store-warm-save-locked
3 4 answers-down place
4 4 body trunk-ahead trunk_ahead
4 5 level level_locked
6 7 go go_own
END
  echo "there.sh: no verb of its is ${1:-named}" >&2; return 2
}
