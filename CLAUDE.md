# NoisyRacer: notes for Claude

- Read [CODEMAP.md](CODEMAP.md) first to find the right files, then open only the scripts you need.
- Any PR that adds, moves, renames or repurposes a script must update CODEMAP.md in the same PR.
- Never start building a feature before Jyve gives a go-ahead for that piece. Never export or build the game without asking first, test builds included.
- Code style: datatype prefixes (flt, int, bol, vc3...) plus explicit types, e.g. `var intLaps: int = 3`; never `:=`. No integer division warnings: where rounding down is meant, say so in the code.
- `addons/noise_terrain/` is copied unchanged from JyveAFK/NoisyTerrain: fix things there, not here.
- Every PR sets `config/version` in `project.godot` to its own PR number (the read-out shows it), so Jyve can tell which build is running.
- The island and its roads are invented: no real map data, race names or sponsors.
