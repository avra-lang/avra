cd ~/.avra/meta-lane; find rides/stc -delete; cp -Rc rides/st rides/stc; mv rides/packed rides/packed.away
TOOLS=0 STORE_DIR=$PWD/rides/stc/engine3 sh alone/files.sh; mv rides/packed.away rides/packed
