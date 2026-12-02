#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v rsvg-convert >/dev/null || { echo 'Install librsvg to export the SVG masters.' >&2; exit 1; }
mkdir -p iPadCamera/Assets.xcassets/AppIcon.appiconset Resources
python3 - <<'PY'
import json, subprocess, tempfile
from pathlib import Path
catalog = Path('iPadCamera/Assets.xcassets')
info = {'author':'xcode','version':1}
(catalog/'Contents.json').write_text(json.dumps({'info':info}, indent=2)+'\n')
icons = catalog/'AppIcon.appiconset'
images=[]
for size, scales in [(20,[1,2]),(29,[1,2]),(40,[1,2]),(76,[1,2]),(83.5,[2]),(1024,[1])]:
    for scale in scales:
        pixels=int(size*scale)
        name=f'icon-{pixels}.png'
        subprocess.run(['rsvg-convert','-w',str(pixels),'-h',str(pixels),'docs/assets/icons/loopback-ipad.svg','-o',str(icons/name)],check=True)
        images.append({'idiom':'ios-marketing' if size==1024 else 'ipad','size':f'{size}x{size}','scale':f'{scale}x','filename':name})
(icons/'Contents.json').write_text(json.dumps({'images':images,'info':info},indent=2)+'\n')
with tempfile.TemporaryDirectory() as temp:
    iconset=Path(temp)/'AppIcon.iconset'
    iconset.mkdir()
    for size in [16,32,128,256,512]:
        for scale in [1,2]:
            name=f'icon_{size}x{size}'+('@2x' if scale==2 else '')+'.png'
            subprocess.run(['rsvg-convert','-w',str(size*scale),'-h',str(size*scale),'docs/assets/icons/loopback-mac.svg','-o',str(iconset/name)],check=True)
    subprocess.run(['iconutil','-c','icns',str(iconset),'-o','Resources/AppIcon.icns'],check=True)
PY
