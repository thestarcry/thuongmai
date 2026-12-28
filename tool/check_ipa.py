"""Check signing and Firebase in an exported IPA on macOS before upload."""
import zipfile, glob, tempfile, pathlib, subprocess, plistlib, os
files=glob.glob('build/ios/ipa/*.ipa')
if len(files)!=1:raise SystemExit('Cần đúng một IPA')
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(['ditto','-x','-k',files[0],tmp],check=True)
    app,=list(pathlib.Path(tmp,'Payload').glob('*.app'))
    def plist(filename):return plistlib.loads((app/filename).read_bytes())
    info=plist('Info.plist')
    scenes = info.get('UIApplicationSceneManifest', {}).get('UISceneConfigurations', {}).get('UIWindowSceneSessionRoleApplication', [])
    if not scenes or scenes[0].get('UISceneDelegateClassName') != 'FlutterSceneDelegate' or scenes[0].get('UISceneStoryboardFile') != 'Main':
        raise SystemExit('IPA thiếu cấu hình UIScene cho ABC Trips. Dừng tải lên.')
    if not any(app.rglob('Main.storyboardc')):
        raise SystemExit('IPA thiếu Main.storyboardc')
    print('UIScene OK, build', info['CFBundleVersion'])
    fb=plist('GoogleService-Info.plist')
    if info['CFBundleIdentifier']!='com.abc.trips' or fb['BUNDLE_ID']!=info['CFBundleIdentifier'] or fb['PROJECT_ID']!=os.environ['ABC_FIREBASE_PROJECT']:
        raise SystemExit('Sai cấu hình Firebase hoặc Bundle ID')
    subprocess.run(['codesign','--verify','--deep','--strict',str(app)],check=True)
    ent=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',str(app)]))
    if ent.get('aps-environment')!='production':raise SystemExit('Thiếu APNs production trên IPA')
    if 'applinks:abc.vn' not in ent.get('com.apple.developer.associated-domains',[]):raise SystemExit('Thiếu applinks:abc.vn')
    print('Đã kiểm tra chữ ký, dịch vụ Firebase và hai quyền phân phối cho',info['CFBundleShortVersionString'],info['CFBundleVersion'])

