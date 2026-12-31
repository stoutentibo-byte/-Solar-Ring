#!/usr/bin/env python3
"""Native-pixel low-palette halo; no GPU texture enlargement or coarse bands."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
p=argparse.ArgumentParser()
p.add_argument('--output', type=Path, required=True)
a=p.parse_args()
W,H=388,358
y,x=np.mgrid[0:H,0:W]
nx=(x-(W-1)/2)/(W/2-1);ny=(y-(H-1)/2)/(H/2-1)
r2=nx**2+ny**2
broad=np.maximum(0,(np.exp(-3.2*r2)-np.exp(-3.2))/(1-np.exp(-3.2)))
# Same centered extent, but a shallow reduction at the narrow centre gap
# lets the highlight lie behind the neighbouring digit strokes.
core=np.exp(-22*r2)*np.clip(1-r2**3,0,1)
core*=.64+.36*(1-np.exp(-(nx/.095)**2))
luma=np.clip(42*broad+49*core,0,91)
# 13 neutral RGB565 palette tones, plus no transparency. 4 bits per pixel
# when retained as a packed palette (actual device graphics pool may vary).
palette=[]
for level in range(13):
 q=round(level*255/31);g=round(round(q*63/255)*255/63)
 palette.append([q,g,q])
palette=np.asarray(palette,np.uint8)
values=palette@np.array([.2126,.7152,.0722])
hi=np.clip(np.searchsorted(values,luma,side='right'),1,len(values)-1);lo=hi-1
frac=np.clip((luma-values[lo])/np.maximum(values[hi]-values[lo],.01),0,1)
rng=np.random.default_rng(42)
noise=rng.standard_normal((H,W));noise-=gaussian_filter(noise,.9,mode='wrap')
ranks=np.empty(noise.size,float);ranks[np.argsort(noise.ravel())]=(np.arange(noise.size)+.5)/noise.size
idx=np.where(ranks.reshape(H,W)<frac,hi,lo);idx=np.where(r2>=1,0,idx).astype(np.uint8)
im=Image.fromarray(idx,'P')
im.putpalette(palette.flatten().tolist()+[0]*(768-palette.size))
im.save(a.output,bits=4)
