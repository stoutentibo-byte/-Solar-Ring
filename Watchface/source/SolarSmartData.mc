using Toybox.Application.Storage;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;

// Pure formatting/forecast helpers; no networking or scheduling of their own.
class SolarSmartData {
    function durationLabel(seconds as Lang.Numeric) as Lang.String {
        var mins = Math.ceil(seconds / 60.0).toNumber();
        if (mins < 1) { mins = 1; }
        var hours = (mins / 60).toNumber();
        return hours > 0 ? hours.format("%d") + "h" + (mins % 60).format("%02d") : mins.format("%d") + "m";
    }
    function forecastKind(rain,wind) as Lang.Number {
        var rainValid = rain != null && rain >= 0 && rain <= 100;
        var windValid = wind != null && wind >= 0 && wind <= 60;
        // Higher rain risk takes priority. Show wind when it is especially
        // relevant for rides; otherwise keep the compact rain probability.
        if (windValid && (!rainValid || (rain < 40 && wind*3.6 >= 25))) { return 7; }
        return rainValid ? 2 : -1;
    }
    function forecastLabel(rain,wind) {
        var kind = forecastKind(rain,wind);
        if (kind == 7) { return Math.round(wind*3.6).format("%d") + "km/h"; }
        if (kind == 2) { return Math.round(rain).format("%d") + "%"; }
        return null;
    }
    function estimateLabel(days) {
        if (days == null || days < 0 || days > 99) { return ""; }
        if (days < 1) {
            var hours = Math.floor(days*24).toNumber();
            return hours <= 0 ? "~0h" : "~" + hours.format("%d") + "h";
        }
        return "~" + Math.floor(days).format("%d") + "d";
    }
}

// Measured discharge across at least 12 hours and 3 percentage points.
// A tiny persisted checkpoint survives view recreation. No timers and no writes
// for unchanged readings. The watch's own estimate is used until enough data exist.
class SolarBatteryTrend {
    var loaded = false;
    var anchorMinute = -1;
    var anchorBattery = -1.0;
    var previousBattery = -1.0;
    var ratePerDay = null;
    var wasCharging = false;
    
    const KEY = "solar-battery-trend-v1";

    function load() {
        if (loaded) { return; }
        loaded = true;
        try {
            var saved = Storage.getValue(KEY);
            if (saved instanceof Lang.Array && saved.size() == 4 &&
                saved[0] instanceof Lang.Number && (saved[1] instanceof Lang.Number || saved[1] instanceof Lang.Float) &&
                (saved[2] instanceof Lang.Number || saved[2] instanceof Lang.Float) && (saved[3] instanceof Lang.Number || saved[3] instanceof Lang.Float)) {
                anchorMinute = saved[0];
                anchorBattery = saved[1].toFloat();
                ratePerDay = saved[2] > 0 && saved[2] <= 100 ? saved[2].toFloat() : null;
                previousBattery = saved[3].toFloat();
            }
        } catch (e) {}
    }
    function persist() {
        try {
            Storage.setValue(KEY, [anchorMinute,anchorBattery,ratePerDay == null ? 0.0 : ratePerDay,previousBattery]);
        } catch (e) {}
    }
    function reset(nowMinute, level) {
        anchorMinute = nowMinute;
        anchorBattery = level;
        previousBattery = level;
        ratePerDay = null;
    }
    function sample(nowMinute, level, charging, writeAllowed) {
        if (level < 0 || level > 100) { return; }
        if (anchorMinute < 0 || anchorBattery < 0 || anchorBattery > 100 ||
            nowMinute < anchorMinute || nowMinute-anchorMinute > 4320 ||
            level > anchorBattery + 0.5 || (previousBattery >= 0 && level > previousBattery + 0.5) ||
            charging || wasCharging) {
            var shouldWrite = !wasCharging || !charging;
            reset(nowMinute,level);
            if (writeAllowed && shouldWrite) { persist(); }
            wasCharging = charging;
            return;
        }
        wasCharging = false;
        previousBattery = level;
        var elapsed = nowMinute-anchorMinute;
        var loss = anchorBattery-level;
        if (elapsed >= 720 && loss >= 3.0) {
            var measured = loss*1440.0/elapsed;
            if (measured >= 0.5 && measured <= 100.0) {
                ratePerDay = ratePerDay == null ? measured : ratePerDay*0.6 + measured*0.4;
            } else { ratePerDay = null; }
            anchorMinute = nowMinute;
            anchorBattery = level;
            if (writeAllowed) { persist(); }
        }
    }
    function daysLeft(level, nativeDays, charging) {
        if (charging) { return null; }
        if (ratePerDay != null && ratePerDay >= 0.5 && level >= 0) {
            var predicted = level / ratePerDay;
            if (predicted <= 99) { return predicted; }
        }
        return nativeDays;
    }
}
