import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class TitanApp extends Application.AppBase {

    private var _view as TitanView?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new TitanView();
        _view = view;
        return [view, new FaceDelegate(view)];
    }

    // Settings changed in Garmin Connect / Connect IQ app
    function onSettingsChanged() as Void {
        var view = _view;
        if (view != null) {
            view.loadSettings();
        }
        WatchUi.requestUpdate();
    }
}

