# PAWS & TRAPS (Troll Cat Adventure)

A **3D Third-Person Troll Adventure** game built with **Godot Engine 4.8** (Jolt Physics, 60+ FPS).  
Play as a tiny black cat with a red bell collar trying to make its way home to its cozy cardboard box inside a giant house, navigating through 3 zones packed with unexpected traps in a warm late-afternoon stylized look inspired by *Trees Hate You*.

## Getting Started (For Collaborators)

1. Install **Godot Engine 4.8 (Standard)**.
2. Clone this repository:
   ```bash
   git clone https://github.com/cendol-dawet/paws-and-traps.git
   ```
3. Open the Godot Project Manager → **Import** → select `project.godot`.
4. Press **F5** to run the project — the Main Scene opens `scenes/main_menu.tscn` automatically.

## Controls

- **W / A / S / D** or **Arrow Keys**: 8-directional camera-relative movement
- **Mouse** or **Q / E**: Rotate third-person camera
- **Space**: Jump
- **ESC**: Return to Main Menu

## Project Structure

- `scenes/main_menu.tscn` — 3D Main Menu (wooden signpost buttons, Checkpoint Selector, Master Volume Settings)
- `scenes/zone_1_street.tscn` — **Zone 1: Giant Suburban Street** (parked cars, street & tree traps, 3-way decoy fork)
- `scenes/zone_2_garden.tscn` — **Zone 2: Giant Mansion Garden** (pop-up cucumbers, fountain & scenic lake with water shader, chasing headbutt pine tree AI)
- `scenes/zone_3_house.tscn` — **Zone 3: Giant House Interior (Dollhouse View)** (living room, 2-door hallway, checkered kitchen with solid toasters, final room with 2 safe ottomans & 2× troll `finish_box.tscn`)
- `scenes/traps/` & `scripts/traps/` — 13 interactive trap types
- `scripts/game_manager.gd` & `scripts/audio_manager.gd` — Autoloads for save/load (`user://savegame.cfg`), checkpoints, and procedural SFX/BGM audio
- `shaders/` — `wind_grass.gdshader` (wind-animated 3D grass) & `realistic_water.gdshader` (rippling translucent water)
- `Storyboard_PAWS_and_TRAPS.docx` — Official 16-panel in-game storyboard & presentation guide
