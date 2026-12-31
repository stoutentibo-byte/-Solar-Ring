from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np
from scipy import ndimage as ndi

import argparse
parser=argparse.ArgumentParser(description='Generate custom photo-inspired Solar Ring numeral masks')
parser.add_argument('--output-dir',type=Path,required=True)
parser.add_argument('--width',type=int,default=83)
parser.add_argument('--height',type=int,default=153)
parser.add_argument('--digits',default='0123456789',help='Only regenerate the selected digit masks')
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
 curve((3.5,0),(42.5,0),(45.5,0,47,1.5,47,4),(47,11),(47,14,46.6,15.5,45.4,18),(20.0,96.7),(19.2,99,17.8,100,15.5,100),(5.4,100),(3.3,100,2.4,98.8,3.2,96.5),(30.8,14),(14.2,14),(14.2,19.5),(14.2,21.8,13.2,23,11,23),(3.2,23),(1,23,0,22,0,20),(0,3.5),(0,1.2,1.2,0,3.5,0))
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
6:[
 curve((22,0),(35.5,0,43.8,10,43.8,24),(43.8,28.5),(43.8,31,42.4,32.4,40,32.4),(32,32.4),(29.7,32.4,28.8,31,28.8,29),(28.8,25),(28.8,18,26,14.5,22,14.5),(16.7,14.5,14,19.7,14,27),(14,39.6),(17.9,36,22.3,34.4,27.5,34.4),(38.7,34.4,44,44,44,56),(44,75.5),(44,91,35.6,100,22,100),(8.3,100,0,91,0,76),(0,26),(0,10,8.8,0,22,0)),
 curve((22,51.0),(17.1,51.0,15,55.8,15,62.2),(15,74.0),(15,81.4,17.4,85.5,22,85.5),(27.0,85.5,29.3,81.4,29.3,74.0),(29.3,62.2),(29.3,55.8,26.8,51.0,22,51.0))
],
8:[
 curve((22,0),(35.4,0,43.3,10,43.3,24.5),(43.3,34,39.7,42.2,34.3,47.0),(41.1,52.4,45,61,45,73.6),(45,90.2,36.4,100,22,100),(7.7,100,-.6,90,-.6,73.6),(-.6,61,3,52.6,9.8,47),(4.1,42.1,.7,34,.7,24.5),(.7,10,8.7,0,22,0)),
 curve((22,13.8),(17.4,13.8,14.9,18.3,14.9,26.7),(14.9,34.2,17.4,39.7,22,39.7),(26.6,39.7,29.1,34,29.1,26.7),(29.1,18.3,26.6,13.8,22,13.8)),
 curve((22,53.8),(16.8,53.8,14.5,59.0,14.5,69.5),(14.5,79.5,16.9,85.8,22,85.8),(27.1,85.8,29.5,79.5,29.5,69.5),(29.5,59,27.2,53.8,22,53.8))
],
9:[
 curve((22,0),(35.8,0,44,10,44,25),(44,74.5),(44,91,35.3,100,22,100),(8.8,100,0,91,0,77.5),(0,72),(0,69.3,1.5,68,4,68),(11.8,68),(14.1,68,15,69.3,15,72),(15,77),(15,82.8,17.1,86.1,22,86.1),(27,86.1,29.5,80.8,29.5,75.4),(29.5,59.7),(25.7,63.8,21.7,65.8,16.4,65.8),(5.8,65.8,0,56.5,0,44),(0,25),(0,10,8.7,0,22,0)),
 curve((22,14.7),(17.1,14.7,14.5,19.5,14.5,26.3),(14.5,39.8),(14.5,47.5,17.1,51.0,22,51.0),(26.9,51.0,29.5,46.6,29.5,39.8),(29.5,26.3),(29.5,19.5,26.9,14.7,22,14.7))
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
for i in sorted(set(int(c) for c in args.digits)):
    m=raster_paths(V[i])
    th=(H-7)*S;tw=min((W-2)*S,round(m.width/m.height*th*1.055))
    a=np.asarray(m.resize((tw,th),Image.Resampling.LANCZOS))>127
    canvas=np.zeros((H*S,W*S),dtype=bool)
    y=(H*S-th)//2;x=(W*S-tw)//2;canvas[y:y+th,x:x+tw]=a
    # Widen the numeral strokes by a subtle subpixel dilation.
    canvas=ndi.distance_transform_edt(~canvas)<=.78*S
    canvas[:,:S]=False;canvas[:,-S:]=False
    dist=ndi.distance_transform_edt(canvas)/S
    for kind,mask in [('Hour',canvas&(dist<3.0)),('Minute',canvas)]:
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
