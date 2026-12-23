# Called by play.cmd: gets what is missing (compiler, Python packages, the game's free models and photos), then builds the game. Everything stays in this folder.
import hashlib, os, shutil, subprocess, sys, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT)
LLVM = ('https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-x86_64.zip', '3a8a99a53ba23f48e8f9c41214e3170a97aeb1b0b7d9dd2eb4e2c514669a2797')
PACKAGES = ['numpy==2.5.5', 'scipy==1.18.1', 'pillow==13.0.0']

def fetch(url, path, sha):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if not os.path.exists(path):
        with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'game-asset-fetch/1.0'}), timeout=60) as r, open(path + '.part', 'wb') as f:
            all_, got = int(r.headers.get('Content-Length') or 0), 0
            while b := r.read(1 << 20):
                f.write(b); got += len(b); print(f'\r  {got / 1e6:.0f} of {all_ / 1e6:.0f} MB', end='', flush=True)
        print(); os.replace(path + '.part', path)
    with open(path, 'rb') as f: ok = hashlib.file_digest(f, 'sha256').hexdigest() == sha
    if not ok: os.remove(path); sys.exit('The download was damaged.')

def compiler():
    if os.path.exists('.tools/llvm/bin/clang++.exe'): return
    print('Fetching the compiler (once, 191 MB)...', flush=True); z = '.tools/dl/llvm.zip'; part = '.tools/llvm.part'
    fetch(*LLVM[:1], z, LLVM[1]); shutil.rmtree(part, ignore_errors=True); os.makedirs(part)
    subprocess.run([os.path.join(os.environ['SystemRoot'], 'System32', 'tar.exe'), '-xf', z, '-C', part], check=True)
    shutil.rmtree('.tools/llvm', ignore_errors=True); os.rename(os.path.join(part, os.listdir(part)[0]), '.tools/llvm'); os.rmdir(part); os.remove(z)

def art():
    if os.path.exists('assets/.complete') and os.path.exists('assets/models/cars/saloon.glb'): return          # the second one came later
    print('Fetching the free models and photos (once, about 1 GB)...', flush=True)
    subprocess.run([sys.executable, '-m', 'pip', 'install', '-q', '--disable-pip-version-check', '--no-warn-script-location', '--only-binary=:all:', *PACKAGES], check=True)
    subprocess.run([sys.executable, 'fetch_assets.py'], check=True); open('assets/.complete', 'w').close()

if __name__ == '__main__':
    try: compiler(); art(); subprocess.run([sys.executable, 'win/build.py'], check=True)
    except subprocess.CalledProcessError as e: sys.exit(e.returncode or 1)
    except OSError as e: sys.exit(f'{e}')
