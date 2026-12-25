<p align="center"><img src="docs/logo.png" width="640" alt="HIT & RIDE"></p>

A motorbike racing game where you are allowed to hit the other riders. It is written in C++ and Metal (Direct3D on Windows, Vulkan on Linux), without a game engine, and it was inspired by the Road Rash I played as a child.

![A fight next to a school bus on the coast road](docs/fight.jpg)

- Four roads: a coast at sunset, a desert, a mountain pass and a city at night in the rain
- Five bikes, seven rivals, police, and busy traffic with 22 kinds of vehicles
- Fists, kicks, bats, chains, crowbars and sledgehammers
- Things to collect on the road: nitro, turbo, first aid, armour and weapons, somewhere else in every race
- Keyboard, or an Xbox, DualShock 4 or DualSense controller
- After a race, the game shows your best moments again from new cameras
- Free ride: no race, no police, no end, only you and the traffic
- Your own name and number on your back and on your bike, and a page with everything you have done so far

![The four roads](docs/roads.jpg)

## Install it

Both files are on the page [Releases](https://github.com/RitulKumawat/hit-and-ride/releases).

**Windows 10 or 11.** Start `HitAndRide-Setup.exe`, press INSTALL, done. It needs a processor with AVX2 (most since 2013), a graphics chip with Direct3D 11.1 and 900 MB of space, but no administrator and no internet. You get an entry in the Start menu, a shortcut on the desktop if you like, and can remove the game again under Settings > Apps. The file is not signed with a paid certificate, so Windows may say "Windows protected your PC": click *More info*, then *Run anyway*.

**Mac with an Apple chip, macOS 15 or newer.** Open `HitAndRide.dmg` and drag the game into Applications. It is not registered with Apple, so the first start is refused: open System Settings > Privacy & Security, scroll down and click *Open Anyway*.

Your records, stats and settings are kept apart from the game, in `Saved Games\Hit and Ride` on Windows, in `~/Library/Application Support/Hit and Ride` on a Mac and in `~/.local/share/hit-and-ride` on Linux. An update or removal leaves them alone.

## Build it yourself

### On a Mac

You need a Mac with an Apple chip, macOS 15 or newer, Python 3 and about 3 GB of free disk space. I have only tested it on an M4.

```bash
xcode-select --install        # Apple's compiler, if you don't have it yet
git clone https://github.com/RitulKumawat/hit-and-ride.git
cd hit-and-ride
./play.command
```

The first start takes a few minutes, because it downloads the free models and photos, builds the game and prepares the roads.

### On Windows

The Windows version, with everything it needs, is on the branch [`windows`](https://github.com/RitulKumawat/hit-and-ride/tree/windows).

### On Linux

You need a graphics chip with Vulkan 1.3, a processor with AVX2 (most since 2013; ARM is untested), about 3 GB of free disk space and these packages (their names on Fedora):

```bash
sudo dnf install clang cmake ninja-build glslc vulkan-loader-devel vulkan-headers SDL3-devel harfbuzz-devel libzstd-devel python3
```

Then, in the folder of the game:

```bash
linux/play.sh
```

This fetches the free models and photos (once, about 1 GB), builds the game with four compilers at a time (`JOBS=8` in front changes that) and starts it. To build without fetching or playing:

```bash
cmake -S linux -B build/linux -G Ninja && cmake --build build/linux -j 4
```

The program is `build/linux/hit-and-ride`. It is made for the processor it is built on; add `-DNATIVE=OFF` to the first command to give it to others. It has only been tested on a Radeon 8060S with Nobara, which is Fedora 44 underneath.

The game draws one picture for every beat of the screen, and lowers the number of dots (down to half of the width and height) when the chip cannot keep up. `SHARP=1 linux/play.sh` switches that off: always every dot of the screen, at whatever speed that gives. The other words that can stand in front are at the top of `linux/main.cpp`; `VALIDATE=1` (package `vulkan-validation-layers`) lets Vulkan check the game while it runs.

What is different from a Mac: Apple's MetalFX is replaced by the upscaler of the Windows version, and there is no app to install, only this folder.

The program can check itself, without a window: `build/linux/hit-and-ride --contact 60 --track city` measures how far the tyres are from the road, and `--facing 60` whether everybody points where he goes.

### Make the .dmg

`mac/make_dmg.sh` makes `dist/HitAndRide.dmg`, after `play.command` has run once. Nobody needs to own a Mac for that: `.github/workflows/mac.yml` does it on one of GitHub's. Every push to `main` that changes the game starts it, and the .dmg then hangs on the page of that run. The version number is in `version.txt`, the logo is drawn by `tools/make_logo.py`.

## Playing

### Keys

| Key | What it does |
|---|---|
| Up | Throttle |
| Down | Brake, then reverse |
| Left / Right | Steer. The longer you hold it, the more the bike leans |
| Space / X | Hit / kick |
| N | Nitro, if you have a tank |
| C | Third person or first person |
| R | Back on the road |
| M | Music on or off |
| F | Full screen or window |
| Esc | Pause |
| V, after a race | Watch the best moments |

A controller works as soon as it is connected, by cable or Bluetooth, and the screen then shows its buttons:

| Xbox | PlayStation | What it does |
|---|---|---|
| RT / LT | R2 / L2 | Throttle / brake |
| Left stick or D-pad | Left stick or D-pad | Steer |
| X or RB / B or LB | Square or R1 / Circle or L1 | Hit / kick |
| A | Cross | Nitro |
| Y | Triangle | Third person or first person |
| View / Menu | Share or Create / Options | Back on the road / pause |

**A DualSense feels the ride.** Its grips get the engine with its real firing order, so every bike feels different, and the road, loose ground, rain, passing cars, and every blow on the side it came from. R2 pulls like a throttle and kicks at a change of gear, L2 pushes back like a brake lever and pulses before the wheel locks. The light bar has the colour of your bike, and flashes red and blue when the police is near. This works by Bluetooth and by cable; vibration and triggers can be turned down or off in the settings. On a Mac the grips feel coarser, because macOS only takes how strong and how sharp a vibration is. On Linux the triggers and the grips need permission to talk to the controller directly: the package `steam-devices` gives it. Without it the controller still steers.

**The menu.** Up on the home page leads to the bar at the top: race or free ride, stats, settings (name, number, camera, traffic, brake help, music, vibration, triggers, keeping rides) and quit.

**What lies on the road.** Blue bottle: a nitro tank for later, up to three. Red bottles: turbo, it fires at once. Green cross: full strength again. Shield: armour for 20 seconds, it takes one knock-off for you. Yellow ring: a weapon.

![A race on the mountain road](docs/race.jpg)

## How it is made

I made it in one night, in about five hours, with Claude Opus 5.6. Claude wrote the code. I decided what to build and in which order, rode it, and sent back what wasn't good enough. The tags `v0` to `v13` are the steps on the way.

![Version 0 and the final version](docs/first-and-final.jpg)

**Graphics.** The game first stores the shape and colour of everything in the picture, and then works out the light from that: sun, shadows, sky, wet reflections and mist. Trees far away are flat pictures that the game takes of its own trees while it loads. The rooms behind the city windows don't exist, a shader works them out for each pixel. MetalFX does the upscaling. On Windows and Linux, the game has its own shader for that.

![One frame: triangles, clay, paint, final light](docs/one-frame.jpg)

**Roads.** Each map is about 8 × 8 km. The land is generated and shaped by simulated rain, and the road is laid into it.

**Riding.** The physics are written for this game. There is no steering help, and the steering was tuned with a simulated player who can only press keys.

**Rivals.** They follow a racing line, keep clear of traffic most of the time, and hit back. The traffic itself pulls over when somebody comes at it, and exists only around the player.

**Falling.** A rider who falls is fifteen joints held together by sticks. The way back is calculated as well: he pushes himself up, runs with feet that never slide, lifts the bike and swings a leg over.

**Sound.** There are no audio files. The engines, the wind, the crashes and the four songs are all calculated by the code.

![The home page](docs/home.jpg)

| Where | What |
|---|---|
| `src/renderer.mm`, `src/shaders/` | Drawing |
| `src/track.cpp` | Roads and landscape |
| `src/race.cpp`, `src/rivals.cpp`, `src/crash.cpp` | Riding, rivals and traffic, falls and the way back to the bike |
| `src/items.cpp`, `src/pickups.mm` | Things to collect: rules, looks |
| `src/engine.cpp`, `src/music.cpp`, `src/sound.mm` | Engines, songs, sound |
| `src/tv.mm` | The replay cameras |
| `src/feel.h`, `src/pad.h`, `src/pad.mm` | What a DualSense lets the hands feel; controllers |
| `fetch_assets.py` | Downloads the models, photos and typefaces |
| `linux/` | The Linux version: Vulkan (`metal.h`, `metal.cpp`), the shaders in GLSL, window, sound, controllers |
| `mac/` | The Mac app and its .dmg |
| `tools/` | Small programs for testing, and for cutting the bikes into parts |

## Credits

The 3D models of the bikes, cars and riders are made by other artists and shared under CC BY 4.0. The skies, surfaces and plants are from Poly Haven (CC0). All of them are listed in [CREDITS.md](CREDITS.md).

Road Rash belongs to Electronic Arts. This project has no connection to EA and uses nothing from the original game.
