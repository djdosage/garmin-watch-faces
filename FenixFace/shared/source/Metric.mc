import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;

// Every piece of data a face can show in a slot, arc or bar.
// The numbers are stored in the settings, so never renumber them.
module Metric {

    const OFF = 0;
    const HEART = 1;
    const ACTIVE_CAL = 2;
    const TOTAL_CAL = 3;
    const NOTIFS = 4;
    const STEPS = 5;
    const DISTANCE = 6;
    const FLOORS = 7;
    const INTENSITY = 8;
    const BODY_BATT = 9;
    const STRESS = 10;
    const BATTERY = 11;
    const SUN = 12;
    const UV = 13;
    const RUN_WEEK = 14;
    const BIKE_WEEK = 15;
    const ALTITUDE = 16;
    const WEATHER = 17;
    const NEXT_EVENT = 18;
    const TRAINING = 19;
    const RECOVERY = 20;

    // Daily active-calorie goal for rings/bars (CalorieGoal setting)
    var calorieGoal as Number = 500;
    // Resting calories per day as Garmin Connect shows them (RestingCalories
    // setting), or 0 to estimate them from the user profile
    var restingPerDay as Number = 0;

    // Colour theme (Theme setting): 0 colourful, 1 accent colour only, 2 monochrome
    var theme as Number = 0;
    var accentColor as Number = 0x8FB5A3;
    // Battery as days left instead of % (BatteryDays setting)
    var batteryDays as Boolean = false;

    // A data colour after the theme is applied
    function themed(c as Number) as Number {
        if (theme == 1) {
            return accentColor;
        }
        if (theme == 2) {
            return Palette.BAR;
        }
        return c;
    }

    // ------------------------------------------------------------------ text

    // What the metric shows in a slot, or null to hide the slot
    // (notifications at 0 hide so the row re-centres).
    function text(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
        if (m == HEART) {
            return orDash(heartRate());
        } else if (m == ACTIVE_CAL) {
            var v = activeCalories();
            return v == null ? "--" : thousands(v);
        } else if (m == TOTAL_CAL) {
            var v = ActivityMonitor.getInfo().calories;
            return v == null ? "--" : thousands(v);
        } else if (m == NOTIFS) {
            return ds.notificationCount > 0 ? ds.notificationCount.toString() : null;
        } else if (m == STEPS) {
            var v = ActivityMonitor.getInfo().steps;
            return v == null ? "--" : thousands(v);
        } else if (m == DISTANCE) {
            var cm = ActivityMonitor.getInfo().distance;
            return cm == null ? "--" : distance(cm / 100.0, ds);
        } else if (m == FLOORS) {
            return orDash(ActivityMonitor.getInfo().floorsClimbed);
        } else if (m == INTENSITY) {
            return orDash(intensityWeek());
        } else if (m == BODY_BATT) {
            return orDash(bodyBattery());
        } else if (m == STRESS) {
            return orDash(stress());
        } else if (m == BATTERY) {
            var stats = System.getSystemStats();
            if (batteryDays && (stats has :batteryInDays)) {
                return Math.round(stats.batteryInDays).toNumber().toString() + "d";
            }
            return Math.round(stats.battery).toNumber().toString() + "%";
        } else if (m == SUN) {
            return nextSun(ds, cc);
        } else if (m == UV) {
            if (cc != null && (cc has :uvIndex)) {
                var u = cc.uvIndex;
                if (u != null) {
                    return Math.round(u).toNumber().toString();
                }
            }
            return "--";
        } else if (m == RUN_WEEK || m == BIKE_WEEK) {
            var meters = complicationNumber(m == RUN_WEEK
                ? Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE
                : Complications.COMPLICATION_TYPE_WEEKLY_BIKE_DISTANCE);
            return meters == null ? "--" : distance(meters.toFloat(), ds);
        } else if (m == NEXT_EVENT) {
            // Garmin only exposes the time of the next event (no title); hide when none
            try {
                var c = Complications.getComplication(new Complications.Id(Complications.COMPLICATION_TYPE_CALENDAR_EVENTS));
                var v = c.value;
                if (v instanceof String && v.length() > 0) {
                    return "Next " + v;
                }
            } catch (e) {
            }
            return null;
        } else if (m == TRAINING) {
            // Garmin's own wording ("Productive", "Maintaining"...), in capitals
            try {
                var c = Complications.getComplication(new Complications.Id(Complications.COMPLICATION_TYPE_TRAINING_STATUS));
                var v = c.value;
                if (v instanceof String && v.length() > 0) {
                    return v.toUpper();
                }
            } catch (e) {
            }
            return "--";
        } else if (m == RECOVERY) {
            var mins = complicationNumber(Complications.COMPLICATION_TYPE_RECOVERY_TIME);
            if (mins == null) {
                return "--";
            }
            var h = Math.ceil(mins.toFloat() / 60.0).toNumber();
            return h.toString() + "h";
        } else if (m == WEATHER) {
            var t = cc != null ? cc.temperature : null;
            return t == null ? "--°" : temperature(t, ds);
        } else if (m == ALTITUDE) {
            var info = Activity.getActivityInfo();
            var alt = info != null ? info.altitude : null;
            if (alt == null) {
                return "--";
            }
            if (ds.elevationUnits == System.UNIT_STATUTE) {
                return thousands(Math.round(alt * 3.28084).toNumber()) + "ft";
            }
            return thousands(Math.round(alt).toNumber()) + "m";
        }
        return null;
    }

