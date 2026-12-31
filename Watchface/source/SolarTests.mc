using Toybox.Test;
using Toybox.Lang;
using Toybox.Weather;

// Compiled only into the Garmin test build. Run with monkeydo -t on the FR965 simulator.
(:test)
function batteryArcBounds(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    v.makeBatterySegments(0);
    Test.assertEqual(0, v.batterySegments.size());
    v.makeBatterySegments(100);
    Test.assert(v.batterySegments.size() > 0);
    Test.assertEqual(235, v.batterySegments[0][0]);
    Test.assertEqual(305, v.batterySegments[v.batterySegments.size()-1][1]);
    for (var i = 0; i < v.batterySegments.size(); i++) {
        Test.assert(v.batterySegments[i][1] > v.batterySegments[i][0]);
        Test.assert(v.batterySegments[i][1] - v.batterySegments[i][0] <= 2);
        if (i > 0) { Test.assertEqual(v.batterySegments[i-1][1],v.batterySegments[i][0]); }
    }
    Test.assertEqual(0xc05761, v.batteryColor(0));
    Test.assertEqual(0x93c49f, v.batteryColor(100));
    return true;
}

(:test)
function solarArcContinuity(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    // Short Bergen winter day; transition bands must not overlap or create gaps.
    v.makeSolarSegments(565, 930);
    Test.assertEqual(55, v.solarSegments[0][0]);
    Test.assertEqual(125, v.solarSegments[v.solarSegments.size()-1][1]);
    for (var i = 1; i < v.solarSegments.size(); i++) {
        Test.assertEqual(v.solarSegments[i-1][1], v.solarSegments[i][0]);
    }
    Test.assertEqual(0x52658b, v.solarColor(0, 565, 930));
    Test.assertEqual(0xeda85c, v.solarColor(565, 565, 930));
    Test.assertEqual(0xdf7b67, v.solarColor(930, 565, 930));
    Test.assertEqual(0x52658b, v.solarColor(720, 720, 720));
    return true;
}

(:test)
function clockAndWeatherCases(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    v.is24Hour = true;
    Test.assertEqual(0, v.clockHour(0));
    Test.assertEqual(23, v.clockHour(23));
    Test.assertEqual("16:46", v.formatSolarTime(16, 46));
    Test.assertEqual("08:05", v.formatSolarTime(8, 5));
    v.is24Hour = false;
    Test.assertEqual(12, v.clockHour(0));
    Test.assertEqual(12, v.clockHour(12));
    Test.assertEqual(1, v.clockHour(13));
    Test.assertEqual("4:46 PM", v.formatSolarTime(16, 46));
    Test.assertEqual("12:05 AM", v.formatSolarTime(0, 5));
    Test.assertEqual("12:05 PM", v.formatSolarTime(12, 5));
    Test.assertEqual(2, v.weatherSymbol(Weather.CONDITION_DRIZZLE));
    Test.assertEqual(3, v.weatherSymbol(Weather.CONDITION_SNOW));
    return true;
}

(:test)
function complicationTouchRegions(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    Test.assertEqual(24, v.touchHalfWidth(0));
    Test.assertEqual(42, v.touchHalfWidth(30));
    Test.assertEqual(SolarLayout.TOUCH_MAX_HALF_WIDTH, v.touchHalfWidth(100));
    v.weatherTarget = [165,336,50];
    v.notificationTarget = [289,336,50];
    Test.assertEqual(1,v.hitInfo(165,336));
    Test.assertEqual(2,v.hitInfo(289,336));
    Test.assertEqual(0,v.hitInfo(227,336));
    Test.assertEqual(0,v.hitInfo(165,300));
    v.weatherTarget = null;
    v.notificationTarget = [227,336,45];
    Test.assertEqual(2,v.hitInfo(227,336));
    v.sleeping = true;
    Test.assertEqual(0,v.hitInfo(227,336));
    v.sleeping = false;
    v.displayLow = true;
    Test.assert(v.lowPowerDisplay());
    Test.assertEqual(0,v.hitInfo(227,336));
    v.displayLow = false;
    v.displayOff = true;
    Test.assert(v.lowPowerDisplay());
    Test.assertEqual(0,v.hitInfo(227,336));
    v.displayOff = false;
    Test.assert(!v.lowPowerDisplay());
    return true;
}

(:test)
function smartLabelCases(logger as Test.Logger) as Lang.Boolean {
    var s = new SolarSmartData();
    Test.assertEqual("80%",s.forecastLabel(80,5.0));
    Test.assertEqual(2,s.forecastKind(80,9.0));
    Test.assertEqual("29km/h",s.forecastLabel(20,8.0));
    Test.assertEqual(7,s.forecastKind(20,8.0));
    Test.assertEqual("0%",s.forecastLabel(0,null));
    Test.assertEqual("18km/h",s.forecastLabel(null,5.0));
    Test.assert(s.forecastLabel(-1,-1) == null);
    Test.assertEqual("~7d",s.estimateLabel(7.8));
    Test.assertEqual("~12h",s.estimateLabel(0.5));
    Test.assertEqual("",s.estimateLabel(null));
    return true;
}

