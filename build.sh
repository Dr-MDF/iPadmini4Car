#!/bin/sh
# iPadmini4Car by Dr.MDF - MIT License
# Build every package into ./dist. Needs Theos (THEOS env var) with the
# iPhoneOS 15.6 SDK, and ldid on PATH.
set -e
cd "$(dirname "$0")"
: "${THEOS:?Set THEOS to your Theos directory}"
export THEOS_PLATFORM_DEB_COMPRESSION_TYPE=gzip
rm -rf dist && mkdir dist
for d in CarHomeSB WazeSplitFix PhoneGPS SwipeToNav carprio setprio mrbench axset setwallpaper; do
    echo "== $d"
    (cd "$d" && rm -rf packages && make clean >/dev/null && make package FINALPACKAGE=1 >/dev/null)
    cp "$d"/packages/*.deb dist/
done
echo "== CarHome (app)"
(cd CarHome && rm -rf packages && make clean >/dev/null && make package FINALPACKAGE=1 PACKAGE_FORMAT=ipa >/dev/null)
cp CarHome/packages/*.ipa dist/
ls -1 dist
