#!/bin/bash
# restore-combo.sh - undo breakit-combo.sh. Run with sudo.
# Read the fault record first:  sudo cat /root/.fault
# This script keeps it as /root/.fault.last instead of deleting it.

[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }

iface=$(ip route show default | awk '{print $5; exit}')

rm -f /var/lib/.lab-pad
resolvectl revert "$iface"
[ -f /root/.fault ] && mv /root/.fault /root/.fault.last

echo "restored: pad removed, DNS reverted on $iface"
echo "last fault record kept as /root/.fault.last"
df -h / | tail -1
resolvectl status "$iface" | grep -E 'DNS Servers'
