# Johnny's Game

An original open world action adventure, made with **Godot 4**.
Simple, readable moves, deep combat, and relics you find in the world that awaken new powers.
The look is realistic: photo-scanned ground, rock and metal textures, real scanned trees and
rocks, a photographed sky, two suns, and a dusty, abandoned, post-apocalyptic atmosphere.

**The story so far:** it's the year 10333. The galaxy has fallen apart since its government
collapsed. Our hero, the heir of an ancient clan of martial artists who wield **Ki**, crash-lands
on a dump world where the galactic federation threw away its failed droid experiments.
To escape, he has to survive, defeat the droid bosses and take their parts to rebuild his ship,
and one day restore order to the universe.

This is the first playable prototype. The hero is a realistic rigged 3D human with motion-captured
animations (idle, walk, run, sprint, roll, sword slashes, Ki cast, hit and death). The droids and
items are still simple shapes, built so real models can be swapped in later.

## How to play it (step by step)

1. **Install Godot 4.5** (the free "Standard" version, not .NET) from <https://godotengine.org/download>.
   On Windows and Mac it's a single program: unzip it and double-click it. No installer needed.
2. **Get this project onto your computer.** On the GitHub page for this repository, click the green
   **Code** button, then **Download ZIP**. Unzip it somewhere easy to find, like your Desktop.
3. **Open Godot.** The Project Manager window appears.
4. Click **Import** (top left), browse to the unzipped folder, select the file **`project.godot`**,
   and click **Import & Edit** (or **Open**).
5. The first time, Godot takes a few seconds to prepare the files. When the editor finishes loading,
   press **F5** (or click the ▶ **Run Project** button at the top right).
6. Play! Press **Esc** to free your mouse, and close the game window to stop.

## Controls

| Action | Keyboard & mouse | Controller |
|---|---|---|
| Move | W A S D | Left stick |
| Camera | Mouse | Right stick |
| Sprint (uses stamina) | Hold Shift | Hold RB |
| Jump | Space | A |
| Dodge (uses stamina) | Q | B |
| Ki blast (uses Ki) | E | RT |
| Inventory (skills, items, stats) | I | Start |
| Light attack (3-hit combo) | Left click | X |
| Heavy attack | Right click | Y |
| Lock on to an enemy | Tab | LB |
| Show / hide controls | H | Back / Select |
| Free the mouse | Esc | |

You can change any of these in Godot under **Project > Project Settings > Input Map**.

## What's in this prototype

- **An abandoned valley to explore**: hills, lakes, real scanned trees (living and dead), shrubs
  and rocks, heaps of dumped scrap, toppled pylons, broken walls, collapsed arches, husks of giant
  droids, burn scars, and your sleek black ship wrecked where you start, still sparking and smoking.
- **Realistic look**: photo textures (Poly Haven, CC0), physically based lighting and materials,
  a photographed sky with a giant ringed planet, a moon and **two suns** (each casts its own
  shadow), dusty haze, light shafts and ambient occlusion.
  On an older computer, turn off `volumetric_fog_enabled` in `scripts/main.gd` if it runs slowly,
  or lower `tree_count` / `grass_blades` on the Terrain node.
- **The hero**: Jonathan's own design, a muscular samurai with long flowing blonde hair, black
  samurai armor over baggy black pants and swords at his hip, with a katana in hand. He is a
  generated, textured 3D model rigged for the game and moved by motion-captured animations:
  idle, walk, jog, sprint, sword attacks, rolls, jumps, hit reactions and death.
- **Animated droids**: the six-legged Scrap Crawler scuttles with a tripod gait and snaps its
  mandibles; the Junker Mk-II stomps, raises its crusher arm overhead and smashes down. Both
  stagger, and collapse in a shower of sparks when destroyed.
- **Inventory** (I key): Skills (with locked ones you haven't found yet), Items (relics and ship
  parts, with descriptions) and Stats, in a bordered, shaded game UI. The game pauses while it's open.
- **Basic moves**: run, sprint, jump, dodge roll (or a backstep / side hop when locked on).
- **Combat**:
  - 3-hit light combo, a slow heavy attack that breaks through tough enemies' guard.
  - Lock-on keeps the camera on your target and makes you strafe around it.
  - Enemies glow orange before they strike. **Dodge right as they lunge** for a *perfect dodge*:
    the world slows down for a few seconds (Focus Time) and your hits do 50% more damage.
  - **Ki blast**: a ranged shot that uses the Ki meter (it refills over time). Aims at your
    locked-on target, or the droid you're facing.
  - Two droid types: the small **Scrap Crawler** staggers from any hit; the big **Junker Mk-II**
    only staggers from heavy hits.
- **Relics unlock powers**: look for the tall **beams of light**.
  - **Salvaged Glider Wing** (on top of the tall hill): unlocks **Glide**. Press Jump again in midair.
  - **Blade Sigil** (guarded by the Junker): unlocks **Ki Blade**. Your katana is charged with Ki
    for +50% damage, and heavy attacks and combo finishers send out a Ki wave.
  - **Burst Sigil** (by the south lake): unlocks **Ki Burst**. Ki blasts explode for splash damage,
    and Heavy Attack in midair slams down with a Ki shockwave.
- Health, stamina (run out and you must wait for it to refill), respawning enemies, and you get
  sent back to dry land if you fall into deep water.

## Where things live (for when you want to change stuff)

| What | File |
|---|---|
| Hero movement, combat, Ki, camera | `scripts/player/player.gd` |
| Ki blast projectile | `scripts/player/ki_blast.gd` |
| Droid behavior and the two droid types | `scripts/enemies/enemy.gd` |
| List of powers that items unlock | `scripts/game_state.gd` (`ABILITIES`) |
| Where the hero, enemies and items are placed; sky and sun | `scripts/main.gd` |
| The map (hills, lakes, trees, grass, scrap, crashed ship) | `scripts/world/terrain.gd` |
| The visual style | `shaders/` (`toon`, `terrain_toon`, `sky`, `water`, `grass`) |
| On-screen info | `scripts/ui/hud.gd` |
| Inventory screen | `scripts/ui/inventory.gd` |
| Shared UI colors and borders | `scripts/ui/ui_style.gd` |
| Textures, sky and 3D models | `assets/` (see `CREDITS.md`) |

Most numbers (speeds, damage, stamina costs, tree count, etc.) can also be changed without code:
open a scene, click a node, and edit the values in the **Inspector** panel on the right.

### Swapping in real models later

The hero's body is `assets/characters/hero_samurai.glb` (the older `hero.glb` is a fallback) and his animations come from
`assets/characters/ual_mannequin.glb`. Both are imported with Godot's humanoid retargeting
(the `*_bone_map.tres` files), so the animations fit any human model mapped the same way.
`scripts/player/hero_model.gd` plays them; change `MODEL_PATH` there to use another model. The droids are made of simple shapes built in code (with joints, animated in code). To use a real model, open
`scenes/player.tscn` (or `scenes/enemy.tscn`), add your model as a child node named **`Model`**,
and give the hero's model a child named **`WeaponPivot`** where the weapon should be.
The scripts will use your model instead of the placeholder.
Use `Toon.material(color)` (in `scripts/world/toon.gd`) to give a model the same painterly shading.

## Next steps (ideas)

- The first droid boss, and ship parts to collect
- More Ki forms and upgrades, more weapons
- Climbing and swimming
- A real 3D model for the hero (and droids), with hand-made animations
- Sound and music
