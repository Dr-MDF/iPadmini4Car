#!/bin/sh
# iPadmini4Car by Dr.MDF - MIT License
# Undo debloat.sh: re-enables every daemon it disabled.
# Usage (as root):  sh debloat-restore.sh
LOG=/var/mobile/debloat.log

if [ "$(id -u)" != "0" ]; then
    echo "Run as root: sudo sh $0"
    exit 1
fi
if [ ! -s "$LOG" ]; then
    echo "Nothing to restore ($LOG is empty or missing)."
    exit 0
fi

while read -r l; do
    [ -n "$l" ] || continue
    launchctl enable "system/$l"
    echo "enabled: $l"
done < "$LOG"

mv "$LOG" "$LOG.restored"
echo
echo "Done. Reboot the iPad so the daemons start again."
