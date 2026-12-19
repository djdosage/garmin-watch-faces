import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

class RidgelineView extends WatchUi.WatchFace {

    // ---- Layout. Every number is a fraction of the screen width, ----
    // ---- so the same values fit the 260px (47mm) and 280px (51mm). ----
    const GAUGE_RADIUS = 0.425;
    const GAUGE_PEN = 0.024;
    const GAUGE_VALUE_Y = 0.197;
    const GAUGE_LEFT_X = 0.37;
    const GAUGE_RIGHT_X = 0.63;
    const GAUGE_VALUE_W = 0.23;

    const INFO_Y = 0.34;
    const INFO_LEFT_X = 0.13;
    const INFO_LEFT_W = 0.45;
    const INFO_RIGHT_X = 0.765;
    const INFO_RIGHT_W = 0.24;

    const TIME_RIGHT_X = 0.575;   // right edge of the minutes
    const TIME_Y = 0.505;
    const TIME_MAX_W = 0.52;      // widest time, "23:59"
    const TIME_INK = 0.165;       // target digit height

    const RING_X = 0.835;
    const RING_Y = 0.53;
    const RING_R = 0.11;

    const DATE_X = 0.13;
    const DATE_Y = 0.665;
    const LABEL_X = 0.585;
    const LABEL_Y = 0.675;
    const LABEL_W = 0.30;

    const CHART_TOP = 0.758;
    const CHART_BOTTOM = 0.845;
    const BOTTOM_Y = 0.905;

    // Starts a little down its slant from where each gauge arc ends (0.194,
    // 0.205), so the arcs stand clear of it, as on the stock face.
    var TOP_BRACKET = [[0.222, 0.228], [0.272, 0.268], [0.728, 0.268], [0.778, 0.228]];
    var INFO_RULE = [[0.13, 0.292], [0.57, 0.292], [0.625, 0.387], [0.90, 0.387]];
    // ends short of the ring, whose lower left reaches x 0.774 at this height
    var DATE_RULE = [[0.13, 0.708], [0.40, 0.708], [0.45, 0.63], [0.745, 0.63]];
    var BOTTOM_BRACKET = [[0.17, 0.81], [0.24, 0.739], [0.76, 0.739], [0.83, 0.81]];
    // The graphs sit on the outer sides; each one's icon and current value
    // sit beside it, toward the centre: [bars  icon 88 | icon 24  bars]
    var CHART_LEFT = [0.255, 0.405];
    var CHART_RIGHT = [0.595, 0.745];

    var _w = 0;
    var _awake = true;
    var _burnIn = false;   // AMOLED: the always-on view must be sparse and move
    var _fg = Graphics.COLOR_WHITE;
    var _accent = Graphics.COLOR_WHITE;
    var _timeFont = Graphics.FONT_NUMBER_HOT;
    var _ampmFont = Graphics.FONT_TINY;
    var _bars = {};
    var _barsAt = -100000;

    function initialize() {
        WatchFace.initialize();
        var ds = System.getDeviceSettings();
        _burnIn = (ds has :requiresBurnInProtection) && ds.requiresBurnInProtection;
    }

    function onLayout(dc) {
        _w = dc.getWidth();
        pickFonts(dc);
    }

    // Also runs when coming back from the on-watch settings menu.
    function onShow() {
        Cfg.load();
    }

