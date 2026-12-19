import Toybox.Complications;
import Toybox.Lang;
import Toybox.WatchUi;

// Touch-and-hold on a data area opens Garmin's own page for that data
// (heart rate, Body Battery, weather, ...), unless the face claims the spot
// itself (FaceBase.onHold). Holding anywhere else, such as the time, falls
// through to the watch's normal watch-face menu.
(:engine)
class FaceDelegate extends WatchUi.WatchFaceDelegate {

    private var _view as FaceBase;

    function initialize(view as FaceBase) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Boolean {
        var xy = clickEvent.getCoordinates();
        if (_view.onHold(xy[0], xy[1])) {
            return true;
        }
        var type = _view.complicationAt(xy[0], xy[1]);
        if (type == null) {
            return false;
        }
        try {
            Complications.exitTo(new Complications.Id(type));
            return true;
        } catch (e) {
            // That page isn't available on this watch: let the system handle the hold
            return false;
        }
    }
}
