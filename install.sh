#!/bin/sh
# iPadmini4Car by Dr.MDF - MIT License
# Install ./dist onto the iPad over SSH, as root.
# Usage:  ./install.sh <ssh target> [extra ssh options]
#   USB:   iproxy 2222 22 &   then   ./install.sh root@localhost -p 2222
#   Wi-Fi: ./install.sh root@<iPad IP>
# Root must accept your SSH key (see scripts/ssh-keyonly.sh).
set -e
cd "$(dirname "$0")"
[ $# -ge 1 ] || { sed -n '3,8p' "$0"; exit 1; }
T=$1; shift
ls dist/*.deb dist/*.ipa >/dev/null 2>&1 || { echo "Run ./build.sh first (or download dist/ from Releases)."; exit 1; }
ssh "$@" "$T" 'rm -rf /tmp/carhome-dist && mkdir /tmp/carhome-dist'
scp -q $(echo "$@" | sed 's/-p /-P /') dist/* "$T":/tmp/carhome-dist/
ssh "$@" "$T" 'set -e
cd /tmp/carhome-dist
dpkg -i ./*.deb
H=$(ls -d /var/containers/Bundle/Application/*/TrollStore.app 2>/dev/null | head -1)/trollstorehelper
[ -x "$H" ] || { echo "TrollStore not found: install CarHome.ipa with TrollStore manually."; exit 1; }
"$H" install ./*.ipa
uicache -a >/dev/null 2>&1 || true
killall SpringBoard
echo "Installed. Open the Car app once and allow Contacts access."'
