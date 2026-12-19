import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// The face's icons, from the shared icon fonts, drawn in the current colour,
// centred on (x, y), roughly s pixels tall. Field ids double as icon ids.
module Icons {

    const SUN = 100;
    const PARTLY = 101;
    const CLOUD = 102;
    const RAIN = 103;
    const SNOW = 104;
    const STORM = 105;
    const SUNRISE = 106;

    // Weather.CONDITION_* values, grouped. Only picks the icon.
    function weather(cond) {
        if (cond == null || cond == 0 || cond == 22 || cond == 23 || cond == 40) {
            return SUN;
        }
        if (cond == 1 || cond == 52) {
            return PARTLY;
        }
        if (cond == 6 || cond == 12 || cond == 28 || cond == 32 || cond == 36 || cond == 41 || cond == 42) {
            return STORM;
        }
        if (cond == 4 || cond == 7 || cond == 16 || cond == 17 || cond == 18 || cond == 19 || cond == 21
                || cond == 34 || cond == 43 || cond == 44 || cond == 46 || cond == 47 || cond == 48
                || cond == 50 || cond == 51) {
            return SNOW;
        }
        if (cond == 3 || cond == 10 || cond == 11 || cond == 13 || cond == 14 || cond == 15 || cond == 24
                || cond == 25 || cond == 26 || cond == 27 || cond == 31 || cond == 45 || cond == 49) {
            return RAIN;
        }
        return CLOUD;
    }

    // Glyphs of the shared icon fonts (tools/make_icon_font.py, from Google's
    // Material Symbols): the same icons as the other faces. Drawn as text in
    // the colour already set, centred on (x, y), with ink about s px tall.
    function draw(dc, id, x, y, s, frac) {
        var f = font(s);
        var ch = null;
        var over = null;   // a second glyph drawn on top (a two-part icon)
        if (id == Fields.STEPS) {
            ch = "E";
        } else if (id == Fields.CALORIES) {
            ch = "B";
        } else if (id == Fields.INTENSITY) {
            ch = "Y";
        } else if (id == Fields.FLOORS) {
            ch = "F";
        } else if (id == Fields.DISTANCE) {
            ch = "X";
        } else if (id == Fields.HEART_RATE) {
            ch = "A";
        } else if (id == Fields.BODY_BATTERY) {
            ch = "G";
        } else if (id == Fields.STRESS) {
            ch = "H";
        } else if (id == Fields.BATTERY || id == Fields.BATTERY_DAYS) {
            // the outline, then its fill in 5 % steps (U+0100 + n)
            ch = "f";
            if (frac != null) {
                var v = frac > 1.0 ? 1.0 : (frac < 0.0 ? 0.0 : frac);
                var n = Math.round(v * 20).toNumber();
                if (n > 0) {
                    over = (0x100 + n).toChar().toString();
                }
            }
        } else if (id == Fields.NOTIFICATIONS) {
            ch = "D";
        } else if (id == Fields.ALTITUDE) {
            ch = "b";
        } else if (id == SUN || id == Fields.SOLAR) {
            ch = "L";
        } else if (id == PARTLY) {
            ch = "M";
            over = "g";
        } else if (id == CLOUD) {
            ch = "N";
        } else if (id == RAIN) {
            ch = "S";
            over = "h";
        } else if (id == SNOW) {
            ch = "T";
            over = "i";
        } else if (id == STORM) {
            ch = "U";
        } else if (id == SUNRISE) {
            ch = "K";
        }
        if (ch == null) {
            return;
        }
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.drawText(x, y, f, ch, just);
        if (over != null) {
            dc.drawText(x, y, f, over, just);
        }
    }

    var _fonts = [null, null, null];

    // The icon font for an icon about s px tall. The three fonts' boxes are
    // 22, 26 and 30 px on a 454 px screen, scaled to this one; an icon's ink
    // fills about 85 % of its box.
    function font(s) {
        var box = s / 0.85 * 454.0 / System.getDeviceSettings().screenWidth;
        var i = box <= 24.0 ? 0 : (box <= 28.0 ? 1 : 2);
        if (_fonts[i] == null) {
            var ids = [Rez.Fonts.IconsS, Rez.Fonts.IconsM, Rez.Fonts.Icons];
            _fonts[i] = WatchUi.loadResource(ids[i]);
        }
        return _fonts[i];
    }
}
