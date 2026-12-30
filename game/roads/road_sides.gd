class_name RoadSides
extends RefCounted
## What stands beside every road: each road is split into stretches of one Kind (town, hedged lane,
## open moor...), picked from the land it crosses, and each stretch is given its parts on both sides:
## paths, banks, hedges, walls, railings, fences and marker posts. Also answers the bike: what it
## would hit, and where a path makes the ground higher.
##
## Drop it in: you don't; RoadNet makes one with the roads. ARR_BY_HAND sets a stretch by hand.
## RoadSideMesh turns the parts into shapes and RoadSideView shows those near the camera.
##
## A place is a road's number, metres along it, and metres across (right of the middle is positive).

enum Kind { TOWN, VILLAGE, TUNNEL, HEDGES, FARMLAND, BANKS, MOOR, COAST, ESTATE, TRACK }
enum Part { PATH, BANK, HEDGE, WALL, ROCKS, RAILING, FENCE, POSTS, LAMPS, GRAVEL, PARAPET, PIT, KERBS, BARRIER, PIT_WALL }

const ARR_KIND_NAMES: Array[String] = ["Town", "Village", "Tree tunnel", "Hedged lane", "Open farmland", "Grass banks", "Open moor", "Coast", "Housing estate", "Racetrack"]

## Stretches set by hand, which win over what the land says: the island's seed, the whole road's number
## in RoadPlanner.plan(), from and to in metres along that road, and the Kind.
const ARR_BY_HAND: Array[Array] = [
	[1, 6, 2100.0, 4350.0, Kind.TUNNEL], # A long tree tunnel on the test lap, miles 1.3 to 2.7.
]

## The land is looked at this often along a road, and no stretch is shorter than FLT_SHORTEST (m).
const FLT_LOOK: float = 50.0
const FLT_SHORTEST: float = 500.0
## In a real place, where the map file says what is there, towns and villages count too (m).
const FLT_SHORTEST_REAL: float = 150.0
## Nothing stands nearer than this to a junction of whole roads (m), only paths go on: the turning and
## the barriers are there. Where a side road meets one that goes straight on, see RoadNet.clear_of().
const FLT_JUNCTION: float = 48.0
## A path goes on at least this far from the corners of a turning (m).
const FLT_PATH_ON: float = 16.0
## The estate's fence and the hedge opposite reach this far either way from its turning (m).
const FLT_ESTATE: float = 100.0
const FLT_MOOR: float = 230.0
const FLT_HILL: float = 130.0
const FLT_SHORE: float = 450.0
const FLT_TOWN: float = 700.0
const FLT_VILLAGE: float = 350.0
const FLT_WOOD: float = 0.45
## A corner tighter than this (radius, m) gets rocks and gorse on its inside.
const FLT_TIGHT: float = 75.0
const FLT_PATH_HIGH: float = 0.1
## How wide the pavement is across a road's end where people live, as along its sides (m).
const DIC_END_PATH: Dictionary[Kind, float] = {Kind.TOWN: 2.0, Kind.VILLAGE: 1.6, Kind.ESTATE: 1.8}
## In towns and villages, a bend tighter than this (radius, m) for at least so long (m) has its kerbs
## painted black and white, from this far before it to this far after.
const FLT_CURVE: float = 300.0
const FLT_CURVE_LONG: float = 50.0
const FLT_CURVE_MORE: float = 10.0
const FLT_POST_EVERY: float = 12.0
## Squares to look roads up in (m).
const FLT_SQUARE: float = 64.0
## Among streets, those this near are measured to their line and not only to their points (m): see find().
const FLT_CLOSE_LOOK: float = 40.0
## Where the parts are listed by, so few need looking through (m).
const FLT_LIST: float = 100.0
## No part is shorter than this, and one side of a stretch needs so much room to have any (m). Among the streets of
## a real place, which are short, less will do.
const FLT_LEAST: float = 12.0
const FLT_LEAST_ROOM: float = 20.0
const FLT_LEAST_STREET: float = 5.0
## A bridge's parapet stands this far out of the tarmac (m), is so wide and high, and goes on so far past its ends.
## The strip between it and the tarmac is as high as the road. LandmarkMesh draws them.
const FLT_PARAPET: float = 1.0
const FLT_PARAPET_WIDE: float = 0.3
const FLT_PARAPET_HIGH: float = 1.15
const FLT_PARAPET_MORE: float = 12.0
## A road that has a bridge and is so much higher or lower than a place (m) is only the one there if no other is near:
## where it crosses over itself, this tells on which level one is.
const FLT_LEVEL: float = 8.0
const FLT_LEVEL_COSTS: float = 10000.0
## Half the width of a bike and rider against a wall (m).
const FLT_BIKE: float = 0.35
## The bike can ride up a bank as far as this share of its width: nearly the top.
const FLT_CLIMB: float = 0.45
## Across a bank from the road (share of its width), how high it is (share of its height).
const ARR_BANK: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.18, 0.55), Vector2(0.4, 0.95), Vector2(0.65, 1.0), Vector2(1.0, 0.35), Vector2(1.2, 0.0)]


## Where something is beside the roads. Keep one and hand it to find() again: it starts from there.
class Spot:
	extends RefCounted
	var intRoad: int = -1
	var fltAlong: float = 0.0
	var fltAcross: float = 0.0
	var fltRoadHeight: float = 0.0
	var vc2Middle: Vector2 = Vector2.ZERO
	var vc2Right: Vector2 = Vector2.RIGHT

	## Metres right of the middle for another place close by, in world positions.
	func across(fltX: float, fltZ: float) -> float:
		return (Vector2(fltX, fltZ) - vc2Middle).dot(vc2Right)


## One part along one side of a road. fltOut is from the tarmac's edge to its near face (m).
class Run:
	extends RefCounted
	var intPart: Part = Part.PATH
	var intKind: Kind = Kind.TOWN
	var intRoad: int = 0
	var fltFrom: float = 0.0
	var fltTo: float = 0.0
	var fltSide: float = 1.0
	var fltOut: float = 0.0
	var fltWide: float = 0.5
	var fltHigh: float = 1.0
	## Does the bike hit it, or for a bank, have to ride up it?
	var bolSolid: bool = true
	## Of a path: where its kerb is painted black and white (from and to, metres along the road).
	var vc2Painted: PackedVector2Array = PackedVector2Array()


