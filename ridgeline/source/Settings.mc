import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Reached on the watch: hold UP > Watch Face > (this face) > Customize.
// Works for sideloaded and beta copies, which the phone apps can't configure.

// Opens the menu as soon as it is shown, once. Afterwards it waits for
// START, so backing out of the menu doesn't bounce straight back in.
class SettingsLauncherView extends WatchUi.View {

    var _opened = false;

    function initialize() {
        View.initialize();
    }

    function onShow() {
        if (!_opened) {
            _opened = true;
            SettingsMenu.open();
        }
    }

    function onUpdate(dc) {
        if (dc has :clearClip) {
            dc.clearClip();
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_SMALL,
            "START to edit\nBACK when done", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class SettingsLauncherDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() {
        SettingsMenu.open();
        return true;
    }

    function onMenu() {
        SettingsMenu.open();
        return true;
    }
}

module SettingsMenu {

    function open() {
        var menu = new WatchUi.Menu2({ :title => "Customize" });
        for (var i = 0; i < Cfg.SLOT_KEYS.size(); i++) {
            var key = Cfg.SLOT_KEYS[i];
            menu.addItem(new WatchUi.MenuItem(Cfg.SLOT_NAMES[i], Fields.name(Cfg.slot(key)), key, null));
        }
        menu.addItem(new WatchUi.MenuItem("Accent", Cfg.ACCENT_NAMES[Cfg.accent], "accent", null));
        menu.addItem(new WatchUi.ToggleMenuItem("Seconds", null, "seconds", Cfg.seconds, null));
        WatchUi.pushView(menu, new SettingsMenuDelegate(), WatchUi.SLIDE_IMMEDIATE);
    }
}

class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id.equals("seconds")) {
            Cfg.setSeconds((item as WatchUi.ToggleMenuItem).isEnabled());
            return;
        }
        var isAccent = id.equals("accent");
        var options = Fields.ALL;
        if (isAccent) {
            options = [0, 1, 2, 3, 4, 5, 6];
        } else if (Cfg.isChart(id)) {
            options = Fields.CHARTABLE;
        }
        var current = isAccent ? Cfg.accent : Cfg.slot(id);
        var picker = new WatchUi.Menu2({ :title => item.getLabel() });
        for (var i = 0; i < options.size(); i++) {
            var value = options[i];
            var label = isAccent ? Cfg.ACCENT_NAMES[value] : Fields.name(value);
            picker.addItem(new WatchUi.MenuItem(label, null, value, null));
            if (value == current) {
                picker.setFocus(i);
            }
        }
        WatchUi.pushView(picker, new PickerDelegate(id, item), WatchUi.SLIDE_LEFT);
    }
}

class PickerDelegate extends WatchUi.Menu2InputDelegate {

    var _key;
    var _parent;

    function initialize(key, parent) {
        Menu2InputDelegate.initialize();
        _key = key;
        _parent = parent;
    }

    function onSelect(item) {
        var value = item.getId();
        if (_key.equals("accent")) {
            Cfg.setAccent(value);
            _parent.setSubLabel(Cfg.ACCENT_NAMES[value]);
        } else {
            Cfg.setSlot(_key, value);
            _parent.setSubLabel(Fields.name(value));
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