    function onExitSleep() {
        _awake = true;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() {
        _awake = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        if (_w != dc.getWidth()) {
            _w = dc.getWidth();
            pickFonts(dc);
        }
        if (dc has :clearClip) {
            dc.clearClip();
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        _accent = Cfg.accentColor();
        Metric.frame += 1;           // the shared Metric reads each value once per redraw
        Metric.accentColor = _accent;
        dc.setColor(_fg, Graphics.COLOR_BLACK);
        dc.clear();

        if (_burnIn && !_awake) {
            drawAlwaysOn(dc);
            return;
        }

        refreshCharts();
        drawRules(dc);

        drawGauge(dc, true, Fields.get(Cfg.slot("gaugeL")));
        drawGauge(dc, false, Fields.get(Cfg.slot("gaugeR")));
        drawField(dc, Fields.get(Cfg.slot("infoL")), p(INFO_LEFT_X), p(INFO_Y), false, p(INFO_LEFT_W));
        drawField(dc, Fields.get(Cfg.slot("infoR")), p(INFO_RIGHT_X), p(INFO_Y), true, p(INFO_RIGHT_W));
        drawTime(dc);
        drawRing(dc, Fields.get(Cfg.slot("ring")));
        drawDate(dc);
        drawField(dc, Fields.get(Cfg.slot("label")), p(LABEL_X), p(LABEL_Y), true, p(LABEL_W));
        drawChart(dc, "chartL", CHART_LEFT);
        drawChart(dc, "chartR", CHART_RIGHT);
        drawField(dc, Fields.get(Cfg.slot("bottom")), p(0.5), p(BOTTOM_Y), true, p(0.30));
    }

    // ---- pieces ----

    function drawRules(dc) {
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_w >= 300 ? 2 : 1);
        polyline(dc, TOP_BRACKET);
        polyline(dc, INFO_RULE);
        polyline(dc, DATE_RULE);
        polyline(dc, BOTTOM_BRACKET);
        dc.drawLine(p(0.5), p(0.15), p(0.5), p(0.245));
        dc.setPenWidth(1);
    }

    // Two arcs across the top, filling outward-in toward 12 o'clock.
    function drawGauge(dc, left, f) {
        var c = _w / 2;
        var r = p(GAUGE_RADIUS);
        dc.setPenWidth(imax(3, p(GAUGE_PEN)));
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        if (left) {
            dc.drawArc(c, c, r, Graphics.ARC_COUNTER_CLOCKWISE, 92, 136);
        } else {
            dc.drawArc(c, c, r, Graphics.ARC_COUNTER_CLOCKWISE, 44, 88);
        }
        if (f != null && f[:frac] != null) {
            var span = (clamp01(f[:frac]) * 44).toNumber();
            if (span >= 1) {
                dc.setColor(ink(f), Graphics.COLOR_TRANSPARENT);
                if (left) {
                    dc.drawArc(c, c, r, Graphics.ARC_CLOCKWISE, 136, 136 - span);
                } else {
                    dc.drawArc(c, c, r, Graphics.ARC_COUNTER_CLOCKWISE, 44, 44 + span);
                }
            }
        }
        dc.setPenWidth(1);
        drawField(dc, f, p(left ? GAUGE_LEFT_X : GAUGE_RIGHT_X), p(GAUGE_VALUE_Y), true, p(GAUGE_VALUE_W));
    }

    // Icon + value, shrinking the font to fit.
    function drawField(dc, f, x, y, centered, maxW) {
        if (f == null) {
            return;
        }
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var font = Graphics.FONT_XTINY;
        var s = 0;
        var gap = 0;
        var total = 0;
        for (var i = 0; i < fonts.size(); i++) {
            font = fonts[i];
            s = (dc.getFontHeight(font) * 0.6).toNumber();
            gap = s / 4 + 1;
            total = s + gap + dc.getTextWidthInPixels(f[:text], font);
            if (total <= maxW) {
                break;
            }
        }
        var cx = centered ? x - total / 2 : x;
        var iconY = y - s / 8;   // text ink sits a little above its box centre
        Fields.drawIcon(dc, f[:icon], cx + s / 2, iconY, s, ink(f));
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + s + gap, y, font, f[:text], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // A field's colour, for its icon and its gauge or ring. The shared rules
    // (Metric.iconColor): a coral heart, a yellow sun for weather and
    // sunrise/sunset, an orange flame, a grey bell. The watch battery by its
    // level as on the other faces: green, amber at 30 %, coral at 15 %. Body
    // Battery and stress in Garmin's level colours. Steps green, floors blue.
    function ink(f) {
        var m = f[:icon];
        if (m == Metric.STEPS) {
            return Metric.themed(Palette.GREEN);
        }
        if (m == Metric.FLOORS) {
            return Metric.themed(Palette.BLUE);
        }
        if (m == Metric.BATTERY || m == Fields.BATTERY_DAYS) {
            var b = System.getSystemStats().battery / 100.0;
            return Metric.themed(b <= 0.15 ? Palette.CORAL : (b <= 0.30 ? Palette.AMBER : Palette.GREEN));
        }
        if ((m == Metric.BODY_BATT || m == Metric.STRESS) && f[:frac] != null) {
            return Metric.levelInk(m, f[:frac]);
        }
        if (m == Fields.SOLAR) {
            return Metric.iconColor(Metric.SUN, _accent);
        }
        return Metric.iconColor(m, _accent);
    }

    // AMOLED always-on (once a minute): only the time and date, dimmed, in
    // their usual places. Everything moves up to 2 px each way, to a new spot
    // every minute, so no pixel stays lit for long. Well under 10% of pixels.
    function drawAlwaysOn(dc) {
        var ct = System.getClockTime();
        var dx = (ct.min % 5) - 2;
        var dy = ((ct.min / 5) % 5) - 2;
        drawClock(dc, ct, p(TIME_RIGHT_X) + dx, p(TIME_Y) + dy, Graphics.COLOR_LT_GRAY, Graphics.COLOR_LT_GRAY, Graphics.COLOR_DK_GRAY);
        drawDateAt(dc, p(DATE_X) + dx, p(DATE_Y) + dy, Graphics.COLOR_DK_GRAY);
    }

    function drawTime(dc) {
        drawClock(dc, System.getClockTime(), p(TIME_RIGHT_X), p(TIME_Y), _accent, _fg, Graphics.COLOR_LT_GRAY);
    }

    // "H:MM", its right edge at `right` (hours in hourColor, ":MM" in
    // color), then AM or PM (12-hour clock only) to its right, top-aligned
    // with the digits.
    function drawClock(dc, ct, right, y, hourColor, color, ampmColor) {
        var is24 = System.getDeviceSettings().is24Hour;
        var h = ct.hour;
        if (!is24) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        var hs = is24 ? h.format("%02d") : h.format("%d");
        var ms = ct.min.format("%02d");
        var just = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
        var rest = ":" + ms;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(right, y, _timeFont, rest, just);
        dc.setColor(hourColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(right - dc.getTextWidthInPixels(rest, _timeFont), y, _timeFont, hs, just);
        if (!is24) {
            var th = dc.getFontHeight(_timeFont);
            var ah = dc.getFontHeight(_ampmFont);
            var ay = y - (th * 0.3).toNumber() + (ah * 0.3).toNumber();
            dc.setColor(ampmColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(right + p(0.018), ay, _ampmFont, ct.hour < 12 ? "AM" : "PM",
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // The circle right of the time: icon above, value below, progress ring.
    function drawRing(dc, f) {
        var x = p(RING_X);
        var y = p(RING_Y);
        var r = p(RING_R);
        dc.setPenWidth(imax(2, p(0.014)));
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(x, y, r);
        if (f == null) {
            dc.setPenWidth(1);
            return;
        }
        var frac = f[:frac];
        if (frac != null) {
            var span = (clamp01(frac) * 360).toNumber();
            dc.setColor(ink(f), Graphics.COLOR_TRANSPARENT);
            if (span >= 359) {
                dc.drawCircle(x, y, r);
            } else if (span >= 1) {
                dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, 90, (450 - span) % 360);
            }
        }
        dc.setPenWidth(1);
        Fields.drawIcon(dc, f[:icon], x, y - (r * 0.36).toNumber(), (r * 0.5).toNumber(), ink(f));
        var font = fitFont(dc, f[:text], [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY], (r * 1.5).toNumber());
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y + (r * 0.32).toNumber(), font, f[:text], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawDate(dc) {
        drawDateAt(dc, p(DATE_X), p(DATE_Y), _fg);
    }

    function drawDateAt(dc, x, y, color) {
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var text = info.day_of_week.toString() + " " + info.day.toString();
        var font = fitFont(dc, text, [Graphics.FONT_SMALL, Graphics.FONT_TINY], p(0.26));
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Graph data is cheap to draw but not to read: refresh every 5 minutes.
    function refreshCharts() {
        var now = Time.now().value();
        if (!Cfg.takeDirty() && now - _barsAt < 300) {
            return;
        }
        _barsAt = now;
        _bars = {};
        var keys = ["chartL", "chartR"];
        for (var i = 0; i < keys.size(); i++) {
            var id = Cfg.slot(keys[i]);
            if (id != Fields.OFF) {
                _bars.put(keys[i], Fields.history(id, id == Metric.STEPS ? 7 : 8));
            }
        }
    }

    function drawChart(dc, key, xs) {
        var bars = _bars.get(key);
        if (bars == null) {
            return;
        }
        var lo = null;
        var hi = null;
        for (var i = 0; i < bars.size(); i++) {
            var v = bars[i];
            if (v != null) {
                if (lo == null || v < lo) {
                    lo = v;
                }
                if (hi == null || v > hi) {
                    hi = v;
                }
            }
        }
        if (hi == null) {
            return;
        }
        var id = Cfg.slot(key);
        // Body Battery and stress are levels: bars on a fixed 0-100 scale, each
        // in Garmin's colour for its level. Steps start at zero; HR and
        // altitude zoom in on their range.
        var level = id == Metric.BODY_BATT || id == Metric.STRESS;
        var base = 0.0;
        if (!(level || id == Metric.STEPS)) {
            base = lo - (hi - lo) * 0.35 - 1.0;
        }
        var span = level ? 100.0 : (hi - base).toFloat();
        if (span <= 0) {
            span = 1.0;
        }
        var x0 = p(xs[0]);
        var top = p(CHART_TOP);
        var bottom = p(CHART_BOTTOM);
        var n = bars.size();
        var slotW = (p(xs[1]) - x0).toFloat() / n;
        var bw = imax(2, (slotW * 0.55).toNumber());
        for (var j = 0; j < n; j++) {
            var b = bars[j];
            if (b != null) {
                var bh = imax(2, ((b - base) / span * (bottom - top)).toNumber());
                var bx = (x0 + slotW * j + (slotW - bw) / 2).toNumber();
                dc.setColor(Fields.barColor(id, b, j == n - 1 ? _accent : _fg), Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(bx, bottom - bh, bw, bh);
            }
        }
    }

    // ---- fonts & helpers ----

    function pickFonts(dc) {
        Icons.screenK = _w / 454.0;   // the shared icons size themselves from this
        Icons.cloudInk = Palette.BAR; // weather: a gold sun, a light grey cloud
        var target = TIME_MAX_W * _w;
        var chosen = null;
        // The vector face Garmin's own number fonts are cut from, if present.
        if (Graphics has :getVectorFont) {
            try {
                var size = (TIME_INK * _w / 0.72).toNumber();
                while (size > 20 && chosen == null) {
                    var vf = Graphics.getVectorFont({ :face => ["BionicBold", "BionicSemiBold"], :size => size });
                    if (vf == null) {
                        break;
                    }
                    if (dc.getTextWidthInPixels("23:59", vf) <= target) {
                        dc.getFontHeight(vf);
                        chosen = vf;
                    } else {
                        size = size - 2;
                    }
                }
            } catch (e) {
                chosen = null;
            }
        }
        if (chosen == null) {
            var fonts = [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD];
            chosen = Graphics.FONT_NUMBER_MILD;
            for (var i = 0; i < fonts.size(); i++) {
                if (dc.getTextWidthInPixels("23:59", fonts[i]) <= target) {
                    chosen = fonts[i];
                    break;
                }
            }
        }
        _timeFont = chosen;

        // AM / PM: the largest text font no taller than 8% of the screen.
        var ampmFonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        _ampmFont = Graphics.FONT_XTINY;
        for (var j = 0; j < ampmFonts.size(); j++) {
            if (dc.getFontHeight(ampmFonts[j]) <= 0.08 * _w) {
                _ampmFont = ampmFonts[j];
                break;
            }
        }
    }

    function fitFont(dc, text, fonts, maxW) {
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels(text, fonts[i]) <= maxW) {
                return fonts[i];
            }
        }
        return fonts[fonts.size() - 1];
    }

    function polyline(dc, pts) {
        for (var i = 0; i < pts.size() - 1; i++) {
            dc.drawLine(p(pts[i][0]), p(pts[i][1]), p(pts[i + 1][0]), p(pts[i + 1][1]));
        }
    }

    function p(f) {
        return (f * _w).toNumber();
    }

    function imax(a, b) {
        return a > b ? a : b;
    }

    function clamp01(v) {
        if (v < 0) {
            return 0.0;
        }
        if (v > 1) {
            return 1.0;
        }
        return v.toFloat();
    }
}
