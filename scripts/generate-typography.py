from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import distance_transform_edt
import numpy as np,math
import argparse
parser = argparse.ArgumentParser(description="Regenerate Solar Ring v2.3 static display assets")
parser.add_argument("--font-dir", type=Path, required=True, help="Folder with roboto.ttf and barlow-condensed-bold-italic.ttf")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
p = root / "Watchface/resources/drawables"; fp = args.font_dir.resolve()
for filename, output, axes in [("roboto.ttf", "roboto-ui.ttf", {"wdth":100,"wght":450}),("roboto.ttf", "roboto-seconds.ttf", {"wdth":75,"wght":400})]:
    v = TTFont(fp / filename); instantiateVariableFont(v, axes, inplace=True).save(fp / output)
scale=4;w,h=66,145
font=ImageFont.truetype(str(fp/'barlow-condensed-bold-italic.ttf'),680);secfont=ImageFont.truetype(str(fp/'roboto-seconds.ttf'),31)
masks=[]
for i in range(10):
 box=font.getbbox(str(i),anchor='ls');m=Image.new('L',(box[2]-box[0]+4,box[3]-box[1]+4));ImageDraw.Draw(m).text((2-box[0],2-box[1]),str(i),font=font,fill=255,anchor='ls');masks.append(m.crop(m.getbbox()))
