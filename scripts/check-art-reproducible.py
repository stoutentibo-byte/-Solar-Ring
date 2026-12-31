#!/usr/bin/env python3
"""Regenerate the approved metallic finish in a temporary directory.
No repository art is edited. Requires Pillow, NumPy and SciPy."""
from pathlib import Path
import tempfile,subprocess,sys,shutil
from PIL import Image
root=Path(__file__).resolve().parents[1]
src=root/'Watchface/resources/drawables'
names=[f'{kind}{i}.png' for kind in ('Hour','Minute','Second') for i in range(10)]
all_names=names+['Night'+n for n in names]
with tempfile.TemporaryDirectory() as temp:
    tmp=Path(temp)
    for name in names: shutil.copyfile(src/name,tmp/name)
    subprocess.run([sys.executable,str(root/'scripts/apply-reference-metallic.py'),'--drawables',str(tmp)],check=True)
    subprocess.run([sys.executable,str(root/'scripts/generate-night-digits.py'),'--drawables',str(tmp)],check=True)
    bytes_equal=0
    for name in all_names:
        a=Image.open(src/name).convert('RGBA');b=Image.open(tmp/name).convert('RGBA')
        assert a.size==b.size and a.tobytes()==b.tobytes(),f'Pixel mismatch: {name}'
        if (src/name).read_bytes()==(tmp/name).read_bytes():bytes_equal+=1
    print(f'{len(all_names)} glyphs regenerated with identical pixels ({bytes_equal} byte-identical PNGs).')
    for name in names:
        a=Image.open(src/name).convert('RGBA');b=Image.open(src/('Night'+name)).convert('RGBA')
        assert a.getchannel('A').tobytes()==b.getchannel('A').tobytes(),name
    print('All day/night glyph alpha channels and dimensions match.')