## For every road, its stretches in order: {"kind": Kind, "from": metres, "to": metres, "began": metres
## along the whole road where the stretch begins, which may be before this length of it}.
var arrStretches: Array[Array] = []
var arrRuns: Array[Run] = []
## Houses and signs, which are solid too. RoadNet sets it.
var objPlaces: RoadPlaces = null

var _arrRoads: Array[RoadLine] = []
var _arrNodes: Array[Dictionary] = []
## For every road, for every FLT_LIST metres: the numbers of the runs there.
var _arrLists: Array[Array] = []
## Square -> [road, point, road, point...], every 4th point.
var _dicSquares: Dictionary = {}
## Every so many points are in there: fewer among streets, which are close together.
const INT_SKIP: int = 4
const FLT_CITY_PART: float = 240.0
const INT_SKIP_STREETS: int = 2
var _bolStreets: bool = false


## arrRoutes are those that get a bay to stop in, by their start (PitBay).
func setup(resIsland: IslandSettings, arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], arrRoutes: Array[RoadRoute] = []) -> void:
	_arrRoads = arrRoads
	_arrNodes = arrNodes
	arrStretches.clear()
	arrRuns.clear()
	_arrLists.clear()
	_dicSquares.clear()
	_bolStreets = not arrNodes.is_empty() and arrNodes[0].has("street")
	# Side roads last, so that find() gives the main road where they meet it.
	var intOrder: Array = range(arrRoads.size())
	intOrder.sort_custom(func(intA: int, intB: int) -> bool: return arrRoads[intA].intWhole < arrRoads[intB].intWhole if arrRoads[intA].intWhole != arrRoads[intB].intWhole else intA < intB)
	for intRoad: int in intOrder:
		var objRoad: RoadLine = arrRoads[intRoad]
		for intPoint: int in range(0, objRoad.vc3Points.size(), INT_SKIP_STREETS if _bolStreets else INT_SKIP):
			var vc2iSquare: Vector2i = _square(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z)
			if not _dicSquares.has(vc2iSquare):
				_dicSquares[vc2iSquare] = PackedInt32Array()
			var intHere: PackedInt32Array = _dicSquares[vc2iSquare]
			intHere.append_array([intRoad, intPoint])
			_dicSquares[vc2iSquare] = intHere
	# The whole road is split, not each length of it, so a turning changes nothing beside the road.
	var dicWhole: Dictionary = {}
	for intRoad: int in arrRoads.size():
		var objRoad: RoadLine = arrRoads[intRoad]
		if not dicWhole.has(objRoad.intWhole):
			var objWhole: RoadLine = objRoad if _bolStreets else RoadNet.whole(arrRoads, objRoad.intWhole) # (Streets are never cut.)
			dicWhole[objRoad.intWhole] = _split(resIsland, objWhole, objRoad.intWhole, arrNodes)
		arrStretches.append(_part_of_whole(dicWhole[objRoad.intWhole] as Array[Dictionary], objRoad))
		var dicEnd: Dictionary = arrNodes[objRoad.intTo]
		objRoad.bolDeadEnd = dicEnd.has("end") and not dicEnd.has("closed")
		if objRoad.bolDeadEnd and not objRoad.bolLane:
			objRoad.fltEndPath = DIC_END_PATH.get(arrStretches[intRoad][-1].kind, 0.0)
	RoadWidths.lay_gravel(resIsland, arrRoads, arrNodes, self)
	var arrBays: Array[PitBay] = PitBay.lay(arrRoads, arrNodes, arrRoutes, self)
	for intRoad: int in arrRoads.size():
		var objRoad: RoadLine = arrRoads[intRoad]
		var arrLists: Array[PackedInt32Array] = []
		arrLists.resize(floori(objRoad.length() / FLT_LIST) + 1)
		_arrLists.append(arrLists)
		for dicStretch: Dictionary in arrStretches[intRoad]:
			_furnish(resIsland, objRoad, intRoad, dicStretch)
		if objRoad.bolTrack:
			_furnish_track(objRoad, intRoad)
		for fltSide: float in [-1.0, 1.0]:
			for vc2Bridge: Vector2 in objRoad.walled():
				var objParapet: Run = _run(Part.PARAPET, FLT_PARAPET, FLT_PARAPET_WIDE, FLT_PARAPET_HIGH)
				var vc2Stands: Vector2 = objRoad.parapet(vc2Bridge, fltSide)
				_keep(_whole(objParapet, kind_at(intRoad, vc2Bridge.x), intRoad, fltSide, vc2Stands.x, vc2Stands.y, PackedVector2Array()))
			for vc2Part: Vector2 in RoadWidths.gravel_parts(objRoad, fltSide):
				_keep(_whole(_run(Part.GRAVEL, 0.0, 1.0, 0.0, false), kind_at(intRoad, vc2Part.x), intRoad, fltSide, vc2Part.x, vc2Part.y, PackedVector2Array()))
	for objBay: PitBay in arrBays:
		_keep(_whole(_run(Part.PIT, 0.0, objBay.fltWide, 0.0, false), kind_at(objBay.intRoad, objBay.fltFrom), objBay.intRoad, objBay.fltSide, objBay.fltFrom, objBay.fltTo, PackedVector2Array()))
		if objBay.vc2Wall.y > objBay.vc2Wall.x:
			var fltWallA: float = objBay.along(objBay.vc2Wall.x)
			var fltWallB: float = objBay.along(objBay.vc2Wall.y)
			_keep(_whole(_run(Part.PIT_WALL, PitBay.FLT_WALL_OUT, PitBay.FLT_WALL_WIDE, PitBay.FLT_WALL_HIGH, false), Kind.TRACK, objBay.intRoad, objBay.fltSide, minf(fltWallA, fltWallB), maxf(fltWallA, fltWallB), PackedVector2Array()))


static func is_built_up(intKind: Kind) -> bool:
	return intKind == Kind.TOWN or intKind == Kind.VILLAGE or intKind == Kind.ESTATE


