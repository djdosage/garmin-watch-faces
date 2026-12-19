import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Crest: a big one-line time in the middle of the dial between the Bluetooth
// rune (over the notifications bell, when there are any) and AM / PM, with
// four arc gauges round it (two above, two below), yesterday / today /
// tomorrow between the top gauges, the heart rate under the time, the weather
// with today's low / high at the top, and the watch's battery as a filled cell with its % at the bottom. Each gauge names
// itself with its icon, in its own colour.
//
// Layout rules: the outermost things sit EDGE in from the dial's edge, placed
// from the dial's width at their height, and neighbours keep GAP between them.
//
// Slots: 1 top (weather), 2 and 3 the top gauges, 4 the notifications bell
// (left of the time), 5 and 6 the bottom gauges, 7 under the time. A gauge slot's colour setting colours its arc. Positions are offsets
// from the centre on the 454 px design.
class CrestView extends FaceKit {

    private const EDGE = 8;        // gap between the outermost things and the dial's edge
    private const GAP = 12;        // least gap between neighbours

    // The four gauges: their outer edges EDGE in from the dial's
    private const GAUGE_R = 46;    // arc radius
    private const GAUGE_PEN = 6;
    private const GAUGE_X = 125;   // top gauge centres, either side of the centre line
    private const TOP_Y = -115;
    private const GAUGE_X_LOW = 109;
    private const BOTTOM_Y = 130;
    private const ICON_DY = 28;    // a gauge's icon, below its centre, in the arc's opening
    // Arcs open at the bottom: from 205 degrees (Connect IQ: counter-clockwise
    // from 3 o'clock) clockwise through 12 o'clock to -25
    private const ARC_START = 205;
    private const ARC_SPAN = 230;

    private const TIME_Y = -6;     // middle of the time's digits: just above the dial's centre

    private const HR_Y = 104;      // the heart rate (value over icon), under the time

    private const TRACK = 0x1E2226;     // a gauge's near-black track
    private const ARC_FILL = 0x5C636B;  // its fill when the icon is neutral grey
    private const RING_ICON = 0xAEB5BC; // a gauge's icon when its colour has nothing to say
    private const LABEL = 0xB9C0C7;
    private const QUIET = 0xB4BBC2;   // secondary marks: AM / PM, the % sign
    private const SIDE_DAY = 0xC3C9CF;

    // Icons come from the shared icon set (Icons, built from Material Symbols);
    // this face draws them at the largest of its sizes
    private const ICON_K = 1.2;
    private var _fBattery as WatchUi.FontResource;

    // Crest's defaults, as properties.xml ships them. A watch keeps a face's
    // saved settings across updates, and a sideloaded copy has no settings in
    // the phone app to change them, so when these defaults change, DEFAULTS
    // goes up by one and the first start after the update writes them over
    // the saved ones. Only raise it on purpose: it replaces people's choices
    // for these keys.
    private const DEFAULTS = 2;

    function loadSettings() as Void {
        applyDefaults();
        FaceKit.loadSettings();
    }

    private function applyDefaults() as Void {
        var done = null;
        try {
            done = Application.Storage.getValue("defaults");
        } catch (e) {
        }
        if (done instanceof Number && done >= DEFAULTS) {
            return;
        }
        var d = {"AccentColor" => 3, "HourColor" => 1, "LeadingZero" => true,
                 "Slot1" => 17, "Slot2" => 5, "Slot3" => 7, "Slot4" => 4,
                 "Slot5" => 9, "Slot6" => 10, "Slot7" => 1} as Dictionary<String, Number or Boolean>;
        var keys = d.keys();
        for (var i = 0; i < keys.size(); i++) {
            try {
                Application.Properties.setValue(keys[i], d[keys[i]] as Number or Boolean);
            } catch (e) {
            }
        }
        try {
            Application.Storage.setValue("defaults", DEFAULTS);
        } catch (e) {
        }
    }

