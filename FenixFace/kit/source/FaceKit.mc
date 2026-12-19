import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;
import Toybox.Weather;

// Building blocks shared by the faces that are built as surfaces on the round
// dial (Strata, Massif, Meridian): shaded and bevelled panels, edge-to-edge
// stripes trimmed to the dial, gradient text, glows, per-element colours, and
// icon + value pairs set on a common baseline. As everywhere, positions are
// offsets from the centre on the 454 px design.
class FaceKit extends FaceBase {

    protected const T = Graphics.COLOR_TRANSPARENT;

    protected var _fTiny as WatchUi.FontResource;

    // Panel surface: a top-lit edge around a fill that darkens towards the bottom
    protected var _edgeTop as Number = 0x5C646E;
    protected var _edgeBottom as Number = 0x1E2227;
    // fills are true black (an AMOLED pixel that is off): only edges and lines carry the panels
    protected var _fillTop as Number = 0x000000;
    protected var _fillBottom as Number = 0x000000;
    protected var _panelFill as Number = 0x000000;      // the fill's middle, for cut-outs and flat parts
    protected var _panelLine as Number = 0x2E353D;      // hairlines on a panel
    protected var _valueInk as Number = Palette.TEXT;
    // Gradients and soft edges on AMOLED; flat fills on memory-in-pixel (64 colours)
    protected var _fine as Boolean = true;
    // What pair() draws its icons on (their cut-outs are painted in it)
    protected var _iconBg as Number = Graphics.COLOR_BLACK;
    // Each slot's own icon colour (SlotNColor), or -1 to follow the Data colours
    // theme; the same for the two gauges
    protected var _slotInk as Array<Number> = [] as Array<Number>;
    protected var _gaugeInkL as Number = -1;
    protected var _gaugeInkR as Number = -1;
    // When true, pair() sets its icon in a small tinted disc with a ring
    protected var _badge as Boolean = false;

    protected const HEART_RED = 0xEE3B3B;

    function initialize(slotCount as Number) {
        FaceBase.initialize(slotCount);
        _fTiny = WatchUi.loadResource(Rez.Fonts.Tiny) as WatchUi.FontResource;
        // weather icons in two tones: the sun in the icon's colour, the cloud light
        Icons.cloudInk = 0xB9C0C7;
        if (!_burnIn) {
            _fine = false;
            _edgeTop = Palette.MIP_TRACK;
            _edgeBottom = Palette.MIP_TRACK;
            _fillTop = Graphics.COLOR_BLACK;
            _fillBottom = Graphics.COLOR_BLACK;
            _panelFill = Graphics.COLOR_BLACK;
            _panelLine = Palette.MIP_TRACK;
        }
    }

    function loadSettings() as Void {
        FaceBase.loadSettings();
        var vc = prop("ValueColor", 1);
        _valueInk = vc == 0 ? mix(_accent, 0xFFFFFF, 0.6) : (vc == 2 ? _accent : Palette.TEXT);
        var inks = [] as Array<Number>;
        for (var i = 1; i <= _slotCount; i++) {
            inks.add(choice(prop("Slot" + i + "Color", 0)));
        }
        _slotInk = inks;
        _gaugeInkL = choice(prop("GaugeLeftColor", 0));
        _gaugeInkR = choice(prop("GaugeRightColor", 0));
    }

    // A colour setting's value as a colour: 0 is automatic (-1), 1 and up pick
    // from the accent colours
    private function choice(v as Number) as Number {
        return (v >= 1 && v <= Palette.ACCENTS.size()) ? Palette.ACCENTS[v - 1] as Number : -1;
    }

    // The colour of a slot's icon: its own choice, else the metric's colour in
    // the Data colours theme
    protected function ink(slot as Number) as Number {
        var c = slot < _slotInk.size() ? _slotInk[slot] : -1;
        if (c >= 0) {
            return c;
        }
        // these keep their own colour whatever the accent and theme: a red
        // heart, an orange flame for active calories
        var m = _slots[slot];
        if (m == Metric.HEART) {
            return HEART_RED;
        } else if (m == Metric.ACTIVE_CAL) {
            return Palette.ORANGE;
        } else if (m == Metric.BODY_BATT || m == Metric.STRESS) {
            // Body Battery and stress say how you're doing in Garmin's own
            // colours, the same on every face
            var f = Metric.fraction(m);
            if (f != null && Metric.theme != 2) {
                return Metric.levelInk(m, f);
            }
            return Metric.iconColor(m, _accent);
        }
        return Metric.iconColor(m, _accent);
    }

