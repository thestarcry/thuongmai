#!/usr/bin/env python3
"""Restore Firebase client config from CI secrets. Never print its contents."""
from pathlib import Path
import sys, os, json, plistlib, base64
root=Path(__file__).resolve().parents[1]
ios='com.abc.trips'
android='com.abc.trips'
def stop(msg): raise SystemExit(msg)
def read(var,path):
    value=os.environ.get(var)
    if not value and not path.is_file(): stop('Thiếu '+var+' hoặc '+path.name)
    try:
        return base64.b64decode(''.join(value.split()),validate=True) if value else path.read_bytes()
    except Exception: stop('Base64 không hợp lệ ở '+var)
def write(path,data):
    if path.is_symlink(): stop('Từ chối đường dẫn liên kết')
    path.write_bytes(data)
    path.chmod(0o600)
def install_ios():
    file=root/'ios/Runner/GoogleService-Info.plist'
    raw=read('ABC_IOS_PLIST_B64',file)
    try: cfg=plistlib.loads(raw)
    except Exception: stop('Sai tệp GoogleService-Info.plist')
    if cfg.get('BUNDLE_ID')!=ios or not all(cfg.get(k) for k in ['GOOGLE_APP_ID','GCM_SENDER_ID','PROJECT_ID','API_KEY']):stop('Tệp Firebase iOS không khớp '+ios)
    if os.environ.get('ABC_FIREBASE_PROJECT')!=cfg['PROJECT_ID']:stop('Sai ABC_FIREBASE_PROJECT')
    p=root/'ios/Runner.xcodeproj/project.pbxproj'
    src=p.read_text()
    if 'GoogleService-Info.plist in Resources' not in src:
        if 'GoogleService-Info.plist' in src:stop('Kiểm tra tham chiếu plist trong Xcode')
        # Add references only to the ephemeral build checkout.
        for anchor,line in [
          ('/* Begin PBXBuildFile section */','\t\tA871A1C1E84F409BA16E4041 /* GoogleService-Info.plist in Resources */ = {isa = PBXBuildFile; fileRef = A871A1C1E84F409BA16E4042 /* GoogleService-Info.plist */; };'),
          ('/* Begin PBXFileReference section */','\t\tA871A1C1E84F409BA16E4042 /* GoogleService-Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = "GoogleService-Info.plist"; sourceTree = "<group>"; };'),
          ('97C147021CF9000F007C117D /* Info.plist */,','\t\t\t\tA871A1C1E84F409BA16E4042 /* GoogleService-Info.plist */,'),
          ('3B3967161E833CAA004F5970 /* AppFrameworkInfo.plist in Resources */,','\t\t\t\tA871A1C1E84F409BA16E4041 /* GoogleService-Info.plist in Resources */,')]:
            if src.count(anchor)!=1: stop('Cấu trúc Xcode đã đổi. Cần kiểm tra Copy Bundle Resources.')
            src=src.replace(anchor,anchor+'\n'+line)
        p.write_text(src)
    write(file,raw)
def install_android():
    file=root/'android/app/google-services.json'
    raw=read('ABC_ANDROID_JSON_B64',file)
    try: cfg=json.loads(raw)
    except Exception:stop('Sai google-services.json')
    if not cfg.get('project_info',{}).get('project_id') or cfg['project_info']['project_id']!=os.environ.get('ABC_FIREBASE_PROJECT'):stop('Sai ABC_FIREBASE_PROJECT')
    if not any(c.get('client_info',{}).get('android_client_info',{}).get('package_name')==android for c in cfg.get('client',[])):stop('Cần mã gói '+android)
    write(file,raw)
if __name__=='__main__':
    if sys.argv[1:]==['ios']:install_ios()
    elif sys.argv[1:]==['android']:install_android()
    else: stop('python3 tool/firebase_config.py ios|android')
    print('Đã cấu hình Firebase cho '+sys.argv[1])

