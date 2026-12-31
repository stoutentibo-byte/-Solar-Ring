#!/usr/bin/env python3
"""Generate the low-memory 48x48 cool-white radial halo for Solar Ring."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
p=argparse.ArgumentParser()
p.add_argument('--output', type=Path, required=True)
a=p.parse_args()
N=48
y,x=np.mgrid[0:N,0:N]
r=np.sqrt(((x-(N-1)/2)/(N/2-1))**2+((y-(N-1)/2)/(N/2-1))**2)
f=np.maximum(0,(np.exp(-3.2*r*r)-np.exp(-3.2))/(1-np.exp(-3.2)))
# Keep the broad halo centered while placing the brighter highlight about
# 36 px right, under the first filled minute digit, instead of in the gap.
hot_r2=(((x-(N-1)/2)/(N/2-1)-0.19)/1.20)**2+(((y-(N-1)/2)/(N/2-1))/0.78)**2
hot=np.maximum(0,np.exp(-22*hot_r2))*np.clip(1-r**6,0,1)
rgb=np.round(f[:,:,None]*np.array([43,44,47])[None,None,:]+hot[:,:,None]*np.array([61,61,61])[None,None,:]).astype('uint8')
Image.fromarray(rgb,'RGB').save(a.output)
