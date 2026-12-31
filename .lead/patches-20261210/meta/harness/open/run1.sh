cd ~/.avra/meta-lane/open
./new time clone/engine3 1; ls -l clone/engine3/tiers; ./new time clone/engine3 6; ./new time clone/engine3 1 >/dev/null
/usr/bin/time -l ./new time clone/engine3 1 2>&1 | egrep "open|maximum|reclaims|real"; time ./new check clone/engine3 dump.bin
