#!/usr/bin/env python3
"""Recreate Solar Ring's metallic appearance from the photo-observed relative
light/contrast, using only our custom shapes, not traced/embedded photographs."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
parser=argparse.ArgumentParser()
parser.add_argument("--drawables",type=Path,required=True)
parser.add_argument("--seconds-source",type=Path,default=Path(__file__).resolve().parent/"source-art/seconds")
a=parser.parse_args()
S=8
def smooth(a,b,d):
 t=np.clip((d-a)/(b-a),0,1);return t*t*(3-2*t)
def mix(a,b,t):return a*(1-t[...,None])+b*t[...,None]
def dither(rgb,i):
 h,w,_=rgb.shape
 levels=np.array([31.,63.,31.])
 rng=np.random.default_rng(42+i)
 noise=rng.standard_normal((h,w));noise-=gaussian_filter(noise,.9,mode='wrap')
 ranks=np.empty(noise.size,float);ranks[np.argsort(noise.ravel())]=(np.arange(noise.size)+.5)/noise.size
 thresh=ranks.reshape(h,w,1)
 scaled=np.clip(rgb,0,255)*levels[None,None,:]/255
 quant=np.floor(scaled)+(thresh<scaled-np.floor(scaled))
 return np.round(quant*255/levels[None,None,:]).astype('uint8')
for i in range(10):
 mp=a.drawables/f'Minute{i}.png';hp=a.drawables/f'Hour{i}.png'
 minute=Image.open(mp).convert('RGBA');hour=Image.open(hp).convert('RGBA')
 original_m=np.array(minute);original_h=np.array(hour);w,h=minute.size
 m=np.asarray(minute.getchannel('A').resize((w*S,h*S),Image.Resampling.BICUBIC))>127
 pad=16;pd=np.pad(m,pad,constant_values=False)
 signed=(distance_transform_edt(pd)-distance_transform_edt(~pd))[pad:-pad,pad:-pad]/S
 gy,gx=np.gradient(gaussian_filter(signed,1.3));norm=np.maximum(np.hypot(gx,gy),1e-5)
 light=np.clip((1+(gx*.35+gy*.94)/norm)/2,0,1)
 yy=np.arange(h*S)[:,None]/(h*S-1);xx=np.arange(w*S)[None,:]/(w*S-1)
 # From the four source photos, after normalizing to each photo's white rim,
 # the core at the top is close to white and progressively, subtly cooler
 # and darker toward the bottom.
 t=np.clip(np.power(yy,1.45)+np.zeros_like(signed),0,1)
 fill=mix(np.array([250.,249.,250.]),np.array([226.,231.,241.]),t)
 reflection=np.exp(-((yy-.21+.09*(xx-.5))/.30)**2)
 rim=mix(np.array([216.,222.,235.]),np.array([255.,255.,255.]),np.clip(.36+.48*light+.10*reflection,0,1))
 upper=np.clip(gy/norm,0,1)
 strength=.15+.75*np.power(upper,.78)+.035*np.abs(gx/norm)
 shadow=mix(fill,np.array([25.,27.,33.]),np.clip(strength,0,.92))
 rgb=mix(rim,shadow,smooth(1.48,2.38,signed))
 fade=np.clip((signed-2.52)/(1.0+2.55*upper),0,1)
 fade=fade*fade*(3-2*fade)
 rgb=mix(rgb,fill,fade)
 # The hollow hours have a brighter simpler rim, with a small reflected
 # gradient inside the existing outline instead of an added dark outline.
 hour_t=np.clip(.65*t+.22*(1-light),0,1)
 contour=mix(np.array([255.,254.,254.]),np.array([219.,229.,242.]),hour_t)
 subtle=mix(np.array([201.,211.,230.]),np.array([247.,250.,254.]),light)
 contour=mix(contour,subtle,smooth(1.5,2.85,signed)*.18)
 for p,arr,colors in [(mp,original_m,rgb),(hp,original_h,contour)]:
  native=np.asarray(Image.fromarray(np.uint8(np.clip(colors,0,255)),'RGB').resize((w,h),Image.Resampling.LANCZOS))
  result=dither(native,i);result[arr[:,:,3]==0,:]=0
  out=np.dstack((result,arr[:,:,3]));assert np.array_equal(out[:,:,3],arr[:,:,3]);Image.fromarray(out,'RGBA').save(p,optimize=True)
 # Seconds retain the original mask and metallic sheen. Match the broader
 # white balance/vertical gradient without adding a heavy bevel at this scale.
 sp=a.drawables/f'Second{i}.png';sec=np.array(Image.open(a.seconds_source/f'Second{i}.png').convert('RGBA'));sh,sw,_=sec.shape
 st=np.arange(sh,dtype=float)[:,None]/max(1,sh-1)+np.zeros((sh,sw))
 tone=mix(np.array([250.,249.,251.]),np.array([226.,232.,241.]),st)
 rgbsec=sec[:,:,:3].astype(float)*.67+tone*.33
 res=dither(rgbsec,i);res[sec[:,:,3]==0,:]=0
 Image.fromarray(np.dstack((res,sec[:,:,3])),'RGBA').save(sp,optimize=True)
