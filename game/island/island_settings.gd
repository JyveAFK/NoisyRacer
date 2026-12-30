class_name IslandSettings
extends NoiseTerrainSettings
## The shape of the island: NoiseTerrain's recipe, replaced by one island of a fixed size in open
## sea. Everything about it comes from `seed`: the coast, a wide bay with flat land for a town, the
## main mountain standing behind the bay (so the road down it looks over the town and the sea), a
## line of lower hills parted by a central valley, a flat plain in the north, glens, woods and cliffs.
## North is -z. The roads (RoadNet) are planned on the finished land, and height() levels it under them.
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
const INT_VERSION: int = 2
## Settings that change nothing in the saved map, so changing them doesn't make it again.
const ARR_NOT_IN_MAP: Array[String] = ["bolSaveMap", "tree_line", "snow_line", "fltBumps", "fltWoodScale", "fltWoodCover", "fltFlagsNear", "fltFlagsApart", "fltFlagsStraight", "fltFlagsEvery", "intPhoneBoxOneIn", "fltPhoneBoxApart"]
## Height of the sea bed away from the coast (m).
const FLT_SEA_BED: float = -60.0
## No tree stands closer than this to the middle of a road (m).
const FLT_NO_TREES: float = 11.0
## No field hedge or wall comes closer than this to the middle of a road (m). The roadsides' own hedges,
## walls and banks (RoadSides) reach about 11 m out.
const FLT_NO_HEDGES: float = 16.0
## How far the shore slopes out before the sea bed is flat (m).
const FLT_SHELF: float = 1500.0

@export_group("Island")
## Half the island's width and length (m), before the coast is made ragged.
@export var vc2HalfSize: Vector2 = Vector2(7900.0, 24500.0)
## Most the island is turned from north-south, either way (degrees).
@export_range(0.0, 20.0) var fltMostTilt: float = 20.0
## How far in and out the coast wanders (m), and metres across one headland.
@export var fltCoastWander: float = 1500.0
@export var fltCoastScale: float = 9500.0
## Height of the cliffs where the coast is steep (m).
@export var fltCliffHeight: float = 45.0

@export_group("Bay and town")
## Radius of the bay (m).
@export var fltBayRadius: float = 2200.0
## The land is kept low and smooth this far from the middle of the bay, for the town (m).
@export var fltTownReach: float = 4400.0

@export_group("Mountains")
## Height of the main mountain (m).
@export var fltPeakHeight: float = 610.0
## Metres from the middle of the bay to the top of the main mountain.
@export var fltPeakFromBay: float = 7600.0
## Metres from the top to where the main mountain has mostly levelled out.
@export var fltPeakWidth: float = 2700.0
## Height of the line of hills running along the island (m), and how wide it is.
@export var fltHillHeight: float = 350.0
@export var fltHillWidth: float = 3000.0
## Depth of the glens cut into the hills (m).
@export var fltGlenDepth: float = 115.0

@export_group("Plain and central valley")
## How flat the north end is, beyond the hills: 0 as anywhere else, 1 almost level.
@export_range(0.0, 1.0) var fltPlainFlat: float = 0.8
## How completely the central valley parts the hills in two: 0 not at all, 1 down to the lowland.
@export_range(0.0, 1.0) var fltValleyCut: float = 1.0
## Metres from the mountain south to the middle of the valley, and how wide the valley is.
@export var fltValleyFromPeak: float = 11500.0
@export var fltValleyWidth: float = 2200.0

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

@export_group("Strings of flags")
## In towns and villages, over the road this near to where the routes start and finish (m), and so far apart there.
@export var fltFlagsNear: float = 250.0
@export var fltFlagsApart: float = 72.0
## Elsewhere only on a straight of at least this length (m), and at least so far from any others.
@export var fltFlagsStraight: float = 200.0
@export var fltFlagsEvery: float = 900.0

@export_group("Telephone boxes")
## In the towns and villages of real British places: one in so many side streets has a red telephone box (0: none), and no
## two are nearer to each other than this (m).
@export var intPhoneBoxOneIn: int = 4
@export var fltPhoneBoxApart: float = 300.0

@export_group("Saved map")
## Keep the finished map in user://maps and load it next time.
@export var bolSaveMap: bool = true

## Made from the seed by prepare(). World positions, x and z.
var vc2Bay: Vector2 = Vector2.ZERO
var vc2Peak: Vector2 = Vector2.ZERO
var vc2HillsFrom: Vector2 = Vector2.ZERO
var vc2HillsTo: Vector2 = Vector2.ZERO
var fltTilt: float = 0.0
## How far along the island (its own z, before it is tilted) the mountain and the valley are.
var fltPeakAlong: float = 0.0
var fltValleyAlong: float = 0.0
## The spot high on the mountain that sees most of the town land and beach round the bay.
var vc2View: Vector2 = Vector2.ZERO
## True when prepare() loaded a saved map instead of making one.
var bolMapWasSaved: bool = false
## The public roads. The land is levelled under them by height(); natural_height() is without them.
var objRoads: RoadNet = null
## Beach lies below about this height above the sea (m), for the ground's shader.
var fltBeachTop: float = 4.2
## Set before prepare(): only the land and the lines of the roads are wanted, not what stands beside them (IslandBuilder).
var bolLookOnly: bool = false

