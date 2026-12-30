# BabelTower

A walkable Tower of Babel in **two engines**:

1. **Godot Engine 4.8 + Full 3D Collision Physics** (`godot/` & exported to `/godot/index.html`) — `CharacterBody3D` player physics, `HeightMapShape3D` terrain, trimesh spiral ramp & parapet collision, colonnade/wall/staircase/gallery collision, NPC capsule colliders, and interactive dynamic `RigidBody3D` props (stacked sandstone blocks, mud bricks, crates, clay amphorae, rolling cedar logs, and throwable stone blocks).
2. **Three.js Web Build** (`src/` & `/play.html`) — lightweight browser experience with brick kilns, a vaulted atrium, timber scaffolding, and a spiral ramp into the clouds.

The [GitHub Pages](https://jimskin03.github.io/BabelTower/) front page has a still from Overlook Ridge, a short flyover, the live Three.js build, and a link to the Godot 4.8 physics Web build.

## Run locally

### Web front page & Three.js build

```bash
npm install
npm run dev
```

- Front page: `/`
- Godot 4.8 Physics Web build: `/godot/index.html`
- Three.js build: `/play.html`

### Godot 4.8 Engine (native)

Requires Godot 4.8 (`godot` in `PATH`):

```bash
npm run godot:run          # Launch the 3D physics game directly in Godot
npm run godot:editor       # Open godot/project.godot in the Godot editor
npm run godot:test         # Run headless 3D collision physics verification tests
npm run godot:export-web   # Re-export WebGL2 build into public/godot/
npm run godot:export-linux # Export native Linux binary into build/linux/
```

## Controls

| Key | Action |
| --- | --- |
| WASD / arrows | Move |
| Mouse | Look (click to capture cursor) |
| Shift | Sprint |
| Space | Jump, or ascend while flying |
| C / Ctrl | Descend while flying |
| F | Toggle fly mode (disables gravity & collisions in Godot) |
| M | Toggle background music on / off (also clickable button in HUD) |
| V | Toggle 1st-person / 3rd-person character camera *(Godot)* |
| N | Switch playable rigged character archetype *(Godot)* |
| G / Right-Click | Toss a dynamic sandstone block *(Godot)* |
| R | Reset dynamic physics props *(Godot)* |
| 1–5 | Waypoints: overlook, kilns, atrium, ramp, summit |
| H | Hide the HUD |
| Esc | Release the cursor |

## Character Pipeline (Google Colab)

All 6 character `.glb` models (`brick_mason`, `bronze_guard`, `foreman`, `royal_scribe`, `temple_priest`, `water_carrier`) were recreated via [`scripts/colab_recreate_characters.py`](scripts/colab_recreate_characters.py) on Google Colab: Taubin body cleanup, `xatlas` UV unwrapping, 512×512 embedded PBR texture baking (albedo, tangent-space normal, ORM), 14-bone humanoid auto-rigging, looping `Idle` & `Walk` animations, and Cook-Torrance studio turnaround renders (`public/media/characters_sheet.png` and `public/media/characters_before_after.png`).

## Build

```bash
npm run build
npm run preview
```
