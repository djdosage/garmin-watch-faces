import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// Ridge, laid out on the round dial: the date and one line of three readouts
// across the top, a large clock in the wide middle, the history band under it
// (today's value on the right, the last days as bars), and three open rings on
// an arc that follows the bezel at the bottom, the middle one lowest. Battery
// and Bluetooth sit under the middle ring.
//
// Slots: 1-3 the bottom rings (left, middle, right), 4-6 the top line (left,
// middle, right).
class RidgeView extends FaceBase {

    // History band choices (Band setting)
    const BAND_STEPS = 0;
    const BAND_CAL = 1;
    const BAND_ACTIVE = 2;
    const BAND_DIST = 3;
    const BAND_FLOORS = 4;
    const BAND_HEART = 5;
    const BAND_BODY = 6;
    const BAND_STRESS = 7;
    const BAND_OFF = 8;

    private const LABEL = 0xB9C0C7;   // readable grey for labels

    // Rows, in design px from the top (454 px canvas)
    private const DATE_Y = 50;
    private const TOP_Y = 96;
    private const CLOCK_Y = 180;
    private const BAND_Y = 244;

    private var _band as Number = BAND_STEPS;
    private var _clockColor as Number = Palette.TEXT;

    // The band is rebuilt every 5 minutes, not every draw
    private var _bandPoints as Array<Number> = [] as Array<Number>;
    private var _bandLit as Array<Boolean> = [] as Array<Boolean>;
    private var _bandLabel as String = "";
    private var _bandValue as String = "";
    private var _bandStamp as Number = -1;
    private var _bandKind as Number = -1;

    function initialize() {
        FaceBase.initialize(6);
    }

    function loadSettings() as Void {
        FaceBase.loadSettings();
        _band = prop("Band", BAND_STEPS);
        var c = prop("ClockColor", 0);
        _clockColor = (c >= 1 && c <= Palette.ACCENTS.size()) ? Palette.ACCENTS[c - 1] as Number : Palette.TEXT;
        _bandStamp = -1;
    }

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();

        drawMutedDate(dc, _cx, sc(DATE_Y), info, Palette.TEXT, LABEL);

        drawPair(dc, sc(124), sc(TOP_Y), _slots[3], ds, cc);
        drawPair(dc, _cx, sc(TOP_Y), _slots[4], ds, cc);
        drawPair(dc, sc(330), sc(TOP_Y), _slots[5], ds, cc);

        drawClock(dc, _cx, sc(CLOCK_Y), info, ds, _clockColor, _accent);

        drawBand(dc, sc(77), sc(BAND_Y), sc(300));

        // the rings follow the bezel: the outer two higher, the middle one lowest
        drawRing(dc, sc(118), sc(348), _slots[0], ds, cc);
        drawRing(dc, _cx, sc(372), _slots[1], ds, cc);
        drawRing(dc, sc(336), sc(348), _slots[2], ds, cc);

