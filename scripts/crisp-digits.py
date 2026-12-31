#!/usr/bin/env python3
"""Retain native-sized glyph geometry, narrow edge coverage and suppress stray fringe pixels."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
parser=argparse.ArgumentParser()
parser.add_argument('--digits',default='0123456789')
parser.add_argument('--kinds',default='Hour,Minute,Second')
args=parser.parse_args()
P=Path(__file__).resolve().parents[1]/'Watchface/resources/drawables'
for kind in args.kinds.split(','):
 for i in sorted(set(int(c) for c in args.digits)):
  p=P/f'{kind}{i}.png';arr=np.array(Image.open(p).convert('RGBA'));a=arr[:,:,3].astype(float)/255.
  # Gently steepen the anti-alias coverage curve without thresholding edges.
  # Tiny sub-4% ringing fragments cannot be seen as a faint blurred halo.
  a=np.clip((a-.035)/.93,0,1)
  arr[:,:,3]=np.uint8(np.round(a*255))
  # Remove bright color fringe from fully transparent pixels.  Visible
  # pre-dithered RGB565 colors (including the metallic edge) are retained.
  arr[a==0,:3]=0
  Image.fromarray(arr,'RGBA').save(p)
