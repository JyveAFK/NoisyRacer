# NoisyRacer

Motorbike road racing against the clock on an invented island, made from a seed. Made for Godot 4.8 (Forward+).

**So far (steps 1 and 2):** the island and its public roads, to fly round or ride along. No bikes yet.

Open the project and press Play. The first start works out the island and its roads and saves them in `user://maps` (about 10 MB); later starts load them.

## Keys

| Key | |
| --- | --- |
| R | Ride along the chosen route at racing speed, and stop again |
| N | Next route |
| Mouse wheel | Pace while riding, speed while flying |
| 1 to 9 | Viewpoints: from the mountain, over the bay, town fields, along the hills, the central valley, the northern plain, the mountain road from above, a closed junction, the whole island |
| Right mouse or Tab | Look |
| W A S D, E, Q, Shift | Fly, up, down, fast |
| H | Hide the read-out |

## The island

About 17 by 49 km and 590 square km, close to the Isle of Man's size, but invented: no real map data. The seed decides the coast, a wide bay with gentle land for a town, the main mountain (about 600 m) behind the bay, hills parted by a central valley, a flat northern plain, glens, woods, beaches and cliffs. The seed is locked to 1 in `game/island/island.tres` while testing.

To make it all again, delete the files in `user://maps`, or change any setting that shapes the island.

## The roads

Twelve public roads, about 135 km, meeting at eight places. A route is a list of them; every other road it passes is closed with barriers. Lap times are estimates from the corners, braking and hills.

| Route | Miles | About |
| --- | --- | --- |
| Test lap: bay, coast, up the link road and down the mountain | 11.9 | 6 min |
| Full course: over the mountain, the plain, the west coast and the valley | 42.2 | 20 min |
| Full course and southern hills | 55.9 | 27 min |
| Northern plain lap | 20.3 | 10 min |

Terrain, sea, clouds and trees are from [NoisyTerrain](https://github.com/JyveAFK/NoisyTerrain). Where things are in the code: [CODEMAP.md](CODEMAP.md).