    // ------------------------------------------------------------------ gauges

    // The colour that says how a level is doing, the same on every face:
    // Body Battery green above 50 %, amber above 25 %, coral below; stress in
    // Garmin's bands (blue resting, yellow low, orange medium, coral high);
    // the watch battery amber at 30 % and below, coral at 15 % and below.
    // Anything else keeps base.
    function statusColor(m as Number, f as Float?, base as Number) as Number {
        if (f == null) {
            return base;
        }
        if (m == BODY_BATT || m == STRESS) {
            // Garmin's colours in the colourful and accent themes alike; only
            // monochrome mutes them
            return theme == 2 ? themed(levelInk(m, f)) : levelInk(m, f);
        }
        if (m == BATTERY) {
            return f <= 0.15 ? themed(Palette.CORAL) : (f <= 0.30 ? themed(Palette.AMBER) : base);
        }
        return base;
    }

    // Body Battery's and stress's level colour in Garmin's own palette,
    // whatever the face's colour theme (only monochrome mutes it)
    function levelInk(m as Number, f as Float) as Number {
        if (m == BODY_BATT) {
            return f > 0.50 ? Palette.GREEN : (f > 0.25 ? Palette.AMBER : Palette.CORAL);
        }
        return f <= 0.25 ? Palette.BLUE : (f <= 0.50 ? Palette.YELLOW : (f <= 0.75 ? Palette.ORANGE : Palette.CORAL));
    }

    // 0..1 progress for arcs and bars, or null when there's no value
    function fraction(m as Number) as Float? {
        if (m == BATTERY) {
            return System.getSystemStats().battery / 100.0;
        } else if (m == BODY_BATT) {
            var v = bodyBattery();
            return v == null ? null : v / 100.0;
        } else if (m == STRESS) {
            var v = stress();
            return v == null ? null : v / 100.0;
        } else if (m == STEPS) {
            var am = ActivityMonitor.getInfo();
            return ratio(am.steps, am.stepGoal);
        } else if (m == FLOORS) {
            var am = ActivityMonitor.getInfo();
            return ratio(am.floorsClimbed, am.floorsClimbedGoal);
        } else if (m == INTENSITY) {
            return ratio(intensityWeek(), ActivityMonitor.getInfo().activeMinutesWeekGoal);
        } else if (m == ACTIVE_CAL) {
            return ratio(activeCalories(), calorieGoal);
        } else if (m == RECOVERY) {
            // hours of recovery left, out of Garmin's 96-hour maximum
            var mins = complicationNumber(Complications.COMPLICATION_TYPE_RECOVERY_TIME);
            return mins == null ? null : mins.toFloat() / (96.0 * 60.0);
        }
        return null;
    }