## The stretches of a whole road that are on this length of it, measured from where it begins.
static func _part_of_whole(arrWhole: Array[Dictionary], objRoad: RoadLine) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	for dicStretch: Dictionary in arrWhole:
		var fltFrom: float = maxf(float(dicStretch.from) - objRoad.fltBefore, 0.0)
		var fltTo: float = minf(float(dicStretch.to) - objRoad.fltBefore, objRoad.length())
		if fltTo > fltFrom + 0.01:
			arrOut.append({"kind": dicStretch.kind, "from": fltFrom, "to": fltTo, "began": dicStretch.from})
	arrOut[-1].to = objRoad.length()
	return arrOut


## The first and last metre along a road where something may stand on one side in this stretch; fltPlain
## is how far it keeps from the junctions of whole roads. It may lie past the ends: see RoadNet.clear_of().
static func reach(objRoad: RoadLine, arrNodes: Array[Dictionary], dicStretch: Dictionary, fltSide: float, fltPlain: float) -> Vector2:
	var fltStart: float = RoadNet.clear_of(arrNodes[objRoad.intFrom], objRoad, fltSide, fltPlain)
	var fltEnd: float = RoadNet.clear_of(arrNodes[objRoad.intTo], objRoad, fltSide, fltPlain)
	return Vector2(fltStart if float(dicStretch.from) <= 0.0 else maxf(float(dicStretch.from), fltStart),
			objRoad.length() - fltEnd if float(dicStretch.to) >= objRoad.length() else minf(float(dicStretch.to), objRoad.length() - fltEnd))


## On which side of this length of road the estate is, or 0: both sides of its own road are in it.
func estate_side(objRoad: RoadLine) -> float:
	for intNode: int in [objRoad.intFrom, objRoad.intTo]:
		if _arrNodes[intNode].has("estate") and int(_arrNodes[intNode].trunk) == objRoad.intWhole:
			return float(_arrNodes[intNode].side)
	return 0.0


func kind_at(intRoad: int, fltAlong: float) -> Kind:
	for dicStretch: Dictionary in arrStretches[intRoad]:
		if fltAlong < float(dicStretch.to):
			return dicStretch.kind
	return arrStretches[intRoad][-1].kind


## The runs that touch the FLT_LIST metres of road starting at intList times that.
func runs_in(intRoad: int, intList: int) -> PackedInt32Array:
	var arrLists: Array = _arrLists[intRoad]
	return arrLists[intList] if intList >= 0 and intList < arrLists.size() else PackedInt32Array()


## Is there a pavement on this side here?
func is_paved(intRoad: int, fltSide: float, fltAlong: float) -> bool:
	for intRun: int in runs_in(intRoad, floori(fltAlong / FLT_LIST)):
		var objRun: Run = arrRuns[intRun]
		if objRun.intPart == Part.PATH and objRun.fltSide == fltSide and fltAlong > objRun.fltFrom and fltAlong < objRun.fltTo:
			return true
	return false


# ---------------------------------------------------------------- where the kinds go

## Looks at the land every FLT_LOOK metres, then lets every stretch too short to notice join the one
## before it.
func _split(resIsland: IslandSettings, objRoad: RoadLine, intRoad: int, arrNodes: Array[Dictionary]) -> Array[Dictionary]:
	if CityLook.bolOn or CityLook.bolBritish:
		return _city_split(objRoad)
	var intLooks: int = maxi(ceili(objRoad.length() / FLT_LOOK), 1)
	var intKinds: PackedInt32Array = PackedInt32Array()
	var nseFarms: FastNoiseLite = FastNoiseLite.new()
	nseFarms.seed = resIsland.seed + 76
	nseFarms.frequency = 1.0 / 2600.0
	nseFarms.fractal_type = FastNoiseLite.FRACTAL_NONE
	for intLook: int in intLooks:
		var intKnown: int = objRoad.intLooks[mini(intLook, objRoad.intLooks.size() - 1)] if not objRoad.intLooks.is_empty() else -1
		intKinds.append(intKnown if intKnown >= 0 else _look(resIsland, objRoad.at((float(intLook) + 0.5) * FLT_LOOK), arrNodes if objRoad.intLooks.is_empty() else ([] as Array[Dictionary]), nseFarms))
	while true:
		var intStarts: PackedInt32Array = _starts(intKinds)
		var intShort: int = -1
		var intLeast: int = roundi((FLT_SHORTEST if objRoad.intLooks.is_empty() else FLT_SHORTEST_REAL) / FLT_LOOK)
		for intPart: int in intStarts.size():
			var intEnd: int = intStarts[intPart + 1] if intPart + 1 < intStarts.size() else intLooks
			if (intKinds[intStarts[intPart]] > Kind.VILLAGE or not objRoad.intLooks.is_empty()) and intEnd - intStarts[intPart] < intLeast:
				intLeast = intEnd - intStarts[intPart]
				intShort = intPart
		if intShort < 0 or intStarts.size() < 2:
			break
		var intInto: int = intKinds[intStarts[intShort - 1]] if intShort > 0 else intKinds[intStarts[1]]
		for intLook: int in range(intStarts[intShort], intStarts[intShort] + intLeast):
			intKinds[intLook] = intInto
	for arrOne: Array in ARR_BY_HAND:
		if objRoad.intLooks.is_empty() and int(arrOne[0]) == resIsland.seed and int(arrOne[1]) == intRoad:
			for intLook: int in range(roundi(float(arrOne[2]) / FLT_LOOK), mini(roundi(float(arrOne[3]) / FLT_LOOK), intLooks)):
				intKinds[intLook] = int(arrOne[4])
	for dicNode: Dictionary in arrNodes if objRoad.intLooks.is_empty() else ([] as Array[Dictionary]):
		if dicNode.has("estate") and (int(dicNode.trunk) == intRoad or str(dicNode.name) == objRoad.strName):
			for intLook: int in intLooks:
				var vc3Here: Vector3 = objRoad.at((float(intLook) + 0.5) * FLT_LOOK)
				if int(dicNode.trunk) != intRoad or vc3Here.distance_to(dicNode.at as Vector3) < FLT_ESTATE:
					intKinds[intLook] = Kind.ESTATE
	var arrOut: Array[Dictionary] = []
	for intStart: int in _starts(intKinds):
		if not arrOut.is_empty():
			arrOut[-1].to = float(intStart) * FLT_LOOK
		arrOut.append({"kind": intKinds[intStart] as Kind, "from": float(intStart) * FLT_LOOK, "to": objRoad.length()})
	return arrOut


