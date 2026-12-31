#!/usr/bin/env python3
"""Photo-inspired clean silver rim and directional recessed shadow on minute numerals only."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
parser=argparse.ArgumentParser()
parser.add_argument("--drawables",type=Path,required=True)
a=parser.parse_args()
S=8
def smooth(a,b,d):
 t=np.clip((d-a)/(b-a),0,1);return t*t*(3-2*t)
def mix(a,b,t):return a*(1-t[...,None])+b*t[...,None]
for i in range(10):
 p=a.drawables/f'Minute{i}.png'
 src=Image.open(p).convert('RGBA')
 arr=np.array(src);w,h=src.size
 # Keep the existing vector-derived, anti-aliased alpha unchanged.
 alpha=src.getchannel('A')
 m=np.asarray(alpha.resize((w*S,h*S),Image.Resampling.BICUBIC))>127
 pad=16;pd=np.pad(m,pad,constant_values=False)
 signed=(distance_transform_edt(pd)-distance_transform_edt(~pd))[pad:-pad,pad:-pad]/S
 gy,gx=np.gradient(gaussian_filter(signed,1.3));norm=np.maximum(np.hypot(gx,gy),1e-5)
 light=np.clip((1+(gx*.35+gy*.94)/norm)/2,0,1)
 yy=np.arange(h*S)[:,None]/(h*S-1);xx=np.arange(w*S)[None,:]/(w*S-1)
 # The 03:24 stock reference shows a nearly neutral, sharply recessed
 # upper shadow with a much lighter lateral/lower edge. The bright outer lip
 # stays continuous. The fill is not outlined with a uniform dark stroke.
 reflection=np.exp(-((yy-.21+.09*(xx-.5))/.30)**2)
 rim=mix(np.array([218.,223.,234.]),np.array([255.,255.,255.]),np.clip(.36+.48*light+.10*reflection,0,1))
 fill=mix(np.array([182.,194.,217.]),np.array([235.,239.,249.]),np.clip(1-yy*.65+reflection*.09,0,1)+np.zeros_like(signed))
 upper=np.clip(gy/norm,0,1)
 # Soft lateral/under-edge; dark cap shadows originate at the upper surface.
 strength=.15+.75*np.power(upper,.78)+.035*np.abs(gx/norm)
 shadow=mix(fill,np.array([25.,27.,33.]),np.clip(strength,0,.92))
 rgb=mix(rim,shadow,smooth(1.48,2.38,signed))
 fade=np.clip((signed-2.52)/(1.0+2.55*upper),0,1)
 fade=fade*fade*(3-2*fade)
 rgb=mix(rgb,fill,fade)
 # Keep the existing minute face beyond its refined border.
 original=np.asarray(src.convert('RGB').resize((w*S,h*S),Image.Resampling.BICUBIC),dtype=float)
 rgb=mix(rgb,original,smooth(6.1,7.0,signed))
 result=np.asarray(Image.fromarray(np.uint8(np.clip(rgb,0,255)),'RGB').resize((w,h),Image.Resampling.LANCZOS)).copy()
 native=np.asarray(Image.fromarray(np.float32(signed),'F').resize((w,h),Image.Resampling.BILINEAR))
 # Preserve RGB565 dithering of the original interior; dither only resurfaced rim.
 levels=np.array([31.,63.,31.])
 rng=np.random.default_rng(42+i);noise=rng.standard_normal((h,w));noise-=gaussian_filter(noise,.9,mode='wrap')
 ranks=np.empty(noise.size,float);ranks[np.argsort(noise.ravel())]=(np.arange(noise.size)+.5)/noise.size
 thresh=ranks.reshape(h,w,1)
 scaled=result.astype(float)*levels[None,None,:]/255
 quant=np.floor(scaled)+(thresh<scaled-np.floor(scaled))
 result=np.round(quant*255/levels[None,None,:]).astype('uint8')
 result[native>=7.0,:]=arr[native>=7.0,:3]
 result[arr[:,:,3]==0,:]=0
 out=np.dstack((result,arr[:,:,3]))
 assert np.array_equal(out[:,:,3],arr[:,:,3])
 Image.fromarray(out,'RGBA').save(p,optimize=True)
