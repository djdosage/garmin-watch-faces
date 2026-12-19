import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Meridian: hour and minute hands (and a second hand while the watch is awake) over
// a soft glow and three shaded sub-dials: one with a progress ring either side
// of the centre and a third below. The date sits at the top with a small status
// line above it. Nothing marks the hours or minutes: the watch's bezel does.
//
// Slots: 1 left sub-dial, 2 right sub-dial, 3 bottom sub-dial, 4 the small
// field at the lower left, 5 the status line above the date. GaugeLeft and
// GaugeRight are the two gauges in the outer ring. Ring1 and Ring2 let the ring
// round the left and right sub-dial follow another metric than its field. HourColor colours the hands.
class MeridianView extends FaceKit {

    private const SUB_R = 60;      // sub-dial radius
    private const GAUGE_ICON_X = 120; // a gauge's icon, from the centre (mirrored for the other)
    private const GAUGE_ICON_Y = 140;
    private const GAUGE_BARS = 44; // bars in a ring gauge: one every 2 degrees

    private const RING_SAME = 100; // a sub-dial ring that follows its own field

    private var _showSeconds as Boolean = true;
    // What the ring round the left and the right sub-dial shows: a metric, or
    // RING_SAME for the field inside it (Ring1, Ring2)
    private var _rings as Array<Number> = [100, 100] as Array<Number>;

    function initialize() {
        FaceKit.initialize(5);
    }

    function loadSettings() as Void {
        FaceKit.loadSettings();
        _showSeconds = propBool("ShowSeconds", true);
        _rings = [prop("Ring1", RING_SAME), prop("Ring2", RING_SAME)] as Array<Number>;
    }

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();
        var hour = info.hour;
        var min = info.min;
        var sec = System.getClockTime().sec;

        drawRing(dc);
        pair(dc, _cx, Y(-156), 4, true, _fData, 0, 1.0, ds, cc);
        drawDate(dc, _cx, Y(-106), info, Palette.SUBTLE, _valueInk);

        subdial(dc, -96, 8, 0, true, ds, cc);
        subdial(dc, 96, 8, 1, true, ds, cc);
        subdial(dc, 0, 102, 2, false, ds, cc);
        pair(dc, X(-112), Y(GAUGE_ICON_Y), 3, false, _fData, 0, 1.0, ds, cc);
        drawStatusLine(dc, Y(188), ds, false);

