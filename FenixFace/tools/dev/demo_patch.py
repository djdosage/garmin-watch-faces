import sys, os
root = sys.argv[1]
m = os.path.join(root, "shared/source/Metric.mc")
s = open(m).read()
def sub(old, new):
    global s
    assert old in s, old[:70]
    s = s.replace(old, new, 1)
sub("""    function text(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
""", """    function text(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
        var demo = {HEART => "64", ACTIVE_CAL => "412", TOTAL_CAL => "2,140", NOTIFS => "3", STEPS => "8,432",
                    DISTANCE => "4.0mi", FLOORS => "12", INTENSITY => "145", BODY_BATT => "72", STRESS => "28",
                    BATTERY => "78%", SUN => "4:41p", UV => "2", RUN_WEEK => "15.3mi", BIKE_WEEK => "53.6mi",
                    ALTITUDE => "4,068ft", NEXT_EVENT => "Next 2:00 PM", WEATHER => "61°"}[m];
        if (demo != null) {
            return demo as String;
        }
""")
sub("""    function fraction(m as Number) as Float? {
""", """    function fraction(m as Number) as Float? {
        var demo = {BATTERY => 0.78, BODY_BATT => 0.72, STRESS => 0.28, STEPS => 0.84, FLOORS => 1.0,
                    INTENSITY => 0.97, ACTIVE_CAL => 0.82}[m];
        if (demo != null) {
            return demo as Float;
        }
""")
sub("""    function shortText(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
""", """    function shortText(m as Number, ds as System.DeviceSettings, cc as Weather.CurrentConditions?) as String? {
        var demo = {STEPS => "8.4k", ACTIVE_CAL => "412", TOTAL_CAL => "2.1k", RUN_WEEK => "15.3", BIKE_WEEK => "53.6"}[m];
        if (demo != null) {
            return demo as String;
        }
""")
sub("Icons.battery(dc, x, y, k, c, System.getSystemStats().battery / 100.0);", "Icons.battery(dc, x, y, k, c, 0.78);")
open(m, "w").write(s)
r = os.path.join(root, "ridge/source/RidgeView.mc")
t = open(r).read()
old = '        _bandLabel = labels[_band] as String;\n'
assert old in t
t = t.replace(old, old + """        if (_band == BAND_STEPS) {
            _bandPoints = [7210, 11240, 9420, 10630, 5310, 12080, 8432] as Array<Number>;
            _bandLit = [false, true, false, true, false, true, false] as Array<Boolean>;
            _bandValue = "8,432";
            return;
        }
""", 1)
t = t.replace("var b = System.getSystemStats().battery;", "var b = 78.0;")
open(r, "w").write(t)
print("demo data patched")
