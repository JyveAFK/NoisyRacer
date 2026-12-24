class_name IslandSettings
extends NoiseTerrainSettings
## The shape of the island: NoiseTerrain's recipe, replaced by one island of a fixed size in open
## sea. Everything about it comes from `seed`: the coast, a wide bay with flat land for a town, the
## main mountain standing behind the bay (so the road down it looks over the town and the sea), a
## line of lower hills, glens, woods and cliffs.
##
## Drop it in:
##   1. Make an IslandSettings resource (or use game/island/island.tres) and put it in a NoiseTerrain
##      node's `settings`.
##   2. Give that NoiseTerrain a ShaderMaterial with game/shaders/island_terrain.gdshader as its
##      `terrain_material` (moorland, fields and beaches).
##   3. NoiseTerrain calls prepare() by itself. The first time it works out the whole island and saves
##      it (see IslandMap); after that it loads the saved one. map_progress tells a loading screen.
##
## shape_height() is the slow, exact shape. height(), which the terrain calls, reads the map and adds
## small bumps. The NoiseTerrainSettings groups "Biome noise", "Detail noise" and "Lakes" are not used.
## Change what shape_height() gives for the same settings and you must raise INT_VERSION, or players
## keep the island they saved.

## Sent while the map is made: 0 to 1.
signal map_progress(fltDone: float)

## Raise this when the code below gives a different island for the same settings.
const INT_VERSION: int = 1
## Settings that change nothing in the saved map, so changing them doesn't make it again.
const ARR_NOT_IN_MAP: Array[String] = ["bolSaveMap", "tree_line", "snow_line", "fltBumps", "fltWoodScale", "fltWoodCover"]
## Height of the sea bed away from the coast (m).
const FLT_SEA_BED: float = -60.0
## How far the shore slopes out before the sea bed is flat (m).
const FLT_SHELF: float = 1500.0

@export_group("Island")
## Half the island's width and length (m), before the coast is made ragged.
@export var vc2HalfSize: Vector2 = Vector2(6000.0, 10000.0)
## Most the island is turned from north-south, either way (degrees).
@export_range(0.0, 20.0) var fltMostTilt: float = 20.0
## How far in and out the coast wanders (m), and metres across one headland.
@export var fltCoastWander: float = 850.0
@export var fltCoastScale: float = 5200.0
## Height of the cliffs where the coast is steep (m).
@export var fltCliffHeight: float = 45.0

@export_group("Bay and town")
## Radius of the bay (m).
@export var fltBayRadius: float = 1700.0
## The land is kept low and smooth this far from the middle of the bay, for the town (m).
@export var fltTownReach: float = 3600.0

@export_group("Mountains")
## Height of the main mountain (m).
@export var fltPeakHeight: float = 610.0
## Metres from the middle of the bay to the top of the main mountain.
@export var fltPeakFromBay: float = 5500.0
## Metres from the top to where the main mountain has mostly levelled out.
@export var fltPeakWidth: float = 2100.0
## Height of the line of hills running along the island (m), and how wide it is.
@export var fltHillHeight: float = 330.0
@export var fltHillWidth: float = 2100.0
## Depth of the glens cut into the hills (m).
@export var fltGlenDepth: float = 95.0

@export_group("Lowland")
## Height the land climbs to between the shore and the hills (m), and how much it rolls.
@export var fltLowlandHeight: float = 55.0
@export var fltLowlandRoll: float = 26.0
## Small bumps added to the saved map (m).
@export var fltBumps: float = 0.7

@export_group("Woods")
## Metres across one wood, and the share of the low ground that is wooded.
@export var fltWoodScale: float = 620.0
@export_range(0.0, 1.0) var fltWoodCover: float = 0.24

@export_group("Saved map")
## Keep the finished map in user://maps and load it next time.
@export var bolSaveMap: bool = true

## Made from the seed by prepare(). World positions, x and z.
var vc2Bay: Vector2 = Vector2.ZERO
var vc2Peak: Vector2 = Vector2.ZERO
var vc2HillsFrom: Vector2 = Vector2.ZERO
var vc2HillsTo: Vector2 = Vector2.ZERO
var fltTilt: float = 0.0
## The spot high on the mountain that sees most of the town land and beach round the bay.
var vc2View: Vector2 = Vector2.ZERO
## True when prepare() loaded a saved map instead of making one.
var bolMapWasSaved: bool = false

