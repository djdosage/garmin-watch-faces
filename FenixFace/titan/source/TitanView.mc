import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Titan: matched to a fēnix 9 Pro render (store/fenix/reference.png). A big
// square time in silver and white across the middle, between two steel bays
// that run edge to edge: the top bay holds three slots (the middle one in the
// big weather ring), the bottom bay two slots either side of a smaller ring.
// Round the outside of each corner slot runs a ticked gauge that follows the
// dial, then turns and runs flat along the bay's outer edge; it fills from
// the middle of the dial outwards with that slot's progress (steps to goal,
// floors to goal, Body Battery, stress). The date sits above, the battery and
// notifications below.
//
// Every position, size and colour was measured off the reference resampled to
// the 466 px screen (store/fenix/reference-466.png), so this face is laid out
// in 466 px units (u()) rather than the other faces' 454 px design.
//
// Everything that never changes (the ground, the bays with their chamfered
// edges, the raised box, the ring's well) is one dithered bitmap rendered by
// tools/make_titan_art.py from the same measurements; this draws what
// changes on top: the ticks, icons, values and the time.
//
// Slots: 1 top left, 2 top middle, 3 top right, 4 bottom left, 5 the ring,
// 6 bottom right.
class TitanView extends FaceKit {

    // ---- gauges and ring: their ticks are glyphs of the Ticks font, each
    // rendered anti-aliased at its place (tools/make_titan_ticks.py); the face
    // only picks each tick's colour
    private const LIT = 0xCEC5B7;           // lit ticks, dimming towards the flat end
    private const LIT_END = 0x989187;
    private const UNLIT = 0x4F4C46;

    // ---- the bottom ring (the heart rate and seconds)
    private const RING_X = 233;
    private const RING_Y = 342;
    private const RING_DISC = 45;           // its well, in the background
    private const RING_VALUE_Y = 332;
    private const RING_ICON_Y = 356;
    private const RING_ROOM = 35;           // the value stays inside this radius
    private const RING_TOP = 0xB3AB9F;
    private const RING_BOTTOM = 0x78736A;
    private const RING_UNLIT = 0x42403B;
    private const SNOW = 10;                // added to a weather tick's level when it's snow,
    private const SLEET = 20;               // or sleet, ice or rain and snow mixed

    // ---- the weather ring (the top middle slot)
    private const WX_X = 233;
    private const WX_Y = 115;
    private const WX_DISC = 49;
    private const WX_ICON_Y = 96;           // the rain icon's drops, the lowest, end 9 px above the value
    private const WX_VALUE_Y = 133;
    private const WX_ROOM = 40;

    // ---- ink
    // the palette is Garmin's "iron": a warm steel with a faint brown cast
    private const STEEL = 0xC5BDAF;         // icons, unless a slot has its own colour
    private const CLOUD = 0xE0D6C7;
    private const DATE_INK = 0xE2D8C9;
    private const WHITE = 0xFFFFFF;
    private const STATUS_INK = 0xF9EEDD;
    private const DIVIDER = 0x605B55;
    private const CELL_LINE = 0xC2BAAC;
    private const CELL_FILL = 0xCEC5B7;
    // the hours' silver: a highlight a third of the way down
    private const SILVER_TOP = 0x958E84;
    private const SILVER_HI = 0xDAD0C2;
    private const SILVER_LOW = 0x5F5A54;
    private const SILVER_HI_AT = 0.31;

    // ---- where things go (466 px units)
    // an 83 px cap, Garmin's proportions: the time's outer edges a little past
    // the outer ends of the gauges
    private const TIME_TOP = 185;
    private const TIME_BOTTOM = 268;
    private const TIME_TRAIL = 12.4;        // the gap after the last figure, in its advance
    private const AMPM_Y = 283;             // AM / PM: under the minutes, ending where they end
    private const AMPM_INK = 0xBBB2A6;
    private const DATE_Y = 34.5;
    private const SIDE_X = 112;             // the corner slots' centres: 112 and 466 - 112
    private const TOP_ICON_Y = 97;
    private const TOP_VALUE_Y = 132;
    private const LOW_VALUE_Y = 332.5;
    private const LOW_ICON_Y = 369.5;
    private const STATUS_Y = 431.5;

