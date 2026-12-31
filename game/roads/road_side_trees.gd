class_name RoadSideTrees
extends RefCounted
## Works out the trees planted beside the roads, by their distance along the road: rows of tall and
## small trees leaning over the "tree tunnel" stretches with shrubs beneath them, and single trees
## along hedged lanes and farmland. RoadSideView draws them with NoiseTerrain.plant_trees(). The woods
## themselves are the terrain's, and keep IslandSettings.FLT_NO_TREES away from a road's middle.
## Safe on a worker thread.

## The kinds of tree, in the order the terrain has them: its own, then its tree_mix (in main.tscn).
enum Sort { BROAD, TALL, SMALL, SHRUB }

## Woods along a racetrack: the first trees this far from the tarmac (m), and this share of its stretches has them, each so
## long (m).
const FLT_BY_TRACK: float = 9.0
const FLT_TRACK_WOODS: float = 0.6
const FLT_TRACK_STRETCH: float = 260.0
## A trunk stays this far from the middle of every road (m).
const FLT_CLEAR: float = RoadNet.FLT_HALF_WIDTH + 1.3
## And this far from the walls of a house (m).
const FLT_FROM_HOUSES: float = 4.5
## And this far from the middle of a railway track (m).
const FLT_FROM_RAILS: float = 5.0
## Nothing hangs lower than this over the tarmac (m).
const FLT_HEADROOM: float = 3.5

## One list for each Sort: where they stand (world positions, scaled to their height), and how far out
## each shows (see NoiseTerrain.plant_trees()).
var arrPlaces: Array[Array] = [[], [], [], []]
var arrRanks: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]

var _objNet: RoadNet
var _resIsland: IslandSettings
var _objRoad: RoadLine
var _intRoad: int = 0