## The map (see IslandMap). Whole numbers because thread_copy() shares these between threads, but
## copies arrays of floats for every cell, which would be far too slow at this size.
var _intMap: PackedInt32Array = PackedInt32Array()
var _bolMapReady: bool = false
var _nseCoast: FastNoiseLite = FastNoiseLite.new()
var _nseShore: FastNoiseLite = FastNoiseLite.new()
var _nseCliff: FastNoiseLite = FastNoiseLite.new()
var _nseRoll: FastNoiseLite = FastNoiseLite.new()
var _nseHills: FastNoiseLite = FastNoiseLite.new()
var _nseGlen: FastNoiseLite = FastNoiseLite.new()
var _nseWood: FastNoiseLite = FastNoiseLite.new()
var _nseBumps: FastNoiseLite = FastNoiseLite.new()


func prepare() -> void:
	_bolMapReady = false
	await super.prepare()
	_setup(_nseCoast, 40, 1.0 / fltCoastScale, 4, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseShore, 41, 1.0 / 900.0, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseCliff, 42, 1.0 / 3800.0, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseRoll, 43, 1.0 / 1500.0, 4, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseHills, 44, 1.0 / 2400.0, 5, FastNoiseLite.FRACTAL_FBM)
	_nseHills.fractal_gain = 0.4 # Rounded moors rather than crags.
	_setup(_nseGlen, 45, 1.0 / 3600.0, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseWood, 46, 1.0 / fltWoodScale, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseBumps, 47, 1.0 / 42.0, 2, FastNoiseLite.FRACTAL_FBM)
	_place_landmarks()
	var objMap: IslandMap = IslandMap.new()
	objMap.progress.connect(func(fltDone: float) -> void: map_progress.emit(fltDone))
	_intMap = await objMap.fetch(self, bolSaveMap)
	bolMapWasSaved = objMap.bolWasSaved
	_bolMapReady = true
	_find_view()


## Tries spots on the mountain's bay side and keeps the one that sees most of the town land; higher
## is better where they see the same.
func _find_view() -> void:
	var vc2ToBay: Vector2 = (vc2Bay - vc2Peak).normalized()
	var arrTown: Array[Vector2] = town_points()
	var fltBest: float = -INF
	for intTurn: int in range(-5, 6):
		for intOut: int in range(3, 14):
			var vc2At: Vector2 = vc2Peak + vc2ToBay.rotated(float(intTurn) * 0.16) * fltPeakWidth * float(intOut) * 0.1
			var fltGround: float = height(vc2At.x, vc2At.y)
			if fltGround < fltPeakHeight * 0.45:
				continue
			var intSeen: int = 0
			for vc2Spot: Vector2 in arrTown:
				if can_see(vc2At, 6.0, vc2Spot):
					intSeen += 1
			var fltScore: float = float(intSeen) + fltGround * 0.004
			if fltScore > fltBest:
				fltBest = fltScore
				vc2View = vc2At


## Spots over the beach and the town land, round the mountain's side of the bay.
func town_points() -> Array[Vector2]:
	var vc2In: Vector2 = (vc2Peak - vc2Bay).normalized()
	var arrPoints: Array[Vector2] = []
	for fltOut: float in [150.0, 800.0]:
		for intSide: int in 9:
			arrPoints.append(vc2Bay + vc2In.rotated((float(intSide) - 4.0) * 0.2) * (fltBayRadius + fltOut))
	return arrPoints


## Is there a clear line from fltUp metres above one spot to just above another?
func can_see(vc2From: Vector2, fltUp: float, vc2To: Vector2) -> bool:
	var fltFrom: float = height(vc2From.x, vc2From.y) + fltUp
	var fltTo: float = maxf(height(vc2To.x, vc2To.y), sea_level) + 3.0
	var intSteps: int = int(vc2From.distance_to(vc2To) / 30.0)
	for intStep: int in range(1, intSteps):
		var fltT: float = float(intStep) / float(intSteps)
		var vc2At: Vector2 = vc2From.lerp(vc2To, fltT)
		if height(vc2At.x, vc2At.y) > lerpf(fltFrom, fltTo, fltT):
			return false
	return true


## Where the bay, the mountain and the hills go. The bay is on one of the long sides, away from the
## ends; the mountain stands straight inland from it; the hills run on along the island.
func _place_landmarks() -> void:
	var rngPlace: RandomNumberGenerator = RandomNumberGenerator.new()
	rngPlace.seed = hash(Vector2i(seed, 5381))
	fltTilt = deg_to_rad(rngPlace.randf_range(-fltMostTilt, fltMostTilt))
	var fltSide: float = 1.0 if rngPlace.randf() < 0.5 else -1.0
	var fltAlong: float = rngPlace.randf_range(-0.45, 0.45)
	var vc2Shore: Vector2 = Vector2(fltSide * sqrt(1.0 - fltAlong * fltAlong), fltAlong) * vc2HalfSize
	var vc2In: Vector2 = Vector2(-vc2Shore.x / (vc2HalfSize.x * vc2HalfSize.x), -vc2Shore.y / (vc2HalfSize.y * vc2HalfSize.y)).normalized()
	vc2Bay = (vc2Shore - vc2In * fltBayRadius * 0.1).rotated(fltTilt)
	vc2Peak = vc2Bay + vc2In.rotated(fltTilt) * fltPeakFromBay
	# The hills run from the mountain towards the far end, and a little way the other way.
	var fltWay: float = -1.0 if fltAlong > 0.0 else 1.0
	vc2HillsFrom = vc2Peak + Vector2(-fltSide * 500.0, -fltWay * vc2HalfSize.y * 0.2).rotated(fltTilt)
	vc2HillsTo = Vector2(-fltSide * vc2HalfSize.x * 0.12, fltWay * vc2HalfSize.y * 0.6).rotated(fltTilt)


