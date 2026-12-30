using Toybox.Application;
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Math;
using Toybox.Lang;
using Toybox.Weather;

class SolarApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() { return [new SolarView()]; }
}

class SolarView extends WatchUi.WatchFace {
    var sleeping = false;
    var glyphs as Lang.Array<Lang.Array<Graphics.BitmapType>> = [];
    var ticks as Lang.Array<Lang.Array<Lang.Numeric>> = [];
    var lastMinute = -1;
    var lastWeatherMinute = -1;
    var lastWeatherDay = -1;
    var battery = 0;
    var notificationCount = 0;
    var temperatureLabel = "--";
    var sunrise = null;
    var sunset = null;
    var tomorrowSunrise = null;
    var solarSegments as Lang.Array<Lang.Array<Lang.Number>> = [];
    var is24Hour = true;

    function initialize() { WatchFace.initialize(); }
    function onEnterSleep() { sleeping = true; }
    function onExitSleep() { sleeping = false; lastMinute = -1; WatchUi.requestUpdate(); }

    function batteryColor(b) {
        if (b > 60) { return 0x639879; }
        if (b > 30) { return 0xc3b35e; }
        if (b > 15) { return 0xc58a50; }
        return 0xae555a;
    }

    // Design angles grow clockwise from 3 o'clock. Garmin angles grow counterclockwise.
    function point(angle, r, cx, cy) as Lang.Array<Lang.Numeric> {
        var a = angle * Math.PI / 180.0;
        return [cx + r * Math.cos(a), cy + r * Math.sin(a)];
    }
    function angleForDc(a) { return (360 - a) % 360; }
    function arc(dc, a, b, r, cx, cy, col) {
        // Equal native arc endpoints draw a complete circle, not an empty arc.
        if (b.toNumber() <= a.toNumber()) { return; }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, angleForDc(a.toNumber()), angleForDc(b.toNumber()));
    }
    function label(dc, x, y, font, s, col) {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
    function minutes(m) {
        var t = Gregorian.info(m, Time.FORMAT_SHORT);
        return t.hour * 60 + t.min;
    }
    function clockHour(hour) {
        if (is24Hour) { return hour; }
        return hour % 12 == 0 ? 12 : hour % 12;
    }
    function fmt(m) {
        var t = Gregorian.info(m, Time.FORMAT_SHORT);
        return clockHour(t.hour).format("%02d") + ":" + t.min.format("%02d");
    }
    function solarColor(m, rise, set) {
        if (m < rise - 45 || m > set + 45) { return 0x394963; }
        if (m < rise + 45) { return 0xc98c58; }
        if (m > set - 45) { return 0xb66a52; }
        return 0xd6bf79;
    }
    function makeSolarSegments(sr, ss) {
        // Combine adjoining colors into at most five native arcs rather than 70 per-degree loops.
        solarSegments = [];
        var start = 55;
        var color = solarColor(69 * 1440.0 / 70, sr, ss);
        for (var j = 1; j < 70; j++) {
            var nextColor = solarColor((69 - j) * 1440.0 / 70, sr, ss);
            if (nextColor != color) {
                solarSegments.add([start, 55 + j, color]);
                start = 55 + j;
                color = nextColor;
            }
        }
        solarSegments.add([start, 125, color]);
    }

    function onLayout(dc) {
        glyphs = [
            [(WatchUi.loadResource(Rez.Drawables.Hour0) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour1) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour2) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour3) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour4) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour5) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour6) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour7) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour8) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Hour9) as Graphics.BitmapType)],
            [(WatchUi.loadResource(Rez.Drawables.Minute0) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute1) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute2) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute3) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute4) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute5) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute6) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute7) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute8) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Minute9) as Graphics.BitmapType)],
            [(WatchUi.loadResource(Rez.Drawables.Second0) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second1) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second2) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second3) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second4) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second5) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second6) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second7) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second8) as Graphics.BitmapType), (WatchUi.loadResource(Rez.Drawables.Second9) as Graphics.BitmapType)]
        ];
        ticks = [];
        var w = dc.getWidth();
        var r = w * 0.43;
        var cx = w / 2;
        var cy = dc.getHeight() / 2;
        for (var i = 0; i < 60; i++) {
            var p = point(i * 6 - 90, r, cx, cy);
            var q = point(i * 6 - 90, r - (i % 5 == 0 ? 12 : 5), cx, cy);
            ticks.add([p[0], p[1], q[0], q[1]]);
        }
    }

    function refreshData(now) {
        var minuteKey = (now.value() / 60).toNumber();
        var date = Gregorian.info(now, Time.FORMAT_SHORT);
        var dayKey = date.year * 10000 + date.month * 100 + date.day;
        if (minuteKey != lastMinute) {
            lastMinute = minuteKey;
            var settings = System.getDeviceSettings();
            is24Hour = settings.is24Hour;
            battery = System.getSystemStats().battery;
            if (settings has :notificationCount) { notificationCount = settings.notificationCount; }
        }
        // Garmin weather is cached and generally refreshed every 15 minutes. Solar only needs
        // to be recalculated periodically; do not make weather calls on each wake-mode second.
        if (lastWeatherDay == dayKey && lastWeatherMinute >= 0 && minuteKey >= lastWeatherMinute && minuteKey - lastWeatherMinute < 15) { return; }
        lastWeatherMinute = minuteKey;
        lastWeatherDay = dayKey;
        temperatureLabel = "--";
        sunrise = null;
        sunset = null;
        tomorrowSunrise = null;
        solarSegments = [];
        try {
            var weather = Weather.getCurrentConditions();
            if (weather != null) {
                var temperature = weather.temperature;
                if (temperature != null) {
                    if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) { temperature = temperature * 9.0 / 5 + 32; }
                    temperatureLabel = Math.round(temperature).format("%d") + "°";
                }
                // The SDK requires a real Position.Location; null does not compile.
                var location = weather.observationLocationPosition;
                if (location != null) {
                    sunrise = Weather.getSunrise(location, now);
                    sunset = Weather.getSunset(location, now);
                    tomorrowSunrise = Weather.getSunrise(location, now.add(new Time.Duration(86400)));
                    if (sunrise != null && sunset != null) { makeSolarSegments(minutes(sunrise), minutes(sunset)); }
                }
            }
        } catch (e) {
            // Weather can be stale or unavailable without a connected phone. Keep a working clock.
            sunrise = null;
            sunset = null;
            tomorrowSunrise = null;
            solarSegments = [];
        }
    }
    function drawClock(dc, t) {
        var hour = clockHour(t.hour);
        var digits = [(hour / 10).toNumber(), hour % 10, (t.min / 10).toNumber(), t.min % 10];
        for (var k = 0; k < 4; k++) { dc.drawBitmap(82 + k * 65, 160, glyphs[k < 2 ? 0 : 1][digits[k]]); }
        dc.drawBitmap(345, 213, glyphs[2][(t.sec / 10).toNumber()]);
        dc.drawBitmap(362, 213, glyphs[2][t.sec % 10]);
    }
    function drawInfo(dc, cx, h) {
        var y = h * 0.72;
        label(dc, cx - 52, y, Graphics.FONT_SMALL, temperatureLabel, 0xaaaaaa);
        if (notificationCount != null && notificationCount > 0) {
            label(dc, cx + 52, y, Graphics.FONT_SMALL, notificationCount.toString(), 0xaaaaaa);
        }
        dc.setColor(0xaaaaaa, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        var x = cx - 85;
        dc.drawCircle(x, y - 3, 5);
        dc.drawLine(x - 8, y + 5, x + 8, y + 5);
        if (notificationCount != null && notificationCount > 0) {
            x = cx + 26;
            dc.drawArc(x, y, 7, Graphics.ARC_CLOCKWISE, 180, 0);
            dc.drawLine(x - 7, y, x - 7, y + 5);
            dc.drawLine(x + 7, y, x + 7, y + 5);
            dc.drawLine(x - 9, y + 5, x + 9, y + 5);
        }
    }
    function drawAlwaysOn(dc, now, t, cx, cy) {
        // AMOLED sleep mode: dim, small minute-only text, no full ring or seconds.
        // Alternate between non-overlapping positions to avoid persistent lit pixels.
        var y = cy + (t.min % 2 == 0 ? -42 : 42);
        is24Hour = System.getDeviceSettings().is24Hour;
        label(dc, cx, y, Graphics.FONT_NUMBER_MEDIUM, fmt(now), 0x777777);
    }
    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var r = w * 0.43;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var now = Time.now();
        var t = Gregorian.info(now, Time.FORMAT_SHORT);
        if (sleeping) { drawAlwaysOn(dc, now, t, cx, cy); return; }
        refreshData(now);
        dc.setPenWidth(1);
        for (var i = 0; i < ticks.size(); i++) {
            var line = ticks[i];
            dc.setColor(i % 5 == 0 ? 0x888b90 : 0x36383b, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(line[0], line[1], line[2], line[3]);
        }
        arc(dc, 235, 305, r, cx, cy, 0x48484b);
        arc(dc, 235, 235 + 70 * battery / 100.0, r, cx, cy, batteryColor(battery));
        label(dc, cx, h * 0.18, Graphics.FONT_TINY, battery.format("%d") + "%", 0x999999);
        label(dc, cx, h * 0.27, Graphics.FONT_SMALL, t.day.format("%02d") + " / " + t.month.format("%02d"), 0xaaaaaa);
        drawClock(dc, t);
        drawInfo(dc, cx, h);
        arc(dc, 55, 125, r, cx, cy, 0x394963);
        for (var j = 0; j < solarSegments.size(); j++) {
            var segment = solarSegments[j];
            arc(dc, segment[0], segment[1], r, cx, cy, segment[2]);
        }
        var next = null;
        if (sunrise != null && sunset != null) {
            if (now.value() < sunrise.value()) { next = sunrise; }
            else if (now.value() < sunset.value()) { next = sunset; }
            else { next = tomorrowSunrise; }
        }
        label(dc, cx, h * 0.82, Graphics.FONT_TINY, next == null ? "--:--" : fmt(next), 0xaaaaaa);
        var dot = point(125 - 70 * (t.hour * 60 + t.min) / 1440.0, r, cx, cy);
        dc.setColor(0xdddddd, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dot[0], dot[1], 4);
    }
}