## All of a big city is one town: cut only so that the lamps and rails are chosen anew now and then.
static func _city_split(objRoad: RoadLine) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	var intParts: int = maxi(roundi(objRoad.length() / FLT_CITY_PART), 1)
	for intPart: int in intParts:
		arrOut.append({"kind": Kind.TOWN, "from": objRoad.length() * float(intPart) / float(intParts), "to": objRoad.length() * float(intPart + 1) / float(intParts)})
	return arrOut


## Where each run of the same number begins.
static func _starts(intKinds: PackedInt32Array) -> PackedInt32Array:
	var intStarts: PackedInt32Array = PackedInt32Array([0])
	for intLook: int in range(1, intKinds.size()):
		if intKinds[intLook] != intKinds[intLook - 1]:
			intStarts.append(intLook)
	return intStarts


## Is this node of RoadNet a place of its own, and not only a turning or the end of a lane? One with "place" is a village that
## a road goes through where no other meets it: it has "end" as well, as it is no junction.
static func is_place(dicNode: Dictionary) -> bool:
	return not dicNode.has("trunk") and (not dicNode.has("end") or dicNode.has("place"))


func _look(resIsland: IslandSettings, vc3At: Vector3, arrNodes: Array[Dictionary], nseFarms: FastNoiseLite) -> Kind:
	for dicNode: Dictionary in arrNodes:
		if not is_place(dicNode):
			continue
		var strName: String = str(dicNode.name)
		var fltFar: float = Vector2(vc3At.x - (dicNode.at as Vector3).x, vc3At.z - (dicNode.at as Vector3).z).length()
		if (strName.contains("town") or strName.contains("port")) and fltFar < FLT_TOWN:
			return Kind.TOWN
		if strName.contains("village") and fltFar < FLT_VILLAGE:
			return Kind.VILLAGE
	if vc3At.y > FLT_MOOR:
		return Kind.MOOR
	if resIsland is LakeSettings and resIsland.inland(vc3At.x, vc3At.z) < 0.0: # No wood on a causeway.
		return Kind.COAST
	if resIsland.moisture(vc3At.x, vc3At.z) > FLT_WOOD:
		return Kind.TUNNEL
	if resIsland.inland(vc3At.x, vc3At.z) < FLT_SHORE:
		return Kind.COAST
	if vc3At.y > FLT_HILL:
		return Kind.BANKS
	return Kind.HEDGES if nseFarms.get_noise_2d(vc3At.x, vc3At.z) > -0.05 else Kind.FARMLAND


# ---------------------------------------------------------------- what each kind has beside the road

