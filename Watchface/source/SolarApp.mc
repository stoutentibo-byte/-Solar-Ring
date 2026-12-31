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
    var activeView as SolarView or Null = null;
    function initialize() { AppBase.initialize(); }
    function getInitialView() {
        var view = new SolarView();
        activeView = view;
        // Avoid platform API queries before the view is initialized.
        return [view, new SolarFaceDelegate(view)];
    }
    function onDisplayModeChanged() as Void {
        if (activeView != null) { (activeView as SolarView).syncDisplayMode(); }
    }
}

class SolarView extends WatchUi.WatchFace {
    var sleeping = false;
    var nightMode = false;
    var displayLow = false;
    var displayOff = false;
    var glowBitmap as Graphics.BitmapType or Null = null;
    var glowUnavailable = false;
    // IDs are cheap; don't allocate all 30 full-size glyphs at startup.
    var glyphIds as Lang.Array<Lang.Array<Lang.ResourceId>> = [
        [Rez.Drawables.Hour0, Rez.Drawables.Hour1, Rez.Drawables.Hour2, Rez.Drawables.Hour3, Rez.Drawables.Hour4, Rez.Drawables.Hour5, Rez.Drawables.Hour6, Rez.Drawables.Hour7, Rez.Drawables.Hour8, Rez.Drawables.Hour9],
        [Rez.Drawables.Minute0, Rez.Drawables.Minute1, Rez.Drawables.Minute2, Rez.Drawables.Minute3, Rez.Drawables.Minute4, Rez.Drawables.Minute5, Rez.Drawables.Minute6, Rez.Drawables.Minute7, Rez.Drawables.Minute8, Rez.Drawables.Minute9],
        [Rez.Drawables.Second0, Rez.Drawables.Second1, Rez.Drawables.Second2, Rez.Drawables.Second3, Rez.Drawables.Second4, Rez.Drawables.Second5, Rez.Drawables.Second6, Rez.Drawables.Second7, Rez.Drawables.Second8, Rez.Drawables.Second9]
    ];
    var nightGlyphIds as Lang.Array<Lang.Array<Lang.ResourceId>> = [
        [Rez.Drawables.NightHour0, Rez.Drawables.NightHour1, Rez.Drawables.NightHour2, Rez.Drawables.NightHour3, Rez.Drawables.NightHour4, Rez.Drawables.NightHour5, Rez.Drawables.NightHour6, Rez.Drawables.NightHour7, Rez.Drawables.NightHour8, Rez.Drawables.NightHour9],
        [Rez.Drawables.NightMinute0, Rez.Drawables.NightMinute1, Rez.Drawables.NightMinute2, Rez.Drawables.NightMinute3, Rez.Drawables.NightMinute4, Rez.Drawables.NightMinute5, Rez.Drawables.NightMinute6, Rez.Drawables.NightMinute7, Rez.Drawables.NightMinute8, Rez.Drawables.NightMinute9],
        [Rez.Drawables.NightSecond0, Rez.Drawables.NightSecond1, Rez.Drawables.NightSecond2, Rez.Drawables.NightSecond3, Rez.Drawables.NightSecond4, Rez.Drawables.NightSecond5, Rez.Drawables.NightSecond6, Rez.Drawables.NightSecond7, Rez.Drawables.NightSecond8, Rez.Drawables.NightSecond9]
    ];
    var slotBitmaps as Lang.Array<Graphics.BitmapType or Null> = [null, null, null, null];
    var slotValues as Lang.Array<Lang.Number> = [-1, -1, -1, -1];
    var secondsBitmaps as Lang.Array<Graphics.BitmapType or Null> = [null,null,null,null,null,null,null,null,null,null];
    var lastMinute = -1;
    var lastObservedMinute = -1;
    var lastDateKey = -1;
    var settingsKnown = false;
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
    var smart = new SolarSmartData();
    var batteryTrend = new SolarBatteryTrend();
    var forecastLabel = null;
    var forecastIcon = 2;
    var lastForecastMinute = -1;
    var forecastValidUntil = -1;
    var forecastTarget as Lang.Array<Lang.Numeric> or Null = null;
    var dateLabel = "";
    var notificationLabel = "0";
    var nextSolarLabel = null;
    var nextSolarIcon = 5;
    var solarDot as Lang.Array<Lang.Numeric> or Null = null;
    var displayRadius = 0.0;
    var ringStartTop as Lang.Array<Lang.Numeric> or Null = null;
    var ringEndTop as Lang.Array<Lang.Numeric> or Null = null;
    var ringStartBottom as Lang.Array<Lang.Numeric> or Null = null;
    var ringEndBottom as Lang.Array<Lang.Numeric> or Null = null;
    var batteryEndPoint as Lang.Array<Lang.Numeric> or Null = null;
    var battery = -1;
    var notificationCount = 0;
    var temperatureLabel = null;
    var weatherIcon = 1;
    var iconIds as Lang.Array<Lang.ResourceId> = [Rez.Drawables.WeatherSun, Rez.Drawables.WeatherCloud, Rez.Drawables.WeatherRain, Rez.Drawables.WeatherSnow, Rez.Drawables.Bell, Rez.Drawables.Sunrise, Rez.Drawables.Sunset, Rez.Drawables.WeatherWind];
    var icons as Lang.Array<Graphics.BitmapType or Null> = [null,null,null,null,null,null,null,null];
    var metaFont = Graphics.FONT_XTINY;
    var smallFont = Graphics.FONT_XTINY;
    var fontsReady = false;
    // Slots: battery, weather, notifications, next solar event.
    var measuredText as Lang.Array<Lang.String or Null> = [null,null,null,null];
    var measuredWidth as Lang.Array<Lang.Number> = [0,0,0,0];
    var weatherTarget as Lang.Array<Lang.Numeric> or Null = null;
    var notificationTarget as Lang.Array<Lang.Numeric> or Null = null;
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
    function syncDisplayMode() {
        // Garmin exposes AMOLED display mode, not the global Battery Saver toggle.
        // Fall back to the standard WatchFace sleep callbacks on older firmware.
        if (System has :getDisplayMode) {
            try {
                var previous = displayLow || displayOff;
                var mode = System.getDisplayMode();
                displayLow = mode == System.DISPLAY_MODE_LOW_POWER;
                displayOff = mode == System.DISPLAY_MODE_OFF;
                if (displayLow || displayOff) {
                    weatherTarget = null;
                    notificationTarget = null; forecastTarget = null;
                } else if (previous) { lastMinute = -1; }
            } catch (e) { displayLow = false; displayOff = false; }
        }
    }
    function lowPowerDisplay() as Lang.Boolean {
        return sleeping || displayLow || displayOff;
    }
    function onEnterSleep() {
        sleeping = true;
        weatherTarget = null;
        notificationTarget = null; forecastTarget = null;
    }
    function onExitSleep() {
        sleeping = false;
        syncDisplayMode();
        // A gesture refreshes notification/settings data, but does not force weather/GPS reads.
        lastMinute = -1;
        // The system already schedules full updates in high-power mode.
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
        for (var i = 0; i < length; i += 2) {
            var end = (i+2 < length ? i+2 : length);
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
    function arcAA(dc, enabled) {
        // Direct screen Dc supports anti-aliasing from API 3.2 on FR965.
        // On unsupported firmware, fall back to ordinary primitive rendering.
        try { if (dc has :setAntiAlias) { dc.setAntiAlias(enabled); } } catch (e) {}
    }
    function roundedCap(dc, pointValue as Lang.Array<Lang.Numeric> or Null, color, radius) {
        if (pointValue == null) { return; }
        dc.setColor(color,Graphics.COLOR_TRANSPARENT);
        var coords = pointValue as Lang.Array<Lang.Numeric>;
        dc.fillCircle(Math.round(coords[0]),Math.round(coords[1]),radius);
    }
    function drawBatteryArc(dc,r,cx,cy) {
        arcAA(dc,true);
        dc.setPenWidth(SolarLayout.BATTERY_TRACK_WIDTH);
        var track = 0x35383c;
        arc(dc,235,305,r,cx,cy,track);
        roundedCap(dc,ringStartTop,track,1);
        roundedCap(dc,ringEndTop,track,1);
        if (batterySegments.size() > 0) {
            dc.setPenWidth(SolarLayout.BATTERY_ARC_WIDTH);
            for (var a=0;a<batterySegments.size();a++) {
                var bs=batterySegments[a];
                arc(dc,bs[0],bs[1],r,cx,cy,bs[2]);
            }
            roundedCap(dc,ringStartTop,batterySegments[0][2],2);
            roundedCap(dc,batteryEndPoint,batterySegments[batterySegments.size()-1][2],2);
        }
        arcAA(dc,false);
    }
    function drawSolarArc(dc,r,cx,cy) {
        arcAA(dc,true);
        dc.setPenWidth(SolarLayout.SOLAR_ARC_WIDTH);
        var track = 0x424a55;
        arc(dc,55,125,r,cx,cy,track);
        for (var j=0;j<solarSegments.size();j++) {
            var segment=solarSegments[j];
            arc(dc,segment[0],segment[1],r,cx,cy,segment[2]);
        }
        var firstColor = solarSegments.size()>0 ? solarSegments[0][2] : track;
        var lastColor = solarSegments.size()>0 ? solarSegments[solarSegments.size()-1][2] : track;
        roundedCap(dc,ringStartBottom,firstColor,2);
        roundedCap(dc,ringEndBottom,lastColor,2);
        if (solarDot != null) {
            roundedCap(dc,solarDot,0xe4e6e8,SolarLayout.SOLAR_MARKER_RADIUS);
            roundedCap(dc,solarDot,0x373b41,1);
        }
        arcAA(dc,false);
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
    function formatSolarTime(hour, minute) {
        // Use the same device preference as the main clock; in 12-hour
        // mode append AM/PM because a future solar event is otherwise ambiguous.
        var text = clockHour(hour).format(is24Hour ? "%02d" : "%d") + ":" + minute.format("%02d");
        if (!is24Hour) { text += hour < 12 ? " AM" : " PM"; }
        return text;
    }
    function fmtSide(moment) {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return formatSolarTime(info.hour, info.min);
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
        icons = [null,null,null,null,null,null,null,null];
        fontsReady = false;
        measuredText = [null,null,null,null];
        weatherTarget = null; notificationTarget = null; forecastTarget = null;
        displayRadius = (dc.getWidth() * SolarLayout.RING_RADIUS_RATIO - SolarLayout.RING_INSET).toNumber();
        var cx = dc.getWidth()/2;
        var cy = dc.getHeight()/2;
        ringStartTop = point(235,displayRadius,cx,cy);
        ringEndTop = point(305,displayRadius,cx,cy);
        ringStartBottom = point(55,displayRadius,cx,cy);
        ringEndBottom = point(125,displayRadius,cx,cy);
        batteryEndPoint = null;
        syncDisplayMode();
        lastMinute = -1;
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
            absNumeric(coords[0] - lastSolarLat) < 0.01 && absNumeric(coords[1] - lastSolarLon) < 0.01) { return; }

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
        if (lastTemperatureMinute < 0 || minuteKey-lastTemperatureMinute > 180 ||
            minuteKey-lastTemperatureMinute < -5) { temperatureLabel = null; }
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
    function refreshTrainingWeather(now, minuteKey) {
        if (forecastValidUntil < minuteKey || minuteKey < lastForecastMinute) {
            forecastLabel = null;
        }
        if (lastForecastMinute >= 0 && minuteKey >= lastForecastMinute &&
            minuteKey-lastForecastMinute < 30) { return; }
        lastForecastMinute = minuteKey;
        forecastLabel = null;
        // The native hourly forecast is already cached by Garmin Connect.
        // Look only at the next three hours (maximum rain probability and wind).
        try {
            if (!(Weather has :getHourlyForecast)) { return; }
            var forecasts = Weather.getHourlyForecast();
            if (forecasts == null) { return; }
            var rain = null;
            var wind = null;
            var count = 0;
            var lastValid = -1;
            var current = now.value();
            for (var i = 0; i < forecasts.size() && count < 3; i++) {
                var hour = forecasts[i];
                if (hour == null || hour.forecastTime == null) { continue; }
                var stamp = hour.forecastTime.value();
                // Include the current hourly bucket; exclude stale/far-future samples.
                if (stamp < current-3600 || stamp >= current+10800) { continue; }
                count++;
                if (hour.precipitationChance != null && hour.precipitationChance >= 0 &&
                    hour.precipitationChance <= 100 &&
                    (rain == null || hour.precipitationChance > rain)) {
                    rain = hour.precipitationChance;
                }
                if (hour.windSpeed != null && hour.windSpeed >= 0 && hour.windSpeed <= 60 &&
                    (wind == null || hour.windSpeed > wind)) { wind = hour.windSpeed; }
                var until = (stamp/60).toNumber()+60;
                if (until > lastValid) { lastValid = until; }
            }
            if (count > 0 && lastValid >= minuteKey) {
                forecastLabel = smart.forecastLabel(rain,wind);
                forecastIcon = smart.forecastKind(rain,wind);
                forecastValidUntil = lastValid;
            }
        } catch (e) { forecastLabel = null; }
    }
    function refreshData(now, t, cx, cy) {
        var minuteKey = (now.value() / 60).toNumber();
        if (minuteKey == lastMinute) { return; }
        var dayKey = t.year * 10000 + t.month * 100 + t.day;
        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();
        var zone = clock.timeZoneOffset;
        if (lastZone != zone || lastDst != clock.dst || (lastObservedMinute >= 0 && minuteKey < lastObservedMinute)) {
            lastWeatherMinute = -1;
            lastForecastMinute = -1; forecastLabel = null;
            lastSolarDay = -1;
            lastZone = zone;
            lastDst = clock.dst;
        }
        is24Hour = settings.is24Hour;
        settingsKnown = true;
        if (lastTemperatureUnits != settings.temperatureUnits) {
            lastTemperatureUnits = settings.temperatureUnits;
            lastWeatherMinute = -1;
            temperatureLabel = null;
        }
        // Round once: tiny fractional battery fluctuations must not rebuild the arc.
        try {
            var stats = System.getSystemStats();
            var rawBattery = stats.battery;
            var currentBattery = Math.round(rawBattery).toNumber();
            currentBattery = currentBattery < 0 ? 0 : (currentBattery > 100 ? 100 : currentBattery);
            if (currentBattery != battery) {
                battery = currentBattery;
                makeBatterySegments(battery);
                batteryEndPoint = null;
            }
            if (batteryEndPoint == null && batterySegments.size() > 0) {
                batteryEndPoint = point(batterySegments[batterySegments.size()-1][1],displayRadius,cx,cy);
            }
            // Keep the basic battery indication even if the estimate is unavailable.
            batteryLabel = battery.format("%d") + "%";
            try {
                var charging = stats has :charging && stats.charging;
                var nativeDays = stats has :batteryInDays ? stats.batteryInDays : null;
                batteryTrend.load();
                batteryTrend.sample(minuteKey,rawBattery,charging,true);
                var estimate = smart.estimateLabel(batteryTrend.daysLeft(rawBattery,nativeDays,charging));
                if (estimate.length() > 0) { batteryLabel = estimate; }
            } catch (e) {}
        } catch (e) {}
        var newCount = 0;
        if (settings has :notificationCount && settings.notificationCount != null) {
            newCount = settings.notificationCount;
        }
        if (newCount != notificationCount) {
            notificationCount = newCount;
            notificationLabel = notificationCount.toString();
        }
        if (dayKey != lastDateKey) {
            dateLabel = weekdays[t.day_of_week - 1] + " " + t.day.format("%02d") + " " + months[t.month - 1];
            lastDateKey = dayKey;
        }

        // Drop yesterday's schedules before trying the new date or time zone.
        if (lastSolarDay != dayKey) {
            sunrise = null; sunset = null; tomorrowSunrise = null;
            if (solarSegments.size() != 0) { solarSegments = []; }
        }
        refreshWeather(now, t, minuteKey, dayKey, settings);
        // Notifications retain the right slot when present; don't load hourly data
        // unless its training-weather slot can be shown.
        if (notificationCount == 0) { refreshTrainingWeather(now,minuteKey); }
        var next = null;
        nextSolarIcon = 5;
        if (sunrise != null && now.value() < sunrise.value()) { next = sunrise; }
        else if (sunset != null && now.value() < sunset.value()) { next = sunset; nextSolarIcon = 6; }
        else if (tomorrowSunrise != null && now.value() < tomorrowSunrise.value()) { next = tomorrowSunrise; }
        nextSolarLabel = next == null ? null : fmtSide(next);
        if (sunrise != null && sunset != null) {
            setNightMode(isNightAt(now.value(),sunrise.value(),sunset.value()));
        } else { setNightMode(false); }
        solarDot = point(125 - 70 * (t.hour * 60 + t.min) / 1440.0, displayRadius, cx, cy);
        lastObservedMinute = minuteKey;
        lastMinute = minuteKey;
    }
    function ensureFonts() {
        if (fontsReady) { return; }
        fontsReady = true;
        try { metaFont = WatchUi.loadResource(Rez.Fonts.Meta); } catch (e) { metaFont = Graphics.FONT_XTINY; }
        try { smallFont = WatchUi.loadResource(Rez.Fonts.MetaSmall); } catch (e) { smallFont = metaFont; }
    }
    function isNightAt(moment, rise, setting) as Lang.Boolean {
        if (rise == null || setting == null || setting <= rise) { return false; }
        return moment < rise || moment >= setting;
    }
    function setNightMode(enabled as Lang.Boolean) {
        if (enabled == nightMode) { return; }
        nightMode = enabled;
        // Never hold the day AND night bitmap sets in the visible slots.
        for (var k=0;k<4;k++) { slotBitmaps[k]=null; slotValues[k]=-1; }
        for (var j=0;j<10;j++) { secondsBitmaps[j]=null; }
    }
    function drawClock(dc, t) {
        var hour = clockHour(t.hour);
        var selectedIds = nightMode ? nightGlyphIds : glyphIds;
        var hourTens = (hour / 10).toNumber();
        var minTens = (t.min / 10).toNumber();
        // Only four large, currently visible digit resources remain referenced.
        for (var k = 0; k < 4; k++) {
            var value = k == 0 ? hourTens : (k == 1 ? hour % 10 : (k == 2 ? minTens : t.min % 10));
            if (slotValues[k] != value || slotBitmaps[k] == null) {
                // Identical repeat digits of the same style share their bitmap.
                var other = k % 2 == 0 ? k+1 : k-1;
                slotBitmaps[k] = null;
                if (slotValues[other] == value && slotBitmaps[other] != null) {
                    slotBitmaps[k] = slotBitmaps[other];
                } else {
                    slotBitmaps[k] = WatchUi.loadResource(selectedIds[k < 2 ? 0 : 1][value]) as Graphics.BitmapType;
                }
                slotValues[k] = value;
            }
            dc.drawBitmap(SolarLayout.DIGIT_X + k * SolarLayout.DIGIT_PITCH, SolarLayout.DIGIT_Y, slotBitmaps[k] as Graphics.BitmapType);
        }
        // Small seconds are cached on first use; no repeated resource allocation per second.
        var secTens = (t.sec / 10).toNumber();
        for (var j = 0; j < 2; j++) {
            var sd = j == 0 ? secTens : t.sec % 10;
            if (secondsBitmaps[sd] == null) { secondsBitmaps[sd] = WatchUi.loadResource(selectedIds[2][sd]) as Graphics.BitmapType; }
            dc.drawBitmap(SolarLayout.SEC_X + SolarLayout.SEC_PITCH*j, SolarLayout.SEC_Y, secondsBitmaps[sd] as Graphics.BitmapType);
        }
    }
    function measureLabel(dc, text, font, slot) {
        if (measuredText[slot] == null || !text.equals(measuredText[slot])) {
            measuredWidth[slot] = dc.getTextWidthInPixels(text, font);
            measuredText[slot] = text;
        }
        return measuredWidth[slot];
    }
    function infoPair(dc, center, y, icon, text, font, color, slot) {
        var width = measureLabel(dc, text, font, slot);
        var left = center - (26 + 5 + width) / 2;
        if (icons[icon] == null) { icons[icon] = WatchUi.loadResource(iconIds[icon]) as Graphics.BitmapType; }
        if (icons[icon] != null) { dc.drawBitmap(left, y - 13, icons[icon] as Graphics.BitmapType); }
        label(dc, left + 31 + width / 2, y, font, text, color);
        return (26 + 5 + width)/2;
    }
    function drawBatteryLabel(dc, cx, y) {
        var width = measureLabel(dc, batteryLabel, smallFont, 0);
        var left = cx - (20 + 6 + width)/2;
        dc.setColor(0xc9cdd3, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRectangle(left, y-6, 18, 12);
        dc.fillRectangle(left+18, y-2, 2, 4);
        if (battery > 0) { dc.fillRectangle(left+2, y-4, Math.round(14*battery/100.0), 8); }
        label(dc,left+26+width/2,y,smallFont,batteryLabel,0xc9cdd3);
    }
    function drawBackdrop(dc, cx, cy) {
        // A 13-colour dithered halo at native pixel resolution. Use direct
        // bitmap drawing, avoiding the extra quantization of GPU scaling.
        // Fall back to the native ellipse glow if loading/drawing throws.
        if (!glowUnavailable) {
            try {
                if (glowBitmap == null) {
                    glowBitmap = WatchUi.loadResource(Rez.Drawables.WhiteHalo) as Graphics.BitmapType;
                }
                dc.drawBitmap(cx-SolarLayout.HALO_WIDTH/2, cy-SolarLayout.HALO_HEIGHT/2, glowBitmap as Graphics.BitmapType);
                return;
            } catch (e) {
                glowUnavailable = true;
                glowBitmap = null;
            }
        }
        // A cheap fallback only if the native bitmap cannot be drawn.
        dc.setColor(0x020202, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,175,161);
        dc.setColor(0x040404, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,150,139);
        dc.setColor(0x080808, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,125,115);
        dc.setColor(0x101010, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,100,92);
        dc.setColor(0x181818, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,75,69);
        dc.setColor(0x242424, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,50,46);
        dc.setColor(0x2d2d2d, Graphics.COLOR_TRANSPARENT); dc.fillEllipse(cx,cy,25,23);
    }
    function absNumeric(value as Lang.Numeric) as Lang.Numeric {
        return value < 0 ? -value : value;
    }
    function touchHalfWidth(width as Lang.Numeric) as Lang.Numeric {
        // Math.min/max are API 6.0.3, which the FR965 (API 5.2) does not expose.
        var padded = width+12;
        if (padded < 24) { return 24; }
        if (padded > SolarLayout.TOUCH_MAX_HALF_WIDTH) { return SolarLayout.TOUCH_MAX_HALF_WIDTH; }
        return padded;
    }
    function hitTarget(x as Lang.Numeric, y as Lang.Numeric, target as Lang.Array<Lang.Numeric> or Null) as Lang.Boolean {
        if (target == null) { return false; }
        var bounds = target as Lang.Array<Lang.Numeric>;
        return absNumeric(x-bounds[0]) <= bounds[2] && absNumeric(y-bounds[1]) <= SolarLayout.TOUCH_HALF_HEIGHT;
    }
    function hitInfo(x, y) as Lang.Number {
        if (lowPowerDisplay()) { return 0; }
        if (hitTarget(x,y,weatherTarget) || hitTarget(x,y,forecastTarget)) { return 1; }
        if (hitTarget(x,y,notificationTarget)) { return 2; }
        return 0;
    }
    function drawInfo(dc, cx, h) {
        var y = h * SolarLayout.INFO_Y_RATIO;
        var hasNotifications = notificationCount != null && notificationCount > 0;
        var hasForecast = !hasNotifications && forecastLabel != null;
        var hasRight = hasNotifications || hasForecast;
        if (temperatureLabel != null) {
            var wc = hasRight ? cx - SolarLayout.INFO_OFFSET : cx;
            var hw = touchHalfWidth(infoPair(dc,wc,y,weatherIcon,temperatureLabel,metaFont,0xc9cdd3,1));
            if (weatherTarget == null) { weatherTarget = [wc,y,hw]; }
            else { weatherTarget[0]=wc; weatherTarget[1]=y; weatherTarget[2]=hw; }
        } else { weatherTarget = null; }
        if (hasNotifications) {
            forecastTarget = null;
            var nc = temperatureLabel != null ? cx + SolarLayout.INFO_OFFSET : cx;
            var nh = touchHalfWidth(infoPair(dc,nc,y,4,notificationLabel,metaFont,0xc9cdd3,2));
            if (notificationTarget == null) { notificationTarget = [nc,y,nh]; }
            else { notificationTarget[0]=nc; notificationTarget[1]=y; notificationTarget[2]=nh; }
        } else {
            notificationTarget = null;
            if (hasForecast) {
                var fc = temperatureLabel != null ? cx+SolarLayout.INFO_OFFSET : cx;
                var fw = infoPair(dc,fc,y,forecastIcon,forecastLabel,metaFont,0xc9cdd3,2);
                // The forecasts link to the weather glance, never notifications.
                if (forecastTarget == null) { forecastTarget = [fc,y,touchHalfWidth(fw)]; }
                else { forecastTarget[0]=fc; forecastTarget[1]=y; forecastTarget[2]=touchHalfWidth(fw); }
            } else { forecastTarget = null; }
        }
    }
    function drawAlwaysOn(dc, now, t, cx, cy) {
        // AMOLED sleep mode: dim, small minute-only text, no full ring or seconds.
        // Alternate between non-overlapping positions to avoid persistent lit pixels.
        var y = cy + (t.min % 2 == 0 ? -42 : 42);
        if (!settingsKnown) {
            is24Hour = System.getDeviceSettings().is24Hour;
            settingsKnown = true;
        }
        label(dc, cx, y, Graphics.FONT_XTINY, clockHour(t.hour).format("%02d") + ":" + t.min.format("%02d"), 0x777777);
    }
    function onUpdate(dc) {
        // Avoid all rendering and data reads if the display is actually off.
        if (displayOff) {
            syncDisplayMode();
            if (displayOff) { return; }
        }
        try { render(dc); } catch (e) {
            weatherTarget = null; notificationTarget = null; forecastTarget = null;
            // A catchable graphics/data exception must not take down the clock.
            // Show a compact fallback and a diagnostic phase for the next screenshot.
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK); dc.clear();
            var t = Time.now();
            if (lowPowerDisplay()) {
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
        var r = displayRadius > 0 ? displayRadius : (w*SolarLayout.RING_RADIUS_RATIO-SolarLayout.RING_INSET).toNumber();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var now = Time.now();
        var t = Gregorian.info(now, Time.FORMAT_SHORT);
        if (lowPowerDisplay()) { drawAlwaysOn(dc, now, t, cx, cy); return; }
        // A faint central vignette only in wake mode; the AOD stays completely black.
        try { drawBackdrop(dc,cx,cy); } catch (e) {}
        stage = "DATA";
        try { refreshData(now, t, cx, cy); } catch (e) {}
        stage = "RINGS";
        try { drawBatteryArc(dc,r,cx,cy); } catch (e) { arcAA(dc,false); }
        stage = "FONT";
        ensureFonts();
        try {
            drawBatteryLabel(dc,cx,h*SolarLayout.BATTERY_Y_RATIO);
            label(dc, cx, h * SolarLayout.DATE_Y_RATIO, metaFont, dateLabel, 0xc9cdd3);
        } catch (e) {}
        stage = "DIGITS";
        drawClock(dc, t);
        stage = "ICONS";
        try { drawInfo(dc, cx, h); } catch (e) { weatherTarget = null; notificationTarget = null; forecastTarget = null; }
        stage = "SOLAR";
        try { drawSolarArc(dc,r,cx,cy); } catch (e) { arcAA(dc,false); }
        if (nextSolarLabel != null) { try { infoPair(dc, cx, h * SolarLayout.SOLAR_Y_RATIO, nextSolarIcon, nextSolarLabel, smallFont, 0xc9cdd3, 3); } catch (e) {} }
    }
}
