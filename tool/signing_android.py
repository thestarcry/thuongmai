"""Prepare only the short-lived release keystore settings provided by Codemagic."""
from pathlib import Path
import os
p=Path(__file__).resolve().parents[1]/'android/key.properties'
if p.exists(): raise SystemExit("key.properties đã tồn tại. Kiểm tra bản clone.")
def prop(name):
    raw=os.environ.get(name)
    if not raw or '\n' in raw or '\r' in raw:raise SystemExit('Kiểm tra biến '+name)
    return raw.replace('\\','\\\\').replace(' ','\\ ')
pairs={'storeFile':'CM_KEYSTORE_PATH','storePassword':'CM_KEYSTORE_PASSWORD','keyAlias':'CM_KEY_ALIAS','keyPassword':'CM_KEY_PASSWORD'}
text=''.join(k+'='+prop(v)+'\n' for k,v in pairs.items())
os.umask(0o077)
with p.open('x') as f:f.write(text)

