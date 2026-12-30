using Toybox.Application;
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Math;
using Toybox.Lang;
using Toybox.Weather;
using Toybox.Position;
using Toybox.Activity;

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
    var temperatureLabel = null;
    var weatherIcon = 1;
    var icons as Lang.Array<Graphics.BitmapType> = [];
    var batteryFont = Graphics.FONT_XTINY;
    var dateFont = Graphics.FONT_XTINY;
    var infoFont = Graphics.FONT_XTINY;
    var solarFont = Graphics.FONT_XTINY;
    var sleepFont = Graphics.FONT_XTINY;
    var cachedCoordinates as Lang.Array<Lang.Numeric> or Null = null;
    var weekdays as Lang.Array<Lang.String> = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    var months as Lang.Array<Lang.String> = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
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
        dc.setPenWidth(4);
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
        if (m < rise - 45 || m > set + 45) { return 0x455475; }
        if (m < rise + 45) { return 0xe59a50; }
        if (m > set - 45) { return 0xd56b59; }
        return 0xe8c86f;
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

    function fineFont(size) {
        try {
            var font = Graphics.getVectorFont({:face => ["RobotoCondensedRegular", "RobotoRegular"], :size => size});
            if (font != null) { return font; }
        } catch (e) {}
        return Graphics.FONT_XTINY;
    }
    function onLayout(dc) {
        batteryFont = fineFont(25);
        dateFont = fineFont(29);
        infoFont = fineFont(29);
        solarFont = fineFont(25);
        sleepFont = fineFont(42);
        icons = [WatchUi.loadResource(Rez.Drawables.WeatherSun), WatchUi.loadResource(Rez.Drawables.WeatherCloud), WatchUi.loadResource(Rez.Drawables.WeatherRain), WatchUi.loadResource(Rez.Drawables.WeatherSnow), WatchUi.loadResource(Rez.Drawables.Bell), WatchUi.loadResource(Rez.Drawables.Sunrise), WatchUi.loadResource(Rez.Drawables.Sunset)];
        try { cachedCoordinates = Application.Storage.getValue("solarLocation") as Lang.Array<Lang.Numeric> or Null; } catch (e) {}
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

    function getSolarLocation(weather) {
        // Read existing Garmin weather or GPS fixes; never turn GPS on or send location externally.
        var location = null;
        if (weather != null) { location = weather.observationLocationPosition; }
        if (location == null) {
            try {
                var info = Position.getInfo();
                if (info != null) { location = info.position; }
            } catch (e) {}
        }
        if (location == null) {
            try { location = Activity.getActivityInfo().currentLocation; } catch (e) {}
        }
        if (location != null) {
            var coords = location.toDegrees() as Lang.Array<Lang.Numeric>;
            if (cachedCoordinates == null || Math.abs(coords[0] - cachedCoordinates[0]) > 0.02 || Math.abs(coords[1] - cachedCoordinates[1]) > 0.02) {
                cachedCoordinates = coords;
                try { Application.Storage.setValue("solarLocation", coords); } catch (e) {}
            }
            return location;
        }
        if (cachedCoordinates != null) {
            return new Position.Location({:latitude => cachedCoordinates[0], :longitude => cachedCoordinates[1], :format => :degrees});
        }
        return null;
    }
    function weatherSymbol(condition) {
        if (condition == Weather.CONDITION_CLEAR || condition == Weather.CONDITION_PARTLY_CLEAR) { return 0; }
        if (condition == Weather.CONDITION_RAIN || condition == Weather.CONDITION_LIGHT_RAIN || condition == Weather.CONDITION_HEAVY_RAIN || condition == Weather.CONDITION_LIGHT_SHOWERS || condition == Weather.CONDITION_HEAVY_SHOWERS || condition == Weather.CONDITION_THUNDERSTORMS || condition == Weather.CONDITION_RAIN_SNOW) { return 2; }
        if (condition == Weather.CONDITION_SNOW || condition == Weather.CONDITION_LIGHT_SNOW || condition == Weather.CONDITION_HEAVY_SNOW) { return 3; }
        return 1;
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
        var interval = sunrise == null && sunset == null ? 1 : 15;
        if (lastWeatherDay == dayKey && lastWeatherMinute >= 0 && minuteKey >= lastWeatherMinute && minuteKey - lastWeatherMinute < interval) { return; }
        lastWeatherMinute = minuteKey;
        lastWeatherDay = dayKey;
        var weather = null;
        try {
            weather = Weather.getCurrentConditions();
            if (weather != null) {
                var temperature = weather.temperature;
                if (temperature != null) {
                    if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) { temperature = temperature * 9.0 / 5 + 32; }
                    temperatureLabel = Math.round(temperature).format("%d") + "°";
                    weatherIcon = weatherSymbol(weather.condition);
                }
            }
        } catch (e) {}
        // Solar data is independent of the temperature. A missing weather fix is not fatal.
        try {
            var location = getSolarLocation(weather);
            if (location != null) {
                sunrise = Weather.getSunrise(location, now);
                sunset = Weather.getSunset(location, now);
                tomorrowSunrise = Weather.getSunrise(location, now.add(new Time.Duration(86400)));
                solarSegments = [];
                if (sunrise != null && sunset != null) { makeSolarSegments(minutes(sunrise), minutes(sunset)); }
            }
        } catch (e) {}
    }
    function drawClock(dc, t) {
        var hour = clockHour(t.hour);
        var digits = [(hour / 10).toNumber(), hour % 10, (t.min / 10).toNumber(), t.min % 10];
        for (var k = 0; k < 4; k++) { dc.drawBitmap(82 + k * 65, 160, glyphs[k < 2 ? 0 : 1][digits[k]]); }
        dc.drawBitmap(345, 213, glyphs[2][(t.sec / 10).toNumber()]);
        dc.drawBitmap(362, 213, glyphs[2][t.sec % 10]);
    }
    function infoPair(dc, center, y, icon, text, font, color) {
        var width = dc.getTextWidthInPixels(text, font);
        var left = center - (26 + 9 + width) / 2;
        dc.drawBitmap(left, y - 13, icons[icon]);
        label(dc, left + 35 + width / 2, y, font, text, color);
    }
    function drawInfo(dc, cx, h) {
        var y = h * 0.71;
        var hasNotifications = notificationCount != null && notificationCount > 0;
        if (temperatureLabel != null) {
            infoPair(dc, hasNotifications ? cx - 62 : cx, y, weatherIcon, temperatureLabel, infoFont, 0xb3b6ba);
        }
        if (hasNotifications) {
            infoPair(dc, temperatureLabel != null ? cx + 62 : cx, y, 4, notificationCount.toString(), infoFont, 0xb3b6ba);
        }
    }
    function drawAlwaysOn(dc, now, t, cx, cy) {
        // AMOLED sleep mode: dim, small minute-only text, no full ring or seconds.
        // Alternate between non-overlapping positions to avoid persistent lit pixels.
        var y = cy + (t.min % 2 == 0 ? -42 : 42);
        is24Hour = System.getDeviceSettings().is24Hour;
        label(dc, cx, y, sleepFont, fmt(now), 0x777777);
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
        label(dc, cx, h * 0.18, batteryFont, battery.format("%d") + "%", 0xa2a5a9);
        label(dc, cx, h * 0.27, dateFont, weekdays[t.day_of_week - 1] + "  " + t.day.format("%02d") + " " + months[t.month - 1], 0xb3b6ba);
        drawClock(dc, t);
        drawInfo(dc, cx, h);
        arc(dc, 55, 125, r, cx, cy, 0x424a55);
        for (var j = 0; j < solarSegments.size(); j++) {
            var segment = solarSegments[j];
            arc(dc, segment[0], segment[1], r, cx, cy, segment[2]);
        }
        var next = null;
        var nextIcon = 5;
        if (sunrise != null && sunset != null) {
            if (now.value() < sunrise.value()) { next = sunrise; }
            else if (now.value() < sunset.value()) { next = sunset; nextIcon = 6; }
            else { next = tomorrowSunrise; }
        }
        if (next != null) { infoPair(dc, cx, h * 0.82, nextIcon, fmt(next), solarFont, 0xa2a5a9); }
        var dot = point(125 - 70 * (t.hour * 60 + t.min) / 1440.0, r, cx, cy);
        dc.setColor(0xdddddd, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dot[0], dot[1], 4);
    }
}
