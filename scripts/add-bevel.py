#!/usr/bin/env python3
"""Bake metallic highlights and recessed inner shadows into the existing glyph silhouettes."""
from pathlib import Path
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
import numpy as np
P=Path(__file__).resolve().parents[1]/'Watchface/resources/drawables';S=8

def smooth(a,b,d):
 t=np.clip((d-a)/(b-a),0,1);return t*t*(3-2*t)
def mix(a,b,t):return a*(1-t[...,None])+b*t[...,None]
for i in range(10):
 minute=Image.open(P/f'Minute{i}.png').convert('RGBA');hour=Image.open(P/f'Hour{i}.png').convert('RGBA')
 w,h=minute.size;large=minute.getchannel('A').resize((w*S,h*S),Image.Resampling.BICUBIC)
 mask=np.asarray(large)>127;pad=16;pd=np.pad(mask,pad,constant_values=False)
 signed=(distance_transform_edt(pd)-distance_transform_edt(~pd))[pad:-pad,pad:-pad]/S
 # Normal of the rounded edge, softened at the corner joins.
 gy,gx=np.gradient(gaussian_filter(signed,1.2));norm=np.maximum(np.sqrt(gx*gx+gy*gy),1e-5)
 light=np.clip((1+(gx*.42+gy*.91)/norm)/2,0,1)
 yy=np.arange(h*S)[:,None]/(h*S-1);xx=np.arange(w*S)[None,:]/(w*S-1)
 # Pale neutral silver face: broad soft reflection and subtle deep lower shading.
 reflection=np.exp(-((yy-.24+.11*(xx-.5))/.19)**2)
 face=mix(np.array([182.,190.,205.]),np.array([236.,239.,246.]),np.clip(1-yy*.65+reflection*.14,0,1)+np.zeros_like(signed))
 # Rounded polished chrome rim: bright lip, fine dark engraved line,
 # reflective inner bevel, and a soft, directional inset shadow.
 rim=mix(np.array([182.,192.,209.]),np.array([255.,255.,255.]),np.clip(.24+.76*light+.20*reflection,0,1))
 groove=mix(np.array([12.,16.,24.]),np.array([48.,56.,73.]),light)
 shoulder=mix(np.array([130.,143.,163.]),np.array([250.,252.,255.]),1-light)
 shadow=mix(np.array([56.,68.,91.]),np.array([180.,191.,210.]),1-light)
 rgb=mix(rim,groove,smooth(.72,1.12,signed))
 rgb=mix(rgb,shoulder,smooth(2.45,3.05,signed))
 rgb=mix(rgb,shadow,smooth(3.1,3.8,signed))
 rgb=mix(rgb,face,smooth(3.95,5.85,signed))
 # Hollow hours: same silhouette, bright polished outer trace and recessed inner edge.
 contour=mix(np.array([161.,174.,195.]),np.array([255.,255.,255.]),np.clip(.52+.48*light+.16*reflection,0,1))
 hour_groove=mix(np.array([53.,61.,76.]),np.array([145.,155.,173.]),light)
 contour=mix(contour,hour_groove,smooth(1.3,2.55,signed)*.32)
 for typ,src,colors in [('Hour',hour,contour),('Minute',minute,rgb)]:
  image=Image.fromarray(np.uint8(np.clip(colors,0,255)),'RGB').resize((w,h),Image.Resampling.LANCZOS).convert('RGBA')
  image.putalpha(src.getchannel('A'));image.save(P/f'{typ}{i}.png')