    function initialize() {
        FaceKit.initialize(7);
        _fBattery = WatchUi.loadResource(Rez.Fonts.Battery) as WatchUi.FontResource;
    }

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var now = Time.now();
        var info = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();
        var hour = info.hour;
        var min = info.min;

        top(dc, 0, Y(-189), ds, cc);
        gauge(dc, 1, -GAUGE_X, TOP_Y, ds, cc);
        gauge(dc, 2, GAUGE_X, TOP_Y, ds, cc);
        days(dc, now, info);

        clock(dc, hour, min, ds);

        gauge(dc, 4, -GAUGE_X_LOW, BOTTOM_Y, ds, cc);
        gauge(dc, 5, GAUGE_X_LOW, BOTTOM_Y, ds, cc);
        centre(dc, 6, ds, cc);
        battery(dc, ds);
    }

    // Always-on and night mode: the dim time (and the day), drifting a little each minute
    function drawAlwaysOn(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dx = sc((info.min % 5) - 2);
        var dy = sc(((info.min / 5) % 5) - 2);
        if (_aodStyle <= 1) {
            var d = (info.day_of_week as String).toUpper() + " " + info.day.toString();
            text(dc, _cx + dx, Y(-130) + dy, _fData, d, J_CENTER, Palette.AOD_DATE);
        }
        // as when awake, the hours keep their colour (dimmed) and the minutes
        // are a dim white, set as one centred line
        var s = timeText(info.hour, info.min, ds);
        var hs = s.substring(0, s.length() - 3) as String;
        var ms = s.substring(s.length() - 3, s.length()) as String;
        var wh = dc.getTextWidthInPixels(hs, _fHours);
        var x0 = _cx + dx - (wh + dc.getTextWidthInPixels(ms, _fHours)) / 2;
        var y = Y(TIME_Y) + dy;
        dc.setColor(_hourColor == Palette.TEXT ? Palette.AOD_HOURS : mix(_hourColor, 0x000000, 0.42), T);
        dc.drawText(x0, y, _fHours, hs, J_LEFT);
        dc.setColor(Palette.AOD_HOURS, T);
        dc.drawText(x0 + wh, y, _fHours, ms, J_LEFT);
    }

    // ------------------------------------------------------------ the time

    private function timeText(hour as Number, min as Number, ds as System.DeviceSettings) as String {
        var h = clockHour(hour, ds);
        return (_leadingZero ? h.format("%02d") : h.toString()) + ":" + min.format("%02d");
    }

    // "06:26" centred. Out at the two edges, level with the middle of the
    // digits, the Bluetooth rune on the left and AM / PM on the right (none on
    // a 24-hour watch).
    private function clock(dc as Dc, hour as Number, min as Number, ds as System.DeviceSettings) as Void {
        // hours in the hours colour (the accent by default), the colon and
        // minutes white, set as one centred line
        var s = timeText(hour, min, ds);
        var hs = s.substring(0, s.length() - 3) as String;
        var ms = s.substring(s.length() - 3, s.length()) as String;
        var y = Y(TIME_Y);
        var wh = dc.getTextWidthInPixels(hs, _fHours);
        var x0 = _cx - (wh + dc.getTextWidthInPixels(ms, _fHours)) / 2;
        dc.setColor(_hourColor, T);
        dc.drawText(x0, y, _fHours, hs, J_LEFT);
        dc.setColor(Palette.TEXT, T);
        dc.drawText(x0 + wh, y, _fHours, ms, J_LEFT);
        var sx = halfWidth(TIME_Y, EDGE) - 12;
        if (!ds.is24Hour) {
            text(dc, X(sx), y, _fSmall, hour < 12 ? "AM" : "PM", J_CENTER, QUIET);
        }
        // left of the time: a bell over the notification count, only while
        // notifications wait
        if (_slots[3] == Metric.NOTIFS && ds.notificationCount > 0) {
            bell(dc, X(-(sx - 2)), y, ds.notificationCount);
        }
    }

    // ------------------------------------------------------------ the days

    // Today in an outlined box between the top gauges (weekday over the day),
    // yesterday and tomorrow quieter either side of it
    private function days(dc as Dc, now as Time.Moment, info as Gregorian.Info) as Void {
        var day = new Time.Duration(86400);
        var prev = Gregorian.info(now.subtract(day) as Time.Moment, Time.FORMAT_MEDIUM);
        var next = Gregorian.info(now.add(day), Time.FORMAT_MEDIUM);
        var bw = sc(54);
        var bh = sc(66);
        var bx = _cx - bw / 2;
        var by = Y(TOP_Y - 36);
        var wy = by + sc(19);
        var dy = by + sc(46);
        dc.setColor(_accent, T);
        dc.setPenWidth(edge() + 1);
        dc.drawRoundedRectangle(bx, by, bw, bh, sc(10));
        dc.setPenWidth(1);
        text(dc, _cx, wy, _fSmall, (info.day_of_week as String).toUpper(), J_CENTER, _accent);
        text(dc, _cx, dy, _fData, info.day.toString(), J_CENTER, Palette.TEXT);
        text(dc, X(-52), wy, _fTiny, (prev.day_of_week as String).toUpper(), J_CENTER, QUIET);
        text(dc, X(-52), dy, _fMinutes, prev.day.toString(), J_CENTER, SIDE_DAY);
        text(dc, X(52), wy, _fTiny, (next.day_of_week as String).toUpper(), J_CENTER, QUIET);
        text(dc, X(52), dy, _fMinutes, next.day.toString(), J_CENTER, SIDE_DAY);
        addZone(X(-66), by, X(66), by + bh, ZONE_DATE);
    }

    // ------------------------------------------------------------ gauges

    // An arc open at the bottom with the value inside and the metric's icon, in
    // the arc's colour, in the opening
    private function gauge(dc as Dc, slot as Number, ox as Number, oy as Number, ds as System.DeviceSettings,
                           cc as Weather.CurrentConditions?) as Void {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return;
        }
        var x = X(ox);
        var y = Y(oy);
        var r = sc(GAUGE_R);
        var pw = sc(GAUGE_PEN);
        if (pw < 3) {
            pw = 3;
        }
        var f = Metric.fraction(m);
        // the icon in the metric's colour (or the slot's own colour, when one
        // is chosen); the bottom arcs match their icons, the top arcs (and any
        // arc whose icon is neutral grey) stay dark grey
        var own = slot < _slotInk.size() ? _slotInk[slot] : -1;
        var c = own >= 0 ? own : ringIconColor(m, f);
        var a = own >= 0 ? own : ((oy == TOP_Y || c == RING_ICON) ? ARC_FILL : c);
        if (ringed(m)) {
            arc(dc, x, y, r, pw, f, a);
        } else if (m == Metric.ACTIVE_CAL || m == Metric.TOTAL_CAL) {
            steps(dc, x, y, r, pw, m, a);
        }

        // the value, a little above the middle; "%" small after Body Battery
        var t = gaugeText(m, ds, cc);
        var pct = m == Metric.BODY_BATT && !t.equals("--");
        var font = dc.getTextWidthInPixels(t, _fData) > sc(68) ? _fMinutes : _fData;
        var vy = y - sc(4);
        if (pct) {
            var w = dc.getTextWidthInPixels(t, font);
            var pw2 = dc.getTextWidthInPixels("%", _fTiny) + sc(2);
            var x0 = x - (w + pw2) / 2;
            text(dc, x0, vy, font, t, J_LEFT, _valueInk);
            text(dc, x0 + w + sc(2), vy + sc(4), _fTiny, "%", J_LEFT, QUIET);
        } else {
            text(dc, x, vy, font, t, J_CENTER, _valueInk);
        }
        Metric.drawIconIn(dc, m, x, y + sc(ICON_DY), _k * ICON_K, c);
        addZone(x - r - sc(6), y - r - sc(6), x + r + sc(6), y + r + sc(6), m);
    }

    // Calories have no goal, so their ring is a count instead: ten steps, one
    // lit for every 100 kcal (every 300 for total calories), brightening as
    // they climb; past the last step they all stay lit
    private function steps(dc as Dc, x as Number, y as Number, r as Number, pw as Number, m as Number, c as Number) as Void {
        var v = m == Metric.ACTIVE_CAL ? Metric.activeCalories() : ActivityMonitor.getInfo().calories;
        var per = m == Metric.ACTIVE_CAL ? 100 : 300;
        var lit = v == null ? 0 : v / per;
        var seg = 18;
        var gap = 5;
        var start = ARC_START - (ARC_SPAN - (10 * seg + 9 * gap)) / 2;
        var lo = _fine ? mix(c, 0x000000, 0.4) : c;
        dc.setPenWidth(pw);
        for (var i = 0; i < 10; i++) {
            var a0 = start - i * (seg + gap);
            if (i < lit) {
                dc.setColor(_fine ? mix(lo, c, i / 9.0) : c, T);
            } else {
                dc.setColor(_fine ? TRACK : _track, T);
            }
            dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, deg(a0).toNumber(), deg(a0 - seg).toNumber());
        }
        dc.setPenWidth(1);
    }

    // Only a value with a real goal or range gets an arc: steps (step goal),
    // Body Battery, stress, battery, floors, intensity minutes, recovery.
    // Active calories have no goal, so they show as value and icon alone.
    private function ringed(m as Number) as Boolean {
        return m == Metric.STEPS || m == Metric.BODY_BATT || m == Metric.STRESS || m == Metric.BATTERY
            || m == Metric.FLOORS || m == Metric.INTENSITY || m == Metric.RECOVERY;
    }

    // Between the bottom gauges: a value and its icon under it, on the same
    // lines as the gauges' values and icons
    private function centre(dc as Dc, slot as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return;
        }
        var t = gaugeText(m, ds, cc);
        var y = Y(HR_Y);
        var font = dc.getTextWidthInPixels(t, _fData) > sc(92) ? _fMinutes : _fData;
        text(dc, _cx, y - sc(4), font, t, J_CENTER, _valueInk);
        Metric.drawIconIn(dc, m, _cx, y + sc(ICON_DY), _k * ICON_K, ink(slot));
        addZone(X(-48), y - sc(26), X(48), y + sc(44), m);
    }

    // What a gauge shows: plain numbers under 10,000 ("7500"), then "10.6k"
    private function gaugeText(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String {
        if (m == Metric.STEPS || m == Metric.ACTIVE_CAL || m == Metric.TOTAL_CAL) {
            var s = Metric.shortText(m, ds, cc);
            if (s == null) {
                return "--";
            }
            // shortText gives "8.4k" from 1,000 up; below 10,000 show every digit
            var n = null as Number?;
            if (m == Metric.STEPS) {
                n = ActivityMonitor.getInfo().steps;
            } else if (m == Metric.ACTIVE_CAL) {
                n = Metric.activeCalories();
            } else {
                n = ActivityMonitor.getInfo().calories;
            }
            if (n != null && n < 10000) {
                return n.toString();
            }
            return s;
        }
        return valueText(m, ds, cc);
    }

    // The track, then the lit part: brightening towards its leading end, round at both ends
    private function arc(dc as Dc, x as Number, y as Number, r as Number, pw as Number, f as Float?, c as Number) as Void {
        dc.setPenWidth(pw);
        dc.setColor(_fine ? TRACK : _track, T);
        dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, ARC_START, ARC_START - ARC_SPAN + 360);
        cap(dc, x, y, r, ARC_START, pw);
        cap(dc, x, y, r, ARC_START - ARC_SPAN, pw);
        var sweep = f == null ? 0 : Math.round(ARC_SPAN * (f > 1.0 ? 1.0 : f)).toNumber();
        if (sweep > 0) {
            // Whole degrees only (the watch rounds fractions, which notches the
            // arc): first the lit part as one unbroken arc, then, on AMOLED, a
            // gradient laid over it in 10-degree steps that each run 1 degree
            // into the next, so no seam shows
            var lo = _fine ? mix(c, 0x000000, 0.35) : c;
            var end = ARC_START - sweep;
            dc.setColor(_fine ? mix(lo, c, 0.5) : c, T);
            dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, ARC_START, deg(end).toNumber());
            if (_fine && sweep > 10) {
                var n = (sweep + 9) / 10;
                for (var i = 0; i < n; i++) {
                    var a0 = ARC_START - 10 * i;
                    var a1 = ARC_START - 10 * (i + 1) - 1;
                    if (a1 < end) {
                        a1 = end;
                    }
                    dc.setColor(mix(lo, c, i.toFloat() / (n - 1)), T);
                    dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, deg(a0).toNumber(), deg(a1).toNumber());
                }
            }
            dc.setColor(lo, T);
            cap(dc, x, y, r, ARC_START, pw);
            dc.setColor(c, T);
            cap(dc, x, y, r, end, pw);
        }
        dc.setPenWidth(1);
    }

    private function cap(dc as Dc, x as Number, y as Number, r as Number, a as Numeric, pw as Number) as Void {
        var t = Math.toRadians(a);
        dc.fillCircle(x + Math.round(r * Math.cos(t)).toNumber(), y - Math.round(r * Math.sin(t)).toNumber(), pw / 2);
    }

    private function deg(a as Numeric) as Float {
        var d = a.toFloat();
        while (d < 0.0) {
            d += 360.0;
        }
        while (d >= 360.0) {
            d -= 360.0;
        }
        return d;
    }

    // A gauge's icon: coloured only when the colour says something. Body
    // Battery by level (green, amber, coral); stress in Garmin's bands (blue
    // at rest, then yellow, orange, coral); steps, floors and intensity grey
    // like their rings until the day's goal is met, then green.
    private function ringIconColor(m as Number, f as Float?) as Number {
        if (m == Metric.BODY_BATT && f != null) {
            return Metric.themed(f > 0.50 ? Palette.GREEN : (f > 0.25 ? Palette.AMBER : Palette.CORAL));
        }
        if (m == Metric.STRESS && f != null) {
            return Metric.themed(f <= 0.25 ? Palette.BLUE : (f <= 0.50 ? Palette.YELLOW
                : (f <= 0.75 ? Palette.ORANGE : Palette.CORAL)));
        }
        if (m == Metric.STEPS || m == Metric.FLOORS || m == Metric.INTENSITY) {
            return (f != null && f >= 1.0) ? Metric.themed(Palette.GREEN) : RING_ICON;
        }
        if (m == Metric.BODY_BATT || m == Metric.STRESS) {
            return RING_ICON;
        }
        return arcColor(99, m, f);
    }

    // A gauge's colour: the slot's own choice, else the metric's colour, which
    // turns amber, then coral, in a worrying range (high stress, low Body Battery)
    private function arcColor(slot as Number, m as Number, f as Float?) as Number {
        var own = slot < _slotInk.size() ? _slotInk[slot] : -1;
        if (own >= 0) {
            return own;
        }
        var base = _accent;
        if (m == Metric.STEPS) {
            base = 0x2EC4B6;
        } else if (m == Metric.ACTIVE_CAL || m == Metric.TOTAL_CAL) {
            base = Palette.ORANGE;
        } else if (m == Metric.STRESS) {
            base = Palette.BLUE;
        } else if (m == Metric.BODY_BATT || m == Metric.BATTERY) {
            base = Palette.GREEN;
        } else if (m == Metric.INTENSITY) {
            base = Palette.YELLOW;
        } else if (m == Metric.FLOORS) {
            base = Palette.VIOLET;
        } else if (m == Metric.HEART) {
            base = HEART_RED;
        }
        base = Metric.themed(base);
        if (f != null) {
            if (m == Metric.STRESS) {
                return f > 0.75 ? Metric.themed(Palette.CORAL) : (f > 0.5 ? Metric.themed(Palette.AMBER) : base);
            }
            if (m == Metric.BATTERY || m == Metric.BODY_BATT) {
                return f <= 0.15 ? Metric.themed(Palette.CORAL) : (f <= 0.30 ? Metric.themed(Palette.AMBER) : base);
            }
        }
        return base;
    }

    // ------------------------------------------------------------ middle and bottom

    // The watch's battery at the bottom: an outlined cell filled to its level
    // (green, amber when low, coral when very low) with the % (or days left)
    // beside it
    private function battery(dc as Dc, ds as System.DeviceSettings) as Void {
        var t = Metric.text(Metric.BATTERY, ds, null) as String;
        var f = System.getSystemStats().battery / 100.0;
        var y = Y(192);
        var box = dc.getFontHeight(_fBattery);
        var gap = sc(4);
        var w = box + gap + dc.getTextWidthInPixels(t, _fMinutes);
        var x = _cx - w / 2;
        Icons.batteryLevel(dc, x + box / 2, y, _fBattery, 0xC8CDD2, arcColor(99, Metric.BATTERY, f), f);
        // digits sit low in their line: lift them so they centre on the cell
        text(dc, x + box + gap, y - sc(2), _fMinutes, t, J_LEFT, _valueInk);
        addZone(x - sc(10), y - sc(18), x + w + sc(10), y + sc(18), Metric.BATTERY);
    }

    // A grey bell over the notification count, centred on (x, y)
    private function bell(dc as Dc, x as Number, y as Number, n as Number) as Void {
        var s = n > 99 ? "99+" : n.toString();
        Icons.glyph(dc, "D", x, y - sc(16), _k * ICON_K, LABEL);
        text(dc, x, y + sc(16), _fSmall, s, J_CENTER, Palette.TEXT);
        addZone(x - sc(24), y - sc(36), x + sc(24), y + sc(36), Metric.NOTIFS);
    }

    // ------------------------------------------------------------ pieces

    // ------------------------------------------------------------ icons

    // The top line: the slot's icon and its value side by side, centred
    private function top(dc as Dc, slot as Number, y as Number, ds as System.DeviceSettings,
                         cc as Weather.CurrentConditions?) as Void {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return;
        }
        var t = valueText(m, ds, cc);
        // the weather also gets today's low / high, smaller and quieter, after the temperature
        var r = m == Metric.WEATHER ? hiLo(ds, cc) : null;
        var box = dc.getFontHeight(Icons.font(_k * ICON_K));
        var gap = sc(6);
        var tw = dc.getTextWidthInPixels(t, _fData);
        var rgap = sc(10);
        var w = box + gap + tw + (r != null ? rgap + dc.getTextWidthInPixels(r, _fSmall) : 0);
        var x = _cx - w / 2;
        Metric.drawIconIn(dc, m, x + box / 2, y, _k * ICON_K, ink(slot));
        text(dc, x + box + gap, y, _fData, t, J_LEFT, _valueInk);
        if (r != null) {
            text(dc, x + box + gap + tw + rgap, y + sc(2), _fSmall, r, J_LEFT, QUIET);
        }
        addZone(x - sc(8), y - sc(20), x + w + sc(8), y + sc(20), m == Metric.WEATHER ? ZONE_WEATHER : m);
    }

    // The small capital name under a value
    private function labelFor(m as Number, cc as Weather.CurrentConditions?) as String {
        if (m == Metric.SUN) {
            return sunIsSet(cc) ? "SUNSET" : "SUNRISE";
        }
        var names = ["", "HEART", "ACT CAL", "CALORIES", "NOTIF", "STEPS", "DISTANCE", "FLOORS", "INT MIN",
                     "BODY BAT", "STRESS", "BATTERY", "SUN", "UV INDEX", "WK RUN", "WK BIKE", "ALTITUDE", "TEMP",
                     "NEXT EVENT", "TRAINING", "RECOVERY"];
        return (m >= 0 && m < names.size()) ? names[m] as String : "";
    }

    // Whether the next sun event (the one Metric shows) is the sunset
    private function sunIsSet(cc as Weather.CurrentConditions?) as Boolean {
        Metric.sunSeconds(cc);
        return Metric.sunIsSet;
    }
}
