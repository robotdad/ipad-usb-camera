#!/bin/bash
# Build isolated ad hoc signed probes, leaving the camera apps and bridge alone.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" ]] && [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
mkdir -p .build/sandbox-audit
xcrun swiftc scripts/sandbox/Probe.swift -o .build/sandbox-audit/probe
python3 - <<'PY'
import json, pathlib, plistlib, shutil, subprocess
root=pathlib.Path('.build/sandbox-audit')
results={}
for variant, usb in [('unsandboxed',False),('network',False),('network-usb',True),('path-exception',True)]:
    if variant=='unsandboxed':
        executable=root/'probe'
    else:
        app=root/f'{variant}.app'
        (app/'Contents/MacOS').mkdir(parents=True,exist_ok=True)
        executable=app/'Contents/MacOS/probe'
        shutil.copy2(root/'probe',executable)
        (app/'Contents/Info.plist').write_bytes(plistlib.dumps({
            'CFBundleIdentifier':f'com.robotdad.ipad-usb-camera.audit.{variant}',
            'CFBundleExecutable':'probe','CFBundleName':'USB Sandbox Probe',
            'CFBundlePackageType':'APPL','LSUIElement':True}))
        ent={'com.apple.security.app-sandbox':True,
             'com.apple.security.network.client':True,
             'com.apple.security.network.server':True}
        if usb: ent['com.apple.security.device.usb']=True
        if variant=='path-exception':
            ent['com.apple.security.temporary-exception.files.absolute-path.read-write']=[
                '/var/run/usbmuxd','/private/var/run/usbmuxd']
        entitlements=root/f'{variant}.entitlements'
        entitlements.write_bytes(plistlib.dumps(ent))
        subprocess.run(['codesign','--force','--sign','-',
                        '--entitlements',str(entitlements),str(app)],check=True)
        subprocess.run(['codesign','--verify','--strict',str(app)],check=True)
    results[variant]=json.loads(subprocess.check_output([str(executable)],text=True,timeout=10))
results['macOS']=subprocess.check_output(['sw_vers','-productVersion'],text=True).strip()
report=json.dumps(results,indent=2,sort_keys=True)+'\n'
(root/'results.json').write_text(report)
print(report)
print('Saved .build/sandbox-audit/results.json. This diagnostic is not an App Store approval test.')
PY
