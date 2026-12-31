from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np
from scipy import ndimage as ndi

import argparse
parser=argparse.ArgumentParser(description='Generate custom photo-inspired Solar Ring numeral masks')
parser.add_argument('--output-dir',type=Path,required=True)
parser.add_argument('--width',type=int,default=77)
parser.add_argument('--height',type=int,default=137)
args=parser.parse_args()
P=args.output_dir
S=6;W,H=args.width,args.height
# Original-style custom curves: use photo-measured proportions and rounded
# terminals, without embedding a large vector font or the reference photographs.
# Coordinates use a 0..100 cap height and are drawn upright before a 5.7° shear.
# M/L/C records are cubic Bezier paths, closed by the renderer.
def curve(start,*segments):
    return [start,*segments]
# Each tuple: first start point; later either (x,y) or (cx1,cy1,cx2,cy2,x,y).
V={

2:[
 curve((22,0),(35,0,44,9,44,23),(44,34,40,42,33,51),(14.6,80),(14,82,14,84,14,86),(41,86),(43.5,86,44,87,44,89),(44,97),(44,99,43,100,41,100),(3,100),(1,100,0,99,0,97),(0,85),(0,80,2,75,5.4,70),(24,42),(29,34,30,30,30,24),(30,17,27,14,22,14),(17,14,14,18,14,24),(14,30),(14,32,13,33,11,33),(3,33),(1,33,0,32,0,30),(0,23),(0,9,9,0,22,0))
],
3:[
 curve((2,0),(44,0),(45.5,0,46,1,46,3),(46,13),(46,15,45,17,44,19),(26.5,41),(38.5,45,46,54,46,69),(46,89,37,100,22,100),(7,100,0,91,0,77),(0,72),(0,70,1,69,3,69),(11,69),(13,69,14,70,14,72),(14,77),(14,83,17,86,22,86),(29,86,32,80,32,70),(32,59,27,54,20,50),(15,47),(13,46,12,44,13.3,42),(31.5,14),(3,14),(1,14,0,13,0,11),(0,3),(0,1,1,0,2,0))
],
4:[
 curve((20,0),(31,0),(33,0,34,1,33,3),(15,60),(30,60),(30,43),(30,41,31,40,33,40),(42,40),(44,40,45,41,45,43),(45,60),(47,60),(49,60,50,61,50,63),(50,71),(50,73,49,74,47,74),(45,74),(45,97),(45,99,44,100,42,100),(33,100),(31,100,30,99,30,97),(30,74),(3,74),(1,74,0,73,0,71),(0,62),(0,60,0.3,58,1,56),(17,3),(18,1,18.5,0,20,0))
],
7:[
 curve((3,0),(43,0),(45,0,46,1,46,3),(46,12),(46,14,45.6,15,45,17),(19,97),(18.3,99,17.4,100,15.5,100),(5.5,100),(3.5,100,3,98.8,3.8,96.8),(31,14),(14,14),(14,20),(14,22,13,23,11,23),(3,23),(1,23,0,22,0,20),(0,3),(0,1,1,0,3,0))
],
0:[
 curve((22,0),(35,0,44,9,44,24),(44,76),(44,91,35,100,22,100),(9,100,0,91,0,76),(0,24),(0,9,9,0,22,0)),
 curve((22,14),(17,14,14,18,14,25),(14,75),(14,82,17,86,22,86),(27,86,30,82,30,75),(30,25),(30,18,27,14,22,14))
],
1:[
 curve((19,0),(28,0),(29.7,0,30,1,30,3),(30,97.5),(30,99.5,29,100,27,100),(16,100),(14.6,100,14,99,14,97.5),(14,17),(2.8,22),(1,23,0,21.5,0,20),(0,9.5),(0,8,1,7,2.4,6.3),(16,0.8),(17,0.3,18,0,19,0))
],
5:[
 curve((2,0),(42,0),(44,0,44.5,1.3,44.5,3),(44.5,10.5),(44.5,12.7,43.7,14,41.5,14),(16,14),(16,39),(19,34.2,23,32.5,28,32.5),(39,32.5,44,43,44,55),(44,75),(44,91,35.5,100,22,100),(8,100,0,91,0,78),(0,70.8),(0,69,1,68,2.5,68),(11.5,68),(13.5,68,14,69,14,71),(14,77),(14,83,17,86,22,86),(27,86,30,82,30,75),(30,55),(30,48,27,45,22.4,45),(18,45,15,48,14,51),(13.5,52.4,13,53,11,53),(2.3,53),(0.7,53,0,52.3,0,50.5),(0,2.6),(0,1.1,0.7,0,2,0))
],
8:[
 curve((22,0),(35,0,43.5,10,43.5,24),(43.5,34,40,41,34.5,46),(41,51,45,60,45,73),(45,90,36.5,100,22,100),(7.5,100,-1,90,-1,73),(-1,60,3,51,9.5,46),(4,41,.5,34,.5,24),(.5,10,9,0,22,0)),
 curve((22,13.5),(17,13.5,14.4,18,14.4,25),(14.4,32,17,37,22,37),(27,37,29.6,32,29.6,25),(29.6,18,27,13.5,22,13.5)),
 curve((22,49),(15.5,49,13.5,56,13.5,72),(13.5,82,16.5,86.5,22,86.5),(27.5,86.5,30.5,82,30.5,72),(30.5,56,28.5,49,22,49))
],
9:[
 curve((22,0),(35.5,0,44,10,44,24),(44,75),(44,91,35,100,22,100),(8,100,0,91,0,78),(0,71),(0,69,1,68,3,68),(11,68),(13,68,14,69,14,71),(14,77),(14,83,17,86,22,86),(27,86,30,82,30,76),(30,60),(27,64,23,66,18,66),(6,66,0,56,0,43),(0,24),(0,10,8.5,0,22,0)),
 curve((22,14),(17,14,14,18,14,25),(14,42),(14,49,17,53,22,53),(27,53,30,49,30,42),(30,25),(30,18,27,14,22,14))
]
}
def raster_paths(paths):
    w,h=1000,1200;im=Image.new('L',(w,h));d=ImageDraw.Draw(im)
    for k,path in enumerate(paths):
        pts=[path[0]]
        for seg in path[1:]:
            if len(seg)==2:pts.append(seg);continue
            p0=np.array(pts[-1]);p1=np.array(seg[:2]);p2=np.array(seg[2:4]);p3=np.array(seg[4:])
            for t in np.linspace(0,1,41)[1:]:
                v=(1-t)**3*p0+3*(1-t)**2*t*p1+3*(1-t)*t*t*p2+t**3*p3
                pts.append(tuple(v))
        # Stock italic slant and condensed proportions.
        d.polygon([((x+12+(100-y)*.105)*10,(y+8)*10) for x,y in pts],fill=255 if k==0 else 0)
    return im.crop(im.getbbox())