## The map (see IslandMap). Whole numbers because thread_copy() shares these between threads, but
## copies arrays of floats for every cell, which would be far too slow at this size.
var _intMap: PackedInt32Array = PackedInt32Array()
var _bolMapReady: bool = false
var _objGround: RoadGround = null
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
	_objGround = null
	await super.prepare()
	_setup(_nseCoast, 40, 1.0 / fltCoastScale, 4, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseShore, 41, 1.0 / 900.0, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseCliff, 42, 1.0 / 5000.0, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseRoll, 43, 1.0 / 1800.0, 4, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseHills, 44, 1.0 / 3000.0, 5, FastNoiseLite.FRACTAL_FBM)
	_nseHills.fractal_gain = 0.4 # Rounded moors rather than crags.
	_setup(_nseGlen, 45, 1.0 / 4200.0, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseWood, 46, 1.0 / fltWoodScale, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseBumps, 47, 1.0 / 42.0, 2, FastNoiseLite.FRACTAL_FBM)
	await _load_land()


## The heights and then the roads on them. PlaceSettings has its own.
func _load_land() -> void:
	_place_landmarks()
	var objMap: IslandMap = IslandMap.new()
	objMap.progress.connect(func(fltDone: float) -> void: map_progress.emit(fltDone))
	_intMap = await objMap.fetch(self, bolSaveMap)
	bolMapWasSaved = objMap.bolWasSaved
	_bolMapReady = true
	_find_view()
	var objNet: RoadNet = RoadNet.new()
	if bolLookOnly:
		await objNet.sketch(self, bolSaveMap)
	else:
		await objNet.fetch(self, bolSaveMap)
	objRoads = objNet
	_objGround = objNet.objGround


## What to call it in a sentence.
func land_name() -> String:
	return "the island"


## The same as a heading.
func title() -> String:
	return IslandList.title_of(seed)


## The map's own numbers, as IslandMap stores them.
func land_heights() -> PackedInt32Array:
	return _intMap


## What its lap times and ghosts are filed under.
## The buildings of a real place (PlaceSettings), or null: RoadPlaces then invents some.
func real_houses() -> RealHouses:
	return null


## The bus stops of a real place, as PlaceMap.arrStops has them.
func real_stops() -> Array[Dictionary]:
	return []


## Do red telephone boxes stand here? (RoadPlaces)
func has_phone_boxes() -> bool:
	return false


## The railway of a real place, as its map file has it, or empty: RailNet reads it.
func real_rails() -> Dictionary:
	return {}


func file_key() -> String:
	return str(seed)


## Two computers with the same number here have the same roads for the same seed.
func roads_version() -> int:
	return RoadNet.INT_VERSION


## What lays its roads. (LakeSettings has another.)
func new_planner() -> RoadPlanner:
	return RoadPlanner.new()


## The road over the mountain, by its number: the one with the view of the town and the water.
func view_road() -> int:
	return 1


## The roads that get a stretch of dual carriageway: see IslandRoads.
func dual_roads() -> Array[int]:
	return IslandRoads.ARR_DUALS


## The roads are there now, but nothing on or beside them yet.
func roads_ready(_arrRoads: Array[RoadLine]) -> void:
	pass


## Each thread needs its own look at the roads, or they queue up for it.
func thread_copy() -> NoiseTerrainSettings:
	var resCopy: IslandSettings = super.thread_copy() as IslandSettings
	if _objGround != null:
		resCopy._objGround = _objGround.thread_view()
	return resCopy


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


