"""Gera windows/my-gui.ico a partir de my-gui/my-gui.svg (uso do mantenedor; o .ico já vai no repositório).

Uso:  python windows\\make_ico.py
Renderiza o SVG em cada tamanho com o Chrome (ou Edge) headless e junta os PNGs num .ico.
"""
import os, shutil, struct, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SVG = os.path.join(ROOT, 'my-gui', 'my-gui.svg')
OUT = os.path.join(ROOT, 'windows', 'my-gui.ico')
SIZES = (16, 20, 24, 32, 40, 48, 64, 256)


def browser():
    for env, sub in (('ProgramFiles', r'Google\Chrome\Application\chrome.exe'),
                     ('ProgramFiles(x86)', r'Google\Chrome\Application\chrome.exe'),
                     ('LOCALAPPDATA', r'Google\Chrome\Application\chrome.exe'),
                     ('ProgramFiles(x86)', r'Microsoft\Edge\Application\msedge.exe'),
                     ('ProgramFiles', r'Microsoft\Edge\Application\msedge.exe')):
        p = os.path.join(os.environ.get(env, ''), sub)
        if os.path.isfile(p):
            return p
    sys.exit('Chrome/Edge não encontrado')


def render(exe, tmp, size):
    html = os.path.join(tmp, f'{size}.html')
    png = os.path.join(tmp, f'{size}.png')
    with open(html, 'w', encoding='utf-8') as f:
        f.write('<!doctype html><html><body style="margin:0;background:transparent">'
                f'<img src="my-gui.svg" width="{size}" height="{size}" style="display:block"></body></html>')
    subprocess.run([exe, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run',
                    f'--user-data-dir={os.path.join(tmp, "profile")}', '--default-background-color=00000000',
                    f'--window-size={size},{size}', f'--screenshot={png}', 'file:///' + html.replace('\\', '/')],
                   check=True, capture_output=True, timeout=60)
    data = open(png, 'rb').read()
    w, h = struct.unpack('>II', data[16:24])
    if (w, h) != (size, size):
        sys.exit(f'PNG de {size}px saiu com {w}x{h}')
    return data


def main():
    exe = browser()
    with tempfile.TemporaryDirectory() as tmp:
        shutil.copy(SVG, os.path.join(tmp, 'my-gui.svg'))
        pngs = [(s, render(exe, tmp, s)) for s in SIZES]
    head = struct.pack('<HHH', 0, 1, len(pngs))
    offset = len(head) + 16 * len(pngs)
    entries, blobs = b'', b''
    for size, data in pngs:
        dim = 0 if size >= 256 else size
        entries += struct.pack('<BBBBHHII', dim, dim, 0, 0, 1, 32, len(data), offset + len(blobs))
        blobs += data
    with open(OUT, 'wb') as f:
        f.write(head + entries + blobs)
    print('gravado', OUT, f'({len(head + entries + blobs)} bytes)')


if __name__ == '__main__':
    main()
