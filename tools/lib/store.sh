# WHERE THE MACHINE'S STORE LIES, for a shell that starts before any compiler stands: the place a run is told, else the one the
# compiler takes by itself (packages/std-engine/src/placed.av, whose spec holds the two to one answer).
if [ -z "${AVRA_MACHINE_STORE_DIR:-}" ] && [ -n "${HOME:-}" ]; then
    AVRA_MACHINE_STORE_DIR="$HOME/.avra/shared-store"
    export AVRA_MACHINE_STORE_DIR
fi
