#!/usr/bin/env python3
"""Check documented module and known instance APIs against the FR965 ceiling.
Not a full VM/linker test; this catches common API-version regressions that
monkeyc's target compilation may not diagnose.
"""
from pathlib import Path
import re,sys
root=Path(__file__).resolve().parents[1]
sdk=Path(sys.argv[1])
target=tuple(int(x) for x in (sys.argv[2] if len(sys.argv)>2 else '5.2.0').split('.'))
docs=sdk/'doc/Toybox'
violations=set();reviewed=set()
# Classes explicitly bound to variables in SolarApp and the touch delegate.
known_bindings={
    'dc':'Graphics.Dc','stats':'System.Stats','settings':'System.DeviceSettings',
    'clock':'System.ClockTime','weather':'Weather.CurrentConditions','hour':'Weather.HourlyForecast',
    'clickEvent':'WatchUi.ClickEvent','info':'Activity.Info'
}
known_members={
    'Position.Location':{'toDegrees'},
    'Time.Moment':{'value','add'},
    'Application.AppBase':{'initialize','getInitialView','onDisplayModeChanged'},
    'WatchUi.WatchFaceDelegate':{'initialize','onPress'},
    'WatchUi.WatchFace':{'initialize','onEnterSleep','onExitSleep'},
}
# Only concrete documented member anchors; use the heading ID to avoid
# accidentally capturing a version number from the preceding summary.
def inspect(module,member,source,required=False):
    page=docs.joinpath(*module.split('.')).with_suffix('.html')
    if not page.is_file():
        if required: violations.add(f'{source}: missing required SDK documentation for {module}')
        return
    html=page.read_text()
    m=re.search(r'<h3\b[^>]*\bid="'+re.escape(member)+r'-(?:instance_function|const|var)"',html)
    if not m:
        # Constants may use a different HTML element than methods/variables.
        m=re.search(r'id="'+re.escape(member)+r'-(?:instance_function|const|var)"',html)
    if not m:
        if required: violations.add(f'{source}: undocumented required member {module}.{member}')
        return
    block=html[m.start():]
    end=re.search(r'<h3\b[^>]*\bid="[\w]+-(?:instance_function|const|var)"',block[5:])
    if end: block=block[:end.start()+5]
    versions=re.findall(r'API Level\s+(\d+\.\d+\.\d+)',block)
    if not versions:
        if required: violations.add(f'{source}: no API version found for {module}.{member}')
        return
    v=tuple(map(int,versions[0].split('.')))
    reviewed.add(f'{module}.{member}')
    if v>target: violations.add(f'{source}: {module}.{member} requires API {".".join(map(str,v))}, target {".".join(map(str,target))}')
for source in (root/'Watchface/source').glob('*.mc'):
    code=re.sub(r'//[^\n]*|/\*.*?\*/','',source.read_text(),flags=re.S)
    for module, alias in re.findall(r'using\s+Toybox\.([\w.]+)(?:\s+as\s+(\w+))?\s*;',code):
        short=alias or module.split('.')[-1]
        for member in set(re.findall(r'\b'+re.escape(short)+r'\.(\w+)',code)):
            inspect(module,member,source.name)
    if source.name in ('SolarApp.mc','SolarFaceDelegate.mc'):
        for name,module in known_bindings.items():
            for member in set(re.findall(r'\b'+re.escape(name)+r'\.(\w+)',code)):
                inspect(module,member,source.name)
for module,members in known_members.items():
    for member in members:
        inspect(module,member,'known lifecycle/API')
# Critical instance calls must actually have version records.
for module,member in [('Graphics.Dc','setAntiAlias'),('System.Stats','batteryInDays'),
                      ('Weather.CurrentConditions','observationLocationPosition'),
                      ('Weather.HourlyForecast','forecastTime'),('Application.AppBase','onDisplayModeChanged'),
                      ('WatchUi.WatchFaceDelegate','onPress')]:
    inspect(module,member,'critical instance API',required=True)
if violations:
    raise SystemExit('\n'.join(sorted(violations)))
print(f'Checked {len(reviewed)} documented module/instance API references against target {".".join(map(str,target))}.')
