# HIT & RIDE

A motorbike racing game where you are allowed to hit the other riders. It is written in C++ and Metal, without a game engine, and it was inspired by the Road Rash I played as a child.

![A fight next to a school bus on the coast road](docs/fight.jpg)

- Four roads: a coast at sunset, a desert, a mountain pass and a city at night in the rain
- Five bikes, seven rivals, traffic and police
- Fists, kicks, bats and chains
- After a race, the game shows your best moments again from new cameras

![The four roads](docs/roads.jpg)

## How to run it

You need a Mac with an Apple chip, macOS 15 or newer, Python 3 and about 3 GB of free disk space. I have only tested it on an M4.

```bash
xcode-select --install        # Apple's compiler, if you don't have it yet
git clone https://github.com/RitulKumawat/hit-and-ride.git
cd hit-and-ride
./play.command
```

The first start takes a few minutes, because it downloads the free models and photos, builds the game and prepares the roads.

| Key | What it does |
|---|---|
| Up | Throttle |
| Down | Brake, then reverse |
| Left / Right | Steer. The longer you hold it, the more the bike leans |
| Space / X | Hit / kick |
| C | Change the camera |
| R | Back on the road |
| M | Music on or off |
| Esc | Pause |
| V, after a race | Watch the best moments |

![A race on the mountain road](docs/race.jpg)

## How it is made

I made it in one night, in about five hours, with Claude Opus 5.6. Claude wrote the code. I decided what to build and in which order, rode it, and sent back what wasn't good enough. The tags `v0` to `v13` are the steps on the way.

![Version 0 and the final version](docs/first-and-final.jpg)

**Graphics.** The game first stores the shape and colour of everything in the picture, and then works out the light from that: sun, shadows, sky, wet reflections and mist. Trees far away are flat pictures that the game takes of its own trees while it loads. The rooms behind the city windows don't exist, a shader works them out for each pixel. MetalFX does the upscaling.

![One frame: triangles, clay, paint, final light](docs/one-frame.jpg)

**Roads.** Each map is about 8 × 8 km. The land is generated and shaped by simulated rain, and the road is laid into it.

**Riding.** The physics are written for this game. There is no steering help, and the steering was tuned with a simulated player who can only press keys.

**Rivals.** They follow a racing line, keep clear of traffic most of the time, and hit back.

**Sound.** There are no audio files. The engines, the wind, the crashes and the four songs are all calculated by the code.

![The home page](docs/home.jpg)

| Where | What |
|---|---|
| `src/renderer.mm`, `src/shaders/` | Drawing |
| `src/track.cpp` | Roads and landscape |
| `src/race.cpp`, `src/rivals.cpp`, `src/crash.cpp` | Riding, rivals, falls |
| `src/engine.cpp`, `src/music.cpp`, `src/sound.mm` | Engines, songs, sound |
| `src/tv.mm` | The replay cameras |
| `fetch_assets.py` | Downloads the models, photos and typefaces |
| `tools/` | Small programs for testing, and for cutting the bikes into parts |

## Credits

The 3D models of the bikes, cars and riders are made by other artists and shared under CC BY 4.0. The skies, surfaces and plants are from Poly Haven (CC0). All of them are listed in [CREDITS.md](CREDITS.md).

Road Rash belongs to Electronic Arts. This project has no connection to EA and uses nothing from the original game.
