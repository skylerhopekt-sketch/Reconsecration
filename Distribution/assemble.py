"""Package the tested Windows build and the tracked project for the same release."""
from hashlib import file_digest
from refresh_browser import refresh_browser
from pathlib import Path
from shutil import copyfileobj
from subprocess import check_output
from zipfile import ZipFile, ZIP_DEFLATED
import os
import struct
import sys

BASE = Path(__file__).resolve().parent
ROOT = BASE.parent
OUT = ROOT / 'release'


def digest(path):
    with path.open('rb') as src:
        return file_digest(src, 'sha256').hexdigest()


def check_exe(exe):
    with exe.open('rb') as src:
        if src.read(2) != b'MZ':
            raise ValueError('Windows executable missing')
        src.seek(60)
        offset, = struct.unpack('<I', src.read(4))
        src.seek(offset)
        if src.read(6) != b'PE\x00\x00\x64\x86':
            raise ValueError('Expected an x86-64 executable')
        src.seek(-12, os.SEEK_END)
        count, marker = struct.unpack('<Q4s', src.read(12))
        src.seek(-12-count, os.SEEK_END)
        if marker != b'GDPC' or src.read(4) != b'GDPC':
            raise ValueError('Embedded Godot pack missing')


def sources():
    files = check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\x00')
    for item in files:
        if item and not item.startswith(('Distribution/', '.github/')):
            yield item


def main(exe):
    check_exe(exe)
    OUT.mkdir(exist_ok=True)
    windows = OUT / 'Reconsecration-Windows.zip'
    full = OUT / 'Reconsecration-Project.zip'
    version = (BASE / 'version.txt').read_text().strip()
    setting = f'config/version="{version.removeprefix("v")}"'
    if setting not in (ROOT / "project.godot").read_text(encoding="utf-8").splitlines():
        raise ValueError("The game version and release tag disagree")
    welcome = (BASE / 'Start-Here.txt').read_text(encoding='utf-8').replace('@VERSION@', version)
    with ZipFile(windows, 'w', ZIP_DEFLATED, compresslevel=6) as archive:
        archive.write(exe, 'Reconsecration.exe')
        archive.writestr('Start-Here.txt', welcome)
        for info in sorted((ROOT / 'Licenses').glob('*.txt')):
            archive.write(info, 'Licenses/' + info.name)
    html = OUT / "Reconsecration.html"
    html.write_bytes(refresh_browser(ROOT / "Source/Web/embedded.archive"))
    with ZipFile(full, 'w', ZIP_DEFLATED, compresslevel=5) as archive:
        for item in sources():
            if item == 'Source/Web/embedded.archive':
                archive.write(html, 'Reconsecration/Browser/Reconsecration.html')
            else:
                archive.write(ROOT / item, 'Reconsecration/' + item)
        archive.writestr('Reconsecration/Windows/.gdignore', '')
        with ZipFile(windows) as built:
            for item in built.namelist():
                with built.open(item) as src, archive.open('Reconsecration/Windows/' + item, 'w') as dest:
                    copyfileobj(src, dest)
    for path in (windows, full, html):
        if path == html:
            continue
        with ZipFile(path) as archive:
            if archive.testzip():
                raise ValueError('Invalid archive ' + path.name)
            print('Verified', path.name, path.stat().st_size)
    (OUT / 'SHA256SUMS.txt').write_text(''.join(
        f'{digest(path)}  {path.name}\n' for path in (windows, full, html)
    ), encoding='utf-8')


if __name__ == '__main__':
    main(Path(sys.argv[1]))
