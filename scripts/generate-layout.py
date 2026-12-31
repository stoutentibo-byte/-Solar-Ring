#!/usr/bin/env python3
"""Generate the shared Monkey C constants; the preview reads the same JSON."""
import argparse, json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument('--check',action='store_true',help='Fail if generated layout constants are stale')
args=p.parse_args()
layout=json.loads((root/'scripts/layout.json').read_text())
assert layout['DIGIT_X']+3*layout['DIGIT_PITCH']+layout['DIGIT_WIDTH'] <= layout['SEC_X']
assert layout['SEC_X']+layout['SEC_PITCH']+layout['SEC_WIDTH'] <= layout['SCREEN_SIZE']
assert layout['TOUCH_MAX_HALF_WIDTH'] < layout['INFO_OFFSET']
out='// Generated from scripts/layout.json; run python3 scripts/generate-layout.py.\nmodule SolarLayout {\n'+''.join(f'    const {name} = {value};\n' for name,value in layout.items())+'}\n'
path=root/'Watchface/source/SolarLayout.mc'
if args.check:
    if not path.is_file() or path.read_text()!=out:
        raise SystemExit('SolarLayout.mc is stale; run scripts/generate-layout.py')
else:
    path.write_text(out)
