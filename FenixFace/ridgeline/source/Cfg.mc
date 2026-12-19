import Toybox.Application;
import Toybox.Lang;

// What the wearer picked for each slot, cached from Properties.
module Cfg {

    // Property keys, in the order the on-watch menu lists them.
    var SLOT_KEYS = ["gaugeL", "gaugeR", "infoL", "infoR", "ring", "label", "chartL", "chartR", "bottom"];
    var SLOT_NAMES = ["Top left", "Top right", "Upper left", "Upper right", "Ring", "Center", "Graph left", "Graph right", "Bottom"];
    // Metric ids (Fields.mc). Must match resources/settings/properties.xml:
    // steps, floors, sunrise/sunset, weather, battery days, notifications,
    // Body Battery graph, stress graph, heart rate.
    var DEFAULTS = [5, 7, 12, 17, 100, 4, 9, 10, 1];

    // The shared accent palette (Palette.ACCENTS), in its order. It colours
    // the hours (and the newest bar of a heart-rate, steps or altitude graph).
    var ACCENT_NAMES = ["Sage", "Glacier", "Ember", "Lime", "Coral", "Gold", "Violet", "White"];
    const DEFAULT_ACCENT = 1;   // Glacier: a soft blue tint on the hours

    var slots = {};
    var accent = DEFAULT_ACCENT;
    var dirty = true;

    function load() {
        for (var i = 0; i < SLOT_KEYS.size(); i++) {
            slots.put(SLOT_KEYS[i], readNumber(SLOT_KEYS[i], DEFAULTS[i]));
        }
        accent = readNumber("accent", DEFAULT_ACCENT);
        if (accent < 0 || accent >= ACCENT_NAMES.size()) {
            accent = DEFAULT_ACCENT;
        }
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

    function accentColor() {
        return Palette.ACCENTS[accent];
    }

    function isChart(key) {
        return key.equals("chartL") || key.equals("chartR");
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

    function write(key, value) {
        try {
            Application.Properties.setValue(key, value);
        } catch (e) {
        }
    }
}
