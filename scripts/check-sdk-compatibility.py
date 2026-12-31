#!/usr/bin/env python3
"""Check direct Toybox module calls/constants against pinned SDK documentation.
Not a full VM/linker check: indirect calls and instance overloads still need device tests.
"""
from pathlib import Path
import re,sys
root=Path(__file__).resolve().parents[1]
sdk=Path(sys.argv[1])
target=tuple(int(x) for x in (sys.argv[2] if len(sys.argv)>2 else '5.2.0').split('.'))
docs=sdk/'doc/Toybox'
violations=set();reviewed=set()
for source in (root/'Watchface/source').glob('*.mc'):
    code=re.sub(r'//[^\n]*|/\*.*?\*/','',source.read_text(),flags=re.S)
    # Qualified names, including submodules imported explicitly.
    for module, alias in re.findall(r'using\s+Toybox\.([\w.]+)(?:\s+as\s+(\w+))?\s*;',code):
        short=alias or module.split('.')[-1]
        page=docs.joinpath(*module.split('.')).with_suffix('.html')
        if not page.is_file(): continue
        html=page.read_text()
        for member in set(re.findall(r'\b'+re.escape(short)+r'\.(\w+)',code)):
            # Module function or enum constant. Exclude classes/typedefs and instance methods.
            m=re.search(r'id="'+re.escape(member)+r'-(?:instance_function|const)"',html)
            if not m: continue
            block=html[m.start():]
            # Limit scan to this documented member and extract introduction.
            end=re.search(r'id="[\w]+-(?:instance_function|const)"',block[5:])
            if end: block=block[:end.start()+5]
            versions=re.findall(r'class="since"[^>]*>\s*<p>\s*API Level\s+(\d+\.\d+\.\d+)',block) if 'instance_function' in m.group() else re.findall(r'API Level\s+(\d+\.\d+\.\d+)',block)
            if not versions: continue
            v=tuple(map(int,versions[0].split('.')))
            reviewed.add(f'{module}.{member}')
            if v>target: violations.add(f'{source.name}: {module}.{member} requires API {".".join(map(str,v))}, target {".".join(map(str,target))}')
if violations:
    raise SystemExit('\n'.join(sorted(violations)))
print(f'Checked {len(reviewed)} documented qualified API references against target {".".join(map(str,target))}.')