func _furnish(resIsland: IslandSettings, objRoad: RoadLine, intRoad: int, dicStretch: Dictionary) -> void:
	var fltFrom: float = maxf(float(dicStretch.from), 0.0)
	var fltTo: float = minf(float(dicStretch.to), objRoad.length())
	var intKind: Kind = dicStretch.kind
	var intPick: int = hash([resIsland.seed, objRoad.intWhole, roundi(maxf(float(dicStretch.began), FLT_JUNCTION))])
	var vc3Middle: Vector3 = objRoad.at((fltFrom + fltTo) * 0.5)
	var vc2Right: Vector2 = _right(objRoad, (fltFrom + fltTo) * 0.5)
	var fltToRight: float = resIsland.inland(vc3Middle.x + vc2Right.x * 150.0, vc3Middle.z + vc2Right.y * 150.0)
	var fltToLeft: float = resIsland.inland(vc3Middle.x - vc2Right.x * 150.0, vc3Middle.z - vc2Right.y * 150.0)
	var fltSeaSide: float = 1.0 if fltToRight < fltToLeft else -1.0
	var bolSea: bool = minf(fltToRight, fltToLeft) < FLT_SHORE
	var fltPathSide: float = 1.0 if (intPick & 1) == 0 else -1.0
	var fltEstate: float = estate_side(objRoad)
	# Paths go on to the junctions, where their own begin.
	var fltPathFrom: float = maxf(fltFrom, RoadNet.turn_of(_arrNodes[objRoad.intFrom]))
	var fltPathTo: float = minf(fltTo, objRoad.length() - RoadNet.turn_of(_arrNodes[objRoad.intTo]))
	if objRoad.bolLane and is_built_up(intKind): # Only grass: caravans and chalets stand right beside it.
		return
	for fltSide: float in [-1.0, 1.0]:
		var vc2Reach: Vector2 = reach(objRoad, _arrNodes, dicStretch, fltSide, FLT_JUNCTION)
		fltFrom = vc2Reach.x
		fltTo = vc2Reach.y
		if fltTo - fltFrom < (FLT_LEAST_STREET if _bolStreets else FLT_LEAST_ROOM) and not ((_bolStreets or CityLook.bolOn) and is_built_up(intKind) and fltPathTo - fltPathFrom > FLT_LEAST_STREET):
			continue
		var vc2Curves: PackedVector2Array = _curves(objRoad, maxf(fltFrom, 0.0), minf(fltTo, objRoad.length())) if is_built_up(intKind) and not _bolStreets else PackedVector2Array()
		var bolPath: bool = fltSide == fltPathSide
		var bolOther: bool = ((intPick >> (2 if fltSide > 0.0 else 3)) & 1) == 0
		var arrNew: Array[Run] = []
		match intKind:
			Kind.TOWN:
				if CityLook.bolOn:
					arrNew.append(_run(Part.PATH, 0.0, CityLook.FLT_PATH, FLT_PATH_HIGH, false))
					arrNew.append(_run(Part.RAILING, CityLook.FLT_RAIL, 0.14, 0.85))
					arrNew.append(_run(Part.LAMPS, CityLook.FLT_RAIL + 0.35, 0.2, 9.0, false))
				elif CityLook.bolBritish: # Wide pavements too, with the lamps by the kerb, and no garden walls.
					arrNew.append(_run(Part.PATH, 0.0, CityLook.FLT_PATH, FLT_PATH_HIGH, false))
					if bolPath:
						arrNew.append(_run(Part.LAMPS, CityLook.FLT_LAMPS, 0.2, 7.5, false))
				else:
					arrNew.append(_run(Part.PATH, 0.0, 2.0, FLT_PATH_HIGH, false))
				if CityLook.bolOn:
					pass
				elif CityLook.bolBritish:
					if _is_by_river(resIsland, vc3Middle, vc2Right * fltSide):
						arrNew.append(_run(Part.RAILING, CityLook.FLT_PATH + 0.1, 0.3, 1.15))
				elif bolSea and fltSide == fltSeaSide:
					arrNew.append(_run(Part.RAILING, 2.1, 0.3, 1.15))
				else:
					arrNew.append(_run(Part.WALL, 2.05, 0.3, 0.95))
				if bolPath and not CityLook.bolOn and not CityLook.bolBritish:
					arrNew.append(_run(Part.LAMPS, 1.7, 0.2, 7.0, false))
			Kind.VILLAGE:
				if bolPath:
					arrNew.append(_run(Part.PATH, 0.0, 1.6, FLT_PATH_HIGH, false))
				else: # A kerb alone round the long curves, and a path as far as the junctions' own.
					var fltPathDone: float = fltPathFrom # On a short street the paths of its two ends meet.
					for vc2Curve: Vector2 in vc2Curves:
						_keep(_whole(_run(Part.PATH, 0.0, 0.4, FLT_PATH_HIGH, false), intKind, intRoad, fltSide, vc2Curve.x, vc2Curve.y, vc2Curves))
					if float(dicStretch.from) <= 0.0 and not _arrNodes[objRoad.intFrom].has("end"):
						_keep(_whole(_run(Part.PATH, 0.0, 1.6, FLT_PATH_HIGH, false), intKind, intRoad, fltSide, fltPathFrom, minf(maxf(fltFrom, fltPathFrom + FLT_PATH_ON), fltPathTo), vc2Curves))
						fltPathDone = minf(maxf(fltFrom, fltPathFrom + FLT_PATH_ON), fltPathTo)
					if float(dicStretch.to) >= objRoad.length() and (not _arrNodes[objRoad.intTo].has("end") or objRoad.fltEndPath > 0.0):
						_keep(_whole(_run(Part.PATH, 0.0, 1.6, FLT_PATH_HIGH, false), intKind, intRoad, fltSide, maxf(minf(fltTo, fltPathTo - FLT_PATH_ON), fltPathDone), fltPathTo, vc2Curves))
				arrNew.append(_run(Part.WALL, 1.7, 0.45, 1.15) if bolPath or bolOther else _run(Part.HEDGE, 1.0, 1.1, 1.5))
			Kind.TUNNEL:
				if bolPath:
					arrNew.append(_run(Part.PATH, 0.0, 1.6, FLT_PATH_HIGH, false))
					arrNew.append(_run(Part.BANK, 1.65, 2.6, 0.9))
				else:
					arrNew.append(_run(Part.WALL, 0.9, 0.5, 1.05) if bolOther else _run(Part.HEDGE, 0.9, 1.4, 1.7))
			Kind.HEDGES:
				arrNew.append(_run(Part.HEDGE, 1.0, 1.5, 1.9))
			Kind.FARMLAND:
				arrNew.append(_run(Part.WALL, 1.3, 0.5, 0.95) if bolOther else _run(Part.FENCE, 1.6, 0.1, 1.1))
			Kind.BANKS:
				arrNew.append(_run(Part.BANK, 0.15, 3.4, 1.0))
			Kind.MOOR:
				arrNew.append(_run(Part.POSTS, 0.9, 0.12, 1.0, false))
				arrNew.append(_run(Part.BANK, 1.5, 2.2, 0.28, false))
			Kind.COAST:
				arrNew.append(_run(Part.RAILING, 0.7, 0.3, 1.15) if fltSide == fltSeaSide or LakePlanner.is_over_water(objRoad) else _run(Part.BANK, 0.2, 3.2, 0.9))
			Kind.ESTATE:
				arrNew.append(_run(Part.PATH, 0.0, 1.8, FLT_PATH_HIGH, false))
				if fltEstate == fltSide: # The estate's wooden fence along the main road.
					arrNew.append(_run(Part.FENCE, 2.4, 0.1, 1.1))
				elif fltEstate != 0.0:
					arrNew.append(_run(Part.HEDGE, 1.9, 1.5, 1.9))
				elif bolPath:
					arrNew.append(_run(Part.LAMPS, 1.5, 0.2, 6.0, false))
		for objRun: Run in arrNew:
			_whole(objRun, intKind, intRoad, fltSide, fltFrom, fltTo, vc2Curves)
			if objRun.intPart == Part.PATH and is_built_up(intKind): # On to the junction, where its own begins.
				objRun.fltFrom = fltPathFrom
				objRun.fltTo = fltPathTo
			if intKind == Kind.TOWN or objRun.intPart == Part.PATH or (objRun.intPart == Part.RAILING):
				_keep(objRun)
			else:
				_keep_round_rocks(objRoad, objRun)


## Is there water just beyond the pavement on this side of a British city's street?
static func _is_by_river(resIsland: IslandSettings, vc3At: Vector3, vc2Out: Vector2) -> bool:
	for fltOut: float in [16.0, 24.0, 32.0]:
		if resIsland.natural_height(vc3At.x + vc2Out.x * fltOut, vc3At.z + vc2Out.y * fltOut) < resIsland.sea_level:
			return true
	return false


## A racetrack's kerbs and barriers, on both sides (TrackSides).
func _furnish_track(objRoad: RoadLine, intRoad: int) -> void:
	TrackSides.kerbs(objRoad)
	for fltSide: float in [-1.0, 1.0]:
		for vc2Part: Vector2 in TrackSides.kerb_parts(objRoad, fltSide):
			_keep(_whole(_run(Part.KERBS, 0.0, TrackSides.FLT_KERB_WIDE, 0.0, false), Kind.TRACK, intRoad, fltSide, vc2Part.x, vc2Part.y, PackedVector2Array()))
		for vc2Part: Vector2 in TrackSides.barrier_parts(_arrRoads, intRoad, self, fltSide):
			_keep(_whole(_run(Part.BARRIER, TrackSides.barrier_out(objRoad), TrackSides.FLT_BARRIER_WIDE, TrackSides.FLT_BARRIER_HIGH), Kind.TRACK, intRoad, fltSide, vc2Part.x, vc2Part.y, PackedVector2Array()))
			if objRoad.bolStreet and fltSide > 0.0: # Street lamps behind it.
				_keep(_whole(_run(Part.LAMPS, TrackSides.FLT_STREET_BARRIER + 0.7, 0.2, 6.5, false), Kind.TRACK, intRoad, fltSide, vc2Part.x, vc2Part.y, PackedVector2Array()))


