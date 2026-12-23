# Makes dist/HitAndRide-Setup.exe: the setup program (win/installer/setup.cpp) with the whole game packed behind it.
#   .tools\python\python.exe win\pack.py            the game must have been started once, so that everything is downloaded and prepared
# What goes in: every file the game reads while it starts on each of the four roads (it writes them down itself, FILES=...), and what the rules in extra() name. Nothing of the player's.
import ctypes, hashlib, os, re, struct, subprocess, sys, tempfile, threading, time, zlib
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); BIN = os.path.join(ROOT, '.tools', 'llvm', 'bin'); TMP = 'build/pack'; OUT = 'dist/HitAndRide-Setup.exe'
os.environ['PATH'] = BIN + os.pathsep + os.environ['PATH']; BLOCK = 16 << 20; ROADS = 'coast desert alpine city'.split()

def trace():
    """start the recorder on every road and collect what it reads"""
    def one(road):
        f = os.path.abspath(f'{TMP}/{road}.txt'); os.path.exists(f) and os.remove(f); env = dict(os.environ, FILES=f, SAVES=os.path.abspath(f'{TMP}/nobody'), MUTE='1')
        code = subprocess.run([os.path.abspath('HitAndRide.exe'), '--track', road, '--demo', 'x', '--size', '640x360', '--shot', f'{TMP}/{road}.png', '--script', 'w2 enter w1 enter w5 c w1 #'], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=240).returncode
        if code: sys.exit(f'the game stopped with error {code} on the road {road}')
        return {l.strip().replace('\\', '/') for l in open(f, encoding='utf8')}
    with ThreadPoolExecutor(2) as ex: return set().union(*ex.map(one, ROADS))
def extra():
    """read by other means than fopen, or only at certain moments"""
    a = ['src/shared.h', 'assets/.complete', 'CREDITS.md'] + [f'{d}/{f}' for d in ('win/shaders', 'assets/fonts', 'assets/cards') for f in os.listdir(d)]
    return a + [f'assets/cache/{f}' for f in os.listdir('assets/cache') if os.path.isfile(f'assets/cache/{f}') and not f.endswith('.new')]
def wanted():
    files = {}
    for f in trace() | set(extra()):
        f = f.replace(ROOT.replace('\\', '/') + '/', '')
        if f.startswith(('assets/', 'src/', 'win/shaders/')) or f == 'CREDITS.md': files[f] = f
        elif 'nobody' not in f: sys.exit(f'what is this file: {f}')
    subprocess.run(['llvm-strip.exe', 'HitAndRide.exe', '-o', f'{TMP}/HitAndRide.exe'], check=True); files['HitAndRide.exe'] = f'{TMP}/HitAndRide.exe'; files['Licences.txt'] = 'third_party/licences.txt'
    # big things that never change first, what changes with every version last: then only the last blocks have to be packed again
    rank = lambda n: (0 if n.startswith('assets/cache/') and '/shaders/' not in n else 1 if n.startswith('assets/') and '/shaders/' not in n else 2, os.path.splitext(n)[1], n)
    return [(n, files[n]) for n in sorted(files, key=rank)]

cab = ctypes.WinDLL('cabinet', use_last_error=True); P = ctypes.c_void_p; Z = ctypes.c_size_t; LZMS = 5; here = threading.local()
def squeeze(raw):
    name = f'{TMP}/{hashlib.sha1(raw).hexdigest()}.lz'
    if not os.path.exists(name):
        if not hasattr(here, 'h'):
            here.h = P(); assert cab.CreateCompressor(LZMS, None, ctypes.byref(here.h)); b = ctypes.c_uint32(BLOCK); assert cab.SetCompressorInformation(here.h, 1, ctypes.byref(b), Z(4)); here.o = ctypes.create_string_buffer(BLOCK + (1 << 20))
        n = Z(); ok = cab.Compress(here.h, raw, Z(len(raw)), here.o, Z(len(here.o)), ctypes.byref(n)); out = ctypes.string_at(here.o, n.value) if ok and n.value < len(raw) else raw
        with open(name + '.new', 'wb') as f: f.write(out)
        os.replace(name + '.new', name)
    return name, os.path.getsize(name), len(raw), zlib.crc32(raw)
def stream(files):
    left = bytearray()
    for _, p in files:
        with open(p, 'rb') as f:
            while d := f.read(BLOCK):
                left += d
                while len(left) >= BLOCK: yield bytes(left[:BLOCK]); del left[:BLOCK]
    if left: yield bytes(left)
def stub():
    v = open('version.txt').read().strip(); subprocess.run(['llvm-windres.exe', '-DVERSION_NUMBERS=' + v.replace('.', ',') + ',0', f'-DVERSION_TEXT=\\"{v}\\"', 'setup.rc', os.path.abspath(f'{TMP}/setup.res.o')], check=True, cwd='win/installer')
    subprocess.run(['x86_64-w64-mingw32-clang++.exe', *'-std=c++20 -Os -municode -mwindows -static -s -Wall -Wno-missing-braces win/installer/setup.cpp'.split(), f'{TMP}/setup.res.o', '-o', f'{TMP}/setup.exe', *'-lgdiplus -lcabinet -lole32 -lshell32 -lshlwapi -luuid -ldwmapi -ladvapi32 -lgdi32 -luser32'.split()], check=True)
    return open(f'{TMP}/setup.exe', 'rb').read(), v

if __name__ == '__main__':
    t = time.time(); os.makedirs(TMP, exist_ok=True); os.makedirs('dist', exist_ok=True); subprocess.run([sys.executable, 'win/build.py'], check=True)
    program, version = stub(); files = wanted(); total = sum(os.path.getsize(p) for _, p in files); print(f'{len(files)} files, {total / 1e6:.0f} MB ({time.time() - t:.0f} s)', flush=True)
    done = []; hands = max(2, min(8, (os.cpu_count() or 4) - 3))
    with ThreadPoolExecutor(hands) as ex:
        waiting = []
        for raw in stream(files):          # never more than a few blocks in memory
            waiting.append(ex.submit(squeeze, raw))
            while len(waiting) > hands + 2: done.append(waiting.pop(0).result())
        done += [w.result() for w in waiting]
    word = lambda s: struct.pack('<H', len(s.encode())) + s.encode(); index = word(version) + struct.pack('<QII', len(program), len(files), len(done)) + b''.join(word(n) + struct.pack('<Q', os.path.getsize(p)) for n, p in files)
    with open(OUT + '.new', 'wb') as f:
        f.write(program)
        for name, small, big, crc in done: index += struct.pack('<QIII', f.tell(), small, big, crc); f.write(open(name, 'rb').read())
        at = f.tell(); f.write(index + b'HITRIDE1' + struct.pack('<QQ', at, len(index)))
    os.replace(OUT + '.new', OUT); keep = {os.path.basename(d[0]) for d in done}; [os.remove(f'{TMP}/{f}') for f in os.listdir(TMP) if f.endswith('.lz') and f not in keep]
    print(f'{OUT}: version {version}, {os.path.getsize(OUT) / 1e6:.0f} MB, {time.time() - t:.0f} s\nSHA-256 {hashlib.sha256(open(OUT, "rb").read()).hexdigest()}')
