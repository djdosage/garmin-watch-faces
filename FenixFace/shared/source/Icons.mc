import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Every face's icons, centred on (x, y), from the shared icon fonts that
// tools/make_icon_font.py builds from Google's Material Symbols: anti-aliased
// and coloured like text, so each element's colour choice still applies.
//
// k is the size factor the faces have always passed (screen width / 454 times
// a face's own scale). It picks one of three font sizes, so faces that draw
// smaller icons keep their proportions; a size's font is only loaded when a
// face first draws at that size.
module Icons {

    const T = Graphics.COLOR_TRANSPARENT;
    const C = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    // Kept for faces that set it; the font icons' cut-outs are see-through,
    // so whatever an icon sits on shows through them
    var bg as Number = Graphics.COLOR_BLACK;

    // Colour of clouds in the weather icons, or -1 for the icon's own colour
    var cloudInk as Number = -1;
    // falling rain and snow under the weather cloud (faces may theme these)
    var rainInk as Number = 0x4DA3FF;
    var snowInk as Number = 0xFFFFFF;

    // Screen width / 454 (FaceBase sets it), to turn k back into a face scale
    var screenK as Float = 1.0;

    var _small as WatchUi.FontResource? = null;
    var _medium as WatchUi.FontResource? = null;
    var _large as WatchUi.FontResource? = null;

    function R(v as Numeric, k as Float) as Number {
        return Math.round(v * k).toNumber();
    }

    function pen(dc as Graphics.Dc, w as Numeric, k as Float) as Void {
        var p = R(w, k);
        dc.setPenWidth(p < 1 ? 1 : p);
    }

    // The font for size factor k: boxes of 22, 26 or 30 px on the 454 px screen
    function font(k as Float) as WatchUi.FontResource {
        var box = 25.0 * k / screenK;
        if (box <= 24.0) {
            if (_small == null) {
                _small = WatchUi.loadResource(Rez.Fonts.IconsS) as WatchUi.FontResource;
            }
            return _small as WatchUi.FontResource;
        }
        if (box <= 28.0) {
            if (_medium == null) {
                _medium = WatchUi.loadResource(Rez.Fonts.IconsM) as WatchUi.FontResource;
            }
            return _medium as WatchUi.FontResource;
        }
        if (_large == null) {
            _large = WatchUi.loadResource(Rez.Fonts.Icons) as WatchUi.FontResource;
        }
        return _large as WatchUi.FontResource;
    }

    // One glyph of the icon font in colour c
    function glyph(dc as Graphics.Dc, ch as String, x as Number, y as Number, k as Float, c as Number) as Void {
        dc.setColor(c, T);
        dc.drawText(x, y, font(k), ch, C);
    }

    function heart(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "A", x, y, k, c);
    }

    // The flame, with a yellow core in the colourful theme
    function flame(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "B", x, y, k, c);
        if (Metric.theme == 0) {
            glyph(dc, "C", x, y, k, Palette.YELLOW);
        }
    }

    function bell(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "D", x, y, k, c);
    }

    function footprints(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "E", x, y, k, c);
    }

    // A flight of stairs (floors climbed)
    function stairs(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "F", x, y, k, c);
    }

    // Garmin's Body Battery figure: a person with a bolt in the chest
    function bodyBattery(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "G", x, y, k, c);
    }

    // A heartbeat line (stress)
    function stress(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "H", x, y, k, c);
    }

    function bluetooth(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "I", x, y, k, c);
    }

    // Bluetooth struck through: the phone isn't connected
    function bluetoothOff(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "J", x, y, k, c);
    }

    // The sun on the horizon (sunrise / sunset)
    function horizon(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "K", x, y, k, c);
    }

    // The sun (UV); r is kept from the old signature
    function sun(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number, r as Number) as Void {
        glyph(dc, "L", x, y, k, c);
    }

    function pin(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "X", x, y, k, c);
    }

    // A lightning bolt (intensity minutes)
    function bolt(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "Y", x, y, k, c);
    }

    function runner(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "Z", x, y, k, c);
    }

    function bike(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "a", x, y, k, c);
    }

    // Peaks (altitude)
    function mountain(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "b", x, y, k, c);
    }

    function calendar(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "c", x, y, k, c);
    }

    // A rising line (training status)
    function trend(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "d", x, y, k, c);
    }

    // Hourglass (recovery time)
    function hourglass(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number) as Void {
        glyph(dc, "e", x, y, k, c);
    }

    // The watch's battery: outline and fill both in c, filled to frac
    function battery(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number, frac as Float) as Void {
        batteryLevel(dc, x, y, font(k), c, c, frac);
    }

    // A battery from an icon font: the outline in line, then the fill glyph
    // for frac (in 5 % steps, U+0100 + n) in fill
    function batteryLevel(dc as Graphics.Dc, x as Number, y as Number, f as WatchUi.FontResource,
                          line as Number, fill as Number, frac as Float) as Void {
        dc.setColor(line, T);
        dc.drawText(x, y, f, "f", C);
        var n = Math.round((frac > 1.0 ? 1.0 : (frac < 0.0 ? 0.0 : frac)) * 20).toNumber();
        if (n > 0) {
            dc.setColor(fill, T);
            dc.drawText(x, y, f, (0x100 + n).toChar().toString(), C);
        }
    }

    // Garmin's conditions in eight pictures: 0 clear, 1 partly cloudy, 2 cloudy,
    // 3 rain, 4 snow, 5 storm, 6 wind, 7 fog. Suns in c, clouds in cloudInk
    // (when a face sets it), rain in rainInk and snow in snowInk under the cloud.
    function weather(dc as Graphics.Dc, x as Number, y as Number, k as Float, c as Number, kind as Number) as Void {
        var chars = ["L", "M", "N", "S", "T", "U", "V", "W"];
        var i = (kind >= 0 && kind < chars.size()) ? kind : 2;
        var cloud = cloudInk < 0 ? c : cloudInk;
        glyph(dc, chars[i] as String, x, y, k, i == 0 ? c : (i == 1 ? c : cloud));
        if (i == 1) {
            // partly cloudy: the sun in c, the cloud in front of it in the cloud colour
            glyph(dc, "g", x, y, k, cloud);
        } else if (i == 3) {
            glyph(dc, "h", x, y, k, Metric.themed(rainInk));
        } else if (i == 4) {
            glyph(dc, "i", x, y, k, Metric.themed(snowInk));
        }
    }
}
