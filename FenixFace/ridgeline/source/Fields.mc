import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// Everything the face can show. Slots store these ids in Properties,
// so never renumber them; only append.
module Fields {

    const OFF = 0;
    const STEPS = 1;
    const CALORIES = 2;
    const INTENSITY = 3;
    const FLOORS = 4;
    const DISTANCE = 5;
    const HEART_RATE = 6;
    const BODY_BATTERY = 7;
    const STRESS = 8;
    const BATTERY = 9;
    const BATTERY_DAYS = 10;
    const NOTIFICATIONS = 11;
    const WEATHER = 12;
    const SUN = 13;
    const ALTITUDE = 14;
    const SOLAR = 15;

    var NAMES = [
        "Off", "Steps", "Calories", "Intensity min", "Floors", "Distance",
        "Heart rate", "Body Battery", "Stress", "Battery %", "Battery days",
        "Notifications", "Weather", "Sunrise/sunset", "Altitude", "Solar"
    ];

    // Picker order on the watch.
    var ALL = [
        OFF, HEART_RATE, BODY_BATTERY, STEPS, INTENSITY, CALORIES, STRESS,
        FLOORS, DISTANCE, BATTERY, BATTERY_DAYS, WEATHER, SUN, ALTITUDE,
        NOTIFICATIONS, SOLAR
    ];

    // Fields that have a history the graph slots can draw.
    var CHARTABLE = [OFF, HEART_RATE, BODY_BATTERY, STRESS, STEPS, ALTITUDE];

    var _sun = null;
    var _sunAt = -100000;

    function name(id) {
        if (id >= 0 && id < NAMES.size()) {
            return NAMES[id];
        }
        return "?";
    }

    // Returns null for OFF, else { :text, :text2, :icon, :frac }.
    // :frac (0..1 or null) fills gauges and rings; :text2 is drawn after
    // the icon (sunrise/sunset uses it).
    function get(id) {
        if (id == OFF) {
            return null;
        }
        var am = ActivityMonitor.getInfo();

        if (id == STEPS) {
            return field(big(am.steps), STEPS, ratio(am.steps, am.stepGoal));
        }
        if (id == CALORIES) {
            return field(big(am.calories), CALORIES, null);
        }
        if (id == INTENSITY) {
            var mins = null;
            var week = am.activeMinutesWeek;
            if (week != null) {
                mins = week.total;
            }
            return field(num(mins), INTENSITY, ratio(mins, am.activeMinutesWeekGoal));
        }
        if (id == FLOORS) {
            return field(num(am.floorsClimbed), FLOORS, ratio(am.floorsClimbed, am.floorsClimbedGoal));
        }
        if (id == DISTANCE) {
            var cm = am.distance;
            if (cm == null) {
                return field("--", DISTANCE, null);
            }
            var d = statute(:distance) ? cm / 160934.4 : cm / 100000.0;
            return field(d.format("%.1f"), DISTANCE, null);
        }
        if (id == HEART_RATE) {
            var hr = heartRate();
            var hrFrac = null;
            if (hr != null) {
                hrFrac = (hr - 40) / 140.0;
            }
            return field(num(hr), HEART_RATE, hrFrac);
        }
        if (id == BODY_BATTERY || id == STRESS) {
            var v = latest(id);
            var vFrac = null;
            if (v != null) {
                vFrac = v / 100.0;
            }
            return field(num(v), id, vFrac);
        }
        if (id == BATTERY || id == BATTERY_DAYS) {
            var stats = System.getSystemStats();
            var pct = stats.battery;
            var text = pct.toNumber().format("%d") + "%";
            if (id == BATTERY_DAYS && (stats has :batteryInDays)) {
                var days = stats.batteryInDays;
                if (days != null) {
                    text = days.toNumber().format("%d") + "d";
                }
            }
            return field(text, BATTERY, pct / 100.0);
        }
        if (id == NOTIFICATIONS) {
            return field(num(System.getDeviceSettings().notificationCount), NOTIFICATIONS, null);
        }
        if (id == WEATHER) {
            var cc = conditions();
            var temp = null;
            if (cc != null) {
                temp = cc.temperature;
            }
            if (temp == null) {
                return field("--", Icons.SUN, null);
            }
            var c = temp.toFloat();
            var t = statute(:temperature) ? c * 1.8 + 32.0 : c;
            return field(Math.round(t).toNumber().format("%d") + "°", Icons.weather(cc.condition), null);
        }
        if (id == SUN) {
            var times = sunTimes();
            if (times == null) {
                return field("--", Icons.SUNRISE, null);
            }
            var now = Time.now().value();
            return {
                :text => clock(times[0]),
                :text2 => clock(times[1]),
                :icon => Icons.SUNRISE,
                :frac => ratio(now - times[0], times[1] - times[0])
            };
        }
        if (id == ALTITUDE) {
            var info = Activity.getActivityInfo();
            var m = null;
            if (info != null) {
                m = info.altitude;
            }
            if (m == null) {
                m = latest(ALTITUDE);
            }
            if (m == null) {
                return field("--", ALTITUDE, null);
            }
            var alt = statute(:elevation) ? m * 3.28084 : m;
            return field(alt.toNumber().format("%d"), ALTITUDE, null);
        }
        if (id == SOLAR) {
            var st = System.getSystemStats();
            var s = null;
            if (st has :solarIntensity) {
                s = st.solarIntensity;
            }
            if (s == null || s < 0) {
                return field("--", SOLAR, null);
            }
            return field(s.format("%d") + "%", SOLAR, s / 100.0);
        }
        return null;
    }