        drawStatusLine(dc, sc(438), ds, _showBt);
    }

    function drawAlwaysOn(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dx = (info.min % 5) - 2;
        var dy = ((info.min / 5) % 5) - 2;
        if (_aodStyle <= 1) {
            drawMutedDate(dc, _cx + dx, sc(DATE_Y) + dy, info, Palette.AOD_HOURS, Palette.AOD_DATE);
        }
        drawClock(dc, _cx + dx, sc(CLOCK_Y) + dy, info, ds, aodHour(_clockColor), _accentDim);
    }

    // "03:44": digits in one weight, the colon in the accent colour
    private function drawClock(dc as Dc, cx as Number, y as Number, info as Gregorian.Info,
                               ds as System.DeviceSettings, digits as Number, colon as Number) as Void {
        var h = info.hour;
        if (!ds.is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        var hs = _leadingZero ? h.format("%02d") : h.toString();
        var ms = info.min.format("%02d");
        var hw = dc.getTextWidthInPixels(hs, _fHours);
        var cw = dc.getTextWidthInPixels(":", _fHours);
        var mw = dc.getTextWidthInPixels(ms, _fHours);
        var x = cx - (hw + cw + mw) / 2;
        dc.setColor(digits, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _fHours, hs, J_LEFT);
        dc.drawText(x + hw + cw, y, _fHours, ms, J_LEFT);
        dc.setColor(colon, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + hw, y - sc(2), _fHours, ":", J_LEFT);
    }

    // Open ring (gap at the bottom) filling clockwise toward the goal,
    // value in the middle and the icon sitting in the gap
    private function drawRing(dc as Dc, x as Number, y as Number, m as Number,
                              ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var r = sc(40);
        var pen = sc(6) < 3 ? 3 : sc(6);
        var color = Metric.iconColor(m, _accent);
        if (color == Palette.SUBTLE) {
            color = _accent;
        }
        drawArc(dc, x, y, r, 240, -300, Metric.fraction(m), gaugeColor(m, color), pen, _track);
        var t = Metric.shortText(m, ds, cc);
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y - sc(4), _fData, t == null ? "--" : t, J_CENTER);
        Metric.drawIcon(dc, m, x, y + sc(28), _k * 0.85, _accent);
        addZone(x - r - sc(4), y - r - sc(4), x + r + sc(4), y + r + sc(8), m);
    }

    // Icon stacked over its value (beside the clock)
    private function drawReadout(dc as Dc, x as Number, y as Number, m as Number,
                                 ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var t = Metric.text(m, ds, cc);
        if (t == null) {
            return;
        }
        Metric.drawIcon(dc, m, x, y - sc(16), _k * 0.95, _accent);
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y + sc(14), _fSmall, t, J_CENTER);
        var hw = dc.getTextWidthInPixels(t, _fSmall) / 2 + sc(8);
        addZone(x - hw, y - sc(28), x + hw, y + sc(26), m);
    }

    // Icon and value side by side, centred on x (the readouts under the band)
    private function drawPair(dc as Dc, x as Number, y as Number, m as Number,
                              ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var t = Metric.text(m, ds, cc);
        if (t == null) {
            t = "--";
        }
        var icon = sc(28);
        var gap = sc(6);
        var w = icon + gap + dc.getTextWidthInPixels(t, _fData);
        var x0 = x - w / 2;
        Metric.drawIcon(dc, m, x0 + icon / 2, y, _k * 1.1, _accent);
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + icon + gap, y, _fData, t, J_LEFT);
        addZone(x0 - sc(6), y - sc(22), x0 + w + sc(6), y + sc(22), m);
    }

    // ============================================================ history band

    // Which metric (and so colour / Garmin page) the band belongs to
    private function bandMetric() as Number {
        var map = [Metric.STEPS, Metric.TOTAL_CAL, Metric.INTENSITY, Metric.DISTANCE, Metric.FLOORS,
                   Metric.HEART, Metric.BODY_BATT, Metric.STRESS];
        return _band >= 0 && _band < map.size() ? map[_band] as Number : Metric.STEPS;
    }

    private function drawBand(dc as Dc, x as Number, y as Number, w as Number) as Void {
        if (_band == BAND_OFF) {
            return;
        }
        refreshBand();
        var m = bandMetric();
        var color = Metric.iconColor(m, _accent);
        if (color == Palette.SUBTLE) {
            color = _accent;
        }
        dc.setColor(LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _fSmall, _bandLabel, J_LEFT);
        dc.setColor(Palette.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + w, y, _fSmall, _bandValue, J_RIGHT);
        addZone(x, y - sc(12), x + w, y + sc(44), m);

        var pts = _bandPoints;
        var n = pts.size();
        if (n == 0) {
            return;
        }
        var top = y + sc(20);
        var h = sc(32);
        var maxV = 1;
        var minV = pts[0];
        for (var i = 0; i < n; i++) {
            if (pts[i] > maxV) {
                maxV = pts[i];
            }
            if (pts[i] < minV) {
                minV = pts[i];
            }
        }
        if (_band <= BAND_FLOORS) {
            // one bar per day, oldest left; lit bars in the band colour, others muted
            var slot = w / n;
            var bw = slot - sc(6);
            for (var i = 0; i < n; i++) {
                var bh = (h * pts[i]) / maxV;
                if (bh < sc(3)) {
                    bh = sc(3);
                }
                dc.setColor(_bandLit[i] ? color : _muted, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(x + i * slot + sc(3), top + h - bh, bw, bh, sc(2));
            }
        } else {
            // line, scaled to the range shown
            var span = maxV - minV < 5 ? 5 : maxV - minV;
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(sc(3) < 2 ? 2 : sc(3));
            var px = x;
            var py = top + h - (h * (pts[0] - minV)) / span;
            for (var i = 1; i < n; i++) {
                var nx = x + (w * i) / (n - 1);
                var ny = top + h - (h * (pts[i] - minV)) / span;
                dc.drawLine(px, py, nx, ny);
                px = nx;
                py = ny;
            }
            dc.setPenWidth(1);
        }
    }

    private function refreshBand() as Void {
        var nowSec = Time.now().value();
        if (_bandKind == _band && _bandStamp >= 0 && nowSec - _bandStamp < 300) {
            return;
        }
        _bandKind = _band;
        _bandStamp = nowSec;
        _bandPoints = [] as Array<Number>;
        _bandLit = [] as Array<Boolean>;
        if (_band <= BAND_FLOORS) {
            refreshDaily();
        } else {
            refreshLine();
        }
    }

    // Last 6 days plus today, oldest on the left
    private function refreshDaily() as Void {
        var labels = ["STEPS", "CALORIES", "ACTIVE MIN", "DISTANCE", "FLOORS"];
        _bandLabel = labels[_band] as String;
        var hist = ActivityMonitor.getHistory();
        if (hist != null) {
            var count = hist.size() < 6 ? hist.size() : 6;
            for (var i = count - 1; i >= 0; i--) {
                var d = hist[i];
                var am = d.activeMinutes;
                addDay(d.steps, d.stepGoal, d.calories, am != null ? am.total : null, d.distance,
                       d.floorsClimbed, d.floorsClimbedGoal, false);
            }
        }
        var t = ActivityMonitor.getInfo();
        var amd = t.activeMinutesDay;
        addDay(t.steps, t.stepGoal, t.calories, amd != null ? amd.total : null, t.distance,
               t.floorsClimbed, t.floorsClimbedGoal, true);

        // today's value; the bars show how it compares with the days before
        var today = _bandPoints.size() > 0 ? _bandPoints[_bandPoints.size() - 1] : 0;
        if (_band == BAND_DIST) {
            _bandValue = Metric.distance(today / 100.0, System.getDeviceSettings());
        } else {
            _bandValue = Metric.thousands(today);
        }
    }

    // Adds one day's value for the current band. Bars are lit when that day met its
    // goal (steps, floors); bands without a goal light every day.
    private function addDay(steps as Number?, stepGoal as Number?, cal as Number?, active as Number?,
                            dist as Number?, floors as Number?, floorGoal as Number?, today as Boolean) as Void {
        var v = 0;
        var goal = null as Number?;
        if (_band == BAND_STEPS) {
            v = steps != null ? steps : 0;
            goal = stepGoal;
        } else if (_band == BAND_CAL) {
            v = cal != null ? cal : 0;
        } else if (_band == BAND_ACTIVE) {
            v = active != null ? active : 0;
        } else if (_band == BAND_DIST) {
            v = dist != null ? dist : 0;
        } else {
            v = floors != null ? floors : 0;
            goal = floorGoal;
        }
        _bandPoints.add(v);
        _bandLit.add(goal == null || (goal > 0 && v >= goal));
    }

    // Recent history from the sensor log, averaged into 40 points
    private function refreshLine() as Void {
        var iter = null as SensorHistory.SensorHistoryIterator?;
        var opts = {:order => SensorHistory.ORDER_OLDEST_FIRST};
        var unit = "";
        if (_band == BAND_HEART && (SensorHistory has :getHeartRateHistory)) {
            opts[:period] = new Time.Duration(4 * 3600);
            iter = SensorHistory.getHeartRateHistory(opts);
            _bandLabel = "HEART RATE";
            unit = " bpm";
        } else if (_band == BAND_BODY && (SensorHistory has :getBodyBatteryHistory)) {
            opts[:period] = new Time.Duration(24 * 3600);
            iter = SensorHistory.getBodyBatteryHistory(opts);
            _bandLabel = "BODY BATTERY";
        } else if (_band == BAND_STRESS && (SensorHistory has :getStressHistory)) {
            opts[:period] = new Time.Duration(4 * 3600);
            iter = SensorHistory.getStressHistory(opts);
            _bandLabel = "STRESS";
        }
        _bandValue = "--";
        if (iter == null) {
            return;
        }
        var raw = [] as Array<Number>;
        var s = iter.next();
        while (s != null) {
            var v = s.data;
            if (v != null && v > 0 && v < 255) {
                raw.add(v.toNumber());
            }
            s = iter.next();
        }
        var n = raw.size();
        if (n == 0) {
            return;
        }
        var b = n < 40 ? n : 40;
        for (var i = 0; i < b; i++) {
            var from = (i * n) / b;
            var to = ((i + 1) * n) / b;
            var sum = 0;
            for (var j = from; j < to; j++) {
                sum += raw[j];
            }
            _bandPoints.add(to > from ? sum / (to - from) : raw[from]);
            _bandLit.add(true);
        }
        _bandValue = raw[n - 1].toString() + unit;
    }
}
