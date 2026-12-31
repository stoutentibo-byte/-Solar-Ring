#!/usr/bin/env python3
"""Garmin-inspired compact data labels and weather glyphs. No Garmin artwork embedded."""
import argparse, math
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
import io
p=argparse.ArgumentParser()
p.add_argument('--font',type=Path,required=True,help='OFL Roboto variable font')
p.add_argument('--resources',type=Path,required=True)
a=p.parse_args()
font=TTFont(a.font)
instantiateVariableFont(font,{'wdth':100,'wght':490},inplace=True)
buf=io.BytesIO();font.save(buf)
F=a.resources/'fonts';D=a.resources/'drawables'
def atlas(name,size,w,h,chars):
    face=ImageFont.truetype(io.BytesIO(buf.getvalue()),size)
    asc,desc=face.getmetrics();lineH=asc+desc
    im=Image.new('RGB',(w,h),'black');d=ImageDraw.Draw(im);x=y=2;lines=[]
    for ch in chars:
        l,t,r,b=face.getbbox(ch,anchor='ls');adv=round(face.getlength(ch));gw=max(1,r-l);gh=max(1,b-t)
        if x+gw+2>=w:x=2;y+=lineH+2
        if ch!=' ':d.text((x-l,y-t),ch,font=face,fill='white',anchor='ls')
        lines.append(f'char id={ord(ch)} x={x} y={y} width={gw} height={gh} xoffset={l} yoffset={asc+t} xadvance={adv} page=0 chnl=15')
        x+=gw+2
    assert y+lineH<=h,(name,y,lineH,h)
    im.save(F/f'{name}.png')
    (F/f'{name}.fnt').write_text(f'info face="Roboto" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\ncommon lineHeight={lineH} base={asc} scaleW={w} scaleH={h} pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0\npage id=0 file="{name}.png"\nchars count={len(lines)}\n'+'\n'.join(lines)+'\n')
atlas('meta',24,256,256,' 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz%°:-/+')
atlas('meta_small',21,128,128,' 0123456789%:-APMdhkm/~<')
# User's stock reference has a solid, compact three-lobed cloud with short
# diagonal raindrops and a broad half-sun at the horizon. Draw at 6x for AA.
S=6;c=(202,207,214,255)
for name in ['WeatherSun','WeatherCloud','WeatherRain','WeatherSnow','WeatherWind','Bell','Sunrise','Sunset']:
    im=Image.new('RGBA',(26*S,26*S));d=ImageDraw.Draw(im)
    def ellipse(x0,y0,x1,y1):d.ellipse(tuple(round(v*S) for v in (x0,y0,x1,y1)),fill=c)
    def poly(pts):d.polygon([(round(x*S),round(y*S)) for x,y in pts],fill=c)
    def roundline(pts,width=2):
        ps=[(round(x*S),round(y*S)) for x,y in pts]
        d.line(ps,fill=c,width=round(width*S),joint='curve')
        for x,y in [ps[0],ps[-1]]:d.ellipse((x-width*S/2,y-width*S/2,x+width*S/2,y+width*S/2),fill=c)
    def rect(x0,y0,x1,y1):d.rectangle(tuple(round(v*S) for v in (x0,y0,x1,y1)),fill=c)
    if name=='WeatherWind':
        # Three rounded, flowing wind strokes, consistent with the monochrome set.
        roundline([(2,7),(15,7),(17,6),(18,4),(17,2),(15,2)],1.8)
        roundline([(1,13),(21,13),(23,12),(24,10),(23,8),(21,8)],1.8)
        roundline([(4,19),(15,19),(17,20),(18,22),(17,24),(15,24)],1.8)
    elif name.startswith('Weather') and name!='WeatherSun':
        offset=3 if name=='WeatherCloud' else 0
        # Flat base, softly rounded top; broad middle dome & small lateral lobes.
        ellipse(1.0,7.5+offset,11.0,16.0+offset)
        ellipse(5.2,2.1+offset,19.1,16.3+offset)
        ellipse(15.6,6.5+offset,24.8,16.0+offset)
        rect(5,11+offset,21,16.3+offset)
        if name=='WeatherRain':
            for x in [7,11.4,15.8,20.2]:
                roundline([(x,18.6),(x-2.1,23.1)],1.85)
        if name=='WeatherSnow':
            for x in [8,17]:
                for ang in [0,60,120]:
                    rad=math.radians(ang);dx=2.0*math.cos(rad);dy=2.0*math.sin(rad)
                    roundline([(x-dx,21-dy),(x+dx,21+dy)],1.25)
    elif name=='WeatherSun':
        ellipse(7.7,7.7,18.3,18.3)
        for ang in range(0,360,45):
            t=math.radians(ang);roundline([(13+8.1*math.cos(t),13+8.1*math.sin(t)),(13+11.1*math.cos(t),13+11.1*math.sin(t))],2.0)
    elif name=='Bell':
        # Solid bell silhouette like Garmin's Forerunner 965 Controls menu
        # Notifications symbol (rounded crown, flared base and separate clapper).
        # Drawn from geometric primitives, not the original Garmin SVG.
        ellipse(11.0,1.0,15.0,5.1)
        ellipse(5.3,3.8,20.7,20.0)
        rect(5.3,11.3,20.7,17.0)
        poly([(5.3,16.3),(3.8,18.3),(3.8,20.1),(22.2,20.1),(22.2,18.3),(20.7,16.3)])
        d.pieslice(tuple(round(v*S) for v in (9.6,18.6,16.4,25.4)),0,180,fill=c)
    else:
        d.pieslice(tuple(round(v*S) for v in (6.4,10.5,19.6,23.7)),180,360,fill=c)
        roundline([(2,18),(24,18)],2.0)
        for ang in (200,235,270,305,340):
            t=math.radians(ang);roundline([(13+8.8*math.cos(t),17+8.8*math.sin(t)),(13+11.3*math.cos(t),17+11.3*math.sin(t))],1.9)
        if name=='Sunrise':roundline([(10.8,23.8),(13,21.6),(15.2,23.8)],1.4)
        else:roundline([(10.8,21.6),(13,23.8),(15.2,21.6)],1.4)
    im.resize((26,26),Image.Resampling.LANCZOS).save(D/f'{name}.png')
