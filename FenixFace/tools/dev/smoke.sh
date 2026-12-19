#!/bin/bash
# Runtime smoke test: build each face for one device per screen size, run it in the
# simulator for a few seconds, and report any crash in the simulator output.
#   smoke.sh <project-root> [face ...]      (default: every face)
# Runs on my two watches; DEVICES="fr255s fenix7s ..." to test other screens
# (Ridgeline: DEVICES=fenix8solar51mm, the only watch it targets so far).
ROOT="$1"; shift
FACES="${*:-alpine ridge summit massif meridian crest}"
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
export PATH="/opt/homebrew/opt/openjdk@17/bin:$PATH"
OUT=${SCRATCH:-/tmp/faces-scratch}/smoke
mkdir -p "$OUT"
for face in $FACES; do
  for dev in ${DEVICES:-fenix847mm fenix9pro51mm}; do
    (cd "$ROOT/$face" && "$SDK/bin/monkeyc" -f monkey.jungle -d $dev -l $( [ "$face" = ridgeline ] && echo 1 || echo 3 ) -y "$ROOT/developer_key.der" -o "$OUT/$face-$dev.prg" > "$OUT/$face-$dev.build.log" 2>&1) || { echo "$face $dev: BUILD FAILED"; tail -5 "$OUT/$face-$dev.build.log"; continue; }
    pkill -f MonkeyDoDeux; sleep 1
    "$SDK/bin/monkeydo" "$OUT/$face-$dev.prg" $dev > "$OUT/$face-$dev.run.log" 2>&1 &
    sleep 9
    pkill -f MonkeyDoDeux
    if grep -q -i -E 'error|exception|crash' "$OUT/$face-$dev.run.log"; then
      echo "$face $dev: RUNTIME PROBLEM"; grep -i -E -A3 'error|exception|crash' "$OUT/$face-$dev.run.log" | head -8
    else
      echo "$face $dev: ok ($(wc -c < "$OUT/$face-$dev.run.log") bytes of output)"
    fi
  done
done
