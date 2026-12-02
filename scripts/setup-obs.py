#!/usr/bin/env python3
"""Create a dedicated OBS collection/profile for the local iPad relay."""
import json
import pathlib
import uuid

root = pathlib.Path.home() / 'Library/Application Support/obs-studio/basic'
collection = root / 'scenes/iPadUSBCamera.json'
profile = root / 'profiles/iPadUSBCamera'
if collection.exists():
    raise SystemExit('The iPad USB Camera collection already exists; keeping your saved OBS settings.')
profile.mkdir(parents=True, exist_ok=True)
(profile / 'basic.ini').write_text('''[General]
Name=iPad USB Camera

[Video]
BaseCX=1280
BaseCY=720
OutputCX=1280
OutputCY=720
FPSType=0
FPSCommon=30

[Audio]
SampleRate=48000
ChannelSetup=Stereo

[Output]
Mode=Simple
''')
scene_id, source_id = str(uuid.uuid4()), str(uuid.uuid4())
def source(name, kind, uid, settings):
    return dict(name=name, id=kind, versioned_id=kind, uuid=uid, settings=settings,
                mixers=0, muted=True, enabled=True, volume=1.0, private_settings={})
feed = source('iPad USB Video', 'browser_source', source_id, dict(
    url='http://127.0.0.1:28766/', width=1280, height=720, fps=30,
    fps_custom=True, shutdown=False, restart_when_active=True,
    reroute_audio=False, webgpu=False))
scene = source('iPad Camera', 'scene', scene_id, dict(id_counter=1, custom_size=False, items=[dict(
    name='iPad USB Video', source_uuid=source_id, visible=True, locked=True, id=1,
    pos=dict(x=0.0,y=0.0), scale=dict(x=1.0,y=1.0), rot=0.0, align=5,
    bounds_type=0, bounds_align=0, bounds=dict(x=0.0,y=0.0),
    crop_left=0,crop_right=0,crop_top=0,crop_bottom=0)]))
scene['canvas_uuid'] = '6c69626f-6273-4c00-9d88-c5136d61696e'
data = dict(name='iPad USB Camera', current_scene='iPad Camera', current_program_scene='iPad Camera',
    scene_order=[dict(name='iPad Camera')], sources=[scene,feed], groups=[], transitions=[],
    quick_transitions=[], current_transition='Cut', transition_duration=0,
    preview_locked=True, resolution=dict(x=1280,y=720), version=2,
    **{'virtual-camera': {'type2': 2, 'source': 'iPad USB Video'}, 'modules': {}})
collection.parent.mkdir(parents=True, exist_ok=True)
collection.write_text(json.dumps(data,indent=2)+'\n')
print('Created OBS profile and scene collection: iPad USB Camera')