## Where the bay, the mountain, the hills and the valley go. The bay is on one of the long sides, in the
## northern half; the mountain stands straight inland from it; the hills run on south from there.
func _place_landmarks() -> void:
	var rngPlace: RandomNumberGenerator = RandomNumberGenerator.new()
	rngPlace.seed = hash(Vector2i(seed, 5381))
	fltTilt = deg_to_rad(rngPlace.randf_range(-fltMostTilt, fltMostTilt))
	var fltSide: float = 1.0 if rngPlace.randf() < 0.5 else -1.0
	var fltAlong: float = rngPlace.randf_range(-0.42, -0.22)
	var vc2Shore: Vector2 = Vector2(fltSide * sqrt(1.0 - fltAlong * fltAlong), fltAlong) * vc2HalfSize
	var vc2In: Vector2 = Vector2(-vc2Shore.x / (vc2HalfSize.x * vc2HalfSize.x), -vc2Shore.y / (vc2HalfSize.y * vc2HalfSize.y)).normalized()
	vc2Bay = (vc2Shore - vc2In * fltBayRadius * 0.1).rotated(fltTilt)
	vc2Peak = vc2Bay + vc2In.rotated(fltTilt) * fltPeakFromBay
	fltPeakAlong = vc2Peak.rotated(-fltTilt).y
	fltValleyAlong = fltPeakAlong + fltValleyFromPeak
	vc2HillsFrom = Vector2(vc2Peak.rotated(-fltTilt).x * 0.5, fltPeakAlong - 3500.0).rotated(fltTilt)
	vc2HillsTo = Vector2(-fltSide * vc2HalfSize.x * 0.15, vc2HalfSize.y * 0.6).rotated(fltTilt)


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
	var fltTown: float = smoothstep(fltTownReach, fltTownReach * 0.6, vc2At.distance_to(vc2Bay))
	# Beaches, or cliffs where the coast is steep (never round the bay).
	var fltCliff: float = smoothstep(0.05, 0.3, _nseCliff.get_noise_2d(fltX, fltZ)) * (1.0 - fltTown)
	var fltH: float = sea_level + minf(fltIn * 0.035, 5.0) + smoothstep(0.0, 90.0, fltIn) * fltCliff * fltCliffHeight
	# The lowland, flatter where the town will be and on the northern plain.
	var fltAlong: float = vc2At.rotated(-fltTilt).y
	var fltFlat: float = maxf(fltTown * 0.85, smoothstep(fltPeakAlong - 5500.0, fltPeakAlong - 8500.0, fltAlong) * fltPlainFlat)
	fltH += smoothstep(60.0, 3000.0, fltIn) * fltLowlandHeight * (1.0 - 0.6 * fltFlat)
	var fltRoll: float = _nseRoll.get_noise_2d(fltX, fltZ) + 0.25
	fltH += fltRoll * fltLowlandRoll * smoothstep(80.0, 900.0, fltIn) * (1.0 - fltFlat)
	# The mountain and the hills.
	var fltRough: float = _nseHills.get_noise_2d(fltX, fltZ)
	var fltRoom: float = smoothstep(150.0, 2200.0, fltIn)
	var fltPeak: float = _mound(vc2At.distance_to(vc2Peak) * (1.0 + 0.35 * fltRough), fltPeakWidth)
	var vc2Near: Vector2 = Geometry2D.get_closest_point_to_segment(vc2At, vc2HillsFrom, vc2HillsTo)
	var fltHills: float = _mound(vc2At.distance_to(vc2Near), fltHillWidth) * fltRoom
	# (The valley winds a little, so it is not a straight trench.)
	var fltOff: float = (fltAlong - fltValleyAlong + _nseCliff.get_noise_2d(fltX, fltZ) * 2200.0) / fltValleyWidth
	fltHills *= 1.0 - fltValleyCut * exp(-fltOff * fltOff)
	var fltHillTop: float = fltHills * fltHillHeight * (0.85 + 0.85 * fltRough) * (1.0 - 0.85 * fltTown)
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
	var fltLand: float = natural_height(fltX, fltZ)
	return _objGround.shape(fltX, fltZ, fltLand) if _objGround != null else fltLand


## How high the water is at a place that is in some; elsewhere the sea's. (Only a real place has any other.)
func water_level(_fltX: float, _fltZ: float) -> float:
	return sea_level


## The ground for something that stands or rides on it.
func ride_height(fltX: float, fltZ: float) -> float:
	return height(fltX, fltZ)


## Is this in or this near to a dock or river? (Only a real place has any.)
func by_water(_fltX: float, _fltZ: float, _fltMetres: float) -> bool:
	return false


## The land before the roads were cut into it.
func natural_height(fltX: float, fltZ: float) -> float:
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


## Trees keep off the roads and their verges. (Kept to a few metres so that the terrain's quick test
## of a whole square of ground, at its middle, still finds the woods beside a road.)
func tree_moisture(fltX: float, fltZ: float) -> float:
	var fltWood: float = moisture(fltX, fltZ)
	if fltWood > 0.43 and _objGround != null and _objGround.distance(fltX, fltZ) < FLT_NO_TREES:
		return 0.3
	return fltWood


## For the island shader (COLOR.b): 1 on a road and its verges, easing to 0.
func ground_extra(fltX: float, fltZ: float) -> float:
	return smoothstep(15.0, 7.0, _objGround.distance(fltX, fltZ)) if _objGround != null else 0.0


