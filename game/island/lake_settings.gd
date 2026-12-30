class_name LakeSettings
extends IslandSettings
## The land round a giant lake, in place of the island: a round lake with an island in it to ride to, or a long one in a deep
## valley with a narrow place half-way. Everything comes from `seed`, which also says which of the two it is (LandStyle).
## The lake takes the place of the sea, so its water, beaches and sounds are the sea's, and the hills go on past the edge of the map.
## Nearest the water the land is low and gentle, for the road round it; then come hills with woods and glens, and one mountain.
##
## Drop it in: IslandBuilder.settings_for(seed) gives one when that seed is a lake; it copies what it can from the island's own
## resource (LakeSettings.make()). LakePlanner lays the roads.
##
## How it works: the lake's outline is worked out first, on a coarse grid (`_make_shore()`), which knows how far every place is
## from the water. inland() and shape_height() read that.
## Change what comes out for the same seed and you must raise INT_LAKE_VERSION, or players keep the lake they saved.

## Raise this when the code below, or LakePlanner, gives a different lake or other roads for the same seed.
const INT_LAKE_VERSION: int = 1

# The lakes (m). Vector2: between these two.
const VC2_ROUND_X: Vector2 = Vector2(3900.0, 4700.0)    # half the round lake's width
const VC2_ROUND_Z: Vector2 = Vector2(4400.0, 5400.0)    # and length
const VC2_LONG_HALF: Vector2 = Vector2(12400.0, 14200.0) # half the long lake's length
const VC2_LONG_WIND: Vector2 = Vector2(1500.0, 2400.0)  # how far it winds to either side
const FLT_LONG_WIND: float = 7000.0                     # over this length (it takes 2 pi of these to come round)
const FLT_LONG_WIDE: float = 1000.0                     # half its width
const FLT_NARROWS: float = 270.0                        # and at the narrows
## The islands: how far out in the round lake (share of the way from its middle to the shore), and their radius.
const FLT_ISLAND_OUT: float = 0.735
const VC2_ISLAND: Vector2 = Vector2(620.0, 780.0)
const FLT_ISLAND_LONG: float = 330.0
## From the narrows to the island along the long lake.
const FLT_ISLAND_FROM_NARROWS: float = 6500.0

# The land.
const FLT_SHORE_RISE: float = 0.06                      # rise per metre right behind the water, up to 6 m
const FLT_BED: float = 0.07                             # drop per metre out from the shore
const FLT_DEEPEST: float = 60.0
const FLT_SHALLOW: float = 4.0                          # deepest between an island and the shores its road goes to
const FLT_HILLS: float = 430.0
const FLT_MOUNTAIN: float = 650.0
const FLT_MOUNTAIN_WIDE: float = 2300.0
const FLT_GLENS: float = 115.0
## Low, open land for the town, this far round it.
const FLT_TOWN_LAND: float = 1500.0

# The grid of how far it is to the water.
const FLT_SHORE_STEP: float = 96.0
const INT_SHORE_WIDE: int = 301
const INT_SHORE_LONG: int = 556
const FLT_SHORE_UNIT: float = 1.0 / 16.0

var bolLong: bool = false
## The middle of the island, and where the lake is narrowest (long lakes only).
var vc2Island: Vector2 = Vector2.ZERO
var fltIsland: float = 700.0
var vc2Narrows: Vector2 = Vector2.ZERO
## 1 or -1: which end of a long lake is the longer one, past the narrows.
var fltWay: float = 1.0
## Half the size of the round lake, before its shore is made ragged; and how far a long one reaches from its middle.
var vc2Lake: Vector2 = Vector2.ZERO
var fltLongHalf: float = 0.0
## From the round lake's middle to its island (radians).
var fltIslandAngle: float = 0.0
## The land round the shore, for a picture of it.
var recLake: Rect2 = Rect2()

var _fltWind: float = 0.0
var _fltWindFrom: float = 0.0
var _fltWidthFrom: float = 0.0
var _intShore: PackedInt32Array = PackedInt32Array() # (Whole numbers, as IslandSettings has its map.)
var _nseBig: FastNoiseLite = FastNoiseLite.new()


