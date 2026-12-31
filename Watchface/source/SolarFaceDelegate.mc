using Toybox.WatchUi;
using Toybox.Complications;
using Toybox.Lang;
using Toybox.Math;

// FR965 supports hold-to-launch, not single-tap navigation on third-party watch faces.
// Do not subscribe to data updates for navigation; existing cached metrics suffice.
class SolarFaceDelegate extends WatchUi.WatchFaceDelegate {
    var view as SolarView;
    function initialize(v as SolarView) {
        WatchFaceDelegate.initialize();
        view = v;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        if (!(Toybox has :Complications) || !(Complications has :exitTo)) { return false; }
        try {
            var p = clickEvent.getCoordinates();
            var target = view.hitInfo(p[0], p[1]);
            if (target == 0) { return false; }
            var type = target == 1 ? Complications.COMPLICATION_TYPE_CURRENT_WEATHER : Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT;
            Complications.exitTo(new Complications.Id(type));
            return true;
        } catch (e) {
            // Missing/unsupported glance, firmware limitation, or launcher failure.
            // Preserve the clock and do not intercept unrelated presses.
            return false;
        }
    }
}
