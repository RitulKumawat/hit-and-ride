#!/usr/bin/env python3
"""Downloads every outside asset the game uses. All free to use; see ../CREDITS.md."""
import json,os,sys,urllib.request,concurrent.futures as cf
G=os.path.dirname(os.path.abspath(__file__)); H={'User-Agent':'game-asset-fetch/1.0'}
SKY=['kloppenheim_06_puresky','kloofendal_48d_partly_cloudy_puresky','table_mountain_1_puresky','qwantani_moon_noon_puresky']
TEX=['asphalt_02','asphalt_04','clean_asphalt','dry_ground_rocks','sparse_grass','rocky_terrain_02','withered_grass','leafy_grass','rocky_trail','rock_face_03',
     'red_sand','cracked_red_ground','cliff_side','forrest_ground_01','forest_ground_04','rock_08','rock_face_04','snow_02','grass_ground','concrete_pavement','concrete_floor_worn_001']
MOD=['grass_medium_01','grass_bermuda_01','searsia_lucida','namaqualand_boulder_02','modular_electricity_poles','shrub_01','island_tree_02']
OBJ={'bike_naked':'0897a975845647919728095d117a6255','bike_cafe':'c02dec85ac0541b8ab6dd56098706b50'}
def raw(u): return urllib.request.urlopen(urllib.request.Request(u,headers=H),timeout=90).read()
def save(a):
    u,p=a
    if os.path.exists(p): return 0
    os.makedirs(os.path.dirname(p),exist_ok=True); b=raw(u); open(p,'wb').write(b); return len(b)
def files(n): return json.loads(raw('https://api.polyhaven.com/files/'+n))
jobs=[]
with cf.ThreadPoolExecutor(12) as ex:
    F=dict(zip(SKY+TEX+MOD,ex.map(files,SKY+TEX+MOD)))
    for n in SKY: jobs.append((F[n]['hdri']['4k']['hdr']['url'],f'{G}/assets/sky/{n}.hdr'))
    for n in TEX:
        for k,s in (('Diffuse','diff'),('nor_gl','nor'),('arm','arm')): jobs.append((F[n][k]['2k']['jpg']['url'],f'{G}/assets/tex/{n}/{s}.jpg'))
    for n in MOD:
        g=F[n]['gltf']['1k']['gltf']; d=f'{G}/assets/models/{n}/'; jobs.append((g['url'],d+n+'.gltf'))
        for r,i in g['include'].items():
            p=os.path.normpath(d+r); assert p.startswith(d); jobs.append((i['url'],p))
    P=json.load(open(sys.argv[1])) if len(sys.argv)>1 else {}
    for n,u in OBJ.items():
        if u in P: jobs.append((f'https://huggingface.co/datasets/allenai/objaverse/resolve/main/{P[u]}',f'{G}/assets/models/{n}/{n}.glb'))
    for u,p in (('https://raw.githubusercontent.com/nothings/stb/master/stb_image.h','stb_image.h'),('https://raw.githubusercontent.com/nothings/stb/master/stb_image_write.h','stb_image_write.h'),('https://raw.githubusercontent.com/jkuhlmann/cgltf/master/cgltf.h','cgltf.h')): jobs.append((u,f'{G}/third_party/{p}'))
    print(sum(ex.map(save,jobs))/1e6,'MB in',len(jobs),'files')