## Fills the lists for the road between two places along it.
func plant(objNet: RoadNet, resIsland: IslandSettings, intRoad: int, fltFrom: float, fltTo: float) -> void:
	_objNet = objNet
	_resIsland = resIsland
	_intRoad = intRoad
	_objRoad = objNet.arrRoads[intRoad]
	if fltFrom <= 0.0:
		_in_roundabout(_objRoad.intFrom, true)
	if fltTo >= _objRoad.length() - 0.01:
		_in_roundabout(_objRoad.intTo, false)
	if CityLook.is_red(_objRoad.strName):
		_avenue(fltFrom, fltTo)
	for fltSide: float in [-1.0, 1.0]:
		# Every row keeps its own places along the whole road, so pieces join without gaps.
		_row(fltSide, fltFrom, fltTo, 1, 8.5, RoadSides.Kind.TUNNEL, func(fltAt: float, fltOut: float, fltDice: float) -> void:
			if fltDice < 0.55:
				_add(Sort.TALL, fltSide, fltAt, fltOut + 1.0 + fltDice * 1.6, 13.5 + fltDice * 7.0, 9.0 + fltDice * 11.0, 0.05)
			else:
				_add(Sort.BROAD, fltSide, fltAt, fltOut + 0.9 + (fltDice - 0.55) * 2.5, 12.0 + (fltDice - 0.55) * 8.0, 8.0 + fltDice * 5.0, 0.05))
		_row(fltSide, fltFrom, fltTo, 2, 7.0, RoadSides.Kind.TUNNEL, func(fltAt: float, fltOut: float, fltDice: float) -> void:
			_add(Sort.SMALL, fltSide, fltAt, fltOut + 1.4 + fltDice * 1.8, 5.5 + fltDice * 3.5, 5.0 + fltDice * 8.0, 0.2))
		_row(fltSide, fltFrom, fltTo, 3, 4.2, RoadSides.Kind.TUNNEL, func(fltAt: float, fltOut: float, fltDice: float) -> void:
			var fltHigh: float = 1.5 + fltDice * 1.3
			_add(Sort.SHRUB, fltSide, fltAt, fltOut + fltHigh * 0.75 + fltDice * 1.5, fltHigh, 0.0, 0.3 + fltDice * 0.6))
		# Depth behind them, where the land has no woods of its own.
		for intBack: int in 2:
			_row(fltSide, fltFrom, fltTo, 4 + intBack, 7.5, RoadSides.Kind.TUNNEL, func(fltAt: float, _fltOut: float, fltDice: float) -> void:
				_add([Sort.BROAD, Sort.TALL, Sort.SMALL][mini(int(fltDice * 3.0), 2)], fltSide, fltAt, 8.0 + float(intBack) * 5.5 + fposmod(fltDice * 7.0, 1.0) * 4.0, 9.0 + fposmod(fltDice * 5.0, 1.0) * 6.0, 0.0, 0.1 + fltDice * 0.3, true))
		_row(fltSide, fltFrom, fltTo, 6, 42.0, RoadSides.Kind.HEDGES, func(fltAt: float, fltOut: float, fltDice: float) -> void:
			if fltDice < 0.5:
				_add(Sort.BROAD, fltSide, fltAt, fltOut + 1.6 + fltDice * 3.0, 10.0 + fltDice * 6.0, 2.0, 0.05)
			elif fltDice < 0.85:
				_add(Sort.SMALL, fltSide, fltAt, fltOut + 1.2 + fltDice, 4.5 + fltDice * 3.0, 4.0, 0.15))
		_row(fltSide, fltFrom, fltTo, 7, 110.0, RoadSides.Kind.FARMLAND, func(fltAt: float, fltOut: float, fltDice: float) -> void:
			_add(Sort.BROAD if fltDice < 0.5 else Sort.SMALL, fltSide, fltAt, fltOut + 2.0 + fltDice * 4.0, 6.0 + fltDice * 4.0, 0.0, 0.05))
		for intBack: int in 3 if not _objRoad.bolStreet else 0:
			_row(fltSide, fltFrom, fltTo, 9 + intBack, 8.0, RoadSides.Kind.TRACK, func(fltAt: float, _fltOut: float, fltDice: float) -> void:
				if _dice(floori(fltAt / FLT_TRACK_STRETCH), 60 + int(fltSide)) < FLT_TRACK_WOODS:
					var fltOther: float = fposmod(fltDice * 7.0, 1.0)
					_add([Sort.TALL, Sort.BROAD, Sort.SMALL][mini(int(fltDice * 3.0), 2)], fltSide, fltAt, FLT_BY_TRACK + float(intBack) * 6.0 + fltOther * 4.0, 9.0 + fposmod(fltDice * 5.0, 1.0) * 7.0 + float(intBack), 0.0, 0.05 + float(intBack) * 0.1, true))
		if _objNet.objSides.estate_side(_objRoad) == -fltSide: # Over the hedge opposite the estate.
			_row(fltSide, fltFrom, fltTo, 8, 9.0, RoadSides.Kind.ESTATE, func(fltAt: float, fltOut: float, fltDice: float) -> void:
				_add(Sort.BROAD if fltDice < 0.6 else Sort.SMALL, fltSide, fltAt, fltOut + 0.8 + fltDice * 1.5, 7.0 + fltDice * 5.0, 7.0, 0.05))


## Even rows of plane trees on both sides of a red road, all about as high.
func _avenue(fltFrom: float, fltTo: float) -> void:
	for intTree: int in range(ceili(fltFrom / CityLook.FLT_AVENUE_EVERY), ceili(fltTo / CityLook.FLT_AVENUE_EVERY)):
		for intRow: int in CityLook.ARR_AVENUE.size():
			for fltSide: float in [-1.0, 1.0]:
				var fltAt: float = (float(intTree) + 0.5 * float(intRow)) * CityLook.FLT_AVENUE_EVERY
				var vc3Here: Vector3 = _objRoad.at(fltAt)
				if _objNet.objPlaces.objReal != null and _objNet.objPlaces.objReal.by_landmark(vc3Here.x, vc3Here.z, CityLook.FLT_OPEN):
					continue
				_add(Sort.BROAD, fltSide, fltAt, CityLook.ARR_AVENUE[intRow], 12.0 + 1.6 * _dice(intTree, 80 + intRow * 2 + (1 if fltSide > 0.0 else 0)), 0.0, 0.05)


