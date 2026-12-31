#!/usr/bin/env python3
"""Compact centered 128x128 halo, error-diffused for a 16-bit AMOLED panel."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
p=argparse.ArgumentParser()
p.add_argument('--output', type=Path, required=True)
a=p.parse_args()
N=128
y,x=np.mgrid[0:N,0:N]
r2=((x-(N-1)/2)/(N/2-1))**2+((y-(N-1)/2)/(N/2-1))**2
f=np.maximum(0,(np.exp(-3.2*r2)-np.exp(-3.2))/(1-np.exp(-3.2)))
hot=np.maximum(0,np.exp(-22*r2))*np.clip(1-r2**3,0,1)
raw=f[:,:,None]*np.array([43,44,47])+hot[:,:,None]*np.array([61,61,61])
# Diffuse luminance rather than channels independently. Independent RGB565
# rounding produces tiny coloured specks in near-black; correlated red and blue
# levels keep the halo close to neutral and soften concentric banding.
work=raw.mean(axis=2)
out=np.zeros((N,N,3),dtype=np.uint8)
for yy in range(N):
    direction=1 if yy%2==0 else -1
    columns=range(N) if direction==1 else range(N-1,-1,-1)
    for xx in columns:
        if r2[yy,xx]>=1:
            continue
        old=np.clip(work[yy,xx],0,255)
        q=np.round(old*31/255)*255/31
        g=np.round(old*63/255)*255/63
        out[yy,xx]=np.round([q,g,q]).astype(np.uint8)
        error=old-(.2848*q+.7152*g)
        for dy,dx,k in ((0,direction,7),(1,-direction,3),(1,0,5),(1,direction,1)):
            ny,nx=yy+dy,xx+dx
            if 0<=ny<N and 0<=nx<N and r2[ny,nx]<1:
                work[ny,nx]+=error*k/16
Image.fromarray(out,'RGB').save(a.output)
