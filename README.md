# BabelTower

A walkable Tower of Babel built in **Godot Engine 4.8** (`godot/` & exported to `/godot/index.html`), featuring full 3D collision physics, a perpetual 5-minute construction cycle, a floating **Kingdom of Heaven** celestial citadel, and six playable rigged Mesopotamian characters.

The [GitHub Pages](https://jimskin03.github.io/BabelTower/) front page (`index.html`) showcases the overlook render, flyover reel, Kingdom of Heaven studio render, Colab character turnaround & gait sheets, and launches the Godot 4.8 WebGL2 build directly at `/godot/index.html`.

## Rendering Architecture

Godot 4.8 is the single primary build, targeting two renderers from one codebase:

- **Native Desktop — Forward+ (Vulkan)** (`forward_plus`, primary): volumetric atmospheric fog, SSAO contact occlusion, SSIL warm sandstone bounce fill, real-time SDFGI global illumination, SSR river reflections, restrained HDR glow/bloom, and 4096 4-split directional shadows.
- **Browser Export — WebGL2** (`gl_compatibility`, fallback): automatically exported to `public/godot/` with tuned golden-hour lighting and full physics parity so the game runs cleanly in the browser.

## Key Features

- **Full 3D Collision Physics**: `CharacterBody3D` player controller, `HeightMapShape3D` desert terrain, trimesh spiral ramp & parapet collision, colonnade/wall/staircase/gallery collision, NPC capsule colliders, and interactive dynamic `RigidBody3D` props (sandstone blocks, mud bricks, crates, clay amphorae, rolling cedar logs, and throwable stone blocks).
- **5-Minute Construction Cycle**: workers raise the monument tier by tier (`TowerBuilder.gd`) along with scaffolding, cranes, and the spiral ramp in a continuous 5-minute cycle (press `]` or click **Skip** in the HUD to jump straight to completion).
- **Kingdom of Heaven & Golden Stairway**: high above the summit sits a floating celestial citadel (`KingdomOfHeaven.gd`) with alabaster colonnades, ribbed golden domes, and luminous cathedral windows. When the tower completes, ascend the walkable **Golden Stairway** to the Gate of Heaven — crossing the threshold unleashes divine wrath and resets the cycle.
- **Playable Rigged Crews**: switch into 3rd-person view (`V`) and cycle between all 6 Mesopotamian archetypes (`N`).

## Run locally

### Godot 4.8 Engine (native Forward+ Vulkan)

Requires Godot 4.8 (`godot` in `PATH`):

```bash
npm run godot:run          # Launch the 3D physics game directly in Godot (Forward+ Vulkan)
npm run godot:editor       # Open godot/project.godot in the Godot editor
npm run godot:test         # Run headless 3D collision physics verification tests
npm run godot:export-web   # Export WebGL2 build into public/godot/
npm run godot:export-linux # Export native Linux binary into build/linux/
```

### Landing page & WebGL2 build (Vite)

```bash
npm install
npm run dev
```

- Front page: `/`
- Godot 4.8 WebGL2 build: `/godot/index.html`

## Controls

| Key | Action |
| --- | --- |
| WASD / Arrows | Move |
| Mouse | Look (click to capture cursor) |
| Shift | Sprint |
| Space | Jump, or ascend while flying |
| C / Ctrl | Descend while flying |
| F | Toggle fly mode (disables gravity & collisions) |
| V | Toggle 1st-person / 3rd-person character camera |
| N | Switch playable rigged character archetype |
| G / Right-Click | Toss a dynamic sandstone block |
| R | Reset dynamic physics props |
| ] | Skip construction cycle to completion |
| M | Toggle background music on / off (also clickable button in HUD) |
| 1–5 | Waypoints: overlook, kilns, atrium, ramp, summit |
| H | Hide / show the HUD |
| Esc | Release the cursor |

## Asset Pipelines (Google Colab)

- **Characters** — [`scripts/colab_recreate_characters.py`](scripts/colab_recreate_characters.py): recreates all 6 character `.glb` models (`brick_mason`, `bronze_guard`, `foreman`, `royal_scribe`, `temple_priest`, `water_carrier`) with Taubin body cleanup, `xatlas` UV unwrapping, 512×512 embedded PBR texture baking (albedo, tangent-space normal, ORM), **20-bone** geodesic-skinned humanoid auto-rigging, looping `Idle`, `Walk`, and `Run` animations, and studio renders (`public/media/characters_sheet.png`, `public/media/characters_gait_sheet.png`, `public/media/characters_before_after.png`).
- **Kingdom of Heaven Citadel** — [`scripts/colab_render_kingdom.py`](scripts/colab_render_kingdom.py): procedurally builds and studio-renders the floating celestial citadel (`public/models/kingdom_of_heaven.glb` and `public/media/kingdom_of_heaven_render.png`).
- **Audio** — [`scripts/generate_audio.py`](scripts/generate_audio.py): synthesizes background music and ambient/SFX audio assets.

## Build

```bash
npm run build
npm run preview
```
