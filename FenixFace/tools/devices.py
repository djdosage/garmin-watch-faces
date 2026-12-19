#!/usr/bin/env python3
"""List the Garmin devices the faces support, from the SDK's installed device files.

Supported = round screen (AMOLED or memory-in-pixel), Connect IQ 5.0 or newer,
and able to run watch faces.

    python3 tools/devices.py              # table of devices
    python3 tools/devices.py --ids        # just the product ids
    python3 tools/devices.py --sizes      # just the distinct screen sizes
    python3 tools/devices.py --manifest   # <iq:product> lines for manifest.xml
"""
import argparse
import glob
import json
import os

DEVICES_DIR = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/Devices")

# Round and new enough, but a digital face doesn't suit them:
# the Instinct Crossover's physical hands sit on top of the screen.
EXCLUDE = {"instinctcrossoveramoled"}


def version_tuple(v):
    return tuple(int(p) for p in v.split(".")[:3])


def supported():
    out = []
    for path in sorted(glob.glob(os.path.join(DEVICES_DIR, "*", "compiler.json"))):
        dev_id = os.path.basename(os.path.dirname(path))
        if dev_id in EXCLUDE:
            continue
        with open(path, encoding="utf-8") as f:
            c = json.load(f)
        if c.get("displayType") not in ("amoled", "mip"):
            continue
        if not str(c.get("deviceFamily", "")).startswith("round-"):
            continue
        parts = c.get("partNumbers", [])
        if not parts:
            continue
        ciq = min(version_tuple(p.get("connectIQVersion", "0.0.0")) for p in parts)
        if ciq < (5, 0, 0):
            continue
        if not any(a.get("type") == "watchFace" for a in c.get("appTypes", [])):
            continue
        r = c.get("resolution", {})
        out.append({
            "id": dev_id,
            "name": c.get("displayName", dev_id),
            "display": c["displayType"],
            "size": int(r.get("width", 0)),
        })
    return out


def main():
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--ids", action="store_true")
    g.add_argument("--sizes", action="store_true")
    g.add_argument("--manifest", action="store_true")
    args = ap.parse_args()
    devs = supported()
    if args.ids:
        print(" ".join(d["id"] for d in devs))
    elif args.sizes:
        print(" ".join(str(s) for s in sorted({d["size"] for d in devs})))
    elif args.manifest:
        for d in devs:
            print(f'            <iq:product id="{d["id"]}"/>')
    else:
        for d in devs:
            print(f'{d["id"]:22s} {d["display"]:7s} {d["size"]:4d}  {d["name"]}')
        print(f"\n{len(devs)} devices, sizes: {sorted({d['size'] for d in devs})}")


if __name__ == "__main__":
    main()
