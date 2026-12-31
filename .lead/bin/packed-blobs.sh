# packed-blobs.sh [older-minutes [folder]]: each file past 600 KB, the small first, of a folder whose files are written once, the shared store's blobs unless another is named, idle that long is held by the file system compressed: the same octets to every reader, about half the room. A blob is replaced by one rename, after the two are compared
B=${2:-$HOME/.avra/shared-store/engine3/blobs}; T=$HOME/.avra/xk/packing; mkdir -p "$T" || exit 1; n=0
find "$B" -type f -size +600k -size -300M -mmin +${1:-240} ! -flags +compressed -exec stat -f "%z %N" {} + | sort -n | cut -d" " -f2- | while read -r f; do
  x="$T/${f##*/}"; while [ "$(df -Pm "$HOME" | awk 'NR==2{print $4}')" -lt 900 ]; do sleep 5; done; ditto --hfsCompression "$f" "$x" && cmp -s "$f" "$x" && [ "$(stat -f %b "$x")" -lt "$(stat -f %b "$f")" ] && mv "$x" "$f" || find "$T" -type f -delete
done; df -Pm "$HOME" | awk 'NR==2{print $4}'
