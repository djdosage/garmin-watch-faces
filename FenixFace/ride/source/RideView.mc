import Toybox.Activity;
import Toybox.AntPlus;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.UserProfile;
import Toybox.WatchUi;

// Ride: one data field with everything for a ride on the Edge 850.
//
// Outdoors:
//   clock | Edge battery | riding time (moving time: stops don't count)
//   speed            | 3 s power             speed, power and heart rate have a bar:
//   heart rate       | cadence               the line is now, the dot is the ride average
//   distance | total ascent
//
// Indoors (an indoor, spin or virtual-ride profile):
//   clock | Edge battery | riding time
//   3 s power, zone, average (or the workout step's target and time left)
//   power graph: the last 10 minutes, zone-coloured, FTP line (and the target band in a workout)
//   heart rate, zone, average
//   heart-rate graph: the last 10 minutes
//   cadence | L/R balance (from the power meter, over ANT+)
//
// Half screen (two equal fields, Garmin's Map field in the other):
// clock | battery | riding time, speed | 3 s power, heart rate | cadence,
// distance | climb. The numbers share one left edge and the symbols one right
// column; no bars or averages.
//
// Full screen it uses the whole page; in a shorter slot (the top of the map
// page) the same layout gets smaller; in a strip it shows speed, power, heart rate.
class RideView extends WatchUi.DataField {

    // Cap heights of the fonts (tools/make_ride_fonts.py prints them), to set
    // units on the same baseline as their numbers
    private const CAP_BIG = 60;
    private const CAP_MID = 42;
    private const CAP_TOP = 27;
    private const CAP_NAV = 24;
    private const CAP_UNIT = 22;
    private const CAP_SMALL = 17;
    private const CAP_TINY = 15;

    private const CAP_LIVE = 69;
    private const CAP_SPEED = 65;
    private const CAP_FACT = 34;

    private const BAR = 7;          // bar thickness
    private const HIST = 120;       // graph samples: 10 minutes at one every 5 s
    private const STEP = 5;         // seconds per graph sample

    // Power zones as fractions of FTP (Coggan's seven, as Garmin and Strava use);
    // zone 7 is drawn up to 2 x FTP
    private const POWER_ZONES = [0.0, 0.55, 0.75, 0.90, 1.05, 1.20, 1.50, 2.00] as Array<Float>;

    private var _big as FontResource?;
    private var _mid as FontResource?;
    private var _top as FontResource?;
    private var _nav as FontResource?;
    private var _unit as FontResource?;
    private var _small as FontResource?;
    private var _tiny as FontResource?;
    private var _live as FontResource?;
    private var _speedF as FontResource?;
    private var _fact as FontResource?;
    private var _icons as FontResource?;
    private var _iconsS as FontResource?;

    // Readings, refreshed by compute()
    private var _pw as Array<Number> = [0, 0, 0] as Array<Number>;
    private var _pwN as Number = 0;
    private var _pwI as Number = 0;
    private var _power as Number?;
    private var _avgPower as Number?;
    private var _speed as Float?;
    private var _avgSpeed as Float?;
    private var _maxSpeed as Float?;
    private var _hr as Number?;
    private var _avgHr as Number?;
    private var _cad as Number?;
    private var _dist as Float?;
    private var _ascent as Number?;
    private var _moving as Number = 0;          // ms
    private var _lastTimer as Number?;

    private var _ftp as Number = 340;
    private var _powerB as Array<Number> = [0, 187, 255, 306, 357, 408, 510, 680] as Array<Number>;
    private var _hrB as Array<Number> = [90, 119, 148, 163, 178, 195] as Array<Number>;

    // Indoors
    private var _indoor as Boolean = false;
    private var _profileRead as Boolean = false;
    private var _pHist as Array<Number> = [] as Array<Number>;   // 5 s power, -1 = no reading
    private var _hHist as Array<Number> = [] as Array<Number>;   // 5 s heart rate, -1 = no reading
    private var _tLo as Array<Number> = [] as Array<Number>;     // workout target band, 0 = none
    private var _tHi as Array<Number> = [] as Array<Number>;
    private var _hN as Number = 0;              // samples filled
    private var _hI as Number = 0;              // next slot
    private var _accP as Number = 0;
    private var _accPN as Number = 0;
    private var _accH as Number = 0;
    private var _accHN as Number = 0;
    private var _accN as Number = 0;
    private var _bikePower as AntPlus.BikePower?;
    private var _antTried as Boolean = false;
    private var _balRing as Array<Number> = [] as Array<Number>; // right %, last 10 s
    private var _balN as Number = 0;
    private var _balI as Number = 0;
    private var _bal as Number?;                // right pedal %, 10 s
    private var _balSum as Number = 0;
    private var _balCnt as Number = 0;
    private var _balAvg as Number?;
    // the workout step: target watts and time left
    private var _tgtLo as Number?;
    private var _tgtHi as Number?;
    private var _stepLeft as Number?;           // s
    private var _stepKey as String = "";
    private var _stepStart as Number = 0;       // timer ms when the step began
    private var _stepDone as Boolean = false;

    // Colours for the current background (dark or light)
    private var _bg as Number = Graphics.COLOR_BLACK;
    private var _fg as Number = 0xF0F2F4;
    private var _grey as Number = 0x969EA6;
    private var _line as Number = 0x343A40;
    private var _dark as Boolean = true;

    function initialize() {
        DataField.initialize();
        loadZones();
        for (var i = 0; i < HIST; i++) {
            _pHist.add(-1); _hHist.add(-1); _tLo.add(0); _tHi.add(0);
        }
        for (var i = 0; i < 10; i++) { _balRing.add(50); }
    }

