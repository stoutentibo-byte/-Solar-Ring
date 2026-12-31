using Toybox.Application.Storage;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;

// Pure formatting/forecast helpers; no networking or scheduling of their own.
class SolarSmartData {
    function validRain(rain) as Lang.Boolean {
        return rain != null && rain >= 0 && rain <= 100;
    }
    function validWind(wind) as Lang.Boolean {
        return wind != null && wind >= 0 && wind <= 60;
    }
    function forecastKind(rain,wind) as Lang.Number {
        var rainValid = validRain(rain);
        var windValid = validWind(wind);
        if (windValid && (!rainValid || (rain < 40 && wind*3.6 >= 25))) { return 7; }
        return rainValid ? 2 : -1;
    }
    function forecastLabel(rain,wind) {
        return forecastLabelForUnits(rain,wind,false);
    }
    function forecastLabelForUnits(rain,wind,statute) {
        var kind = forecastKind(rain,wind);
        if (kind == 7) {
            return Math.round(wind*(statute ? 2.236936 : 3.6)).format("%d") + (statute ? "mph" : "km/h");
        }
        if (kind == 2) { return Math.round(rain).format("%d") + "%"; }
        return null;
    }
    function estimateLabel(days) {
        if (days == null || days < 0 || days > 99) { return ""; }
        if (days < 1) {
            var hours = Math.floor(days*24).toNumber();
            return hours <= 0 ? "<1h" : "~" + hours.format("%d") + "h";
        }
        return "~" + Math.floor(days).format("%d") + "d";
    }
    function notificationLabel(count) as Lang.String {
        return count > 99 ? "99+" : count.format("%d");
    }
}

// Store only primitive records from the native weather forecast. The watch
// can recompute the maximum at each minute (including hourly rollover) without
// retrieving another forecast or keeping Weather.HourlyForecast objects alive.
class SolarForecastCache {
    var buckets as Lang.Array<Lang.Array<Lang.Numeric or Null>> = [];
    var fetchedMinute = -1;
    var converter = new SolarSmartData();
    function clear() { buckets = []; fetchedMinute = -1; }
    function begin(nowMinute) { buckets = []; fetchedMinute = nowMinute; }
    function addBucket(now as Lang.Numeric,stamp as Lang.Numeric or Null,rain as Lang.Numeric or Null,wind as Lang.Numeric or Null) {
        if (stamp == null || stamp+3600 <= now || stamp >= now+14400) { return; }
        if (!converter.validRain(rain)) { rain = null; }
        if (!converter.validWind(wind)) { wind = null; }
        if (rain == null && wind == null) { return; }
        // Insert by ascending forecast time; replace duplicate buckets rather
        // than counting them twice. Cap retained values to the nearest five.
        var entry = [stamp,rain,wind] as Lang.Array<Lang.Numeric or Null>;
        var index = 0;
        while (index < buckets.size() && (buckets[index][0] as Lang.Numeric) < stamp) { index++; }
        if (index < buckets.size() && buckets[index][0] == stamp) {
            buckets[index] = entry;
            return;
        }
        if (index >= 5) { return; }
        if (buckets.size() < 5) { buckets.add(entry); }
        for (var j=buckets.size()-1;j>index;j--) { buckets[j]=buckets[j-1]; }
        buckets[index] = entry;
    }
    function display(now as Lang.Numeric,statute as Lang.Boolean) as Lang.Array<Lang.Number or Lang.String> or Null {
        var minuteKey = (now/60).toNumber();
        if (fetchedMinute < 0 || minuteKey < fetchedMinute || minuteKey-fetchedMinute > 90) { return null; }
        var rain = null; var wind = null; var count = 0;
        for (var i=0;i<buckets.size() && count<3;i++) {
            var b=buckets[i];
            var stamp=b[0] as Lang.Numeric;
            if (stamp+3600<=now || stamp>=now+10800) { continue; }
            count++;
            if (b[1]!=null && (rain==null || b[1]>rain)) { rain=b[1]; }
            if (b[2]!=null && (wind==null || b[2]>wind)) { wind=b[2]; }
        }
        var label=converter.forecastLabelForUnits(rain,wind,statute);
        return label==null ? null : [converter.forecastKind(rain,wind),label as Lang.String];
    }
}

