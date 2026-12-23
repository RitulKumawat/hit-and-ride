# Builds HitAndRide.exe with the clang in .tools/llvm (win/setup.py puts it there). Only what has changed is compiled again.
#   .tools\python\python.exe win\build.py [--clean]
import os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT)
BIN = os.path.join(ROOT, '.tools', 'llvm', 'bin'); CXX = os.path.join(BIN, 'clang++.exe'); OUT = 'build/win'; EXE = 'HitAndRide.exe'
os.environ['PATH'] = BIN + os.pathsep + os.environ['PATH']
FLAGS = '-std=c++20 -O2 -g1 -fblocks -ffp-contract=off -march=x86-64-v3 -Iwin/shim -iquote src -include win/shim/prefix.h -Wall -Wno-unused -Wno-deprecated-declarations -Wno-import-preprocessor-directive-pedantic -Wno-missing-braces -Wno-misleading-indentation -Wno-parentheses -Wno-sign-compare -Wno-unknown-pragmas -Wno-ignored-attributes -Wno-pass-failed -Wno-microsoft-exception-spec -Wno-empty-body'.split()
LIBS = '-ld3d11 -ldxgi -ld3dcompiler_47 -ldxguid -ldwrite -lole32 -loleaut32 -lavrt -lcabinet -lgdi32 -luser32 -lshell32 -ldwmapi -lwinmm -limm32 -lshcore -lhid -lsetupapi -luuid'.split()
# the game itself is the same as on a Mac; what macOS provided comes from win/
SHARED = ['src/' + f for f in 'race.cpp items.cpp rivals.cpp riders.cpp crash.cpp track.cpp music.cpp engine.cpp stb.cpp game.mm tv.mm hud.mm bikes.mm models.mm cars.mm pickups.mm props.mm city.mm outfit.mm assets.mm sound.mm'.split()]
SHARED += ['third_party/' + f for f in os.listdir('third_party') if f.endswith('.cpp')]
WIN = ['win/' + f for f in os.listdir('win') if f.endswith('.cpp')]

def newest(*dirs):
    return max(os.path.getmtime(os.path.join(d, f)) for d in dirs for f in os.listdir(d) if f.endswith('.h'))
def compile_one(f):
    o = f'{OUT}/{os.path.basename(f)}.o'
    if os.path.exists(o) and os.path.getmtime(o) > max(os.path.getmtime(f), HEAD): return f, 0, ''
    p = subprocess.run([CXX, *FLAGS, '-x', 'c++', '-c', f, '-o', o], capture_output=True, text=True, encoding='utf8', errors='replace')
    if p.returncode and os.path.exists(o): os.remove(o)
    return f, p.returncode, p.stderr

if __name__ == '__main__':
    t = time.time(); os.makedirs(OUT, exist_ok=True); print('Building...', flush=True) if not os.path.exists(EXE) else None; HEAD = max(newest('src', 'third_party', 'win', 'win/shim', 'win/shim/simd', 'win/shim/Metal', 'win/shim/MetalFX', 'win/shim/dispatch'), os.path.getmtime(__file__))
    if '--clean' in sys.argv: [os.remove(f'{OUT}/{f}') for f in os.listdir(OUT)]
    bad = 0
    with ThreadPoolExecutor(max(2, (os.cpu_count() or 4) - 1)) as ex:
        for f, code, err in ex.map(compile_one, sorted(SHARED + WIN, key=lambda f: -os.path.getsize(f))):
            if err.strip(): print(f'--- {f}\n{err.strip()[:int(os.environ.get("ERRMAX", 6000))]}')
            bad += code != 0
    if bad: sys.exit(f'{bad} files did not compile')
    made = [f'{OUT}/{os.path.basename(f)}.o' for f in SHARED + WIN] + ['win/app.rc', 'win/app.manifest', 'win/icon.ico', 'version.txt']
    if os.path.exists(EXE) and os.path.getmtime(EXE) > max(map(os.path.getmtime, made)): sys.exit(0)          # nothing has changed
    if os.path.exists('win/app.rc'):
        v = open('version.txt').read().strip(); subprocess.run([os.path.join(BIN, 'llvm-windres.exe'), '-DVERSION_NUMBERS=' + v.replace('.', ',') + ',0', f'-DVERSION_TEXT=\\"{v}\\"', 'win/app.rc', f'{OUT}/app.res.o'], check=True)
    objs = [f'{OUT}/{os.path.basename(f)}.o' for f in SHARED + WIN] + ([f'{OUT}/app.res.o'] if os.path.exists('win/app.rc') else [])
    p = subprocess.run([CXX, '-static', '-o', EXE, *objs, *LIBS, '-mwindows', '-Wl,-Xlink=-ignore:4217'], capture_output=True, text=True, encoding='utf8', errors='replace')
    if p.returncode: sys.exit(p.stderr[:int(os.environ.get('ERRMAX', 6000))])
    print(f'{EXE} is ready ({time.time() - t:.0f} s)')