    private const ICON_K = 1.2;             // the large icon size
    private const CELL_K = 1.0;             // the battery cell (medium icons)
    private const BELL_K = 0.85;            // the bell (small icons)
    private const RING_ICON_K = 0.85;

    private var _fDate as WatchUi.FontResource;
    private var _fRing as WatchUi.FontResource;
    private var _art as WatchUi.BitmapResource?;
    private var _u as Float = 1.0;          // screen width / 466
    private var _hourStyle as Number = 0;
    private var _fTicks as WatchUi.FontResource;
    private var _fAmpm as WatchUi.FontResource;
    private var _ticks as Array<Array<String>> = [] as Array<Array<String>>;    // each gauge's glyphs
    private var _ringTicks as Array<String> = [] as Array<String>;
    private var _rainFrom as Number = 20;   // rain this likely or more lights the weather ring
    private var _wxTicks as Array<String> = [] as Array<String>;
    private var _rain as Array<Number> = [] as Array<Number>;  // each weather tick: 0 dark, 1 to 3 rain, SNOW or SLEET + 1 to 3
    private var _rainKey as Number = -1;    // the minute they were worked out for

    function initialize() {
        FaceKit.initialize(6);
        _fDate = WatchUi.loadResource(Rez.Fonts.Date) as WatchUi.FontResource;
        _fRing = WatchUi.loadResource(Rez.Fonts.Ring) as WatchUi.FontResource;
        _fTicks = WatchUi.loadResource(Rez.Fonts.Ticks) as WatchUi.FontResource;
        _fAmpm = WatchUi.loadResource(Rez.Fonts.Ampm) as WatchUi.FontResource;
        Icons.cloudInk = CLOUD;
    }

    function loadSettings() as Void {
        FaceKit.loadSettings();
        _hourStyle = prop("HourStyle", 0);
        var rf = prop("RainFrom", 0);
        _rainFrom = rf == 2 ? 50 : (rf == 1 ? 30 : 20);
        _rainKey = -1;
    }

    function onLayout(dc as Dc) as Void {
        FaceKit.onLayout(dc);
        _u = dc.getWidth() / 466.0;
        buildTicks();
        if (_art == null) {
            _art = WatchUi.loadResource(Rez.Drawables.Art) as WatchUi.BitmapResource;
        }
    }

    // ------------------------------------------------------------ geometry

    private function u(v as Numeric) as Number {
        return Math.round(v * _u).toNumber();
    }

    // The ticks' glyphs: U+0100 + 40 g + i for gauge g's tick i, U+0200 + j for the ring's
    private function buildTicks() as Void {
        var all = [] as Array<Array<String>>;
        for (var g = 0; g < 4; g++) {
            var row = [] as Array<String>;
            for (var i = 0; i < TITAN_GAUGE_XY[g].size() / 2; i++) {
                row.add((0x100 + 40 * g + i).toChar().toString());
            }
            all.add(row);
        }
        _ticks = all;
        var ring = [] as Array<String>;
        for (var j = 0; j < TITAN_RING_XY.size() / 2; j++) {
            ring.add((0x200 + j).toChar().toString());
        }
        _ringTicks = ring;
        var wx = [] as Array<String>;
        for (var j = 0; j < TITAN_WX_XY.size() / 2; j++) {
            wx.add((0x300 + j).toChar().toString());
        }
        _wxTicks = wx;
    }

    // ------------------------------------------------------------ the face

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();

        var art = _art;
        if (art != null) {
            dc.drawBitmap(0, 0, art);
        }
        gauge(dc, 0, 0);
        gauge(dc, 1, 2);
        gauge(dc, 2, 3);
        gauge(dc, 3, 5);
        ring(dc, 4, ds, cc);
        weatherRing(dc, 1, ds, cc);

