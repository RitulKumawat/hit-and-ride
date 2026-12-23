# Credits: what we did not make

The models, photos and typefaces are not in this repository. `fetch_assets.py` downloads them.

## Models, Creative Commons Attribution 4.0 (credit is required)
| In the game | Model | Author | Link |
|---|---|---|---|
| BACKTALK (street bike) | Three Cylinder Naked Street Bike | Jamie Hamel-Smith | https://sketchfab.com/3d-models/three-cylinder-naked-street-bike-0897a975845647919728095d117a6255 |
| ICEPICK (sports bike) | Motorcycle [Ducati Super Sports] | Noah | https://sketchfab.com/3d-models/motorcycle-ducati-super-sports-ee644039cc634ae88be57e68a83c4aeb |
| HEARSE (cruiser) and the police bike | Harley Davidson Breakout | FWSean | https://sketchfab.com/3d-models/harley-davidson-breakout-7d446ec9135c4e35892714d117b37268 |
| SCAPEGOAT (scrambler) | Honda CB500f Scrambler (Custom) | DenisM | https://sketchfab.com/3d-models/honda-cb500f-scrambler-custom-a50d882468854f05bd559fe878914d54 |
| NINETEEN (flat track bike) | Motorcycle - Custom Bike "JAWA" (LOW-POLY) | kreems | https://sketchfab.com/3d-models/motorcycle-custom-bike-jawa-low-poly-13771fe558604aedae09b5157029e790 |
| The riders' bodies | Male Base Mesh (T- Pose)+(Rigged) | Malbeasy | https://sketchfab.com/3d-models/male-base-mesh-t-poserigged-5d91d2f079814476b9d471e7a09a5c39 |
| The helmet | Motor Helmet | Tom Verbeeck | https://sketchfab.com/3d-models/motor-helmet-43e1596b7548478ab4a12ee433cedd5d |
| Traffic: sedan | 80s Generic midsize sedan - Low poly model | Daniel Zhabotinsky | https://sketchfab.com/3d-models/80s-generic-midsize-sedan-low-poly-model-e2678da920cc4be68dbc193727919ffb |
| Traffic: station wagon | '80s Generic USA Station wagon - Low poly model | Daniel Zhabotinsky | https://sketchfab.com/3d-models/80s-generic-usa-station-wagon-low-poly-model-aa0becb6e854422596cac6b21bf79787 |
| Traffic: compact car | City Compact '95 - Low poly model | Daniel Zhabotinsky | https://sketchfab.com/3d-models/city-compact-95-low-poly-model-122a22d210234596ad23623588d0d166 |
| Traffic: pickup | Compact Pickup '78 - Low poly model | Daniel Zhabotinsky | https://sketchfab.com/3d-models/compact-pickup-78-low-poly-model-30700a84311c4bea9ef722f0773ce92a |
| Traffic: light truck | '90 Light Commercial Truck - Low poly model | Daniel Zhabotinsky | https://sketchfab.com/3d-models/90-light-commercial-truck-low-poly-model-663a0953c038434a918cb85725c88ffa |
| Traffic: taxi | Old Taxicab - Low poly model | Daniel Zhabotinsky | https://sketchfab.com/3d-models/old-taxicab-low-poly-model-9e8f92a215784f3d8aaaaeab1bef54c4 |
| Traffic: bus, van and more | Generic civil service vehicles pack | Comrade1280 | https://sketchfab.com/3d-models/generic-civil-service-vehicles-pack-8ff2a13f30914932a70c7950cfa58465 |

We changed them: cut the bikes into body, steering and wheels and gave them our own colours and names, dressed the body in leathers with a shader, resized the helmet, made the pictures on the cars smaller, added lamps, panniers and a siren mast to the police bike.

## Poly Haven (CC0: no credit required, but fair to mention): https://polyhaven.com
- Skies: kloppenheim_06_puresky, kloofendal_48d_partly_cloudy_puresky, table_mountain_1_puresky, qwantani_moon_noon_puresky
- Ground, rock, walls: asphalt_02, withered_grass, rocky_trail, rock_face_03, red_sand, cracked_red_ground, cliff_side, forrest_ground_01, forest_ground_04, rock_08, concrete_pavement, concrete_floor_worn_001, brick_wall_006, painted_plaster_wall, concrete_wall_008, beige_wall_001
- Plants, rocks and street furniture: searsia_lucida, searsia_burchellii, fir_sapling_medium, quiver_tree_01, quiver_tree_02, wild_rooibos_bush, namaqualand_boulder_02, namaqualand_boulder_04, namaqualand_cliff_01, namaqualand_cliff_02, fire_hydrant, covered_car, exterior_aircon_unit, utility_box_01, trashbag, metal_trash_can, planter_box_01

## Typefaces (SIL Open Font License)
Barlow Condensed (menus and the race display), Bungee, Monoton and Pacifico (shop and neon signs).

## Code
stb (public domain) and cgltf (MIT) read picture and model files; meshoptimizer (MIT) makes lighter copies of the models. Metal, MetalFX and the sound output are Apple's and part of macOS; MetalFX does the edge smoothing and the upscaling. Everything else in `src` was written for this project. All music and all sound effects are calculated by our own code; there are no recordings in the game.
