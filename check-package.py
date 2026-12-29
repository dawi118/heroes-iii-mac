#!/usr/bin/env python3
"""Check release source allowlist, active runtime references and offline links."""
from pathlib import Path
from html.parser import HTMLParser
import re,sys,os
root=Path(sys.argv[1])
files=(root/'PACKAGE_FILES.txt').read_text().splitlines()
assert len(files)==len(set(files))
for name in files:
    assert name and Path(name).name==name and (root/name).is_file(),name
    if Path(name).suffix in {'.swift','.md','.html','.sh','.py'}:
        text=(root/name).read_text()
        assert not re.search('Cross'+'Over|Code'+'Weavers|--cx-'+'app|cx'+'bottle',text,re.I),name
        assert all(line.rstrip()==line for line in text.splitlines()),name+' trailing whitespace'
        private_patterns=[r"/"+r"Users/[^\s\"'<>]+",r"/"+r"Volumes/[^\s\"'<>]+",r"file:"+r"/+",r"MacBook[A-Za-z]*[0-9]+,[0-9]+",r"(?:[0-9]{1,3}\.){3}[0-9]{1,3}"]
        assert not any(re.search(pattern,text,re.I) for pattern in private_patterns),name+' contains private paths or machine identifiers'
        for forbidden in os.environ.get('HEROES_PRIVACY_DENY','').split('|'):
            if forbidden:assert forbidden.lower() not in text.lower(),name+' contains a private fingerprint'

class Links(HTMLParser):
    def __init__(self):super().__init__();self.links=[];self.ids=set()
    def handle_starttag(self,tag,attrs):
        d=dict(attrs)
        if 'id' in d:self.ids.add(d['id'])
        if tag=='a' and 'href' in d:self.links.append(d['href'])
pages={}
for name in files:
    if name.endswith('.html'):
        p=Links();p.feed((root/name).read_text());pages[name]=p
for name,page in pages.items():
    for link in page.links:
        if re.match(r'^[a-zA-Z]+:',link):continue
        file,_,anchor=link.partition('#');file=file or name
        assert (root/file).is_file(),(name,link)
        if anchor and file in pages:assert anchor in pages[file].ids,(name,link,'missing anchor')
print('PASS: explicit source allowlist, active runtime-reference scan, whitespace and offline HTML links/anchors')
