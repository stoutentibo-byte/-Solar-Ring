#!/usr/bin/env python3
"""Validate the extracted signed package's intended target and manifest.
The external build script verifies manifest signature and public key separately.
The Garmin executable signature format is not independently reimplemented here."""
from pathlib import Path
import xml.etree.ElementTree as ET
import sys
root=Path(__file__).resolve().parents[1]
pkg=Path(sys.argv[1])
source=ET.parse(root/'Watchface/manifest.xml').getroot().find('.//{*}application')
manifest=ET.parse(pkg/'manifest.xml').getroot().find('.//{*}application')
def require(test,description):
    if not test: raise SystemExit(description)
require(source is not None and manifest is not None,'Missing application')
require(manifest.get('id')==source.get('id') and manifest.get('entry')==source.get('entry'),'Application identity mismatch')
require(manifest.get('type')=='watchface','Not a watchface')
permissions=lambda m:{x.get('id') for x in m.findall('.//{*}uses-permission')}
require(permissions(source)==permissions(manifest),'Permissions mismatch')
products=manifest.findall('.//{*}product')
require(len(products)==1,'Expected precisely one target product')
prod=products[0]
require(prod.get('partNumber')=='006-B4315-00' and prod.get('connectIqVersion')=='5.2.0','Wrong FR965 target/API')
require(prod.get('minFirmwareVersion')=='2502','Unexpected FR965 minimum firmware')
prg=prod.get('filename')
require(prg=='006-B4315-00/SolarRing.prg' and (pkg/prg).is_file() and (pkg/prg).stat().st_size>0,'Missing FR965 PRG')
require(prod.get('sigFormat')=='rsa-4096' and len(bytes.fromhex(prod.get('sig2','')))==512,'Missing product signature metadata')
allowed={'manifest.xml','manifest.sig2','dev_key.pub',prg,'006-B4315-00/debug.xml'}
actual={str(f.relative_to(pkg)) for f in pkg.rglob('*') if f.is_file()}
require(actual==allowed, f'Unexpected package file list: {sorted(actual-allowed)}')
print('Package identity, FR965 part/API/firmware, permissions, PRG and exact allowed file set verified.')
