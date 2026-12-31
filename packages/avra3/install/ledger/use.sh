#!/bin/sh
# A person's use of the tool `$1`: right and wrong input, and an https server of an unknown name on port `$2`; what it says, and its status.
P=$1 S=https://127.0.0.1:$2 D=$(mktemp -d)
cd "$D" || exit
echo '{"currency": "EUR", "entries": [{"name": "rent", "amount": 900.5}, {"name": "books", "amount": 40.25}]}' >good.json
echo '{"currency": "EUR", "entries": [{"name": "rent", "amount": "much"}, {"amount": 2.5}]}' >bad.json
run() { echo "\$ ledger $*"; "$P" "$@" 2>&1; echo "[status $?]"; }
# what the tool says is all that is told: a shell tells of a server it ended too, or not, by how soon that ended
exec 2>/dev/null

openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -pkeyopt ec_param_enc:named_curve -nodes -keyout key.pem -out cert.pem -days 2 -subj /CN=nobody.test
openssl s_server -accept "$2" -key key.pem -cert cert.pem -www >/dev/null &
server=$!
curl -sk --retry 20 --retry-delay 1 --retry-connrefused -o /dev/null "$S/"
run sum good.json --url "$S/" | sed "s/:$2/:PORT/g"
kill $server
wait $server
run sum good.json --url "$S/" | sed "s/:$2/:PORT/g"
run sum bad.json
run sum none.json
run sum
run sum good.json --urll x
run --version
