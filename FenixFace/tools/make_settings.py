#!/usr/bin/env python3
"""Generate the Garmin Connect settings for every face from one spec.

Writes, for each face:  <face>/resources/settings/properties.xml + settings.xml
                        <face>/resources/strings/strings.xml
and the shared labels:  shared/resources/strings/settings_strings.xml

    python3 tools/make_settings.py

Metric numbers must match shared/source/Metric.mc and must never be renumbered,
because people's saved settings refer to them.
"""
import os
from xml.sax.saxutils import escape

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

METRICS = [
    (0, "Off"), (1, "Heart rate"), (2, "Active calories"), (3, "Total calories"),
    (4, "Notifications"), (5, "Steps"), (6, "Distance today"), (7, "Floors climbed"),
    (8, "Intensity minutes (week)"), (9, "Body Battery"), (10, "Stress"), (11, "Battery"),
    (12, "Sunrise / sunset"), (13, "UV index"), (14, "Run distance (week)"),
    (15, "Bike distance (week)"), (16, "Altitude"), (17, "Weather"), (18, "Next calendar event"),
    (19, "Training status"), (20, "Recovery time"),
]
# Metrics that have a 0-100% value, so they can drive an arc or bar
GAUGE_METRICS = [0, 11, 5, 9, 10, 7, 8]
RING_SAME = 100   # a sub-dial ring that follows its own field

ACCENTS = ["Sage", "Glacier", "Ember", "Lime", "Coral", "Gold", "Violet", "White"]
HOUR_COLORS = ["White", "Same as accent", "Light gray"]
AOD_STYLES = ["Time, date and arcs", "Time and date", "Time only"]
BANDS = ["Steps, last 7 days", "Calories, last 7 days", "Active minutes, last 7 days",
         "Distance, last 7 days", "Floors, last 7 days", "Heart rate, last 4 hours",
         "Body Battery, last 24 hours", "Stress, last 4 hours", "Off"]
THEMES = ["Colourful", "Accent colour only", "Monochrome"]

SHARED_STRINGS = {
    "AccentColorTitle": "Accent colour",
    "HourColorTitle": "Hours colour",
    "LeadingZeroTitle": "Leading zero on hours",
    "ShowBluetoothTitle": "Bluetooth icon when phone is connected",
    "WeatherRangeTitle": "Show today's low / high",
    "AodStyleTitle": "Always-on display (AMOLED)",
    "TopArcTitle": "Top arc",
    "BottomArcTitle": "Bottom arc",
    "BandTitle": "History band",
    "ThemeTitle": "Data colours",
    "ClockColorTitle": "Clock colour",
    "BatteryDaysTitle": "Battery as days left (instead of %)",
    "CalorieGoalTitle": "Daily active-calorie goal",
    "RestingCaloriesTitle": "Resting calories per day, from Garmin Connect (0 = estimate)",
    "NightModeTitle": "Night mode: only a dim clock during your sleep hours",
}