    // Compact value for small spaces like rings: "8.4k", "15.3" (no unit), "72"
    function shortText(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
        var n = null as Number?;
        if (m == STEPS) {
            n = ActivityMonitor.getInfo().steps;
        } else if (m == ACTIVE_CAL) {
            n = activeCalories();
        } else if (m == TOTAL_CAL) {
            n = ActivityMonitor.getInfo().calories;
        }
        if (n != null) {
            return n >= 1000 ? (n / 1000.0).format("%.1f") + "k" : n.toString();
        }
        var t = text(m, ds, cc);
        if (t != null && (m == DISTANCE || m == RUN_WEEK || m == BIKE_WEEK || m == ALTITUDE)) {
            // drop the unit
            var i = 0;
            while (i < t.length()) {
                var ch = t.substring(i, i + 1);
                if (ch == null || "0123456789.,-".find(ch) == null) {
                    break;
                }
                i++;
            }
            var num = t.substring(0, i);
            return num != null ? num : t;
        }
        return t;
    }

    // ------------------------------------------------------------------ icons

    function iconColor(m as Number, accent as Number) as Number {
        return themed(baseColor(m, accent));
    }

    function baseColor(m as Number, accent as Number) as Number {
        if (m == HEART) {
            return Palette.CORAL;
        } else if (m == ACTIVE_CAL || m == TOTAL_CAL) {
            return Palette.ORANGE;
        } else if (m == BODY_BATT) {
            return Palette.BLUE;
        } else if (m == STRESS || m == INTENSITY) {
            return Palette.AMBER;
        } else if (m == SUN || m == WEATHER) {
            return Palette.YELLOW;
        } else if (m == UV) {
            return Palette.VIOLET;
        } else if (m == TRAINING) {
            return Palette.GREEN;
        } else if (m == RECOVERY) {
            return Palette.BLUE;
        } else if (m == RUN_WEEK || m == BIKE_WEEK) {
            return accent;
        }
        return Palette.SUBTLE;
    }

    function drawIcon(dc as Graphics.Dc, m as Number, x as Number, y as Number, k as Float, accent as Number) as Void {
        drawIconIn(dc, m, x, y, k, iconColor(m, accent));
    }

    // The metric's icon in a colour of the caller's choosing
    function drawIconIn(dc as Graphics.Dc, m as Number, x as Number, y as Number, k as Float, c as Number) as Void {
        if (m == HEART) {
            Icons.heart(dc, x, y, k, c);
        } else if (m == ACTIVE_CAL || m == TOTAL_CAL) {
            Icons.flame(dc, x, y, k, c);
        } else if (m == NOTIFS) {
            Icons.bell(dc, x, y, k, c);
        } else if (m == STEPS) {
            Icons.footprints(dc, x, y, k, c);
        } else if (m == DISTANCE) {
            Icons.pin(dc, x, y, k, c);
        } else if (m == FLOORS) {
            Icons.stairs(dc, x, y, k, c);
        } else if (m == INTENSITY) {
            Icons.bolt(dc, x, y, k, c);
        } else if (m == BODY_BATT) {
            Icons.bodyBattery(dc, x, y, k, c);
        } else if (m == STRESS) {
            Icons.stress(dc, x, y, k, c);
        } else if (m == BATTERY) {
            Icons.battery(dc, x, y, k, c, System.getSystemStats().battery / 100.0);
        } else if (m == SUN) {
            Icons.horizon(dc, x, y, k, c);
        } else if (m == UV) {
            Icons.sun(dc, x, y, k, c, 4);
        } else if (m == RUN_WEEK) {
            Icons.runner(dc, x, y, k, c);
        } else if (m == BIKE_WEEK) {
            Icons.bike(dc, x, y, k, c);
        } else if (m == ALTITUDE) {
            Icons.mountain(dc, x, y, k, c);
        } else if (m == NEXT_EVENT) {
            Icons.calendar(dc, x, y, k, c);
        } else if (m == TRAINING) {
            Icons.trend(dc, x, y, k, c);
        } else if (m == RECOVERY) {
            Icons.hourglass(dc, x, y, k, c);
        } else if (m == WEATHER) {
            var cc = Weather.getCurrentConditions();
            var cond = cc != null ? cc.condition : null;
            Icons.weather(dc, x, y, k, c, cond != null ? weatherKind(cond) : 2);
        }
    }

