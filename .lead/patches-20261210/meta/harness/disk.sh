# frees disk where under 4 GB stands free, then stops its caller under 2.5 GB: `sh disk.sh || exit`
free() { df -m /System/Volumes/Data | awk 'END{print $4}'; }
[ "$(free)" -ge 4000 ] || (cd ~/projects/tristanMatthias/avra && timeout 400 sh tools/free_disk.sh 6000 > /dev/null 2>&1)
f=$(free); [ "$f" -ge 2500 ] || { echo "STOPPED: $f MB of disk free, under 2500" | tee -a ~/.avra/meta-lane/stopped.log; exit 75; }
