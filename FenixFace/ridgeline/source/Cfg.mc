import Toybox.Application;
import Toybox.Lang;

// What the wearer picked for each slot, cached from Properties.
module Cfg {

    // Property keys, in the order the on-watch menu lists them.
    var SLOT_KEYS = ["gaugeL", "gaugeR", "infoL", "infoR", "ring", "label", "chartL", "chartR", "bottom"];
    var SLOT_NAMES = ["Top left", "Top right", "Upper left", "Upper right", "Ring", "Center", "Graph left", "Graph right", "Bottom"];
    // Must match resources/settings/properties.xml.
    var DEFAULTS = [3, 1, 13, 12, 10, 7, 6, 1, 6];

    // 64-colour MIP palette values only.
    var ACCENT_NAMES = ["White", "Red", "Orange", "Yellow", "Green", "Blue", "Purple"];
    var ACCENT_COLORS = [0xFFFFFF, 0xFF0000, 0xFF5500, 0xFFAA00, 0x00FF00, 0x00AAFF, 0xAA55FF];

    var slots = {};
    var accent = 0;
    var seconds = true;
    var partialOk = true;
    var dirty = true;

    function load() {
        for (var i = 0; i < SLOT_KEYS.size(); i++) {
            slots.put(SLOT_KEYS[i], readNumber(SLOT_KEYS[i], DEFAULTS[i]));
        }
        accent = readNumber("accent", 0);
        if (accent < 0 || accent >= ACCENT_COLORS.size()) {
            accent = 0;
        }
        seconds = readBool("seconds", true);
        dirty = true;
    }

    function slot(key) {
        var v = slots.get(key);
        if (v == null) {
            return 0;
        }
        return v;
    }

    function setSlot(key, value) {
        slots.put(key, value);
        write(key, value);
        dirty = true;
    }

    function setAccent(index) {
        accent = index;
        write("accent", index);
    }

    function setSeconds(on) {
        seconds = on;
        write("seconds", on);
    }

    function accentColor() {
        return ACCENT_COLORS[accent];
    }

    function isChart(key) {
        return key.equals("chartL") || key.equals("chartR");
    }

    function disablePartial() {
        partialOk = false;
    }

    // True once after any change that should rebuild the graphs.
    function takeDirty() {
        var was = dirty;
        dirty = false;
        return was;
    }

    function readNumber(key, fallback) {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Lang.Number) {
                return v;
            }
        } catch (e) {
        }
        return fallback;
    }

    function readBool(key, fallback) {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Lang.Boolean) {
                return v;
            }
        } catch (e) {
        }
        return fallback;
    }

    function write(key, value) {
        try {
            Application.Properties.setValue(key, value);
        } catch (e) {
        }
    }
}
