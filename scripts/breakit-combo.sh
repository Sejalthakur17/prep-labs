#!/bin/bash
# breakit-combo.sh - two-fault injector for capstone ticket practice.
# Run with sudo on a throwaway lab machine only. Prints nothing.
#
#   Fault 1: DNS override on the default interface -> a server that never answers (192.0.2.1)
#   Fault 2: a pad file that leaves about 30 MiB free on /
#
# Suggested ticket: "Software updates and installs fail."
# Note: `apt update` can still succeed when nothing new has to be downloaded,
# so the disk fault shows on installs and upgrades, not necessarily on `apt update`.
#
# The result of both steps is written to /root/.fault (root-only), so a silent
# failure of the pad step is visible afterwards.
# Undo with: sudo ./restore-combo.sh

[ "$(id -u)" -eq 0 ] || exit 1
exec >/dev/null 2>&1

PAD=/var/lib/.lab-pad
iface=$(ip route show default | awk '{print $5; exit}')
[ -n "$iface" ] || exit 1

# Fault 2 (disk)
rm -f "$PAD"
avail=$(df --output=avail -B1M / | tail -1 | tr -d ' ')
pad_state=skipped
if [ "$avail" -gt 120 ]; then
    if fallocate -l "$((avail - 30))M" "$PAD"; then pad_state=ok; else pad_state=failed; fi
fi

# Fault 1 (DNS)
resolvectl dns "$iface" 192.0.2.1

free_mb=$(df --output=avail -B1M / | tail -1 | tr -d ' ')
dns_now=$(resolvectl dns "$iface")
echo "combo $(date -u +%FT%TZ) iface=$iface pad=$pad_state free_mb=$free_mb dns=\"$dns_now\"" > /root/.fault
chmod 600 /root/.fault
