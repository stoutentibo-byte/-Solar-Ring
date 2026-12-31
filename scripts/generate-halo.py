#!/usr/bin/env python3
"""Low-palette centered halo with a fine, non-periodic dithered transition."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
p=argparse.ArgumentParser()
p.add_argument('--output', type=Path, required=True)
a=p.parse_args()
W,H=192,176
y,x=np.mgrid[0:H,0:W]
r2=((x-(W-1)/2)/(W/2-1))**2+((y-(H-1)/2)/(H/2-1))**2
broad=np.maximum(0,(np.exp(-3.2*r2)-np.exp(-3.2))/(1-np.exp(-3.2)))
# Keep the original spatial falloff; reduce only central peak intensity.
core=np.exp(-22*r2)*np.clip(1-r2**3,0,1)
luma=np.clip(45*broad+53*core,0,98)
# Correlated neutral palette, near 4 grey-value steps; all colours are
# representable on the RGB565 display. No distinct coloured speckle pattern.
palette=[]
for v in np.arange(0,109,4):
 q=round(v*31/255)*255/31
 g=round(v*63/255)*255/63
 rgb=np.round([q,g,q]).astype(np.uint8)
 if not palette or not np.array_equal(rgb,palette[-1]):palette.append(rgb)
palette=np.array(palette)
values=palette@np.array([.2126,.7152,.0722])
order=np.argsort(values);values=values[order];palette=palette[order]
hi=np.clip(np.searchsorted(values,luma,side='right'),1,len(values)-1)
lo=hi-1
fraction=np.clip((luma-values[lo])/np.maximum(values[hi]-values[lo],.01),0,1)
# A deterministic high-pass noise rank pattern avoids radial lines and the
# repeated checkerboard texture of conventional ordered dithering.
rng=np.random.default_rng(42)
noise=rng.standard_normal((H,W));noise-=gaussian_filter(noise,.9,mode='wrap')
ranks=np.empty(noise.size,float);ranks[np.argsort(noise.ravel())]=(np.arange(noise.size)+.5)/noise.size
threshold=ranks.reshape(H,W)
idx=np.where(threshold<fraction,hi,lo)
idx=np.where(r2>=1,0,idx)
out=palette[idx]
Image.fromarray(out,'RGB').save(a.output)
