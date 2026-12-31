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
    var glowBitmap as Graphics.BitmapType or Null = null;
    var glowOptions = null;
    var glowUnavailable = false;
    // IDs are cheap; don't allocate all 30 full-size glyphs at startup.
    var glyphIds as Lang.Array<Lang.Array<Lang.ResourceId>> = [
        [Rez.Drawables.Hour0, Rez.Drawables.Hour1, Rez.Drawables.Hour2, Rez.Drawables.Hour3, Rez.Drawables.Hour4, Rez.Drawables.Hour5, Rez.Drawables.Hour6, Rez.Drawables.Hour7, Rez.Drawables.Hour8, Rez.Drawables.Hour9],
        [Rez.Drawables.Minute0, Rez.Drawables.Minute1, Rez.Drawables.Minute2, Rez.Drawables.Minute3, Rez.Drawables.Minute4, Rez.Drawables.Minute5, Rez.Drawables.Minute6, Rez.Drawables.Minute7, Rez.Drawables.Minute8, Rez.Drawables.Minute9],
        [Rez.Drawables.Second0, Rez.Drawables.Second1, Rez.Drawables.Second2, Rez.Drawables.Second3, Rez.Drawables.Second4, Rez.Drawables.Second5, Rez.Drawables.Second6, Rez.Drawables.Second7, Rez.Drawables.Second8, Rez.Drawables.Second9]
    ];
    var slotBitmaps as Lang.Array<Graphics.BitmapType or Null> = [null, null, null, null];
    var slotValues as Lang.Array<Lang.Number> = [-1, -1, -1, -1];
    var secondsBitmaps as Lang.Array<Graphics.BitmapType or Null> = [null,null,null,null,null,null,null,null,null,null];
    var ticks as Lang.Array<Lang.Array<Lang.Numeric>> = [];
    var lastMinute = -1;
    var lastWeatherMinute = -1;
    var lastWeatherDay = -1;
    var lastSolarDay = -1;
    var lastZone = null;
    var lastDst = null;
    var lastTemperatureUnits = null;
    var lastSolarLat = null;
    var lastSolarLon = null;
    var lastTemperatureMinute = -1;
    var batteryLabel = "--%";
    var dateLabel = "";
    var notificationLabel = "";
    var nextSolarLabel = null;
    var nextSolarIcon = 5;
    var solarDot as Lang.Array<Lang.Numeric> or Null = null;
    var displayRadius = 0.0;
    var battery = -1;
    var notificationCount = 0;
    var temperatureLabel = null;
    var weatherIcon = 1;
    var iconIds as Lang.Array<Lang.ResourceId> = [Rez.Drawables.WeatherSun, Rez.Drawables.WeatherCloud, Rez.Drawables.WeatherRain, Rez.Drawables.WeatherSnow, Rez.Drawables.Bell, Rez.Drawables.Sunrise, Rez.Drawables.Sunset];
    var icons as Lang.Array<Graphics.BitmapType or Null> = [null,null,null,null,null,null,null];
    var metaFont = Graphics.FONT_XTINY;
    var smallFont = Graphics.FONT_XTINY;
    var fontsReady = false;
    var stage = "START";
    var cachedLocation as Position.Location or Null = null;
    var batterySegments as Lang.Array<Lang.Array<Lang.Number>> = [];
    var weekdays as Lang.Array<Lang.String> = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    var months as Lang.Array<Lang.String> = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    var sunrise = null;
    var sunset = null;
    var tomorrowSunrise = null;
    var solarSegments as Lang.Array<Lang.Array<Lang.Number>> = [];
    var is24Hour = true;

    function initialize() { WatchFace.initialize(); }
    function onEnterSleep() { sleeping = true; }
    function onExitSleep() {
        sleeping = false;
        // A gesture refreshes notification/settings data, but does not force weather/GPS reads.
        lastMinute = -1;
        WatchUi.requestUpdate();
    }

    function blend(c1, c2, amount) as Lang.Number {
        var a = (amount < 0 ? 0.0 : (amount > 1 ? 1.0 : amount)).toFloat();
        var red = Math.round(((c1 >> 16) & 255) * (1.0-a) + ((c2 >> 16) & 255) * a).toNumber();
        var green = Math.round(((c1 >> 8) & 255) * (1.0-a) + ((c2 >> 8) & 255) * a).toNumber();
        var blue = Math.round((c1 & 255) * (1.0-a) + (c2 & 255) * a).toNumber();
        return (red << 16) | (green << 8) | blue;
    }
    function batteryColor(b) as Lang.Number {
        if (b <= 20) { return blend(0xc05761, 0xe0965e, b/20.0); }
        if (b <= 45) { return blend(0xe0965e, 0xe0c972, (b-20)/25.0); }
        if (b <= 80) { return blend(0xe0c972, 0x75ad89, (b-45)/35.0); }
        return blend(0x75ad89, 0x93c49f, (b-80)/20.0);
    }
    function makeBatterySegments(b) {
        batterySegments = [];
        var length = Math.round(70 * b / 100.0).toNumber();
        // A subtle gradient along the filled arc, and continuous colour as charge changes.
        for (var i = 0; i < length; i += 3) {
            var end = (i+3 < length ? i+3 : length);
            var f = (i+end)/2.0/length;
            var level = b - 22.0*(1.0-f);
            batterySegments.add([235+i, 235+end, batteryColor(level)]);
        }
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
    function fmtSide(moment) {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return clockHour(info.hour).format("%d") + ":" + info.min.format("%02d");
    }
    function solarColor(m, rise, set) as Lang.Number {
        var night = 0x52658b;
        var dawn = 0xeda85c;
        var daylight = 0xefd17c;
        var dusk = 0xdf7b67;
        // Limit twilight on very short winter days so dawn and dusk never overlap.
        var twilight = (set-rise)/2.0 < 75 ? (set-rise)/2.0 : 75.0;
        if (twilight <= 0) { return night; }
        if (m < rise-75 || m > set+75) { return night; }
        if (m < rise) { return blend(night, dawn, (m-(rise-75))/75.0); }
        if (m < rise+twilight) { return blend(dawn, daylight, (m-rise)/twilight); }
        if (m <= set-twilight) { return daylight; }
        if (m < set) { return blend(daylight, dusk, (m-(set-twilight))/twilight); }
        return blend(dusk, night, (m-set)/75.0);
    }
    function makeSolarSegments(sr, ss) {
        // Cache the blend once per refresh; merge all adjoining identical colors.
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
        // A lightweight layout: defer all bitmap and font loading until rendering needs it.
        slotBitmaps = [null, null, null, null];
        slotValues = [-1, -1, -1, -1];
        secondsBitmaps = [null,null,null,null,null,null,null,null,null,null];
        icons = [null,null,null,null,null,null,null];
        fontsReady = false;
        ticks = [];
        var w = dc.getWidth();
        // Independent seconds/minute tick radius, nearly touching the usable screen edge.
        var r = w * 0.494;
        displayRadius = w * 0.475;
        lastMinute = -1;
        var cx = w / 2;
        var cy = dc.getHeight() / 2;
        for (var i = 0; i < 60; i++) {
            var p = point(i * 6 - 90, r, cx, cy);
            var q = point(i * 6 - 90, r - (i % 5 == 0 ? 12 : 5), cx, cy);
            ticks.add([p[0], p[1], q[0], q[1]]);
        }
    }

    function getSolarLocation(weather) {
        // Access existing weather/GPS fixes only: no active GPS and no disk writes in onUpdate.
        var location = null;
        try { if (weather != null) { location = weather.observationLocationPosition; } } catch (e) {}
        if (location == null) {
            try { location = Activity.getActivityInfo().currentLocation; } catch (e) {}
        }
        if (location != null) { cachedLocation = location; }
        return cachedLocation;
    }
    function weatherSymbol(condition) {
        if (condition == Weather.CONDITION_CLEAR || condition == Weather.CONDITION_PARTLY_CLEAR || condition == Weather.CONDITION_MOSTLY_CLEAR || condition == Weather.CONDITION_FAIR) { return 0; }
        if (condition == Weather.CONDITION_RAIN || condition == Weather.CONDITION_LIGHT_RAIN || condition == Weather.CONDITION_HEAVY_RAIN || condition == Weather.CONDITION_LIGHT_SHOWERS || condition == Weather.CONDITION_HEAVY_SHOWERS || condition == Weather.CONDITION_THUNDERSTORMS || condition == Weather.CONDITION_RAIN_SNOW || condition == Weather.CONDITION_SHOWERS || condition == Weather.CONDITION_SCATTERED_SHOWERS || condition == Weather.CONDITION_DRIZZLE || condition == Weather.CONDITION_FREEZING_RAIN || condition == Weather.CONDITION_LIGHT_RAIN_SNOW || condition == Weather.CONDITION_HEAVY_RAIN_SNOW || condition == Weather.CONDITION_SCATTERED_THUNDERSTORMS || condition == Weather.CONDITION_CHANCE_OF_SHOWERS || condition == Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN || condition == Weather.CONDITION_UNKNOWN_PRECIPITATION) { return 2; }
        if (condition == Weather.CONDITION_SNOW || condition == Weather.CONDITION_LIGHT_SNOW || condition == Weather.CONDITION_HEAVY_SNOW || condition == Weather.CONDITION_FLURRIES || condition == Weather.CONDITION_SLEET || condition == Weather.CONDITION_WINTRY_MIX || condition == Weather.CONDITION_ICE_SNOW) { return 3; }
        return 1;
    }
    function refreshSolar(now, date, location as Position.Location or Null, dayKey) {
        if (location == null) { return; }
        var coords = (location as Position.Location).toDegrees();
        // Roughly kilometre-scale sensitivity: refresh on a real move, date or zone change.
        if (lastSolarDay == dayKey && lastSolarLat != null && lastSolarLon != null &&
            Math.abs(coords[0] - lastSolarLat) < 0.01 && Math.abs(coords[1] - lastSolarLon) < 0.01) { return; }

        // Query around local noon, avoiding a date-change ambiguity close to midnight.
        var noon = now.add(new Time.Duration((12-date.hour)*3600-date.min*60-date.sec));
        var newRise = Weather.getSunrise(location, noon);
        var newSet = Weather.getSunset(location, noon);
        var nextRise = Weather.getSunrise(location, noon.add(new Time.Duration(86400)));
        sunrise = newRise;
        sunset = newSet;
        tomorrowSunrise = nextRise;
        solarSegments = [];
        if (newRise != null && newSet != null && minutes(newRise) < minutes(newSet)) {
            makeSolarSegments(minutes(newRise), minutes(newSet));
        }
        // Polar-day/night null results are valid. Do not retry every minute.
        lastSolarLat = coords[0];
        lastSolarLon = coords[1];
        lastSolarDay = dayKey;
    }
    function refreshWeather(now, date, minuteKey, dayKey, settings) {
        var interval = temperatureLabel == null || cachedLocation == null ? 5 : 15;
        if (lastWeatherDay == dayKey && lastWeatherMinute >= 0 &&
            minuteKey >= lastWeatherMinute && minuteKey-lastWeatherMinute < interval) { return; }
        lastWeatherMinute = minuteKey;
        lastWeatherDay = dayKey;
        var weather = null;
        try {
            weather = Weather.getCurrentConditions();
            if (weather != null && weather.temperature != null) {
                var observation = weather.observationTime;
                // Never keep showing a temperature from hours ago as current.
                if (observation == null || (now.value()-observation.value() <= 10800 &&
                    now.value()-observation.value() >= -300)) {
                    var temperature = weather.temperature;
                    if (settings.temperatureUnits == System.UNIT_STATUTE) { temperature = temperature * 9.0 / 5 + 32; }
                    temperatureLabel = Math.round(temperature).format("%d") + "°";
                    weatherIcon = weatherSymbol(weather.condition);
                    lastTemperatureMinute = observation == null ? minuteKey : (observation.value()/60).toNumber();
                } else {
                    temperatureLabel = null;
                }
            }
        } catch (e) {}
        if (lastTemperatureMinute < 0 || minuteKey-lastTemperatureMinute > 180 ||
            minuteKey-lastTemperatureMinute < -5) { temperatureLabel = null; }
        // Solar data is independent of temperature; no active GPS or network calls.
        try { refreshSolar(now, date, getSolarLocation(weather), dayKey); } catch (e) {}
    }
    function refreshData(now, t, cx, cy) {
        var minuteKey = (now.value() / 60).toNumber();
        if (minuteKey == lastMinute) { return; }
        var dayKey = t.year * 10000 + t.month * 100 + t.day;
        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();
        var zone = clock.timeZoneOffset;
        if (lastZone != zone || lastDst != clock.dst || (lastMinute >= 0 && minuteKey < lastMinute)) {
            lastWeatherMinute = -1;
            lastSolarDay = -1;
            lastZone = zone;
            lastDst = clock.dst;
        }
        is24Hour = settings.is24Hour;
        if (lastTemperatureUnits != settings.temperatureUnits) {
            lastTemperatureUnits = settings.temperatureUnits;
            lastWeatherMinute = -1;
            temperatureLabel = null;
        }
        // Round once: tiny fractional battery fluctuations must not rebuild the arc.
        try {
            var currentBattery = Math.round(System.getSystemStats().battery).toNumber();
            currentBattery = currentBattery < 0 ? 0 : (currentBattery > 100 ? 100 : currentBattery);
            if (currentBattery != battery) {
                battery = currentBattery;
                makeBatterySegments(battery);
                batteryLabel = battery.format("%d") + "%";
            }
        } catch (e) {}
        notificationCount = 0;
        if (settings has :notificationCount && settings.notificationCount != null) {
            notificationCount = settings.notificationCount;
        }
        notificationLabel = notificationCount.toString();
        dateLabel = weekdays[t.day_of_week - 1] + " " + t.day.format("%02d") + " " + months[t.month - 1];

        // Drop yesterday's schedules before trying the new date or time zone.
        if (lastSolarDay != dayKey) {
            sunrise = null; sunset = null; tomorrowSunrise = null;
            if (solarSegments.size() != 0) { solarSegments = []; }
        }
        refreshWeather(now, t, minuteKey, dayKey, settings);
        var next = null;
        nextSolarIcon = 5;
        if (sunrise != null && now.value() < sunrise.value()) { next = sunrise; }
        else if (sunset != null && now.value() < sunset.value()) { next = sunset; nextSolarIcon = 6; }
        else if (tomorrowSunrise != null && now.value() < tomorrowSunrise.value()) { next = tomorrowSunrise; }
        nextSolarLabel = next == null ? null : fmtSide(next);
        solarDot = point(125 - 70 * (t.hour * 60 + t.min) / 1440.0, displayRadius, cx, cy);
        lastMinute = minuteKey;
    }
    function ensureFonts() {
        if (fontsReady) { return; }
        fontsReady = true;
        try { metaFont = WatchUi.loadResource(Rez.Fonts.Meta); } catch (e) { metaFont = Graphics.FONT_XTINY; }
        try { smallFont = WatchUi.loadResource(Rez.Fonts.MetaSmall); } catch (e) { smallFont = metaFont; }
    }
    function drawClock(dc, t) {
        var hour = clockHour(t.hour);
        var hourTens = (hour / 10).toNumber();
        var minTens = (t.min / 10).toNumber();
        // Only four large, currently visible digit resources remain referenced.
        for (var k = 0; k < 4; k++) {
            var value = k == 0 ? hourTens : (k == 1 ? hour % 10 : (k == 2 ? minTens : t.min % 10));
            if (slotValues[k] != value || slotBitmaps[k] == null) {
                slotBitmaps[k] = null;
                slotBitmaps[k] = WatchUi.loadResource(glyphIds[k < 2 ? 0 : 1][value]) as Graphics.BitmapType;
                slotValues[k] = value;
            }
            dc.drawBitmap(72 + k * 78, 143, slotBitmaps[k] as Graphics.BitmapType);
        }
        // Small seconds are cached on first use; no repeated resource allocation per second.
        var secTens = (t.sec / 10).toNumber();
        for (var j = 0; j < 2; j++) {
            var sd = j == 0 ? secTens : t.sec % 10;
            if (secondsBitmaps[sd] == null) { secondsBitmaps[sd] = WatchUi.loadResource(glyphIds[2][sd]) as Graphics.BitmapType; }
            dc.drawBitmap(389+16*j, 272, secondsBitmaps[sd] as Graphics.BitmapType);
        }
    }
    function infoPair(dc, center, y, icon, text, font, color) {
        var width = dc.getTextWidthInPixels(text, font);
        var left = center - (26 + 5 + width) / 2;
        if (icons[icon] == null) { icons[icon] = WatchUi.loadResource(iconIds[icon]) as Graphics.BitmapType; }
        if (icons[icon] != null) { dc.drawBitmap(left, y - 13, icons[icon] as Graphics.BitmapType); }
        label(dc, left + 31 + width / 2, y, font, text, color);
    }
    function drawBatteryLabel(dc, cx, y) {
        var width = dc.getTextWidthInPixels(batteryLabel, smallFont);
        var left = cx - (20 + 6 + width)/2;
        dc.setColor(0xc9cdd3, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRectangle(left, y-6, 18, 12);
        dc.fillRectangle(left+18, y-2, 2, 4);
        if (battery > 0) { dc.fillRectangle(left+2, y-4, Math.round(14*battery/100.0), 8); }
        label(dc,left+26+width/2,y,smallFont,batteryLabel,0xc9cdd3);
    }
    function drawBackdrop(dc, cx, cy) {
        // 128 x 128 low-palette source. Dithered bilinear scaling
        // avoids visible rings without holding a full-resolution framebuffer.
        // A caught graphics/resource failure leaves the native ellipse fallback.
        if (!glowUnavailable) {
            try {
                if (glowBitmap == null) {
                    var transform = new Graphics.AffineTransform();
                    transform.setToScale(3.03125, 2.796875);
                    glowOptions = {:transform => transform, :filterMode => Graphics.FILTER_MODE_BILINEAR};
                    glowBitmap = WatchUi.loadResource(Rez.Drawables.WhiteHalo) as Graphics.BitmapType;
                }
                dc.drawBitmap2(cx-194, cy-179, glowBitmap as Graphics.BitmapType, glowOptions);
                return;
            } catch (e) {
                glowUnavailable = true;
                glowBitmap = null;
                glowOptions = null;
            }
        }
        // Centered native fallback, more finely spaced levels if bitmap drawing fails.
        dc.setColor(0x010101, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,188,173);
        dc.setColor(0x010101, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,182,168);
        dc.setColor(0x020202, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,176,162);
        dc.setColor(0x020203, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,170,157);
        dc.setColor(0x030303, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,164,151);
        dc.setColor(0x040404, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,158,145);
        dc.setColor(0x050506, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,152,140);
        dc.setColor(0x060607, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,146,134);
        dc.setColor(0x070808, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,139,129);
        dc.setColor(0x09090a, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,133,123);
        dc.setColor(0x0a0a0b, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,127,117);
        dc.setColor(0x0c0c0d, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,121,112);
        dc.setColor(0x0e0e0f, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,115,106);
        dc.setColor(0x0f1011, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,109,101);
        dc.setColor(0x111213, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,103,95);
        dc.setColor(0x141415, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,97,90);
        dc.setColor(0x161718, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,91,84);
        dc.setColor(0x19191b, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,85,78);
        dc.setColor(0x1c1c1e, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,79,73);
        dc.setColor(0x1f2022, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,73,67);
        dc.setColor(0x242426, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,67,62);
        dc.setColor(0x29292c, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,61,56);
        dc.setColor(0x2f3032, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,55,50);
        dc.setColor(0x363739, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,48,45);
        dc.setColor(0x3e3f42, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,42,39);
        dc.setColor(0x47484a, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,36,34);
        dc.setColor(0x505153, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,30,28);
        dc.setColor(0x58595c, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,24,22);
        dc.setColor(0x5f6063, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,18,17);
        dc.setColor(0x656669, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,12,11);
        dc.setColor(0x68696c, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,6,6);
    }
    function drawInfo(dc, cx, h) {
        var y = h * 0.74;
        var hasNotifications = notificationCount != null && notificationCount > 0;
        if (temperatureLabel != null) {
            infoPair(dc, hasNotifications ? cx - 62 : cx, y, weatherIcon, temperatureLabel, metaFont, 0xc9cdd3);
        }
        if (hasNotifications) {
            infoPair(dc, temperatureLabel != null ? cx + 62 : cx, y, 4, notificationLabel, metaFont, 0xc9cdd3);
        }
    }
    function drawAlwaysOn(dc, now, t, cx, cy) {
        // AMOLED sleep mode: dim, small minute-only text, no full ring or seconds.
        // Alternate between non-overlapping positions to avoid persistent lit pixels.
        var y = cy + (t.min % 2 == 0 ? -42 : 42);
        is24Hour = System.getDeviceSettings().is24Hour;
        label(dc, cx, y, Graphics.FONT_XTINY, clockHour(t.hour).format("%02d") + ":" + t.min.format("%02d"), 0x777777);
    }
    function onUpdate(dc) {
        try { render(dc); } catch (e) {
            // A catchable graphics/data exception must not take down the clock.
            // Show a compact fallback and a diagnostic phase for the next screenshot.
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK); dc.clear();
            var t = Time.now();
            if (sleeping) {
                // A fallback must keep AMOLED sleep dim and minute-only too.
                label(dc, dc.getWidth()/2, dc.getHeight()/2 + ((t.value()/60).toNumber()%2 == 0 ? -42 : 42), Graphics.FONT_XTINY, fmt(t), 0x555555);
                return;
            }
            label(dc, dc.getWidth()/2, dc.getHeight()/2, Graphics.FONT_NUMBER_MILD, fmt(t), 0xdddddd);
            label(dc, dc.getWidth()/2, dc.getHeight()*0.72, Graphics.FONT_XTINY, "SR " + stage, 0x888888);
        }
    }
    function render(dc) {
        stage = "CLOCK";
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var r = w * 0.475;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var now = Time.now();
        var t = Gregorian.info(now, Time.FORMAT_SHORT);
        if (sleeping) { drawAlwaysOn(dc, now, t, cx, cy); return; }
        // A faint central vignette only in wake mode; the AOD stays completely black.
        try { drawBackdrop(dc,cx,cy); } catch (e) {}
        stage = "DATA";
        try { refreshData(now, t, cx, cy); } catch (e) {}
        stage = "RINGS";
        dc.setPenWidth(1);
        // Batch tick colours rather than resetting graphics state sixty times.
        dc.setColor(0x55585e, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < ticks.size(); i++) {
            if (i % 5 == 0) { continue; }
            var line = ticks[i];
            dc.drawLine(line[0], line[1], line[2], line[3]);
        }
        dc.setColor(0x9ca0a6, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < ticks.size(); i += 5) {
            var line = ticks[i];
            dc.drawLine(line[0], line[1], line[2], line[3]);
        }
        dc.setPenWidth(5);
        arc(dc, 235, 305, r, cx, cy, 0x48484b);
        for (var a = 0; a < batterySegments.size(); a++) {
            var bs = batterySegments[a];
            arc(dc, bs[0], bs[1], r, cx, cy, bs[2]);
        }
        stage = "FONT";
        ensureFonts();
        try {
            drawBatteryLabel(dc,cx,h*0.10);
            label(dc, cx, h * 0.25, metaFont, dateLabel, 0xc9cdd3);
        } catch (e) {}
        stage = "DIGITS";
        drawClock(dc, t);
        stage = "ICONS";
        try { drawInfo(dc, cx, h); } catch (e) {}
        stage = "SOLAR";
        dc.setPenWidth(5);
        arc(dc, 55, 125, r, cx, cy, 0x424a55);
        for (var j = 0; j < solarSegments.size(); j++) {
            var segment = solarSegments[j];
            arc(dc, segment[0], segment[1], r, cx, cy, segment[2]);
        }
        if (nextSolarLabel != null) { try { infoPair(dc, cx, h * 0.90, nextSolarIcon, nextSolarLabel, smallFont, 0xc9cdd3); } catch (e) {} }
        if (solarDot != null) {
            dc.setColor(0xdddddd, Graphics.COLOR_TRANSPARENT);
            var dot = solarDot as Lang.Array<Lang.Numeric>;
            dc.fillCircle(dot[0], dot[1], 4);
        }
    }
}
