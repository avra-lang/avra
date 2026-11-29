Probes quoted in docs/2026_11_27_SYNC.md: `app/` in §3; the rest in §11 at commit 707caa1.

- `app/typed` — the worked app of §1, checked as one package. `app/int_ids` is the same app with
  `int` ids, to see past std-db's id law. `app/slots` runs the explicit list with slots;
  `app/facts` asks for remote facts on a plain list and row. A file that cannot parse by design
  ends `.probe`, since `fmt` refuses it: copy it to `.av`, then `./avra check <dir>`.

- `live/` — live queries: subscriptions indexed by equality key, fan-out per write against a
  scan: `./avra build scratch-probes/sync/live`, run the binary. `live_memory/` holds 1,000,000
  subscriptions and their index; run it under `AVRA_MEM_STATS=1` for memory per subscription.
- `register/` — the per-field register merge: `./avra build scratch-probes/sync/register`, run the
  binary; `AVRA_MEM_STATS=1` for memory.
- `prior_art.mjs` — Yjs and Automerge over the same workloads:
  `npm i yjs@13.6.20 @automerge/automerge@2.2.8`, then `node --expose-gc prior_art.mjs`.
- `order_keys.mjs` — fractional position key length under four insertion patterns.
