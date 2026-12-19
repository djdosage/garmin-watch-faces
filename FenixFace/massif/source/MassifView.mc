import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Massif: the whole round dial is one surface, cut into horizontal zones that
// run edge to edge and end on the dial's own curve. From the top: the date in
// a tab under the rim, a headline, a dark band holding the week strip and a
// very wide time, a row of data on its own strip, a second row, and a last
// the watch's battery in a tab above the bottom rim. Two short lights on the
// band's ends follow the rim: phone connection on the left, battery state on
// the right.
//
// Icons are plain (no badges); Body Battery and stress take their level's colour.
// Slots: 1 the headline (the weather by default); 2, 3 and 4 the first row
// (named cell, icon cell, end cell); 5 and 6 the second row.
// The Hours font holds the wide time digits.
class MassifView extends FaceKit {

    private const DIAL_R = 227;        // the screen's edge: everything runs right out to it
    private const BAND_TOP = -114;     // the dark band: week strip, then the time
    private const STRIP_END = -78;
    private const BAND_END = 78;
    private const ROW1_TOP = 86;       // the first data row's strip
    private const ROW1_END = 126;
    private const TAB = 170;           // flat edge of the top (-) and bottom (+) tabs

    private const LABEL = 0xB9C0C7;    // readable grey for names and the week
    private const WEEKEND = 0x2EC4B6;  // teal for Saturday and Sunday (coral is kept for warnings)

    private var _dark0 as Number = 0x000000;   // the darker zones (band, row strip, tabs)
    private var _dark1 as Number = 0x000000;
    private var _rule as Number = 0x3A424B;    // their edges

    function initialize() {
        FaceKit.initialize(6);
        _iconBg = 0x000000;
        if (!_fine) {
            _dark0 = Graphics.COLOR_BLACK;
            _dark1 = Graphics.COLOR_BLACK;
            _rule = Palette.MIP_TRACK;
            _iconBg = Graphics.COLOR_BLACK;
        }
    }

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();
        var hour = info.hour;
        var min = info.min;

        // the surface, its darker zones, then the trim to a circle
        // true black behind everything: the zones, tabs and rim carry the structure
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        tab(dc, true);
        tab(dc, false);
        zone(dc, BAND_TOP, BAND_END);
        zone(dc, ROW1_TOP, ROW1_END);
        dc.setColor(_panelLine, T);
        dc.fillRectangle(0, Y(STRIP_END), dc.getWidth(), 1);
        drawBrackets(dc);
        drawLights(dc, ds);

        // top tab: the date
        text(dc, _cx, Y(-193), _fData, info.day.format("%02d") + " " + (info.month as String).toUpper(), J_CENTER, _valueInk);
        addZone(X(-70), Y(-216), X(70), Y(-TAB), ZONE_DATE);

        drawHeadline(dc, _slots[0], ds, cc);
        drawWeek(dc, hour, ds);
        drawTime(dc, _cx, 0, hour, min, ds, true);
        drawRows(dc, ds, cc);

