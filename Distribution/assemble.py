"""Verify each file before joining any split game assets."""
import json,hashlib,pathlib,shutil,sys
from pathlib import Path
base=Path(__file__).resolve().parent
root=base.parent
for row in json.loads((base/'files.json').read_text()):
    target=root/row['path']
    assert target.resolve().is_relative_to(root)
    pieces=sorted((base/'Parts').glob(row['prefix']+'.part*'))
    if pieces:
        temp=base/'staging'
        with temp.open('wb') as output:
            for part in pieces:
                with part.open('rb') as f:shutil.copyfileobj(f,output)
        if hashlib.sha256(temp.read_bytes()).hexdigest()!=row['sha256']:raise ValueError(row['path'])
        target.parent.mkdir(exist_ok=True,parents=True)
        temp.replace(target)
        for part in pieces:part.unlink()
    if hashlib.sha256(target.read_bytes()).hexdigest()!=row['sha256']:raise ValueError(row['path'])
    print('Verified',row['path'])
if '--release' in sys.argv:
    out=root/'release'
    out.mkdir(exist_ok=True)
    shutil.copyfile(root/'Browser/Reconsecration.html',out/'Reconsecration.html')
