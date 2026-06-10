#!/usr/bin/env bash
# Capture a backtrace of a frozen roxterm. Run this the instant the UI hangs,
# BEFORE you kill it. Works on the RelWithDebInfo build (full symbols).
#
#   ./freeze-bt.sh            # auto-detect the roxterm pid
#   ./freeze-bt.sh <pid>      # if you have several, pass the frozen one
#
# Writes a timestamped report to ./freeze-<pid>-<time>.txt and prints the path.
set -u

pid="${1:-}"
if [ -z "$pid" ]; then
    # newest roxterm whose exe is the installed binary
    pid=$(pgrep -x roxterm | tail -n1)
fi
if [ -z "$pid" ] || [ ! -d "/proc/$pid" ]; then
    echo "No roxterm process found. Pass the pid explicitly: ./freeze-bt.sh <pid>" >&2
    exit 1
fi

ts=$(date +%Y%m%d-%H%M%S)
out="freeze-${pid}-${ts}.txt"

{
    echo "==== roxterm freeze report  pid=$pid  $ts ===="
    echo
    echo "---- exe ----"
    ls -l "/proc/$pid/exe"
    echo
    echo "---- per-thread CPU / state (is a thread spinning?) ----"
    # %cpu per thread distinguishes livelock (one thread ~100%) from deadlock (all idle)
    ps -L -o tid,stat,pcpu,wchan:32,comm -p "$pid"
    echo
    echo "---- per-thread kernel wchan ----"
    for t in /proc/$pid/task/*; do
        tid=$(basename "$t")
        printf 'tid %-7s wchan=%s\n' "$tid" "$(cat "$t/wchan" 2>/dev/null)"
    done
    echo
    echo "---- gdb: all threads, full backtrace ----"
    gdb -p "$pid" -batch -nx \
        -ex "set pagination off" \
        -ex "thread apply all bt full" \
        -ex "detach" -ex "quit" 2>&1
} | tee "$out"

echo
echo "Saved: $out"
echo "Send me that file (or paste the 'gdb' section) and I can pinpoint the hang."
