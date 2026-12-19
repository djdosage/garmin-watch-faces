import Toybox.Application;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.WatchUi;
import Toybox.Weather;

const J_CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
const J_LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
const J_RIGHT = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

// Touch zones that aren't a Metric
const ZONE_DATE = 100;
const ZONE_WEATHER = 101;

// Everything the faces have in common. Layouts are designed on a 454 px screen;
// sc() scales a 454-based length to the current watch.
// (:engine) lets a face that only borrows Metric and Icons (Ridgeline) leave
// this class out of its build, with its fonts.
(:engine)
class FaceBase extends WatchUi.WatchFace {

    protected var _fHours as WatchUi.FontResource;
    protected var _fMinutes as WatchUi.FontResource;
    protected var _fData as WatchUi.FontResource;
    protected var _fSmall as WatchUi.FontResource;

    protected var _k as Float = 1.0;        // screen width / 454
    protected var _cx as Number = 227;
    protected var _cy as Number = 227;
    protected var _sleeping as Boolean = false;
    protected var _burnIn as Boolean = false;

    // [x0, y0, x1, y1, kind] rectangles a touch-and-hold can hit, rebuilt every draw
    protected var _zones as Array<Array<Number>> = [] as Array<Array<Number>>;

    // ---- settings (see each face's properties.xml for the defaults)
    protected var _slotCount as Number;
    protected var _slots as Array<Number> = [] as Array<Number>;
    protected var _accent as Number = 0x8FB5A3;
    protected var _accentDim as Number = 0x4D665B;
    protected var _hourColor as Number = Palette.TEXT;
    protected var _leadingZero as Boolean = true;
    protected var _showBt as Boolean = true;
    protected var _weatherRange as Boolean = true;
    protected var _aodStyle as Number = 0;
    protected var _topArc as Number = Metric.BATTERY;
    protected var _bottomArc as Number = Metric.STEPS;
    protected var _gaugeL as Number = Metric.BODY_BATT;
    protected var _gaugeR as Number = Metric.STRESS;

    // A layout can turn the weather's low/high off for one draw when space is tight
    protected var _rangeAllowed as Boolean = true;

    // NightMode setting: during sleep hours show only the dim clock
    protected var _nightMode as Boolean = false;

    // Colours that differ between AMOLED and memory-in-pixel screens
    protected var _track as Number = Palette.TRACK;
    protected var _muted as Number = Palette.MUTED;

    function initialize(slotCount as Number) {
        WatchFace.initialize();
        _slotCount = slotCount;
        _fHours = WatchUi.loadResource(Rez.Fonts.Hours) as WatchUi.FontResource;
        _fMinutes = WatchUi.loadResource(Rez.Fonts.Minutes) as WatchUi.FontResource;
        _fData = WatchUi.loadResource(Rez.Fonts.Data) as WatchUi.FontResource;
        _fSmall = WatchUi.loadResource(Rez.Fonts.Small) as WatchUi.FontResource;

        var ds = System.getDeviceSettings();
        if (ds has :requiresBurnInProtection) {
            _burnIn = ds.requiresBurnInProtection;
        }
        if (!_burnIn) {
            _track = Palette.MIP_TRACK;
            _muted = Palette.MIP_MUTED;
        }
        loadSettings();
    }

    function onLayout(dc as Dc) as Void {
        _k = dc.getWidth() / 454.0;
        Icons.screenK = _k;
        _cx = dc.getWidth() / 2;
        _cy = dc.getHeight() / 2;
    }