for i in range(10):
    m=raster_paths(V[9] if i==6 else V[i])
    if i==6:m=m.rotate(180)
    th=(H-7)*S;tw=min((W-2)*S,round(m.width/m.height*th*1.096))
    a=np.asarray(m.resize((tw,th),Image.Resampling.LANCZOS))>127
    canvas=np.zeros((H*S,W*S),dtype=bool)
    y=(H*S-th)//2;x=(W*S-tw)//2;canvas[y:y+th,x:x+tw]=a
    # Widen the numeral strokes by a subtle subpixel dilation.
    canvas=ndi.distance_transform_edt(~canvas)<=.58*S
    canvas[:,:S]=False;canvas[:,-S:]=False
    dist=ndi.distance_transform_edt(canvas)/S
    for kind,mask in [('Hour',canvas&(dist<2.65)),('Minute',canvas)]:
        alpha=Image.fromarray(np.uint8(mask)*255).resize((W,H),Image.Resampling.LANCZOS)
        out=Image.new('RGBA',(W,H),(215,220,225,255));out.putalpha(alpha);out.save(P/f'{kind}{i}.png')
    # Preserve the original small-second proportions even as main digits grow.
    sec_th=138*S;sec_tw=min(64*S,round(m.width/m.height*sec_th*.88))
    sec_mask=np.asarray(m.resize((sec_tw,sec_th),Image.Resampling.LANCZOS))>127
    sec_canvas=np.zeros((145*S,66*S),dtype=bool)
    sy=(145*S-sec_th)//2;sx=(66*S-sec_tw)//2
    sec_canvas[sy:sy+sec_th,sx:sx+sec_tw]=sec_mask
    sec_dist=ndi.distance_transform_edt(sec_canvas)/S
    slim=Image.fromarray(np.uint8(sec_canvas & (sec_dist>2.0))*255)
    slim=slim.crop(slim.getbbox())
    slim.thumbnail((15,26),Image.Resampling.LANCZOS)
    seconds=Image.new('RGBA',(18,33),(252,253,255,0))
    alpha=Image.new('L',(18,33));alpha.paste(slim,((18-slim.width)//2,(33-slim.height)//2))
    alpha=Image.fromarray(np.round(np.power(np.asarray(alpha)/255.,.76)*255).astype(np.uint8))
    seconds.putalpha(alpha);seconds.save(P/f'Second{i}.png')
