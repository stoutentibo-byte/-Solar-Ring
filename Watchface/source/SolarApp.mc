using Toybox.Application;
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Math;
using Toybox.Weather;


class SolarApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() { return [new SolarView()]; }
}
class SolarView extends WatchUi.WatchFace {
    var sleeping = false;
    function initialize() { WatchFace.initialize(); }
    function onEnterSleep() { sleeping = true; }
    function onExitSleep() { sleeping = false; WatchUi.requestUpdate(); }
    function batteryColor(b) {
        if (b > 60) { return 0x639879; }
        if (b > 30) { return 0xc3b35e; }
        if (b > 15) { return 0xc58a50; }
        return 0xae555a;
    }
    function point(angle,r,cx,cy) {
        var a = angle * Math.PI / 180.0;
        return [cx + r*Math.cos(a), cy + r*Math.sin(a)];
    }
    function arc(dc,a,b,r,cx,cy,col) {
        dc.setColor(col,Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        for(var i=a; i<b; i+=1) {
            var p=point(i,r,cx,cy); var q=point(i+1>b?b:i+1,r,cx,cy);
            dc.drawLine(p[0],p[1],q[0],q[1]);
        }
    }
    function label(dc,x,y,font,s,col) {
        dc.setColor(col,Graphics.COLOR_TRANSPARENT);
        dc.drawText(x,y,font,s,Graphics.TEXT_JUSTIFY_CENTER|Graphics.TEXT_JUSTIFY_VCENTER);
    }
    function minutes(m) { var t=Gregorian.info(m,Time.FORMAT_SHORT); return t.hour*60+t.min; }
    function fmt(m) { var t=Gregorian.info(m,Time.FORMAT_SHORT); return t.hour.format("%02d")+":"+t.min.format("%02d"); }
    function solarColor(m,rise,set) {
        if(m<rise-45 || m>set+45) { return 0x394963; }
        if(m<rise+45) { return 0xc98c58; }
        if(m>set-45) { return 0xb66a52; }
        return 0xd6bf79;
    }
    var glyphs = null;
    function onLayout(dc) {
        glyphs = [
            [WatchUi.loadResource(Rez.Drawables.Hour0), WatchUi.loadResource(Rez.Drawables.Hour1), WatchUi.loadResource(Rez.Drawables.Hour2), WatchUi.loadResource(Rez.Drawables.Hour3), WatchUi.loadResource(Rez.Drawables.Hour4), WatchUi.loadResource(Rez.Drawables.Hour5), WatchUi.loadResource(Rez.Drawables.Hour6), WatchUi.loadResource(Rez.Drawables.Hour7), WatchUi.loadResource(Rez.Drawables.Hour8), WatchUi.loadResource(Rez.Drawables.Hour9)],
            [WatchUi.loadResource(Rez.Drawables.Minute0), WatchUi.loadResource(Rez.Drawables.Minute1), WatchUi.loadResource(Rez.Drawables.Minute2), WatchUi.loadResource(Rez.Drawables.Minute3), WatchUi.loadResource(Rez.Drawables.Minute4), WatchUi.loadResource(Rez.Drawables.Minute5), WatchUi.loadResource(Rez.Drawables.Minute6), WatchUi.loadResource(Rez.Drawables.Minute7), WatchUi.loadResource(Rez.Drawables.Minute8), WatchUi.loadResource(Rez.Drawables.Minute9)],
            [WatchUi.loadResource(Rez.Drawables.Second0), WatchUi.loadResource(Rez.Drawables.Second1), WatchUi.loadResource(Rez.Drawables.Second2), WatchUi.loadResource(Rez.Drawables.Second3), WatchUi.loadResource(Rez.Drawables.Second4), WatchUi.loadResource(Rez.Drawables.Second5), WatchUi.loadResource(Rez.Drawables.Second6), WatchUi.loadResource(Rez.Drawables.Second7), WatchUi.loadResource(Rez.Drawables.Second8), WatchUi.loadResource(Rez.Drawables.Second9)]
        ];
    }
    function drawClock(dc,t,w,h) {
        var digits=[(t.hour/10).toNumber(),t.hour%10,(t.min/10).toNumber(),t.min%10];
        for(var k=0;k<4;k++) { dc.drawBitmap(82+k*65,160,glyphs[k<2?0:1][digits[k]]); }
        dc.drawBitmap(345,213,glyphs[2][(t.sec/10).toNumber()]);
        dc.drawBitmap(362,213,glyphs[2][t.sec%10]);
    }
    function drawInfo(dc,cx,h) {
        var temp="--";
        try { var weather=Weather.getCurrentConditions(); if(weather!=null && weather.temperature!=null) { temp=weather.temperature.format("%d")+"°"; } } catch(e) {}
        label(dc,cx-52,h*0.72,Graphics.FONT_SMALL,temp,0xaaaaaa);
        var count=System.getDeviceSettings().notificationCount;
        if(count!=null && count>0) { label(dc,cx+52,h*0.72,Graphics.FONT_SMALL,count.toString(),0xaaaaaa); }
        dc.setColor(0xaaaaaa,Graphics.COLOR_TRANSPARENT); dc.setPenWidth(2);
        var x=cx-85; var y=h*0.72; dc.drawCircle(x,y-3,5); dc.drawLine(x-8,y+5,x+8,y+5);
        if(count!=null && count>0) { x=cx+26; dc.drawArc(x,y,7,Graphics.ARC_CLOCKWISE,0,180); dc.drawLine(x-7,y,x-7,y+5); dc.drawLine(x+7,y,x+7,y+5); dc.drawLine(x-9,y+5,x+9,y+5); }
    }
    function onUpdate(dc) {
        var w=dc.getWidth(); var h=dc.getHeight(); var cx=w/2; var cy=h/2; var r=w*0.43;
        dc.setColor(Graphics.COLOR_BLACK,Graphics.COLOR_BLACK); dc.clear();
        var now=Time.now(); var t=Gregorian.info(now,Time.FORMAT_SHORT);
        var clock=fmt(now);
        if(sleeping) { label(dc,cx,cy,Graphics.FONT_NUMBER_MEDIUM,clock,0x777777); return; }
        for(var i=0;i<60;i++) {
            var p=point(i*6-90,r,cx,cy); var q=point(i*6-90,r-(i%5==0?12:5),cx,cy);
            dc.setColor(i%5==0?0x888b90:0x36383b,Graphics.COLOR_TRANSPARENT); dc.setPenWidth(1); dc.drawLine(p[0],p[1],q[0],q[1]);
        }
        var b=System.getSystemStats().battery;
        arc(dc,235,305,r,cx,cy,0x48484b); arc(dc,235,235+70*b/100.0,r,cx,cy,batteryColor(b));
        label(dc,cx,h*0.18,Graphics.FONT_TINY,b.format("%d")+"%",0x999999);
        label(dc,cx,h*0.27,Graphics.FONT_SMALL,t.day.format("%02d")+" / "+t.month.format("%02d"),0xaaaaaa);
        drawClock(dc,t,w,h);
        drawInfo(dc,cx,h);
        arc(dc,55,125,r,cx,cy,0x394963);
        // Weather API uses the last available weather location. No fabricated solar times.
        try {
            var sunrise=Weather.getSunrise(null,now); var sunset=Weather.getSunset(null,now);
            if(sunrise!=null && sunset!=null) {
                var sr=minutes(sunrise); var ss=minutes(sunset);
                for(var j=0;j<70;j++) { arc(dc,55+j,56+j,r,cx,cy,solarColor((69-j)*1440.0/70,sr,ss)); }
                var next=minutes(now)<sr?sunrise:sunset;
                if(minutes(now)>=ss) { next=Weather.getSunrise(null,now.add(new Time.Duration(86400))); }
                if(next!=null) { label(dc,cx,h*0.82,Graphics.FONT_TINY,fmt(next),0xaaaaaa); }
            } else { label(dc,cx,h*0.82,Graphics.FONT_TINY,"--:--",0xaaaaaa); }
        } catch(e) { label(dc,cx,h*0.82,Graphics.FONT_TINY,"--:--",0xaaaaaa); }
        var dot=point(125-70*minutes(now)/1440.0,r,cx,cy); dc.setColor(0xdddddd,Graphics.COLOR_TRANSPARENT); dc.fillCircle(dot[0],dot[1],4);
    }
}
