#!/usr/bin/env python3
"""Fail early on missing, inconsistent, mis-sized, or out-of-range watchface assets."""
import json,re,struct,subprocess,sys,zlib
from pathlib import Path
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
L=json.loads((root/'scripts/layout.json').read_text())
res=root/'Watchface/resources'
subprocess.run([sys.executable,str(root/'scripts/generate-layout.py'),'--check'],check=True)
def require(cond,msg):
    if not cond: raise SystemExit(msg)
def png_size(path):
    data=path.read_bytes()
    require(len(data)>=33 and data[:8]==b'\x89PNG\r\n\x1a\n' and data[12:16]==b'IHDR',f'Invalid PNG: {path.name}')
    offset=8;end_seen=False
    while offset<len(data):
        require(offset+12<=len(data),f'Truncated PNG chunk: {path.name}')
        length=struct.unpack('>I',data[offset:offset+4])[0]
        end=offset+12+length
        require(end<=len(data),f'Truncated PNG payload: {path.name}')
        payload=data[offset+4:end-4]
        require(zlib.crc32(payload)&0xffffffff==struct.unpack('>I',data[end-4:end])[0],f'PNG CRC mismatch: {path.name}')
        if payload[:4]==b'IEND':
            end_seen=True
            require(end==len(data),f'Data after PNG IEND: {path.name}')
            break
        offset=end
    require(end_seen,f'Missing PNG IEND: {path.name}')
    return struct.unpack('>II',data[16:24])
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
fonts=references(res/'fonts','fonts.xml','font')
for key,path in fonts.items():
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
    required='0123456789%:-APMdhkm/~<' if key=='MetaSmall' else '0123456789%°:-/+ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    require(all(ord(c) in seen for c in required),f'Font glyph missing: {key}')
# Verify references in Monkey C against XML IDs, including both day/night glyph sets.
for source in (root/'Watchface/source').glob('*.mc'):
    code=source.read_text()
    for group,key in re.findall(r'Rez\.(Drawables|Fonts)\.(\w+)',code):
        require(key in (draw if group=='Drawables' else fonts),f'Source resource missing: {source.name}: {group}.{key}')
manifest=ET.parse(root/'Watchface/manifest.xml').getroot().find('.//{*}application')
require(manifest is not None and manifest.attrib.get('type')=='watchface','Expected a watchface manifest')
require([p.attrib['id'] for p in manifest.findall('.//{*}product')]==['fr965'],'Unexpected target device')
require({x.attrib['id'] for x in manifest.findall('.//{*}uses-permission')}=={'Positioning','ComplicationSubscriber'},'Unexpected manifest permissions')
require(L['SEC_Y']>=L['DIGIT_Y'] and L['SEC_Y']+L['SEC_HEIGHT']<L['DIGIT_Y']+L['DIGIT_HEIGHT'],'Seconds not within intended raised baseline')
print(f'Validated {len(draw)} drawable PNGs (CRC), {len(fonts)} font atlases, source resource references, target, permissions and layout.')