        drawHands(dc, _cx, _cy, hour, min, (_sleeping || !_showSeconds) ? -1 : sec, _hourColor, _accent, true);
    }

    // Always-on and night mode: just the dim hands (and the date), drifting a little each minute
    function drawAlwaysOn(dc as Dc) as Void {
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dx = (info.min % 5) - 2;
        var dy = ((info.min / 5) % 5) - 2;
        if (_aodStyle <= 1) {
            drawDate(dc, _cx + dx, Y(-106) + dy, info, Palette.AOD_DATE, Palette.AOD_HOURS);
        }
        drawHands(dc, _cx + dx, _cy + dy, info.hour, info.min, -1, aodHour(_hourColor), _accentDim, false);
    }

    // "MON 07": the weekday quieter than the day
    private function drawDate(dc as Dc, x as Number, y as Number, info as Gregorian.Info,
                              weekdayColor as Number, dayColor as Number) as Void {
        var wd = (info.day_of_week as String).toUpper() + " ";
        var day = info.day.format("%02d");
        var w1 = dc.getTextWidthInPixels(wd, _fData);
        var x0 = x - (w1 + dc.getTextWidthInPixels(day, _fData)) / 2;
        text(dc, x0, y, _fData, wd, J_LEFT, weekdayColor);
        text(dc, x0 + w1, y, _fData, day, J_LEFT, dayColor);
        addZone(x - sc(60), y - sc(18), x + sc(60), y + sc(18), ZONE_DATE);
    }

    // The outer ring. A plain quarter carries a fine tick every half minute
    // (the half-minute ones shorter and quieter) and a bold baton at each hour.
    // GaugeLeft takes the top-left quarter, clockwise from 9 o'clock to 12, and
    // GaugeRight the bottom-right one, from 3 to 6: a gauge is one unbroken run
    // of even bars between the two batons that bound its quarter, with no hour
    // batons or minute ticks inside it. Each gauge's icon sits inside the ring,
    // level with the middle of its run.
    //
    // Every mark is a short arc drawn with a pen as wide as the mark is long, so
    // all of them are the same shape, exactly radial and evenly spaced. (Thick
    // lines between rounded pixel positions come out uneven at this size.)
    private function drawRing(dc as Dc) as Void {
        var onU = _gaugeL != Metric.OFF;
        var onL = _gaugeR != Metric.OFF;
        var fu = onU ? Metric.fraction(_gaugeL) : null;
        var fl = onL ? Metric.fraction(_gaugeR) : null;
        var cu = gaugeInk(true, _gaugeL, fu);
        var cl = gaugeInk(false, _gaugeR, fl);
        var minute = _fine ? 0x7C838B : Palette.MIP_MUTED;
        var half = _fine ? 0x454B52 : Palette.MIP_TRACK;
        for (var i = 0; i < 120; i++) {
            // i counts marks clockwise from 9 o'clock: 0-29 the top-left quarter,
            // 60-89 the bottom-right one
            if (i % 10 == 0 || (onU && i < 30) || (onL && i >= 60 && i < 90)) {
                continue;               // an hour (a baton, below) or inside a gauge
            }
            var deg = 270.0 + 3.0 * i;
            if (i % 2 == 0) {
                dc.setColor(minute, T);
                mark(dc, deg, 0.7, 217, 227);
            } else {
                dc.setColor(half, T);
                mark(dc, deg, 0.7, 221, 227);
            }
        }
        if (onU) {
            gauge(dc, 270.0, fu, cu);
        }
        if (onL) {
            gauge(dc, 90.0, fl, cl);
        }
        dc.setColor(Palette.TEXT, T);
        for (var h = 0; h < 12; h++) {
            if ((onU && (h == 10 || h == 11)) || (onL && (h == 4 || h == 5))) {
                continue;               // a gauge runs through these hours
            }
            mark(dc, 30.0 * h, 2.4, 208, 227);
        }
        dc.setPenWidth(1);
        if (onU) {
            // each gauge's icon with its value beside it, toward the centre
            Metric.drawIconIn(dc, _gaugeL, X(-GAUGE_ICON_X), Y(-GAUGE_ICON_Y), _k, cu);
            text(dc, X(-GAUGE_ICON_X + 20), Y(-GAUGE_ICON_Y), _fData, gaugeValue(_gaugeL), J_LEFT, _valueInk);
            addZone(0, 0, _cx * 2, sc(40), _gaugeL);
        }
        if (onL) {
            Metric.drawIconIn(dc, _gaugeR, X(GAUGE_ICON_X), Y(GAUGE_ICON_Y), _k, cl);
            text(dc, X(GAUGE_ICON_X - 20), Y(GAUGE_ICON_Y), _fData, gaugeValue(_gaugeR), J_RIGHT, _valueInk);
            addZone(0, _cy * 2 - sc(40), _cx * 2, _cy * 2, _gaugeR);
        }
    }

    // A gauge in the ring: GAUGE_BARS even bars filling the quarter that starts
    // at the baton at `start` degrees (clockwise from 12 o'clock). The lit ones
    // brighten towards the leading end; the rest stay as a dim track.
    // A ring gauge's value: the metric's own number ("62"), "--" when it has none
    private function gaugeValue(m as Number) as String {
        var t = Metric.text(m, System.getDeviceSettings(), null);
        return t == null ? "--" : t;
    }

    private function gauge(dc as Dc, start as Float, f as Float?, c as Number) as Void {
        var lit = f == null ? 0 : Math.round((f > 1.0 ? 1.0 : f) * GAUGE_BARS).toNumber();
        var track = _fine ? 0x2C3136 : Palette.MIP_TRACK;
        var step = 90.0 / (GAUGE_BARS + 1);
        for (var n = 1; n <= GAUGE_BARS; n++) {
            if (n <= lit) {
                dc.setColor(_fine ? mix(c, 0xFFFFFF, 0.5 * n / lit) : c, T);
            } else {
                dc.setColor(track, T);
            }
            mark(dc, start + step * n, step * 0.56, 217, 227);
        }
    }

    // One mark of the ring: centred on deg (clockwise from 12 o'clock), width
    // degrees wide, reaching from radius r0 to r1 (design px). Uses the colour
    // already set.
    private function mark(dc as Dc, deg as Float, width as Float, r0 as Number, r1 as Number) as Void {
        var len = sc(r1 - r0);
        dc.setPenWidth(len < 2 ? 2 : len);
        // Connect IQ counts degrees counter-clockwise from 3 o'clock
        var a = 90.0 - deg + width / 2;
        var b = a - width;
        while (a < 0) {
            a += 360.0;
        }
        while (a >= 360) {
            a -= 360.0;
        }
        while (b < 0) {
            b += 360.0;
        }
        while (b >= 360) {
            b -= 360.0;
        }
        dc.drawArc(_cx, _cy, _k * (r0 + r1) / 2.0, Graphics.ARC_CLOCKWISE, a, b);
    }

    // A round sub-dial centred at (ox, oy): a shaded disc with icon over value.
    // With a ring, the ring fills clockwise from the top with the metric's
    // progress and ends in a small bright knob.
    private function subdial(dc as Dc, ox as Number, oy as Number, slot as Number, ring as Boolean,
                             ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return;
        }
        var x = X(ox);
        var y = Y(oy);
        var R = sc(SUB_R);
        var pw = sc(7);
        if (pw < 3) {
            pw = 3;
        }
        var r = R - pw / 2;
        // a dark rim so the disc reads against the glow, then the shaded disc
        dc.setColor(Graphics.COLOR_BLACK, T);
        dc.fillCircle(x, y, R + sc(4));
        shade(dc, x - R, y - R, 2 * R, 2 * R, R, _fillTop, _fillBottom);
        var rm = (ring && slot < _rings.size() && _rings[slot] != RING_SAME) ? _rings[slot] : m;
        if (ring && rm != Metric.OFF) {
            var f = Metric.fraction(rm);
            var own = slot < _slotInk.size() ? _slotInk[slot] : -1;
            var color = own >= 0 ? own : levelColor(rm, f);
            dc.setPenWidth(pw);
            dc.setColor(mix(color, 0x000000, 0.74), T);
            dc.drawCircle(x, y, r);
            if (f != null && f > 0.0) {
                var sweep = Math.round(360 * (f > 1.0 ? 1.0 : f)).toNumber();
                dc.setColor(color, T);
                if (sweep >= 360) {
                    dc.drawCircle(x, y, r);
                } else if (sweep > 0) {
                    dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, 90, (450 - sweep) % 360);
                    // round both ends, and a knob on the leading one
                    var a = Math.toRadians(sweep);
                    var kx = x + Math.round(r * Math.sin(a)).toNumber();
                    var ky = y - Math.round(r * Math.cos(a)).toNumber();
                    dc.fillCircle(x, y - r, pw / 2);
                    dc.fillCircle(kx, ky, pw / 2);
                    dc.setColor(Palette.TEXT, T);
                    dc.fillCircle(kx, ky, pw / 2 - 1);
                }
            }
        } else {
            dc.setPenWidth(edge());
            dc.setColor(_edgeBottom, T);
            dc.drawCircle(x, y, R - 1);
        }
        dc.setPenWidth(1);

        var t = valueText(m, ds, cc);
        var font = _fData;
        if (dc.getTextWidthInPixels(t, font) > sc(82)) {
            font = _fSmall;
        }
        var range = m == Metric.WEATHER ? hiLo(ds, cc) : null;
        _iconBg = _panelFill;
        if (range != null) {
            // three lines: icon, temperature, today's low / high
            icon(dc, slot, x, y - sc(29), _k);
            text(dc, x, y + sc(3), font, t, J_CENTER, _valueInk);
            text(dc, x, y + sc(31), _fSmall, range, J_CENTER, _muted);
        } else {
            icon(dc, slot, x, y - sc(19), _k * 1.1);
            text(dc, x, y + sc(19), font, t, J_CENTER, _valueInk);
        }
        _iconBg = Graphics.COLOR_BLACK;
        addZone(x - R, y - R, x + R, y + R, m);
    }

    // Round-tipped hour and minute hands with short tails. When lit they sit on
    // a black edge and cast a shadow, so they stay clear of what they pass over;
    // a thin second hand is drawn when sec >= 0.
    private function drawHands(dc as Dc, cx as Number, cy as Number, hour as Number, min as Number, sec as Number,
                               color as Number, secColor as Number, lit as Boolean) as Void {
        var ha = Math.toRadians(((hour % 12) + min / 60.0) * 30.0);
        var ma = Math.toRadians(min * 6.0);
        if (lit) {
            var d = sc(4);
            baton(dc, cx + d, cy + d, ha, 16, 96, 8.5, Graphics.COLOR_BLACK);
            baton(dc, cx + d, cy + d, ma, 18, 164, 6.5, Graphics.COLOR_BLACK);
            baton(dc, cx, cy, ha, 18, 98, 12.5, Graphics.COLOR_BLACK);
        }
        baton(dc, cx, cy, ha, 16, 96, 10.0, color);
        if (lit) {
            baton(dc, cx, cy, ma, 20, 166, 8.5, Graphics.COLOR_BLACK);
        }
        baton(dc, cx, cy, ma, 18, 164, 6.0, color);
        if (lit) {
            // the minute hand's tip in the accent, so it reads apart from the hour hand
            baton(dc, cx, cy, ma, -124, 164, 6.0, _accent);
        }
        if (sec >= 0) {
            var a = Math.toRadians(sec * 6.0);
            var s = Math.sin(a);
            var c = Math.cos(a);
            var pw = sc(2);
            dc.setColor(secColor, T);
            dc.setPenWidth(pw < 1 ? 1 : pw);
            dc.drawLine(cx - Math.round(_k * 38 * s).toNumber(), cy + Math.round(_k * 38 * c).toNumber(),
                        cx + Math.round(_k * 188 * s).toNumber(), cy - Math.round(_k * 188 * c).toNumber());
            dc.setPenWidth(1);
        }
        dc.setColor(Graphics.COLOR_BLACK, T);
        dc.fillCircle(cx, cy, sc(10));
        dc.setColor(secColor, T);
        dc.fillCircle(cx, cy, sc(7));
        dc.setColor(Graphics.COLOR_BLACK, T);
        dc.fillCircle(cx, cy, sc(3));
    }

    // A hand from tail behind the centre out to len, halfW either side, with
    // round ends; a is its angle in radians, clockwise from 12
    private function baton(dc as Dc, cx as Number, cy as Number, a as Decimal, tail as Number, len as Number,
                           halfW as Float, color as Number) as Void {
        var s = Math.sin(a);
        var c = Math.cos(a);
        var w = halfW * _k;
        var l = (len - halfW) * _k;         // the round tip adds halfW
        var b = (tail - halfW) * _k;
        var tx = cx + Math.round(l * s).toNumber();
        var ty = cy - Math.round(l * c).toNumber();
        var bx = cx - Math.round(b * s).toNumber();
        var by = cy + Math.round(b * c).toNumber();
        var px = Math.round(w * c).toNumber();
        var py = Math.round(w * s).toNumber();
        dc.setColor(color, T);
        dc.fillPolygon([[bx - px, by - py], [bx + px, by + py], [tx + px, ty + py], [tx - px, ty - py]]);
        var r = Math.round(w).toNumber();
        dc.fillCircle(tx, ty, r);
        dc.fillCircle(bx, by, r);
    }
}
