#!/usr/bin/env python3
"""Add a subtle native-resolution silver sheen to the existing seconds masks."""
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt,gaussian_filter
P=Path(__file__).resolve().parents[1]/'Watchface/resources/drawables'
S=8
for i in range(10):
 p=P/f'Second{i}.png';src=Image.open(p).convert('RGBA');w,h=src.size
 a=src.getchannel('A');mask=np.asarray(a.resize((w*S,h*S),Image.Resampling.BICUBIC))>127
 d=distance_transform_edt(mask)/S;gy,gx=np.gradient(gaussian_filter(d,1.3));norm=np.maximum(np.sqrt(gx*gx+gy*gy),1e-5)
 light=np.clip((1+(gx*.45+gy*.89)/norm)/2,0,1)
 yy=np.arange(h*S)[:,None]/(h*S-1);xx=np.arange(w*S)[None,:]/(w*S-1)
 t=np.clip(.92-yy*.40+np.exp(-((yy-.26+.12*(xx-.5))/.16)**2)*.18,0,1)
 base=np.array([139.,154.,179.])+(np.array([247.,250.,255.])-np.array([139.,154.,179.]))*t[...,None]
 edge=np.array([158.,173.,194.])+(np.array([255.,255.,255.])-np.array([158.,173.,194.]))*light[...,None]
 weight=np.clip(1-d/.85,0,1)*.52
 rgb=base*(1-weight[...,None])+edge*weight[...,None]
 img=Image.fromarray(np.uint8(np.clip(rgb,0,255)),'RGB').resize((w,h),Image.Resampling.LANCZOS).convert('RGBA');img.putalpha(a);img.save(p)
