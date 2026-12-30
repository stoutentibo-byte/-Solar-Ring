from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import distance_transform_edt
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
import numpy as np
import math
import argparse
parser = argparse.ArgumentParser(description="Regenerate Solar Ring stock-inspired bitmap typography and icons from OFL Roboto fonts.")
parser.add_argument("--font-dir", type=Path, required=True, help="Folder containing roboto.ttf and roboto-italic.ttf from Google Fonts")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
p = root / "Watchface/resources/drawables"
fp = args.font_dir.resolve()
for filename, output, axes in [("roboto.ttf", "roboto-ui.ttf", {"wdth":100,"wght":450}),("roboto.ttf", "roboto-seconds.ttf", {"wdth":75,"wght":400})]:
    f = TTFont(fp / filename); instantiateVariableFont(f, axes, inplace=True).save(fp / output)
f=TTFont(fp/'roboto-italic.ttf'); instantiateVariableFont(f,{'wdth':75,'wght':800},inplace=True).save(fp/'roboto-clock.ttf')
font=ImageFont.truetype(str(fp/'roboto-clock.ttf'),680);secfont=ImageFont.truetype(str(fp/'roboto-seconds.ttf'),29)
scale=4; w,h=58,128
masks=[]
for i in range(10):
 box=font.getbbox(str(i),anchor='ls');m=Image.new('L',(box[2]-box[0]+4,box[3]-box[1]+4));ImageDraw.Draw(m).text((2-box[0],2-box[1]),str(i),font=font,fill=255,anchor='ls');m=m.crop(m.getbbox());masks.append(m)