## Metres inland from the coast (roughly), negative out at sea. Safe on any thread after prepare().
func inland(fltX: float, fltZ: float) -> float:
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	var vc2Warped: Vector2 = vc2At + Vector2(_nseCoast.get_noise_2d(fltX, fltZ), _nseCoast.get_noise_2d(fltX + 31000.0, fltZ - 17000.0)) * fltCoastWander * 1.6
	var vc2Own: Vector2 = vc2Warped.rotated(-fltTilt)
	# How far out this is along its own direction, in metres to the ellipse.
	var fltReach: float = (vc2Own / vc2HalfSize).length()
	var fltIn: float = (1.0 - fltReach) * vc2Own.length() / maxf(fltReach, 0.001) if fltReach > 0.05 else vc2HalfSize.x
	var fltFromBay: float = vc2At.distance_to(vc2Bay) - fltBayRadius
	return _smooth_min(fltIn, fltFromBay, 700.0) + _nseShore.get_noise_2d(fltX, fltZ) * 130.0


## The exact ground height, without the map. Safe on any thread after prepare().
func shape_height(fltX: float, fltZ: float) -> float:
	var fltIn: float = inland(fltX, fltZ)
	if fltIn <= 0.0: # The shore slopes gently, then drops to the sea bed.
		var fltOut: float = minf(-fltIn / FLT_SHELF, 1.0)
		return sea_level + lerpf(-fltOut * 40.0, FLT_SEA_BED, smoothstep(0.0, 1.0, fltOut))
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	var fltTown: float = smoothstep(fltTownReach, fltTownReach * 0.72, vc2At.distance_to(vc2Bay))
	# Beaches, or cliffs where the coast is steep (never round the bay).
	var fltCliff: float = smoothstep(0.05, 0.3, _nseCliff.get_noise_2d(fltX, fltZ)) * (1.0 - fltTown)
	var fltH: float = sea_level + minf(fltIn * 0.035, 5.0) + smoothstep(0.0, 90.0, fltIn) * fltCliff * fltCliffHeight
	# The lowland, flatter where the town will be.
	fltH += smoothstep(60.0, 2600.0, fltIn) * fltLowlandHeight * (1.0 - 0.45 * fltTown)
	var fltRoll: float = _nseRoll.get_noise_2d(fltX, fltZ) + 0.25
	fltH += fltRoll * fltLowlandRoll * smoothstep(80.0, 900.0, fltIn) * (1.0 - 0.85 * fltTown)
	# The mountain and the hills.
	var fltRough: float = _nseHills.get_noise_2d(fltX, fltZ)
	var fltRoom: float = smoothstep(150.0, 2200.0, fltIn)
	var fltPeak: float = _mound(vc2At.distance_to(vc2Peak) * (1.0 + 0.35 * fltRough), fltPeakWidth)
	var vc2Near: Vector2 = Geometry2D.get_closest_point_to_segment(vc2At, vc2HillsFrom, vc2HillsTo)
	var fltHills: float = _mound(vc2At.distance_to(vc2Near), fltHillWidth) * fltRoom
	var fltHillTop: float = fltHills * fltHillHeight * (0.85 + 1.1 * fltRough) * (1.0 - 0.85 * fltTown)
	var fltPeakTop: float = fltPeak * maxf(fltPeakHeight - fltLowlandHeight, 0.0) * (1.0 + 0.12 * fltRough) * smoothstep(0.0, 900.0, fltIn) * (1.0 - 0.75 * fltTown)
	# (Rounded less where both are low, or the rounding would lift the flat land.)
	var fltHigh: float = -_smooth_min(-fltHillTop, -fltPeakTop, clampf(fltHillTop + fltPeakTop, 1.0, 120.0))
	# Glens: long winding valleys, cut deepest half way up the hills.
	var fltAcross: float = _nseGlen.get_noise_2d(fltX, fltZ) / 0.3
	var fltGlen: float = exp(-fltAcross * fltAcross * 4.0)
	var fltShoulder: float = smoothstep(20.0, 200.0, fltHigh) * (1.0 - fltPeak * fltPeak) * (1.0 - fltTown)
	return fltH + fltHigh - fltGlen * fltShoulder * minf(fltGlenDepth, fltHigh * 0.6)