    // The lit colour of a gauge: its own choice, else the metric's level colour
    protected function gaugeInk(left as Boolean, m as Number, f as Float?) as Number {
        var c = left ? _gaugeInkL : _gaugeInkR;
        return c >= 0 ? c : levelColor(m, f);
    }

    // A slot's icon centred on (x, y)
    protected function icon(dc as Dc, slot as Number, x as Number, y as Number, k as Float) as Void {
        Icons.bg = _iconBg;
        Metric.drawIconIn(dc, _slots[slot], x, y, k, ink(slot));
        Icons.bg = Graphics.COLOR_BLACK;
    }

    // ------------------------------------------------------------ geometry

    protected function X(v as Numeric) as Number {
        return _cx + sc(v);
    }

    protected function Y(v as Numeric) as Number {
        return _cy + sc(v);
    }

    // Half the screen's width at height y, staying inset away from its edge
    protected function halfWidth(y as Numeric, inset as Numeric) as Number {
        var r = 227.0 - inset;
        var d = r * r - y * y;
        return d <= 0 ? 0 : Math.sqrt(d).toNumber();
    }

    // 12-hour or 24-hour hour, as the watch is set
    protected function clockHour(hour as Number, ds as System.DeviceSettings) as Number {
        if (ds.is24Hour) {
            return hour;
        }
        var h = hour % 12;
        return h == 0 ? 12 : h;
    }

    protected function edge() as Number {
        var e = sc(1.5);
        return e < 1 ? 1 : e;
    }

    // ------------------------------------------------------------ surfaces

    // A rounded rectangle (pixels) filled with a vertical gradient: the shape is
    // painted in horizontal strips, each clipped to its own rows
    protected function shade(dc as Dc, x as Number, y as Number, w as Number, h as Number, r as Number,
                             top as Number, bottom as Number) as Void {
        var n = _fine ? h / 5 : 1;
        if (n > 16) {
            n = 16;
        }
        if (n < 2) {
            // flat: on memory-in-pixel screens the top colour as it is (a blend dulls it there)
            dc.setColor(_fine ? mix(top, bottom, 0.5) : top, T);
            dc.fillRoundedRectangle(x, y, w, h, r);
            return;
        }
        for (var i = 0; i < n; i++) {
            var y0 = y + h * i / n;
            var y1 = y + h * (i + 1) / n;
            dc.setClip(x, y0, w, y1 - y0);
            dc.setColor(mix(top, bottom, i.toFloat() / (n - 1)), T);
            dc.fillRoundedRectangle(x, y, w, h, r);
        }
        dc.clearClip();
    }

    // A panel between the given edges (design offsets): bevelled edge, shaded fill
    protected function panel(dc as Dc, x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric, radius as Numeric) as Void {
        plate(dc, x0, y0, x1, y1, radius, _fillTop, _fillBottom);
    }

    // The same with its own fill colours (a darker plate for a "screen", say)
    protected function plate(dc as Dc, x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric, radius as Numeric,
                             top as Number, bottom as Number) as Void {
        var x = X(x0);
        var y = Y(y0);
        var w = X(x1) - x;
        var h = Y(y1) - y;
        var r = sc(radius);
        var e = edge();
        shade(dc, x, y, w, h, r, _edgeTop, _edgeBottom);
        shade(dc, x + e, y + e, w - 2 * e, h - 2 * e, r - e, top, bottom);
    }

    // A horizontal stripe of the screen from y0 to y1 (design offsets), edge to
    // edge, shaded from top to bottom. The round screen (or dialMask) trims its ends.
    protected function stripe(dc as Dc, y0 as Numeric, y1 as Numeric, top as Number, bottom as Number) as Void {
        var y = Y(y0);
        var h = Y(y1) - y;
        var w = dc.getWidth();
        var n = _fine ? h / 5 : 1;
        if (n > 24) {
            n = 24;
        }
        if (n < 2) {
            dc.setColor(mix(top, bottom, 0.5), T);
            dc.fillRectangle(0, y, w, h);
            return;
        }
        for (var i = 0; i < n; i++) {
            var a = y + h * i / n;
            dc.setColor(mix(top, bottom, i.toFloat() / (n - 1)), T);
            dc.fillRectangle(0, a, w, y + h * (i + 1) / n - a);
        }
    }