## Where hedges and walls may stand: on low, gentle land, off the roads and their verges and out of the
## woods. Matches where the island shader draws fields.
func field_cover(fltX: float, fltZ: float, fltH: float, fltLevel: float) -> float:
	var fltUp: float = fltH - sea_level
	if fltUp < 7.0 or fltUp > 100.0 or fltLevel < 0.955 or moisture(fltX, fltZ) > 0.48:
		return 0.0
	return 0.0 if _objGround != null and _objGround.distance(fltX, fltZ) < FLT_NO_HEDGES else 1.0


## All of the ground's colours at once, each thing worked out only once: the loading screen waits for hundreds of thousands
## of these. Has to match moisture(), ground_extra() and field_cover() (tools/colour_check.gd compares them).
func ground_colour(fltX: float, fltZ: float, fltH: float, fltLevel: float, bolFields: bool) -> Color:
	var fltMoist: float = moisture(fltX, fltZ)
	var fltRoad: float = _objGround.distance(fltX, fltZ) if _objGround != null else INF
	var fltFarmed: float = 1.0
	if bolFields:
		var fltUp: float = fltH - sea_level
		if fltUp < 7.0 or fltUp > 100.0 or fltLevel < 0.955 or fltMoist > 0.48 or fltRoad < FLT_NO_HEDGES:
			fltFarmed = 0.0
	return Color(fltMoist, NoiseTerrain.forest_cover(self, fltMoist, fltH, fltLevel), smoothstep(15.0, 7.0, fltRoad) if fltRoad < 15.0 else 0.0, fltFarmed)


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


## How far along this road it passes nearest to vc2View (m).
func road_nearest_view(objRoad: RoadLine) -> float:
	var fltAlong: float = 0.0
	var fltNearest: float = INF
	for intPoint: int in objRoad.vc3Points.size():
		var fltAway: float = Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z).distance_to(vc2View)
		if fltAway < fltNearest:
			fltNearest = fltAway
			fltAlong = float(intPoint) * objRoad.fltStep
	return fltAlong


## Good places to look from, for the fly camera: name, world x and z, metres above the ground, and
## the world x and z to look at with how far down (degrees).
func viewpoints() -> Array[Dictionary]:
	var vc2ToBay: Vector2 = (vc2Bay - vc2Peak).normalized()
	var vc2Across: Vector2 = vc2ToBay.orthogonal()
	var fltSide: float = signf(vc2Bay.x)
	var vc2South: Vector2 = Vector2(0.0, 1.0).rotated(fltTilt)
	var vc2Hill: Vector2 = vc2HillsFrom.lerp(vc2HillsTo, 0.36)
	var vc2Valley: Vector2 = Vector2(0.0, fltValleyAlong).rotated(fltTilt)
	var vc2Plain: Vector2 = Vector2(0.0, fltPeakAlong - 9500.0).rotated(fltTilt)
	# On the road where it comes over the shoulder of the mountain, and high above its way down.
	var objDown: RoadLine = RoadNet.whole(objRoads.arrRoads, view_road())
	var vc3Over: Vector3 = objDown.at(road_nearest_view(objDown))
	var vc2Village: Vector2 = Vector2(objRoads.arrNodes[3].at.x, objRoads.arrNodes[3].at.z)
	var vc3Closed: Vector3 = objRoads.arrRoads[8].at(RaceBarriers.FLT_OUT) # The coast road south.
	var vc2Closed: Vector2 = Vector2(vc3Closed.x, vc3Closed.z)
	return [
		{"name": "The view from the mountain", "at": Vector2(vc3Over.x, vc3Over.z) - vc2ToBay * 70.0, "up": 14.0, "to": vc2Bay, "down": 9.0},
		{"name": "Over the bay", "at": vc2Bay - vc2ToBay * 600.0 + vc2Across * 900.0, "up": 260.0, "to": vc2Peak, "down": 4.0},
		{"name": "Town fields", "at": vc2Bay - vc2ToBay * (fltBayRadius + 1500.0), "up": 25.0, "to": vc2Bay - vc2Across * 900.0, "down": 4.0},
		{"name": "Along the hills", "at": vc2Hill, "up": 60.0, "to": vc2Peak, "down": 6.0},
		{"name": "Across the central valley", "at": vc2Valley - vc2South * 2400.0, "up": 260.0, "to": vc2Valley + vc2South * 4000.0, "down": 7.0},
		{"name": "The northern plain and the mountain", "at": vc2Plain, "up": 60.0, "to": vc2Peak, "down": 3.0},
		{"name": "The mountain road, down to the bay", "at": vc2View, "up": 260.0, "to": vc2Bay, "down": 26.0},
		{"name": "A junction on race day", "at": vc2Closed.lerp(vc2Village, 0.75), "up": 4.0, "to": vc2Closed, "down": 7.0},
		{"name": "The whole island", "at": Vector2(fltSide * 27000.0, 0.0), "up": 11000.0, "to": Vector2.ZERO, "down": 24.0},
	]