## 1 at the middle, easing to 0 (a rounded, moorland sort of hill).
static func _mound(fltDistance: float, fltWidth: float) -> float:
	var fltT: float = fltDistance / fltWidth
	return exp(-fltT * fltT * 0.9)


static func _smooth_min(fltA: float, fltB: float, fltK: float) -> float:
	var fltT: float = maxf(fltK - absf(fltA - fltB), 0.0) / fltK
	return minf(fltA, fltB) - fltT * fltT * fltK * 0.25


## NoiseTerrainSettings.height() calls this, then adds any cell overrides.
func _noise_height(fltX: float, fltZ: float) -> float:
	var fltH: float = 0.0
	if _bolMapReady:
		# Between the four nearest points of the map. Written out here, not in a function: this
		# runs about a million times while the world is built.
		var fltU: float = (fltX + IslandMap.FLT_HALF_X) / IslandMap.FLT_STEP
		var fltV: float = (fltZ + IslandMap.FLT_HALF_Z) / IslandMap.FLT_STEP
		var intU: int = floori(fltU)
		var intV: int = floori(fltV)
		if intU < 0 or intV < 0 or intU >= IslandMap.INT_WIDE - 1 or intV >= IslandMap.INT_LONG - 1:
			return sea_level + FLT_SEA_BED
		fltU -= float(intU)
		fltV -= float(intV)
		var intAt: int = intV * IslandMap.INT_WIDE + intU
		var fltTop: float = float(_intMap[intAt]) * (1.0 - fltU) + float(_intMap[intAt + 1]) * fltU
		intAt += IslandMap.INT_WIDE
		var fltBottom: float = float(_intMap[intAt]) * (1.0 - fltU) + float(_intMap[intAt + 1]) * fltU
		fltH = (fltTop * (1.0 - fltV) + fltBottom * fltV) * IslandMap.FLT_UNIT + IslandMap.FLT_LOWEST
	else:
		fltH = shape_height(fltX, fltZ)
	if fltH > sea_level + 3.0:
		fltH += _nseBumps.get_noise_2d(fltX, fltZ) * fltBumps * smoothstep(sea_level + 3.0, sea_level + 15.0, fltH)
	return fltH


## Where woods grow: above about 0.46. The island shader takes its colours from the height, so this
## is only about trees. Kept above 0.3, dry land to the terrain.
func moisture(fltX: float, fltZ: float) -> float:
	return clampf(_nseWood.get_noise_2d(fltX, fltZ) * 0.9 + 0.5 + (fltWoodCover - 0.5) * 0.5, 0.3, 1.0)


## A number that changes whenever the island would: the saved map is only used if it matches.
func map_key() -> int:
	var arrParts: Array = [INT_VERSION]
	arrParts.append_array(IslandMap.layout())
	for dicProperty: Dictionary in get_property_list():
		var intUsage: int = int(dicProperty.usage)
		if (intUsage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (intUsage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var strName: String = str(dicProperty.name)
		if strName in ARR_NOT_IN_MAP:
			continue
		var varValue: Variant = get(strName)
		if varValue is int or varValue is float or varValue is Vector2:
			arrParts.append("%s=%s" % [strName, var_to_str(varValue)])
	return hash(arrParts)


## Good places to look from, for the fly camera: name, world x and z, metres above the ground, and
## the world x and z to look at with how far down (degrees).
func viewpoints() -> Array[Dictionary]:
	var vc2ToBay: Vector2 = (vc2Bay - vc2Peak).normalized()
	var vc2Across: Vector2 = vc2ToBay.orthogonal()
	var vc2Middle: Vector2 = (vc2HillsFrom + vc2HillsTo) * 0.5
	return [
		{"name": "The view from the mountain", "at": vc2View, "up": 6.0, "to": vc2Bay, "down": 7.0},
		{"name": "Over the bay", "at": vc2Bay - vc2ToBay * 600.0 + vc2Across * 900.0, "up": 260.0, "to": vc2Peak, "down": 4.0},
		{"name": "Town fields", "at": vc2Bay - vc2ToBay * (fltBayRadius + 1500.0), "up": 25.0, "to": vc2Bay - vc2Across * 900.0, "down": 4.0},
		{"name": "Along the hills", "at": vc2Middle, "up": 60.0, "to": vc2Peak, "down": 6.0},
		{"name": "The whole island", "at": Vector2(vc2Bay.x * 2.1, vc2Bay.y + 5000.0), "up": 5200.0, "to": Vector2.ZERO, "down": 24.0},
	]