    // Graph data: `bars` values, oldest first, null where there is none.
    function history(id, bars) {
        if (id == STEPS) {
            return stepsByDay(bars);
        }
        var secs = 4 * 3600;
        if (id == BODY_BATTERY) {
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
            if (d != null && when != null && !(id == HEART_RATE && d <= 0)) {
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
        return { :text => text, :text2 => null, :icon => icon, :frac => frac };
    }

    function big(v) {
        if (v == null) {
            return "--";
        }
        if (v >= 10000) {
            return (v / 1000.0).format("%.1f") + "k";
        }
        return v.format("%d");
    }

    function num(v) {
        if (v == null) {
            return "--";
        }
        return Math.round(v).toNumber().format("%d");
    }

    function ratio(v, goal) {
        if (v == null || goal == null || goal <= 0) {
            return null;
        }
        return v.toFloat() / goal;
    }

    function statute(kind) {
        var ds = System.getDeviceSettings();
        if (kind == :distance) {
            return ds.distanceUnits == System.UNIT_STATUTE;
        }
        if (kind == :elevation) {
            return ds.elevationUnits == System.UNIT_STATUTE;
        }
        return ds.temperatureUnits == System.UNIT_STATUTE;
    }

    function clock(epoch) {
        var info = Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT);
        var h = info.hour;
        var m = info.min;
        if (System.getDeviceSettings().is24Hour) {
            return h.format("%02d") + ":" + m.format("%02d");
        }
        var suffix = h < 12 ? "a" : "p";
        h = h % 12;
        if (h == 0) {
            h = 12;
        }
        return h.format("%d") + ":" + m.format("%02d") + suffix;
    }

    function heartRate() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return sample.heartRate;
            }
        }
        return null;
    }

    function latest(id) {
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        var it = null;
        if (id == BODY_BATTERY && (SensorHistory has :getBodyBatteryHistory)) {
            it = SensorHistory.getBodyBatteryHistory({ :period => 1 });
        } else if (id == STRESS && (SensorHistory has :getStressHistory)) {
            it = SensorHistory.getStressHistory({ :period => 1 });
        } else if (id == ALTITUDE && (SensorHistory has :getElevationHistory)) {
            it = SensorHistory.getElevationHistory({ :period => 1 });
        }
        if (it == null) {
            return null;
        }
        var sample = it.next();
        if (sample == null) {
            return null;
        }
        return sample.data;
    }

    function recent(id, period) {
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        if (id == HEART_RATE && (SensorHistory has :getHeartRateHistory)) {
            return SensorHistory.getHeartRateHistory({ :period => period, :order => SensorHistory.ORDER_NEWEST_FIRST });
        }
        if (id == BODY_BATTERY && (SensorHistory has :getBodyBatteryHistory)) {
            return SensorHistory.getBodyBatteryHistory({ :period => period, :order => SensorHistory.ORDER_NEWEST_FIRST });
        }
        if (id == STRESS && (SensorHistory has :getStressHistory)) {
            return SensorHistory.getStressHistory({ :period => period, :order => SensorHistory.ORDER_NEWEST_FIRST });
        }
        if (id == ALTITUDE && (SensorHistory has :getElevationHistory)) {
            return SensorHistory.getElevationHistory({ :period => period, :order => SensorHistory.ORDER_NEWEST_FIRST });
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

    function conditions() {
        if (!(Toybox has :Weather)) {
            return null;
        }
        return Weather.getCurrentConditions();
    }

    function location() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentLocation != null) {
            return info.currentLocation;
        }
        var cc = conditions();
        if (cc != null) {
            return cc.observationLocationPosition;
        }
        return null;
    }

    // [sunriseEpoch, sunsetEpoch] for today, recomputed every 30 minutes.
    function sunTimes() {
        var now = Time.now();
        if (now.value() - _sunAt < (_sun == null ? 300 : 1800)) {
            return _sun;
        }
        _sunAt = now.value();
        if (!(Toybox has :Weather) || !(Weather has :getSunrise)) {
            return null;
        }
        var loc = location();
        if (loc == null) {
            return null;
        }
        var rise = Weather.getSunrise(loc, now);
        var sunset = Weather.getSunset(loc, now);
        if (rise == null || sunset == null) {
            return null;
        }
        _sun = [rise.value(), sunset.value()];
        return _sun;
    }
}
