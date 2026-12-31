#!/usr/bin/env python3
"""Draw a faithful design preview using project assets and sample data, not a Garmin simulator capture."""
from pathlib import Path
from PIL import Image,ImageDraw
import math,re,argparse,json
parser=argparse.ArgumentParser();parser.add_argument('--output',type=Path,required=True);parser.add_argument('--native',action='store_true');parser.add_argument('--time',default='10:44:42');parser.add_argument('--date',default='Wed 30 Dec');parser.add_argument('--battery',type=int,default=68);parser.add_argument('--temperature',default='8°');parser.add_argument('--weather-icon',default='WeatherRain');parser.add_argument('--notifications',default='17');parser.add_argument('--rain',type=int,default=80);parser.add_argument('--wind',type=int,default=24);parser.add_argument('--battery-estimate',default='~7d');args=parser.parse_args()
ROOT=Path(__file__).resolve().parents[1];L=json.loads((ROOT/'scripts/layout.json').read_text());P=ROOT/'Watchface/resources';D=P/'drawables';S=1 if args.native else 3;W=L['SCREEN_SIZE'];CX=CY=W//2;R=W*L['RING_RADIUS_RATIO']
im=Image.new('RGB',(W*S,W*S),(0,0,0));draw=ImageDraw.Draw(im)
def line(a,b,c,width=1):draw.line(tuple(round(v*S) for v in (*a,*b)),fill=c,width=round(width*S))
def pt(a,r):q=math.radians(a);return (CX+r*math.cos(q),CY+r*math.sin(q))
def arc(a,b,c,width=5):
 if b<=a:return
 draw.arc(tuple(round(v*S) for v in (CX-R,CY-R,CX+R,CY+R)),a,b,fill=c,width=round(width*S))
def paste(name,x,y):
 p=Image.open(D/(name+'.png')).convert('RGBA');p=p.resize((p.width*S,p.height*S),Image.Resampling.LANCZOS);im.paste(p,(round(x*S),round(y*S)),p)
class Font:
 def __init__(self,name):
  self.atlas=Image.open(P/f'fonts/{name}.png').convert('L');self.chars={};self.h=0
  for row in (P/f'fonts/{name}.fnt').read_text().splitlines():
   if row.startswith('common '):self.h=int(re.search(r'lineHeight=(\d+)',row)[1])
   if row.startswith('char '):
    kv={k:int(v) for k,v in re.findall(r'(\w+)=(-?\d+)',row)};self.chars[chr(kv['id'])]=kv
 def width(self,s):return sum(self.chars[ch]['xadvance'] for ch in s)
 def label(self,x,y,s,color):
  left=x-self.width(s)/2;top=y-self.h/2
  for ch in s:
   v=self.chars[ch];w,h=v['width'],v['height'];mask=self.atlas.crop((v['x'],v['y'],v['x']+w,v['y']+h)).resize((w*S,h*S),Image.Resampling.LANCZOS);p=Image.new('RGB',mask.size,color);im.paste(p,(round((left+v['xoffset'])*S),round((top+v['yoffset'])*S)),mask);left+=v['xadvance']
meta=Font('meta');small=Font('meta_small')
def pair(center,y,name,s,c,font=meta):
 width=font.width(s);left=center-(26+5+width)/2;paste(name,left,y-13);font.label(left+31+width/2,y,s,c)
def blend(a,b,t):t=max(0,min(1,t));return tuple(round(x*(1-t)+y*t) for x,y in zip(a,b))
knots=[0,20,45,80,100];colors=[(192,87,97),(224,150,94),(224,201,114),(117,173,137),(147,196,159)]
def battery(p):
 for i in range(4):
  if p<=knots[i+1]:return blend(colors[i],colors[i+1],(p-knots[i])/(knots[i+1]-knots[i]))
 return colors[-1]
def solar(m,r,s):
 night=(82,101,139);dawn=(237,168,92);day=(239,209,124);dusk=(223,123,103);tw=min(75,(s-r)/2)
 if tw<=0 or m<r-75 or m>s+75:return night
 if m<r:return blend(night,dawn,(m-(r-75))/75)
 if m<r+tw:return blend(dawn,day,(m-r)/tw)
 if m<=s-tw:return day
 if m<s:return blend(day,dusk,(m-(s-tw))/tw)
 return blend(dusk,night,(m-s)/75)
