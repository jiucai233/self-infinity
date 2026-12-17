# Draws the app icon (the life tree as a constellation, same as docs/store/store.html) for
# Android, iOS and Web. Needs rsvg-convert (brew install librsvg) and Pillow.
#   backend/.venv/bin/python scripts/make_icons.py
import io, json, os, subprocess
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, 'app')
BG = '#1A1A19'

# 120x120 design units, centre star at (60, 62). {sw} is the edge width.
GLYPH = """<g stroke="#8E8E87" stroke-width="{sw}" fill="none" opacity=".8"><path d="M60 62L34 42M60 62L88 38M60 62L40 90M60 62L86 86M34 42L22 58M88 38L98 54"/></g>
<g fill="#8E8E87"><circle cx="34" cy="42" r="3.4"/><circle cx="22" cy="58" r="2.6"/><circle cx="98" cy="54" r="2.6"/><circle cx="40" cy="90" r="3"/></g>
<circle cx="88" cy="38" r="13" fill="#F0B23E" opacity=".22"/><circle cx="88" cy="38" r="6.5" fill="#F0B23E"/><circle cx="86" cy="86" r="10" fill="#F0B23E" opacity=".2"/><circle cx="86" cy="86" r="5" fill="#F0B23E"/>
<path d="M60 48l3.4 10.6L74 62l-10.6 3.4L60 76l-3.4-10.6L46 62l10.6-3.4z" fill="#EEEEE9"/>"""


def svg(px, *, pad=0, rx=0, bg=True):
    """pad: extra design units around the 120 box. rx: corner radius (0 = full square)."""
    # At favicon sizes a 1.6-unit edge is under half a pixel; keep it at least ~0.9 px.
    sw = max(1.6, 0.9 * (120 + 2 * pad) / px)
    v = 120 + 2 * pad
    back = f'<rect x="{-pad}" y="{-pad}" width="{v}" height="{v}" rx="{rx}" fill="{BG}"/>' if bg else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-pad} {-pad} {v} {v}" width="{px}" height="{px}">'
            f'{back}{GLYPH.format(sw=sw)}</svg>')


def render(px, opaque=False, **kw):
    png = subprocess.run(['rsvg-convert', '-w', str(px), '-h', str(px)], input=svg(px, **kw).encode(),
                         capture_output=True, check=True).stdout
    im = Image.open(io.BytesIO(png)).convert('RGBA')
    if opaque:
        flat = Image.new('RGB', im.size, BG)
        flat.paste(im, mask=im.getchannel('A'))
        return flat
    return im


def save(im, *path):
    p = os.path.join(*path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p, optimize=True)
    print(os.path.relpath(p, ROOT), f'{im.width}x{im.height}', im.mode)


# Android: legacy square icon, and an adaptive icon whose foreground keeps the glyph inside the
# 66 dp safe circle (120 units -> 72 dp of the 108 dp layer, so 30 units of padding each side).
res = os.path.join(APP, 'android/app/src/main/res')
for d, s in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
    save(render(int(48 * s), rx=28), res, f'mipmap-{d}', 'ic_launcher.png')
    save(render(int(108 * s), pad=30, bg=False), res, f'mipmap-{d}', 'ic_launcher_foreground.png')
os.makedirs(os.path.join(res, 'values'), exist_ok=True)
with open(os.path.join(res, 'values/ic_launcher_background.xml'), 'w') as f:
    f.write(f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">{BG}</color>\n</resources>\n')
os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
with open(os.path.join(res, 'mipmap-anydpi-v26/ic_launcher.xml'), 'w') as f:
    f.write('<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background"/>\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            '</adaptive-icon>\n')

# iOS: full square, no alpha (the system rounds the corners).
ios = os.path.join(APP, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
for img in json.load(open(os.path.join(ios, 'Contents.json')))['images']:
    px = round(float(img['size'].split('x')[0]) * int(img['scale'][0]))
    save(render(px, opaque=True), ios, img['filename'])

# Web: rounded icons, and maskable ones that fill the square with the glyph in the 80% safe circle.
web = os.path.join(APP, 'web')
save(render(32, rx=28), web, 'favicon.png')
for px in (192, 512):
    save(render(px, rx=28), web, 'icons', f'Icon-{px}.png')
    save(render(px, pad=6, opaque=True), web, 'icons', f'Icon-maskable-{px}.png')