    // Paint everything outside a circle of radius r (design px) black, and draw a
    // thin ring just inside it: whatever was drawn edge to edge now ends on an
    // arc that runs parallel to the watch's bezel
    protected function dialMask(dc as Dc, r as Number, ring as Number) as Void {
        var outer = dc.getWidth();          // comfortably past the screen's corners
        var inner = sc(r);
        dc.setColor(Graphics.COLOR_BLACK, T);
        dc.setPenWidth(outer - inner);
        dc.drawCircle(_cx, _cy, (outer + inner) / 2);
        dc.setColor(ring, T);
        dc.setPenWidth(edge());
        dc.drawCircle(_cx, _cy, inner - 1);
        dc.setPenWidth(1);
    }

    // A soft round glow: colour at the centre fading to black at radius r
    protected function glow(dc as Dc, x as Number, y as Number, r as Number, color as Number) as Void {
        if (!_fine) {
            return;
        }
        var n = 24;
        for (var i = 0; i < n; i++) {
            var t = (i + 1).toFloat() / n;
            dc.setColor(mix(0x000000, color, t * Math.sqrt(t).toFloat()), T);
            dc.fillCircle(x, y, Math.round(r * (1.0 - i.toFloat() / n)).toNumber());
        }
    }

    // A small lit bar (an indicator light): the colour over a dimmer, larger halo
    protected function light(dc as Dc, x as Number, y as Number, w as Number, h as Number, color as Number) as Void {
        var g = sc(2);
        if (_fine) {
            dc.setColor(mix(color, 0x000000, 0.7), T);
            dc.fillRoundedRectangle(x - g, y - g, w + 2 * g, h + 2 * g, (w < h ? w : h) / 2 + g);
        }
        dc.setColor(color, T);
        if (w < 4 || h < 4) {
            // too thin to round: a rounded rectangle this small can vanish
            dc.fillRectangle(x, y, w < 2 ? 2 : w, h < 2 ? 2 : h);
        } else {
            dc.fillRoundedRectangle(x, y, w, h, (w < h ? w : h) / 2);
        }
    }

    // ------------------------------------------------------------ text

    // Digits and capitals sit a little below the middle of a font's line (the
    // line leaves room for taller letters). Lift text by this to centre them on y.
    protected function lift(font as WatchUi.FontResource) as Number {
        if (font == _fData) {
            return sc(2.5);
        }
        if (font == _fSmall) {
            return sc(1.5);
        }
        if (font == _fTiny) {
            return sc(1);
        }
        return 0;
    }

    // Text whose digits or capitals are centred on y. justify is J_LEFT, J_CENTER or J_RIGHT.
    protected function text(dc as Dc, x as Number, y as Number, font as WatchUi.FontResource, s as String,
                            justify as Number, color as Number) as Void {
        dc.setColor(color, T);
        dc.drawText(x, y - lift(font), font, s, justify);
    }

    // Text painted with a vertical gradient from c0 to c1 over the glyphs, which
    // reach half above and below y: drawn once per strip, clipped to that strip
    protected function gradText(dc as Dc, x as Number, y as Number, font as WatchUi.FontResource, s as String,
                                justify as Number, c0 as Number, c1 as Number, half as Number) as Void {
        if (!_fine) {
            dc.setColor(c0, T);
            dc.drawText(x, y, font, s, justify);
            return;
        }
        var n = 12;
        var w = dc.getWidth();
        for (var i = 0; i < n; i++) {
            var y0 = y - half - 2 + (2 * half + 4) * i / n;
            var y1 = y - half - 2 + (2 * half + 4) * (i + 1) / n;
            dc.setClip(0, y0, w, y1 - y0);
            dc.setColor(mix(c0, c1, i.toFloat() / (n - 1)), T);
            dc.drawText(x, y, font, s, justify);
        }
        dc.clearClip();
    }

