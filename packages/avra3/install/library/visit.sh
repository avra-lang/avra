#!/bin/sh
# A person's visit to the library on port `$1`, a line a step: what was asked, the status, and what the answer holds.
# The cookie is carried here: some curls keep none that is `Secure` where it came over http, as it does on the machine itself.
B=http://127.0.0.1:$1 J= H=$(mktemp)
ask() { n=$1; shift; o=$(curl -sS -m 10 -b "$J" -D "$H" -w '\n%{http_code} %{redirect_url}' "$@" 2>&1); printf '%-22s %s | %s\n' "$n" "$(echo "$o" | tail -1)" "$(echo "$o" | sed '$d' | tr '\n' ' ' | sed 's/<title>[^<]*<.title>//; s/<option[^>]*>//g' | cut -c1-${W:-230})"; c=$(sed -n 's/^[Ss]et-[Cc]ookie: \([^;]*\).*/\1/p' "$H"); J=${c:-$J}; }
ask "home, a stranger" $B/
ask "api, a stranger" $B/api/books
ask "login page" $B/login
ask "wrong password" -d 'name=admin&password=no' $B/login
ask "empty form" -d '' $B/login
ask "right password" -d 'name=admin&password=change-me' $B/login
ask "add an author" --data-urlencode 'name=Ursula <Le Guin>' $B/authors
ask "wrong input" -d 'title=&year=12&author=1' $B/books/new
ask "year is a word" -d 'title=T&year=soon&author=1' $B/books/new
ask "no such author" -d 'title=T&year=1974&author=99' $B/books/new
ask "add a book" -d 'title=The Dispossessed&year=1974&author=1' $B/books/new
ask "list" $B/
ask "edit page" $B/books/1/edit
ask "edit" -d 'title=The Dispossessed, 2nd&year=1975&author=1' $B/books/1/edit
ask "api" $B/api/books
ask "delete" -d '' $B/books/1/delete
ask "api, empty" $B/api/books
ask "no such book" $B/books/9/edit
ask "no such page" $B/nowhere
ask "sign out" -d '' $B/logout
ask "home again" $B/
