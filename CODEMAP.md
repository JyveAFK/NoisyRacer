# NoisyRacer code map

Where things are. What it is and the keys: [README.md](README.md). Every script starts with a `##` header saying what it is and how to drop it in.
**Keep this file current:** a PR that adds, moves, renames or repurposes a script updates it.

## How it fits together

- `game/main.tscn` is the start scene. The sun, WorldEnvironment, sky, camera and terrain are nodes in it, to adjust in the editor.
- `NoiseTerrain` (the addon) draws the ground, sea and trees round the camera. It asks `IslandSettings` for every height.
- `IslandSettings` makes the island from `seed`: `prepare()` places the bay, mountain and hills, then gets the map of heights from `IslandMap`, which loads it from `user://maps` or makes and saves it. `height()` reads that map.
- The world has a floating origin: world positions are the island's, scene positions are the nodes'. `NoiseTerrain.to_world()` and `get_origin()` convert.

## Files

| File | What it does |
| --- | --- |
| `game/main.gd` | Connects the scene: puts the camera at the first viewpoint once the island is known. |
| `game/island/island_settings.gd` (`IslandSettings`) | The island's shape (`shape_height()`), where woods grow, the viewpoints, and the key that says which saved map fits. |
| `game/island/island_map.gd` (`IslandMap`) | The grid of heights: made on worker threads, saved, loaded and checked. |
| `game/island/island.tres` | The island in use, and its seed (locked to 1 while testing). |
| `game/shaders/island_terrain.gdshader` | Ground colours: fields and hedges, moor, gorse, rock, beach. Its `vertex()` is a copy of the addon's `terrain.gdshader`. |
| `game/camera/fly_camera.gd` (`FlyCamera`) | Free flight and the viewpoint keys. |
| `game/ui/loading_screen.gd`, `view_hud.gd` | Start-up progress, and the read-out. |
| `addons/noise_terrain/` | Streamed terrain, trees and clouds, copied unchanged from JyveAFK/NoisyTerrain (its code map is there). |

## Tools (`godot --headless --path . -s tools/<name>.gd`; options at the top of each)

- `check_scripts.gd`: every script, shader and scene loads.
- `island_check.gd`: the island's shape for any seeds, the view from the mountain, the saved map. Can draw a map.
- `screenshot.gd`: pictures from the viewpoints (needs a display, so without `--headless`).

## Where to start for common jobs

- **Shape of the island:** the settings in `island.tres`, then `shape_height()` in `island_settings.gd`. Changed the code? Raise `INT_VERSION`, or the old saved map is used. Check with `island_check.gd`.
- **Another seed:** `seed` in `island.tres`.
- **Ground colours:** the shader's settings on the NoiseTerrain's material in `main.tscn`.
- **Woods:** `fltWoodCover` and `tree_line` in `island.tres`; the tree itself is on the NoiseTerrain node.