    // Garmin page a touch-and-hold on this metric opens
    function complication(m as Number) as Complications.Type? {
        if (m == HEART) {
            return Complications.COMPLICATION_TYPE_HEART_RATE;
        } else if (m == ACTIVE_CAL || m == TOTAL_CAL) {
            return Complications.COMPLICATION_TYPE_CALORIES;
        } else if (m == NOTIFS) {
            return Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT;
        } else if (m == STEPS || m == DISTANCE) {
            return Complications.COMPLICATION_TYPE_STEPS;
        } else if (m == FLOORS) {
            return Complications.COMPLICATION_TYPE_FLOORS_CLIMBED;
        } else if (m == INTENSITY) {
            return Complications.COMPLICATION_TYPE_INTENSITY_MINUTES;
        } else if (m == BODY_BATT) {
            return Complications.COMPLICATION_TYPE_BODY_BATTERY;
        } else if (m == STRESS) {
            return Complications.COMPLICATION_TYPE_STRESS;
        } else if (m == BATTERY) {
            return Complications.COMPLICATION_TYPE_BATTERY;
        } else if (m == SUN) {
            return Complications.COMPLICATION_TYPE_SUNSET;
        } else if (m == UV || m == WEATHER) {
            return Complications.COMPLICATION_TYPE_CURRENT_WEATHER;
        } else if (m == NEXT_EVENT) {
            return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
        } else if (m == RUN_WEEK) {
            return Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE;
        } else if (m == BIKE_WEEK) {
            return Complications.COMPLICATION_TYPE_WEEKLY_BIKE_DISTANCE;
        } else if (m == ALTITUDE) {
            return Complications.COMPLICATION_TYPE_ALTITUDE;
        } else if (m == TRAINING) {
            return Complications.COMPLICATION_TYPE_TRAINING_STATUS;
        } else if (m == RECOVERY) {
            return Complications.COMPLICATION_TYPE_RECOVERY_TIME;
        }
        return null;
    }

    // ------------------------------------------------------------------ data

