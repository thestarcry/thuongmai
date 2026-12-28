#!/usr/bin/env python3
"""Tạo liên kết tên miền Android & Apple bằng chứng thư của chính bạn."""
from argparse import ArgumentParser
import json
from pathlib import Path
import re

cli = ArgumentParser(description=__doc__)
cli.add_argument('--sha256', action='append', required=True, help='SHA-256 chứng thư Android, có thể lặp lại')
cli.add_argument('--team', required=True, help='Apple Application Identifier Prefix, thường là Team ID')
args = cli.parse_args()
team = args.team.strip().upper()
if not re.fullmatch(r'[A-Z0-9]{10}', team):
    cli.error('Apple App ID prefix phải gồm 10 chữ số hoặc chữ cái.')
certs = []
for fingerprint in args.sha256:
    mark = re.sub(r'[:\s]', '', fingerprint).upper()
    if not re.fullmatch('[0-9A-F]{64}', mark):
        cli.error('SHA-256 phải có đúng 32 byte hex.')
    certs.append(':'.join(mark[i:i+2] for i in range(0, 64, 2)))
root = Path(__file__).resolve().parents[1]
src = root/'website'/'.well-known'
out = root/'deploy'/'.well-known'
out.mkdir(exist_ok=True, parents=True)
for name in ['assetlinks.json','apple-app-site-association']:
    raw = (src/name).read_text(encoding='utf-8')
    doc = json.loads(raw.replace('REPLACE_TEAM_ID',team))
    if name == 'assetlinks.json':
        doc[0]['target']['sha256_cert_fingerprints'] = list(dict.fromkeys(certs))
    data = json.dumps(doc, indent=2, ensure_ascii=False)
    if 'REPLACE_' in data: cli.error('Còn trường chưa thay')
    (out/name).write_text(data+'\n',encoding='utf-8')
    print(out/name)