FACES = {
    "alpine": {
        "name": "Alpine",
        "accent": 0,
        "arcs": True,
        "gauges": True,
        "band": False,
        "gauge_titles": ("Left bar", "Right bar"),
        # steps round the top, the battery round the bottom with its cell and % inside
        "defaults": {"TopArc": 5, "BottomArc": 11},
        "slots": [
            ("Row: left", 1), ("Row: middle", 5), ("Row: right", 4),
        ],
    },
    "ridge": {
        "name": "Ridge",
        "accent": 1,
        "arcs": False,
        "gauges": False,
        "band": True,
        "slots": [
            ("Bottom ring: left", 9), ("Bottom ring: middle", 2), ("Bottom ring: right", 10),
            ("Top line: left", 17), ("Top line: middle", 1), ("Top line: right", 4),
        ],
    },
    "summit": {
        "name": "Summit",
        "accent": 3,
        "arcs": False,
        "gauges": True,
        "band": False,
        "night": True,
        "gauge_titles": ("Left bar", "Right bar"),
        "gauge_defaults": (9, 10),
        # One colour by default: icons and hours follow the accent
        "defaults": {"Theme": 1, "HourColor": 1},
        "slots": [
            ("Left side: top", 5), ("Left side: middle", 1), ("Left side: bottom", 2),
            ("Right side: top", 17), ("Right side: middle", 4), ("Right side: bottom", 12),
            ("Bottom", 11),
        ],
        # Settings only this face has: (key, title, default, list labels or None for a switch)
        "extras": [
            ("TimeStyle", "Time style", 0, ["Outlined hours, solid minutes", "Both solid", "Both outlined",
                                            "Solid hours, outlined minutes"]),
            ("ValueColor", "Values colour", 0, ["Light tint of the accent", "White", "Same as accent"]),
            ("ShowSpokes", "Dividing lines", True, None),
        ],
    },
    # The round-dial faces. "element_colors" gives every slot's icon and each gauge
    # its own colour choice ("Automatic" follows the Data colours setting);
    # "slot_colors" sets a slot's default colour.
    "massif": {
        "name": "Massif",
        "accent": 3,
        "arcs": False,
        "gauges": False,
        "band": False,
        "night": True,
        "bluetooth": True,
        "defaults": {"Theme": 1, "HourColor": 0},
        "element_colors": True,
        "slot_colors": {1: 6},      # the weather's sun in Gold (the headline)
        "slots": [
            ("Headline above the time", 17), ("First row: named value", 5), ("First row: icon value", 9),
            ("First row: end value", 10), ("Second row: named value", 2), ("Second row: icon value", 1),
        ],
        "extras": [
            ("ValueColor", "Values colour", 1, ["Light tint of the accent", "White", "Same as accent"]),
        ],
    },
    "meridian": {
        "name": "Meridian",
        "accent": 3,
        "arcs": False,
        "gauges": True,
        "band": False,
        "night": True,
        "digital": False,           # hands: no leading zero to choose
        "bluetooth": False,
        "hour_color_title": "Hands colour",
        "gauge_titles": ("Ring gauge: top-left quarter", "Ring gauge: bottom-right quarter"),
        # Body Battery top-left (the watch battery now sits at the bottom), stress bottom-right
        "gauge_defaults": (9, 10),
        "defaults": {"Theme": 1, "HourColor": 0},
        "element_colors": True,
        "slot_colors": {3: 6},
        "slots": [
            ("Left sub-dial", 5), ("Right sub-dial", 2), ("Bottom sub-dial", 17), ("Lower left", 4),
            ("Above the date", 1),
        ],
        # the progress ring round a sub-dial can follow another metric than the field inside it
        "sub_rings": [("Ring1", "Left sub-dial: ring shows"), ("Ring2", "Right sub-dial: ring shows")],
        "extras": [
            ("ShowSeconds", "Second hand while the watch is awake", True, None),
            ("ValueColor", "Values colour", 1, ["Light tint of the accent", "White", "Same as accent"]),
        ],
    },
    # Crest: four arc gauges round a big time, a week-day strip, a heart-rate
    # chart. A gauge slot's colour is its arc's colour.
    "crest": {
        "name": "Crest",
        "accent": 3,
        "arcs": False,
        "gauges": False,
        "band": False,
        "night": True,
        "bluetooth": False,
        "defaults": {"Theme": 0, "HourColor": 1},
        "element_colors": True,
        "slots": [
            ("Top", 17), ("Gauge: top left", 5), ("Gauge: top right", 7),
            ("Notifications bell (left of the time)", 4),
            ("Gauge: bottom left", 9), ("Gauge: bottom right", 10),
            ("Under the time", 1),
        ],
    },
    # Titan: two bays round a big time, a ticked gauge round the outside of each
    # corner slot (filled by that slot's value), a ticked ring at the bottom.
    # Icons are steel grey unless a slot is given its own colour.
    "titan": {
        "name": "Titan",
        "accent": 7,
        "arcs": False,
        "gauges": False,
        "band": False,
        "night": True,
        "bluetooth": False,
        "own_hours": True,
        "element_colors": True,
        "slots": [
            ("Top left (with gauge)", 5), ("Top middle", 17), ("Top right (with gauge)", 7),
            ("Bottom left (with gauge)", 9), ("Bottom ring", 1), ("Bottom right (with gauge)", 10),
        ],
        "extras": [
            ("HourStyle", "Hours", 0, ["Silver", "White", "Same as accent"]),
            # the weather ring's rain and snow: hours less likely than this stay dark
            ("RainCutoff", "Weather ring: show rain or snow from", 1, ["20% chance", "30% chance", "50% chance"]),
        ],
    },
}