maxw=max(m.width for m in masks);maxh=max(m.height for m in masks);canvas=Image.new('RGB',(580,256),'black')
for i,m in enumerate(masks):
 m=m.resize((round(m.width/maxw*54*scale),round(m.height/maxh*121*scale)),Image.Resampling.LANCZOS);a=Image.new('L',((w+20)*scale,h*scale));a.paste(m,((a.width-m.width)//2,(h*scale-m.height)//2));a=a.transform(a.size,Image.Transform.AFFINE,(1,-0.05,0.05*a.height/2,0,1,0),Image.Resampling.BICUBIC);a=a.crop(a.getbbox());a.thumbnail((54*scale,122*scale),Image.Resampling.LANCZOS);c=Image.new('L',(w*scale,h*scale));c.paste(a,((w*scale-a.width)//2,(h*scale-a.height)//2));ar=np.pad(np.asarray(c)>127,24,constant_values=False)
 # Gently round corners; retain the rounded stock-like profile without sharp corners.
 r=2.2*scale;er=distance_transform_edt(ar)>r;op=distance_transform_edt(~er)<=r;di=distance_transform_edt(~op)<=1.4*scale;ar=distance_transform_edt(di)>1.4*scale;dist=distance_transform_edt(ar)[24:-24,24:-24];ar=ar[24:-24,24:-24]
 out=np.zeros((h,w,4),dtype=np.uint8)
 for typ,mask in [('Hour',ar&(dist<2.8*scale)),('Minute',ar)]:
  au=Image.fromarray(np.uint8(mask)*255).resize((w,h),Image.Resampling.LANCZOS);color=np.linspace(239,149,h).reshape(h,1)*np.ones((h,w))
  if typ=='Minute':
   inner=Image.fromarray(np.uint8((dist>=3.0*scale)&(dist<4.2*scale))*255).resize((w,h),Image.Resampling.LANCZOS);color*=1-0.42*np.asarray(inner)/255.0
  out[:,:,:3]=color[:,:,None];out[:,:,3]=np.asarray(au);im=Image.fromarray(out,'RGBA');im.save(p/f'{typ}{i}.png');canvas.paste(im,(i*58,(typ=='Minute')*128),im)
 # Stock-style slender seconds, independent of large bold time numerals.
 char=str(i);bbox=secfont.getbbox(char,anchor='ls');s=Image.new('L',(bbox[2]-bbox[0]+4,bbox[3]-bbox[1]+4));ImageDraw.Draw(s).text((2-bbox[0],2-bbox[1]),char,font=secfont,fill=255,anchor='ls');s=s.crop(s.getbbox());s.thumbnail((14,26),Image.Resampling.LANCZOS);rgba=Image.new('RGBA',(s.width,s.height),(220,220,220,255));rgba.putalpha(s);sec=Image.new('RGBA',(16,31));sec.paste(rgba,((16-s.width)//2,(31-s.height)//2));sec.save(p/f'Second{i}.png')
canvas.save(fp/'solar-glyph-preview.png')
# Static Roboto font atlas, retains v2.1's stable resource path and only necessary glyphs.
f=root/'Watchface/resources/fonts';font=ImageFont.truetype(str(fp/'roboto-ui.ttf'),26);ascent,descent=font.getmetrics();lineH=ascent+descent;chars=' 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz%°:-';im=Image.new('RGB',(256,256),'black');d=ImageDraw.Draw(im);x=2;y=2;lines=[]
for ch in chars:
 bl,bt,br,bb=font.getbbox(ch,anchor='ls');adv=round(font.getlength(ch));gw=max(1,br-bl);gh=max(1,bb-bt)
 if x+gw+2>=256:x=2;y+=lineH+2
 if ch!=' ':d.text((x-bl,y-bt),ch,font=font,fill='white',anchor='ls')
 lines.append(f'char id={ord(ch)} x={x} y={y} width={gw} height={gh} xoffset={bl} yoffset={ascent+bt} xadvance={adv} page=0 chnl=15');x+=gw+2
assert y+lineH<256
im.save(f/'meta.png');(f/'meta.fnt').write_text(f'info face="Roboto" size=26 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\ncommon lineHeight={lineH} base={ascent} scaleW=256 scaleH=256 pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0\npage id=0 file="meta.png"\nchars count={len(lines)}\n'+'\n'.join(lines)+'\n')
# Redraw stock-inspired glyph icons: clear weather, compact cloud, bell and sun events.
S=4;color=(179,184,190,255)
for name in ['WeatherSun','WeatherCloud','WeatherRain','WeatherSnow','Bell','Sunrise','Sunset']:
 im=Image.new('RGBA',(26*S,26*S));d=ImageDraw.Draw(im)
 def fill(box):d.ellipse(tuple(round(i*S) for i in box),fill=color)
 def line(points,w=1.8):
  pts=[(round(x*S),round(y*S)) for x,y in points];d.line(pts,fill=color,width=round(w*S),joint='curve')
  for x,y in [pts[0],pts[-1]]: d.ellipse((x-w*S/2,y-w*S/2,x+w*S/2,y+w*S/2),fill=color)
 def arc(box,a,b,w=1.8):d.arc(tuple(round(i*S) for i in box),a,b,fill=color,width=round(w*S))
 def rect(box):d.rectangle(tuple(round(i*S) for i in box),fill=color)
 if name=='WeatherSun':
  fill((8,8,18,18))
  for a in range(0,360,45):
   t=math.radians(a);line([(13+8*math.cos(t),13+8*math.sin(t)),(13+11*math.cos(t),13+11*math.sin(t))],1.6)
 elif name.startswith('Weather'):
  y=1 if name!='WeatherCloud' else 5
  fill((2,y+7,13,y+17));fill((7,y+1,19,y+15));fill((14,y+7,24,y+17));rect((7,y+11,19,y+17))
  if name=='WeatherRain':
   for x in (8,13,18):line([(x,y+19),(x-2,y+23)],1.5)
  elif name=='WeatherSnow':
   for x in (9,17):line([(x-2,y+21),(x+2,y+21)],1.4);line([(x,y+19),(x,y+23)],1.4)
 elif name=='Bell':
  # Clear open lower stroke and clapper, slender outline.
  arc((6,4,20,18),180,360);line([(6,11),(6,16),(4,19),(22,19),(20,16),(20,11)]);fill((11.3,21,14.7,24.4));line([(13,2),(13,4)],1.5)
 else:
  line([(3,20),(23,20)],1.6);d.pieslice(tuple(round(i*S) for i in (7,13,19,25)),180,360,fill=color)
  line([(13,4),(13,10)],1.5)
  if name=='Sunrise': line([(10,7),(13,4),(16,7)],1.5)
  else: line([(10,7),(13,10),(16,7)],1.5)
 im.resize((26,26),Image.Resampling.LANCZOS).save(p/(name+'.png'))