        date(dc, info, 0, false);
        slot(dc, 0, SIDE_X, TOP_ICON_Y, TOP_VALUE_Y, ds, cc);
        slot(dc, 2, 466 - SIDE_X, TOP_ICON_Y, TOP_VALUE_Y, ds, cc);
        slot(dc, 3, SIDE_X, LOW_ICON_Y, LOW_VALUE_Y, ds, cc);
        slot(dc, 5, 466 - SIDE_X, LOW_ICON_Y, LOW_VALUE_Y, ds, cc);

        clock(dc, info, ds, 0, 0, false);
        status(dc, ds);
    }

    // Always-on and night mode: the dim time and date, drifting a little each minute
    function drawAlwaysOn(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dx = u((info.min % 5) - 2);
        var dy = u(((info.min / 5) % 5) - 2);
        if (_aodStyle <= 1) {
            date(dc, info, dy, true);
        }
        clock(dc, info, ds, dx, dy, true);
    }

    // ------------------------------------------------------------ gauges and ring

    // Gauge g (0 top left, 1 top right, 2 bottom left, 3 bottom right),
    // lit to the progress of the slot beside it
    private function gauge(dc as Dc, g as Number, slot as Number) as Void {
        var m = _slots[slot];
        var f = m == Metric.OFF ? null : Metric.fraction(m);
        var lit = 0;
        if (f != null) {
            lit = Math.round((f > 1.0 ? 1.0 : (f < 0.0 ? 0.0 : f)) * _ticks[g].size()).toNumber();
        }
        var own = slot < _slotInk.size() ? _slotInk[slot] : -1;
        var ticks = _ticks[g];
        var n = ticks.size();
        for (var i = 0; i < n; i++) {
            if (i < lit) {
                var c = own >= 0 ? own : LIT;
                dc.setColor(mix(c, own >= 0 ? mix(own, 0x000000, 0.3) : LIT_END, i.toFloat() / (n - 1)), T);
            } else {
                dc.setColor(UNLIT, T);
            }
            dc.drawText(TITAN_GAUGE_XY[g][2 * i], TITAN_GAUGE_XY[g][2 * i + 1], _fTicks, ticks[i], Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // The ticked ring in the bottom bay with its slot's value inside. For a
    // value with a level (Body Battery, say) it is lit to that level; else
    // (heart rate) it counts the seconds: lit clockwise from 12 o'clock up to
    // the current second, starting over each minute. The watch redraws every
    // second only while it is awake, and the dim always-on view has no ring.
    private function ring(dc as Dc, slot as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return;
        }
        var f = Metric.fraction(m);
        var count = _ringTicks.size();
        var lit = f == null ? System.getClockTime().sec + 1
                            : Math.round((f > 1.0 ? 1.0 : (f < 0.0 ? 0.0 : f)) * count).toNumber();
        ringTicks(dc, TITAN_RING_XY, _ringTicks, lit, slot);
        // the value, with its icon under it (a red heart for the heart rate)
        var s = value(m, ds, cc);
        centred(dc, u(RING_X), u(RING_VALUE_Y), ringFont(dc, s, 2, RING_VALUE_Y - RING_Y, RING_ROOM), s);
        Metric.drawIconIn(dc, m, u(RING_X), u(RING_ICON_Y), _k * RING_ICON_K, ink(slot));
        addZone(u(RING_X - RING_DISC), u(RING_Y - RING_DISC), u(RING_X + RING_DISC), u(RING_Y + RING_DISC), m);
    }

    // A ring's ticks (the bottom one's or the weather's) lit clockwise from 12
    // o'clock up to tick lit, lit from above: brightest at 12 o'clock, dimmest at 6
    private function ringTicks(dc as Dc, xy as Array<Number>, glyphs as Array<String>, lit as Number, slot as Number) as Void {
        var own = slot < _slotInk.size() ? _slotInk[slot] : -1;
        for (var i = 0; i < glyphs.size(); i++) {
            if (i < lit) {
                var up = (1.0 + Math.cos(Math.toRadians(6.0 * i))) / 2.0;
                dc.setColor(own >= 0 ? mix(mix(own, 0x000000, 0.35), own, up.toFloat())
                                     : mix(RING_BOTTOM, RING_TOP, up.toFloat()), T);
            } else {
                dc.setColor(RING_UNLIT, T);
            }
            dc.drawText(xy[2 * i], xy[2 * i + 1], _fTicks, glyphs[i], Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // The top middle slot (icon over value) in its ring of ticks. For the
    // weather the ring is the next 12 hours of rain and snow: the top is always now,
    // whatever the time, and each of its 60 ticks clockwise is 12 minutes
    // later (a quarter of the way round is 3 hours from now). A tick is lit
    // blue for rain, white for snow or violet for sleet and mixes, in one of
    // three strengths by its chance (possible from the cutoff set in the
    // settings, likely from 50 %, expected from 70 %); less likely hours stay
    // dark. For any other field the ring is lit to its level, as the bottom
    // ring is.
    private function weatherRing(dc as Dc, n as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var m = _slots[n];
        if (m == Metric.OFF) {
            return;
        }
        if (m == Metric.WEATHER) {
            rain(cc);
            var blue = Metric.themed(Palette.BLUE);
            var white = Metric.themed(WHITE);
            var violet = Metric.themed(Palette.VIOLET);
            for (var i = 0; i < _wxTicks.size(); i++) {
                var lv = i < _rain.size() ? _rain[i] : 0;
                var c = lv > SLEET ? violet : (lv > SNOW ? white : blue);
                lv = lv % SNOW;
                dc.setColor(lv == 3 ? c : (lv == 2 ? mix(RING_UNLIT, c, 0.7)
                    : (lv == 1 ? mix(RING_UNLIT, c, 0.42) : RING_UNLIT)), T);
                dc.drawText(TITAN_WX_XY[2 * i], TITAN_WX_XY[2 * i + 1], _fTicks, _wxTicks[i], Graphics.TEXT_JUSTIFY_LEFT);
            }
        } else {
            var f = Metric.fraction(m);
            ringTicks(dc, TITAN_WX_XY, _wxTicks,
                      f == null ? 0 : Math.round((f > 1.0 ? 1.0 : (f < 0.0 ? 0.0 : f)) * _wxTicks.size()).toNumber(), n);
        }
        var s = value(m, ds, cc);
        Metric.drawIconIn(dc, m, u(WX_X), u(WX_ICON_Y), _k * ICON_K, ink(n));
        centred(dc, u(WX_X), u(WX_VALUE_Y), ringFont(dc, s, 0, WX_VALUE_Y - WX_Y, WX_ROOM), s);
        addZone(u(WX_X - WX_DISC), u(WX_Y - WX_DISC), u(WX_X + WX_DISC), u(WX_Y + WX_DISC),
                m == Metric.WEATHER ? ZONE_WEATHER : m);
    }

    // The largest font, from size number first down, in which a ring's value
    // stays inside radius room when it is centred dy below the ring's centre
    // (so "102°" or "15.3mi" doesn't run into the ticks)
    private function ringFont(dc as Dc, s as String, first as Number, dy as Number, room as Number) as WatchUi.FontResource {
        var fonts = [_fRing, _fDate, _fData, _fSmall] as Array<WatchUi.FontResource>;
        var caps = [26, 22, 20, 15] as Array<Number>;       // their figures' heights
        var deg = s.find("°");
        var hang = deg != null && deg > 0 && deg == s.length() - 1;      // the degree sign hangs, as in centred()
        var body = hang ? s.substring(0, s.length() - 1) as String : s;
        var r2 = u(room) * u(room);
        for (var i = first; i < fonts.size() - 1; i++) {
            // the ink's furthest corners from the ring's centre (measured, as
            // fractions of the cap): the figures', then the degree sign's
            var cap = _u * caps[i];
            var half = dc.getTextWidthInPixels(body, fonts[i]) / 2.0;
            var x = half - 0.06 * cap;
            var y = u(dy).abs() + cap / 2;
            var fits = x * x + y * y <= r2;
            if (hang) {
                x = half + 0.42 * cap;
                y = (u(dy) - 0.6 * cap).abs();
                var y1 = (u(dy) - 0.3 * cap).abs();
                y = y > y1 ? y : y1;
                fits = fits && x * x + y * y <= r2;
            }
            if (fits) {
                return fonts[i];
            }
        }
        return _fSmall;
    }

    // Works out each tick's light for the rain ring from the hourly forecast
    // the phone sends, once a minute
    private function rain(cc as Weather.CurrentConditions?) as Void {
        var t0 = Time.now().value();
        if (t0 / 60 == _rainKey) {
            return;
        }
        _rainKey = t0 / 60;
        var hours = [] as Array<Weather.HourlyForecast>;
        if (Weather has :getHourlyForecast) {
            var h = Weather.getHourlyForecast();
            if (h != null) {
                hours = h;
            }
        }
        // each forecast hour's start, its chance of rain or snow, and which:
        // 0 for rain, SNOW or SLEET
        var starts = [] as Array<Number>;
        var chances = [] as Array<Number or Null>;
        var kinds = [] as Array<Number>;
        for (var j = 0; j < hours.size(); j++) {
            var ft = hours[j].forecastTime;
            if (ft != null) {
                starts.add(ft.value());
                chances.add(hours[j].precipitationChance);
                kinds.add(falling(hours[j].condition, hours[j].temperature));
            }
        }
        var now = cc != null ? cc.precipitationChance : null;
        var nowKind = cc != null ? falling(cc.condition, cc.temperature) : 0;
        // before the forecast's first hour (or with no forecast, for the next
        // hour) the chance now stands in
        var first = starts.size() > 0 ? starts[0] : t0 + 3600;

        // tick i is the 12 minutes that start i * 12 minutes from now
        var lv = [] as Array<Number>;
        for (var i = 0; i < 60; i++) {
            var t = t0 + (i * 12 + 6) * 60;
            var c = t < first ? now : null;
            var kind = nowKind;
            for (var j = 0; j < starts.size() && c == null && t >= first; j++) {
                if (t >= starts[j] && t < starts[j] + 3600) {
                    c = chances[j];
                    kind = kinds[j];
                }
            }
            lv.add(c == null || c < _rainFrom ? 0 : (c >= 70 ? 3 : (c >= 50 ? 2 : 1)) + kind);
        }
        _rain = lv;
    }

    // What would fall: SLEET when the forecast names sleet, hail, ice, freezing
    // rain or rain and snow together; SNOW when it names snow or flurries, or
    // names neither rain nor storm and it's freezing; else 0, rain
    private function falling(cond as Number?, celsius as Numeric?) as Number {
        if (cond != null && [7, 10, 18, 19, 21, 34, 44, 47, 49, 50, 51].indexOf(cond) >= 0) {
            return SLEET;
        }
        var kind = cond == null ? 2 : Metric.weatherKind(cond);
        return kind == 4 || (kind != 3 && kind != 5 && celsius != null && celsius.toFloat() <= 0.0) ? SNOW : 0;
    }

    // ------------------------------------------------------------ text

    // Bionic's figures sit a little low in their line, and the watch draws a
    // pixel or two lower again (both measured): lift them to centre on y
    protected function lift(font as WatchUi.FontResource) as Number {
        if (font == _fData) {
            return u(2);
        }
        if (font == _fSmall) {
            return u(3);
        }
        if (font == _fDate || font == _fRing) {
            return u(1.5);
        }
        return FaceKit.lift(font);
    }

    // A slot's icon colour: its own choice, else steel grey like the
    // reference, coloured only where the colour says something (as on Crest):
    // the weather in its own colours (a gold sun, a light cloud, blue rain), a
    // red heart, Body Battery by level (green, amber, coral), stress in
    // Garmin's bands (blue at rest, then yellow, orange, coral), and steps,
    // floors and intensity minutes green once the day's goal is met
    protected function ink(slot as Number) as Number {
        var c = slot < _slotInk.size() ? _slotInk[slot] : -1;
        if (c >= 0) {
            return c;
        }
        var m = _slots[slot];
        if (m == Metric.WEATHER) {
            return Metric.iconColor(Metric.WEATHER, _accent);
        }
        if (m == Metric.HEART) {
            return HEART_RED;
        }
        var f = Metric.fraction(m);
        if (f == null) {
            return STEEL;
        }
        if (m == Metric.BODY_BATT) {
            return Metric.themed(f > 0.50 ? Palette.GREEN : (f > 0.25 ? Palette.AMBER : Palette.CORAL));
        }
        if (m == Metric.STRESS) {
            return Metric.themed(f <= 0.25 ? Palette.BLUE : (f <= 0.50 ? Palette.YELLOW
                : (f <= 0.75 ? Palette.ORANGE : Palette.CORAL)));
        }
        if ((m == Metric.STEPS || m == Metric.FLOORS || m == Metric.INTENSITY) && f >= 1.0) {
            return Metric.themed(Palette.GREEN);
        }
        return STEEL;
    }

    // What a slot shows: every digit of the steps below 10,000 ("7300"), then "10.6k"
    private function value(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String {
        if (m == Metric.STEPS || m == Metric.ACTIVE_CAL || m == Metric.TOTAL_CAL) {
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
            var s = Metric.shortText(m, ds, cc);
            return s == null ? "--" : s;
        }
        return valueText(m, ds, cc);
    }

    // An icon and its value, centred on x
    private function slot(dc as Dc, slot as Number, x as Number, iconY as Numeric, valueY as Numeric,
                          ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return;
        }
        var cx = u(x);
        Metric.drawIconIn(dc, m, cx, u(iconY), _k * ICON_K, ink(slot));
        centred(dc, cx, u(valueY), _fData, value(m, ds, cc));
        var top = iconY < valueY ? iconY : valueY;
        var bottom = iconY < valueY ? valueY : iconY;
        addZone(cx - u(44), u(top - 20), cx + u(44), u(bottom + 16), m == Metric.WEATHER ? ZONE_WEATHER : m);
    }

    // A value in white centred on x; a temperature's figures are centred and
    // its degree sign hangs to their right, so "63°" doesn't sit left of centre
    private function centred(dc as Dc, x as Number, y as Number, font as WatchUi.FontResource, s as String) as Void {
        var n = s.length();
        var deg = s.find("°");
        if (n > 1 && deg != null && deg == n - 1) {
            var digits = s.substring(0, n - 1) as String;
            text(dc, x, y, font, digits, J_CENTER, WHITE);
            text(dc, x + (dc.getTextWidthInPixels(digits, font) + 1) / 2, y, font, "°", J_LEFT, WHITE);
            return;
        }
        text(dc, x, y, font, s, J_CENTER, WHITE);
    }

    // "FRI 18" over the top bay
    private function date(dc as Dc, info as Gregorian.Info, dy as Number, dim as Boolean) as Void {
        var s = (info.day_of_week as String).toUpper() + " " + info.day.toString();
        text(dc, _cx, u(DATE_Y) + dy, _fDate, s, J_CENTER, dim ? Palette.AOD_DATE : DATE_INK);
        var hw = dc.getTextWidthInPixels(s, _fDate) / 2 + u(10);
        addZone(_cx - hw, u(DATE_Y - 18), _cx + hw, u(DATE_Y + 18), ZONE_DATE);
    }

    // ------------------------------------------------------------ the time

    // "10:10" on one centred line, hours and colon in silver (or the hours
    // style's colour), minutes white. The figures are tabular, so the line is
    // centred on their cells, not their ink.
    private function clock(dc as Dc, info as Gregorian.Info, ds as System.DeviceSettings, dx as Number, dy as Number,
                           dim as Boolean) as Void {
        var h = clockHour(info.hour, ds);
        var hs = _leadingZero ? h.format("%02d") : h.toString();
        var ms = info.min.format("%02d");
        var wh = dc.getTextWidthInPixels(hs, _fHours);
        var wc = dc.getTextWidthInPixels(":", _fHours);
        var wm = dc.getTextWidthInPixels(ms, _fHours);
        var x0 = _cx + dx - (wh + wc + wm - u(TIME_TRAIL)) / 2;
        var y = u((TIME_TOP + TIME_BOTTOM) / 2.0) + dy;
        var lead = hs + ":";
        if (dim) {
            dc.setColor(_hourStyle == 2 ? _accentDim : 0x5E666E, T);
            dc.drawText(x0, y, _fHours, lead, J_LEFT);
            dc.setColor(Palette.AOD_HOURS, T);
            dc.drawText(x0 + wh + wc, y, _fHours, ms, J_LEFT);
            return;
        }
        if (_hourStyle == 0) {
            silver(dc, x0, y, lead);
        } else {
            dc.setColor(_hourStyle == 2 ? _accent : WHITE, T);
            dc.drawText(x0, y, _fHours, lead, J_LEFT);
        }
        dc.setColor(WHITE, T);
        dc.drawText(x0 + wh + wc, y, _fHours, ms, J_LEFT);
        if (!ds.is24Hour) {
            // small, right-aligned under the minutes' last figure
            dc.setColor(AMPM_INK, T);
            dc.drawText(x0 + wh + wc + wm - u(TIME_TRAIL), u(AMPM_Y), _fAmpm, info.hour < 12 ? "AM" : "PM", J_RIGHT);
        }
    }

    // Text in the hours' silver: drawn once per 3 px strip, each in its own
    // colour of the gradient (dark, a highlight a third of the way down, dark)
    private function silver(dc as Dc, x as Number, y as Number, s as String) as Void {
        var y0 = u(TIME_TOP) - 1;
        var y1 = u(TIME_BOTTOM) + 1;
        var w = dc.getWidth();
        var n = (y1 - y0) / 3;
        for (var i = 0; i < n; i++) {
            var a = y0 + (y1 - y0) * i / n;
            var b = y0 + (y1 - y0) * (i + 1) / n;
            var t = (i + 0.5) / n;
            var c = t < SILVER_HI_AT ? mix(SILVER_TOP, SILVER_HI, t / SILVER_HI_AT)
                                     : mix(SILVER_HI, SILVER_LOW, (t - SILVER_HI_AT) / (1.0 - SILVER_HI_AT));
            dc.setClip(0, a, w, b - a);
            dc.setColor(c, T);
            dc.drawText(x, y, _fHours, s, J_LEFT);
        }
        dc.clearClip();
    }

    // ------------------------------------------------------------ the bottom line

    // The battery (outlined cell and %) and, while notifications wait, a
    // divider then the bell and the count; the battery alone is centred
    private function status(dc as Dc, ds as System.DeviceSettings) as Void {
        var y = u(STATUS_Y);
        var t = Metric.text(Metric.BATTERY, ds, null) as String;
        var f = System.getSystemStats().battery / 100.0;
        var cell = Icons.font(_k * CELL_K);
        // the battery's level in the house colours: green, amber at 30 %, coral at 15 %
        var fill = Metric.themed(f <= 0.15 ? Palette.CORAL : (f <= 0.30 ? Palette.AMBER : Palette.GREEN));
        var tw = dc.getTextWidthInPixels(t, _fSmall);
        var gap = u(21.5);                       // cell centre to the text
        var n = ds.notificationCount;
        var right = 0;
        if (n > 0) {
            right = _cx - u(14);                 // the battery's text ends here
            dc.setColor(DIVIDER, T);
            dc.setPenWidth(u(2));
            dc.drawLine(_cx, u(415), _cx, u(447));
            dc.setPenWidth(1);
            Icons.bell(dc, u(258), y, _k * BELL_K, CELL_LINE);
            text(dc, u(278), y, _fSmall, n > 99 ? "99+" : n.toString(), J_LEFT, STATUS_INK);
            addZone(_cx, y - u(18), u(300), y + u(18), Metric.NOTIFS);
        } else {
            right = _cx + (tw + gap + u(13)) / 2;   // centred from the cell's left edge
        }
        Icons.batteryLevel(dc, right - tw - gap, y, cell, CELL_LINE, fill, f);
        text(dc, right, y, _fSmall, t, J_RIGHT, STATUS_INK);
        addZone(right - tw - gap - u(16), y - u(18), right + u(6), y + u(18), Metric.BATTERY);
    }
}
