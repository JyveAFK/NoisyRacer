# NoisyRacer

Motorbike road racing against the clock on an invented island, made from a seed. Made for Godot 4.8 (Forward+).

**So far (step 1):** the island, to fly round. No roads or bikes yet.

Open the project and press Play. The first start works out the island and saves it in `user://maps` (about 7 MB); later starts load it.

## Keys

| Key | |
| --- | --- |
| 1 to 5 | Viewpoints: from the mountain, over the bay, town fields, along the hills, the whole island |
| Right mouse or Tab | Look |
| W A S D, E, Q | Fly, up, down |
| Shift, mouse wheel | Fast, change speed |
| H | Hide the read-out |

## The island

About 12 by 20 km. The seed decides the coast, a wide bay with gentle land for a town, the main mountain (about 600 m) behind the bay, a line of hills, glens, woods, beaches and cliffs. The seed is locked to 1 in `game/island/island.tres` while testing.

To make the map again, delete the file in `user://maps`, or change any setting that shapes the island.

Terrain, sea, clouds and trees are from [NoisyTerrain](https://github.com/JyveAFK/NoisyTerrain). Where things are in the code: [CODEMAP.md](CODEMAP.md).
