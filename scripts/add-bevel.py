#!/usr/bin/env python3
"""Apply a compact metallic rim to the existing watchface number masks. No new runtime resources."""
from pathlib import Path
from PIL import Image
from scipy.ndimage import distance_transform_edt
import numpy as np
P=Path(__file__).resolve().parents[1]/'Watchface/resources/drawables';S=4

def smooth(a,b,d):
 t=np.clip((d-a)/(b-a),0,1);return t*t*(3-2*t)
def mix(a,b,t):return a*(1-t[...,None])+b*t[...,None]
for i in range(10):
 minute=Image.open(P/f'Minute{i}.png').convert('RGBA');hour=Image.open(P/f'Hour{i}.png').convert('RGBA');w,h=minute.size;large=minute.getchannel('A').resize((w*S,h*S),Image.Resampling.BICUBIC);mask=np.asarray(large)>127;pad=12;pd=np.pad(mask,pad,constant_values=False);signed=(distance_transform_edt(pd)-distance_transform_edt(~pd))[pad:-pad,pad:-pad]/S
 # Metallic illumination from upper left; no movement or dynamic shaders.
 gy,gx=np.gradient(signed);norm=np.maximum(np.sqrt(gx*gx+gy*gy),1e-5);dot=(gx*.48+gy*.87)/norm;illum=np.clip((dot+1)/2,0,1);yy=np.arange(h*S)[:,None]/(h*S-1);spec=np.exp(-np.square((yy-.19)/.085));shade=np.clip(.73*illum+.27*spec,0,1)
 top=np.array([243.,246.,250.]);mid=np.array([199.,208.,220.]);bottom=np.array([118.,128.,142.]);base=np.where((yy<.48)[...,None],top+(mid-top)*np.clip(yy/.48,0,1)[...,None],mid+(bottom-mid)*np.clip((yy-.48)/.52,0,1)[...,None]);base=np.broadcast_to(base,(h*S,w*S,3)).copy()
 rimdark=np.array([145.,156.,171.]);rimlight=np.array([250.,253.,255.]);rim=mix(rimdark,rimlight,shade);rim=mix(rim,np.array([207.,215.,225.]),np.clip(yy*.22,0,1)+np.zeros_like(signed))
 # A delicate dark keyline on the filled minutes, set just inside the bright outer rim.
 inner=np.array([78.,88.,101.])+38*illum[...,None]
 t1=smooth(.95,1.65,signed);t2=smooth(2.35,3.55,signed)
 fill=mix(mix(rim,inner,t1),base,t2)
 # Hours use a single fine contour, with a bright outer edge and a darker polished inner bevel.
 contourdark=np.array([132.,143.,159.]);contourlight=np.array([244.,247.,252.]);contour=mix(contourdark,contourlight,np.clip(.42+.40*illum+.18*spec-yy*.33,0,1));contour=mix(contour,rim,1-smooth(.6,1.35,signed));innerglint=(smooth(1.7,2.25,signed)*(1-smooth(2.55,3.1,signed)));contour=mix(contour,np.array([183.,195.,209.]),innerglint*.48)
 for typ,src,rgb in [('Hour',hour,contour),('Minute',minute,fill)]:
  rgb=np.clip(rgb,0,255).astype('uint8');im=Image.fromarray(rgb,'RGB').resize((w,h),Image.Resampling.LANCZOS).convert('RGBA');im.putalpha(src.getchannel('A'));im.save(P/f'{typ}{i}.png')
