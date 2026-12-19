import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Weather;

// What a slot can show. The values, goal progress and icons come from the
// shared Metric module (shared/source/Metric.mc), the same code every other
// face uses; slots store Metric ids in Properties. Ridgeline adds only its
// graph history, the battery in days, and solar intensity.
module Fields {

    const OFF = Metric.OFF;
    // Ridgeline's own, numbered clear of Metric's ids
    const BATTERY_DAYS = 100;
    const SOLAR = 101;

    // Picker order on the watch (and in the phone settings, tools/gen_resources.py)
    var ALL = [
        OFF, Metric.HEART, Metric.BODY_BATT, Metric.STRESS, Metric.STEPS, Metric.FLOORS,
        Metric.INTENSITY, Metric.ACTIVE_CAL, Metric.TOTAL_CAL, Metric.DISTANCE,
        Metric.NOTIFS, Metric.BATTERY, BATTERY_DAYS, Metric.WEATHER, Metric.SUN,
        Metric.UV, Metric.ALTITUDE, Metric.RUN_WEEK, Metric.BIKE_WEEK,
        Metric.NEXT_EVENT, Metric.TRAINING, Metric.RECOVERY, SOLAR
    ];
    var NAMES = [
        "Off", "Heart rate", "Body Battery", "Stress", "Steps", "Floors",
        "Intensity min", "Active calories", "Total calories", "Distance",
        "Notifications", "Battery %", "Battery days", "Weather", "Sunrise/sunset",
        "UV index", "Altitude", "Run this week", "Bike this week",
        "Next event", "Training status", "Recovery time", "Solar"
    ];

    // Fields that have a history the graph slots can draw
    var CHARTABLE = [OFF, Metric.BODY_BATT, Metric.STRESS, Metric.HEART, Metric.STEPS, Metric.ALTITUDE];

    function name(id) {
        for (var i = 0; i < ALL.size(); i++) {
            if (ALL[i] == id) {
                return NAMES[i];
            }
        }
        return "?";
    }

    // null for OFF, else { :text, :icon, :frac }. :frac (0..1 or null) fills
    // gauges and rings.
    function get(id) {
        if (id == OFF) {
            return null;
        }
        var ds = System.getDeviceSettings();
        if (id == BATTERY_DAYS) {
            Metric.batteryDays = true;
            var days = Metric.text(Metric.BATTERY, ds, null);
            Metric.batteryDays = false;
            return field(days, id, Metric.fraction(Metric.BATTERY));
        }
        if (id == SOLAR) {
            var st = System.getSystemStats();
            var s = (st has :solarIntensity) ? st.solarIntensity : null;
            if (s == null || s < 0) {
                return field("--", id, null);
            }
            return field(s.format("%d") + "%", id, s / 100.0);
        }
        var cc = null;
        if ((id == Metric.WEATHER || id == Metric.SUN) && (Toybox has :Weather)) {
            cc = Weather.getCurrentConditions();
        }
        var text = Metric.text(id, ds, cc);
        if (text == null) {
            if (id != Metric.NOTIFS) {
                return null;   // e.g. no calendar event coming up
            }
            text = "0";        // a fixed slot shouldn't vanish at zero
        }
        return field(text, id, Metric.fraction(id));
    }

    // ---- icons, sized to the numbers beside them ----

    // Ridgeline's icon font boxes, px on a 454 px screen (tools/make_icon_font.py
    // OWN_BOXES), small to large, and the k that makes the shared Icons.font
    // pick each one (it reads 25 * k / screenK against 24 and 28)
    var BOXES = [24.0, 32.0, 39.0];
    var BOX_K = [0.88, 1.04, 1.2];

    // How much of its box each shared glyph's ink fills, [width, height]
    // (measured from the generated fonts)
    function glyphInk(id) {
        if (id == Metric.HEART) { return [0.87, 0.74]; }
        if (id == Metric.ACTIVE_CAL || id == Metric.TOTAL_CAL) { return [0.68, 0.71]; }
        // the icon fonts also hold Crest's large bell under the same letter,
        // and the watch draws that one
        if (id == Metric.NOTIFS) { return [0.81, 1.0]; }
        if (id == Metric.STEPS) { return [0.87, 0.94]; }
        if (id == Metric.DISTANCE) { return [0.68, 0.84]; }
        if (id == Metric.FLOORS) { return [0.87, 0.61]; }
        if (id == Metric.INTENSITY || id == Metric.BODY_BATT) { return [0.61, 0.87]; }
        if (id == Metric.STRESS) { return [0.94, 0.68]; }
        if (id == Metric.BATTERY || id == BATTERY_DAYS) { return [0.94, 0.48]; }
        if (id == Metric.SUN) { return [0.87, 0.68]; }
        if (id == Metric.UV || id == SOLAR) { return [0.94, 0.94]; }
        if (id == Metric.RUN_WEEK || id == Metric.RECOVERY) { return [0.68, 0.88]; }
        if (id == Metric.BIKE_WEEK) { return [1.0, 0.68]; }
        if (id == Metric.ALTITUDE) { return [0.81, 0.45]; }
        if (id == Metric.NEXT_EVENT) { return [0.74, 0.87]; }
        if (id == Metric.TRAINING) { return [0.84, 0.48]; }
        return [0.9, 0.85];   // weather (varies with the conditions)
    }