# Smooth, rounded satin arc concept. Supersample ONLY the arc layer.
def satin(a,b,col,width,highlight=True):
 if b<=a:return
 scale=4
 overlay=Image.new('RGBA',(W*scale,W*scale))
 dr=ImageDraw.Draw(overlay)
 r=int(R-L['RING_INSET'])
 def p(deg,radius=r):
  q=math.radians(deg);return (round((CX+radius*math.cos(q))*scale),round((CY+radius*math.sin(q))*scale))
 steps=max(1,math.ceil((b-a)*6))
 for i in range(steps):
  aa=a+(b-a)*i/steps;bb=a+(b-a)*(i+1)/steps
  c=col((aa+bb)/2) if callable(col) else col
  dr.line((p(aa),p(bb)),fill=c+(255,),width=round(width*scale))
  if highlight:
   hi=blend(c,(235,237,239),0.14)
   dr.line((p(aa,r+width*0.22),p(bb,r+width*0.22)),fill=hi+(255,),width=scale)
 for angle in (a,b):
  x,y=p(angle);rad=width*scale/2;c=col(angle) if callable(col) else col
  dr.ellipse((round(x-rad),round(y-rad),round(x+rad),round(y+rad)),fill=c+(255,))
 # Preserve existing watchface pixels exactly outside the new arc.
 layer=overlay.resize(im.size,Image.Resampling.LANCZOS)
 im.paste(layer,(0,0),layer)

# Match the native-pixel dithered halo without runtime enlargement.
halo=Image.open(D/'WhiteHalo.png').convert('RGB').resize((L["HALO_WIDTH"]*S,L["HALO_HEIGHT"]*S),Image.Resampling.BILINEAR)
im.paste(halo,(round((CX-L["HALO_WIDTH"]/2)*S),round((CY-L["HALO_HEIGHT"]/2)*S)))
b=args.battery;length=70*b/100
satin(235,305,(53,56,60),L['BATTERY_TRACK_WIDTH'],False)
def battery_satin(angle):
 f=(angle-235)/max(length,0.01)
 return battery(b-22*(1-f))
satin(235,235+length,battery_satin,L['BATTERY_ARC_WIDTH'],False)
battery_text=args.battery_estimate or f'{b}%';bw=small.width(battery_text);bl=CX-(20+6+bw)/2;by=W*L["BATTERY_Y_RATIO"]
draw.rectangle(tuple(round(v*S) for v in (bl,by-6,bl+18,by+6)),outline=(201,205,211),width=S)
draw.rectangle(tuple(round(v*S) for v in (bl+18,by-2,bl+20,by+2)),fill=(201,205,211))
draw.rectangle(tuple(round(v*S) for v in (bl+2,by-4,bl+2+round(14*b/100),by+4)),fill=(201,205,211))
small.label(bl+26+bw/2,by,battery_text,(201,205,211));meta.label(CX,W*L["DATE_Y_RATIO"],args.date,(201,205,211))
hour,minute,seconds=args.time.split(':')
night = int(hour)*60+int(minute) < 525 or int(hour)*60+int(minute) >= 1000
prefix='Night' if night else ''
for i,ch in enumerate(hour+minute):paste(prefix+('Hour' if i<2 else 'Minute')+ch,L["DIGIT_X"]+i*L["DIGIT_PITCH"],L["DIGIT_Y"])
paste(prefix+'Second'+seconds[0],L["SEC_X"],L["SEC_Y"]);paste(prefix+'Second'+seconds[1],L["SEC_X"]+L["SEC_PITCH"],L["SEC_Y"])
if int(args.notifications)>0:
 pair(CX-L["INFO_OFFSET"],W*L["INFO_Y_RATIO"],args.weather_icon,args.temperature,(201,205,211));pair(CX+L["INFO_OFFSET"],W*L["INFO_Y_RATIO"],'Bell',args.notifications,(201,205,211))
else:
 pair(CX-L["INFO_OFFSET"],W*L["INFO_Y_RATIO"],args.weather_icon,args.temperature,(201,205,211))
 kind,forecast=('WeatherWind',f'{args.wind}km/h') if args.rain<40 and args.wind>=25 else ('WeatherRain',f'{args.rain}%')
 pair(CX+L["INFO_OFFSET"],W*L["INFO_Y_RATIO"],kind,forecast,(201,205,211),meta)
rise=525;setting=1000
def sun_satin(angle):
 return solar((125-angle)*1440/70,rise,setting)
satin(55,125,sun_satin,L['SOLAR_ARC_WIDTH'],False)
moment=int(hour)*60+int(minute)
next_icon,next_label=('Sunrise','08:45') if moment<rise or moment>=setting else ('Sunset','16:40')
pair(CX,W*L["SOLAR_Y_RATIO"],next_icon,next_label,(201,205,211),small);dot=pt(125-70*moment/1440,int(R-L['RING_INSET']));draw.ellipse(tuple(round(v*S) for v in (dot[0]-L['SOLAR_MARKER_RADIUS'],dot[1]-L['SOLAR_MARKER_RADIUS'],dot[0]+L['SOLAR_MARKER_RADIUS'],dot[1]+L['SOLAR_MARKER_RADIUS'])),fill=(228,230,232));draw.ellipse(tuple(round(v*S) for v in (dot[0]-1,dot[1]-1,dot[0]+1,dot[1]+1)),fill=(55,59,65))
result=Image.new('RGB',(W*S,W*S),(22,24,27));mask=Image.new('L',result.size);ImageDraw.Draw(mask).ellipse((0,0,W*S-1,W*S-1),fill=255);result.paste(im,(0,0),mask);result=result.resize((908,908),Image.Resampling.LANCZOS) if not args.native else result;result.save(args.output)
