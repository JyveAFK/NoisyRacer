# NoisyRacer: notes for Claude

- Read [CODEMAP.md](CODEMAP.md) first to find the right files, then open only the scripts you need.
- Any PR that adds, moves, renames or repurposes a script must update CODEMAP.md in the same PR.
- Never start building a feature before Jyve gives a go-ahead for that piece. Never export or build the game without asking first, test builds included.
- Code style: datatype prefixes (flt, int, bol, vc3...) plus explicit types, e.g. `var intLaps: int = 3`; never `:=`. No integer division warnings: where rounding down is meant, say so in the code.
- `addons/noise_terrain/` is copied unchanged from JyveAFK/NoisyTerrain: fix things there, not here.
- Never change `config/version` in `project.godot`: Jyve sets it by hand. PRs changing it kept causing merge conflicts.
- The island and its roads are invented: no real map data, race names or sponsors shipped with the game. Real places are only ever map files the player makes with JyveAFK/NoisyMapMaker or gets from a NoisyServer, in `user://places`: never commit one. Their data is under the Open Database License: always show its credits, and never forbid sharing a map file.
