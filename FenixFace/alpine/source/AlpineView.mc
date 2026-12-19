import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// Alpine: the date at the top with the weather under it, inside the steps arc;
// big two-weight time; two flat gauge bars each named by its icon; one row of
// three data slots (heart rate, steps, notifications by default) spread to the
// dial's edge; and the battery arc at the bottom with the battery cell and its
// % inside it.
// Slots: 1-3 = the row.
class AlpineView extends FaceBase {

    function initialize() {
        FaceBase.initialize(3);
    }

    function drawFace(dc as Dc) as Void {
        var ds = System.getDeviceSettings();
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var cc = Weather.getCurrentConditions();

        drawTopArc(dc, -1, ds);
        drawDate(dc, _cx, sc(70), info);
        var ww = drawWeather(dc, 0, 0, ds, cc, true);
        drawWeather(dc, _cx - ww / 2, sc(118), ds, cc, false);

        drawTime(dc, _cx, sc(224), info, ds.is24Hour, _hourColor, _accent);
        drawAmPm(dc, sc(422), sc(224), info, ds.is24Hour);
        drawBluetooth(dc, sc(28), sc(224), ds);

        namedBar(dc, sc(58), sc(88), sc(300), sc(128), _gaugeL);
        namedBar(dc, sc(396), sc(238), sc(300), sc(128), _gaugeR);

        drawRow(dc, sc(352), [_slots[0], _slots[1], _slots[2]] as Array<Number>, ds, cc);
        drawBottomArc(dc);
        drawStatusLine(dc, sc(404), ds, false);
    }

    // A flat bar with its metric's icon at the outer end (ix), so it says what it measures
    private function namedBar(dc as Dc, ix as Number, x as Number, y as Number, w as Number, m as Number) as Void {
        if (m == Metric.OFF) {
            return;
        }
        var c = Metric.iconColor(m, _accent);
        Metric.drawIcon(dc, m, ix, y + sc(4), _k, c);
        drawBar(dc, x, y, w, sc(8), m, gaugeColor(m, c == Palette.SUBTLE ? Palette.BAR : c));
    }

    function drawAlwaysOn(dc as Dc) as Void {
        drawAlwaysOnAt(dc, sc(224), sc(70));
    }
}
