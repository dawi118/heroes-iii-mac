#!/usr/bin/env python3
"""Check the source allowlist, privacy and online Markdown links."""
from pathlib import Path
import re,sys,os,posixpath
root=Path(sys.argv[1])
files=(root/'PACKAGE_FILES.txt').read_text().splitlines()
assert len(files)==len(set(files))
for name in files:
    relative=Path(name)
    assert name and not relative.is_absolute() and '..' not in relative.parts,name
    assert len(relative.parts)==1 or (len(relative.parts)==2 and relative.parts[0]=='docs'),name
    assert not name.endswith('.html'),name+' offline HTML is not deployed'
    assert (root/relative).is_file() and not (root/relative).is_symlink(),name
    for parent in relative.parents:assert not (root/parent).is_symlink(),name+' linked source parent'
    assert root.resolve() in (root/relative).resolve().parents,name
    if relative.suffix in {'.swift','.md','.sh','.py'}:
        text=(root/name).read_text()
        assert not re.search('Cross'+'Over|Code'+'Weavers|--cx-'+'app|cx'+'bottle',text,re.I),name
        assert all(line.rstrip()==line for line in text.splitlines()),name+' trailing whitespace'
        private_patterns=[r"/"+r"Users/[^\s\"'<>]+",r"/"+r"Volumes/[^\s\"'<>]+",r"file:"+r"/+",r"MacBook[A-Za-z]*[0-9]+,[0-9]+",r"(?:[0-9]{1,3}\.){3}[0-9]{1,3}"]
        assert not any(re.search(pattern,text,re.I) for pattern in private_patterns),name+' contains private paths or machine identifiers'
        for forbidden in os.environ.get('HEROES_PRIVACY_DENY','').split('|'):
            if forbidden:assert forbidden.lower() not in text.lower(),name+' contains a private fingerprint'

def heading_ids(text):
    ids=set();counts={};fenced=False
    for line in text.splitlines():
        if re.match(r'^\s*(```|~~~)',line):fenced=not fenced;continue
        if fenced:continue
        match=re.match(r'^#{1,6}\s+(.+?)(?:\s+#+)?$',line)
        if not match:continue
        label=re.sub(r'<[^>]*>','',match[1]).lower()
        slug=re.sub(r'[^\w\- ]','',label).replace(' ','-')
        count=counts.get(slug,0);counts[slug]=count+1
        ids.add(slug if count==0 else slug+'-'+str(count))
    return ids

pages={name:heading_ids((root/name).read_text()) for name in files if name.endswith('.md')}
for name in pages:
    for link in re.findall(r'(?<!!)\[[^\]]*\]\(([^)]+)\)',(root/name).read_text()):
        if re.match(r'^[a-zA-Z]+:',link):continue
        destination,_,anchor=link.partition('#')
        file=posixpath.normpath(posixpath.join(posixpath.dirname(name),destination)) if destination else name
        assert file in files and (root/file).is_file(),(name,link,'missing online target')
        if anchor and file in pages:assert anchor in pages[file],(name,link,'missing online anchor')
print('PASS: source allowlist, privacy, whitespace and online Markdown links/anchors; no HTML help')
