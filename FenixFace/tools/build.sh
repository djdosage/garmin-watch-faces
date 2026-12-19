#!/bin/bash
# Build helper for the faces.
#
#   tools/build.sh run alpine [device]     build for one device and open it in the simulator
#   tools/build.sh prg alpine [device]     release .prg for one device (sideloading)
#   tools/build.sh watches crest           release .prgs for my two watches (fēnix 8 51mm, fēnix 9 Pro 51mm)
#   tools/build.sh watches all             the same for every face
#   tools/build.sh export alpine           store package (.iq) with every supported device
#   tools/build.sh export all              every face (alpine ridge summit massif meridian crest)
#   tools/build.sh beta all                beta store packages (separate beta app ids) in dist/beta
#   tools/build.sh prg titan fenix9pro51mm   Titan (built for the fēnix 9 Pro 51mm only)
#   tools/build.sh prg ride edge850        the Ride data field for the Edge 850 (sideload only)
#   tools/build.sh prg ride2 edge850       Ride 2, its second half for a screen shared with the map
#   tools/build.sh run ridgeline fenix8solar51mm   Ridgeline (its own code, not the shared engine;
#                                                  fēnix 8 Solar only until it has an AMOLED always-on view)
#
# Needs Java 17 and the Connect IQ SDK (see README.md). Default device: fenix847mm.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
KEY="$ROOT/developer_key.der"
if [ -d /opt/homebrew/opt/openjdk@17/bin ]; then
    export PATH="/opt/homebrew/opt/openjdk@17/bin:$PATH"
fi

cmd="${1:-}"
face="${2:-}"
device="${3:-fenix847mm}"

ALL="alpine ridge summit massif meridian crest"
WATCHES="fenix847mm fenix9pro51mm"   # fēnix 8 51mm (shares the 47mm build) and fēnix 9 Pro 51mm
# Type-check level: strict for the shared-engine faces, gradual for Ridgeline, whose code isn't typed.
level_of() { case "$1" in ridgeline) echo 1 ;; *) echo 3 ;; esac; }
name_of() { case "$1" in alpine) echo Alpine ;; ridge) echo Ridge ;; summit) echo Summit ;; massif) echo Massif ;; meridian) echo Meridian ;; crest) echo Crest ;; titan) echo Titan ;; ride) echo Ride ;; ride2) echo Ride2 ;; ridgeline) echo Ridgeline ;; *) echo "unknown face: $1" >&2; exit 1 ;; esac; }

case "$cmd" in
    run)
        name=$(name_of "$face"); cd "$ROOT/$face"; mkdir -p bin
        "$SDK/bin/monkeyc" -f monkey.jungle -d "$device" -l "$(level_of "$face")" -y "$KEY" -o "bin/$name.prg"
        pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null || { open "$SDK/bin/ConnectIQ.app"; sleep 6; }
        "$SDK/bin/monkeydo" "bin/$name.prg" "$device"
        ;;
    prg)
        name=$(name_of "$face"); cd "$ROOT/$face"; mkdir -p bin/release
        "$SDK/bin/monkeyc" -f monkey.jungle -d "$device" -r -l "$(level_of "$face")" -y "$KEY" -o "bin/release/$name-$device.prg"
        echo "$ROOT/$face/bin/release/$name-$device.prg"
        ;;
    watches)
        faces="$face"; [ "$face" = "all" ] && faces="$ALL"
        for f in $faces; do
            for d in $WATCHES; do "$0" prg "$f" "$d"; done
        done
        ;;
    export)
        faces="$face"; [ "$face" = "all" ] && faces="$ALL"
        mkdir -p "$ROOT/dist"
        for f in $faces; do
            name=$(name_of "$f"); cd "$ROOT/$f"
            "$SDK/bin/monkeyc" -e -f monkey.jungle -r -l "$(level_of "$f")" -y "$KEY" -o "$ROOT/dist/$name.iq"
            echo "$ROOT/dist/$name.iq"
        done
        ;;
    beta)
        faces="$face"; [ "$face" = "all" ] && faces="$ALL"
        mkdir -p "$ROOT/dist/beta"
        python3 "$ROOT/tools/make_manifests.py" --beta
        trap 'python3 "$ROOT/tools/make_manifests.py" >/dev/null' EXIT   # always restore production ids
        for f in $faces; do
            name=$(name_of "$f"); cd "$ROOT/$f"
            "$SDK/bin/monkeyc" -e -f monkey.jungle -r -l "$(level_of "$f")" -y "$KEY" -o "$ROOT/dist/beta/$name-beta.iq"
            echo "$ROOT/dist/beta/$name-beta.iq"
        done
        ;;
    *)
        sed -n '2,15p' "$0"; exit 1 ;;
esac
