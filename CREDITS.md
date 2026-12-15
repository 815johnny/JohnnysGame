# Credits

## Art assets
All textures, the sky photo and the 3D nature models come from **[Poly Haven](https://polyhaven.com)**,
released under **CC0** (public domain). No attribution is required, but thank you, Poly Haven!

| Asset | Used for |
|---|---|
| leafy_grass, forest_ground_04, mossy_rock, coast_sand_01 | Ground textures |
| rusty_metal_02, metal_plate | Droids, scrap, ruins |
| qwantani_late_afternoon_puresky | Sky |
| jacaranda_tree, dead_tree_trunk_02, shrub_04, tree_stump_01, rock_07, rock_moss_set_01 | Trees, shrubs and rocks (the jacaranda was simplified to keep the game fast) |

## Hero body and animations

The hero (`assets/characters/hero_samurai.glb`) is Jonathan's own character design: long blonde
hair, black samurai armor over baggy black pants, and swords at the hip. A concept image was drawn
with FLUX.1 [schnell] (Black Forest Labs, Apache 2.0) and turned into a textured 3D model with
TRELLIS (Microsoft, MIT), both run on Hugging Face Spaces. The skeleton and skin weights were made
for this game in Blender.

The older fallback body (`assets/characters/hero.glb`) was made with the open-source
[VRM Avatar Maker](https://github.com/ffunch/vrm-avatar-maker) from CC0 MakeHuman community assets:
base body and eyebrows (MakeHuman team), viking tunic (Rehman Polanski), cargo trousers
(Cortu Johnstone), ankle boots (MRT) and a short cropped base hair (MakeHuman team).
The choices are saved in `assets/characters/hero_recipe.json`.

His animations are the free (CC0) **Universal Animation Library** by
[Quaternius](https://quaternius.com/packs/universalanimationlibrary.html), from the glTF copy at
github.com/J-Ponzo/gltf-universal-animation-library.

Everything else (code, shaders, the katana, his spiky hair, droids, ship and ruins) was made for this game.
