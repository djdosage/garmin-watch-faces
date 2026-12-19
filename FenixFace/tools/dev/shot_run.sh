#!/bin/bash
# shot_run.sh <face> [Key=Value ...] : build the screenshot copy with those settings and load it in the simulator
face=$1; shift
dev=${DEV:-fenix9pro51mm}
SP=${SCRATCH:-/tmp/faces-scratch}
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
export PATH="/opt/homebrew/opt/openjdk@17/bin:$PATH"
name=$(echo $face | tr a-z A-Z)
cd "$SP/shots/$face" || exit 1
cp "$SP/shots/$face/resources/settings/properties.xml" /tmp/props.$$ 2>/dev/null
for kv in "$@"; do k=${kv%%=*}; v=${kv#*=}; sed -i '' -E "s#(<property id=\"$k\" type=\"[a-z]+\">)[^<]+#\1$v#" resources/settings/properties.xml; done
"$SDK/bin/monkeyc" -f monkey.jungle -d $dev -l 3 -y ../developer_key.der -o shot.prg > build.log 2>&1 || { tail -5 build.log; exit 1; }
cp /tmp/props.$$ resources/settings/properties.xml; rm -f /tmp/props.$$
pkill -f MonkeyDoDeux; # stored settings outlive a build and win over its defaults; the simulator files them under whichever
# .prg name it first saw for the app (SHOT, the face's own name, or a smoke-test name like MERIDIAN-FR255S)
rm -f "$TMPDIR/com.garmin.connectiq/GARMIN/APPS/SETTINGS/$name.SET" "$TMPDIR/com.garmin.connectiq/GARMIN/APPS/SETTINGS/$name-"*.SET "$TMPDIR/com.garmin.connectiq/GARMIN/APPS/SETTINGS/SHOT.SET"; sleep 1
("$SDK/bin/monkeydo" shot.prg $dev > run.log 2>&1 &)
sleep 8; cat run.log; echo "loaded $face $*"