        // bottom tab: the battery
        drawStatusLine(dc, Y(194), ds, _showBt);
    }

    // Always-on and night mode: just the dim time (and the date), drifting a little each minute
    function drawAlwaysOn(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dx = (info.min % 5) - 2;
        var dy = ((info.min / 5) % 5) - 2;
        if (_aodStyle <= 1) {
            text(dc, _cx + dx, Y(-96) + dy, _fData, dateString(info), J_CENTER, Palette.AOD_DATE);
        }
        drawTime(dc, _cx + dx, dy, info.hour, info.min, ds, false);
    }

    // ------------------------------------------------------------ surfaces

    // A darker zone from y0 to y1, edge to edge, with a lit rule along its top
    // and a quieter one along its bottom
    private function zone(dc as Dc, y0 as Number, y1 as Number) as Void {
        stripe(dc, y0, y1, _dark0, _dark1);
        var e = edge();
        dc.setColor(_rule, T);
        dc.fillRectangle(0, Y(y0), dc.getWidth(), e);
        dc.setColor(mix(_rule, 0x000000, 0.45), T);
        dc.fillRectangle(0, Y(y1) - e, dc.getWidth(), e);
    }

    // The tab under the top rim or above the bottom one: a slice of the dial
    // with chamfered shoulders, in the darker tone, its inner edge lit
    private function tab(dc as Dc, top as Boolean) as Void {
        var s = top ? -1 : 1;
        var pts = [[X(-104), Y(s * 240)], [X(104), Y(s * 240)], [X(104), Y(s * (TAB + 26))], [X(78), Y(s * TAB)],
                   [X(-78), Y(s * TAB)], [X(-104), Y(s * (TAB + 26))]] as Array<Array<Number> >;
        var poly = pts as Array<Graphics.Point2D>;
        if (_fine) {
            var y = top ? 0 : Y(TAB);
            var h = top ? Y(-TAB) : dc.getHeight() - y;
            var n = 8;
            for (var i = 0; i < n; i++) {
                var a = y + h * i / n;
                dc.setClip(0, a, dc.getWidth(), y + h * (i + 1) / n - a);
                dc.setColor(mix(_dark0, _dark1, i.toFloat() / (n - 1)), T);
                dc.fillPolygon(poly);
            }
            dc.clearClip();
        } else {
            dc.setColor(_dark0, T);
            dc.fillPolygon(poly);
        }
        dc.setColor(_rule, T);
        dc.setPenWidth(edge());
        for (var i = 2; i < 5; i++) {
            dc.drawLine(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]);
        }
        dc.setPenWidth(1);
    }

    // In the four gaps the zones leave along the rim (between each tab and the
    // band), a row of four dots on their own, following the rim
    private function drawBrackets(dc as Dc) as Void {
        var r = sc(DIAL_R - 9);
        var dot = sc(2);
        // Connect IQ degrees where each row starts; it runs 20 degrees clockwise
        var starts = [57, 143, 240, 320];
        for (var i = 0; i < 4; i++) {
            var a0 = starts[i];
            dc.setColor(_fine ? 0xA7AEB6 : Palette.MIP_MUTED, T);
            for (var j = 0; j < 4; j++) {
                var a = Math.toRadians(a0 - 4 - 4 * j);
                dc.fillCircle(_cx + Math.round(r * Math.cos(a)).toNumber(), _cy - Math.round(r * Math.sin(a)).toNumber(),
                              dot < 1 ? 1 : dot);
            }
        }
    }

    // Two short lit arcs on the band's ends, running with the rim: both green
    // (the accent) while notifications wait, grey when there are none
    private function drawLights(dc as Dc, ds as System.DeviceSettings) as Void {
        var r = sc(DIAL_R - 9);
        var pw = sc(4);
        if (pw < 2) {
            pw = 2;
        }
        var lit = ds.notificationCount > 0;
        var c = lit ? _accent : (_fine ? 0x59616A : Palette.MIP_TRACK);
        if (_fine && lit) {
            // a soft glow behind the lit lights
            dc.setPenWidth(pw + sc(4));
            dc.setColor(mix(c, 0x000000, 0.78), T);
            dc.drawArc(_cx, _cy, r, Graphics.ARC_CLOCKWISE, 187, 173);
            dc.drawArc(_cx, _cy, r, Graphics.ARC_COUNTER_CLOCKWISE, 353, 7);
        }
        dc.setPenWidth(pw);
        dc.setColor(c, T);
        dc.drawArc(_cx, _cy, r, Graphics.ARC_CLOCKWISE, 186, 174);
        dc.drawArc(_cx, _cy, r, Graphics.ARC_COUNTER_CLOCKWISE, 354, 6);
        dc.setPenWidth(1);
    }

    // ------------------------------------------------------------ contents

    // The line between the date tab and the band: the metric's name, small and
    // in the accent, then its value. Hidden when there is nothing to show
    // (no upcoming event).
    private function drawHeadline(dc as Dc, m as Number, ds as System.DeviceSettings,
                                  cc as Weather.CurrentConditions?) as Void {
        if (m == Metric.OFF || Metric.text(m, ds, cc) == null) {
            return;
        }
        if (m == Metric.WEATHER) {
            // the weather reads as itself: its icon, the temperature, and today's
            // low / high quieter after it
            var t = valueText(m, ds, cc);
            var r = hiLo(ds, cc);
            var iw = sc(30);
            var g = sc(6);
            var tw = dc.getTextWidthInPixels(t, _fData);
            var rw = r != null ? sc(10) + dc.getTextWidthInPixels(r, _fSmall) : 0;
            var x0 = _cx - (iw + g + tw + rw) / 2;
            var yy = Y(-142);
            icon(dc, 0, x0 + iw / 2, yy, _k);
            text(dc, x0 + iw + g, yy, _fData, t, J_LEFT, _valueInk);
            if (r != null) {
                text(dc, x0 + iw + g + tw + sc(10), yy + sc(2), _fSmall, r, J_LEFT, LABEL);
            }
            addZone(X(-100), yy - sc(16), X(100), yy + sc(16), ZONE_WEATHER);
            return;
        }
        var name = label(m);
        var value = valueText(m, ds, cc).toUpper();
        var wl = dc.getTextWidthInPixels(name, _fTiny);
        // the headline's value reads at the data size
        var gap = sc(8);
        var x = _cx - (wl + gap + dc.getTextWidthInPixels(value, _fData)) / 2;
        var y = Y(-142);
        text(dc, x, y + sc(2), _fTiny, name, J_LEFT, ink(0));
        text(dc, x + wl + gap, y, _fData, value, J_LEFT, _valueInk);
        addZone(X(-90), y - sc(14), X(90), y + sc(14), m);
    }

    // The week as seven letters, each over a short rule, with today in a lit
    // box; AM / PM in a tag before it on a 12-hour watch
    private function drawWeek(dc as Dc, hour as Number, ds as System.DeviceSettings) as Void {
        var y = Y(-96);
        var today = Gregorian.info(Time.now(), Time.FORMAT_SHORT).day_of_week as Number;    // 1 = Sunday
        var letters = "SMTWTFS";
        var first = X(-111);
        if (!ds.is24Hour) {
            tag(dc, X(-140), y, hour < 12 ? "AM" : "PM", _valueInk, _muted);
            first = X(-82);
        }
        var rule = edge();
        for (var i = 0; i < 7; i++) {
            var x = first + sc(37 * i);
            var ch = letters.substring(i, i + 1);
            if (ch == null) {
                continue;
            }
            if (i + 1 == today) {
                shade(dc, x - sc(16), y - sc(15), sc(32), sc(30), sc(6), _accent, mix(_accent, 0x000000, 0.25));
                text(dc, x, y, _fSmall, ch, J_CENTER, Graphics.COLOR_BLACK);
            } else {
                var weekend = i == 0 || i == 6;
                text(dc, x, y, _fSmall, ch, J_CENTER, weekend ? WEEKEND : LABEL);
                dc.setColor(weekend ? mix(WEEKEND, 0x000000, 0.45) : _panelLine, T);
                dc.fillRectangle(x - sc(9), y + sc(12), sc(18), rule);
            }
        }
    }

    // Hours to the left of a split bar, minutes to the right, filling the band's
    // width; each line of digits shades from its colour to a little darker
    private function drawTime(dc as Dc, cx as Number, dy as Number, hour as Number, min as Number,
                              ds as System.DeviceSettings, lit as Boolean) as Void {
        var h = clockHour(hour, ds);
        var hs = _leadingZero ? h.format("%02d") : h.toString();
        var ms = min.format("%02d");
        var y = _cy + dy;
        // each pair is centred in its half of the band: the width of two zeros,
        // starting 9 from the split bar
        var off = sc(9) + dc.getTextWidthInPixels("0", _fHours);
        if (!lit) {
            dc.setColor(aodHour(_hourColor), T);
            dc.drawText(cx - off, y, _fHours, hs, J_CENTER);
            dc.setColor(_accentDim, T);
            dc.drawText(cx + off, y, _fHours, ms, J_CENTER);
            return;
        }
        var n = _fine ? 14 : 1;
        var half = sc(54);
        for (var i = 0; i < n; i++) {
            var t = n > 1 ? 0.3 * i / (n - 1) : 0.0;
            if (n > 1) {
                var y0 = y - half + 2 * half * i / n;
                dc.setClip(0, y0, dc.getWidth(), y - half + 2 * half * (i + 1) / n - y0);
            }
            dc.setColor(mix(_hourColor, 0x000000, t), T);
            dc.drawText(cx - off, y, _fHours, hs, J_CENTER);
            dc.setColor(mix(_accent, 0x000000, t), T);
            dc.drawText(cx + off, y, _fHours, ms, J_CENTER);
        }
        dc.clearClip();
        // split bar between them
        var w = sc(4);
        var bar = sc(32);
        dc.setColor(_fine ? 0x4A525B : Palette.MIP_MUTED, T);
        if (w < 4) {
            // too thin to round on small screens
            dc.fillRectangle(cx - 1, y - sc(5) - bar, 2, bar);
            dc.fillRectangle(cx - 1, y + sc(5), 2, bar);
        } else {
            dc.fillRoundedRectangle(cx - w / 2, y - sc(5) - bar, w, bar, w / 2);
            dc.fillRoundedRectangle(cx - w / 2, y + sc(5), w, bar, w / 2);
        }
    }

    // The two rows under the time. Each has a named cell ending at the centre
    // line and an icon cell starting from it; the rows step in as the dial
    // narrows. The first row, on its own strip, also has an end cell beyond a
    // slanted divider.
    private function drawRows(dc as Dc, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var y1 = Y((ROW1_TOP + ROW1_END) / 2);
        var y2 = Y(146);
        var e = edge();
        dc.setColor(_panelLine, T);
        dc.fillRectangle(_cx - e / 2, y1 - sc(13), e, sc(26));
        dc.fillRectangle(_cx - e / 2, y2 - sc(13), e, sc(26));

        named(dc, -164, y1, _slots[1], ds, cc);
        named(dc, -132, y2, _slots[4], ds, cc);
        // the icon cells: a plain icon before the value, like the end cell
        pair(dc, X(10), y1, 2, false, _fData, -1, 1.1, ds, cc);
        pair(dc, X(10), y2, 5, false, _fData, -1, 1.1, ds, cc);
        var c = _slots[3];
        if (c != Metric.OFF) {
            dc.setColor(_rule, T);
            dc.setPenWidth(e);
            dc.drawLine(X(98), Y(ROW1_TOP) + e, X(86), Y(ROW1_END) - e);
            dc.setPenWidth(1);
            var ct = valueText(c, ds, cc);
            text(dc, X(164), y1, _fData, ct, J_RIGHT, _valueInk);
            // its icon just before the value, so the end cell says what it is
            Metric.drawIconIn(dc, c, X(164) - dc.getTextWidthInPixels(ct, _fData) - sc(18), y1, _k * 1.1, ink(3));
            addZone(X(100), y1 - sc(18), X(176), y1 + sc(18), c);
        }
    }

    // A named cell: the metric's name starting at x (design offset), its value
    // ending at the centre line. A value too wide to clear the name drops to the
    // small font; if it still doesn't clear, the name is left out.
    private function named(dc as Dc, x as Number, y as Number, m as Number, ds as System.DeviceSettings,
                           cc as Weather.CurrentConditions?) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var name = label(m);
        var t = valueText(m, ds, cc);
        var room = X(-14) - X(x) - dc.getTextWidthInPixels(name, _fTiny) - sc(10);
        var font = _fData;
        if (dc.getTextWidthInPixels(t, font) > room) {
            font = _fSmall;
        }
        if (dc.getTextWidthInPixels(t, font) <= room) {
            text(dc, X(x), y, _fTiny, name, J_LEFT, LABEL);
        }
        text(dc, X(-14), y, font, t, J_RIGHT, _valueInk);
        addZone(X(x - 6), y - sc(18), X(-8), y + sc(18), m);
    }
}
