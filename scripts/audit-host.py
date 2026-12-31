#!/usr/bin/env python3
"""Independent host-side artwork/preview audit (not execution of the Garmin VM).
Requires Pillow, NumPy and SciPy for native-size rendering and art regeneration.
"""
from pathlib import Path
import argparse,subprocess,sys,tempfile
from PIL import Image
root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument('--sdk',type=Path,required=True)
p.add_argument('--baseline',type=Path,required=True,help='Approved checkout to compare')
a=p.parse_args()
def run(path,*args):
    return subprocess.run([sys.executable,str(path),*map(str,args)],check=True)
run(root/'scripts/validate-assets.py')
run(root/'scripts/check-sdk-compatibility.py',a.sdk,'5.2.0')
bad=subprocess.run([sys.executable,str(root/'scripts/check-sdk-compatibility.py'),str(a.sdk),'3.2.0'],capture_output=True,text=True)
assert bad.returncode!=0 and 'requires API' in bad.stderr+bad.stdout,'API rejection check failed'
print('Negative API ceiling check rejects an incompatible target.')
run(root/'scripts/check-art-reproducible.py')
baseline=a.baseline/'Watchface/resources/drawables';current=root/'Watchface/resources/drawables'
names=sorted(p.name for p in baseline.glob('*.png'))
assert names==sorted(p.name for p in current.glob('*.png'))
for name in names:
    assert (baseline/name).read_bytes()==(current/name).read_bytes(),f'Approved asset unexpectedly changed: {name}'
print(f'{len(names)} approved drawable PNGs are byte-identical to baseline.')
with tempfile.TemporaryDirectory() as temp:
    tmp=Path(temp)
    cases=[
        ('10:35:12','3','80','20','~7d'),
        ('15:29:53','0','80','20','~7d'),
        ('21:24:09','0','20','30','~7d'),
        ('00:00:00','0','0','4',''),
        ('23:59:59','2','25','14','~12h'),
    ]
    for i,(time,notice,rain,wind,estimate) in enumerate(cases):
        outputs=[]
        for label,checkout in [('baseline',a.baseline),('current',root)]:
            out=tmp/f'{label}-{i}.png'
            run(checkout/'scripts/render-preview.py','--native','--time',time,'--date','Thu 31 Dec','--battery','59',
                '--temperature','5°','--weather-icon','WeatherCloud','--notifications',notice,'--rain',rain,'--wind',wind,
                '--battery-estimate',estimate,'--output',out)
            im=Image.open(out).convert('RGB')
            assert im.size==(454,454)
            outputs.append(im.tobytes())
        assert outputs[0]==outputs[1],f'Visual regression in scenario {i}: {time}'
    print(f'{len(cases)} native-size day/night/weather/notification/battery static previews pixel-identical.')
