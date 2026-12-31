#!/usr/bin/env python3
"""Retain native-sized glyph geometry, narrow edge coverage and suppress stray fringe pixels."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
P=Path(__file__).resolve().parents[1]/'Watchface/resources/drawables'
for kind in ('Hour','Minute','Second'):
 for i in range(10):
  p=P/f'{kind}{i}.png';arr=np.array(Image.open(p).convert('RGBA'));a=arr[:,:,3].astype(float)/255.
  # Gently steepen the anti-alias coverage curve without thresholding edges.
  # Tiny sub-4% ringing fragments cannot be seen as a faint blurred halo.
  a=np.clip((a-.035)/.93,0,1)
  arr[:,:,3]=np.uint8(np.round(a*255))
  # Remove bright color fringe from fully transparent pixels.  Visible
  # pre-dithered RGB565 colors (including the metallic edge) are retained.
  arr[a==0,:3]=0
  Image.fromarray(arr,'RGBA').save(p)
