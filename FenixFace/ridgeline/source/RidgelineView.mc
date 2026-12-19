import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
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

    const TIME_RIGHT_X = 0.595;   // right edge of the minutes (AM/PM fits before the ring)
    const TIME_Y = 0.505;
    const TIME_MAX_W = 0.565;     // widest time, "23:59"; the width sets the size
    const TIME_INK = 0.20;        // largest digit height tried
    const CAP_PER_SIZE = 0.65;    // Bionic Bold's figure height per font size
    const CAP_PER_ASCENT = 0.70;  // system text fonts: figure height per ascent

    // The time's colours, as on Titan: hours and colon in silver (a vertical
    // gradient, brightest a third of the way down), minutes white
    const SILVER_TOP = 0x958E84;
    const SILVER_HI = 0xDAD0C2;
    const SILVER_LOW = 0x5F5A54;
    const SILVER_HI_AT = 0.31;
    const AMPM_INK = 0xBBB2A6;
    const AOD_LEAD = 0x5E666E;    // always-on: hours and colon, dimmer than the minutes

    const RING_X = 0.835;
    const RING_Y = 0.53;
    const RING_R = 0.11;

    const DATE_X = 0.13;
    const DATE_Y = 0.665;
    const LABEL_X = 0.60;         // centred under the straight run of the date rule above
    const LABEL_Y = 0.675;
    const LABEL_W = 0.30;

    const CHART_TOP = 0.758;
    const CHART_BOTTOM = 0.845;
    const BOTTOM_Y = 0.905;

    var TOP_BRACKET = [[0.194, 0.205], [0.272, 0.268], [0.728, 0.268], [0.806, 0.205]];
    // The gauge arcs end this many degrees short of the bracket's outer
    // corners (136 and 44 degrees), leaving a gap as on the stock face.
    const GAUGE_GAP = 4;
    // Bends in the lines are rounded: cut this far back (fraction of the
    // width) along each side and joined with a curve of this many steps
    const CORNER = 0.022;
    const CORNER_STEPS = 6;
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
    var _timeCap = 0;   // figure height of the vector time font, 0 for a system font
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
        var outer = left ? 136 - GAUGE_GAP : 44 + GAUGE_GAP;   // where the fill starts
        if (left) {
            dc.drawArc(c, c, r, Graphics.ARC_COUNTER_CLOCKWISE, 92, outer);
        } else {
            dc.drawArc(c, c, r, Graphics.ARC_COUNTER_CLOCKWISE, outer, 88);
        }
        if (f != null && f[:frac] != null) {
            var span = (clamp01(f[:frac]) * (44 - GAUGE_GAP)).toNumber();
            if (span >= 1) {
                dc.setColor(arcInk(f), Graphics.COLOR_TRANSPARENT);
                if (left) {
                    dc.drawArc(c, c, r, Graphics.ARC_CLOCKWISE, outer, outer - span);
                } else {
                    dc.drawArc(c, c, r, Graphics.ARC_COUNTER_CLOCKWISE, outer, outer + span);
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
        if (f[:icon] == Metric.SUN) {
            fonts = [Graphics.FONT_XTINY];   // the sunrise/sunset time, kept small
        }
        var font = Graphics.FONT_XTINY;
        var cap = 0.0;
        var fit = null;
        var gap = 0;
        var total = 0;
        for (var i = 0; i < fonts.size(); i++) {
            font = fonts[i];
            cap = Graphics.getFontAscent(font) * CAP_PER_ASCENT;
            fit = Fields.iconFit(f[:icon], cap);
            gap = (cap * 0.3).toNumber();
            total = fit[1] + gap + dc.getTextWidthInPixels(f[:text], font);
            if (total <= maxW) {
                break;
            }
        }
        var cx = centered ? x - total / 2 : x;
        // the icon centred on the figures' middle, not on the font's box
        var asc = Graphics.getFontAscent(font);
        var iconY = y + (asc - Graphics.getFontDescent(font)) / 2 - cap / 2;
        Fields.drawIcon(dc, f[:icon], cx + fit[1] / 2, iconY, fit[0], ink(f));
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + fit[1] + gap, y, font, f[:text], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // A field's icon colour. The shared rules (Metric.iconColor): a coral
    // heart, a yellow sun for weather and sunrise/sunset, an orange flame, a
    // grey bell. As on Crest and Titan: steps, floors and intensity minutes
    // grey until the day's goal is met, then green; the watch battery green,
    // amber at 30 %, coral at 15 %; Body Battery and stress in Garmin's level
    // colours.
    function ink(f) {
        var m = f[:icon];
        if (isGoal(m)) {
            return goalMet(f) ? Metric.themed(Palette.GREEN) : Palette.SUBTLE;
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

    // A gauge arc's fill: light grey for a goal not yet met, else the icon's colour
    function arcInk(f) {
        if (isGoal(f[:icon]) && !goalMet(f)) {
            return Palette.BAR;
        }
        return ink(f);
    }

    function isGoal(m) {
        return m == Metric.STEPS || m == Metric.FLOORS || m == Metric.INTENSITY;
    }

    function goalMet(f) {
        return f[:frac] != null && f[:frac] >= 1.0;
    }

    // AMOLED always-on (once a minute): only the time and date, dimmed, in
    // their usual places. Everything moves up to 2 px each way, to a new spot
    // every minute, so no pixel stays lit for long. Well under 10% of pixels.
    function drawAlwaysOn(dc) {
        var ct = System.getClockTime();
        var dx = (ct.min % 5) - 2;
        var dy = ((ct.min / 5) % 5) - 2;
        drawClock(dc, ct, p(TIME_RIGHT_X) + dx, p(TIME_Y) + dy, true);
        drawDateAt(dc, p(DATE_X) + dx, p(DATE_Y) + dy, Graphics.COLOR_DK_GRAY);
    }

    function drawTime(dc) {
        drawClock(dc, System.getClockTime(), p(TIME_RIGHT_X), p(TIME_Y), false);
    }

    // "H:MM", its right edge at `right`: hours and colon in silver, minutes
    // white (dimmed when `dim`), then AM or PM (12-hour clock only) to its
    // right, top-aligned with the digits.
    function drawClock(dc, ct, right, y, dim) {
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
        var lead = hs + ":";
        var leadRight = right - dc.getTextWidthInPixels(ms, _timeFont);
        dc.setColor(dim ? Palette.AOD_HOURS : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(right, y, _timeFont, ms, just);
        if (dim) {
            dc.setColor(AOD_LEAD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leadRight, y, _timeFont, lead, just);
        } else if (_burnIn && _timeCap > 0) {
            silver(dc, leadRight, y, lead);
        } else {
            // 64-colour (MIP) screens: one flat silver; a gradient would band
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leadRight, y, _timeFont, lead, just);
        }
        if (!is24) {
            var th = dc.getFontHeight(_timeFont);
            var ah = dc.getFontHeight(_ampmFont);
            var ay = y - (th * 0.3).toNumber() + (ah * 0.3).toNumber();
            dc.setColor(dim ? Graphics.COLOR_DK_GRAY : AMPM_INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(right + p(0.018), ay, _ampmFont, ct.hour < 12 ? "AM" : "PM",
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Right-aligned text in Titan's silver: drawn once per 3 px strip over the
    // figures' height, each strip its own colour of the gradient.
    function silver(dc, right, y, s) {
        var asc = Graphics.getFontAscent(_timeFont);
        var desc = Graphics.getFontDescent(_timeFont);
        var baseline = y - (asc + desc) / 2 + asc;   // VCENTER centres ascent + descent
        var y0 = baseline - _timeCap - 1;
        var y1 = baseline + 1;
        var n = (y1 - y0) / 3;
        var just = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
        for (var i = 0; i < n; i++) {
            var a = y0 + (y1 - y0) * i / n;
            var b = y0 + (y1 - y0) * (i + 1) / n;
            var t = (i + 0.5) / n;
            var c = t < SILVER_HI_AT ? mix(SILVER_TOP, SILVER_HI, t / SILVER_HI_AT)
                                     : mix(SILVER_HI, SILVER_LOW, (t - SILVER_HI_AT) / (1.0 - SILVER_HI_AT));
            dc.setClip(0, a, _w, b - a);
            dc.setColor(c, Graphics.COLOR_TRANSPARENT);
            dc.drawText(right, y, _timeFont, s, just);
        }
        dc.clearClip();
    }

    function mix(a, b, t) {
        var r = ((a >> 16) & 0xFF) + ((((b >> 16) & 0xFF) - ((a >> 16) & 0xFF)) * t);
        var g = ((a >> 8) & 0xFF) + ((((b >> 8) & 0xFF) - ((a >> 8) & 0xFF)) * t);
        var bl = (a & 0xFF) + (((b & 0xFF) - (a & 0xFF)) * t);
        return (r.toNumber() << 16) | (g.toNumber() << 8) | bl.toNumber();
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
            dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
            if (span >= 359) {
                dc.drawCircle(x, y, r);
            } else if (span >= 1) {
                dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, 90, (450 - span) % 360);
            }
        }
        dc.setPenWidth(1);
        Fields.drawIcon(dc, f[:icon], x, y - (r * 0.36).toNumber(), Fields.iconFit(f[:icon], r * 0.55)[0], ink(f));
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
        _timeCap = 0;
        // The vector face Garmin's own number fonts are cut from, if present.
        if (Graphics has :getVectorFont) {
            try {
                var size = (TIME_INK * _w / CAP_PER_SIZE).toNumber();
                while (size > 20 && chosen == null) {
                    var vf = Graphics.getVectorFont({ :face => ["BionicBold", "BionicSemiBold"], :size => size });
                    if (vf == null) {
                        break;
                    }
                    if (dc.getTextWidthInPixels("23:59", vf) <= target) {
                        dc.getFontHeight(vf);
                        chosen = vf;
                        _timeCap = (size * CAP_PER_SIZE).toNumber();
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

    // A line through pts (fractions of the width) with each bend rounded:
    // the corner is cut CORNER back along both sides (at most half a side)
    // and joined with a curve that has the corner as its control point.
    function polyline(dc, pts) {
        var n = pts.size();
        var out = [[pts[0][0] * _w, pts[0][1] * _w]];
        for (var i = 1; i < n - 1; i++) {
            var ax = pts[i - 1][0] * _w;
            var ay = pts[i - 1][1] * _w;
            var bx = pts[i][0] * _w;
            var by = pts[i][1] * _w;
            var cx = pts[i + 1][0] * _w;
            var cy = pts[i + 1][1] * _w;
            var lab = Math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));
            var lbc = Math.sqrt((cx - bx) * (cx - bx) + (cy - by) * (cy - by));
            var d = CORNER * _w;
            if (d > lab / 2) {
                d = lab / 2;
            }
            if (d > lbc / 2) {
                d = lbc / 2;
            }
            var p1x = bx + (ax - bx) * d / lab;
            var p1y = by + (ay - by) * d / lab;
            var p2x = bx + (cx - bx) * d / lbc;
            var p2y = by + (cy - by) * d / lbc;
            for (var k = 0; k <= CORNER_STEPS; k++) {
                var t = k.toFloat() / CORNER_STEPS;
                var u = 1.0 - t;
                out.add([u * u * p1x + 2 * u * t * bx + t * t * p2x,
                          u * u * p1y + 2 * u * t * by + t * t * p2y]);
            }
        }
        out.add([pts[n - 1][0] * _w, pts[n - 1][1] * _w]);
        for (var j = 0; j < out.size() - 1; j++) {
            dc.drawLine(out[j][0], out[j][1], out[j + 1][0], out[j + 1][1]);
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
