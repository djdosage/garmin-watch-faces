#!/bin/bash
# ride_demo.sh: build the Ride data field with the fixed sample ride (for screenshots)
# and load it in the simulator. Arguments: out (default), in (indoors) or wk (indoors, in a workout); then ride (default) or ride2. Data Fields > Layout / Background Color pick the slot and mode;
# File > Save Screen Capture saves the 420 x 600 screen.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
export PATH="/opt/homebrew/opt/openjdk@17/bin:$PATH"
P="${2:-ride}"
cd "$ROOT/$P" && mkdir -p bin
case "${1:-out}" in in) J=demo_in.jungle ;; wk) J=demo_wk.jungle ;; *) J=demo.jungle ;; esac
"$SDK/bin/monkeyc" -f "monkey.jungle;$J" -d edge850 -l 3 -y "$ROOT/developer_key.der" -o bin/RideDemo.prg || exit 1
pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null || { open "$SDK/bin/ConnectIQ.app"; sleep 6; }
pkill -f MonkeyDoDeux; sleep 1
"$SDK/bin/monkeydo" bin/RideDemo.prg edge850 &