    // FTP and heart-rate zones as set on the Edge for cycling
    private function loadZones() as Void {
        var ftp = null;
        if (UserProfile has :getFunctionalThresholdPower) {
            ftp = UserProfile.getFunctionalThresholdPower(Activity.SPORT_CYCLING);
        }
        if (ftp == null || ftp < 50) {
            ftp = 340;   // the rider's FTP (Strava, 2026-12-11), if the Edge has none
        }
        _ftp = ftp;
        var b = [] as Array<Number>;
        for (var i = 0; i < POWER_ZONES.size(); i++) {
            b.add((POWER_ZONES[i] * ftp).toNumber());
        }
        _powerB = b;

        var z = null;
        if (UserProfile has :getHeartRateZones2) {
            z = UserProfile.getHeartRateZones2(Activity.SPORT_CYCLING);
        }
        if (z == null || z.size() < 6) {
            z = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_BIKING);
        }
        if (z != null && z.size() >= 6 && z[5] > z[0]) {
            _hrB = z.slice(0, 6) as Array<Number>;
        }
    }

    // Indoor when the activity profile says so: indoor cycling, spin or a virtual ride
    // (or a profile named for the trainer)
    private function readProfile() as Void {
        _profileRead = true;
        if (!(Activity has :getProfileInfo)) { return; }
        var p = Activity.getProfileInfo();
        if (p == null) { return; }
        var s = p.subSport;
        if (s == Activity.SUB_SPORT_INDOOR_CYCLING || s == Activity.SUB_SPORT_SPIN
                || s == Activity.SUB_SPORT_VIRTUAL_ACTIVITY) {
            _indoor = true;
            return;
        }
        var n = p.name;
        if (n != null) {
            n = n.toLower();
            _indoor = n.find("indoor") != null || n.find("trainer") != null;
        }
    }

    function onLayout(dc as Dc) as Void {
        if (_big == null) {
            _big = WatchUi.loadResource(Rez.Fonts.Big) as FontResource;
            _mid = WatchUi.loadResource(Rez.Fonts.Mid) as FontResource;
            _top = WatchUi.loadResource(Rez.Fonts.Top) as FontResource;
            _nav = WatchUi.loadResource(Rez.Fonts.Nav) as FontResource;
            _unit = WatchUi.loadResource(Rez.Fonts.Unit) as FontResource;
            _small = WatchUi.loadResource(Rez.Fonts.Small) as FontResource;
            _tiny = WatchUi.loadResource(Rez.Fonts.Tiny) as FontResource;
            _live = WatchUi.loadResource(Rez.Fonts.Live) as FontResource;
            _speedF = WatchUi.loadResource(Rez.Fonts.Speed) as FontResource;
            _fact = WatchUi.loadResource(Rez.Fonts.Fact) as FontResource;
            _icons = WatchUi.loadResource(Rez.Fonts.Icons) as FontResource;
            _iconsS = WatchUi.loadResource(Rez.Fonts.IconsS) as FontResource;
        }
    }

    function onWorkoutStepComplete() as Void {
        _stepDone = true;
    }

    // ------------------------------------------------------------------ readings

    function compute(info as Activity.Info) as Numeric or Duration or String or Null {
        if (!_profileRead) { readProfile(); }

        // 3 s power: the last three one-second readings
        var p = info.currentPower;
        if (p != null) {
            _pw[_pwI] = p;
            _pwI = (_pwI + 1) % 3;
            if (_pwN < 3) { _pwN += 1; }
            var sum = 0;
            for (var i = 0; i < _pwN; i++) { sum += _pw[i]; }
            _power = (sum.toFloat() / _pwN + 0.5).toNumber();
        } else {
            _power = null;
            _pwN = 0;
        }
        _avgPower = info.averagePower;
        _speed = info.currentSpeed;
        _avgSpeed = info.averageSpeed;
        _maxSpeed = info.maxSpeed;
        _hr = info.currentHeartRate;
        _avgHr = info.averageHeartRate;
        _cad = info.currentCadence;
        _dist = info.elapsedDistance;
        _ascent = info.totalAscent;

        // Riding time: timer time while actually moving, so stops never count,
        // whether or not auto-pause is on (indoors: while pedalling)
        var t = info.timerTime;
        var last = _lastTimer;
        if (t == null || t == 0) {
            _moving = 0;
        } else if (last == null) {
            _moving = t;                 // the field started mid-ride: best guess
        } else if (t > last) {
            var dt = t - last;
            var spd = info.currentSpeed;
            var going = _indoor
                ? ((p != null && p > 0) || (_cad != null && _cad > 0) || (spd != null && spd > 0.7))
                : (spd == null || spd > 0.7);
            if (dt < 10000 && going) {
                _moving += dt;
            }
        } else if (t < last) {
            _moving = t;
        }
        _lastTimer = t;

        if (_indoor) {
            var running = info.timerState == Activity.TIMER_STATE_ON;
            workoutStep(t);
            history(p, _hr, running);
            balance(p, running);
        }

        demo();
        return null;
    }

    // One graph sample every 5 s of timer time: the average power and heart rate
    private function history(p as Number?, hr as Number?, running as Boolean) as Void {
        if (!running) { return; }
        if (p != null) { _accP += p; _accPN += 1; }
        if (hr != null) { _accH += hr; _accHN += 1; }
        _accN += 1;
        if (_accN < STEP) { return; }
        _pHist[_hI] = _accPN > 0 ? (_accP.toFloat() / _accPN + 0.5).toNumber() : -1;
        _hHist[_hI] = _accHN > 0 ? (_accH.toFloat() / _accHN + 0.5).toNumber() : -1;
        _tLo[_hI] = _tgtLo != null ? _tgtLo as Number : 0;
        _tHi[_hI] = _tgtHi != null ? _tgtHi as Number : 0;
        _hI = (_hI + 1) % HIST;
        if (_hN < HIST) { _hN += 1; }
        _accP = 0; _accPN = 0; _accH = 0; _accHN = 0; _accN = 0;
    }

    // L/R balance from the power meter (ANT+): 10 s for now, and the ride average
    private function balance(p as Number?, running as Boolean) as Void {
        if (_bikePower == null && !_antTried) {
            _antTried = true;
            try {
                _bikePower = new AntPlus.BikePower(null);
            } catch (e) {
                _bikePower = null;
            }
        }
        var bp = _bikePower;
        if (bp == null) { return; }
        var b = bp.getPedalPowerBalance();
        var r = b != null ? b.pedalPowerPercent : null;
        if (r == null || b.rightPedalIndicator != true || r <= 0 || r >= 100 || p == null || p <= 0) {
            return;
        }
        _balRing[_balI] = r;
        _balI = (_balI + 1) % 10;
        if (_balN < 10) { _balN += 1; }
        var s = 0;
        for (var i = 0; i < _balN; i++) { s += _balRing[i]; }
        _bal = (s.toFloat() / _balN + 0.5).toNumber();
        if (running) {
            _balSum += r; _balCnt += 1;
            _balAvg = (_balSum.toFloat() / _balCnt + 0.5).toNumber();
        }
    }

    // The workout step's power target (watts) and time left, while a workout runs
    private function workoutStep(timer as Number?) as Void {
        _tgtLo = null; _tgtHi = null; _stepLeft = null;
        if (!(Activity has :getCurrentWorkoutStep)) { return; }
        var si = Activity.getCurrentWorkoutStep();
        if (si == null) { return; }
        var st = si.step;
        if (st instanceof Activity.WorkoutIntervalStep) {
            var rest = si.intensity == Activity.WORKOUT_INTENSITY_REST
                    || si.intensity == Activity.WORKOUT_INTENSITY_RECOVERY;
            st = rest ? st.restStep : st.activeStep;
        }
        if (!(st instanceof Activity.WorkoutStep)) { return; }
        var tt = st.targetType;
        if (tt == Activity.WORKOUT_STEP_TARGET_POWER || tt == Activity.WORKOUT_STEP_TARGET_POWER_3S
                || tt == Activity.WORKOUT_STEP_TARGET_POWER_10S || tt == Activity.WORKOUT_STEP_TARGET_POWER_30S
                || tt == Activity.WORKOUT_STEP_TARGET_POWER_LAP) {
            var lo = st.targetValueLow;
            var hi = st.targetValueHigh;
            if (hi > 0 && hi < 10 && lo <= hi) {
                // a power zone
                _tgtLo = _powerB[lo > 0 ? lo - 1 : hi - 1];
                _tgtHi = _powerB[hi < _powerB.size() ? hi : _powerB.size() - 1];
            } else if (hi > 0) {
                // as in a FIT workout: over 1000 is watts + 1000, else % of FTP
                _tgtLo = lo > 1000 ? lo - 1000 : lo * _ftp / 100;
                _tgtHi = hi > 1000 ? hi - 1000 : hi * _ftp / 100;
            }
        }
        var now = timer != null ? timer : 0;
        var key = si.intensity.toString() + "/" + st.durationType.toString() + "/" + st.durationValue.toString()
                + "/" + st.targetValueLow.toString() + "/" + st.targetValueHigh.toString();
        if (_stepDone || !key.equals(_stepKey)) {
            _stepDone = false;
            _stepKey = key;
            _stepStart = now;
        }
        if (st.durationType == Activity.WORKOUT_STEP_DURATION_TIME) {
            var d = st.durationValue;
            var secs = d > 36000 ? d / 1000 : d;          // seconds, or (as in FIT) ms
            var left = secs - (now - _stepStart) / 1000;
            _stepLeft = left < 0 ? 0 : left;
        }
    }

    (:live)
    private function demo() as Void {
    }

    // The sample rides the mockups use, for simulator screenshots only
    (:demo)
    private function demo() as Void {
        // the rider's own zones (FTP 340; Strava's heart-rate zones), not the simulator's
        _ftp = 340;
        _powerB = [0, 187, 255, 306, 357, 408, 510, 680] as Array<Number>;
        _hrB = [90, 119, 148, 163, 178, 195] as Array<Number>;
        var kind = demoKind();
        if (kind == 0) {
            _indoor = false;
            _power = 287; _avgPower = 239;
            _speed = 20.1 / 2.23694; _avgSpeed = 17.2 / 2.23694; _maxSpeed = 38.4 / 2.23694;
            _hr = 152; _avgHr = 141; _cad = 88;
            _dist = 26.5 * 1609.344; _ascent = (1240 / 3.28084).toNumber();
            _moving = (1 * 3600 + 34 * 60 + 12) * 1000;
            return;
        }
        // indoors: a warm-up, then 4 min on / 2 min off at sweet spot
        _indoor = true;
        _power = 312; _avgPower = 248; _hr = 158; _avgHr = 142; _cad = 92;
        _bal = 51; _balAvg = 52;
        _moving = (52 * 60 + 40) * 1000;
        var h = 128.0;
        for (var i = 0; i < HIST; i++) {
            var on = i >= 24 && ((i - 24) % 72) < 48;
            var base = i < 24 ? 170 + i * 3 : (on ? 310 : 175);
            var v = base + ((i * 37) % 29) - 14;
            _pHist[i] = v;
            h += ((90 + v * 0.22) - h) * 0.06;
            _hHist[i] = (h + 0.5).toNumber();
            _tLo[i] = kind == 2 && i >= 24 ? (on ? 300 : 160) : 0;
            _tHi[i] = kind == 2 && i >= 24 ? (on ? 320 : 200) : 0;
        }
        _pHist[HIST - 1] = 312; _hHist[HIST - 1] = 158;
        _hN = HIST; _hI = 0;
        if (kind == 2) { _tgtLo = 300; _tgtHi = 320; _stepLeft = 134; }
        else { _tgtLo = null; _tgtHi = null; _stepLeft = null; }
    }

    // which sample ride: 0 outdoors, 1 indoors, 2 indoors in a workout (picked by the jungle)
    (:dk0) private function demoKind() as Number { return 0; }
    (:dk1) private function demoKind() as Number { return 1; }
    (:dk2) private function demoKind() as Number { return 2; }

    // ------------------------------------------------------------------ drawing

    function onUpdate(dc as Dc) as Void {
        _bg = getBackgroundColor();
        _dark = _bg != Graphics.COLOR_WHITE;
        _fg = _dark ? 0xF0F2F4 : 0x101214;
        _grey = _dark ? 0x969EA6 : 0x5A646E;
        _line = _dark ? 0x343A40 : 0xD2D6DA;
        dc.setColor(_bg, _bg);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var w = dc.getWidth();
        var h = dc.getHeight();
        if (h >= 380 && _indoor) {
            indoorPage(dc, w, h, h >= 520);
        } else if (h >= 520) {
            page(dc, w, h, true);
        } else if (h >= 380) {
            page(dc, w, h, false);
        } else if (h >= 240 && w >= 400) {
            halfPage(dc, w, h);
        } else {
            strip(dc, w, h);
        }
    }

    // The whole layout; full = the whole screen, else a shorter slot over the map
    private function page(dc as Dc, w as Number, h as Number, full as Boolean) as Void {
        var top = full ? 64 : 52;
        topRow(dc, w, top / 2, full);
        hline(dc, 0, w, top);

        var y = top;

        var th = full ? 100 : 72;            // the totals strip
        var r1 = (y + h - th) / 2;
        var r2 = h - th;
        var half = w / 2;
        var vf = full ? _big : _mid;
        var vc = full ? CAP_BIG : CAP_MID;
        var lf = full ? _unit : _small;
        var lc = full ? CAP_UNIT : CAP_SMALL;
        var icf = full ? _icons : _iconsS;
        var bo = full ? 42 : 36;             // the bars sit this far above the cell's foot
        var metric = isMetric();

        var pz = zone(_power, _powerB);
        var hz = zone(_hr, _hrB);
        var pcol = powerColour(pz);
        var hcol = hrColour(hz);

        // speed, with its bar: 0 to the ride's max, the dot at the average
        var speed = _speed;
        cellTop(dc, 0, half, y, r1 - y, "A", iconColour(0), icf, true,
                speed != null ? fmt1(speedIn(speed, metric)) : "--", vf as FontResource, vc,
                metric ? "km/h" : "mph", lf as FontResource, lc, _fg);
        speedBar(dc, 18, half - 18, r1 - bo, metric, lf as FontResource, lc);

        // 3 s power, in its zone colour, with the zone bar
        var power = _power;
        cellTop(dc, half, w, y, r1 - y, "B", pcol, icf, true,
                power != null ? power.toString() : "--", vf as FontResource, vc,
                "W", lf as FontResource, lc, power != null ? pcol : _fg);
        zoneBar(dc, half + 18, w - 18, r1 - bo, _power, _avgPower, _powerB, true, lf as FontResource, lc);

        // heart rate, in its zone colour, with the zone bar
        var hr = _hr;
        cellTop(dc, 0, half, r1, r2 - r1, "C", hcol, icf, true,
                hr != null ? hr.toString() : "--", vf as FontResource, vc,
                "bpm", lf as FontResource, lc, hr != null ? hcol : _fg);
        zoneBar(dc, 18, half - 18, r2 - bo, _hr, _avgHr, _hrB, false, lf as FontResource, lc);

        // cadence
        var cad = _cad;
        cellTop(dc, half, w, r1, r2 - r1, "D", iconColour(3), icf, false,
                cad != null ? cad.toString() : "--", vf as FontResource, vc,
                "rpm", lf as FontResource, lc, _fg);

        hline(dc, 0, w, r1);
        hline(dc, 0, w, r2);
        vline(dc, half, y + 10, r2 - 10);

        // ride totals
        totals(dc, w, r2, h, full, metric);
    }

    // Half the screen, under (or over) Garmin's Map field: clock, battery and riding
    // time, four live numbers as large as their cells allow, then distance and climb
    private function halfPage(dc as Dc, w as Number, h as Number) as Void {
        var c = w / 2;
        var r1 = h * 98 / 299;
        var r2 = (h - 2 * r1) / 2;
        var y1 = r2;                             // speed | power
        var y2 = y1 + r1;                        // heart rate | cadence
        var y3 = y2 + r1;                        // distance | climb
        var metric = isMetric();
        var speed = _speed;
        var power = _power;
        var hr = _hr;
        var cad = _cad;
        var dist = _dist;
        var asc = _ascent;
        var pz = zone(power, _powerB);
        var hz = zone(hr, _hrB);
        var pcol = powerColour(pz);
        var hcol = hrColour(hz);

        liveCell(dc, 0, y1, c, r1, speed != null ? fmt1(speedIn(speed, metric)) : "--", _speedF as FontResource, CAP_SPEED,
                 _fg, "A", iconColour(0), "", metric ? "km/h" : "mph");
        liveCell(dc, c, y1, c, r1, power != null ? power.toString() : "--", _live as FontResource, CAP_LIVE,
                 power != null ? pcol : _fg, "B", pcol, power != null ? "Z" + (pz + 1) : "", "W");
        liveCell(dc, 0, y2, c, r1, hr != null ? hr.toString() : "--", _live as FontResource, CAP_LIVE,
                 hr != null ? hcol : _fg, "C", hcol, hr != null ? "Z" + (hz + 1) : "", "bpm");
        liveCell(dc, c, y2, c, r1, cad != null ? cad.toString() : "--", _live as FontResource, CAP_LIVE,
                 _fg, "D", iconColour(3), "", "rpm");

        var now = System.getClockTime();
        factCell(dc, 0, y3, c, h - y3, dist != null ? fmt1(distIn(dist, metric)) : "--", metric ? "km" : "mi", "E", iconColour(4));
        factCell(dc, c, y3, c, h - y3, asc != null ? thousands(metric ? asc : (asc * 3.28084 + 0.5).toNumber()) : "--",
                 metric ? "m" : "ft", "F", iconColour(5));
        var bw = 60;                              // the battery in the middle, equal cells either side
        var sw = (w - bw) / 2;
        clockCell(dc, 0, 0, sw, r2, now.hour, now.min);
        batteryCell(dc, sw, 0, bw, r2);
        rideTimeCell(dc, sw + bw, 0, sw, r2);

        hline(dc, 0, w, y1);
        hline(dc, 0, w, y2);
        hline(dc, 0, w, y3);
        vline(dc, c, y1, h);
        vline(dc, sw, 0, y1);
        vline(dc, sw + bw, 0, y1);
    }

    // A live number from the cell's left edge; symbol, zone and unit stacked in the right column
    private function liveCell(dc as Dc, x as Number, y as Number, w as Number, h as Number, val as String,
                              f as FontResource, cap as Number, col as Number, glyph as String, gcol as Number,
                              zn as String, unit as String) as Void {
        var uf = _unit as FontResource;
        var uc = CAP_UNIT;
        if (dc.getTextWidthInPixels(unit, uf) > 48) { uf = _small as FontResource; uc = CAP_SMALL; }   // km/h
        var base = y + (h + CAP_LIVE) / 2;            // one baseline for every number and unit
        var room = w - 5 - 49;
        if (dc.getTextWidthInPixels(val, f) > room) { f = _big as FontResource; cap = CAP_BIG; }
        if (dc.getTextWidthInPixels(val, f) > room) { f = _mid as FontResource; cap = CAP_MID; }
        text(dc, x + 5, base - cap / 2, f, val, col, Graphics.TEXT_JUSTIFY_LEFT);
        var cx = x + w - 26;
        icon(dc, cx, base - CAP_LIVE + 9, glyph, gcol, _icons as FontResource);
        if (zn.length() > 0) {
            text(dc, cx, base - 23 - CAP_UNIT / 2, _unit as FontResource, zn, gcol, Graphics.TEXT_JUSTIFY_CENTER);
        }
        text(dc, cx, base - uc / 2, uf, unit, _grey, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // A ride fact on the same left edge, its symbol in the same right column
    private function factCell(dc as Dc, x as Number, y as Number, w as Number, h as Number, val as String,
                              unit as String, glyph as String, gcol as Number) as Void {
        var f = _fact as FontResource;
        var cap = CAP_FACT;
        var uw = unit.length() > 0 ? dc.getTextWidthInPixels(unit, _unit as FontResource) + 4 : 0;
        if (dc.getTextWidthInPixels(val, f) + uw > w - 7 - 43) { f = _top as FontResource; cap = CAP_TOP; }
        valueUnit(dc, x + 7, y + h / 2, val, f, cap, unit, _unit as FontResource, CAP_UNIT, _fg, Graphics.TEXT_JUSTIFY_LEFT);
        icon(dc, x + w - 26, y + h / 2, glyph, gcol, _icons as FontResource);
    }

    // The clock on the left edge, its symbol over AM / PM beside it (24 h: the symbol alone)
    private function clockCell(dc as Dc, x as Number, y as Number, w as Number, h as Number,
                               hour as Number, min as Number) as Void {
        var cy = y + h / 2;
        text(dc, x + 6, cy, _fact as FontResource, clock(hour, min), _fg, Graphics.TEXT_JUSTIFY_LEFT);
        var cx = x + w - 19;
        if (System.getDeviceSettings().is24Hour) {
            icon(dc, cx, cy, "G", _grey, _iconsS as FontResource);
            return;
        }
        icon(dc, cx, cy - 9, "G", _grey, _iconsS as FontResource);
        text(dc, cx, cy + 13, _small as FontResource, hour < 12 ? "AM" : "PM", _grey, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Riding time on its cell's left edge, its symbol at the right
    private function rideTimeCell(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        var mv = duration(_moving);
        var f = _fact as FontResource;
        if (dc.getTextWidthInPixels(mv, f) > w - 6 - 24) { f = _top as FontResource; }      // 10 hours and up
        text(dc, x + 6, y + h / 2, f, mv, _fg, Graphics.TEXT_JUSTIFY_LEFT);
        icon(dc, x + w - 14, y + h / 2, "H", iconColour(7), _iconsS as FontResource);
    }

    // The Edge's battery: its symbol, filled to the level, over its %
    private function batteryCell(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        var cx = x + w / 2;
        var cy = y + h / 2;
        var pct = System.getSystemStats().battery;
        var n = ((pct + 2.5) / 5).toNumber();
        if (n < 0) { n = 0; } else if (n > 20) { n = 20; }
        icon(dc, cx, cy - 12, "J", _grey, _icons as FontResource);
        icon(dc, cx, cy - 12, (0x100 + n).toChar().toString(), batteryColour(pct), _icons as FontResource);
        var ps = pct.toNumber().toString() + "%";
        var f = _unit as FontResource;
        if (dc.getTextWidthInPixels(ps, f) > w - 8) { f = _small as FontResource; }     // 100%
        text(dc, cx, cy + 11, f, ps, _fg, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Indoors: power and heart rate, each over its graph of the last 10 minutes;
    // cadence and L/R balance underneath
    private function indoorPage(dc as Dc, w as Number, h as Number, full as Boolean) as Void {
        var top = full ? 64 : 52;
        topRow(dc, w, top / 2, full);
        hline(dc, 0, w, top);

        var bot = full ? 100 : 76;
        var split = top + (h - top - bot) * 58 / 100;
        var vf = (full ? _big : _mid) as FontResource;
        var vc = full ? CAP_BIG : CAP_MID;
        var uf = (full ? _unit : _small) as FontResource;
        var uc = full ? CAP_UNIT : CAP_SMALL;
        var tf = (full ? _nav : _unit) as FontResource;    // the facts on the right
        var sf = (full ? _unit : _small) as FontResource;
        var ic = (full ? _icons : _iconsS) as FontResource;
        var isz = full ? 32 : 26;
        var dy = full ? 52 : 40;                // number row below a section's top

        // power
        var pz = zone(_power, _powerB);
        var pcol = powerColour(pz);
        var power = _power;
        var py = top + dy;
        icon(dc, 16 + isz / 2, py, "B", pcol, ic);
        valueUnit(dc, 22 + isz, py, power != null ? power.toString() : "--", vf, vc, "W", uf, uc,
                  power != null ? pcol : _fg, Graphics.TEXT_JUSTIFY_LEFT);
        var tlo = _tgtLo;
        var thi = _tgtHi;
        if (tlo != null && thi != null) {
            var left = _stepLeft;
            facts(dc, w, py, tlo.toString() + "-" + thi.toString() + " W", _fg,
                  left != null ? duration(left * 1000) + " left" : "", tf, sf, full);
        } else {
            var ap = _avgPower;
            facts(dc, w, py, power != null ? "Z" + (pz + 1) : "", pcol,
                  "avg " + (ap != null ? ap.toString() : "--"), tf, sf, full);
        }
        var gb = split - (full ? 26 : 22);
        powerGraph(dc, 14, w - 14, py + vc / 2 + (full ? 22 : 14), gb);
        text(dc, 14, gb + (full ? 13 : 11), _small as FontResource, "10 min", _grey, Graphics.TEXT_JUSTIFY_LEFT);
        text(dc, w - 14, gb + (full ? 13 : 11), _small as FontResource, "now", _grey, Graphics.TEXT_JUSTIFY_RIGHT);
        hline(dc, 0, w, split);

        // heart rate
        var hz = zone(_hr, _hrB);
        var hcol = hrColour(hz);
        var hr = _hr;
        var hy = split + dy;
        icon(dc, 16 + isz / 2, hy, "C", hcol, ic);
        valueUnit(dc, 22 + isz, hy, hr != null ? hr.toString() : "--", vf, vc, "bpm", uf, uc,
                  hr != null ? hcol : _fg, Graphics.TEXT_JUSTIFY_LEFT);
        var ah = _avgHr;
        facts(dc, w, hy, hr != null ? "Z" + (hz + 1) : "", hcol, "avg " + (ah != null ? ah.toString() : "--"), tf, sf, full);
        hrGraph(dc, 14, w - 14, hy + vc / 2 + (full ? 18 : 10), h - bot - (full ? 12 : 8));
        hline(dc, 0, w, h - bot);

        // cadence | L/R balance
        var nf = (full ? _mid : _top) as FontResource;
        var nc = full ? CAP_MID : CAP_TOP;
        var cy = h - bot / 2 - (full ? 4 : 6);
        var cad = _cad;
        icon(dc, 16 + isz / 2, cy, "D", iconColour(3), ic);
        valueUnit(dc, 22 + isz, cy, cad != null ? cad.toString() : "--", nf, nc, "rpm", uf, uc, _fg, Graphics.TEXT_JUSTIFY_LEFT);
        var bx = w * 45 / 100;
        vline(dc, bx, h - bot + 12, h - 12);
        balanceCell(dc, (bx + w) / 2, cy, (w - bx) * 66 / 100, nf, nc, uf, full);
    }

    // Two small facts at the right of a number row: the first larger, in its own colour
    private function facts(dc as Dc, w as Number, y as Number, a as String, acol as Number, b as String,
                           af as FontResource, bf as FontResource, full as Boolean) as Void {
        var d = full ? 18 : 14;
        text(dc, w - 14, y - d, af, a, acol, Graphics.TEXT_JUSTIFY_RIGHT);
        text(dc, w - 14, y + d, bf, b, _grey, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // The last 10 minutes of power as zone-coloured bars, newest on the right,
    // a dashed line at FTP, and the workout's target band where there was one
    private function powerGraph(dc as Dc, x0 as Number, x1 as Number, top as Number, base as Number) as Void {
        var gw = (x1 - x0).toFloat();
        var gh = (base - top).toFloat();
        var scale = _ftp * 1.4;
        for (var k = 0; k < _hN; k++) {
            var v = _pHist[(_hI - _hN + k + HIST) % HIST];
            if (v > scale) { scale = v.toFloat(); }
        }
        var band = mix(_fg, 0.30);
        for (var pass = 0; pass < 3; pass++) {
            for (var k = 0; k < _hN; k++) {
                var i = (_hI - _hN + k + HIST) % HIST;
                var slot = HIST - _hN + k;
                var a = x0 + (gw * slot / HIST).toNumber();
                var e = x0 + (gw * (slot + 1) / HIST).toNumber();
                if (pass == 1) {
                    var v = _pHist[i];
                    if (v > 0) {
                        var y = base - (gh * v / scale).toNumber();
                        dc.setColor(powerColour(zone(v, _powerB)), Graphics.COLOR_TRANSPARENT);
                        dc.fillRectangle(a, y, e - a - (e - a > 2 ? 1 : 0), base - y);
                    }
                } else if (_tHi[i] > 0) {
                    var ylo = base - (gh * _tLo[i] / scale).toNumber();
                    var yhi = base - (gh * _tHi[i] / scale).toNumber();
                    if (pass == 0) {
                        dc.setColor(band, Graphics.COLOR_TRANSPARENT);
                        dc.fillRectangle(a, yhi, e - a, ylo - yhi);
                    } else {
                        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
                        dc.fillRectangle(a, yhi - 1, e - a, 2);
                        dc.fillRectangle(a, ylo - 1, e - a, 2);
                    }
                }
            }
        }
        var yf = base - (gh * _ftp / scale).toNumber();
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        for (var x = x0; x < x1; x += 9) {
            dc.fillRectangle(x, yf - 1, 5, 2);
        }
        text(dc, x0 + 2, yf - 12, _small as FontResource, "FTP", _grey, Graphics.TEXT_JUSTIFY_LEFT);
        hline(dc, x0, x1, base + 1);
    }

    // The last 10 minutes of heart rate: a line coloured by zone over a faint fill,
    // faint lines at the zone edges, a dot at now
    private function hrGraph(dc as Dc, x0 as Number, x1 as Number, top as Number, base as Number) as Void {
        var gw = (x1 - x0).toFloat();
        var gh = (base - top).toFloat();
        var lo = _hrB[1] - 10;
        var hi = _hrB[5];
        for (var z = 2; z <= 4; z++) {
            hline(dc, x0, x1, base - (gh * (_hrB[z] - lo) / (hi - lo)).toNumber());
        }
        var px = -1;
        var py = 0;
        var pv = 0;
        if (dc has :setPenWidth) { dc.setPenWidth(3); }
        for (var pass = 0; pass < 2; pass++) {
            px = -1;
            for (var k = 0; k < _hN; k++) {
                var v = _hHist[(_hI - _hN + k + HIST) % HIST];
                if (v <= 0) { px = -1; continue; }
                var x = x0 + (gw * (HIST - _hN + k + 0.5) / HIST).toNumber();
                var f = (v - lo).toFloat() / (hi - lo);
                var y = base - (gh * clamp(f)).toNumber();
                if (px >= 0) {
                    var col = hrColour(zone(pv, _hrB));
                    if (pass == 0) {
                        dc.setColor(mix(col, 0.22), Graphics.COLOR_TRANSPARENT);
                        dc.fillPolygon([[px, py], [x + 1, y], [x + 1, base], [px, base]] as Array<[Numeric, Numeric]>);
                    } else {
                        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                        dc.drawLine(px, py, x, y);
                    }
                }
                px = x; py = y; pv = v;
            }
        }
        if (dc has :setPenWidth) { dc.setPenWidth(1); }
        if (px >= 0) { dot(dc, px, py); }
        hline(dc, x0, x1, base + 1);
    }

    // L / R as two numbers either side of a bar line, and under them a bar split at 50:
    // the lean drawn from the centre, the line now, the dot the ride average
    private function balanceCell(dc as Dc, cx as Number, cy as Number, wide as Number, nf as FontResource, nc as Number,
                                 uf as FontResource, full as Boolean) as Void {
        var r = _bal;
        var gap = full ? 20 : 14;
        var by = cy + nc / 2 + (full ? 12 : 9);
        if (r == null) {
            valueUnit(dc, cx, cy, "--", nf, nc, "L / R", uf, full ? CAP_UNIT : CAP_SMALL, _fg, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var l = 100 - r;
        var lw = dc.getTextWidthInPixels(l.toString(), nf);
        var rw = dc.getTextWidthInPixels(r.toString(), nf);
        text(dc, cx - gap, cy, nf, l.toString(), _fg, Graphics.TEXT_JUSTIFY_RIGHT);
        text(dc, cx + gap, cy, nf, r.toString(), _fg, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_line, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - 2, cy - nc / 2, 4, nc);
        var base = cy + nc / 2;
        text(dc, cx - gap - lw - 5, base - (full ? CAP_UNIT : CAP_SMALL) / 2, uf, "L", _grey, Graphics.TEXT_JUSTIFY_RIGHT);
        text(dc, cx + gap + rw + 5, base - (full ? CAP_UNIT : CAP_SMALL) / 2, uf, "R", _grey, Graphics.TEXT_JUSTIFY_LEFT);
        // the bar spans 40 .. 60 (% to the right pedal)
        var hw = wide / 2;
        roundRect(dc, cx - hw, by, 2 * hw, BAR, mix(_fg, 0.22));
        var k = hw / 10.0;
        var off = ((r - 50) * k).toNumber();
        if (off > hw) { off = hw; } else if (off < -hw) { off = -hw; }
        if (off > 0) { roundRect(dc, cx, by, off, BAR, iconColour(3)); }
        else if (off < 0) { roundRect(dc, cx + off, by, -off, BAR, iconColour(3)); }
        var avg = _balAvg;
        if (avg != null) {
            var ao = ((avg - 50) * k).toNumber();
            if (ao > hw) { ao = hw; } else if (ao < -hw) { ao = -hw; }
            dot(dc, cx + ao, by + BAR / 2);
        }
        marker(dc, cx + off, by);
    }

    // A shorter slot: speed, power and heart rate side by side, with their bars;
    // the clock, battery and riding time above them when there's room
    private function strip(dc as Dc, w as Number, h as Number) as Void {
        var metric = isMetric();
        var y0 = 0;
        if (h >= 220) {
            topRow(dc, w, 26, false);
            hline(dc, 0, w, 52);
            y0 = 52;
        }
        var ch = h - y0;
        var third = w / 3;
        var pz = zone(_power, _powerB);
        var hz = zone(_hr, _hrB);
        var speed = _speed;
        var power = _power;
        var hr = _hr;
        var sp = speed != null ? fmt1(speedIn(speed, metric)) : "--";
        var pw = power != null ? power.toString() : "--";
        var hb = hr != null ? hr.toString() : "--";
        var sf = _small as FontResource;
        vline(dc, third, y0 + 8, (ch >= 220 ? h - 76 : h) - 8);
        vline(dc, 2 * third, y0 + 8, (ch >= 220 ? h - 76 : h) - 8);
        if (ch < 100) {
            // too short for bars: the three numbers alone
            var tf = _top as FontResource;
            var vy = y0 + ch / 2;
            valueUnit(dc, third / 2, vy, sp, tf, CAP_TOP, metric ? "km/h" : "mph", sf, CAP_SMALL, _fg, Graphics.TEXT_JUSTIFY_CENTER);
            valueUnit(dc, third + third / 2, vy, pw, tf, CAP_TOP, "W", sf, CAP_SMALL, power != null ? powerColour(pz) : _fg, Graphics.TEXT_JUSTIFY_CENTER);
            valueUnit(dc, 2 * third + third / 2, vy, hb, tf, CAP_TOP, "bpm", sf, CAP_SMALL, hr != null ? hrColour(hz) : _fg, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        // in a taller slot, cadence, distance and ascent get a row of their own underneath
        var low = ch >= 220;
        var bot = low ? h - 76 : h;
        var by = bot - (bot - y0 < 150 ? 30 : 34);
        stripCells(dc, third, y0, by, [sp, pw, hb] as Array<String>, metric, pz, hz);
        var lf = _tiny as FontResource;      // a third is too narrow for bigger labels
        speedBar(dc, 14, third - 14, by, metric, lf, CAP_TINY);
        zoneBar(dc, third + 14, 2 * third - 14, by, _power, _avgPower, _powerB, true, lf, CAP_TINY);
        zoneBar(dc, 2 * third + 14, w - 14, by, _hr, _avgHr, _hrB, false, lf, CAP_TINY);
        if (low) {
            stripRow(dc, w, bot, metric);
        }
    }

    // The strip's three numbers: with big symbols in a slot of their own (above
    // the map), small ones under a top row, none in a short strip
    private function stripCells(dc as Dc, third as Number, y0 as Number, by as Number, vals as Array<String>,
                                metric as Boolean, pz as Number, hz as Number) as Void {
        var vf = _mid as FontResource;
        var sf = _small as FontResource;
        var glyphs = ["A", "B", "C"];
        var units = [metric ? "km/h" : "mph", "W", "bpm"];
        var gcol = [iconColour(0), powerColour(pz), hrColour(hz)];
        var vcol = [_fg, _power != null ? powerColour(pz) : _fg, _hr != null ? hrColour(hz) : _fg];
        var room = by - y0;
        for (var i = 0; i < 3; i++) {
            var cx = i * third + third / 2;
            if (y0 == 0 && room >= 130) {
                // the symbol just above its number, the pair centred above the bar
                var gt = (by - 12 - (32 + 12 + CAP_MID)) / 2;
                icon(dc, cx, gt + 16, glyphs[i] as String, gcol[i] as Number, _icons as FontResource);
                valueUnit(dc, cx, gt + 44 + CAP_MID / 2, vals[i], vf, CAP_MID, units[i] as String, sf, CAP_SMALL,
                          vcol[i] as Number, Graphics.TEXT_JUSTIFY_CENTER);
            } else if (room >= 110) {
                // under a top row: a small symbol, the number below it
                icon(dc, cx, y0 + (room + 20) * 17 / 100, glyphs[i] as String, gcol[i] as Number, _iconsS as FontResource);
                valueUnit(dc, cx, y0 + (room + 20) * 58 / 100, vals[i], vf, CAP_MID, units[i] as String, sf, CAP_SMALL,
                          vcol[i] as Number, Graphics.TEXT_JUSTIFY_CENTER);
            } else {
                // a short strip: no symbols (the units say what each number is), the number above the bar
                valueUnit(dc, cx, y0 + room * 50 / 100, vals[i], vf, CAP_MID, units[i] as String, sf, CAP_SMALL,
                          vcol[i] as Number, Graphics.TEXT_JUSTIFY_CENTER);
            }
        }
    }

    // cadence | distance | ascent, under the strip's three cells
    private function stripRow(dc as Dc, w as Number, bot as Number, metric as Boolean) as Void {
        hline(dc, 0, w, bot);
        var third = w / 3;
        var cad = _cad;
        var dist = _dist;
        var asc = _ascent;
        var tf = _top as FontResource;
        var sf = _small as FontResource;
        var ic = _iconsS as FontResource;
        var cy = bot + 38;
        var row = [
            ["D", cad != null ? cad.toString() : "--", "rpm", 3],
            ["E", dist != null ? fmt1(distIn(dist, metric)) : "--", metric ? "km" : "mi", 4],
            ["F", asc != null ? thousands(metric ? asc : (asc * 3.28084 + 0.5).toNumber()) : "--", metric ? "m" : "ft", 5]
        ];
        for (var i = 0; i < 3; i++) {
            var it = row[i] as Array;
            var val = it[1] as String;
            var unit = it[2] as String;
            var gw = 26 + 6 + dc.getTextWidthInPixels(val, tf) + 4 + dc.getTextWidthInPixels(unit, sf);
            var gx = i * third + third / 2 - gw / 2;
            icon(dc, gx + 13, cy, it[0] as String, iconColour(it[3] as Number), ic);
            valueUnit(dc, gx + 32, cy, val, tf, CAP_TOP, unit, sf, CAP_SMALL, _fg, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // clock | battery | riding time
    private function topRow(dc as Dc, w as Number, y as Number, full as Boolean) as Void {
        var f = (full ? _top : _nav) as FontResource;
        var ic = (full ? _icons : _iconsS) as FontResource;
        var isz = full ? 32 : 26;
        icon(dc, 10 + isz / 2, y, "G", _grey, ic);
        text(dc, 10 + isz + 6, y, f, clock(System.getClockTime().hour, System.getClockTime().min), _fg, Graphics.TEXT_JUSTIFY_LEFT);

        var mv = duration(_moving);
        var mw = dc.getTextWidthInPixels(mv, f);
        text(dc, w - 10, y, f, mv, _fg, Graphics.TEXT_JUSTIFY_RIGHT);
        icon(dc, w - 10 - mw - 6 - isz / 2, y, "H", iconColour(7), ic);

        // the Edge's battery: outline, filled to the level, and its %
        var pct = System.getSystemStats().battery;
        var n = ((pct + 2.5) / 5).toNumber();
        if (n < 0) { n = 0; } else if (n > 20) { n = 20; }
        var pf = (full ? _unit : _small) as FontResource;
        var ps = pct.toNumber().toString() + "%";
        var pw = dc.getTextWidthInPixels(ps, pf);
        var bx = w / 2 - (isz + 4 + pw) / 2 + isz / 2;
        icon(dc, bx, y, "J", _grey, ic);
        icon(dc, bx, y, (0x100 + n).toChar().toString(), batteryColour(pct), ic);
        text(dc, bx + isz / 2 + 4, y, pf, ps, _fg, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // distance | total ascent
    private function totals(dc as Dc, w as Number, y0 as Number, y1 as Number, full as Boolean, metric as Boolean) as Void {
        var f = (full ? _mid : _top) as FontResource;
        var cap = full ? CAP_MID : CAP_TOP;
        var uf = (full ? _unit : _small) as FontResource;
        var uc = full ? CAP_UNIT : CAP_SMALL;
        var ic = (full ? _icons : _iconsS) as FontResource;
        var isz = full ? 32 : 26;
        var cy = (y0 + y1) / 2;
        var dist = _dist;
        var asc = _ascent;
        var items = [
            ["E", dist != null ? fmt1(distIn(dist, metric)) : "--", metric ? "km" : "mi", 4],
            ["F", asc != null ? thousands(metric ? asc : (asc * 3.28084 + 0.5).toNumber()) : "--", metric ? "m" : "ft", 5]
        ];
        for (var i = 0; i < 2; i++) {
            var it = items[i] as Array;
            var val = it[1] as String;
            var unit = it[2] as String;
            var gw = isz + 6 + dc.getTextWidthInPixels(val, f) + 4 + dc.getTextWidthInPixels(unit, uf);
            var cx = (i == 0 ? w / 4 : 3 * w / 4);
            var gx = cx - gw / 2;
            icon(dc, gx + isz / 2, cy, it[0] as String, iconColour(it[3] as Number), ic);
            valueUnit(dc, gx + isz + 6, cy, val, f, cap, unit, uf, uc, _fg, Graphics.TEXT_JUSTIFY_LEFT);
        }
        vline(dc, w / 2, y0 + 12, y1 - 12);
    }

    // A cell's symbol and number; the bar (if any) is drawn by the caller
    private function cellTop(dc as Dc, x0 as Number, x1 as Number, y0 as Number, h as Number,
                             glyph as String, gcol as Number, ic as FontResource?, hasBar as Boolean,
                             val as String, vf as FontResource, vc as Number,
                             unit as String, uf as FontResource, uc as Number, vcol as Number) as Void {
        var cx = (x0 + x1) / 2;
        icon(dc, cx, y0 + h * 17 / 100, glyph, gcol, ic as FontResource);
        var vy = y0 + h * (hasBar ? 46 : 58) / 100;
        valueUnit(dc, cx, vy, val, vf, vc, unit, uf, uc, vcol, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // The speed bar: 0 to the ride's max speed, filled to now, a dot at the average
    private function speedBar(dc as Dc, x0 as Number, x1 as Number, y as Number, metric as Boolean,
                              lf as FontResource, lc as Number) as Void {
        var col = iconColour(0);
        var mx = _maxSpeed;
        roundRect(dc, x0, y, x1 - x0, BAR, mix(col, 0.28));
        if (mx == null || mx < 0.5) { return; }
        var speed = _speed;
        var avg = _avgSpeed;
        var len = (x1 - x0).toFloat();
        var px = x0;
        if (speed != null) {
            px = x0 + (len * clamp(speed / mx)).toNumber();
            roundRect(dc, x0, y, px - x0, BAR, col);
        }
        if (avg != null) { dot(dc, x0 + (len * clamp(avg / mx)).toNumber(), y + BAR / 2); }
        if (speed != null) { marker(dc, px, y); }
        labels(dc, x0, x1, y + BAR + lc / 2 + 9, avg != null ? fmt1(speedIn(avg, metric)) : "--",
               "max " + fmt1(speedIn(mx, metric)), _grey, lf, lc);
    }

    // A zone bar: the zones lit up to now, the line now, the dot the ride average,
    // and (with a font) the average and the zone under its ends
    private function zoneBar(dc as Dc, x0 as Number, x1 as Number, y as Number, v as Number?, avg as Number?,
                             b as Array<Number>, isPower as Boolean, lf as FontResource?, lc as Number) as Void {
        var n = b.size() - 1;
        var gap = 3;
        var seg = ((x1 - x0) - gap * (n - 1)).toFloat() / n;
        var z = zone(v, b);
        for (var i = 0; i < n; i++) {
            var a = x0 + (i * (seg + gap)).toNumber();
            var col = isPower ? powerColour(i) : hrColour(i);
            roundRect(dc, a, y, seg.toNumber(), BAR, mix(col, 0.28));
            if (v != null && i < z) {
                roundRect(dc, a, y, seg.toNumber(), BAR, col);
            } else if (v != null && i == z) {
                roundRect(dc, a, y, zoneX(v, b, x0, seg, gap) - a, BAR, col);
            }
        }
        if (avg != null && avg > 0) { dot(dc, zoneX(avg, b, x0, seg, gap), y + BAR / 2); }
        if (v != null) { marker(dc, zoneX(v, b, x0, seg, gap), y); }
        if (lf != null) {
            var zcol = isPower ? powerColour(z) : hrColour(z);
            labels(dc, x0, x1, y + BAR + lc / 2 + 9, avg != null ? avg.toString() : "--",
                   v != null ? "Z" + (z + 1) : "", zcol, lf, lc);
        }
    }

    private function zoneX(v as Number, b as Array<Number>, x0 as Number, seg as Float, gap as Number) as Number {
        var z = zone(v, b);
        var fr = clamp((v - b[z]).toFloat() / (b[z + 1] - b[z]));
        return x0 + (z * (seg + gap) + seg * fr).toNumber();
    }

    // Under a bar: "• average" on the left, something on the right
    private function labels(dc as Dc, x0 as Number, x1 as Number, y as Number, left as String, right as String,
                            rcol as Number, f as FontResource, cap as Number) as Void {
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x0 + 4, y, 4);
        text(dc, x0 + 13, y, f, left, _grey, Graphics.TEXT_JUSTIFY_LEFT);
        text(dc, x1, y, f, right, rcol, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    private function dot(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(_bg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 7);
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 5);
    }

    private function marker(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x - 2, y - 7, 5, BAR + 14, 2);
    }

    // ------------------------------------------------------------------ helpers

    // A number with its unit set small on the same baseline; returns the width.
    // y is the middle of the digits.
    private function valueUnit(dc as Dc, x as Number, y as Number, val as String, f as FontResource, cap as Number,
                               unit as String, uf as FontResource, ucap as Number, col as Number,
                               just as Number) as Number {
        var vw = dc.getTextWidthInPixels(val, f);
        var uw = unit.length() > 0 ? dc.getTextWidthInPixels(unit, uf) + 4 : 0;
        var x0 = x;
        if (just == Graphics.TEXT_JUSTIFY_CENTER) { x0 = x - (vw + uw) / 2; }
        else if (just == Graphics.TEXT_JUSTIFY_RIGHT) { x0 = x - vw - uw; }
        text(dc, x0, y, f, val, col, Graphics.TEXT_JUSTIFY_LEFT);
        if (uw > 0) {
            var base = y + cap / 2;
            text(dc, x0 + vw + 4, base - ucap / 2, uf, unit, _grey, Graphics.TEXT_JUSTIFY_LEFT);
        }
        return vw + uw;
    }

    private function text(dc as Dc, x as Number, y as Number, f as FontResource, s as String, col as Number, just as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, f, s, just | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function icon(dc as Dc, x as Number, y as Number, glyph as String, col as Number, f as FontResource) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, f, glyph, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function roundRect(dc as Dc, x as Number, y as Number, w as Number, h as Number, col as Number) as Void {
        if (w < 1) { return; }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, w, h, 2);
    }

    private function hline(dc as Dc, x0 as Number, x1 as Number, y as Number) as Void {
        dc.setColor(_line, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x0, y - 1, x1 - x0, 2);
    }

    private function vline(dc as Dc, x as Number, y0 as Number, y1 as Number) as Void {
        dc.setColor(_line, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 1, y0, 2, y1 - y0);
    }

    // Zone index (0-based) of a value against zone bounds [min, top 1, top 2, ...]
    private function zone(v as Number?, b as Array<Number>) as Number {
        var n = b.size() - 1;
        if (v == null) { return 0; }
        for (var i = 0; i < n - 1; i++) {
            if (v <= b[i + 1]) { return i; }
        }
        return n - 1;
    }

    private function clamp(f as Float) as Float {
        return f < 0.0 ? 0.0 : (f > 1.0 ? 1.0 : f);
    }

    // Blend a colour into the background (for the unlit part of a bar)
    private function mix(col as Number, t as Float) as Number {
        var out = 0;
        for (var s = 0; s <= 16; s += 8) {
            var a = (col >> s) & 0xFF;
            var b = (_bg >> s) & 0xFF;
            out |= ((a * t + b * (1 - t)).toNumber() & 0xFF) << s;
        }
        return out;
    }

    // Garmin's power zone colours: grey, blue, green, yellow, orange, red, purple
    private function powerColour(z as Number) as Number {
        var c = _dark
            ? [0x9AA3AC, 0x3FA9F5, 0x4CD964, 0xFFD60A, 0xFF9500, 0xFF3B30, 0xBF5AF2]
            : [0x788088, 0x007AE6, 0x14A03C, 0xD7A000, 0xEB6E00, 0xDC1E1E, 0x8C32C8];
        return c[z] as Number;
    }

    // Garmin's heart-rate zone colours: grey, blue, green, orange, red
    private function hrColour(z as Number) as Number {
        var c = _dark
            ? [0x9AA3AC, 0x3FA9F5, 0x4CD964, 0xFF9500, 0xFF3B30]
            : [0x788088, 0x007AE6, 0x14A03C, 0xEB6E00, 0xDC1E1E];
        return c[z] as Number;
    }

    // speed, bolt, heart, crank, distance, ascent, clock, riding time
    private function iconColour(i as Number) as Number {
        var c = _dark
            ? [0x40C8E0, 0xFFD60A, 0xFF3B4F, 0xB18CFF, 0x5AD7A0, 0xEC9660, 0x969EA6, 0xFFB340]
            : [0x008CB4, 0xD7A000, 0xE11E3C, 0x7850DC, 0x149664, 0xB45A1E, 0x5A646E, 0xDC7800];
        return c[i] as Number;
    }

    private function batteryColour(pct as Float) as Number {
        if (pct > 50) { return _dark ? 0x4CD964 : 0x14A03C; }
        if (pct > 20) { return _dark ? 0xFFB340 : 0xDC7800; }
        return _dark ? 0xFF3B30 : 0xDC1E1E;
    }

    private function isMetric() as Boolean {
        return System.getDeviceSettings().distanceUnits == System.UNIT_METRIC;
    }

    private function speedIn(mps as Float, metric as Boolean) as Float {
        return mps * (metric ? 3.6 : 2.236936);
    }

    private function distIn(m as Float, metric as Boolean) as Float {
        return m / (metric ? 1000.0 : 1609.344);
    }

    private function fmt1(f as Float) as String {
        return f.format("%.1f");
    }

    private function thousands(n as Number) as String {
        if (n < 1000) { return n.toString(); }
        return (n / 1000).toString() + "," + (n % 1000).format("%03d");
    }

    private function clock(hour as Number, min as Number) as String {
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        return hour.toString() + ":" + min.format("%02d");
    }

    private function duration(ms as Number) as String {
        var s = ms / 1000;
        if (s >= 3600) {
            return (s / 3600).toString() + ":" + ((s / 60) % 60).format("%02d") + ":" + (s % 60).format("%02d");
        }
        return (s / 60).toString() + ":" + (s % 60).format("%02d");
    }
}