## The long curves between two distances along a road: from and to.
static func _curves(objRoad: RoadLine, fltFrom: float, fltTo: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	var fltStart: float = -1.0
	var fltWay: float = 0.0
	var fltAt: float = fltFrom
	while fltAt <= fltTo + 4.0:
		var fltBend: float = _bend(objRoad, fltAt) if fltAt <= fltTo else 0.0
		var bolBends: bool = absf(fltBend) > 1.0 / FLT_CURVE
		if fltStart >= 0.0 and (not bolBends or signf(fltBend) != fltWay):
			if fltAt - fltStart >= FLT_CURVE_LONG:
				var vc2Curve: Vector2 = Vector2(maxf(fltStart - FLT_CURVE_MORE, fltFrom), minf(fltAt + FLT_CURVE_MORE, fltTo))
				if not vc2Out.is_empty() and vc2Curve.x <= vc2Out[-1].y: # Straight on into the next bend.
					vc2Out[-1] = Vector2(vc2Out[-1].x, vc2Curve.y)
				else:
					vc2Out.append(vc2Curve)
			fltStart = -1.0
		if bolBends and fltStart < 0.0:
			fltStart = fltAt
			fltWay = signf(fltBend)
		fltAt += 4.0
	return vc2Out


## Rocks and gorse take the place of what else would stand on the inside of a tight corner.
func _keep_round_rocks(objRoad: RoadLine, objRun: Run) -> void:
	var fltStart: float = objRun.fltFrom
	var fltCorner: float = -1.0
	var fltAt: float = objRun.fltFrom
	while fltAt <= objRun.fltTo:
		var bolTight: bool = _bend(objRoad, fltAt) * objRun.fltSide > 1.0 / FLT_TIGHT and fltAt < objRun.fltTo - 8.0
		if bolTight and fltCorner < 0.0:
			fltCorner = fltAt
		elif not bolTight and fltCorner >= 0.0:
			if fltAt - fltCorner > 20.0:
				if objRun.bolSolid: # Only once: a stretch has one solid part on each side.
					var objRocks: Run = _run(Part.ROCKS, maxf(objRun.fltOut - 0.4, 0.45), 0.9, 1.1)
					objRocks.intKind = objRun.intKind
					objRocks.intRoad = objRun.intRoad
					objRocks.fltSide = objRun.fltSide
					objRocks.fltFrom = fltCorner
					objRocks.fltTo = fltAt
					_keep(objRocks)
				_keep(_part_of(objRun, fltStart, fltCorner))
				fltStart = fltAt
			fltCorner = -1.0
		fltAt += 4.0
	_keep(_part_of(objRun, fltStart, objRun.fltTo))


static func _run(intPart: Part, fltOut: float, fltWide: float, fltHigh: float, bolSolid: bool = true) -> Run:
	var objRun: Run = Run.new()
	objRun.intPart = intPart
	objRun.fltOut = fltOut
	objRun.fltWide = fltWide
	objRun.fltHigh = fltHigh
	objRun.bolSolid = bolSolid
	return objRun


## Fills in where a new part stands.
static func _whole(objRun: Run, intKind: Kind, intRoad: int, fltSide: float, fltFrom: float, fltTo: float, vc2Painted: PackedVector2Array) -> Run:
	objRun.intKind = intKind
	objRun.intRoad = intRoad
	objRun.fltSide = fltSide
	objRun.fltFrom = fltFrom
	objRun.fltTo = fltTo
	if objRun.intPart == Part.PATH:
		objRun.vc2Painted = vc2Painted
	return objRun


static func _part_of(objWhole: Run, fltFrom: float, fltTo: float) -> Run:
	var objRun: Run = _run(objWhole.intPart, objWhole.fltOut, objWhole.fltWide, objWhole.fltHigh, objWhole.bolSolid)
	objRun.intKind = objWhole.intKind
	objRun.intRoad = objWhole.intRoad
	objRun.fltSide = objWhole.fltSide
	objRun.fltFrom = fltFrom
	objRun.fltTo = fltTo
	return objRun


func _keep(objRun: Run) -> void:
	if objRun.intPart != Part.PARAPET: # Nothing else is on a bridge or in a tunnel.
		for vc2Bridge: Vector2 in _arrRoads[objRun.intRoad].walled():
			var vc2Clear: Vector2 = Vector2(vc2Bridge.x - FLT_PARAPET_MORE, vc2Bridge.y + FLT_PARAPET_MORE)
			if objRun.fltFrom < vc2Clear.y - 0.01 and objRun.fltTo > vc2Clear.x + 0.01:
				for vc2Left: Vector2 in [Vector2(objRun.fltFrom, vc2Clear.x), Vector2(vc2Clear.y, objRun.fltTo)]:
					if vc2Left.y > vc2Left.x:
						_keep(_whole(_part_of(objRun, vc2Left.x, vc2Left.y), objRun.intKind, objRun.intRoad, objRun.fltSide, vc2Left.x, vc2Left.y, objRun.vc2Painted))
				return
		for vc2Rails: Vector2 in _arrRoads[objRun.intRoad].vc2Rails[1 if objRun.fltSide > 0.0 else 0]: # Nor on a railway.
			if objRun.fltFrom < vc2Rails.y - 0.01 and objRun.fltTo > vc2Rails.x + 0.01:
				for vc2Left: Vector2 in [Vector2(objRun.fltFrom, vc2Rails.x), Vector2(vc2Rails.y, objRun.fltTo)]:
					if vc2Left.y > vc2Left.x:
						_keep(_whole(_part_of(objRun, vc2Left.x, vc2Left.y), objRun.intKind, objRun.intRoad, objRun.fltSide, vc2Left.x, vc2Left.y, objRun.vc2Painted))
				return
	if objRun.fltTo - objRun.fltFrom < (FLT_LEAST_STREET if _bolStreets else FLT_LEAST):
		return
	var arrLists: Array = _arrLists[objRun.intRoad]
	for intList: int in range(maxi(floori(objRun.fltFrom / FLT_LIST), 0), mini(floori(objRun.fltTo / FLT_LIST), arrLists.size() - 1) + 1):
		var intRuns: PackedInt32Array = arrLists[intList]
		intRuns.append(arrRuns.size())
		arrLists[intList] = intRuns
	arrRuns.append(objRun)


## Leaves a way in: no wall, hedge, fence or railing on one side of a road between two distances along it.
func open_up(intRoad: int, fltSide: float, fltFrom: float, fltTo: float) -> void:
	for intRun: int in arrRuns.size():
		var objRun: Run = arrRuns[intRun]
		if objRun.intRoad != intRoad or objRun.fltSide != fltSide or not objRun.intPart in [Part.WALL, Part.HEDGE, Part.FENCE, Part.RAILING] or objRun.fltTo <= fltFrom or objRun.fltFrom >= fltTo:
			continue
		var fltEnd: float = objRun.fltTo
		# (It stays in the lists of where it was: nobody finds it there any more.)
		objRun.fltTo = maxf(fltFrom, objRun.fltFrom)
		if fltEnd > fltTo:
			_keep(_part_of(objRun, fltTo, fltEnd))


static func _right(objRoad: RoadLine, fltAlong: float) -> Vector2:
	var vc3Way: Vector3 = objRoad.at(fltAlong + 2.0) - objRoad.at(fltAlong - 2.0)
	return Vector2(-vc3Way.z, vc3Way.x).normalized()


## 1 / radius, positive when it turns right.
static func _bend(objRoad: RoadLine, fltAlong: float) -> float:
	return RoadPlanner.bend(objRoad.at(fltAlong - 12.0), objRoad.at(fltAlong), objRoad.at(fltAlong + 12.0))


# ---------------------------------------------------------------- what the bike asks

static func _square(fltX: float, fltZ: float) -> Vector2i:
	return Vector2i(floori(fltX / FLT_SQUARE), floori(fltZ / FLT_SQUARE))


## Every few points of the roads in this square: road, point, road, point...
func points_in(vc2iSquare: Vector2i) -> PackedInt32Array:
	return _dicSquares.get(vc2iSquare, PackedInt32Array())


## Puts objSpot at the nearest road to this place (world position). False when none is near.
func find(vc3At: Vector3, objSpot: Spot) -> bool:
	var intPoint: int = -1
	if objSpot.intRoad >= 0:
		var objLast: RoadLine = _arrRoads[objSpot.intRoad]
		if objSpot.fltAlong > FLT_JUNCTION and objSpot.fltAlong < objLast.length() - FLT_JUNCTION and absf(objSpot.across(vc3At.x, vc3At.z)) < 40.0 and objSpot.vc2Middle.distance_to(Vector2(vc3At.x, vc3At.z)) < 60.0:
			intPoint = roundi(objSpot.fltAlong / objLast.fltStep)
	if intPoint < 0: # Not on a road before, or near a junction where others are close.
		var fltBest: float = INF
		var vc2iMiddle: Vector2i = _square(vc3At.x, vc3At.z)
		for intSquare: int in 9:
			@warning_ignore("integer_division") # A row of three: rounding down is meant.
			var vc2iSquare: Vector2i = vc2iMiddle + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1)
			var intHere: PackedInt32Array = _dicSquares.get(vc2iSquare, PackedInt32Array())
			for intItem: int in range(0, intHere.size(), 2):
				var vc3Point: Vector3 = _arrRoads[intHere[intItem]].vc3Points[intHere[intItem + 1]]
				var fltFar: float = Vector2(vc3Point.x - vc3At.x, vc3Point.z - vc3At.z).length_squared()
				if _bolStreets and fltFar < FLT_CLOSE_LOOK * FLT_CLOSE_LOOK: # Streets are close together: which one it is matters.
					var vc3Points: PackedVector3Array = _arrRoads[intHere[intItem]].vc3Points
					var vc3Next: Vector3 = vc3Points[mini(intHere[intItem + 1] + INT_SKIP_STREETS, vc3Points.size() - 1)]
					fltFar = Geometry2D.get_closest_point_to_segment(Vector2(vc3At.x, vc3At.z), Vector2(vc3Point.x, vc3Point.z), Vector2(vc3Next.x, vc3Next.z)).distance_squared_to(Vector2(vc3At.x, vc3At.z))
				if absf(vc3Point.y - vc3At.y) > FLT_LEVEL and not _arrRoads[intHere[intItem]].vc2Bridges.is_empty():
					fltFar += FLT_LEVEL_COSTS
				if fltFar < fltBest:
					fltBest = fltFar
					objSpot.intRoad = intHere[intItem]
					intPoint = intHere[intItem + 1]
		if intPoint < 0:
			objSpot.intRoad = -1
			return false
	var objRoad: RoadLine = _arrRoads[objSpot.intRoad]
	var fltAlong: float = float(intPoint) * objRoad.fltStep if objSpot.fltAlong < FLT_JUNCTION or absf(objSpot.fltAlong - float(intPoint) * objRoad.fltStep) > objRoad.fltStep else objSpot.fltAlong
	for intTry: int in 4:
		var vc3Middle: Vector3 = objRoad.at(fltAlong)
		var vc2Way: Vector2 = _right(objRoad, fltAlong).orthogonal() # Forwards.
		var fltMore: float = (Vector2(vc3At.x, vc3At.z) - Vector2(vc3Middle.x, vc3Middle.z)).dot(vc2Way)
		fltAlong = clampf(fltAlong + clampf(fltMore, -20.0, 20.0), 0.0, objRoad.length())
		if absf(fltMore) < 0.05:
			break
	var vc3Here: Vector3 = objRoad.at(fltAlong)
	objSpot.fltAlong = fltAlong
	objSpot.fltRoadHeight = vc3Here.y
	objSpot.vc2Middle = Vector2(vc3Here.x, vc3Here.z)
	objSpot.vc2Right = _right(objRoad, fltAlong)
	objSpot.fltAcross = objSpot.across(vc3At.x, vc3At.z)
	return true