## The same for trees of a map file: x, z and height in centimetres for each. In a big city they stand closer to its walls.
func plant_known(objNet: RoadNet, resIsland: IslandSettings, intTrees: PackedInt32Array) -> void:
	var bolRed: bool = _objRoad != null and CityLook.is_red(_objRoad.strName)
	for intItem: int in range(0, intTrees.size(), 3):
		var vc2At: Vector2 = Vector2(float(intTrees[intItem]), float(intTrees[intItem + 1])) * 0.01
		var fltHigh: float = float(intTrees[intItem + 2]) * 0.01
		var fltRoad: float = objNet.objGround.distance(vc2At.x, vc2At.y)
		if fltRoad < CityLook.FLT_TREES or (bolRed and fltRoad < CityLook.FLT_AVENUE) or objNet.objPlaces.near_house(vc2At.x, vc2At.y, 1.6):
			continue
		var fltGround: float = resIsland.height(vc2At.x, vc2At.y)
		if fltGround < resIsland.sea_level + 0.6 or resIsland.by_water(vc2At.x, vc2At.y, 2.0):
			continue
		var fltDice: float = float(hash(Vector2i(intTrees[intItem], intTrees[intItem + 1])) & 0xffff) / 65536.0
		var intTree: Sort = Sort.SHRUB if fltHigh < 3.0 else (Sort.SMALL if fltHigh < 7.0 else (Sort.BROAD if fltDice < 0.65 else Sort.TALL))
		arrPlaces[intTree].append(Transform3D(Basis(Vector3.UP, TAU * fltDice).scaled(Vector3.ONE * fltHigh), Vector3(vc2At.x, fltGround - 0.2, vc2At.y)))
		arrRanks[intTree].append(0.05 if fltHigh >= 3.0 else 0.5)


## A few small trees in the middle of a large roundabout. The first of its roads plants them.
func _in_roundabout(intNode: int, bolStart: bool) -> void:
	if not RoadJunction.is_large(_objNet.arrNodes[intNode]) or RoadJunction.has_monument(_objNet.arrNodes[intNode]):
		return
	for objJunction: RoadJunction in _objNet.arrJunctions:
		if objJunction.intNode != intNode or int(objJunction.arrEnds[0].road) != _intRoad or bool(objJunction.arrEnds[0].start) != bolStart:
			continue
		for intTree: int in 4:
			var fltTurn: float = (float(intTree) + _dice(intNode, intTree)) * TAU / 4.0
			var fltFar: float = objJunction.fltWall * (0.15 + 0.33 * _dice(intNode, intTree + 10))
			arrPlaces[Sort.SMALL].append(Transform3D(Basis(Vector3.UP, fltTurn).scaled(Vector3.ONE * (4.0 + 2.2 * _dice(intNode, intTree + 20))), objJunction.vc3At + Vector3(cos(fltTurn) * fltFar, 1.0, sin(fltTurn) * fltFar)))
			arrRanks[Sort.SMALL].append(0.05)


## Calls cbTree(along, outer edge of what already stands there, dice) for the places of one row that fall
## in stretches of this kind.
func _row(fltSide: float, fltFrom: float, fltTo: float, intRow: int, fltEvery: float, intKind: RoadSides.Kind, cbTree: Callable) -> void:
	var intSalt: int = intRow * 2 + (1 if fltSide > 0.0 else 0)
	var fltFirst: float = maxf(RoadNet.clear_of(_objNet.arrNodes[_objRoad.intFrom], _objRoad, fltSide, RoadSides.FLT_JUNCTION), 0.0)
	var fltLast: float = _objRoad.length() - maxf(RoadNet.clear_of(_objNet.arrNodes[_objRoad.intTo], _objRoad, fltSide, RoadSides.FLT_JUNCTION), 0.0)
	for intTree: int in range(floori(fltFrom / fltEvery) - 1, ceili(fltTo / fltEvery) + 1):
		var fltAt: float = (float(intTree) + 0.15 + 0.7 * _dice(intTree, intSalt)) * fltEvery
		if fltAt < fltFrom or fltAt >= fltTo or fltAt < fltFirst or fltAt > fltLast:
			continue
		if _objNet.objSides.kind_at(_intRoad, fltAt) == intKind:
			cbTree.call(fltAt, _outer_edge(fltSide, fltAt), _dice(intTree, intSalt + 100))


