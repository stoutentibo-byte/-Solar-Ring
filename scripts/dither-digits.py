#!/usr/bin/env python3
"""Dither RGB565 digit shading without changing outline geometry or alpha."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
p=argparse.ArgumentParser()
p.add_argument('--output-dir',type=Path,required=True)
a=p.parse_args()
levels=np.array([31.,63.,31.])
for kind in ['Hour','Minute']:
 for digit in range(10):
  path=a.output_dir/f'{kind}{digit}.png'
  im=Image.open(path).convert('RGBA');arr=np.array(im)
  h,w,_=arr.shape;rng=np.random.default_rng(42+digit)
  noise=rng.standard_normal((h,w));noise-=gaussian_filter(noise,.9,mode='wrap')
  ranks=np.empty(noise.size,float);ranks[np.argsort(noise.ravel())]=(np.arange(noise.size)+.5)/noise.size
  thresh=ranks.reshape(h,w,1)
  scaled=arr[:,:,:3].astype(float)*levels[None,None,:]/255
  quant=np.floor(scaled)+(thresh<scaled-np.floor(scaled))
  arr[:,:,:3]=np.round(quant*255/levels[None,None,:]).astype('uint8')
  Image.fromarray(arr,'RGBA').save(path)