    function onUpdate(dc as Dc) as Void {
        Metric.frame += 1;
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        _zones = [] as Array<Array<Number>>;
        if ((_sleeping && _burnIn) || (_nightMode && isNight())) {
            drawAlwaysOn(dc);
        } else {
            drawFace(dc);
        }
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    // Each face draws its own layout
    function drawFace(dc as Dc) as Void {
    }

    function drawAlwaysOn(dc as Dc) as Void {
    }

    // ============================================================ settings

    function loadSettings() as Void {
        var a = prop("AccentColor", 0);
        if (a < 0 || a >= Palette.ACCENTS.size()) {
            a = 0;
        }
        _accent = Palette.ACCENTS[a] as Number;
        _accentDim = Palette.ACCENTS_DIM[a] as Number;
        var hc = prop("HourColor", 0);
        _hourColor = hc == 1 ? _accent : (hc == 2 ? Palette.BAR : Palette.TEXT);
        _leadingZero = propBool("LeadingZero", true);
        _showBt = propBool("ShowBluetooth", true);
        _nightMode = propBool("DimAtNight", false);
        _weatherRange = propBool("WeatherRange", true);
        _aodStyle = prop("AodStyle", 0);
        _topArc = prop("TopArc", Metric.BATTERY);
        _bottomArc = prop("BottomArc", Metric.STEPS);
        _gaugeL = prop("GaugeLeft", Metric.BODY_BATT);
        _gaugeR = prop("GaugeRight", Metric.STRESS);
        Metric.calorieGoal = prop("CalorieGoal", 500);
        Metric.restingPerDay = prop("RestingCalories", 0);
        Metric.theme = prop("Theme", 0);
        Metric.accentColor = _accent;
        Metric.batteryDays = propBool("BatteryDays", false);
        var slots = [] as Array<Number>;
        for (var i = 1; i <= _slotCount; i++) {
            slots.add(prop("Slot" + i, Metric.OFF));
        }
        _slots = slots;
    }

    protected function prop(key as String, def as Number) as Number {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Number) {
                return v;
            }
        } catch (e) {
        }
        return def;
    }

    protected function propBool(key as String, def as Boolean) as Boolean {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Boolean) {
                return v;
            }
        } catch (e) {
        }
        return def;
    }

    // ============================================================ helpers

    // Scale a length designed on the 454 px screen to this watch
    protected function sc(v as Numeric) as Number {
        return Math.round(v * _k).toNumber();
    }

    protected function addZone(x0 as Number, y0 as Number, x1 as Number, y1 as Number, kind as Number) as Void {
        _zones.add([x0, y0, x1, y1, kind] as Array<Number>);
    }

    // A face can claim a touch-and-hold at (x, y) for itself (to switch a style,
    // say) by returning true; then no Garmin page opens
    function onHold(x as Number, y as Number) as Boolean {
        return false;
    }

    // Which Garmin page a touch-and-hold at (x, y) should open
    function complicationAt(x as Number, y as Number) as Complications.Type? {
        for (var i = _zones.size() - 1; i >= 0; i--) {
            var z = _zones[i];
            if (x >= z[0] && x <= z[2] && y >= z[1] && y <= z[3]) {
                var kind = z[4];
                if (kind == ZONE_DATE) {
                    return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
                }
                if (kind == ZONE_WEATHER) {
                    return Complications.COMPLICATION_TYPE_CURRENT_WEATHER;
                }
                return Metric.complication(kind);
            }
        }
        return null;
    }

    // ============================================================ building blocks

    // Bold hours right of the centre line, light minutes left of it
    protected function drawTime(dc as Dc, cx as Number, y as Number, info as Gregorian.Info,
                                is24 as Boolean, hourColor as Number, minColor as Number) as Void {
        var h = info.hour;
        if (!is24) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        dc.setColor(hourColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - sc(9), y, _fHours, _leadingZero ? h.format("%02d") : h.toString(), J_RIGHT);
        dc.setColor(minColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + sc(5), y, _fMinutes, info.min.format("%02d"), J_LEFT);
    }

    protected function drawAmPm(dc as Dc, x as Number, y as Number, info as Gregorian.Info, is24 as Boolean) as Void {
        if (!is24) {
            dc.setColor(_muted, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, _fSmall, info.hour < 12 ? "AM" : "PM", J_CENTER);
        }
    }

    protected function drawBluetooth(dc as Dc, x as Number, y as Number, ds as System.DeviceSettings) as Void {
        if (_showBt && ds.phoneConnected) {
            Icons.bluetooth(dc, x, y, _k, Metric.themed(Palette.BLUE));
        }
    }

    protected function dateString(info as Gregorian.Info) as String {
        return (info.day_of_week as String).toUpper() + " " + info.day.toString() + " " + (info.month as String).toUpper();
    }

    protected function drawDate(dc as Dc, x as Number, y as Number, info as Gregorian.Info) as Void {
        var s = dateString(info);
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _fData, s, J_CENTER);
        var hw = dc.getTextWidthInPixels(s, _fData) / 2 + sc(10);
        addZone(x - hw, y - sc(20), x + hw, y + sc(20), ZONE_DATE);
    }

    // Weather icon + temperature (+ today's low/high), starting at x. Returns its width.
    protected function drawWeather(dc as Dc, x as Number, y as Number, ds as System.DeviceSettings,
                                   cc as Weather.CurrentConditions?, measureOnly as Boolean) as Number {
        var temp = "--°";
        var range = "";
        var kind = -1;
        if (cc != null) {
            var t = cc.temperature;
            if (t != null) {
                temp = Metric.temperature(t, ds);
            }
            var lo = cc.lowTemperature;
            var hi = cc.highTemperature;
            if (_weatherRange && _rangeAllowed && lo != null && hi != null) {
                range = Metric.temperature(lo, ds) + "/" + Metric.temperature(hi, ds);
            }
            var c = cc.condition;
            if (c != null) {
                kind = Metric.weatherKind(c);
            }
        }
        var iconW = sc(26);
        var gap = sc(8);
        var tW = dc.getTextWidthInPixels(temp, _fData);
        var rW = range.length() > 0 ? dc.getTextWidthInPixels(range, _fSmall) : 0;
        var total = (kind >= 0 ? iconW + gap : 0) + tW + (rW > 0 ? gap + rW : 0);
        if (measureOnly) {
            return total;
        }
        var cx = x;
        if (kind >= 0) {
            Icons.weather(dc, cx + iconW / 2, y, _k, Metric.themed(Palette.YELLOW), kind);
            cx += iconW + gap;
        }
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y, _fData, temp, J_LEFT);
        cx += tW + gap;
        if (rW > 0) {
            // same baseline as the temperature
            var off = (dc.getFontHeight(_fData) - dc.getFontHeight(_fSmall)) / 2;
            dc.setColor(_muted, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y + off, _fSmall, range, J_LEFT);
        }
        addZone(x - sc(6), y - sc(20), x + total + sc(6), y + sc(20), ZONE_WEATHER);
        return total;
    }

    // A centred row of icon + value items. Metrics set to Off (or with nothing
    // to show) are skipped and the rest re-centre.
    protected function drawRow(dc as Dc, y as Number, metrics as Array<Number>, ds as System.DeviceSettings,
                               cc as Weather.CurrentConditions?) as Void {
        var iconW = sc(20);
        var gap = sc(8);
        var spacing = sc(30);
        var kinds = [] as Array<Number>;
        var texts = [] as Array<String>;
        var widths = [] as Array<Number>;
        var total = 0;
        for (var i = 0; i < metrics.size(); i++) {
            var m = metrics[i];
            if (m == Metric.OFF) {
                continue;
            }
            var t = Metric.text(m, ds, cc);
            if (t == null) {
                continue;
            }
            var w = iconW + gap + dc.getTextWidthInPixels(t, _fData);
            kinds.add(m);
            texts.add(t);
            widths.add(w);
            total += w;
        }
        if (kinds.size() == 0) {
            return;
        }
        // Spread the items out toward the dial's edge (up to a generous gap), or
        // tighten the spacing if long values (e.g. "457km") won't fit inside the arcs
        if (kinds.size() > 1) {
            var room = chordWidth(y, sc(10)) - total;
            var fit = room / (kinds.size() - 1);
            spacing = fit > sc(64) ? sc(64) : (fit < sc(12) ? sc(12) : fit);
        }
        total += spacing * (kinds.size() - 1);
        var x = _cx - total / 2;
        for (var i = 0; i < kinds.size(); i++) {
            Metric.drawIcon(dc, kinds[i], x + iconW / 2, y, _k, _accent);
            dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + iconW + gap, y, _fData, texts[i], J_LEFT);
            addZone(x - spacing / 2, y - sc(22), x + widths[i] + spacing / 2, y + sc(22), kinds[i]);
            x += widths[i] + spacing;
        }
    }

    // Arc gauge on a circle around the centre. Degrees follow Connect IQ:
    // 0 = 3 o'clock, counter-clockwise positive; span < 0 sweeps clockwise.
    protected function drawArc(dc as Dc, cx as Number, cy as Number, r as Number, start as Number, span as Number,
                               frac as Float?, color as Number, pen as Number, track as Number?) as Void {
        var dir = span < 0 ? Graphics.ARC_CLOCKWISE : Graphics.ARC_COUNTER_CLOCKWISE;
        dc.setPenWidth(pen);
        if (track != null) {
            dc.setColor(track, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, r, dir, norm(start), norm(start + span));
            capDot(dc, cx, cy, r, start, pen);
            capDot(dc, cx, cy, r, start + span, pen);
        }
        if (frac != null && frac > 0.0) {
            var f = frac > 1.0 ? 1.0 : frac;
            var sweep = Math.round(span * f).toNumber();
            if (sweep != 0) {
                dc.setColor(color, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(cx, cy, r, dir, norm(start), norm(start + sweep));
                capDot(dc, cx, cy, r, start, pen);
                capDot(dc, cx, cy, r, start + sweep, pen);
            }
        }
        dc.setPenWidth(1);
    }

    private function capDot(dc as Dc, cx as Number, cy as Number, r as Number, deg as Number, pen as Number) as Void {
        var a = Math.toRadians(deg);
        dc.fillCircle(Math.round(cx + r * Math.cos(a)).toNumber(), Math.round(cy - r * Math.sin(a)).toNumber(), pen / 2);
    }

    private function norm(deg as Number) as Number {
        return ((deg % 360) + 360) % 360;
    }

    // Radius of the arcs that hug the screen edge
    protected function edgeR() as Number {
        return _cx - sc(9);
    }

    // Width available for a centred line at height y, inside the edge arcs, minus a margin
    protected function chordWidth(y as Number, margin as Number) as Number {
        var r = edgeR() - sc(7);
        var dy = y - _cy;
        if (dy * dy >= r * r) {
            return 0;
        }
        return (2 * Math.sqrt(r * r - dy * dy)).toNumber() - margin;
    }

    // Colour of a metric shown as an arc: battery warns when low, others use c
    protected function gaugeColor(m as Number, c as Number) as Number {
        return Metric.statusColor(m, Metric.fraction(m), c);
    }

    // Colour a fraction t of the way from a to b
    protected function mix(a as Number, b as Number, t as Float) as Number {
        var out = 0;
        for (var shift = 16; shift >= 0; shift -= 8) {
            var ca = (a >> shift) & 0xFF;
            var cb = (b >> shift) & 0xFF;
            out = out | (Math.round(ca + (cb - ca) * t).toNumber() << shift);
        }
        return out;
    }

    // The hours' colour in dim mode: white hours go the usual dim grey, the
    // accent its dim version, any other colour a darker shade of itself, so
    // coloured hours stay coloured
    protected function aodHour(c as Number) as Number {
        if (c == Palette.TEXT) {
            return Palette.AOD_HOURS;
        }
        return c == _accent ? _accentDim : mix(c, 0x000000, 0.42);
    }

    // Top arc (10 to 2 o'clock) and its value centred under it
    protected function drawTopArc(dc as Dc, textY as Number, ds as System.DeviceSettings) as Void {
        if (_topArc == Metric.OFF) {
            return;
        }
        var color = gaugeColor(_topArc, _accent);
        drawArc(dc, _cx, _cy, edgeR(), 140, -100, Metric.fraction(_topArc), color, sc(6), _track);
        // textY < 0: just the arc, its value shown elsewhere on the face
        var t = textY < 0 ? null : Metric.text(_topArc, ds, null);
        if (t != null) {
            // the value with its icon before it, so the arc says what it measures
            var low = _topArc == Metric.BATTERY && System.getSystemStats().battery <= 30;
            var icon = sc(28);
            var gap = sc(6);
            var x0 = _cx - (icon + gap + dc.getTextWidthInPixels(t, _fData)) / 2;
            Metric.drawIcon(dc, _topArc, x0 + icon / 2, textY, _k, color);
            dc.setColor(low ? color : Palette.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x0 + icon + gap, textY, _fData, t, J_LEFT);
        }
        addZone(_cx - sc(150), 0, _cx + sc(150), textY + sc(22), _topArc);
    }

    // Bottom arc (8 to 4 o'clock), filling left to right
    protected function drawBottomArc(dc as Dc) as Void {
        if (_bottomArc == Metric.OFF) {
            return;
        }
        drawArc(dc, _cx, _cy, edgeR(), 220, 100, Metric.fraction(_bottomArc), gaugeColor(_bottomArc, _accent), sc(6), _track);
        addZone(_cx - sc(170), _cy + sc(195), _cx + sc(170), _cy * 2, _bottomArc);
    }

    // Flat pill bar for a metric
    protected function drawBar(dc as Dc, x as Number, y as Number, w as Number, h as Number, m as Number, color as Number) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var r = h / 2;
        dc.setColor(_track, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, w, h, r);
        var f = Metric.fraction(m);
        if (f != null && f > 0.0) {
            var fw = (w * (f > 1.0 ? 1.0 : f)).toNumber();
            if (fw < h) {
                fw = h;
            }
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, y, fw, h, r);
        }
        addZone(x, y - sc(18), x + w, y + h + sc(18), m);
    }

    // "MON 07 DEC": weekday and month muted, the day bright
    protected function drawMutedDate(dc as Dc, x as Number, y as Number, info as Gregorian.Info,
                                   bright as Number, muted as Number) as Void {
        var a = (info.day_of_week as String).toUpper() + " ";
        var b = info.day.format("%02d");
        var c = " " + (info.month as String).toUpper();
        var wa = dc.getTextWidthInPixels(a, _fSmall);
        var wb = dc.getTextWidthInPixels(b, _fSmall);
        var wc = dc.getTextWidthInPixels(c, _fSmall);
        var x0 = x - (wa + wb + wc) / 2;
        dc.setColor(muted, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0, y, _fSmall, a, J_LEFT);
        dc.drawText(x0 + wa + wb, y, _fSmall, c, J_LEFT);
        dc.setColor(bright, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + wa, y, _fSmall, b, J_LEFT);
        addZone(x0 - sc(6), y - sc(16), x0 + wa + wb + wc + sc(6), y + sc(16), ZONE_DATE);
    }

    // The watch's battery, the same on every face: an outlined cell filled to
    // its level (green, amber at 30 % and below, coral at 15 % and below) with the
    // % (or days left) beside it, and Bluetooth before it when asked for
    private var _fCell as WatchUi.FontResource? = null;

    protected function drawStatusLine(dc as Dc, y as Number, ds as System.DeviceSettings, showBt as Boolean) as Void {
        if (_fCell == null) {
            _fCell = WatchUi.loadResource(Rez.Fonts.Battery) as WatchUi.FontResource;
        }
        var cell = _fCell as WatchUi.FontResource;
        var t = Metric.text(Metric.BATTERY, ds, null) as String;
        var f = System.getSystemStats().battery / 100.0;
        var bt = showBt && ds.phoneConnected;
        var box = dc.getFontHeight(cell);
        var gap = sc(4);
        var btW = bt ? sc(30) : 0;
        var w = btW + box + gap + dc.getTextWidthInPixels(t, _fSmall);
        var x = _cx - w / 2;
        if (bt) {
            Icons.bluetooth(dc, x + sc(10), y, _k * 0.85, Metric.themed(Palette.BLUE));
            x += btW;
        }
        var fill = Metric.themed(f <= 0.15 ? Palette.CORAL : (f <= 0.30 ? Palette.AMBER : Palette.GREEN));
        Icons.batteryLevel(dc, x + box / 2, y, cell, 0xC8CDD2, fill, f);
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        // digits sit low in their line: lift them so they centre on the cell
        dc.drawText(x + box + gap, y - sc(2), _fSmall, t, J_LEFT);
        addZone(_cx - w / 2 - sc(8), y - sc(20), _cx + w / 2 + sc(8), y + sc(20), Metric.BATTERY);
    }

    // True during the sleep hours set in the user's Garmin profile
    protected function isNight() as Boolean {
        var p = UserProfile.getProfile();
        var sleep = p.sleepTime;
        var wake = p.wakeTime;
        if (sleep == null || wake == null) {
            return false;
        }
        var t = System.getClockTime();
        var now = t.hour * 3600 + t.min * 60;
        var s = sleep.value();
        var w = wake.value();
        return s > w ? (now >= s || now < w) : (now >= s && now < w);
    }

    // Always-on view for AMOLED: dim time and date (and thin arcs), drifting a
    // couple of pixels every minute to spread pixel wear.
    protected function drawAlwaysOnAt(dc as Dc, timeY as Number, dateY as Number) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dx = (info.min % 5) - 2;
        var dy = ((info.min / 5) % 5) - 2;
        var cx = _cx + dx;
        var cy = _cy + dy;

        if (_aodStyle == 0) {
            if (_topArc != Metric.OFF) {
                drawArc(dc, cx, cy, edgeR(), 140, -100, Metric.fraction(_topArc), _accentDim, 2, null);
            }
            if (_bottomArc != Metric.OFF) {
                drawArc(dc, cx, cy, edgeR(), 220, 100, Metric.fraction(_bottomArc), _accentDim, 2, null);
            }
        }
        if (_aodStyle <= 1) {
            dc.setColor(Palette.AOD_DATE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, dateY + dy, _fData, dateString(info), J_CENTER);
        }
        var hourDim = aodHour(_hourColor);
        drawTime(dc, cx, timeY + dy, info, ds.is24Hour, hourDim, _accentDim);
    }
}
