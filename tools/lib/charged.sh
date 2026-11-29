# WHAT A PROCESS COSTS THE MACHINE IS ITS ANONYMOUS MEMORY AND THE FILE PAGES IT DIRTIED, never the clean
# file pages it maps: a mapped pack is page cache the kernel takes back under pressure, so a cap or an
# admission that charged it would hold a slice to memory nobody spent. `charged_mb` reads the
# concatenated smaps_rollup of a tree on stdin and answers its charge in MB: each process's Pss_Anon and
# Pss_Shmem, and the part of its Pss_Dirty that is neither, summed — or its Pss where the kernel says no
# Pss_Anon.
charged_mb() {
    awk '
        function close_one() {
            if (!seen) return
            d = dirty - anon - shm; if (d < 0) d = 0
            s += split_ok ? anon + shm + d : pss
        }
        /\[rollup\]/ { close_one(); seen = 1; pss = anon = shm = dirty = 0; split_ok = 0; next }
        $1 == "Pss:" { pss = $2; if (!seen) seen = 1 }
        $1 == "Pss_Anon:" { anon = $2; split_ok = 1 }
        $1 == "Pss_Shmem:" { shm = $2 }
        $1 == "Pss_Dirty:" { dirty = $2 }
        END { close_one(); print int(s / 1024) }'
}