## The outer edge of the walls, hedges and banks on this side, from the tarmac's edge (m).
func _outer_edge(fltSide: float, fltAt: float) -> float:
	var fltOut: float = 1.0
	for intRun: int in _objNet.objSides.runs_in(_intRoad, floori(fltAt / RoadSides.FLT_LIST)):
		var objRun: RoadSides.Run = _objNet.objSides.arrRuns[intRun]
		if objRun.fltSide == fltSide and fltAt >= objRun.fltFrom and fltAt <= objRun.fltTo:
			# A bank can have trees on its far half.
			fltOut = maxf(fltOut, objRun.fltOut + objRun.fltWide * (0.5 if objRun.intPart == RoadSides.Part.BANK else 1.0))
	return fltOut


func _add(intTree: Sort, fltSide: float, fltAt: float, fltOut: float, fltHigh: float, fltLeanDeg: float, fltRank: float, bolNotInWoods: bool = false) -> void:
	if _objRoad.on_bridge(fltAt, RoadSides.FLT_PARAPET_MORE):
		return
	var vc3Road: Vector3 = _objRoad.at(fltAt)
	var vc3Way: Vector3 = _objRoad.at(fltAt + 2.0) - _objRoad.at(fltAt - 2.0)
	vc3Way = Vector3(vc3Way.x, 0.0, vc3Way.z).normalized()
	var vc3Out: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * fltSide
	var vc3At: Vector3 = vc3Road + vc3Out * (_objRoad.edge(fltSide, fltAt) + fltOut)
	if _objNet.objGround.distance(vc3At.x, vc3At.z) < FLT_CLEAR:
		return
	if _objNet.objRails != null and _objNet.objRails.distance(vc3At.x, vc3At.z) < FLT_FROM_RAILS:
		return
	if _objNet.objPlaces.near_house(vc3At.x, vc3At.z, FLT_FROM_HOUSES):
		return
	if bolNotInWoods and _resIsland.tree_moisture(vc3At.x, vc3At.z) > 0.5:
		return
	if _resIsland is PlaceSettings and (_resIsland as PlaceSettings).sand(vc3At.x, vc3At.z) > 0.2:
		return
	if _resIsland.by_water(vc3At.x, vc3At.z, 3.0):
		return
	vc3At.y = _resIsland.height(vc3At.x, vc3At.z)
	if vc3At.y < _resIsland.sea_level + 1.5 or absf(vc3At.y - vc3Road.y) > 12.0:
		return
	fltHigh += maxf(vc3Road.y - vc3At.y, 0.0) * 1.4 # Taller from lower ground, to keep clear of riders.
	vc3At.y -= 0.25
	var bssTree: Basis = Basis(vc3Way * fltSide, -deg_to_rad(fltLeanDeg)) if fltLeanDeg > 0.0 else Basis.IDENTITY
	bssTree = (bssTree * Basis(Vector3.UP, TAU * _dice(roundi(fltAt * 4.0), roundi(fltOut * 50.0)))).scaled(Vector3.ONE * fltHigh)
	arrPlaces[intTree].append(Transform3D(bssTree, vc3At))
	arrRanks[intTree].append(fltRank)


func _dice(intA: int, intB: int) -> float:
	return float(hash([_intRoad, intA, intB]) & 0xffff) / 65536.0