// Measured discharge across at least 12 hours and 3 percentage points.
// Store infrequent primitive checkpoints; use native estimate when a charge
// or an unobserved gap makes the empirical estimate unreliable.
class SolarBatteryTrend {
    var loaded = false;
    var anchorMinute = -1;
    var anchorBattery = -1.0;
    var previousBattery = -1.0;
    var previousMinute = -1;
    var ratePerDay = null;
    var wasCharging = false;
    var lastPersistMinute = -1;
    const KEY = "solar-battery-trend-v2";

    function load() {
        if (loaded) { return; }
        loaded = true;
        try {
            var saved = Storage.getValue(KEY);
            if (saved instanceof Lang.Array && saved.size() == 6 &&
                saved[0] instanceof Lang.Number && saved[3] instanceof Lang.Number &&
                saved[1] >= 0 && saved[1] <= 100 &&
                saved[2] >= 0 && saved[2] <= 100 &&
                saved[0] >= 0 && saved[3] >= saved[0] &&
                saved[4] >= 0 && saved[4] <= 100 &&
                saved[5] instanceof Lang.Boolean) {
                anchorMinute = saved[0];
                anchorBattery = saved[1].toFloat();
                previousBattery = saved[2].toFloat();
                previousMinute = saved[3];
                ratePerDay = saved[4] >= 0.5 ? saved[4].toFloat() : null;
                wasCharging = saved[5];
                lastPersistMinute = previousMinute;
            }
        } catch (e) {}
    }
    function persist(nowMinute,force) {
        if (!force && lastPersistMinute>=0 && nowMinute>=lastPersistMinute &&
            nowMinute-lastPersistMinute<360) { return; }
        // Limit writes even when a temporary storage failure occurs.
        lastPersistMinute = nowMinute;
        try {
            Storage.setValue(KEY,[anchorMinute,anchorBattery,previousBattery,previousMinute,
                ratePerDay==null?0.0:ratePerDay,wasCharging]);
        } catch (e) {}
    }
    function reset(nowMinute, level) {
        anchorMinute = nowMinute;
        anchorBattery = level;
        previousBattery = level;
        previousMinute = nowMinute;
        ratePerDay = null;
    }
    function sample(nowMinute, level, charging, writeAllowed) {
        if (level == null || level < 0 || level > 100) { return; }
        var transition = charging != wasCharging;
        var resetNeeded = anchorMinute < 0 || anchorBattery < 0 || anchorBattery > 100 ||
            nowMinute < anchorMinute || nowMinute-anchorMinute > 4320 ||
            previousMinute < 0 || nowMinute < previousMinute || nowMinute-previousMinute > 720 ||
            level > anchorBattery + 0.5 || (previousBattery >= 0 && level > previousBattery + 0.5) ||
            charging || wasCharging;
        if (resetNeeded) {
            var first = anchorMinute < 0;
            reset(nowMinute,level);
            wasCharging = charging;
            if (writeAllowed) { persist(nowMinute,first || transition); }
            return;
        }
        previousBattery = level;
        previousMinute = nowMinute;
        wasCharging = false;
        var elapsed = nowMinute-anchorMinute;
        var loss = anchorBattery-level;
        if (elapsed >= 720 && loss >= 3.0) {
            var measured = loss*1440.0/elapsed;
            ratePerDay = measured >= 0.5 && measured <= 100.0 ?
                (ratePerDay==null ? measured : ratePerDay*0.6+measured*0.4) : null;
            anchorMinute = nowMinute;
            anchorBattery = level;
            if (writeAllowed) { persist(nowMinute,true); }
        } else if (writeAllowed) { persist(nowMinute,false); }
    }
    function daysLeft(level, nativeDays, charging) {
        if (charging) { return null; }
        if (ratePerDay != null && ratePerDay >= 0.5 && level >= 0) {
            var predicted = level / ratePerDay;
            if (predicted <= 99) { return predicted; }
        }
        if (nativeDays == null || nativeDays < 0 || nativeDays > 99 ||
            (nativeDays==0 && level>5)) { return null; }
        return nativeDays;
    }
}
