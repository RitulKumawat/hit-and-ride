#!/usr/bin/env python3
"""Downloads every outside asset the game uses. All free to use; see ../CREDITS.md."""
import json,os,sys,urllib.request,concurrent.futures as cf
G=os.path.dirname(os.path.abspath(__file__)); H={'User-Agent':'game-asset-fetch/1.0'}
SKY=['kloppenheim_06_puresky','industrial_sunset_02_puresky','wasteland_clouds_puresky','kloofendal_48d_partly_cloudy_puresky','table_mountain_1_puresky','qwantani_moon_noon_puresky']
TEX=['asphalt_02','withered_grass','rocky_trail','rock_face_03','red_sand','cracked_red_ground','cliff_side','forrest_ground_01','forest_ground_04','rock_08','rock_face_04','snow_02','concrete_pavement','concrete_floor_worn_001']+['brick_wall_006','painted_plaster_wall','concrete_wall_008','beige_wall_001']
MOD={'searsia_lucida':'1k','searsia_burchellii':'1k','fir_sapling_medium':'2k','quiver_tree_01':'1k','quiver_tree_02':'1k','wild_rooibos_bush':'1k','namaqualand_boulder_02':'1k','namaqualand_boulder_04':'2k','namaqualand_cliff_01':'2k','namaqualand_cliff_02':'2k','rock_moss_set_01':'1k',
     # the city
     'modular_urban_apartments_facade':'2k','street_lamp_01':'1k','street_lamp_02':'1k','fire_hydrant':'1k','concrete_road_barrier':'1k','concrete_road_barrier_02':'1k','covered_car':'1k','modular_fire_escape':'1k','exterior_aircon_unit':'1k','utility_box_01':'1k','utility_box_02':'1k','trashbag':'1k','metal_trash_can':'1k','modular_street_seating':'1k','rollershutter_door':'1k','rollershutter_window_01':'1k','korean_public_payphone_01':'1k','planter_box_01':'1k','power_box_01':'1k','modular_airduct_rectangular_01':'1k','flood_lights':'1k','plastic_monobloc_chair_01':'1k','cardboard_box_01':'1k'}
OBJ={'bike_naked/bike_naked':'0897a975845647919728095d117a6255','bikes/sport':'ee644039cc634ae88be57e68a83c4aeb','bikes/cruiser':'7d446ec9135c4e35892714d117b37268','bikes/scrambler':'a50d882468854f05bd559fe878914d54','bikes/nineteen':'13771fe558604aedae09b5157029e790','rider':'5d91d2f079814476b9d471e7a09a5c39','helmet':'43e1596b7548478ab4a12ee433cedd5d'}     # five bikes, the body, the helmet
CAR={'sedan':'e2678da920cc','wagon':'aa0becb6e854','compact':'122a22d21023','pickup':'30700a84311c','boxtruck':'663a0953c038','taxi':'9e8f92a21578','civil':'8ff2a13f3091'}      # traffic; the pictures inside are made smaller after the download
FONT=['Black','BlackItalic','Bold','BoldItalic','Medium','MediumItalic','SemiBold','SemiBoldItalic']
LIB=[('nothings/stb/master/stb_image.h','stb_image.h'),('nothings/stb/master/stb_image_write.h','stb_image_write.h'),('jkuhlmann/cgltf/master/cgltf.h','cgltf.h')]+[(f'zeux/meshoptimizer/master/src/{f}',f) for f in ('meshoptimizer.h','allocator.cpp','indexgenerator.cpp','simplifier.cpp','vcacheoptimizer.cpp','vfetchoptimizer.cpp')]
def raw(u): return urllib.request.urlopen(urllib.request.Request(u,headers=H),timeout=300).read()
def save(a):
    u,p=a
    if os.path.exists(p): return 0
    os.makedirs(os.path.dirname(p),exist_ok=True); b=raw(u); open(p+'.part','wb').write(b); os.rename(p+'.part',p); return len(b)
def files(n): return json.loads(raw('https://api.polyhaven.com/files/'+n))
jobs=[]
with cf.ThreadPoolExecutor(12) as ex:
    N=SKY+TEX+list(MOD); F=dict(zip(N,ex.map(files,N)))
    for n in SKY: jobs.append((F[n]['hdri']['8k']['hdr']['url'],f'{G}/assets/sky/{n}.hdr'))
    for n in TEX:
        for k,s in (('Diffuse','diff'),('nor_gl','nor'),('arm','arm')): jobs.append((F[n][k]['2k']['jpg']['url'],f'{G}/assets/tex/{n}/{s}.jpg'))
    for n,res in MOD.items():
        g=F[n]['gltf'][res]['gltf']; d=f'{G}/assets/models/{n}/'; jobs.append((g['url'],d+n+'.gltf'))
        for r,i in g['include'].items():
            p=os.path.normpath(d+r); assert p.startswith(d); jobs.append((i['url'],p))
    P=json.load(open(sys.argv[1])) if len(sys.argv)>1 else {}
    for n,u in OBJ.items():
        if u in P: jobs.append((f'https://huggingface.co/datasets/allenai/objaverse/resolve/main/{P[u]}',f'{G}/assets/models/{n}.glb'))
    for n,u in CAR.items():
        full=[x for x in P if x.startswith(u)]
        if full: jobs.append((f'https://huggingface.co/datasets/allenai/objaverse/resolve/main/{P[full[0]]}',f'{G}/assets/cache/cars/{n}.glb'))
    for f in FONT: jobs.append((f'https://raw.githubusercontent.com/google/fonts/main/ofl/barlowcondensed/BarlowCondensed-{f}.ttf',f'{G}/assets/fonts/BarlowCondensed-{f}.ttf'))
    for d,f in (('bungee','Bungee'),('monoton','Monoton'),('pacifico','Pacifico')): jobs.append((f'https://raw.githubusercontent.com/google/fonts/main/ofl/{d}/{f}-Regular.ttf',f'{G}/assets/fonts/{f}-Regular.ttf'))
    for u,p in LIB: jobs.append((f'https://raw.githubusercontent.com/{u}',f'{G}/third_party/{p}'))
    print(sum(ex.map(save,jobs))/1e6,'MB in',len(jobs),'files')
sys.path.insert(0,G+'/tools'); from shrink_glb import shrink
for n in CAR:
    a,b=f'{G}/assets/cache/cars/{n}.glb',f'{G}/assets/models/cars/{n}.glb'
    if os.path.exists(a) and not os.path.exists(b): os.makedirs(os.path.dirname(b),exist_ok=True); shrink(a,b)
import subprocess
subprocess.run([sys.executable,'-I',G+'/tools/cut_bikes.py'],check=True)                 # the bikes come as one lump each: cut them into body, steering and wheels
