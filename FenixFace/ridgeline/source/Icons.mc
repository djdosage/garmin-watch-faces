import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Small vector icons, drawn in the current colour, centred on (x, y),
// roughly s pixels tall. Field ids double as icon ids.
module Icons {

    const SUN = 100;
    const PARTLY = 101;
    const CLOUD = 102;
    const RAIN = 103;
    const SNOW = 104;
    const STORM = 105;
    const SUNRISE = 106;

    var BOLT = [[0.12, -0.5], [-0.3, 0.06], [-0.02, 0.06], [-0.12, 0.5], [0.3, -0.08], [0.02, -0.08]];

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

    function draw(dc, id, x, y, s, frac) {
        var pen = s / 8;
        if (pen < 1) {
            pen = 1;
        }
        dc.setPenWidth(pen);

        if (id == Fields.STEPS) {
            dc.fillEllipse(x - s * 0.18, y + s * 0.1, s * 0.13, s * 0.27);
            dc.fillEllipse(x + s * 0.18, y - s * 0.1, s * 0.13, s * 0.27);
        } else if (id == Fields.CALORIES) {
            poly(dc, x, y, s, [[0.0, -0.5], [0.22, -0.18], [0.34, 0.1], [0.3, 0.32], [0.14, 0.48],
                    [-0.14, 0.48], [-0.3, 0.32], [-0.34, 0.1], [-0.2, -0.12], [-0.06, 0.02]]);
        } else if (id == Fields.INTENSITY) {
            poly(dc, x, y, s, BOLT);
        } else if (id == Fields.FLOORS) {
            poly(dc, x, y, s, [[-0.45, 0.45], [-0.45, 0.18], [-0.15, 0.18], [-0.15, -0.1], [0.15, -0.1],
                    [0.15, -0.38], [0.45, -0.38], [0.45, 0.45]]);
        } else if (id == Fields.DISTANCE) {
            poly(dc, x, y, s, [[-0.45, -0.1], [0.08, -0.1], [0.08, -0.35], [0.48, 0.0], [0.08, 0.35],
                    [0.08, 0.1], [-0.45, 0.1]]);
        } else if (id == Fields.HEART_RATE) {
            dc.fillCircle(x - s * 0.22, y - s * 0.12, s * 0.24);
            dc.fillCircle(x + s * 0.22, y - s * 0.12, s * 0.24);
            dc.fillPolygon([[x - s * 0.45, y - s * 0.04], [x + s * 0.45, y - s * 0.04], [x, y + s * 0.45]]);
        } else if (id == Fields.BODY_BATTERY) {
            dc.drawRoundedRectangle(x - s * 0.28, y - s * 0.4, s * 0.56, s * 0.88, s * 0.1);
            dc.fillRectangle(x - s * 0.1, y - s * 0.5, s * 0.2, s * 0.1);
            poly(dc, x, y + s * 0.04, s * 0.55, BOLT);
        } else if (id == Fields.STRESS) {
            lines(dc, x, y, s, [[-0.48, 0.0], [-0.3, -0.3], [-0.1, 0.3], [0.1, -0.3], [0.3, 0.3], [0.48, 0.0]]);
        } else if (id == Fields.BATTERY || id == Fields.BATTERY_DAYS) {
            battery(dc, x, y, s, frac, pen);
        } else if (id == Fields.NOTIFICATIONS) {
            poly(dc, x, y, s, [[-0.38, 0.28], [-0.26, 0.14], [-0.26, -0.12], [-0.12, -0.34], [0.12, -0.34],
                    [0.26, -0.12], [0.26, 0.14], [0.38, 0.28]]);
            dc.fillCircle(x, y + s * 0.38, s * 0.1);
        } else if (id == Fields.ALTITUDE) {
            poly(dc, x, y, s, [[-0.5, 0.38], [-0.12, -0.36], [0.08, -0.04], [0.2, -0.2], [0.5, 0.38]]);
        } else if (id == SUN || id == Fields.SOLAR) {
            sun(dc, x, y, s);
        } else if (id == PARTLY) {
            sun(dc, x + s * 0.18, y - s * 0.16, s * 0.65);
            cloud(dc, x - s * 0.06, y + s * 0.06, s * 0.85);
        } else if (id == CLOUD) {
            cloud(dc, x, y, s);
        } else if (id == RAIN) {
            cloud(dc, x, y - s * 0.15, s * 0.9);
            for (var i = 0; i < 3; i++) {
                var rx = x - s * 0.22 + i * s * 0.22;
                dc.drawLine(rx, y + s * 0.22, rx - s * 0.06, y + s * 0.45);
            }
        } else if (id == SNOW) {
            cloud(dc, x, y - s * 0.15, s * 0.9);
            for (var j = 0; j < 3; j++) {
                dc.fillCircle(x - s * 0.22 + j * s * 0.22, y + s * 0.36, s * 0.06);
            }
        } else if (id == STORM) {
            cloud(dc, x, y - s * 0.15, s * 0.9);
            poly(dc, x + s * 0.02, y + s * 0.3, s * 0.42, BOLT);
        } else if (id == SUNRISE) {
            sunrise(dc, x, y, s);
        }
        dc.setPenWidth(1);
    }