## The same land settings as the island's, for the lake with this seed.
static func make(resIsland: IslandSettings, intWanted: int) -> LakeSettings:
	var resLake: LakeSettings = LakeSettings.new()
	for dicProperty: Dictionary in resIsland.get_property_list():
		if (int(dicProperty.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (int(dicProperty.usage) & PROPERTY_USAGE_STORAGE) != 0:
			resLake.set(str(dicProperty.name), resIsland.get(str(dicProperty.name)))
	resLake.seed = intWanted
	resLake.bolLong = LandStyle.style_of(intWanted) == LandStyle.Style.LONG_LAKE
	resLake.tree_line = 250.0 # Woods up the hillsides, and more of them.
	resLake.fltWoodScale = 1300.0
	resLake.fltWoodCover = 0.46
	return resLake


func land_name() -> String:
	return "the lake"


func map_key() -> int:
	return hash([super.map_key(), "lake", INT_LAKE_VERSION])


func roads_version() -> int:
	return RoadNet.INT_VERSION * 1000 + INT_LAKE_VERSION


## No dual carriageways beside a lake.
func dual_roads() -> Array[int]:
	return []


func new_planner() -> RoadPlanner:
	return LakePlanner.new()


## The way over the hills behind the town.
func view_road() -> int:
	return LakePlanner.view_road_of(self)


func _load_land() -> void:
	await _find_lake()
	await super._load_land()


func _find_lake() -> void:
	_setup(_nseCoast, 40, 1.0 / 4500.0, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseShore, 41, 1.0 / (1900.0 if bolLong else 2700.0), 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseCliff, 42, 1.0 / 5200.0, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseBig, 48, 1.0 / 9000.0, 2, FastNoiseLite.FRACTAL_FBM)
	# (On a thread: it takes about a second, also when the map itself is loaded.)
	var intTask: int = WorkerThreadPool.add_task(_place_lake, false, "Lake")
	while not WorkerThreadPool.is_task_completed(intTask):
		await (Engine.get_main_loop() as SceneTree).process_frame
	WorkerThreadPool.wait_for_task_completion(intTask)


# ---------------------------------------------------------------- the lake

## The middle of a long lake, this far along it.
func _middle(fltZ: float) -> float:
	return _fltWind * sin(fltZ / FLT_LONG_WIND + _fltWindFrom)


## Done already: see _load_land().
func _place_landmarks() -> void:
	pass


func _place_lake() -> void:
	var rngPlace: RandomNumberGenerator = RandomNumberGenerator.new()
	rngPlace.seed = hash(Vector2i(seed, 7351))
	fltTilt = 0.0
	fltIsland = rngPlace.randf_range(VC2_ISLAND.x, VC2_ISLAND.y)
	if bolLong:
		_fltWind = rngPlace.randf_range(VC2_LONG_WIND.x, VC2_LONG_WIND.y)
		_fltWindFrom = rngPlace.randf_range(0.0, TAU)
		_fltWidthFrom = rngPlace.randf_range(0.0, TAU)
		fltLongHalf = rngPlace.randf_range(VC2_LONG_HALF.x, VC2_LONG_HALF.y)
		fltWay = 1.0 if rngPlace.randf() < 0.5 else -1.0
		var fltAt: float = rngPlace.randf_range(600.0, 1900.0) * fltWay
		vc2Narrows = Vector2(_middle(fltAt), fltAt)
		fltAt -= FLT_ISLAND_FROM_NARROWS * fltWay
		vc2Island = Vector2(_middle(fltAt), fltAt)
	else:
		vc2Lake = Vector2(rngPlace.randf_range(VC2_ROUND_X.x, VC2_ROUND_X.y), rngPlace.randf_range(VC2_ROUND_Z.x, VC2_ROUND_Z.y))
		fltIslandAngle = rngPlace.randf_range(0.0, TAU)
		vc2Island = Vector2.from_angle(fltIslandAngle) * vc2Lake * FLT_ISLAND_OUT
	_make_shore()
	# The town, with the mountain behind it.
	var arrTown: Array[Vector2] = shore_spot(LakePlanner.town_place(self))
	vc2Bay = arrTown[0] - arrTown[1] * 260.0
	var fltAside: float = rngPlace.randf_range(-0.35, 0.35)
	if bolLong: # Behind the hill road that begins there.
		fltAside = signf(arrTown[1].x) * fltWay * 0.75
	else:
		fltAside += 0.45
	vc2Peak = arrTown[0] + arrTown[1].rotated(fltAside) * rngPlace.randf_range(3700.0, 4300.0)
	vc2View = vc2Peak


## A place on the shore, and which way is inland from there. vc2Place is, of a round lake, how far round it is (radians, x) from the
## way to the island; of a long one, how far along it (m, y) and on which side (x, -1 or 1).
func shore_spot(vc2Place: Vector2) -> Array[Vector2]:
	var vc2From: Vector2 = Vector2.ZERO
	var vc2Out: Vector2 = Vector2.from_angle(fltIslandAngle + vc2Place.x)
	if bolLong:
		vc2From = Vector2(_middle(vc2Place.y), vc2Place.y)
		vc2Out = Vector2(signf(vc2Place.x), 0.0)
	# From far out inwards, so that an island is never taken for the shore.
	var fltFar: float = 3600.0 if bolLong else 7600.0
	while fltFar > 60.0 and inland(vc2From.x + vc2Out.x * (fltFar - 20.0), vc2From.y + vc2Out.y * (fltFar - 20.0)) > 0.0:
		fltFar -= 20.0
	return [vc2From + vc2Out * fltFar, vc2Out]


## Above 0 on land, below in the water. Only near the shore about how many metres.
func _outline(fltX: float, fltZ: float) -> float:
	var fltU: float = fltX + _nseCoast.get_noise_2d(fltX, fltZ) * 1100.0
	var fltV: float = fltZ + _nseCoast.get_noise_2d(fltX + 31000.0, fltZ - 17000.0) * 1100.0
	var fltOut: float = 0.0
	var fltToIsland: float = 0.0
	if bolLong:
		# At the narrows straight and as wide as meant.
		var fltFromNarrows: float = (fltZ - vc2Narrows.y) / 700.0
		var fltPinch: float = exp(-fltFromNarrows * fltFromNarrows)
		fltU = lerpf(fltU, fltX, fltPinch)
		fltV = lerpf(fltV, fltZ, fltPinch)
		var fltAlong: float = clampf(fltV, -fltLongHalf, fltLongHalf)
		var fltWide: float = lerpf(FLT_LONG_WIDE + 330.0 * sin(fltAlong / 4200.0 + _fltWidthFrom), FLT_NARROWS, fltPinch)
		fltOut = Vector2(fltU - _middle(fltV), fltV - fltAlong).length() - fltWide + _nseShore.get_noise_2d(fltX, fltZ) * 420.0 * (1.0 - fltPinch)
		fltToIsland = Vector2(fltX - vc2Island.x, (fltZ - vc2Island.y) * 0.55).length() - FLT_ISLAND_LONG
		# The lake is wide enough there for water on both sides.
		var fltRound: float = Vector2(fltX - vc2Island.x, (fltZ - vc2Island.y) * 0.7).length() - FLT_ISLAND_LONG - 480.0
		fltOut = minf(fltOut, fltRound)
	else:
		fltOut = (Vector2(fltU, fltV) / vc2Lake).length()
		fltOut = (fltOut - 1.0) * minf(vc2Lake.x, vc2Lake.y) + _nseShore.get_noise_2d(fltX, fltZ) * 950.0
		fltToIsland = Vector2(fltX - vc2Island.x, fltZ - vc2Island.y).length() - fltIsland
		fltOut = minf(fltOut, fltToIsland - 330.0) # (Water all round it.)
	fltToIsland += _nseShore.get_noise_2d(fltX * 2.7, fltZ * 2.7) * 190.0
	return maxf(fltOut, -fltToIsland)


## How far every place is from the lake's shore, below 0 in the water. Ponds beside the lake are filled in.
func _make_shore() -> void:
	var intAll: int = INT_SHORE_WIDE * INT_SHORE_LONG
	var fltRaw: PackedFloat32Array = PackedFloat32Array()
	fltRaw.resize(intAll)
	var intAt: int = 0
	for intV: int in INT_SHORE_LONG:
		var fltZ: float = float(intV) * FLT_SHORE_STEP - IslandMap.FLT_HALF_Z
		for intU: int in INT_SHORE_WIDE:
			fltRaw[intAt] = _outline(float(intU) * FLT_SHORE_STEP - IslandMap.FLT_HALF_X, fltZ)
			intAt += 1
	# Only the water that joins up with the middle of the lake is the lake.
	var bolLake: PackedByteArray = PackedByteArray()
	bolLake.resize(intAll)
	var vc2From: Vector2 = Vector2(vc2Narrows.x, vc2Narrows.y)
	var intStart: int = roundi((vc2From.y + IslandMap.FLT_HALF_Z) / FLT_SHORE_STEP) * INT_SHORE_WIDE + roundi((vc2From.x + IslandMap.FLT_HALF_X) / FLT_SHORE_STEP)
	var intOpen: PackedInt32Array = PackedInt32Array([intStart])
	bolLake[intStart] = 1
	while not intOpen.is_empty():
		var intHere: int = intOpen[intOpen.size() - 1]
		intOpen.resize(intOpen.size() - 1)
		for intNext: int in [intHere - 1, intHere + 1, intHere - INT_SHORE_WIDE, intHere + INT_SHORE_WIDE]:
			if intNext >= 0 and intNext < intAll and bolLake[intNext] == 0 and fltRaw[intNext] < 0.0: # (It never reaches the edge of the map.)
				bolLake[intNext] = 1
				intOpen.append(intNext)
	# Beside the shore, by how quickly the outline changes there; from there on step by step.
	var fltFar: PackedFloat32Array = PackedFloat32Array()
	fltFar.resize(intAll)
	fltFar.fill(1.0e6)
	var vc2Least: Vector2 = Vector2.INF
	var vc2Most: Vector2 = -Vector2.INF
	for intV: int in range(1, INT_SHORE_LONG - 1):
		for intU: int in range(1, INT_SHORE_WIDE - 1):
			intAt = intV * INT_SHORE_WIDE + intU
			var intIn: int = bolLake[intAt]
			if intIn == 1:
				vc2Least = vc2Least.min(Vector2(intU, intV))
				vc2Most = vc2Most.max(Vector2(intU, intV))
			if bolLake[intAt - 1] != intIn or bolLake[intAt + 1] != intIn or bolLake[intAt - INT_SHORE_WIDE] != intIn or bolLake[intAt + INT_SHORE_WIDE] != intIn:
				var fltSlope: float = Vector2(fltRaw[intAt + 1] - fltRaw[intAt - 1], fltRaw[intAt + INT_SHORE_WIDE] - fltRaw[intAt - INT_SHORE_WIDE]).length() / (FLT_SHORE_STEP * 2.0)
				fltFar[intAt] = clampf(absf(fltRaw[intAt]) / maxf(fltSlope, 0.2), 1.0, FLT_SHORE_STEP)
	recLake = Rect2(vc2Least * FLT_SHORE_STEP - Vector2(IslandMap.FLT_HALF_X, IslandMap.FLT_HALF_Z), (vc2Most - vc2Least) * FLT_SHORE_STEP)
	var fltAcross: float = FLT_SHORE_STEP * sqrt(2.0)
	for intV: int in range(1, INT_SHORE_LONG):
		for intU: int in range(1, INT_SHORE_WIDE - 1):
			intAt = intV * INT_SHORE_WIDE + intU
			var intAbove: int = intAt - INT_SHORE_WIDE
			fltFar[intAt] = minf(minf(fltFar[intAt], minf(fltFar[intAt - 1], fltFar[intAbove]) + FLT_SHORE_STEP), minf(fltFar[intAbove - 1], fltFar[intAbove + 1]) + fltAcross)
	for intV: int in range(INT_SHORE_LONG - 2, -1, -1):
		for intU: int in range(INT_SHORE_WIDE - 2, 0, -1):
			intAt = intV * INT_SHORE_WIDE + intU
			var intBelow: int = intAt + INT_SHORE_WIDE
			fltFar[intAt] = minf(minf(fltFar[intAt], minf(fltFar[intAt + 1], fltFar[intBelow]) + FLT_SHORE_STEP), minf(fltFar[intBelow - 1], fltFar[intBelow + 1]) + fltAcross)
	_intShore.resize(intAll)
	for intOne: int in intAll:
		_intShore[intOne] = roundi(minf(fltFar[intOne], 60000.0) / FLT_SHORE_UNIT) * (-1 if bolLake[intOne] == 1 else 1)


## Metres from the water, below 0 in it. Safe on any thread.
func inland(fltX: float, fltZ: float) -> float:
	var fltU: float = clampf((fltX + IslandMap.FLT_HALF_X) / FLT_SHORE_STEP, 1.0, float(INT_SHORE_WIDE) - 2.01)
	var fltV: float = clampf((fltZ + IslandMap.FLT_HALF_Z) / FLT_SHORE_STEP, 1.0, float(INT_SHORE_LONG) - 2.01)
	var intU: int = floori(fltU)
	var intV: int = floori(fltV)
	fltU -= float(intU)
	fltV -= float(intV)
	var intAt: int = intV * INT_SHORE_WIDE + intU
	var fltTop: float = float(_intShore[intAt]) * (1.0 - fltU) + float(_intShore[intAt + 1]) * fltU
	intAt += INT_SHORE_WIDE
	var fltBottom: float = float(_intShore[intAt]) * (1.0 - fltU) + float(_intShore[intAt + 1]) * fltU
	return (fltTop * (1.0 - fltV) + fltBottom * fltV) * FLT_SHORE_UNIT


## Is this on the island, or close beside it?
func on_island(vc2At: Vector2) -> bool:
	if bolLong:
		return Vector2(vc2At.x - vc2Island.x, (vc2At.y - vc2Island.y) * 0.55).length() < FLT_ISLAND_LONG + 300.0
	return vc2At.distance_to(vc2Island) < fltIsland + 280.0


# ---------------------------------------------------------------- the land

func shape_height(fltX: float, fltZ: float) -> float:
	var fltIn: float = inland(fltX, fltZ)
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	if fltIn <= 0.0:
		# Shallow round the island, as far as the shores its road goes to.
		var fltNear: float = smoothstep(2600.0, 1500.0, vc2At.distance_to(vc2Island))
		return sea_level - minf(-fltIn * FLT_BED, lerpf(FLT_DEEPEST, FLT_SHALLOW, fltNear))
	var fltLow: float = minf(fltIn * FLT_SHORE_RISE, 6.0)
	var fltRough: float = _nseHills.get_noise_2d(fltX, fltZ) * 1.5
	if on_island(vc2At):
		return sea_level + fltLow + smoothstep(120.0, 560.0, fltIn) * (26.0 + 30.0 * fltRough)
	var fltTown: float = smoothstep(FLT_TOWN_LAND * 1.7, FLT_TOWN_LAND * 0.8, vc2At.distance_to(vc2Bay))
	var fltH: float = fltLow + smoothstep(100.0, 2500.0, fltIn) * 28.0
	fltH += _nseRoll.get_noise_2d(fltX, fltZ) * 30.0 * smoothstep(80.0, 900.0, fltIn) * (1.0 - fltTown * 0.8)
	# Behind a strip of low land, here narrow and there wide, the hills begin.
	var fltStrip: float = _nseCliff.get_noise_2d(fltX, fltZ) * 1.5
	var fltFrom: float = clampf(330.0 + 900.0 * fltStrip, 90.0, 1300.0) if bolLong else clampf(520.0 + 1600.0 * fltStrip, 110.0, 1900.0)
	fltFrom = maxf(fltFrom, fltTown * 1500.0)
	var fltBig: float = _nseBig.get_noise_2d(fltX, fltZ) * 1.5
	var fltHills: float = smoothstep(fltFrom, fltFrom + (2300.0 if bolLong else 3000.0), fltIn) * maxf(FLT_HILLS * (1.0 + 0.55 * fltBig + 0.6 * fltRough), 60.0)
	var fltMound: float = _mound(vc2At.distance_to(vc2Peak) * (1.0 + 0.3 * fltRough), FLT_MOUNTAIN_WIDE)
	var fltPeak: float = fltMound * FLT_MOUNTAIN * (1.0 + 0.12 * fltRough) * smoothstep(150.0, 1700.0, fltIn)
	fltH += -_smooth_min(-fltHills, -fltPeak, clampf(fltHills + fltPeak, 1.0, 150.0))
	# Glens, as on the island; none through the mountain.
	var fltAcross: float = _nseGlen.get_noise_2d(fltX, fltZ) / 0.3
	fltH -= exp(-fltAcross * fltAcross * 4.0) * (1.0 - fltMound) * smoothstep(30.0, 220.0, fltH) * minf(FLT_GLENS, fltH * 0.5)
	return sea_level + maxf(fltH, fltLow)


## The land goes on past the edge of the map.
func natural_height(fltX: float, fltZ: float) -> float:
	if _bolMapReady and (absf(fltX) > IslandMap.FLT_HALF_X - IslandMap.FLT_STEP or absf(fltZ) > IslandMap.FLT_HALF_Z - IslandMap.FLT_STEP):
		return shape_height(fltX, fltZ)
	return super.natural_height(fltX, fltZ)


## Open land round the town, and no wood right at the water. (Never below 0.3: see IslandSettings.)
func moisture(fltX: float, fltZ: float) -> float:
	var fltFar: float = Vector2(fltX - vc2Bay.x, fltZ - vc2Bay.y).length()
	return maxf(super.moisture(fltX, fltZ) - smoothstep(FLT_TOWN_LAND * 1.1, FLT_TOWN_LAND * 0.7, fltFar) * 0.5, 0.3)


# ---------------------------------------------------------------- places to look from

## It comes from the road over the hills, once there is one: see roads_ready().
func _find_view() -> void:
	pass


## The place high on the road behind the town that sees most of the lake's shore round it.
func roads_ready(arrRoads: Array[RoadLine]) -> void:
	var objOver: RoadLine = RoadNet.whole(arrRoads, mini(view_road(), arrRoads.size() - 1))
	var arrTown: Array[Vector2] = town_points()
	var fltBest: float = -INF
	for intPoint: int in range(0, objOver.vc3Points.size(), 40):
		var vc3At: Vector3 = objOver.vc3Points[intPoint]
		var fltScore: float = vc3At.y * 0.03
		for vc2Spot: Vector2 in arrTown:
			if can_see(Vector2(vc3At.x, vc3At.z), 6.0, vc2Spot):
				fltScore += 1.0
		if fltScore > fltBest:
			fltBest = fltScore
			vc2View = Vector2(vc3At.x, vc3At.z)


## Round the town's part of the shore, and out on the water.
func town_points() -> Array[Vector2]:
	var arrPoints: Array[Vector2] = []
	for intTurn: int in 12:
		arrPoints.append(vc2Bay + Vector2.from_angle(TAU * float(intTurn) / 12.0) * 700.0)
	arrPoints.append(vc2Bay)
	return arrPoints


func viewpoints() -> Array[Dictionary]:
	var vc2Middle: Vector2 = vc2Narrows if bolLong else Vector2.ZERO
	var vc2ToLake: Vector2 = (vc2Bay - vc2Peak).normalized()
	var vc2Across: Vector2 = (vc2Island - vc2Middle).normalized()
	var vc2Shore: Vector2 = Vector2(objRoads.arrNodes[1].at.x, objRoads.arrNodes[1].at.z)
	var arrViews: Array[Dictionary] = [
		{"name": "Over the town and the lake", "at": vc2View - vc2ToLake * 70.0, "up": 55.0, "to": vc2Bay, "down": 9.0},
		{"name": "From the water to the mountain", "at": vc2Bay + vc2ToLake * 700.0, "up": 160.0, "to": vc2Peak, "down": 4.0},
		{"name": "Town fields", "at": vc2Bay - vc2ToLake * 1300.0, "up": 25.0, "to": vc2Bay, "down": 4.0},
		{"name": "The island", "at": vc2Island - vc2Across * 1500.0, "up": 220.0, "to": vc2Island, "down": 9.0},
		{"name": "The road to the island", "at": vc2Island + vc2Across.orthogonal() * 1500.0, "up": 180.0, "to": vc2Island, "down": 9.0},
		{"name": "Along the shore", "at": vc2Shore, "up": 60.0, "to": vc2Middle, "down": 6.0},
	]
	if bolLong:
		arrViews.append({"name": "The bridge at the narrows", "at": vc2Narrows + Vector2(0.0, 900.0 * fltWay), "up": 120.0, "to": vc2Narrows, "down": 9.0})
		arrViews.append({"name": "Down the valley", "at": Vector2(_middle(fltLongHalf), fltLongHalf + 1500.0) * Vector2(1.0, fltWay), "up": 700.0, "to": vc2Narrows, "down": 8.0})
	else:
		arrViews.append({"name": "The middle of the lake", "at": Vector2.ZERO, "up": 60.0, "to": vc2Peak, "down": 1.0})
		arrViews.append({"name": "The whole lake", "at": Vector2(recLake.end.x + recLake.size.y * 0.9, 0.0), "up": recLake.size.y * 0.55, "to": recLake.get_center(), "down": 28.0})
	return arrViews