## The part of this sort on one side (-1 left, 1 right) at this place, or null.
func part_at(objSpot: Spot, fltSide: float, intPart: Part) -> Run:
	if objSpot.intRoad < 0:
		return null
	for intRun: int in runs_in(objSpot.intRoad, floori(objSpot.fltAlong / FLT_LIST)):
		var objRun: Run = arrRuns[intRun]
		if objRun.intPart == intPart and objRun.fltSide == fltSide and objSpot.fltAlong >= objRun.fltFrom and objSpot.fltAlong <= objRun.fltTo:
			return objRun
	return null


## What a bike going from one place to another beside this spot runs into: which way pushes it back
## off, seen from above, or zero for nothing. fltUp is its height over the road (m).
func hit(objSpot: Spot, vc3From: Vector3, vc3To: Vector3, fltUp: float) -> Vector2:
	if objSpot.intRoad < 0:
		return Vector2.ZERO
	var fltTo: float = objSpot.across(vc3To.x, vc3To.z)
	var fltSide: float = 1.0 if fltTo >= 0.0 else -1.0
	var objRoad: RoadLine = _arrRoads[objSpot.intRoad]
	var vc2Rails: Vector2 = objRoad.barrier(objSpot.fltAlong) if not objRoad.vc2Reserves.is_empty() else Vector2.ZERO
	if vc2Rails.y > 0.0 and fltUp < vc2Rails.y * RoadWidths.FLT_RAIL_HIGH: # (Whoever is between its rails gets out again.)
		var fltFrom: float = objSpot.across(vc3From.x, vc3From.z)
		if absf(fltFrom) > vc2Rails.x and (absf(fltTo) < vc2Rails.x + FLT_BIKE or fltFrom * fltTo < 0.0):
			return objSpot.vc2Right * signf(fltFrom)
	if objRoad.pit(fltSide, objSpot.fltAlong) > 0.0:
		var vc2Pit: Vector2 = _hit_pit_wall(objSpot, objRoad, fltSide, objSpot.across(vc3From.x, vc3From.z) * fltSide, absf(fltTo), fltUp)
		if vc2Pit != Vector2.ZERO:
			return vc2Pit
	var fltEdge: float = objRoad.edge(fltSide, objSpot.fltAlong)
	var fltNow: float = absf(fltTo) - fltEdge
	if fltNow < 0.0: # On the tarmac nothing else is in the way.
		return Vector2.ZERO
	var fltBefore: float = objSpot.across(vc3From.x, vc3From.z) * fltSide - fltEdge
	for intRun: int in runs_in(objSpot.intRoad, floori(objSpot.fltAlong / FLT_LIST)):
		var objRun: Run = arrRuns[intRun]
		if not objRun.bolSolid or objRun.intPart == Part.BANK or objRun.fltSide != fltSide or objSpot.fltAlong < objRun.fltFrom + 2.0 or objSpot.fltAlong > objRun.fltTo - 2.0 or fltUp > objRun.fltHigh:
			continue
		var fltMiddle: float = objRun.fltOut + objRun.fltWide * 0.5
		if fltBefore <= fltMiddle and fltNow > objRun.fltOut - FLT_BIKE:
			return objSpot.vc2Right * -fltSide
		if fltBefore > fltMiddle and fltNow < objRun.fltOut + objRun.fltWide + FLT_BIKE:
			return objSpot.vc2Right * fltSide
	return objPlaces.blocked(objSpot, vc3From, vc3To, fltUp, FLT_BIKE) if objPlaces != null else Vector2.ZERO