    function sun(dc, x, y, s) {
        dc.fillCircle(x, y, s * 0.2);
        for (var i = 0; i < 8; i++) {
            var a = i * Math.PI / 4;
            dc.drawLine(x + Math.cos(a) * s * 0.3, y + Math.sin(a) * s * 0.3,
                        x + Math.cos(a) * s * 0.48, y + Math.sin(a) * s * 0.48);
        }
    }

    function cloud(dc, x, y, s) {
        dc.fillCircle(x - s * 0.16, y + s * 0.04, s * 0.19);
        dc.fillCircle(x + s * 0.1, y - s * 0.06, s * 0.26);
        dc.fillRoundedRectangle(x - s * 0.44, y + s * 0.02, s * 0.88, s * 0.26, s * 0.12);
    }

    function sunrise(dc, x, y, s) {
        var hy = y + s * 0.16;
        var r = s * 0.24;
        var pts = [];
        for (var i = 0; i <= 8; i++) {
            var a = Math.PI * i / 8;
            pts.add([x + r * Math.cos(a), hy - r * Math.sin(a)]);
        }
        dc.fillPolygon(pts);
        for (var k = 1; k < 6; k++) {
            var b = Math.PI * k / 6;
            dc.drawLine(x + Math.cos(b) * r * 1.35, hy - Math.sin(b) * r * 1.35,
                        x + Math.cos(b) * r * 1.9, hy - Math.sin(b) * r * 1.9);
        }
        dc.drawLine(x - s * 0.5, hy, x + s * 0.5, hy);
    }

    function battery(dc, x, y, s, frac, pen) {
        var bw = s * 0.82;
        var bh = s * 0.5;
        var bx = x - s * 0.46;
        var by = y - bh / 2;
        dc.drawRectangle(bx, by, bw, bh);
        dc.fillRectangle(bx + bw, y - s * 0.12, s * 0.1, s * 0.24);
        if (frac != null) {
            var f = frac;
            if (f > 1.0) {
                f = 1.0;
            }
            if (f > 0.0) {
                var inset = pen + 1;
                dc.fillRectangle(bx + inset, by + inset, (bw - 2 * inset) * f, bh - 2 * inset);
            }
        }
    }

    function poly(dc, x, y, s, pts) {
        var out = [];
        for (var i = 0; i < pts.size(); i++) {
            out.add([x + pts[i][0] * s, y + pts[i][1] * s]);
        }
        dc.fillPolygon(out);
    }

    function lines(dc, x, y, s, pts) {
        for (var i = 0; i < pts.size() - 1; i++) {
            dc.drawLine(x + pts[i][0] * s, y + pts[i][1] * s, x + pts[i + 1][0] * s, y + pts[i + 1][1] * s);
        }
    }
}
