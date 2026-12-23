#!/usr/bin/env python3
"""Draws the logo of the game: a red helmet that turns into brush strokes, as if it went by at full speed.
Writes docs/icon.png (1024), docs/emblem.png, docs/logo.png, assets/cards/logo.png, mac/icon.iconset and, on the branch windows, win/icon.ico. Everything is drawn here from a few curves; no picture is loaded."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
G = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); N = 1024; S = 2          # drawn twice as big, then made smaller

def curve(*seg, n=40):
    """points, joined by straight lines (x, y) or cubic curves (x1, y1, x2, y2, x, y)"""
    p = [seg[0]]
    for s in seg[1:]:
        if len(s) == 2: p.append(s); continue
        a, b, c, d = p[-1], s[0:2], s[2:4], s[4:6]
        for i in range(1, n + 1):
            t = i / n; u = 1 - t; p.append((u**3*a[0]+3*u*u*t*b[0]+3*u*t*t*c[0]+t**3*d[0], u**3*a[1]+3*u*u*t*b[1]+3*u*t*t*c[1]+t**3*d[1]))
    return p
DX, DY = 14, -2
def mask(points): m = Image.new('L', (N*S, N*S), 0); ImageDraw.Draw(m).polygon([((x+DX)*S, (y+DY)*S) for x, y in points], fill=255); return np.asarray(m, np.float32) / 255
def line(points, w): m = Image.new('L', (N*S, N*S), 0); d = ImageDraw.Draw(m); q = [((x+DX)*S, (y+DY)*S) for x, y in points]; d.line(q, fill=255, width=int(w*S), joint='curve'); return np.asarray(m, np.float32) / 255
def noise(x, y, seed):
    r = np.random.RandomState(seed).rand(256, 256).astype(np.float32); xi, yi = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - xi, y - yi; u, v = u*u*(3-2*u), v*v*(3-2*v); a = lambda i, j: r[(yi+j) & 255, (xi+i) & 255]
    return (a(0,0)*(1-u)+a(1,0)*u)*(1-v)+(a(0,1)*(1-u)+a(1,1)*u)*v
def smooth(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def rgb(h): return np.array([(h >> 16 & 255), (h >> 8 & 255), h & 255], np.float32) / 255

# ---------------------------------------------------------------- the shapes, seen from the right, nose to the right
SHELL = curve((372, 812), (300, 742, 236, 640, 240, 508), (246, 318, 398, 188, 590, 186), (742, 186, 848, 262, 878, 392), (884, 420, 888, 446, 892, 470), (918, 560), (928, 598, 926, 640, 906, 676), (874, 756), (854, 806, 818, 838, 768, 838), (690, 838, 640, 786, 560, 786), (490, 786, 440, 800, 372, 812))
VISOR = curve((520, 440), (536, 398, 572, 378, 622, 376), (884, 392), (892, 430, 896, 452, 900, 478), (914, 540), (918, 566, 902, 584, 876, 586), (640, 592), (580, 592, 546, 566, 532, 520), (524, 494, 514, 466, 520, 440))
GLINT = curve((566, 424), (584, 408, 606, 404, 636, 404), (846, 414), (848, 428), (668, 440), (622, 444, 596, 458, 584, 486), (562, 470, 556, 440, 566, 424))
STRIPE = curve((276, 420), (330, 296, 440, 232, 596, 232), (700, 232, 780, 268, 824, 334), (700, 300, 640, 292, 560, 298), (440, 308, 340, 352, 276, 420))
CHIN = curve((556, 660), (858, 648), (846, 676), (572, 694))
VENT = curve((612, 726), (822, 714), (806, 742), (628, 754))

def helmet(plain=False):
    """red, white and dark layers, each with its own mask; plain = for very small icons: no fine lines"""
    y, x = np.mgrid[0:N*S, 0:N*S].astype(np.float32) / S
    # the dry brush: the further back, the more hairs of the brush leave the shape and run out to the left
    back = smooth(470, 200, x); hair = noise(y*.052+9, x*.0021, 3); fine = noise(y*.16+4, x*.0045, 5); pull = back * np.maximum(0, hair*.75+fine*.35-.40) * 330
    def drag(m):
        ix = np.clip((x + pull) * S, 0, N*S-1).astype(int); return m[np.arange(N*S)[:, None], ix]
    shell = drag(mask(SHELL)); dry = noise(y*.085+31, x*.0062, 7)*.6+noise(y*.31+2, x*.012, 8)*.4; shell = shell * (1 - smooth(.70-.24*back, .76-.20*back, dry) * smooth(520, 330, x) * .96)
    v = mask(VISOR); g = mask(GLINT); s = drag(mask(STRIPE)) * shell; c = mask(CHIN); w = mask(VENT)
    return shell, v, g, s, (c*0 if plain else c), (w*0 if plain else w), x, y

def picture(size=N, plain=False, tile=True):
    shell, v, g, s, c, w, x, y = helmet(plain); H = N*S; img = np.zeros((H, H, 4), np.float32)
    def lay(m, col, a=1.):
        m = (m*a)[..., None]; col = col if isinstance(col, np.ndarray) and col.ndim == 3 else np.broadcast_to(col, (H, H, 3)); oa = img[..., 3:]; na = m + oa*(1-m); img[..., :3] = np.where(na > 1e-6, (col*m + img[..., :3]*oa*(1-m)) / np.maximum(na, 1e-6), 0); img[..., 3:] = na
    if tile:
        t = Image.new('L', (H, H), 0); ImageDraw.Draw(t).rounded_rectangle((40*S, 40*S, 984*S, 984*S), 212*S, fill=255); t = np.asarray(t, np.float32) / 255; k = np.clip((y-40)/944, 0, 1)[..., None]; base = rgb(0x322A25)*(1-k)+rgb(0x0B0A09)*k; glow = np.exp(-(((x-640)/420)**2+((y-470)/330)**2))[..., None]*.55; lay(t, base+(rgb(0x8A1A10)-base)*glow)
        i = Image.new('L', (H, H), 0); ImageDraw.Draw(i).rounded_rectangle((44*S, 44*S, 980*S, 980*S), 208*S, outline=255, width=5*S); lay(np.asarray(i, np.float32)/255, rgb(0xFFFFFF), .10)
    k = np.clip((y-190)/620, 0, 1)[..., None]; red = rgb(0xFF3A26)*(1-k)+rgb(0xB90F09)*k; red = red + (rgb(0xFF7A5E)-red) * (np.exp(-(((x-520)/250)**2+((y-250)/80)**2))[..., None]*.45); lay(shell, red)
    lay(s, rgb(0xFFFFFF), .96); edge = line(VISOR+VISOR[:2], 24 if plain else 17); lay(np.maximum(0, edge-v)*np.minimum(1, shell*3), rgb(0x3A0504), .95)
    lay(v, rgb(0x16181D)*(1-k)+rgb(0x050608)*k); lay(g, rgb(0xFFFFFF)*.96, .92 if plain else .88); lay(c, rgb(0x5E0805), .95); lay(w, rgb(0x5E0805), .95)
    if tile: img[..., 3] *= t
    im = Image.fromarray((np.clip(img, 0, 1)*255+.5).astype(np.uint8), 'RGBA'); a = np.asarray(im, np.float32)/255; a[..., :3] *= a[..., 3:]; small = [np.asarray(Image.fromarray(a[..., q]).resize((size, size), Image.LANCZOS)) for q in range(4)]; al = np.clip(small[3], 0, 1); return Image.fromarray((np.clip(np.stack([np.where(al > 1e-4, small[q]/np.maximum(al, 1e-4), 0) for q in range(3)]+[al], -1), 0, 1)*255+.5).astype(np.uint8), 'RGBA')

def wordmark(file='build/wordmark.png'):
    """the painted name, as the game itself draws it (WORDMARK=build/wordmark.png HitAndRide.exe --shot x.png --script "#")"""
    m = np.asarray(Image.open(file).convert('RGBA'), np.float32)/255; r, g, b = m[..., 0], m[..., 1], m[..., 2]; al = np.maximum(r, g); c = np.stack([(1*r*(1-g)+q*g)*b/np.maximum(al, 1e-4) for q in rgb(0xEE1810)], -1); im = Image.fromarray((np.clip(np.concatenate([c, al[..., None]], -1), 0, 1)*255+.5).astype(np.uint8), 'RGBA'); return im.crop(im.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())
def fit(im, w): return im.resize((w, int(im.height*w/im.width)), Image.LANCZOS)
def full(ink=False):
    """emblem and name side by side, for the README and the installers; ink = on something light"""
    e = Image.open('docs/emblem.png'); e = fit(e.crop(e.getbbox()), 620); w = fit(wordmark(), 1180); im = Image.new('RGBA', (620+40+1180, max(e.height, w.height)+20)); im.alpha_composite(e, (0, (im.height-e.height)//2)); im.alpha_composite(w, (660, (im.height-w.height)//2)); return im
def setup_picture(photo, out, size=(1920, 1200), box=(0, 190, 1256, 975)):
    """the picture behind the installer: a view from the game, dark on the left where the writing goes"""
    p = np.asarray(Image.open(photo).convert('RGB').crop(box).resize(size, Image.LANCZOS), np.float32)/255; y, x = np.mgrid[0:size[1], 0:size[0]].astype(np.float32); x /= size[0]; y /= size[1]; k = np.clip(1-smooth(.18, .74, x)*.92, 0, 1)*.93; k = np.maximum(k, smooth(.70, 1.0, y)*.80)[..., None]; im = Image.fromarray(((p*(1-k)+rgb(0x0E0C0B)*k)*255+.5).astype(np.uint8)).convert('RGBA'); im.alpha_composite(fit(full(), 1010), (92, 84)); im.convert('RGB').save(out, quality=90, optimize=True)

if __name__ == '__main__':
    os.chdir(G); big = picture(); big.save('docs/icon.png', optimize=True); plain = picture(plain=True); bare = picture(tile=False); bare.save('docs/emblem.png', optimize=True); page = Image.new('RGBA', (1024, 640)); cut = bare.crop(bare.getbbox()); k = min(1000/cut.width, 620/cut.height); cut = cut.resize((int(cut.width*k), int(cut.height*k)), Image.LANCZOS); page.paste(cut, ((1024-cut.width)//2, (640-cut.height)//2)); page.save('assets/cards/logo.png', optimize=True)          # for the loading page
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]; pics = [(plain if n < 48 else big).resize((n, n), Image.LANCZOS) for n in sizes]; os.path.isdir('win') and pics[-1].save('win/icon.ico', format='ICO', sizes=[(n, n) for n in sizes], append_images=pics[:-1])
    os.makedirs('mac/icon.iconset', exist_ok=True)
    for n in (16, 32, 128, 256, 512):
        for k in (1, 2): (plain if n*k < 48 else big).resize((n*k, n*k), Image.LANCZOS).save(f'mac/icon.iconset/icon_{n}x{n}{"@2x" if k == 2 else ""}.png')
    if os.path.exists('build/wordmark.png'): full().save('docs/logo.png', optimize=True)
    if len(sys.argv) > 1: setup_picture(sys.argv[1], 'win/installer/back.jpg')          # a picture 1920 x 1080 from the recorder