    // A tiny label in a rounded outline, centred on (x, y). Returns its width.
    protected function tag(dc as Dc, x as Number, y as Number, s as String, ink as Number, line as Number) as Number {
        var w = dc.getTextWidthInPixels(s, _fTiny) + sc(14);
        var h = sc(22);
        dc.setColor(line, T);
        dc.setPenWidth(edge());
        dc.drawRoundedRectangle(x - w / 2, y - h / 2, w, h, sc(6));
        dc.setPenWidth(1);
        text(dc, x, y, _fTiny, s, J_CENTER, ink);
        return w;
    }

    // What a metric shows; never empty (0 notifications, "--" when there's no value)
    protected function valueText(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String {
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

    // Today's low and high, "52°/64°", or null when the watch has no forecast
    protected function hiLo(ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
        if (cc == null) {
            return null;
        }
        var lo = cc.lowTemperature;
        var hi = cc.highTemperature;
        if (lo == null || hi == null) {
            return null;
        }
        return Metric.temperature(lo, ds) + "/" + Metric.temperature(hi, ds);
    }

    // Short capital label for a metric, for places that name the value in words
    protected function label(m as Number) as String {
        var names = ["", "HR", "KCAL", "KCAL", "MSGS", "STEPS", "DIST", "FLOORS", "ACTIVE", "BODY", "STRESS",
                     "PWR", "SUN", "UV", "RUN", "BIKE", "ALT", "TEMP", "NEXT", "TRAINING", "RECOVERY"];
        return (m >= 0 && m < names.size()) ? names[m] as String : "";
    }

    // The unit that reads naturally after a metric's value; empty for most
    // (none for heart rate or calories: the heart and the flame already say it)
    protected function unit(m as Number) as String {
        if (m == Metric.INTENSITY) {
            return "MIN";
        }
        return "";
    }

    // A gauge metric's level as a whole percentage, "--" when it has none
    protected function percent(m as Number) as String {
        var f = Metric.fraction(m);
        if (f == null) {
            return "--";
        }
        return Math.round((f > 1.0 ? 1.0 : f) * 100).toNumber().toString();
    }

    // ------------------------------------------------------------ icon + value

    // A slot's icon, value and (optionally) unit on one line centred on y.
    // align: -1 the group starts at x, 0 it is centred on x, 1 it ends at x.
    // Returns its width; nothing is drawn for a slot set to Off.
    protected function pair(dc as Dc, x as Number, y as Number, slot as Number, withUnit as Boolean,
                            font as WatchUi.FontResource, align as Number, iconK as Float,
                            ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Number {
        var m = _slots[slot];
        if (m == Metric.OFF) {
            return 0;
        }
        return pairText(dc, x, y, slot, valueText(m, ds, cc), withUnit ? unit(m) : "", font, align, iconK);
    }

    // The same with the text given: icon, t, then u tiny on t's baseline
    protected function pairText(dc as Dc, x as Number, y as Number, slot as Number, t as String, u as String,
                                font as WatchUi.FontResource, align as Number, iconK as Float) as Number {
        var m = _slots[slot];
        var badge = _badge && m != Metric.WEATHER;
        var w = pairWidth(dc, t, u, font, iconK);
        var iw = iconWidth(iconK);
        var gap = sc(8);
        var x0 = align < 0 ? x : (align > 0 ? x - w : x - w / 2);
        var ix = x0 + iw / 2;
        var c = ink(slot);
        if (badge) {
            // the icon, smaller, on a disc tinted with its own colour
            var r = iw / 2;
            var fill = mix(c, 0x000000, 0.84);
            dc.setColor(mix(c, 0x000000, 0.4), T);
            dc.fillCircle(ix, y, r);
            dc.setColor(fill, T);
            dc.fillCircle(ix, y, r - edge());
            Icons.bg = fill;
            Metric.drawIconIn(dc, m, ix, y, _k * iconK * 0.72, c);
        } else {
            Icons.bg = _iconBg;
            Metric.drawIconIn(dc, m, ix, y, _k * iconK, c);
        }
        Icons.bg = Graphics.COLOR_BLACK;
        text(dc, x0 + iw + gap, y, font, t, J_LEFT, _valueInk);
        if (u.length() > 0) {
            var tx = x0 + iw + gap + dc.getTextWidthInPixels(t, font) + sc(5);
            text(dc, tx, y + (font == _fData ? sc(6) : sc(3)), _fTiny, u, J_LEFT, _muted);
        }
        addZone(x0 - sc(6), y - sc(18), x0 + w + sc(6), y + sc(18), m);
        return w;
    }

    private function iconWidth(iconK as Float) as Number {
        return sc((_badge ? 30 : 24) * iconK);
    }

    protected function pairWidth(dc as Dc, t as String, u as String, font as WatchUi.FontResource, iconK as Float) as Number {
        var w = iconWidth(iconK) + sc(8) + dc.getTextWidthInPixels(t, font);
        if (u.length() > 0) {
            w += sc(5) + dc.getTextWidthInPixels(u, _fTiny);
        }
        return w;
    }

    // A centred row of the given slots' pairs (slots set to Off are skipped). If
    // the row is wider than maxW it first drops the units, then drops to the
    // small font.
    protected function row(dc as Dc, y as Number, slots as Array<Number>, maxW as Number, big as Boolean,
                           units as Boolean, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as Void {
        var used = [] as Array<Number>;
        var texts = [] as Array<String>;
        for (var i = 0; i < slots.size(); i++) {
            var m = _slots[slots[i]];
            if (m != Metric.OFF) {
                used.add(slots[i]);
                texts.add(valueText(m, ds, cc));
            }
        }
        if (used.size() == 0) {
            return;
        }
        var font = big ? _fData : _fSmall;
        var iconK = big ? 1.0 : 0.85;
        var spacing = sc(big ? 26 : 20);
        var total = rowWidth(dc, used, texts, units, font, iconK, spacing);
        if (units && total > maxW) {
            units = false;
            total = rowWidth(dc, used, texts, units, font, iconK, spacing);
        }
        if (big && total > maxW) {
            font = _fSmall;
            iconK = 0.85;
            spacing = sc(20);
            total = rowWidth(dc, used, texts, units, font, iconK, spacing);
        }
        var x = _cx - total / 2;
        for (var i = 0; i < used.size(); i++) {
            x += pairText(dc, x, y, used[i], texts[i], units ? unit(_slots[used[i]]) : "", font, -1, iconK) + spacing;
        }
    }

    private function rowWidth(dc as Dc, used as Array<Number>, texts as Array<String>, units as Boolean,
                              font as WatchUi.FontResource, iconK as Float, spacing as Number) as Number {
        var total = spacing * (texts.size() - 1);
        for (var i = 0; i < texts.size(); i++) {
            total += pairWidth(dc, texts[i], units ? unit(_slots[used[i]]) : "", font, iconK);
        }
        return total;
    }

    // A tiny label followed by a percent sign in a colour of its own: "STEPS %"
    protected function percentLabel(dc as Dc, x as Number, y as Number, name as String, color as Number) as Void {
        var wl = dc.getTextWidthInPixels(name + " ", _fTiny);
        var x0 = x - (wl + dc.getTextWidthInPixels("%", _fTiny)) / 2;
        text(dc, x0, y, _fTiny, name, J_LEFT, _muted);
        text(dc, x0 + wl, y, _fTiny, "%", J_LEFT, color);
    }

    // Bluetooth rune: the accent while the phone is connected, struck through in coral when it isn't
    protected function phone(dc as Dc, x as Number, y as Number, k as Float, ds as System.DeviceSettings) as Void {
        if (ds.phoneConnected) {
            Icons.bluetooth(dc, x, y, k, Palette.BLUE);   // always blue
            return;
        }
        Icons.bluetoothOff(dc, x, y, k, Metric.themed(Palette.CORAL));
    }

    // ------------------------------------------------------------ colour

    // Lit colour of a gauge: in the colourful theme it turns amber, then coral, as
    // the value gets into a worrying range (low battery or Body Battery, high stress)
    protected function levelColor(m as Number, f as Float?) as Number {
        var base = Metric.iconColor(m, _accent);
        if (base == Palette.SUBTLE) {
            base = _accent;
        }
        if (f == null) {
            return base;
        }
        return Metric.statusColor(m, f, base);
    }

}
