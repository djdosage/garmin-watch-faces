import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Summit: built for reading at a glance. A very large stacked time (hours over
// minutes, either line outlined or solid) sits in the middle of a dial that
// eight thin lines divide into sectors. The date fills the top sector, a data
// field fills each of the three sectors on either side and the bottom one, and
// a short curved bar hugs each side of the time. One colour runs through all
// of it.
//
// The look is built from three independent style choices (time, rim, bars), so
// variations are just different combinations of them.
//
// Slots: 1-3 left side (top to bottom), 4-6 right side, 7 the bottom sector.
// All positions below are offsets from the centre on the 454 px design.
class SummitView extends FaceBase {

    private const T = Graphics.COLOR_TRANSPARENT;

    private const TIME_DY = 49;        // hours sit this far above the centre, minutes below
    private const SPOKE_R0 = 136;      // dividing lines start here and run to the rim
    private const RIM_R = 222;
    private const TILE_R0 = 124;       // shaded sectors start here and run off the screen
    private const TILE_GAP = 6;        // and leave this much black between neighbours
    private const BAR_R = 92;          // side bars: radius, thickness, segments,
    private const BAR_W = 9;
    private const BAR_N = 8;
    private const BAR_STEP = 8;        // degrees per segment (6 lit + 2 gap)

    // TimeStyle: 0 outlined hours + solid minutes, 1 both solid, 2 both outlined,
    // 3 solid hours + outlined minutes, 4 light hours + solid minutes, 5 hands
    private var _timeStyle as Number = 0;
    // RimStyle (how the sectors are divided; ShowSpokes off divides nothing):
    // 0 faint lines, 1 hairlines starting from a dot, 2 shaded sectors with gaps.
    // Nothing marks the rim itself: the watch's bezel already carries the minute marks.
    private var _rimStyle as Number = 0;
    private var _tileInk as Number = Palette.TRACK;
    // BarStyle: 0 segments beside the time, 1 thin smooth arc beside the time,
    // 2 arc on the rim of the side sectors, 3 dots beside the time
    private var _barStyle as Number = 0;
    private var _spokes as Boolean = true;
    private var _valueInk as Number = Palette.TEXT;
    private var _spokeInk as Number = Palette.TRACK;
    private var _fThin as WatchUi.FontResource?;

    function initialize() {
        FaceBase.initialize(7);
    }

    function loadSettings() as Void {
        FaceBase.loadSettings();
        _timeStyle = prop("TimeStyle", 0);
        _rimStyle = prop("RimStyle", 0);
        _barStyle = prop("BarStyle", 0);
        _spokes = propBool("ShowSpokes", true);
        var vc = prop("ValueColor", 0);
        _valueInk = vc == 1 ? Palette.TEXT : (vc == 2 ? _accent : mix(_accent, 0xFFFFFF, 0.6));
        _spokeInk = mix(_accent, 0x000000, 0.55);
        _tileInk = mix(_accent, 0x000000, 0.86);
        // the light digits are only loaded when the time style uses them
        _fThin = _timeStyle == 4 ? WatchUi.loadResource(Rez.Fonts.Thin) as WatchUi.FontResource : null;
    }

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();
        var hour = info.hour;
        var min = info.min;
        var hands = _timeStyle == 5;
        var tiles = _spokes && _rimStyle == 2;

        if (_spokes) {
            drawRim(dc);
        }
        drawDate(dc, _cx, 0, -186, info, _valueInk, _accent);
        if (!hands) {
            drawStackedTime(dc, _cx, 0, hour, min, ds, _hourColor, _accent, _timeStyle);
        }
        drawGauge(dc, true, _gaugeL);
        drawGauge(dc, false, _gaugeR);

        // Fields: value x, value y, icon x, icon y, widest value that fits. Every
        // icon is centred on its value, the gap between the two is the same in
        // every sector (digits sit 2.5 below a line's middle, hence the uneven
        // numbers), and all eight stacks sit on one ring around the time.
        Icons.bg = tiles ? _tileInk : Graphics.COLOR_BLACK;
        drawField(dc, -112, -132, -112, -90, 92, _slots[0], ds, cc);
        drawField(dc, -164, -22, -164, 20, 90, _slots[1], ds, cc);
        drawField(dc, -112, 127, -112, 90, 92, _slots[2], ds, cc);
        drawField(dc, 112, -132, 112, -90, 92, _slots[3], ds, cc);
        drawField(dc, 164, -22, 164, 20, 90, _slots[4], ds, cc);
        drawField(dc, 112, 127, 112, 90, 92, _slots[5], ds, cc);
        drawField(dc, 0, 183, 0, 146, 96, _slots[6], ds, cc);
        drawPhoneWarning(dc, ds, 146);
        Icons.bg = Graphics.COLOR_BLACK;

        if (hands) {
            drawHands(dc, hour, min, _hourColor, _accent);
        }
    }

    // Always-on and night mode: the date and an outlined time (or the hands), dim,
    // drifting a little each minute. Outlines light far fewer pixels than solid digits.
    function drawAlwaysOn(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var hands = _timeStyle == 5;
        var dx = (info.min % 5) - 2;
        var dy = ((info.min / 5) % 5) - 2;
        if (_aodStyle <= 1) {
            drawDate(dc, _cx + dx, dy, -186, info, Palette.AOD_HOURS, Palette.AOD_DATE);
        }
        var hours = aodHour(_hourColor);
        if (hands) {
            drawHands(dc, info.hour, info.min, hours, _accentDim);
        } else {
            drawStackedTime(dc, _cx + dx, dy, info.hour, info.min, ds, hours, _accentDim, 2);
        }
    }

    // ------------------------------------------------------------ rim

    // What divides the dial into its eight sectors: lines 45 degrees apart, or
    // the sectors themselves shaded with black gaps where the lines would be
    private function drawRim(dc as Dc) as Void {
        if (_rimStyle == 2) {
            dc.setColor(_tileInk, T);
            for (var i = 0; i < 8; i++) {
                tile(dc, 45.0 * i);
            }
            return;
        }
        var pw = sc(2);
        for (var i = 0; i < 8; i++) {
            var deg = 22.5 + 45 * i;
            dc.setColor(_spokeInk, T);
            if (_rimStyle == 1) {
                dc.setPenWidth(1);
                radial(dc, deg, SPOKE_R0 + 6, RIM_R);
                var a = Math.toRadians(deg);
                var r = _k * SPOKE_R0;
                var dot = sc(3);
                dc.setColor(_accent, T);
                dc.fillCircle(_cx + Math.round(r * Math.sin(a)).toNumber(), _cy - Math.round(r * Math.cos(a)).toNumber(),
                              dot < 2 ? 2 : dot);
            } else {
                dc.setPenWidth(pw < 1 ? 1 : pw);
                radial(dc, deg, SPOKE_R0, RIM_R);
            }
        }
        dc.setPenWidth(1);
    }

    // One shaded sector centred on deg (clockwise from 12 o'clock): a slice of
    // ring from TILE_R0 to the edge of the screen, its sides parallel to the
    // dividing lines and TILE_GAP / 2 away from them
    private function tile(dc as Dc, deg as Float) as Void {
        var r0 = _k * TILE_R0;
        var r1 = _cx.toFloat();
        var g = _k * TILE_GAP / 2.0;
        var mid = Math.toRadians(deg);
        var h0 = Math.toRadians(22.5) - Math.asin(g / r0);
        var h1 = Math.toRadians(22.5) - Math.asin(g / r1);
        var pts = [] as Array<Graphics.Point2D>;
        for (var i = 0; i <= 4; i++) {
            var a = mid - h0 + 2 * h0 * i / 4;
            pts.add([_cx + Math.round(r0 * Math.sin(a)).toNumber(), _cy - Math.round(r0 * Math.cos(a)).toNumber()]);
        }
        for (var i = 0; i <= 8; i++) {
            var a = mid + h1 - 2 * h1 * i / 8;
            pts.add([_cx + Math.round(r1 * Math.sin(a)).toNumber(), _cy - Math.round(r1 * Math.cos(a)).toNumber()]);
        }
        dc.fillPolygon(pts);
    }

    // A line along the direction deg (clockwise from 12 o'clock) between two radii
    private function radial(dc as Dc, deg as Numeric, r0 as Number, r1 as Number) as Void {
        var a = Math.toRadians(deg);
        var s = Math.sin(a);
        var c = Math.cos(a);
        dc.drawLine(_cx + Math.round(_k * r0 * s).toNumber(), _cy - Math.round(_k * r0 * c).toNumber(),
                    _cx + Math.round(_k * r1 * s).toNumber(), _cy - Math.round(_k * r1 * c).toNumber());
    }

    // ------------------------------------------------------------ date and time

    // "07 DEC" over "MON" in the top sector; y is where the first line sits
    private function drawDate(dc as Dc, cx as Number, dy as Number, y as Number, info as Gregorian.Info,
                              dayColor as Number, weekdayColor as Number) as Void {
        var day = info.day.format("%02d") + " " + (info.month as String).toUpper();
        dc.setColor(dayColor, T);
        dc.drawText(cx, _cy + sc(y) + dy, _fData, day, J_CENTER);
        dc.setColor(weekdayColor, T);
        dc.drawText(cx, _cy + sc(y + 36) + dy, _fData, (info.day_of_week as String).toUpper(), J_CENTER);
        addZone(cx - sc(64), _cy + sc(y - 20), cx + sc(64), _cy + sc(y + 54), ZONE_DATE);
    }

    private function drawStackedTime(dc as Dc, cx as Number, dy as Number, hour as Number, min as Number,
                                     ds as System.DeviceSettings, hourColor as Number, minColor as Number,
                                     style as Number) as Void {
        var h = hour;
        if (!ds.is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        // _fHours holds the outlined digits, _fMinutes the solid ones
        var hourFont = (style == 0 || style == 2) ? _fHours : _fMinutes;
        var minFont = (style == 2 || style == 3) ? _fHours : _fMinutes;
        var thin = _fThin;
        if (style == 4 && thin != null) {
            hourFont = thin;
        }
        dc.setColor(hourColor, T);
        dc.drawText(cx, _cy - sc(TIME_DY) + dy, hourFont, _leadingZero ? h.format("%02d") : h.toString(), J_CENTER);
        dc.setColor(minColor, T);
        dc.drawText(cx, _cy + sc(TIME_DY) + dy, minFont, min.format("%02d"), J_CENTER);
    }

    // Hour and minute hands: the hour hand hollow (as the outlined hours are),
    // the minute hand solid. Each sits on a black edge so it stays clear of
    // whatever it passes over.
    private function drawHands(dc as Dc, hour as Number, min as Number, hourColor as Number, minColor as Number) as Void {
        var ha = Math.toRadians(((hour % 12) + min / 60.0) * 30.0);
        var ma = Math.toRadians(min * 6.0);
        // the hour hand starts at the hub (no tail) so the minute hand never slices one off
        hand(dc, ha, 0, 100, 9.0, 22, 3.0, Graphics.COLOR_BLACK);
        hand(dc, ha, 0, 100, 9.0, 22, 0.0, hourColor);
        hand(dc, ha, 0, 100, 9.0, 22, -4.0, Graphics.COLOR_BLACK);
        hand(dc, ma, 18, 158, 4.5, 18, 3.0, Graphics.COLOR_BLACK);
        hand(dc, ma, 18, 158, 4.5, 18, 0.0, minColor);
        dc.setColor(Graphics.COLOR_BLACK, T);
        dc.fillCircle(_cx, _cy, sc(13));
        dc.setColor(minColor, T);
        dc.fillCircle(_cx, _cy, sc(10));
        dc.setColor(Graphics.COLOR_BLACK, T);
        dc.fillCircle(_cx, _cy, sc(4));
    }

    // A baton with a pointed tip, turned to angle a (radians, clockwise from 12).
    // grow widens the outline all round; negative shrinks it.
    private function hand(dc as Dc, a as Decimal, tail as Number, len as Number, halfW as Float, tipLen as Number,
                          grow as Float, color as Number) as Void {
        var s = Math.sin(a);
        var c = Math.cos(a);
        var w = halfW + grow;
        var t = -(tail + grow);
        var shoulder = len - tipLen + grow * 0.4;
        var tip = len + grow * 2.2;
        var shape = [[t, -w], [t, w], [shoulder, w], [tip, 0.0], [shoulder, -w]];
        var pts = [] as Array<Graphics.Point2D>;
        for (var i = 0; i < shape.size(); i++) {
            var along = shape[i][0] * _k;
            var across = shape[i][1] * _k;
            pts.add([_cx + Math.round(along * s + across * c).toNumber(),
                     _cy + Math.round(across * s - along * c).toNumber()]);
        }
        dc.setColor(color, T);
        dc.fillPolygon(pts);
    }

    // ------------------------------------------------------------ gauges

    // The two gauges. Beside the time they fill from the bottom as segments, a
    // thin smooth arc or dots; on the rim they are an arc in the side sector.
    // In the colourful theme the lit part turns amber, then coral, as the value
    // gets into a worrying range (low battery or Body Battery, high stress).
    private function drawGauge(dc as Dc, left as Boolean, m as Number) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var f = Metric.fraction(m);
        var color = levelColor(m, f);
        var half = BAR_N * BAR_STEP / 2;
        var r = sc(BAR_R);

        if (_barStyle == 2) {
            var rr = sc(215);
            var pw = sc(8);
            drawArc(dc, _cx, _cy, rr, left ? 198 : 342, left ? -36 : 36, f, color, pw < 3 ? 3 : pw, _track);
            var x = left ? _cx - sc(168) : _cx + sc(168);
            if (_slots[left ? 1 : 4] == Metric.OFF) {
                // nothing else in this sector: the icon says what the arc measures
                Metric.drawIcon(dc, m, x, _cy, _k * 1.35, _accent);
            }
            addZone(left ? 0 : x - sc(20), _cy - sc(70), left ? x + sc(20) : _cx * 2, _cy + sc(70), m);
            return;
        }

        if (_barStyle == 1) {
            var pw = sc(5);
            drawArc(dc, _cx, _cy, r, left ? 180 + half : 360 - half, left ? -2 * half : 2 * half, f, color,
                    pw < 2 ? 2 : pw, _track);
        } else {
            var lit = f == null ? 0 : Math.round((f > 1.0 ? 1.0 : f) * BAR_N).toNumber();
            if (f != null && f > 0.0 && lit == 0) {
                lit = 1;
            }
            var pw = sc(BAR_W);
            var dot = sc(3);
            dc.setPenWidth(pw < 3 ? 3 : pw);
            for (var i = 0; i < BAR_N; i++) {
                dc.setColor(i < lit ? color : _track, T);
                // degrees as Connect IQ counts them: 0 at 3 o'clock, counter-clockwise
                var a = left ? 180 + half - i * BAR_STEP - 1 : 360 - half + i * BAR_STEP + 1;
                if (_barStyle == 3) {
                    var mid = Math.toRadians(left ? a - 3 : a + 3);
                    dc.fillCircle(_cx + Math.round(r * Math.cos(mid)).toNumber(), _cy - Math.round(r * Math.sin(mid)).toNumber(),
                                  dot < 2 ? 2 : dot);
                } else if (left) {
                    dc.drawArc(_cx, _cy, r, Graphics.ARC_CLOCKWISE, a, a - (BAR_STEP - 2));
                } else {
                    dc.drawArc(_cx, _cy, r, Graphics.ARC_COUNTER_CLOCKWISE, a % 360, (a + BAR_STEP - 2) % 360);
                }
            }
            dc.setPenWidth(1);
        }
        var bx = left ? _cx - r : _cx + r;
        addZone(bx - sc(16), _cy - sc(58), bx + sc(16), _cy + sc(58), m);
    }

    private function levelColor(m as Number, f as Float?) as Number {
        var base = Metric.iconColor(m, _accent);
        if (base == Palette.SUBTLE) {
            base = _accent;
        }
        if (f == null) {
            return base;
        }
        if (m == Metric.STRESS) {
            return f > 0.75 ? Metric.themed(Palette.CORAL) : (f > 0.5 ? Metric.themed(Palette.AMBER) : base);
        }
        if (m == Metric.BATTERY || m == Metric.BODY_BATT) {
            return f <= 0.15 ? Metric.themed(Palette.CORAL) : (f <= 0.30 ? Metric.themed(Palette.AMBER) : base);
        }
        return base;
    }

    // ------------------------------------------------------------ fields

    // One sector's field: an icon and its value, stacked. Coordinates are offsets
    // from the centre on the 454 px design; a value wider than maxW drops to the
    // small font.
    private function drawField(dc as Dc, vx as Number, vy as Number, ix as Number, iy as Number, maxW as Number,
                               m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var t = fieldText(m, ds, cc);
        var font = _fData;
        var w = dc.getTextWidthInPixels(t, font);
        if (w > sc(maxW)) {
            font = _fSmall;
            w = dc.getTextWidthInPixels(t, font);
        }
        var x = _cx + sc(vx);
        var y = _cy + sc(vy);
        var ax = _cx + sc(ix);
        var ay = _cy + sc(iy);
        Metric.drawIcon(dc, m, ax, ay, _k * 1.15, _accent);
        dc.setColor(_valueInk, T);
        dc.drawText(x, y, font, t, J_CENTER);

        var hw = w / 2 + sc(8);
        var x0 = x - hw < ax - sc(18) ? x - hw : ax - sc(18);
        var x1 = x + hw > ax + sc(18) ? x + hw : ax + sc(18);
        var y0 = (y < ay ? y : ay) - sc(18);
        var y1 = (y > ay ? y : ay) + sc(18);
        addZone(x0, y0, x1, y1, m);
    }

    // A sector always shows something: 0 notifications instead of hiding, and the
    // next event as just its time (the calendar icon says the rest)
    private function fieldText(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String {
        var t = Metric.text(m, ds, cc);
        if (t == null) {
            return m == Metric.NOTIFS ? "0" : "--";
        }
        if (m == Metric.NEXT_EVENT && t.length() > 5) {
            var rest = t.substring(5, t.length());
            if (rest != null) {
                return rest;
            }
        }
        return t;
    }

    // Crossed-out Bluetooth beside the bottom field's icon (at height y), only
    // while the phone is disconnected
    private function drawPhoneWarning(dc as Dc, ds as System.DeviceSettings, y as Number) as Void {
        if (!_showBt || ds.phoneConnected) {
            return;
        }
        var x = _slots[6] == Metric.OFF ? _cx : _cx - sc(36);
        var py = _cy + sc(y);
        var c = Metric.themed(Palette.CORAL);
        Icons.bluetooth(dc, x, py, _k * 0.8, c);
        dc.setColor(c, T);
        dc.setPenWidth(sc(2) < 1 ? 1 : sc(2));
        dc.drawLine(x - sc(9), py - sc(10), x + sc(9), py + sc(10));
        dc.setPenWidth(1);
    }

    // Colour a fraction t of the way from a to b
    private function mix(a as Number, b as Number, t as Float) as Number {
        var out = 0;
        for (var shift = 16; shift >= 0; shift -= 8) {
            var ca = (a >> shift) & 0xFF;
            var cb = (b >> shift) & 0xFF;
            out = out | (Math.round(ca + (cb - ca) * t).toNumber() << shift);
        }
        return out;
    }
}