    // The icon to draw beside numbers whose figures are cap px tall: its
    // longer side about as long as the figures (the heart a bit more).
    // Returns [k for drawIcon, its ink width in px].
    function iconFit(id, cap) {
        var ink = glyphInk(id);
        var longer = ink[0] > ink[1] ? ink[0] : ink[1];
        var want = cap * (id == Metric.HEART ? 1.2 : 1.05) / longer / Icons.screenK;
        var best = 0;
        for (var i = 1; i < BOXES.size(); i++) {
            if ((BOXES[i] - want).abs() < (BOXES[best] - want).abs()) {
                best = i;
            }
        }
        return [BOX_K[best] * Icons.screenK, BOXES[best] * Icons.screenK * ink[0]];
    }

    // The field's icon from the shared icon fonts, centred on (x, y), in
    // colour c, at the size iconFit chose (k)
    function drawIcon(dc, id, x, y, k, c) {
        if (id == BATTERY_DAYS) {
            Metric.drawIconIn(dc, Metric.BATTERY, x, y, k, c);
        } else if (id == SOLAR) {
            Icons.sun(dc, x, y, k, c, 4);
        } else {
            Metric.drawIconIn(dc, id, x, y, k, c);
        }
    }

    // Bar colour for a value in a graph: Body Battery and stress in Garmin's
    // level colours (Metric.levelInk), anything else in `other`
    function barColor(id, v, other) {
        if (id == Metric.BODY_BATT || id == Metric.STRESS) {
            return Metric.levelInk(id, v / 100.0);
        }
        return other;
    }

    // Graph data: `bars` values, oldest first, null where there is none.
    function history(id, bars) {
        if (id == Metric.STEPS) {
            return stepsByDay(bars);
        }
        var secs = 4 * 3600;
        if (id == Metric.BODY_BATT) {
            secs = 12 * 3600;
        }
        var it = recent(id, new Time.Duration(secs));
        if (it == null) {
            return null;
        }
        var sums = new [bars];
        var counts = new [bars];
        for (var i = 0; i < bars; i++) {
            sums[i] = 0.0;
            counts[i] = 0;
        }
        var start = Time.now().value() - secs;
        // Newest first, capped: a dense history (e.g. after a recorded
        // activity) must not trip the watchdog. Bucketing is by timestamp,
        // so the cap only ever drops the oldest samples.
        var sample = it.next();
        var seen = 0;
        while (sample != null && seen < 1000) {
            seen = seen + 1;
            var d = sample.data;
            var when = sample.when;
            if (d != null && when != null && !(id == Metric.HEART && d <= 0)) {
                var idx = (when.value() - start) * bars / secs;
                if (idx >= 0 && idx < bars) {
                    sums[idx] = sums[idx] + d;
                    counts[idx] = counts[idx] + 1;
                }
            }
            sample = it.next();
        }
        var out = new [bars];
        for (var j = 0; j < bars; j++) {
            if (counts[j] > 0) {
                out[j] = sums[j] / counts[j];
            }
        }
        return out;
    }

    // ---- helpers ----

    function field(text, icon, frac) {
        return { :text => text, :icon => icon, :frac => frac };
    }

    function recent(id, period) {
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        var opts = { :period => period, :order => SensorHistory.ORDER_NEWEST_FIRST };
        if (id == Metric.HEART && (SensorHistory has :getHeartRateHistory)) {
            return SensorHistory.getHeartRateHistory(opts);
        }
        if (id == Metric.BODY_BATT && (SensorHistory has :getBodyBatteryHistory)) {
            return SensorHistory.getBodyBatteryHistory(opts);
        }
        if (id == Metric.STRESS && (SensorHistory has :getStressHistory)) {
            return SensorHistory.getStressHistory(opts);
        }
        if (id == Metric.ALTITUDE && (SensorHistory has :getElevationHistory)) {
            return SensorHistory.getElevationHistory(opts);
        }
        return null;
    }

    // Last (bars - 1) days from the activity history, plus today.
    function stepsByDay(bars) {
        var out = new [bars];
        out[bars - 1] = ActivityMonitor.getInfo().steps;
        var past = ActivityMonitor.getHistory();
        if (past != null) {
            for (var i = 0; i < past.size() && i < bars - 1; i++) {
                out[bars - 2 - i] = past[i].steps;
            }
        }
        return out;
    }
}
