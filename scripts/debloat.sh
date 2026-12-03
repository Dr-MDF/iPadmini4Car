#!/bin/sh
# iPadmini4Car by Dr.MDF - MIT License
# Debloat for iPad mini 4 (iPad5,1) on iPadOS 15.8.4, Dopamine rootless jailbreak.
# Disables background daemons that a car media/navigation iPad does not need.
# Nothing is deleted: each daemon is only marked "disabled" in launchd.
# The setting persists across reboots, even when the jailbreak is not active.
# Undo everything with: debloat-restore.sh
#
# Usage (as root):  sh debloat.sh [A] [B] [C]
#   A = analytics, ads, photo analysis, Screen Time, Home, Game Center, widgets
#   B = Siri and Siri Suggestions (turn Siri off in Settings first)
#   C = Mail
# With no arguments, only group A is applied.

GROUP_A="com.apple.photoanalysisd com.apple.mediaanalysisd com.apple.cloudphotod
com.apple.aggregated com.apple.analyticsd com.apple.amsengagementd
com.apple.ap.promotedcontentd com.apple.ap.adprivacyd com.apple.coreidvd
com.apple.nfcd com.apple.routined com.apple.itunescloudd com.apple.ensemble
com.apple.gamed com.apple.studentd com.apple.familycircled
com.apple.ScreenTimeAgent com.apple.homed com.apple.chronod
com.apple.mediastream.mstreamd"

GROUP_B="com.apple.assistantd com.apple.siriactionsd com.apple.siriinferenced
com.apple.siriknowledged com.apple.suggestd com.apple.duetexpertd com.apple.parsecd"

# Do NOT add com.apple.searchd (Spotlight): assetsd (Photos) queries it in a
# tight retry loop when it is missing and then burns a full CPU core.
GROUP_C="com.apple.email.maild"

LOG=/var/mobile/debloat.log

if [ "$(id -u)" != "0" ]; then
    echo "Run as root: sudo sh $0 $*"
    exit 1
fi

[ $# -eq 0 ] && set -- A

for g in "$@"; do
    case "$g" in
        A) labels="$GROUP_A";;
        B) labels="$GROUP_B";;
        C) labels="$GROUP_C";;
        *) echo "Unknown group: $g"; exit 1;;
    esac
    for l in $labels; do
        launchctl disable "system/$l" && echo "$l" >> "$LOG"
        launchctl bootout "system/$l" 2>/dev/null
        echo "disabled: $l"
    done
done

sort -u "$LOG" -o "$LOG"
echo
echo "Done. $(wc -l < "$LOG") daemons disabled in total (list: $LOG)."
echo "Reboot the iPad (then re-jailbreak with Dopamine) for the full effect."
