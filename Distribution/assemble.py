"""Verify the three transfer archives, stage game files and build GitHub downloads."""
from pathlib import Path, PurePosixPath
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED
import hashlib
import json
import shutil
import sys

base = Path(__file__).resolve().parent
root = base.parent
parts = base / 'Parts'
release = root / 'release'


def digest(path):
    with path.open('rb') as src:
        return hashlib.file_digest(src, 'sha256').hexdigest()


def join(spec, temp):
    name = spec['prefix']
    target = temp / (name + '.zip')
    with target.open('wb') as archive:
        for i in range(spec['count']):
            with (parts / f'{name}.part{i:03d}').open('rb') as src:
                shutil.copyfileobj(src, archive)
    if target.stat().st_size != spec['size'] or digest(target) != spec['sha256']:
        raise ValueError(f'Invalid {name} transfer')
    print('Verified', target.name, spec['size'], flush=True)
    return target


def validate(archive):
    for item in archive.namelist():
        p = PurePosixPath(item)
        if not p.parts or p.is_absolute() or '..' in p.parts or chr(92) in item:
            raise ValueError(item)
        if p.parts[0] in {'.github', '.git', 'Distribution', 'release'}:
            raise ValueError(item)
        if not (root / p).resolve().is_relative_to(root):
            raise ValueError(item)
    bad = archive.testzip()
    if bad:
        raise ValueError(bad)


def package(windows, sources):
    release.mkdir(exist_ok=True)
    standalone = release / 'Reconsecration-Windows.zip'
    shutil.copyfile(windows, standalone)
    full = release / 'Reconsecration-Project.zip'
    with ZipFile(full, 'w', ZIP_DEFLATED, compresslevel=5) as out:
        for item in sorted(sources | {'Browser/Reconsecration.html'}):
            out.write(root / item, 'Reconsecration/' + item)
        out.writestr('Reconsecration/Windows/.gdignore', '')
        with ZipFile(windows) as code:
            for item in code.namelist():
                with code.open(item) as src, out.open('Reconsecration/Windows/' + item, 'w') as dest:
                    shutil.copyfileobj(src, dest)
    with ZipFile(full) as check:
        if check.testzip():
            raise ValueError('Corrupt project archive')
    (release / 'SHA256SUMS.txt').write_text(''.join(
        f'{digest(p)}  {p.name}\n' for p in (standalone, full)
    ), encoding='utf-8')


def main():
    data = json.loads((base / 'files.json').read_text(encoding='utf-8'))
    if digest(root / 'Browser/Reconsecration.html') != data['browser_sha256']:
        raise ValueError('Earlier browser release has changed')
    if not parts.is_dir():
        print('This checkout already contains the assembled game.')
        return
    with TemporaryDirectory() as tmp:
        archives = {s['prefix']: join(s, Path(tmp)) for s in data['archives']}
        sources = set()
        for path in archives.values():
            with ZipFile(path) as archive:
                validate(archive)
        for key in ['source', 'models']:
            with ZipFile(archives[key]) as archive:
                sources.update(archive.namelist())
                archive.extractall(root)
        if '--release' in sys.argv:
            package(archives['windows'], sources)
        for spec in data['archives']:
            for i in range(spec['count']):
                (parts / f"{spec['prefix']}.part{i:03d}").unlink()
        print('Assembled', len(sources), 'project files.')


if __name__ == '__main__':
    main()