DEFAULTS = {"HourColor": 0, "LeadingZero": True, "ShowBluetooth": True, "WeatherRange": True,
            "AodStyle": 0, "TopArc": 11, "BottomArc": 5, "GaugeLeft": 9, "GaugeRight": 10}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def list_setting(key, title_id, entries):
    lines = [f'    <setting propertyKey="@Properties.{key}" title="@Strings.{title_id}">',
             '        <settingConfig type="list">']
    for value, label_id in entries:
        lines.append(f'            <listEntry value="{value}">@Strings.{label_id}</listEntry>')
    lines += ['        </settingConfig>', '    </setting>']
    return "\n".join(lines)


def bool_setting(key, title_id):
    return (f'    <setting propertyKey="@Properties.{key}" title="@Strings.{title_id}">\n'
            f'        <settingConfig type="boolean" />\n'
            f'    </setting>')


def main():
    # Shared labels
    s = ["<strings>"]
    for k, v in SHARED_STRINGS.items():
        s.append(f'    <string id="{k}">{escape(v)}</string>')
    for i, n in enumerate(ACCENTS):
        s.append(f'    <string id="Accent{i}">{escape(n)}</string>')
    for i, n in enumerate(HOUR_COLORS):
        s.append(f'    <string id="HourColor{i}">{escape(n)}</string>')
    for i, n in enumerate(AOD_STYLES):
        s.append(f'    <string id="AodStyle{i}">{escape(n)}</string>')
    for i, n in enumerate(BANDS):
        s.append(f'    <string id="Band{i}">{escape(n)}</string>')
    for i, n in enumerate(THEMES):
        s.append(f'    <string id="Theme{i}">{escape(n)}</string>')
    s.append('    <string id="ClockColor0">White</string>')
    for i, n in enumerate(ACCENTS, start=1):
        s.append(f'    <string id="ClockColor{i}">{escape(n)}</string>')
    for v, n in METRICS:
        s.append(f'    <string id="Metric{v}">{escape(n)}</string>')
    s.append("</strings>\n")
    write(os.path.join(ROOT, "shared/resources/strings/settings_strings.xml"), "\n".join(s))

    metric_entries = [(v, f"Metric{v}") for v, _ in METRICS]
    gauge_entries = [(v, f"Metric{v}") for v in GAUGE_METRICS]

    for face, spec in FACES.items():
        base = os.path.join(ROOT, face, "resources")

        # Face strings: app name + slot / gauge titles
        fs = ["<strings>", f'    <string id="AppName">{escape(spec["name"])}</string>']
        if spec["gauges"]:
            fs += [f'    <string id="GaugeLeftTitle">{escape(spec["gauge_titles"][0])}</string>',
                   f'    <string id="GaugeRightTitle">{escape(spec["gauge_titles"][1])}</string>']
        if "hour_color_title" in spec:
            fs.append(f'    <string id="OwnHourColorTitle">{escape(spec["hour_color_title"])}</string>')
        for i, (title, _) in enumerate(spec["slots"], start=1):
            fs.append(f'    <string id="Slot{i}Title">{escape(title)}</string>')
        for key, title, _, labels in spec.get("extras", []):
            fs.append(f'    <string id="{key}Title">{escape(title)}</string>')
            for i, label in enumerate(labels or []):
                fs.append(f'    <string id="{key}{i}">{escape(label)}</string>')
        for key, title in spec.get("sub_rings", []):
            fs.append(f'    <string id="{key}Title">{escape(title)}</string>')
        if spec.get("sub_rings"):
            fs.append('    <string id="RingSame">Same as the field inside</string>')
        if spec.get("element_colors"):
            for i, (title, _) in enumerate(spec["slots"], start=1):
                fs.append(f'    <string id="Slot{i}ColorTitle">{escape(title)}: icon colour</string>')
            if spec["gauges"]:
                fs += [f'    <string id="GaugeLeftColorTitle">{escape(spec["gauge_titles"][0])}: colour</string>',
                       f'    <string id="GaugeRightColorTitle">{escape(spec["gauge_titles"][1])}: colour</string>']
            fs.append('    <string id="ElementColor0">Automatic (follows Data colours)</string>')
            for i, n in enumerate(ACCENTS, start=1):
                fs.append(f'    <string id="ElementColor{i}">{escape(n)}</string>')
        fs.append("</strings>\n")
        write(os.path.join(base, "strings/strings.xml"), "\n".join(fs))

        # Defaults
        p = ["<properties>", f'    <property id="AccentColor" type="number">{spec["accent"]}</property>']
        for k, v in DEFAULTS.items():
            if not spec["arcs"] and k in ("TopArc", "BottomArc", "WeatherRange"):
                continue
            if not spec["gauges"] and k in ("GaugeLeft", "GaugeRight"):
                continue
            if k == "LeadingZero" and not spec.get("digital", True):
                continue
            if k == "ShowBluetooth" and not spec.get("bluetooth", True):
                continue
            if k in ("GaugeLeft", "GaugeRight") and "gauge_defaults" in spec:
                v = spec["gauge_defaults"][0 if k == "GaugeLeft" else 1]
            if not spec["arcs"] and k == "AodStyle":
                v = 1
            v = spec.get("defaults", {}).get(k, v)
            if isinstance(v, bool):
                p.append(f'    <property id="{k}" type="boolean">{"true" if v else "false"}</property>')
            else:
                p.append(f'    <property id="{k}" type="number">{v}</property>')
        for i, (_, default) in enumerate(spec["slots"], start=1):
            p.append(f'    <property id="Slot{i}" type="number">{default}</property>')
        if spec.get("element_colors"):
            for i in range(1, len(spec["slots"]) + 1):
                p.append(f'    <property id="Slot{i}Color" type="number">{spec.get("slot_colors", {}).get(i, 0)}</property>')
            if spec["gauges"]:
                p.append('    <property id="GaugeLeftColor" type="number">0</property>')
                p.append('    <property id="GaugeRightColor" type="number">0</property>')
        for key, _ in spec.get("sub_rings", []):
            p.append(f'    <property id="{key}" type="number">{RING_SAME}</property>')
        p.append('    <property id="CalorieGoal" type="number">500</property>')
        p.append('    <property id="RestingCalories" type="number">0</property>')
        p.append(f'    <property id="Theme" type="number">{spec.get("defaults", {}).get("Theme", 0)}</property>')
        for key, _, default, labels in spec.get("extras", []):
            if labels is None:
                p.append(f'    <property id="{key}" type="boolean">{"true" if default else "false"}</property>')
            else:
                p.append(f'    <property id="{key}" type="number">{default}</property>')
        p.append('    <property id="BatteryDays" type="boolean">false</property>')
        if spec["band"]:
            p.append('    <property id="ClockColor" type="number">0</property>')
        if spec["band"]:
            p.append('    <property id="Band" type="number">0</property>')
        if spec.get("night"):
            p.append('    <property id="DimAtNight" type="boolean">false</property>')
        p.append("</properties>\n")
        write(os.path.join(base, "settings/properties.xml"), "\n".join(p))

        # Settings screen, in the order people will look for things
        st = ["<settings>",
              list_setting("AccentColor", "AccentColorTitle", [(i, f"Accent{i}") for i in range(len(ACCENTS))]),
              list_setting("Theme", "ThemeTitle", [(i, f"Theme{i}") for i in range(len(THEMES))])]
        if spec["band"]:
            st.append(list_setting("ClockColor", "ClockColorTitle", [(i, f"ClockColor{i}") for i in range(len(ACCENTS) + 1)]))
        elif spec.get("own_hours"):
            pass   # the face has its own hours setting (in extras)
        else:
            st.append(list_setting("HourColor", "OwnHourColorTitle" if "hour_color_title" in spec else "HourColorTitle",
                                   [(i, f"HourColor{i}") for i in range(len(HOUR_COLORS))]))
        if spec.get("digital", True):
            st.append(bool_setting("LeadingZero", "LeadingZeroTitle"))
        for key, _, _, labels in spec.get("extras", []):
            if labels is None:
                st.append(bool_setting(key, f"{key}Title"))
            else:
                st.append(list_setting(key, f"{key}Title", [(i, f"{key}{i}") for i in range(len(labels))]))
        color_entries = [(i, f"ElementColor{i}") for i in range(len(ACCENTS) + 1)]
        for i in range(1, len(spec["slots"]) + 1):
            st.append(list_setting(f"Slot{i}", f"Slot{i}Title", metric_entries))
            if spec.get("element_colors"):
                st.append(list_setting(f"Slot{i}Color", f"Slot{i}ColorTitle", color_entries))
        for key, _ in spec.get("sub_rings", []):
            st.append(list_setting(key, f"{key}Title", [(RING_SAME, "RingSame")] + gauge_entries))
        if spec["arcs"]:
            st += [list_setting("TopArc", "TopArcTitle", gauge_entries),
                   list_setting("BottomArc", "BottomArcTitle", gauge_entries)]
        if spec["gauges"]:
            st += [list_setting("GaugeLeft", "GaugeLeftTitle", gauge_entries),
                   list_setting("GaugeRight", "GaugeRightTitle", gauge_entries)]
            if spec.get("element_colors"):
                st += [list_setting("GaugeLeftColor", "GaugeLeftColorTitle", color_entries),
                       list_setting("GaugeRightColor", "GaugeRightColorTitle", color_entries)]
        if spec["band"]:
            st.append(list_setting("Band", "BandTitle", [(i, f"Band{i}") for i in range(len(BANDS))]))
        st.append('    <setting propertyKey="@Properties.RestingCalories" title="@Strings.RestingCaloriesTitle">\n'
                  '        <settingConfig type="numeric" min="0" max="6000" />\n'
                  '    </setting>')
        st.append('    <setting propertyKey="@Properties.CalorieGoal" title="@Strings.CalorieGoalTitle">\n'
                  '        <settingConfig type="numeric" min="50" max="5000" />\n'
                  '    </setting>')
        if spec["arcs"]:
            st.append(bool_setting("WeatherRange", "WeatherRangeTitle"))
        st.append(bool_setting("BatteryDays", "BatteryDaysTitle"))
        if spec.get("night"):
            st.append(bool_setting("DimAtNight", "NightModeTitle"))
        if spec.get("bluetooth", True):
            st.append(bool_setting("ShowBluetooth", "ShowBluetoothTitle"))
        # Faces without arcs don't offer "Time, date and arcs" (style 0)
        aod = range(len(AOD_STYLES)) if spec["arcs"] else range(1, len(AOD_STYLES))
        st += [list_setting("AodStyle", "AodStyleTitle", [(i, f"AodStyle{i}") for i in aod]),
               "</settings>\n"]
        write(os.path.join(base, "settings/settings.xml"), "\n".join(st))
        print(f"{face}: {len(spec['slots'])} slots")


if __name__ == "__main__":
    main()
