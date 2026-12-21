"""Refresh the standalone edition's text while preserving its embedded media."""
from pathlib import Path
import re

WEB = Path(__file__).resolve().parents[1] / 'Source' / 'Web' / 'browser'


def refresh_browser(source: bytes | str | Path) -> bytes:
    html = source if isinstance(source, bytes) else Path(source).read_bytes()

    def embedded(left, right):
        start = html.index(left) + len(left)
        return html[start:html.index(right, start)]

    config = embedded(b'const CONFIG=', b';\nconst SOUNDS=')
    config, count = re.subn(rb'("id":"lantern","name":)"[^"]*"',
                            rb'\1"Red Processional Lantern"', config)
    if count != 1:
        raise ValueError('Expected one lantern entry in the journal')
    fields = {
        b'LICENSE': embedded(b'<!-- ', b' -->'),
        b'FONT': embedded(b"src:url('", b"') format('truetype')"),
        b'CONFIG': config,
        b'SOUND': embedded(b'const SOUNDS=', b';\n// The original game'),
        b'THEME': (WEB / 'theme.css').read_bytes(),
        b'ENGINE': (WEB / 'progress.js').read_bytes(),
        b'UI': (WEB / 'play.js').read_bytes(),
    }
    return re.sub(rb'%%([A-Z]+)%%', lambda m: fields[m[1]], (WEB / 'view.html').read_bytes())


if __name__ == '__main__':
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    args.destination.write_bytes(refresh_browser(args.source))