(:test)
function batteryTrendCases(logger as Test.Logger) as Lang.Boolean {
    var trend = new SolarBatteryTrend();
    // Never access the persistent store in these deterministic unit tests.
    trend.sample(1000,70.0,false,false);
    Test.assertEqual(5.0,trend.daysLeft(70.0,5.0,false));
    trend.sample(1100,69.0,false,false);
    Test.assert(trend.ratePerDay == null);
    trend.sample(1720,66.0,false,false);
    Test.assertEqual(8.0,trend.ratePerDay);
    Test.assertEqual(8.25,trend.daysLeft(66.0,5.0,false));
    trend.sample(1721,67.0,true,false);
    Test.assert(trend.ratePerDay == null);
    Test.assert(trend.daysLeft(67.0,5.0,true) == null);
    trend.sample(1800,90.0,false,false);
    Test.assertEqual(5.0,trend.daysLeft(90.0,5.0,false));
    trend.sample(1700,89.0,false,false);
    Test.assert(trend.ratePerDay == null);
    return true;
}

(:test)
function forecastTouchCases(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    v.weatherTarget = [135,336,45];
    v.forecastTarget = [279,336,76];
    Test.assertEqual(1,v.hitInfo(135,336));
    Test.assertEqual(1,v.hitInfo(305,336));
    v.forecastTarget = null;
    v.notificationTarget = [289,336,45];
    Test.assertEqual(2,v.hitInfo(289,336));
    v.onEnterSleep();
    Test.assertEqual(0,v.hitInfo(289,336));
    return true;
}

(:test)
function solarNightModeCases(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    Test.assert(v.isNightAt(99,100,200));
    Test.assert(!v.isNightAt(100,100,200));
    Test.assert(!v.isNightAt(199,100,200));
    Test.assert(v.isNightAt(200,100,200));
    Test.assert(!v.isNightAt(150,null,200));
    Test.assert(!v.isNightAt(150,200,100));
    v.slotValues[0]=4;
    v.setNightMode(true);
    Test.assert(v.nightMode);
    Test.assertEqual(-1,v.slotValues[0]);
    v.setNightMode(false);
    Test.assert(!v.nightMode);
    return true;
}

(:test)
function forecastCacheRollover(logger as Test.Logger) as Lang.Boolean {
    var cache = new SolarForecastCache();
    cache.begin(650);
    // Deliberately unsorted, include duplicate and expired bucket.
    cache.addBucket(39000,43200,5,4.0);
    cache.addBucket(39000,36000,90,4.0);
    cache.addBucket(39000,39600,10,4.0);
    cache.addBucket(39000,39600,5,4.0);
    cache.addBucket(39000,46800,5,4.0);
    cache.addBucket(39000,32400,100,20.0);
    var before = cache.display(39000,false) as Lang.Array<Lang.Number or Lang.String>;
    Test.assertEqual("90%",before[1]);
    // No new native weather call as we pass 11:00.
    var after = cache.display(39660,false) as Lang.Array<Lang.Number or Lang.String>;
    Test.assertEqual("5%",after[1]);
    Test.assert(cache.display(45000,false)==null); // expired retrieval (>90 min)
    cache.clear();
    Test.assert(cache.display(39660,false)==null);
    cache.begin(661);
    cache.addBucket(39660,39600,null,10.0);
    var wind = cache.display(39660,true) as Lang.Array<Lang.Number or Lang.String>;
    Test.assertEqual("22mph",wind[1]);
    return true;
}

(:test)
function batteryTrendGaps(logger as Test.Logger) as Lang.Boolean {
    var b = new SolarBatteryTrend();
    b.sample(1000,70.0,false,false);
    b.sample(2500,60.0,false,false); // unobserved gap is not reliable discharge
    Test.assert(b.ratePerDay==null);
    Test.assertEqual(4.0,b.daysLeft(60.0,4.0,false));
    b.sample(3000,59.0,false,false);
    b.sample(3220,56.0,false,false);
    Test.assert(b.ratePerDay!=null);
    b.sample(3230,58.0,false,false); // unseen recharge
    Test.assert(b.ratePerDay==null);
    Test.assert(b.daysLeft(58.0,0.0,false)==null);
    var labels = new SolarSmartData();
    Test.assertEqual("<1h",labels.estimateLabel(0.01));
    Test.assertEqual("99+",labels.notificationLabel(120));
    return true;
}

(:test)
function midnightSolarWrap(logger as Test.Logger) as Lang.Boolean {
    var v = new SolarView();
    Test.assert(v.solarColor(0,60,1390)!=0x52658b);
    Test.assertEqual(0x52658b,v.solarColor(5,60,1390));
    Test.assertEqual(0xdf7b67,v.solarColor(1390,60,1390));
    Test.assertEqual(-1,v.weatherSymbol(null));
    return true;
}
