#!/usr/bin/env python3
"""Regenerate offline guides from Markdown (Python Markdown required by authors)."""
from pathlib import Path
import re
import markdown
root = Path(__file__).resolve().parent
for name in ['README', 'INSTALL', 'MODDING', 'TESTING', 'ARTWORK']:
    source = root / (name + '.md')
    if not source.exists():
        continue
    body = markdown.markdown(source.read_text(), extensions=['tables', 'fenced_code', 'toc'])
    body = re.sub(r'href="([A-Z_]+)\.md([#"][^"]*)', r'href="\1.html\2', body)
    style = 'body{font:17px/1.6 system-ui,sans-serif;max-width:920px;margin:40px auto;padding:0 24px;color:#192132;background:#faf9f5}a{color:#17589a}table{border-collapse:collapse;display:block;overflow:auto}td,th{border:1px solid #bbb;padding:8px}pre{overflow:auto;background:#eee;padding:12px}code{overflow-wrap:anywhere}h1,h2,h3{line-height:1.3}'
    html = '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Heroes III for Mac · '+name+'</title><style>'+style+'</style></head><body><p><a href="START_HERE.html">Start here</a></p>'+body+'</body></html>\n'
    (root/(name+'.html')).write_text(html)
