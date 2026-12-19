import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class RidgelineApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        Cfg.load();
    }

    function onStop(state) {
    }

    function getInitialView() {
        return [new RidgelineView(), new RidgelineDelegate()];
    }

    // On a fenix 8 this must return a plain View, not a Menu2: a Menu2
    // returned directly works in the simulator, but the watch then offers
    // no "Customize" entry at all. The launcher view opens the menu itself.
    function getSettingsView() {
        return [new SettingsLauncherView(), new SettingsLauncherDelegate()];
    }

    // Phone-side settings (only for store installs).
    function onSettingsChanged() {
        Cfg.load();
        WatchUi.requestUpdate();
    }
}

class RidgelineDelegate extends WatchUi.WatchFaceDelegate {

    function initialize() {
        WatchFaceDelegate.initialize();
    }

    // Drawing the seconds in low-power mode cost too much: stop doing it.
    function onPowerBudgetExceeded(info) {
        Cfg.disablePartial();
    }
}