maxw=max(m.width for m in masks);maxh=max(m.height for m in masks)
for i,m in enumerate(masks):
 # Stock face's athletic 0 and 1 are especially distinctive. Make the zero a rounded capsule
 # and the one a broad, footless flag with curved corners. Other digits use Barlow Condensed.
 if i in (0,1):
  a=Image.new('L',((w+20)*scale,h*scale));d=ImageDraw.Draw(a);off=10
  if i==0:
   d.rounded_rectangle(tuple(round(v*scale) for v in (off+7,3,off+59,142)),radius=25*scale,fill=255)
   d.rounded_rectangle(tuple(round(v*scale) for v in (off+25,23,off+41,122)),radius=8*scale,fill=0)
  else:
   d.polygon([(round((x+off)*scale),round(y*scale)) for x,y in [(9,15),(35,3),(50,3),(50,142),(28,142),(28,32),(9,40)]],fill=255)
  a=a.transform(a.size,Image.Transform.AFFINE,(1,0.10,-0.10*a.height/2,0,1,0),Image.Resampling.BICUBIC);a=a.crop(a.getbbox());a.thumbnail((63*scale,139*scale),Image.Resampling.LANCZOS)
 else:
  a=m.resize((round(m.width/maxw*63*scale),round(m.height/maxh*138*scale)),Image.Resampling.LANCZOS)
 m=Image.new('L',(w*scale,h*scale));m.paste(a,((w*scale-a.width)//2,(h*scale-a.height)//2));ar=np.pad(np.asarray(m)>127,24,constant_values=False)
 r=3.0*scale;er=distance_transform_edt(ar)>r;op=distance_transform_edt(~er)<=r;di=distance_transform_edt(~op)<=2*scale;ar=distance_transform_edt(di)>2*scale;dist=distance_transform_edt(ar)[24:-24,24:-24];ar=ar[24:-24,24:-24]
 out=np.zeros((h,w,4),dtype=np.uint8)
 for typ,mask in [('Hour',ar&(dist<2.8*scale)),('Minute',ar)]:
  au=Image.fromarray(np.uint8(mask)*255).resize((w,h),Image.Resampling.LANCZOS);color=np.linspace(239,178,h).reshape(h,1)*np.ones((h,w));out[:,:,:3]=color[:,:,None];out[:,:,3]=np.asarray(au);Image.fromarray(out,'RGBA').save(p/f'{typ}{i}.png')
 # Slim, readable stock-style seconds.
 box=secfont.getbbox(str(i),anchor='ls');s=Image.new('L',(box[2]-box[0]+4,box[3]-box[1]+4));ImageDraw.Draw(s).text((2-box[0],2-box[1]),str(i),font=secfont,fill=255,anchor='ls');s=s.crop(s.getbbox());s.thumbnail((15,28),Image.Resampling.LANCZOS);sec=Image.new('RGBA',(18,33));rgba=Image.new('RGBA',s.size,(220,220,220,255));rgba.putalpha(s);sec.paste(rgba,((18-s.width)//2,(33-s.height)//2));sec.save(p/f'Second{i}.png')
# Static Roboto font atlas, retains v2.1's stable resource path and only necessary glyphs.
f=root/'Watchface/resources/fonts';font=ImageFont.truetype(str(fp/'roboto-ui.ttf'),26);ascent,descent=font.getmetrics();lineH=ascent+descent;chars=' 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz%°:-';im=Image.new('RGB',(256,256),'black');d=ImageDraw.Draw(im);x=2;y=2;lines=[]
for ch in chars:
 bl,bt,br,bb=font.getbbox(ch,anchor='ls');adv=round(font.getlength(ch));gw=max(1,br-bl);gh=max(1,bb-bt)
 if x+gw+2>=256:x=2;y+=lineH+2
 if ch!=' ':d.text((x-bl,y-bt),ch,font=font,fill='white',anchor='ls')
 lines.append(f'char id={ord(ch)} x={x} y={y} width={gw} height={gh} xoffset={bl} yoffset={ascent+bt} xadvance={adv} page=0 chnl=15');x+=gw+2
assert y+lineH<256
im.save(f/'meta.png');(f/'meta.fnt').write_text(f'info face="Roboto" size=26 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\ncommon lineHeight={lineH} base={ascent} scaleW=256 scaleH=256 pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0\npage id=0 file="meta.png"\nchars count={len(lines)}\n'+'\n'.join(lines)+'\n')

# Small static Roboto for battery and solar-event labels, keeping the proven bitmap approach.
f=root/'Watchface/resources/fonts';font=ImageFont.truetype(str(fp/'roboto-ui.ttf'),22);ascent,descent=font.getmetrics();lineH=ascent+descent;chars=' 0123456789%:';im=Image.new('RGB',(128,64),'black');d=ImageDraw.Draw(im);x=2;y=2;lines=[]
for ch in chars:
 bl,bt,br,bb=font.getbbox(ch,anchor='ls');adv=round(font.getlength(ch));gw=max(1,br-bl);gh=max(1,bb-bt)
 if x+gw+2>=128:x=2;y+=lineH+2
 if ch!=' ':d.text((x-bl,y-bt),ch,font=font,fill='white',anchor='ls')
 lines.append(f'char id={ord(ch)} x={x} y={y} width={gw} height={gh} xoffset={bl} yoffset={ascent+bt} xadvance={adv} page=0 chnl=15');x+=gw+2
assert y+lineH<=64
im.save(f/'meta_small.png');(f/'meta_small.fnt').write_text(f'info face="Roboto" size=22 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\ncommon lineHeight={lineH} base={ascent} scaleW=128 scaleH=64 pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0\npage id=0 file="meta_small.png"\nchars count={len(lines)}\n'+'\n'.join(lines)+'\n');(f/'fonts.xml').write_text('<fonts><font id="Meta" filename="meta.fnt" antialias="true" /><font id="MetaSmall" filename="meta_small.fnt" antialias="true" /></fonts>\n')
# Match the photo's filled round cloud with flat base and 4 diagonal droplets for wet weather.
S=4;color=(179,184,190,255)
for name in ['WeatherCloud','WeatherRain','WeatherSnow','Sunrise','Sunset']:
 im=Image.new('RGBA',(26*S,26*S));d=ImageDraw.Draw(im)
 def fill(box):d.ellipse(tuple(round(i*S) for i in box),fill=color)
 def line(points,w=1.8):
  pts=[(round(x*S),round(y*S)) for x,y in points];d.line(pts,fill=color,width=round(w*S),joint='curve')
  for x,y in [pts[0],pts[-1]]: d.ellipse((x-w*S/2,y-w*S/2,x+w*S/2,y+w*S/2),fill=color)
 def rect(box):d.rectangle(tuple(round(i*S) for i in box),fill=color)
 if name.startswith('Weather'):
  y=1 if name!='WeatherCloud' else 5
  fill((1,y+7,13,y+16));fill((6,y+2,18,y+15));fill((13,y+6,25,y+16));rect((6,y+11,20,y+16))
  if name=='WeatherRain':
   for x in (7,12,17,22):line([(x,y+18),(x-2,y+22)],1.6)
  elif name=='WeatherSnow':
   for x in (9,17):line([(x-2,y+21),(x+2,y+21)],1.4);line([(x,y+19),(x,y+23)],1.4)
 else:
  # Compact sun at the horizon, matching the reference's little radiating sunrise graphic.
  line([(3,20),(23,20)],1.6);d.pieslice(tuple(round(i*S) for i in (7.5,13,18.5,24)),180,360,fill=color)
  for a in (200,235,270,305,340):
   r=math.radians(a);line([(13+8*math.cos(r),18.5+8*math.sin(r)),(13+11*math.cos(r),18.5+11*math.sin(r))],1.6)
  if name=='Sunset':
   # Keep a distinguishable downward marker below the horizon.
   line([(11,22),(13,24),(15,22)],1.4)
 im.resize((26,26),Image.Resampling.LANCZOS).save(p/(name+'.png'))

# Redraw stock-inspired glyph icons: clear weather, compact cloud, bell and sun events.
S=4;color=(179,184,190,255)
for name in ['WeatherSun','Bell']:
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

# Apply the final v2.4 cool silver-to-graphite gradient to every digit's lit bounds.
for typ in ['Hour','Minute','Second']:
    for i in range(10):
        path=p/f'{typ}{i}.png'; a=np.array(Image.open(path).convert('RGBA'));h,w,_=a.shape;mask=a[:,:,3]
        ys=np.flatnonzero(np.any(mask>127,axis=1));lo,hi=ys[0],ys[-1];t=np.clip((np.arange(h)-lo)/(hi-lo),0,1)
        top=np.array([244,246,249]);bottom=np.array([118,128,142]) if typ=='Minute' else (np.array([139,149,162]) if typ=='Hour' else np.array([162,170,182]));mid=np.array([196,204,215]);cf=np.empty((h,3))
        for y,v in enumerate(t):
            cf[y]=top+(mid-top)*(v/.48) if v<=.48 else mid+(bottom-mid)*((v-.48)/.52)
        a[:,:,:3]=np.round(cf[:,None,:]).astype('uint8');a[:,:,3]=mask;Image.fromarray(a,'RGBA').save(path)
# Vignette is small and drawn only during active mode; leave the AOD all black.
w,h=360,244;y,x=np.mgrid[0:h,0:w];xn=(x-(w-1)/2)/(w/2);yn=(y-(h-1)/2)/(h/2);r=np.sqrt(xn*xn+yn*yn);strength=np.square(np.clip(1-r,0,1))**0.72
peak=np.array([17,22,29]);a=np.round(strength[:,:,None]*peak[None,None,:]).astype('uint8');Image.fromarray(a,'RGB').save(p/'Backdrop.png')