    function heartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null) {
            var hr = info.currentHeartRate;
            if (hr != null) {
                return hr;
            }
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (sample != null) {
                var v = sample.heartRate;
                if (v != null && v != ActivityMonitor.INVALID_HR_SAMPLE) {
                    return v;
                }
            }
        }
        return null;
    }

    // Garmin's own Body Battery complication first: it is the live value the
    // watch's widget shows. The sensor history is only written every so often,
    // so it can trail the real level by a while; it is the fallback.
    // Read once per redraw (FaceBase moves frame on each one), so the number,
    // the ring and the icon's colour can't come from two different readings
    var frame as Number = 0;
    var _bbFrame as Number = -1;
    var _bb as Number? = null;

    function bodyBattery() as Number? {
        if (_bbFrame != frame) {
            _bbFrame = frame;
            _bb = readBodyBattery();
        }
        return _bb;
    }

    function readBodyBattery() as Number? {
        var live = complicationNumber(Complications.COMPLICATION_TYPE_BODY_BATTERY);
        if (live != null) {
            return live.toNumber();
        }
        if ((Toybox has :SensorHistory) && (SensorHistory has :getBodyBatteryHistory)) {
            var sample = SensorHistory.getBodyBatteryHistory({
                :period => 1,
                :order => SensorHistory.ORDER_NEWEST_FIRST
            }).next();
            if (sample != null) {
                var d = sample.data;
                if (d != null) {
                    return d.toNumber();
                }
            }
        }
        return null;
    }

    // Stress the same way: Garmin's live complication first, then the current
    // score, then the history; read once per redraw
    var _stFrame as Number = -1;
    var _st as Number? = null;

    function stress() as Number? {
        if (_stFrame != frame) {
            _stFrame = frame;
            _st = readStress();
        }
        return _st;
    }

    function readStress() as Number? {
        var live = complicationNumber(Complications.COMPLICATION_TYPE_STRESS);
        if (live != null && live >= 0) {
            return live.toNumber();
        }
        var am = ActivityMonitor.getInfo();
        if (am has :stressScore) {
            var s = am.stressScore;
            if (s != null) {
                return s;
            }
        }
        if ((Toybox has :SensorHistory) && (SensorHistory has :getStressHistory)) {
            var sample = SensorHistory.getStressHistory({
                :period => 1,
                :order => SensorHistory.ORDER_NEWEST_FIRST
            }).next();
            if (sample != null) {
                var d = sample.data;
                if (d != null) {
                    return d.toNumber();
                }
            }
        }
        return null;
    }

    // Watch faces only get total calories, so active = total - resting so far today.
    // Resting uses the formula Connect IQ developers found matches Garmin's own
    // resting calories (per 24 h; weight kg, height cm), prorated by the minutes
    // since midnight. Mifflin-St Jeor (used before) reads ~300-400 kcal/day low,
    // which pushed the active number far too high.
    function activeCalories() as Number? {
        var total = ActivityMonitor.getInfo().calories;
        if (total == null) {
            return null;
        }
        var rest = restingCaloriesSoFar();
        if (rest == null) {
            return null;
        }
        var active = total - rest;
        return active < 0 ? 0 : active;
    }

    function restingCaloriesSoFar() as Number? {
        var clock = System.getClockTime();
        var mins = clock.hour * 60 + clock.min;
        if (restingPerDay > 0) {
            // Garmin's own figure, spread evenly over the day as Garmin does
            return Math.round(restingPerDay * mins / 1440.0).toNumber();
        }
        var p = UserProfile.getProfile();
        var weight = p.weight;      // grams
        var height = p.height;      // cm
        var birthYear = p.birthYear;
        if (weight == null || height == null || birthYear == null) {
            return null;
        }
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var age = now.year - birthYear;
        var perDay = (p.gender == UserProfile.GENDER_FEMALE ? -197.6 : 5.2)
            - 6.116 * age + 7.628 * height + 12.2 * (weight / 1000.0);
        var minutes = now.hour * 60 + now.min;
        return Math.round(perDay * minutes / 1440.0).toNumber();
    }

    function intensityWeek() as Number? {
        var am = ActivityMonitor.getInfo();
        var w = am.activeMinutesWeek;
        return w != null ? w.total : null;
    }

    // Current value of one of Garmin's own complications, as a number
    function complicationNumber(t as Complications.Type) as Numeric? {
        try {
            var c = Complications.getComplication(new Complications.Id(t));
            var v = c.value;
            if (v instanceof Number || v instanceof Float || v instanceof Long || v instanceof Double) {
                return v;
            }
        } catch (e) {
            // not available on this watch
        }
        return null;
    }

    // Whether the sun event sunSeconds() last found is a sunset
    var sunIsSet as Boolean = true;

    // Seconds after local midnight of whichever of sunrise / sunset comes next,
    // or null. Garmin's own sunrise and sunset (worked out on the watch from
    // its last position) come first; the location of the weather report is
    // only a fallback, because watch faces often don't get one.
    function sunSeconds(cc as Weather.CurrentConditions?) as Number? {
        var c = System.getClockTime();
        var now = c.hour * 3600 + c.min * 60 + c.sec;
        var rise = complicationNumber(Complications.COMPLICATION_TYPE_SUNRISE);
        var set = complicationNumber(Complications.COMPLICATION_TYPE_SUNSET);
        if (rise == null && set == null) {
            var loc = cc != null ? cc.observationLocationPosition : null;
            if (loc != null) {
                var today = Time.today();
                var r = Weather.getSunrise(loc, today);
                var s = Weather.getSunset(loc, today);
                rise = r != null ? r.value() - today.value() : null;
                set = s != null ? s.value() - today.value() : null;
            }
        }
        if (rise != null && now < rise) {
            sunIsSet = false;
            return rise.toNumber();
        }
        if (set != null && now < set) {
            sunIsSet = true;
            return set.toNumber();
        }
        if (rise != null) {
            sunIsSet = false;              // after sunset: tomorrow's sunrise, near enough today's
            return rise.toNumber();
        }
        return null;
    }

    // Whichever of sunrise / sunset comes next, e.g. "4:07p" or "16:07"
    function nextSun(ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String {
        var secs = sunSeconds(cc);
        if (secs == null) {
            return "--:--";
        }
        var hour = (secs / 3600) % 24;
        var min = (secs % 3600) / 60;
        if (ds.is24Hour) {
            return hour.format("%02d") + ":" + min.format("%02d");
        }
        var h = hour % 12;
        if (h == 0) {
            h = 12;
        }
        return h.toString() + ":" + min.format("%02d") + (hour < 12 ? "a" : "p");
    }

    // Garmin condition codes grouped into the eight weather icons
    function weatherKind(c as Number) as Number {
        if ([0, 23, 40].indexOf(c) >= 0) {
            return 0;
        }
        if ([1, 22, 52].indexOf(c) >= 0) {
            return 1;
        }
        if ([3, 11, 13, 14, 15, 24, 25, 26, 27, 31, 45, 49].indexOf(c) >= 0) {
            return 3;
        }
        if ([4, 7, 10, 16, 17, 18, 19, 21, 34, 43, 44, 46, 47, 48, 50, 51].indexOf(c) >= 0) {
            return 4;
        }
        if ([6, 12, 28, 32, 41, 42].indexOf(c) >= 0) {
            return 5;
        }
        if ([5, 36].indexOf(c) >= 0) {
            return 6;
        }
        if ([8, 9, 29, 30, 33, 35, 37, 38, 39].indexOf(c) >= 0) {
            return 7;
        }
        return 2;
    }

    // ------------------------------------------------------------------ formatting

    function orDash(v as Number?) as String {
        return v == null ? "--" : v.toString();
    }

    function ratio(v as Number?, goal as Number?) as Float? {
        if (v == null || goal == null || goal <= 0) {
            return null;
        }
        return v.toFloat() / goal;
    }

    // "12.4km" / "7.7mi"; 100 and up drop the decimal ("457km") to save width
    function distance(meters as Float, ds as System.DeviceSettings) as String {
        var statute = ds.distanceUnits == System.UNIT_STATUTE;
        var v = statute ? meters / 1609.344 : meters / 1000.0;
        var s = v >= 99.95 ? Math.round(v).toNumber().toString() : v.format("%.1f");
        return s + (statute ? "mi" : "km");
    }

    function temperature(celsius as Numeric, ds as System.DeviceSettings) as String {
        var v = celsius.toFloat();
        if (ds.temperatureUnits == System.UNIT_STATUTE) {
            v = v * 9.0 / 5.0 + 32.0;
        }
        return Math.round(v).toNumber().toString() + "°";
    }

    function thousands(n as Number) as String {
        var neg = n < 0;
        var s = (neg ? -n : n).toString();
        var out = "";
        var len = s.length();
        for (var i = 0; i < len; i++) {
            if (i > 0 && (len - i) % 3 == 0) {
                out += ",";
            }
            out += s.substring(i, i + 1);
        }
        return neg ? "-" + out : out;
    }
}
