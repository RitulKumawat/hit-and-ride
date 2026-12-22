#!/usr/bin/env python3
"""Writes ../CREDITS.md. Author, licence and link are read out of the model files themselves."""
import json,os,struct,re
G=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); M=G+'/assets/models/'
USE=[('BACKTALK (street bike)','bike_naked/bike_naked.glb'),('ICEPICK (sports bike)','bikes/sport.glb'),('HEARSE (cruiser) and the police bike','bikes/cruiser.glb'),('SCAPEGOAT (scrambler)','bikes/scrambler.glb'),('NINETEEN (flat track bike)','bikes/nineteen.glb'),
 ("The riders' bodies",'rider.glb'),('The helmet','helmet.glb'),
 ('Traffic: sedan','cars/sedan.glb'),('Traffic: station wagon','cars/wagon.glb'),('Traffic: compact car','cars/compact.glb'),('Traffic: pickup','cars/pickup.glb'),('Traffic: light truck','cars/boxtruck.glb'),('Traffic: taxi','cars/taxi.glb'),('Traffic: bus, van and more','cars/civil.glb')]
def meta(f):
    b=open(M+f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; return json.loads(b[20:20+n]).get('asset',{}).get('extras',{})
rows=[]; plain=[]
for what,f in USE:
    e=meta(f); a=re.sub(r'\s*\(.*','',e.get('author','?')); t=e.get('title','?'); u=e.get('source','?'); assert 'CC-BY-4.0' in e.get('license',''),(f,e)
    rows.append(f'| {what} | {t} | {a} | {u} |'); plain.append(f'"{t}" by {a}')
src=open(G+'/fetch_assets.py').read(); ns={}; exec(src[src.index('SKY='):src.index('FONT=')],ns)
used=''.join(open(f'{G}/src/{f}',errors='ignore').read() for f in os.listdir(G+'/src') if os.path.isfile(f'{G}/src/{f}'))
have=lambda L:', '.join(x for x in L if x in used)
open(os.path.dirname(G)+'/CREDITS.md','w').write(f'''# Credits: what we did not make

Written by `game/tools/credits.py` from the information inside the model files. The attribution part must be in the YouTube description when the video goes out.

## Models, Creative Commons Attribution 4.0 (credit is required)
| In the game | Model | Author | Link |
|---|---|---|---|
{chr(10).join(rows)}

We changed them: cut the bikes into body, steering and wheels and gave them our own colours and names, dressed the body in leathers with a shader, resized the helmet, made the pictures on the cars smaller, added lamps, panniers and a siren mast to the police bike.

### Ready to paste into a description
3D models (CC BY 4.0, changed by us), all from Sketchfab: {'; '.join(plain)}.

## Poly Haven (CC0: no credit required, but fair to mention): https://polyhaven.com
- Skies: {have(ns['SKY'])}
- Ground, rock, walls: {have(ns['TEX'])}
- Plants, rocks and street furniture: {have(ns['MOD'])}

## Typefaces (SIL Open Font License)
Barlow Condensed (menus and the race display), Bungee, Monoton and Pacifico (shop and neon signs).

## Code
stb (public domain) and cgltf (MIT) read picture and model files; meshoptimizer (MIT) makes lighter copies of the models. Metal, MetalFX and the sound output are Apple's and part of macOS; MetalFX does the edge smoothing and the upscaling. Everything else in `game/src` was written for this project. All music and all sound effects are calculated by our own code; there are no recordings in the game.
''')
print(open(os.path.dirname(G)+'/CREDITS.md').read())
