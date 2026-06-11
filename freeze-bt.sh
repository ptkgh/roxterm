#!/usr/bin/env bash
# Capture a diagnostic report of a frozen roxterm. Run this the instant the UI
# hangs, BEFORE you kill it. Works on the RelWithDebInfo build (full symbols).
#
#   ./freeze-bt.sh            # auto-detect the roxterm pid
#   ./freeze-bt.sh <pid>      # if you have several, pass the frozen one
#
# Writes a timestamped report to ./freeze-<pid>-<time>.txt and prints the path.
#
# TIP — try reviving before killing: a frozen-looking window is usually a
# mutter frame-sync stall (render dead, input alive). Minimize/restore the
# window or resize it by a pixel and it normally comes back to life.
# (Diagnosis 2026-06-11: mutter logs "Frame has assigned frame counter but no
# frame drawn time", then never sends _NET_WM_FRAME_DRAWN; GTK waits forever.)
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

# Use the process's own DISPLAY for the X11 queries below
disp=$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | sed -n 's/^DISPLAY=//p')
[ -n "$disp" ] && export DISPLAY="$disp"

ts=$(date +%Y%m%d-%H%M%S)
out="freeze-${pid}-${ts}.txt"

{
    echo "==== roxterm freeze report  pid=$pid  $ts  DISPLAY=${disp:-unknown} ===="
    echo
    echo "---- exe ----"
    ls -l "/proc/$pid/exe"
    stat -c 'binary mtime: %y' "$(readlink "/proc/$pid/exe")" 2>/dev/null
    echo
    echo "---- per-thread CPU / state (is a thread spinning?) ----"
    # %cpu per thread distinguishes livelock (one thread ~100%) from deadlock (all idle)
    ps -L -o tid,stat,pcpu,wchan:32,comm -p "$pid"
    echo
    echo "---- session / compositor context ----"
    tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep -E '^XDG_SESSION_TYPE='
    command -v dpkg-query >/dev/null && dpkg-query -W gnome-shell 2>/dev/null
    pgrep -a obs 2>/dev/null || echo "obs: not running"
    echo
    echo "---- compositor journal, last 10 min (frame-sync errors show here) ----"
    if command -v journalctl >/dev/null; then
        journalctl --user --since "-10 min" --no-pager 2>/dev/null \
            | grep -iE "gnome-shell|mutter" \
            | grep -viE "Can't update stage" | tail -25
    else
        echo "journalctl not available"
    fi
    echo
    echo "---- X socket Recv-Q (data delivered but unread => poll-wakeup bug; 0 => server sent nothing) ----"
    command -v ss >/dev/null && ss -xp 2>/dev/null | grep "pid=$pid" | awk '{print $1, "Recv-Q="$3, $NF}' \
        || echo "ss not available"
    echo
    echo "---- roxterm toplevels: frame-sync counters (_NET_WM_SYNC_REQUEST_COUNTER) ----"
    if command -v xwininfo >/dev/null && command -v xprop >/dev/null && [ -n "${DISPLAY:-}" ]; then
        xwininfo -root -tree 2>/dev/null | grep -iE '\("roxterm"' | while read -r line; do
            wid=$(echo "$line" | grep -oE '0x[0-9a-f]+' | head -1)
            [ -n "$wid" ] || continue
            wpid=$(xprop -id "$wid" _NET_WM_PID 2>/dev/null | grep -oE '[0-9]+$')
            [ "$wpid" = "$pid" ] || continue
            echo "window $wid:"
            xprop -id "$wid" WM_NAME _NET_WM_SYNC_REQUEST_COUNTER 2>/dev/null | sed 's/^/  /'
        done
    else
        echo "xwininfo/xprop/DISPLAY not available"
    fi
    echo
    echo "---- gdb: all threads, full backtrace (pauses the process briefly; kept last) ----"
    gdb -p "$pid" -batch -nx \
        -ex "set pagination off" \
        -ex "thread apply all bt full" \
        -ex "detach" -ex "quit" 2>&1
} | tee "$out"

echo
echo "Saved: $out"
echo "Before killing: try minimize/restore or a 1px resize of the frozen window first."