## How far up a bank a bike fltUp metres above the road is at this place (world position): x and z point
## back to the road, as long as the share of what can be climbed; y is the height of the bank there.
## Past the top, from the field, only the height is given. Call find() first.
func climb(objSpot: Spot, vc3At: Vector3, fltUp: float) -> Vector3:
	if objSpot.intRoad < 0:
		return Vector3.ZERO
	var fltAcross: float = objSpot.across(vc3At.x, vc3At.z)
	var fltSide: float = 1.0 if fltAcross >= 0.0 else -1.0
	var fltNow: float = absf(fltAcross) - _arrRoads[objSpot.intRoad].edge(fltSide, objSpot.fltAlong)
	if fltNow < -FLT_BIKE:
		return Vector3.ZERO
	var objBank: Run = part_at(objSpot, fltSide, Part.BANK)
	if objBank == null or not objBank.bolSolid or fltUp > objBank.fltHigh:
		return Vector3.ZERO
	# It starts and stops with a slope, not a step.
	var fltWhole: float = clampf(minf(objSpot.fltAlong - objBank.fltFrom, objBank.fltTo - objSpot.fltAlong) / 6.0, 0.0, 1.0)
	var fltShare: float = clampf((fltNow - objBank.fltOut + FLT_BIKE) / (FLT_BIKE + objBank.fltWide * FLT_CLIMB), 0.0, 1.0) * fltWhole
	if fltNow > objBank.fltOut + objBank.fltWide * 0.6:
		fltShare = 0.0
	var fltHigh: float = 0.0
	var fltOver: float = (fltNow - objBank.fltOut) / objBank.fltWide
	for intCorner: int in ARR_BANK.size() - 1:
		if fltOver >= ARR_BANK[intCorner].x and fltOver < ARR_BANK[intCorner + 1].x:
			fltHigh = remap(fltOver, ARR_BANK[intCorner].x, ARR_BANK[intCorner + 1].x, ARR_BANK[intCorner].y, ARR_BANK[intCorner + 1].y)
	var vc2Down: Vector2 = objSpot.vc2Right * -fltSide * fltShare
	return Vector3(vc2Down.x, fltHigh * objBank.fltHigh * fltWhole, vc2Down.y)


## The marker posts along one side near here: numbers that count along the road, FLT_POST_EVERY apart.
static func post_place(intPost: int) -> float:
	return (float(intPost) + 0.5) * FLT_POST_EVERY


## The wall between a racetrack and its pit lane, from either side: both places are metres from the middle.
func _hit_pit_wall(objSpot: Spot, objRoad: RoadLine, fltSide: float, fltFrom: float, fltTo: float, fltUp: float) -> Vector2:
	var objWall: Run = part_at(objSpot, fltSide, Part.PIT_WALL)
	if objWall == null or fltUp > objWall.fltHigh:
		return Vector2.ZERO
	var fltNear: float = objRoad.half(objSpot.fltAlong) + objWall.fltOut
	if fltFrom <= fltNear + objWall.fltWide * 0.5:
		return objSpot.vc2Right * -fltSide if fltTo > fltNear - FLT_BIKE else Vector2.ZERO
	return objSpot.vc2Right * fltSide if fltTo < fltNear + objWall.fltWide + FLT_BIKE else Vector2.ZERO
