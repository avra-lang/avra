#!/bin/sh
# front-run.sh: runs the front queue under the heavy lock until it is empty, in a session of its own, whoever asked for it
# ending or not. `lockf -k` stays in `ps` for as long as what it runs: one seen there may HOLD the lock, so look for its child first.
perl -MPOSIX -e 'exit if fork; POSIX::setsid(); exec @ARGV' lockf -k -t 14400 "$HOME/.avra/heavy.lock" env AVRA_HEAVY_HELD=1 sh "$HOME/.avra/xk/front.sh" >> "$HOME/.avra/front/done/runner.log" 2>&1 < /dev/null
