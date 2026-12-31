#!/usr/bin/env python3
"""Fail early on missing, inconsistent, mis-sized, or out-of-range watchface assets."""
import json,re,struct,subprocess,sys
from pathlib import Path
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
L=json.loads((root/'scripts/layout.json').read_text())
res=root/'Watchface/resources'
subprocess.run([sys.executable,str(root/'scripts/generate-layout.py'),'--check'],check=True)
def require(cond,msg):
    if not cond: raise SystemExit(msg)
def png_size(path):
    with path.open('rb') as f: header=f.read(24)
    require(len(header)==24 and header[:8]==b'\x89PNG\r\n\x1a\n' and header[12:16]==b'IHDR',f'Invalid PNG: {path.name}')
    return struct.unpack('>II',header[16:24])
def references(folder, xmlname, tag):
    nodes=ET.parse(folder/xmlname).getroot().findall(tag)
    refs={}
    for node in nodes:
        ident=node.attrib['id'];name=node.attrib['filename']
        require(ident not in refs,f'Duplicate ID {ident}')
        require(Path(name).name==name,f'Invalid resource path: {name}')
        path=folder/name;require(path.is_file(),f'Missing {path}')
        refs[ident]=path
    return refs
draw=references(res/'drawables','drawables.xml','bitmap')
for kind,pair in [('Hour',('DIGIT_WIDTH','DIGIT_HEIGHT')),('Minute',('DIGIT_WIDTH','DIGIT_HEIGHT')),('Second',('SEC_WIDTH','SEC_HEIGHT')),('NightHour',('DIGIT_WIDTH','DIGIT_HEIGHT')),('NightMinute',('DIGIT_WIDTH','DIGIT_HEIGHT')),('NightSecond',('SEC_WIDTH','SEC_HEIGHT'))]:
    for digit in range(10):
        key=f'{kind}{digit}'
        require(key in draw,f'Missing {key}')
        require(png_size(draw[key])==tuple(L[x] for x in pair),f'Incorrect size: {key}')
require(png_size(draw['WhiteHalo'])==(L['HALO_WIDTH'],L['HALO_HEIGHT']),'Incorrect halo size')
for key,path in draw.items(): png_size(path)
for key,path in references(res/'fonts','fonts.xml','font').items():
    text=path.read_text()
    page=re.search(r'^page id=0 file="([^"]+)"',text,re.M)
    require(page is not None,f'Missing atlas: {key}')
    w,h=png_size(path.parent/page.group(1))
    seen=set()
    for line in text.splitlines():
        if line.startswith('char '):
            v={k:int(n) for k,n in re.findall(r'(\w+)=(-?\d+)',line)}
            require(v['id'] not in seen,f'Duplicate glyph: {key}')
            seen.add(v['id'])
            require(0<=v['x'] and 0<=v['y'] and v['x']+v['width']<=w and v['y']+v['height']<=h,f'Atlas bounds: {key} {v["id"]}')
    required='0123456789%:-APMdhkm/~' if key=='MetaSmall' else '0123456789%°:-/ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    require(all(ord(c) in seen for c in required),f'Font glyph missing: {key}')
print('Asset dimensions, layout consistency and font atlas validation passed.')
