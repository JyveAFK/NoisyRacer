class_name RoadPlaces
extends RefCounted
## Decides what is built along the roads and where: houses in the towns and villages with more streets
## behind them, farms, huts and cairns on the moor, signs, arrow boards, telegraph poles, bunting, and
## the named corners. All of it comes from the island's seed and from the kinds of stretch RoadSides
## found, and is worked out at every start, not saved.
##
## Drop it in: you don't; RoadNet makes one with the roads. RoadPlaceMesh turns the places into shapes,
## RoadSideView shows those beside the road near the camera, and TownView shows every house from afar.
## RoadSides.hit() asks blocked(), so houses and signs are solid.

enum Sort { HOUSE, CAIRN, POLE, LIMIT, LIMIT_END, NAME, ARROWS, BUNTING, STREET, CAR, ROUNDABOUT, SOLID, STOP, SHELTER, CROSSING, BOARDS, DIRECTION, PHONE_BOX, FLAG }

## (SOLID is only for the bike to hit: something else draws what is there.)

## Nothing is built nearer than this to a junction of whole roads (m), or to the corners of a turning.
const FLT_JUNCTION: float = 54.0
const FLT_TURNING: float = 4.0
## Real pubs, petrol stations and so on whose front is no further than this from the middle of a road open on it (m).
const FLT_FRONT: float = 30.0
## Ground that a pub, petrol station and so on would rather stand on: up or down by no more than this (m).
const FLT_LEVEL: float = 0.35
## Where the places are listed by, as in RoadSides (m).
const FLT_LIST: float = RoadSides.FLT_LIST
## A house may stand this far above or below the land at its corners (m).
const FLT_UNEVEN: float = 2.2
## Its walls go down this far below its floor (m).
const FLT_FOOT: float = 3.0
## Squares to look for houses in (m).
const FLT_SQUARE: float = 16.0
## Telegraph poles stand this far apart, and bunting hangs this often (m).
const FLT_POLES: float = 45.0
## Their wires hang from this far above the road, droop this much halfway, and keep this far from a house (m).
const FLT_WIRES: float = 7.7
const FLT_DROOP: float = 0.6
const FLT_WIRES_CLEAR: float = 1.0
## A string of flags has at most this to spare to the side for its road to count as straight (m).
const FLT_FLAGS_BEND: float = 1.5
## A corner tighter than FLT_ARROWS (radius, m) gets arrow boards. One tighter than FLT_NAMED may get a
## name, if no other with one is within FLT_BETWEEN metres.
const FLT_ARROWS: float = 62.0
const FLT_NAMED: float = 130.0
const FLT_BETWEEN: float = 1100.0
## Its board stands this far before it, either way (m).
const FLT_WARNING: float = 95.0

## The signs that warn of a large roundabout on a dual carriageway stand this far from it (m): the first in the middle,
## the second on the left; then the same where people live. On a shorter one they are nearer, but not nearer than the
## third.
const VC2_ROUNDABOUT: Vector2 = Vector2(500.0, 450.0)
const VC2_ROUNDABOUT_BUILT_UP: Vector2 = Vector2(200.0, 150.0)
const FLT_ROUNDABOUT_LEAST: float = 60.0
## Such a board: how wide it is, how high with the plate under it, and how far its foot is above the road (m).
const VC3_ROUNDABOUT: Vector3 = Vector3(1.4, 2.05, 1.05)

## A bus stop's sign on its pole, and a shelter: metres along the road, up, and across it. How far off the tarmac they
## stand, how far apart, and how far a stop may be from the place in the map file (m).
const VC3_STOP: Vector3 = Vector3(0.3, 2.9, 0.45)
const VC3_SHELTER: Vector3 = Vector3(3.4, 2.4, 1.15)
const FLT_STOP_OUT: float = 0.25
const FLT_SHELTER_OUT: float = 0.75
const FLT_STOP_BEFORE: float = 2.6
const FLT_STOP_MOVED: float = 16.0
## The island's own: how far from the middle of a town they may be, looked for every so many metres, how far apart the
## two of a pair are along the road, at least and at most, and how far from where a ride starts (m).
const FLT_STOPS_FAR: float = 600.0
const FLT_STOPS_STEP: float = 3.0
const VC2_STOPS_APART: Vector2 = Vector2(12.0, 90.0)
const FLT_STOPS_START: float = 60.0
## A road this near to the middle of a village goes through it (m).
const FLT_THROUGH: float = 30.0
## The lights and barrier of a level crossing: metres along the road, up, and across it; how far off the tarmac they
## stand, and how far before the place that is left free for the railway (m).
const VC3_CROSSING: Vector3 = Vector3(0.9, 3.0, 0.7)
const FLT_CROSSING_OUT: float = 0.35
const FLT_CROSSING_BEFORE: float = 0.7
## A red telephone box: metres along the road, up, and across it. It stands this far round the corner of a side street, at
## the back of its path with this much behind it, and there has to be this much path in front of it (m).
const VC3_PHONE_BOX: Vector3 = Vector3(0.92, 2.51, 0.92)
const VC3_LONDON_BOX: Vector3 = Vector3(1.06, 2.83, 1.06)
const FLT_PHONE_IN: float = 3.0
const FLT_PHONE_BACK: float = 0.06
const FLT_PHONE_FRONT: float = 0.4
## Street lamps stand at every so many metres (RoadSideMesh._lamps()): a shelter keeps its middle this far from them.
const FLT_LAMPS: float = 45.0
## The pole of a flag along a red road: its foot, and how high.
const VC3_FLAG: Vector3 = Vector3(0.18, 9.4, 0.18)
const FLT_LAMP_CLEAR: float = 2.2

const ARR_WALLS: Array[Color] = [Color(0.93, 0.92, 0.88), Color(0.9, 0.86, 0.76), Color(0.95, 0.94, 0.92), Color(0.83, 0.74, 0.6), Color(0.72, 0.8, 0.84), Color(0.9, 0.76, 0.7), Color(0.62, 0.36, 0.28), Color(0.66, 0.4, 0.3)]
const ARR_ROOFS: Array[Color] = [Color(0.27, 0.28, 0.31), Color(0.33, 0.33, 0.35), Color(0.55, 0.25, 0.17), Color(0.6, 0.31, 0.2), Color(0.38, 0.27, 0.22)]
## The newer houses of the estate: white, blue and brick, under dark roofs. And the cars there.
const ARR_NEW_WALLS: Array[Color] = [Color(0.93, 0.93, 0.91), Color(0.42, 0.58, 0.7), Color(0.6, 0.27, 0.2), Color(0.9, 0.89, 0.85), Color(0.64, 0.31, 0.23)]
const ARR_CARS: Array[Color] = [Color(0.75, 0.76, 0.78), Color(0.08, 0.09, 0.11), Color(0.5, 0.06, 0.06), Color(0.1, 0.18, 0.38), Color(0.88, 0.88, 0.86), Color(0.25, 0.28, 0.3)]
const COL_STONE: Color = Color(0.6, 0.58, 0.53)
const COL_WHITE: Color = Color(0.95, 0.94, 0.91)
const COL_SLATE: Color = Color(0.27, 0.28, 0.31)

## Words that corners are named from. All invented: no names from real races.
const ARR_FIRST: Array[String] = ["Heron", "Thistle", "Larch", "Otter", "Cobbler's", "Miller's", "Fallow", "Bramble", "Lantern", "Tinker's", "Rowan", "Plover", "Saddler's", "Foxglove", "Kettle", "Harrier", "Copper", "Drover's", "Juniper", "Beacon", "Badger", "Cartwheel", "Ferryman's", "Magpie", "Hollow", "Starling", "Piper's", "Clover", "Salter's", "Curlew"]
const ARR_MOOR: Array[String] = ["Raven", "Heather", "Cairn", "Buzzard", "Peat Cutter's", "Cold Stone", "Shepherd's", "Cloud", "Long Shadow", "Grouse"]
const ARR_STREETS: Array[String] = ["Lane", "Road", "Street", "Close", "Terrace", "Hill"]
const ARR_LAST: Array[String] = ["Bend", "Corner", "Turn", "Elbow", "Sweep"]


## A building anywhere: its footprint's middle on its floor, with +z towards the road, in world positions.
class House:
	extends RefCounted
	var trnAt: Transform3D = Transform3D.IDENTITY
	## Along its front, up to the eaves, and front to back (m).
	var vc3Size: Vector3 = Vector3(6.0, 5.4, 7.5)
	var fltRoof: float = 2.4
	## How far its walls go down below its floor (m): further on a slope.
	var fltFoot: float = FLT_FOOT
	var colWall: Color = Color.WHITE
	var colRoof: Color = Color.GRAY
	## Rows of windows, 0 for none (barns), and windows in a row.
	var intStoreys: int = 2
	var intWindows: int = 2
	var intDice: int = 0
	## In a big city: which side has shops and signs (CityMesh.side()), or -1.
	var intShown: int = -1
	## With flowers, a bay window (town) or a porch (country) in front.
	var bolBay: bool = false
	var bolPorch: bool = false
	## What it is. All but plain houses get their look from RoadKindMesh.dress().
	var intKind: RealHouses.Kind = RealHouses.Kind.HOUSE
	## Of a pub, church and so on: the part of it with the sign, and what that says.
	var bolMain: bool = false
	## How far the tarmac goes on round a roof over petrol pumps, or in front of a building (m).
	var fltPaved: float = 0.0
	var strName: String = ""
	## A pub on a barge (BargeMesh): trnAt is then on the water, with +z to the bow. How far off the quay is, less than 0
	## without one, and how high over the water (m).
	var bolAfloat: bool = false
	var vc2Quay: Vector2 = Vector2.ZERO


## Something at a place along a road. fltOut is from the tarmac's edge to its near side (m).
class Place:
	extends RefCounted
	var intSort: Sort = Sort.HOUSE
	var intRoad: int = 0
	var fltAlong: float = 0.0
	var fltSide: float = 1.0
	var fltOut: float = 0.0
	## Metres along the road, up, and across it: what the bike hits, and nothing if it is zero.
	var vc3Size: Vector3 = Vector3.ZERO
	## Above the road (m).
	var fltUp: float = 0.0
	## 1: read by riders going up the road's numbers, -1: by those coming down.
	var intFacing: int = 1
	## Arrow boards: 1 points right as seen by the rider, -1 left. Poles: 1 if wires go on to the next one, 0 if not.
	var intPoints: int = 1
	var strText: String = ""
	## Of a level crossing's boards: from and to, metres along the road.
	var vc2Span: Vector2 = Vector2.ZERO
	var objHouse: House = null


var arrPlaces: Array[Place] = []
## Every building, those along the roads included.
var arrHouses: Array[House] = []
## {"name", "road", "at": metres along it, "world": Vector3}
var arrCorners: Array[Dictionary] = []

## Where rides start (x, z). Set it before setup(): strings of flags hang near there.
var vc2Starts: PackedVector2Array = PackedVector2Array()

## The buildings of a real place, or null. With them no house is invented, and arrHouses stays empty.
## In a big city, where the places on its direction signs are: number of the writing (CityLook.DIC_PLACES) -> x and z.
## RoadNet sets it before setup().
var dicDistricts: Dictionary[int, Vector2] = {}
var objReal: RealHouses = null

var _resIsland: IslandSettings
var _arrRoads: Array[RoadLine] = []
var _arrNodes: Array[Dictionary] = []
var _objSides: RoadSides
var _objGround: RoadGround
## All the streets of a real place, for free riding: names at their corners, and no flags.
var _bolStreets: bool = false
## Where a string of flags could hang: a road and metres along it.
var _arrFlags: Array[Vector2] = []
## Whole roads, for _is_straight().
var _dicWhole: Dictionary[int, RoadLine] = {}
## For every road, for every FLT_LIST metres: the numbers of the places there.
var _arrLists: Array[Array] = []
## Square -> [x, z, half its size, whose, ...] of the houses there.
var _dicTaken: Dictionary = {}
## The pubs, churches and so on of the island: other houses keep clear of their real outlines.
var _arrSpecials: Array[House] = []


func setup(resIsland: IslandSettings, arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], objSides: RoadSides, objGround: RoadGround) -> void:
	_resIsland = resIsland
	_arrRoads = arrRoads
	_arrNodes = arrNodes
	_objSides = objSides
	_objGround = objGround
	arrPlaces.clear()
	arrHouses.clear()
	arrCorners.clear()
	_arrLists.clear()
	_dicTaken.clear()
	_arrSpecials.clear()
	_dicWhole.clear()
	_bolStreets = not arrNodes.is_empty() and arrNodes[0].has("street")
	objReal = resIsland.real_houses() # (RoadNet has moved them out of the way of the roads.)
	for objRoad: RoadLine in arrRoads:
		var arrLists: Array[PackedInt32Array] = []
		arrLists.resize(floori(objRoad.length() / FLT_LIST) + 1)
		_arrLists.append(arrLists)
	if objReal == null:
		_add_specials()
	else:
		_open_real()
	# What stands beside the roads first, everywhere, so the streets behind keep clear of it.
	for intRoad: int in arrRoads.size():
		var arrStretches: Array = objSides.arrStretches[intRoad]
		for intStretch: int in arrStretches.size():
			_build(intRoad, arrStretches[intStretch])
			if intStretch > 0:
				_add_limits(intRoad, float(arrStretches[intStretch].from), arrStretches[intStretch - 1].kind, arrStretches[intStretch].kind, arrNodes)
	_hang_flags()
	_add_stops()
	if CityLook.bolOn:
		_add_city_signs()
	if objReal == null:
		_add_ends()
	if CityLook.bolOn: # No British street names.
		pass
	elif _bolStreets:
		_name_all_streets()
	else:
		_name_streets()
	for intRoad: int in arrRoads.size() if objReal == null else 0:
		for dicStretch: Dictionary in objSides.arrStretches[intRoad]:
			_add_streets(intRoad, dicStretch)
	_name_corners()
	if resIsland.has_phone_boxes():
		_add_phone_boxes()
	_add_flags()
	if objReal == null:
		_add_island_stops() # (Last, to keep clear of every sign.)
		_clear_wires()


## The places that touch the FLT_LIST metres of road starting at intList times that.
func places_in(intRoad: int, intList: int) -> PackedInt32Array:
	var arrLists: Array = _arrLists[intRoad]
	return arrLists[intList] if intList >= 0 and intList < arrLists.size() else PackedInt32Array()


# ---------------------------------------------------------------- along the roads

func _build(intRoad: int, dicStretch: Dictionary) -> void:
	var objRoad: RoadLine = _arrRoads[intRoad]
	var fltFrom: float = 0.0
	var fltTo: float = 0.0
	for fltSide: float in [-1.0, 1.0]:
		var vc2Reach: Vector2 = _reach(objRoad, dicStretch, fltSide)
		fltFrom = vc2Reach.x
		fltTo = vc2Reach.y
		if fltTo - fltFrom < 20.0 or objReal != null:
			continue
		var rngSide: RandomNumberGenerator = RandomNumberGenerator.new()
		rngSide.seed = hash([_resIsland.seed, objRoad.intWhole, roundi(maxf(objRoad.fltBefore + float(dicStretch.from), FLT_JUNCTION)), int(fltSide), "places"])
		match dicStretch.kind as RoadSides.Kind:
			RoadSides.Kind.TOWN:
				_add_terraces(intRoad, fltSide, fltFrom, fltTo, rngSide)
			RoadSides.Kind.VILLAGE:
				_add_cottages(intRoad, fltSide, fltFrom, fltTo, rngSide)
			RoadSides.Kind.HEDGES:
				_add_farms(intRoad, fltSide, fltFrom, fltTo, 850.0, rngSide)
			RoadSides.Kind.FARMLAND:
				_add_farms(intRoad, fltSide, fltFrom, fltTo, 560.0, rngSide)
			RoadSides.Kind.BANKS, RoadSides.Kind.COAST:
				_add_farms(intRoad, fltSide, fltFrom, fltTo, 1300.0, rngSide)
			RoadSides.Kind.MOOR:
				_add_moor(intRoad, fltSide, fltFrom, fltTo, rngSide)
			RoadSides.Kind.ESTATE:
				if _objSides.estate_side(objRoad) != -fltSide:
					_add_estate(intRoad, fltSide, fltFrom, fltTo, rngSide)
	# Clear of the turnings on either side.
	var vc2Left: Vector2 = _reach(objRoad, dicStretch, -1.0)
	var vc2Right: Vector2 = _reach(objRoad, dicStretch, 1.0)
	fltFrom = maxf(vc2Left.x, vc2Right.x)
	fltTo = minf(vc2Left.y, vc2Right.y)
	if fltTo - fltFrom < 20.0:
		return
	if RoadSides.is_built_up(dicStretch.kind) and not is_lane(intRoad) and not _bolStreets:
		var fltApart: float = maxf(_resIsland.fltFlagsApart, 10.0)
		for intLine: int in range(ceili(fltFrom / fltApart), ceili(fltTo / fltApart)):
			_arrFlags.append(Vector2(float(intRoad), float(intLine) * fltApart))
	if objRoad.bolLane:
		return
	if dicStretch.kind in [RoadSides.Kind.VILLAGE, RoadSides.Kind.HEDGES, RoadSides.Kind.FARMLAND]:
		var fltPoleSide: float = 1.0 if (hash([_resIsland.seed, objRoad.intWhole, "poles"]) & 1) == 0 else -1.0
		var objBefore: Place = null
		for intPole: int in range(ceili(fltFrom / FLT_POLES), ceili(fltTo / FLT_POLES)):
			var objPole: Place = _place(Sort.POLE, intRoad, float(intPole) * FLT_POLES, fltPoleSide, 2.45 if dicStretch.kind == RoadSides.Kind.VILLAGE else 3.0, Vector3(0.3, 8.0, 0.3))
			objPole.intPoints = 0
			if arrPlaces.is_empty() or arrPlaces.back() != objPole: # Not put up, on a bridge or a railway: no wires to it either.
				objBefore = null
				continue
			if objBefore != null:
				objBefore.intPoints = 1
			objBefore = objPole


## Wires go straight from pole to pole, so on a bend one could go through a house of the island: it is left out.
func _clear_wires() -> void:
	var dicNear: Dictionary[Vector2i, Array] = houses_by_square()
	for objPole: Place in arrPlaces:
		if objPole.intSort == Sort.POLE and objPole.intPoints == 1 and wires_hit(objPole, dicNear):
			objPole.intPoints = 0


## The island's houses by the square of FLT_POLES they stand in, for wires_hit().
func houses_by_square() -> Dictionary[Vector2i, Array]:
	var dicNear: Dictionary[Vector2i, Array] = {}
	for objHouse: House in arrHouses:
		var vc2iAt: Vector2i = _pole_square(objHouse.trnAt.origin)
		if not dicNear.has(vc2iAt):
			dicNear[vc2iAt] = []
		dicNear[vc2iAt].append(objHouse)
	return dicNear


static func _pole_square(vc3At: Vector3) -> Vector2i:
	return Vector2i(floori(vc3At.x / FLT_POLES), floori(vc3At.z / FLT_POLES))


## Do the wires from this pole to the next go through a house, or too close to one?
func wires_hit(objPole: Place, dicNear: Dictionary[Vector2i, Array]) -> bool:
	var vc3From: Vector3 = _wires_at(objPole, objPole.fltAlong)
	var vc3To: Vector3 = _wires_at(objPole, objPole.fltAlong + FLT_POLES)
	var vc2iMiddle: Vector2i = _pole_square(vc3From.lerp(vc3To, 0.5))
	for intSquare: int in 9:
		@warning_ignore("integer_division") # A row of three: rounding down is meant.
		for objHouse: House in dicNear.get(vc2iMiddle + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1), []):
			var trnTo: Transform3D = objHouse.trnAt.affine_inverse()
			var fltDeep: float = objHouse.vc3Size.z * 0.5
			for intPart: int in 31:
				var vc3In: Vector3 = trnTo * wire(vc3From, vc3To, float(intPart) / 30.0)
				# (The roof comes down from the ridge to the front and the back.)
				var fltTop: float = objHouse.vc3Size.y + objHouse.fltRoof * clampf(1.0 - (absf(vc3In.z) - FLT_WIRES_CLEAR) / fltDeep, 0.0, 1.0)
				if absf(vc3In.x) < objHouse.vc3Size.x * 0.5 + FLT_WIRES_CLEAR and absf(vc3In.z) < fltDeep + FLT_WIRES_CLEAR and vc3In.y < fltTop:
					return true
	return false


## The middle between the two wires where they hang from a pole.
func _wires_at(objPole: Place, fltAlong: float) -> Vector3:
	var objRoad: RoadLine = _arrRoads[objPole.intRoad]
	var vc3Way: Vector3 = way(objRoad, fltAlong)
	var vc3Out: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * objPole.fltSide
	return objRoad.at(fltAlong) + vc3Out * (objRoad.edge(objPole.fltSide, fltAlong) + objPole.fltOut + objPole.vc3Size.z * 0.5) + Vector3(0.0, FLT_WIRES, 0.0)


## A place on a wire that hangs between two others: 0 is the first, 1 the second.
static func wire(vc3From: Vector3, vc3To: Vector3, fltShare: float) -> Vector3:
	return vc3From.lerp(vc3To, fltShare) - Vector3(0.0, FLT_DROOP * 4.0 * fltShare * (1.0 - fltShare), 0.0)


## Strings of flags over the road in towns: all those near the start of a route, and one now and then on a long
## straight elsewhere.
func _hang_flags() -> void:
	var vc2Hung: PackedVector2Array = PackedVector2Array()
	for bolNear: bool in [true, false]:
		for vc2Flag: Vector2 in _arrFlags:
			var intRoad: int = int(vc2Flag.x)
			var vc3At: Vector3 = _arrRoads[intRoad].at(vc2Flag.y)
			var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z)
			if _is_within(vc2At, vc2Starts, _resIsland.fltFlagsNear) != bolNear:
				continue
			if not bolNear and (_is_within(vc2At, vc2Hung, _resIsland.fltFlagsEvery) or not _is_straight(intRoad, vc2Flag.y, _resIsland.fltFlagsStraight)):
				continue
			vc2Hung.append(vc2At)
			_place(Sort.BUNTING, intRoad, vc2Flag.y, 1.0, 1.85, Vector3.ZERO)
	_arrFlags.clear()


static func _is_within(vc2At: Vector2, vc2All: PackedVector2Array, fltMetres: float) -> bool:
	for vc2One: Vector2 in vc2All:
		if vc2One.distance_squared_to(vc2At) < fltMetres * fltMetres:
			return true
	return false


## Is this place in the middle of so many metres of straight road? The whole road counts, turnings or not.
func _is_straight(intRoad: int, fltAlong: float, fltMetres: float) -> bool:
	var intWhole: int = _arrRoads[intRoad].intWhole
	if not _dicWhole.has(intWhole):
		_dicWhole[intWhole] = RoadNet.whole(_arrRoads, intWhole)
	var objWhole: RoadLine = _dicWhole[intWhole]
	var fltAt: float = _arrRoads[intRoad].fltBefore + fltAlong
	if fltAt < fltMetres * 0.5 or fltAt > objWhole.length() - fltMetres * 0.5:
		return false
	var vc3A: Vector3 = objWhole.at(fltAt - fltMetres * 0.5)
	var vc3B: Vector3 = objWhole.at(fltAt + fltMetres * 0.5)
	for intPart: int in range(1, 8):
		var vc3On: Vector3 = objWhole.at(fltAt + fltMetres * (float(intPart) / 8.0 - 0.5))
		if absf(Geometry2D.get_closest_point_to_segment(Vector2(vc3On.x, vc3On.z), Vector2(vc3A.x, vc3A.z), Vector2(vc3B.x, vc3B.z)).distance_to(Vector2(vc3On.x, vc3On.z))) > FLT_FLAGS_BEND:
			return false
	return true


# ---------------------------------------------------------------- pubs, churches and the like

## Finds the room for what every town and village of the island has (TownPlaces), before any house is built there.
func _add_specials() -> void:
	var dicCount: Dictionary[RealHouses.Kind, int] = {}
	for dicNode: Dictionary in _arrNodes:
		if not RoadSides.is_place(dicNode):
			continue
		var strPlace: String = str(dicNode.name)
		var arrKinds: Array[RealHouses.Kind] = TownPlaces.has_kinds(strPlace)
		if arrKinds.is_empty():
			continue
		var vc3Middle: Vector3 = dicNode.at
		var rngPlace: RandomNumberGenerator = RandomNumberGenerator.new()
		rngPlace.seed = hash([_resIsland.seed, strPlace, "places"])
		var arrSpots: Array[Dictionary] = _spots(Vector2(vc3Middle.x, vc3Middle.z), rngPlace)
		for intKind: RealHouses.Kind in arrKinds:
			var intCount: int = dicCount.get(intKind, 0)
			var strName: String = TownPlaces.name_for(intKind, strPlace, _resIsland.seed, intCount)
			# Pubs near the middle, petrol on the way in, the rest anywhere.
			var fltPull: float = {RealHouses.Kind.PUB: 1.0, RealHouses.Kind.PETROL: -1.0, RealHouses.Kind.FASTFOOD: -1.0, RealHouses.Kind.TOWNHALL: 1.0}.get(intKind, 0.0)
			arrSpots.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return float(dicA.far) * fltPull + float(dicA.chance) * 200.0 < float(dicB.far) * fltPull + float(dicB.chance) * 200.0)
			var bolFound: bool = false
			# Level ground first: a forecourt on a slope sinks into the grass.
			for fltUneven: float in [FLT_LEVEL, FLT_UNEVEN]:
				for dicSpot: Dictionary in arrSpots:
					bolFound = _add_special(intKind, strName, dicSpot, rngPlace.randi(), fltUneven)
					if bolFound:
						break
				if bolFound:
					dicCount[intKind] = intCount + 1
					break


## Every 10 m along both sides of the bigger roads where a town or village is: {"road", "side", "at", "room": from there
## to where the stretch ends either way (m), "far": from the middle of the place (m), "chance": 0 to 1}.
func _spots(vc2Middle: Vector2, rngPlace: RandomNumberGenerator) -> Array[Dictionary]:
	var arrSpots: Array[Dictionary] = []
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if is_lane(intRoad):
			continue
		for dicStretch: Dictionary in _objSides.arrStretches[intRoad]:
			if not dicStretch.kind in [RoadSides.Kind.TOWN, RoadSides.Kind.VILLAGE]:
				continue
			for fltSide: float in [-1.0, 1.0]:
				var vc2Reach: Vector2 = _reach(objRoad, dicStretch, fltSide)
				for intSpot: int in range(ceili(vc2Reach.x / 10.0), ceili(vc2Reach.y / 10.0)):
					var fltAt: float = float(intSpot) * 10.0
					var vc3At: Vector3 = objRoad.at(fltAt)
					var fltFar: float = Vector2(vc3At.x, vc3At.z).distance_to(vc2Middle)
					if fltFar < RoadSides.FLT_TOWN:
						arrSpots.append({"road": intRoad, "side": fltSide, "at": fltAt, "room": minf(fltAt - vc2Reach.x, vc2Reach.y - fltAt), "far": fltFar, "chance": rngPlace.randf()})
	return arrSpots


## Builds one of them here if there is room.
func _add_special(intKind: RealHouses.Kind, strName: String, dicSpot: Dictionary, intDice: int, fltUneven: float) -> bool:
	var objHouse: House = TownPlaces.building(intKind, strName, intDice)
	var objRoad: RoadLine = _arrRoads[int(dicSpot.road)]
	var fltAt: float = dicSpot.at
	if float(dicSpot.room) < objHouse.vc3Size.x * 0.5 + 3.0 or objRoad.on_bridge(fltAt, objHouse.vc3Size.x):
		return false
	var fltOut: float = TownPlaces.DIC_OUT.get(intKind, TownPlaces.FLT_OUT)
	var intOwner: int = -100000 - arrHouses.size() # Nobody else's: houses along the same road keep clear of it.
	if TownPlaces.DIC_FRONT.has(intKind): # First the roof over the pumps, or the car park.
		var intFront: RealHouses.Kind = TownPlaces.DIC_FRONT[intKind]
		var objRoof: House = TownPlaces.building(intFront, strName, intDice)
		if float(dicSpot.room) < objRoof.vc3Size.x * 0.5 + 3.0:
			return false
		var objStand: Place = _stand(objRoof, int(dicSpot.road), float(dicSpot.side), fltAt, TownPlaces.DIC_OUT[intFront], 0.0, intOwner, fltUneven)
		if objStand == null:
			return false
		objStand.vc3Size = Vector3.ZERO # One can ride under it, or on it.
		if _stand(objHouse, int(dicSpot.road), float(dicSpot.side), fltAt, fltOut, 0.0, intOwner, fltUneven) == null:
			_forget_last()
			return false
		if intFront == RealHouses.Kind.CARPARK:
			_park_cars(objRoof, dicSpot)
	elif _stand(objHouse, int(dicSpot.road), float(dicSpot.side), fltAt, fltOut, 0.0, intOwner, fltUneven) == null:
		return false
	if intKind != RealHouses.Kind.CHURCH:
		var fltWide: float = minf(objHouse.vc3Size.x * 0.5, 9.0)
		_objSides.open_up(int(dicSpot.road), float(dicSpot.side), fltAt - fltWide, fltAt + fltWide)
	return true


## Makes the cars solid that RoadCivicMesh draws in a car park.
func _park_cars(objPark: House, dicSpot: Dictionary) -> void:
	var vc2Size: Vector2 = Vector2(objPark.vc3Size.x, objPark.vc3Size.z)
	var arrBays: Array[Rect2] = RoadCivicMesh.bays(vc2Size)
	var intCars: PackedInt32Array = RoadCivicMesh.cars(vc2Size, objPark.intDice)
	for intBay: int in arrBays.size():
		if intCars[intBay] >= 0:
			var vc2At: Vector2 = arrBays[intBay].get_center()
			var fltOut: float = float(TownPlaces.DIC_OUT[RealHouses.Kind.CARPARK]) + vc2Size.y * 0.5 - vc2At.y
			_place(Sort.SOLID, int(dicSpot.road), float(dicSpot.at) - vc2At.x * float(dicSpot.side), float(dicSpot.side), fltOut - 2.1, Vector3(1.8, 1.5, 4.2))


## Takes away what _stand() built last.
func _forget_last() -> void:
	var intPlace: int = arrPlaces.size() - 1
	for arrLists: Array in _arrLists:
		for intList: int in arrLists.size():
			var intHere: PackedInt32Array = arrLists[intList]
			if not intHere.is_empty() and intHere[-1] == intPlace:
				intHere.remove_at(intHere.size() - 1)
				arrLists[intList] = intHere
	arrPlaces.pop_back()
	var objHouse: House = arrHouses.pop_back()
	_arrSpecials.erase(objHouse)
	var vc2iAt: Vector2i = _square(objHouse.trnAt.origin.x, objHouse.trnAt.origin.z)
	var fltHere: PackedFloat32Array = _dicTaken[vc2iAt]
	fltHere.resize(fltHere.size() - 4)
	_dicTaken[vc2iAt] = fltHere


## Real pubs, petrol stations and so on right by a road, and what stands right against the path: no garden wall goes past
## their fronts.
func _open_real() -> void:
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var intOpen: Array[int] = objReal.dicNames.keys()
	for intBox: int in objReal.count():
		if objReal.is_close(intBox) and not objReal.dicNames.has(intBox):
			intOpen.append(intBox)
	for intBox: int in intOpen:
		var vc2Size: Vector2 = objReal.size(intBox)
		if vc2Size == Vector2.ZERO or (objReal.kind(intBox) == RealHouses.Kind.CHURCH and not objReal.is_close(intBox)):
			continue
		var vc2Front: Vector2 = objReal.middle(intBox) + Vector2(0.0, vc2Size.y * 0.5).rotated(-objReal.turn(intBox))
		objSpot.intRoad = -1
		if _objSides.find(Vector3(vc2Front.x, 0.0, vc2Front.y), objSpot) and absf(objSpot.fltAcross) < FLT_FRONT:
			var fltHalf: float = vc2Size.x * 0.5 if objReal.is_close(intBox) else clampf(vc2Size.x * 0.5, 4.0, 12.0)
			_objSides.open_up(objSpot.intRoad, signf(objSpot.fltAcross), objSpot.fltAlong - fltHalf, objSpot.fltAlong + fltHalf)


## The bus stops of a real place, on the left of their buses. One whose road isn't here is left out, and so is one that
## would stand in the middle of a junction.
func _add_stops() -> void:
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for dicStop: Dictionary in _resIsland.real_stops():
		var vc2At: Vector2 = dicStop.at
		objSpot.intRoad = -1
		if not _objSides.find(Vector3(vc2At.x, 0.0, vc2At.y), objSpot) or absf(objSpot.fltAcross) > FLT_STOP_MOVED or objSpot.vc2Middle.distance_to(vc2At) > FLT_STOP_MOVED + 2.0:
			continue
		var intRoad: int = objSpot.intRoad
		var objRoad: RoadLine = _arrRoads[intRoad]
		var fltSame: float = Vector2(sin(float(dicStop.way)), cos(float(dicStop.way))).dot(objSpot.vc2Right.orthogonal())
		if absf(fltSame) < 0.6: # That is another road, across its own.
			continue
		var fltFirst: float = RoadNet.turn_of(_arrNodes[objRoad.intFrom]) + 6.0
		var fltLast: float = objRoad.length() - RoadNet.turn_of(_arrNodes[objRoad.intTo]) - 6.0
		var fltAlong: float = clampf(objSpot.fltAlong, fltFirst, fltLast)
		if fltLast < fltFirst or absf(fltAlong - objSpot.fltAlong) > FLT_STOP_MOVED or objRoad.on_bridge(fltAlong, RoadSides.FLT_PARAPET_MORE + 4.0):
			continue
		_put_stop(intRoad, fltAlong, 1 if fltSame > 0.0 else -1, bool(dicStop.shelter), str(dicStop.name))


## A stop for buses going up the road's numbers (1) or down (-1), with a shelter just before its sign or without.
func _put_stop(intRoad: int, fltAlong: float, intFacing: int, bolShelter: bool, strName: String) -> void:
	var fltSide: float = -float(intFacing)
	if bolShelter:
		var fltLamp: float = roundf(fltAlong / FLT_LAMPS) * FLT_LAMPS
		if absf(fltAlong - fltLamp) < FLT_LAMP_CLEAR:
			fltAlong = fltLamp + FLT_LAMP_CLEAR * (1.0 if fltAlong >= fltLamp else -1.0)
		_place(Sort.SHELTER, intRoad, fltAlong, fltSide, FLT_SHELTER_OUT, VC3_SHELTER).intFacing = intFacing
		if not _objSides.kind_at(intRoad, fltAlong) in [RoadSides.Kind.TOWN, RoadSides.Kind.ESTATE]: # There what stands behind the path is further back.
			_objSides.open_up(intRoad, fltSide, fltAlong - VC3_SHELTER.x * 0.5 - 0.2, fltAlong + VC3_SHELTER.x * 0.5 + 0.2)
		fltAlong += FLT_STOP_BEFORE * float(intFacing)
	var objStop: Place = _place(Sort.STOP, intRoad, fltAlong, fltSide, FLT_STOP_OUT, VC3_STOP)
	objStop.intFacing = intFacing
	objStop.strText = strName


## The bus stops of the island: a pair in every town and village, one on each side of the same road and as near to its
## middle as there is room. In towns they have shelters.
func _add_island_stops() -> void:
	for intNode: int in _arrNodes.size():
		var strName: String = str(_arrNodes[intNode].name)
		var bolVillage: bool = strName.contains("village")
		if _arrNodes[intNode].has("trunk") or (_arrNodes[intNode].has("end") and not RoadSides.is_place(_arrNodes[intNode])) or not (bolVillage or strName.contains("town") or strName.contains("port")):
			continue
		var intBest: int = -1
		var vc2Best: Vector2 = Vector2(INF, INF) # On the left (-1) and on the right (1), metres along.
		var fltBest: float = INF
		for vc3Way: Vector3 in _ways_out(intNode):
			var intRoad: int = roundi(vc3Way.x)
			var vc2Here: Vector2 = Vector2(_stop_spot(intRoad, vc3Way.y, vc3Way.z, -1.0, INF, not bolVillage), INF)
			if is_finite(vc2Here.x):
				vc2Here.y = _stop_spot(intRoad, vc3Way.y, vc3Way.z, 1.0, vc2Here.x, not bolVillage)
			if not is_finite(vc2Here.y):
				continue
			var fltFar: float = absf(vc2Here.x - vc3Way.y) + absf(vc2Here.y - vc3Way.y)
			if fltFar < fltBest:
				fltBest = fltFar
				vc2Best = vc2Here
				intBest = intRoad
		if intBest < 0:
			push_warning("[RoadPlaces] no room for bus stops in %s" % strName)
			continue
		_put_stop(intBest, vc2Best.x, 1, not bolVillage, strName)
		_put_stop(intBest, vc2Best.y, -1, not bolVillage, strName)


## The roads out of a town's middle: which one, how far along it the middle is, and the way out (1 up its numbers, or -1).
func _ways_out(intNode: int) -> PackedVector3Array:
	var vc3Ways: PackedVector3Array = PackedVector3Array()
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if not RoadSides.is_place(_arrNodes[intNode]):
			if objRoad.intFrom == intNode or objRoad.intTo == intNode:
				vc3Ways.append(Vector3(float(intRoad), 0.0, 1.0) if objRoad.intFrom == intNode else Vector3(float(intRoad), objRoad.length(), -1.0))
			continue
		var intNear: int = 0 # A village that a road goes through without a junction.
		for intPoint: int in objRoad.vc3Points.size():
			if objRoad.vc3Points[intPoint].distance_squared_to(_arrNodes[intNode].at) < objRoad.vc3Points[intNear].distance_squared_to(_arrNodes[intNode].at):
				intNear = intPoint
		if objRoad.vc3Points[intNear].distance_to(_arrNodes[intNode].at) < FLT_THROUGH:
			vc3Ways.append(Vector3(float(intRoad), float(intNear) * objRoad.fltStep, 1.0))
			vc3Ways.append(Vector3(float(intRoad), float(intNear) * objRoad.fltStep, -1.0))
	return vc3Ways


## The first spot for a bus stop on this side of a road, coming from a town's middle, or INF. fltOther is where the one
## across the road is: not right opposite it, nor far from it.
func _stop_spot(intRoad: int, fltMiddle: float, fltWay: float, fltSide: float, fltOther: float, bolShelter: bool) -> float:
	var objRoad: RoadLine = _arrRoads[intRoad]
	var fltHalf: float = (VC3_SHELTER.x * 0.5 + FLT_LAMP_CLEAR if bolShelter else 0.0) + FLT_STOP_BEFORE + VC3_STOP.x
	for intStep: int in ceili(FLT_STOPS_FAR / FLT_STOPS_STEP):
		var fltAlong: float = fltMiddle + fltWay * float(intStep) * FLT_STOPS_STEP
		if fltAlong < 0.0 or fltAlong > objRoad.length():
			break
		if is_finite(fltOther) and (absf(fltAlong - fltOther) < VC2_STOPS_APART.x or absf(fltAlong - fltOther) > VC2_STOPS_APART.y):
			continue
		if _is_stop_free(intRoad, fltSide, fltAlong, fltHalf):
			return fltAlong
	return INF


func _is_stop_free(intRoad: int, fltSide: float, fltAlong: float, fltHalf: float) -> bool:
	var objRoad: RoadLine = _arrRoads[intRoad]
	var bolIn: bool = false
	for dicStretch: Dictionary in _objSides.arrStretches[intRoad]:
		if dicStretch.kind in [RoadSides.Kind.TOWN, RoadSides.Kind.VILLAGE]:
			var vc2Reach: Vector2 = _reach(objRoad, dicStretch, fltSide)
			bolIn = bolIn or (fltAlong - fltHalf > vc2Reach.x and fltAlong + fltHalf < vc2Reach.y)
	if not bolIn or absf(objRoad.half(fltAlong) - RoadNet.FLT_HALF_WIDTH) > 0.05: # (Nor where the road widens for something.)
		return false
	var vc3At: Vector3 = objRoad.at(fltAlong)
	for vc2Start: Vector2 in vc2Starts:
		if vc2Start.distance_to(Vector2(vc3At.x, vc3At.z)) < FLT_STOPS_START:
			return false
	for objPlace: Place in arrPlaces:
		if objPlace.intRoad != intRoad or objPlace.fltSide != fltSide or (objPlace.intSort == Sort.HOUSE and objPlace.objHouse.intKind == RealHouses.Kind.HOUSE):
			continue
		if absf(objPlace.fltAlong - fltAlong) < fltHalf + objPlace.vc3Size.x * 0.5 + 1.0:
			return false
	return true


## Red telephone boxes in the towns and villages of a British place: one in every so many side streets, just round the
## corner, on the right as one turns in (the street's name is on the left). A street's own name decides, so that it is the
## same ones every time. If none is picked, one still gets one.
func _add_phone_boxes() -> void:
	var intOneIn: int = _resIsland.intPhoneBoxOneIn
	if intOneIn <= 0:
		return
	var arrFound: Array[Dictionary] = []
	var intMeet: PackedInt32Array = PackedInt32Array()
	intMeet.resize(_arrNodes.size())
	for objRoad: RoadLine in _arrRoads:
		intMeet[objRoad.intFrom] += 1
		intMeet[objRoad.intTo] += 1
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if objRoad.bolLane or objRoad.bolTrack:
			continue
		for bolStart: bool in [true, false]:
			var dicNode: Dictionary = _arrNodes[objRoad.intFrom if bolStart else objRoad.intTo]
			var bolSide: bool = intMeet[objRoad.intFrom if bolStart else objRoad.intTo] > 2 if _bolStreets else bolStart and dicNode.has("trunk")
			if not bolSide or dicNode.has("end") or dicNode.has("round"):
				continue
			var fltIn: float = RoadNet.turn_of(dicNode) + FLT_PHONE_IN + _phone_box_size().x * 0.5
			if fltIn * 2.0 > objRoad.length():
				continue
			var fltAlong: float = fltIn if bolStart else objRoad.length() - fltIn
			var fltSide: float = 1.0 if bolStart else -1.0
			var fltOut: float = _phone_box_out(intRoad, fltAlong, fltSide)
			if fltOut >= 0.0:
				var vc3At: Vector3 = objRoad.at(fltAlong)
				arrFound.append({"road": intRoad, "along": fltAlong, "side": fltSide, "out": fltOut, "at": Vector2(vc3At.x, vc3At.z), "dice": hash([objRoad.strName, "telephone"])})
	arrFound.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool:
		var vc2A: Vector2 = dicA.at
		var vc2B: Vector2 = dicB.at
		return int(dicA.dice) < int(dicB.dice) if int(dicA.dice) != int(dicB.dice) else vc2A < vc2B)
	var vc2Kept: PackedVector2Array = PackedVector2Array()
	for dicOne: Dictionary in arrFound:
		if int(dicOne.dice) % intOneIn == 0:
			_put_phone_box(dicOne, vc2Kept)
	if vc2Kept.is_empty() and not arrFound.is_empty():
		_put_phone_box(arrFound[0], vc2Kept)


## Flags on poles by the kerb, on both sides of a red road (CityLook.is_red()), clear of whatever else stands there.
func _add_flags() -> void:
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if not CityLook.is_red(objRoad.strName):
			continue
		var fltFirst: float = RoadNet.turn_of(_arrNodes[objRoad.intFrom]) + 3.0
		var fltLast: float = objRoad.length() - RoadNet.turn_of(_arrNodes[objRoad.intTo]) - 3.0
		for intFlag: int in range(ceili(fltFirst / CityLook.FLT_FLAGS - 0.5), ceili(fltLast / CityLook.FLT_FLAGS - 0.5)):
			var fltAlong: float = (float(intFlag) + 0.5) * CityLook.FLT_FLAGS
			for fltSide: float in [-1.0, 1.0]:
				var vc3Here: Vector3 = objRoad.at(fltAlong)
				var bolFree: bool = _objSides.is_paved(intRoad, fltSide, fltAlong) and not (objReal != null and objReal.by_landmark(vc3Here.x, vc3Here.z, CityLook.FLT_OPEN_FLAGS))
				for intPlace: int in places_in(intRoad, floori(fltAlong / FLT_LIST)):
					var objPlace: Place = arrPlaces[intPlace]
					if objPlace.fltSide == fltSide and absf(objPlace.fltAlong - fltAlong) < objPlace.vc3Size.x * 0.5 + 1.5:
						bolFree = false
				if bolFree:
					_place(Sort.FLAG, intRoad, fltAlong, fltSide, CityLook.FLT_LAMPS, VC3_FLAG)


## London has the bigger ones.
func _phone_box_size() -> Vector3:
	return VC3_LONDON_BOX if CityLook.bolBritish else VC3_PHONE_BOX


## Not if another one is near.
func _put_phone_box(dicOne: Dictionary, vc2Kept: PackedVector2Array) -> void:
	var vc2At: Vector2 = dicOne.at
	for vc2Other: Vector2 in vc2Kept:
		if vc2Other.distance_to(vc2At) < _resIsland.fltPhoneBoxApart:
			return
	vc2Kept.append(vc2At)
	# Its door looks across the street.
	_place(Sort.PHONE_BOX, int(dicOne.road), float(dicOne.along), float(dicOne.side), float(dicOne.out), _phone_box_size())


## How far off the tarmac a telephone box stands at the back of the path here (m), or less than 0 if there is no room.
func _phone_box_out(intRoad: int, fltAlong: float, fltSide: float) -> float:
	var fltHalf: float = _phone_box_size().x * 0.5
	if not RoadSides.is_built_up(_objSides.kind_at(intRoad, fltAlong)) or _arrRoads[intRoad].on_bridge(fltAlong, RoadSides.FLT_PARAPET_MORE) or _arrRoads[intRoad].on_rails(fltSide, fltAlong, fltHalf):
		return -1.0
	var fltWide: float = 0.0
	for intRun: int in _objSides.runs_in(intRoad, floori(fltAlong / FLT_LIST)):
		var objRun: RoadSides.Run = _objSides.arrRuns[intRun]
		if objRun.fltSide != fltSide or fltAlong - fltHalf < objRun.fltFrom or fltAlong + fltHalf > objRun.fltTo:
			continue
		if objRun.intPart == RoadSides.Part.PATH:
			fltWide = maxf(fltWide, objRun.fltOut + objRun.fltWide)
		elif objRun.intPart == RoadSides.Part.LAMPS and absf(fltAlong - roundf(fltAlong / FLT_LAMPS) * FLT_LAMPS) < fltHalf + 0.4:
			return -1.0
	var fltOut: float = fltWide - FLT_PHONE_BACK - _phone_box_size().z
	if fltOut < FLT_PHONE_FRONT:
		return -1.0
	for intPlace: int in places_in(intRoad, floori(fltAlong / FLT_LIST)):
		var objPlace: Place = arrPlaces[intPlace]
		if objPlace.fltSide == fltSide and objPlace.vc3Size != Vector3.ZERO and absf(objPlace.fltAlong - fltAlong) < fltHalf + objPlace.vc3Size.x * 0.5 + 0.5:
			return -1.0
	return fltOut


## The level crossings: lights and a raised barrier on the left of whoever comes, either way, and something to ride on
## between the tarmac and where the pavement goes on. Small lanes have no lights.
func add_crossings(objRails: RailNet) -> void:
	for objCrossing: RailNet.Crossing in objRails.arrCrossings:
		var objRoad: RoadLine = _arrRoads[objCrossing.intRoad]
		for fltSide: float in [-1.0, 1.0]:
			var vc2Free: Vector2 = Vector2(objCrossing.fltFrom, objCrossing.fltTo)
			for vc2Part: Vector2 in objRoad.vc2Rails[1 if fltSide > 0.0 else 0]:
				if vc2Part.x < objCrossing.fltTo + RailNet.FLT_BESIDE * 2.0 and vc2Part.y > objCrossing.fltFrom - RailNet.FLT_BESIDE * 2.0:
					vc2Free = Vector2(minf(vc2Free.x, vc2Part.x), maxf(vc2Free.y, vc2Part.y))
			if not objRoad.bolLane:
				var objBoards: Place = _place(Sort.BOARDS, objCrossing.intRoad, (vc2Free.x + vc2Free.y) * 0.5, fltSide, 0.0, Vector3.ZERO)
				objBoards.vc2Span = Vector2(maxf(vc2Free.x, 0.0), minf(vc2Free.y, objRoad.length()))
			if objCrossing.bolNarrow or objRoad.bolLane:
				continue
			var intFacing: int = -int(fltSide)
			var fltAlong: float = vc2Free.x - FLT_CROSSING_BEFORE if intFacing > 0 else vc2Free.y + FLT_CROSSING_BEFORE
			# Not on the tarmac of a junction right beside it.
			if fltAlong < RoadNet.turn_of(_arrNodes[objRoad.intFrom]) + 1.0 or fltAlong > objRoad.length() - RoadNet.turn_of(_arrNodes[objRoad.intTo]) - 1.0:
				continue
			_place(Sort.CROSSING, objCrossing.intRoad, fltAlong, fltSide, FLT_CROSSING_OUT, VC3_CROSSING).intFacing = intFacing


## The first and last metre of a stretch where something may be built on one side.
func _reach(objRoad: RoadLine, dicStretch: Dictionary, fltSide: float) -> Vector2:
	var vc2Reach: Vector2 = RoadSides.reach(objRoad, _arrNodes, dicStretch, fltSide, FLT_JUNCTION - FLT_TURNING)
	if float(dicStretch.from) < FLT_JUNCTION and vc2Reach.x > 0.0 and vc2Reach.x != float(dicStretch.from):
		vc2Reach.x += FLT_TURNING
	if float(dicStretch.to) > objRoad.length() - FLT_JUNCTION and vc2Reach.y < objRoad.length() and vc2Reach.y != float(dicStretch.to):
		vc2Reach.y -= FLT_TURNING
	return Vector2(maxf(vc2Reach.x, 0.0), minf(vc2Reach.y, objRoad.length()))


## Does this road end by itself, so that no race ever takes it?
func is_lane(intRoad: int) -> bool:
	return _arrNodes[_arrRoads[intRoad].intTo].has("end")


## Newer houses in small groups, in twos and threes, with a car beside some of them.
func _add_estate(intRoad: int, fltSide: float, fltFrom: float, fltTo: float, rngSide: RandomNumberGenerator) -> void:
	var bolFront: bool = _objSides.estate_side(_arrRoads[intRoad]) != 0.0 # Behind the fence at the main road.
	var fltAt: float = fltFrom + rngSide.randf_range(1.0, 4.0)
	while fltAt < fltTo:
		var colWall: Color = ARR_NEW_WALLS[rngSide.randi() % ARR_NEW_WALLS.size()]
		var fltWide: float = rngSide.randf_range(6.2, 7.4)
		var fltOut: float = rngSide.randf_range(9.0, 11.0) if bolFront else rngSide.randf_range(6.4, 7.6)
		for intHouse: int in rngSide.randi_range(2, 3):
			if fltAt + fltWide > fltTo:
				return
			var objHouse: House = House.new()
			objHouse.vc3Size = Vector3(fltWide, 5.1, 8.4)
			objHouse.fltRoof = 2.7
			objHouse.colWall = colWall if rngSide.randf() < 0.6 else ARR_NEW_WALLS[rngSide.randi() % ARR_NEW_WALLS.size()]
			objHouse.colRoof = COL_SLATE
			objHouse.bolPorch = true
			objHouse.intDice = rngSide.randi() & 0xffff
			_stand(objHouse, intRoad, fltSide, fltAt + fltWide * 0.5, fltOut + float(intHouse & 1) * 0.8, 0.0)
			fltAt += fltWide
		if not bolFront and fltAt + 4.0 < fltTo:
			var objCar: Place = _place(Sort.CAR, intRoad, fltAt + 2.0, fltSide, 3.0, Vector3(1.8, 1.5, 4.3))
			objCar.intPoints = rngSide.randi() % ARR_CARS.size()
		fltAt += rngSide.randf_range(4.2, 6.5)


## A house closes the view at the end of every lane.
func _add_ends() -> void:
	for intRoad: int in _arrRoads.size():
		if not is_lane(intRoad):
			continue
		var objRoad: RoadLine = _arrRoads[intRoad]
		var rngEnd: RandomNumberGenerator = RandomNumberGenerator.new()
		rngEnd.seed = hash([_resIsland.seed, objRoad.strName, "end"])
		var objHouse: House = _cottage(rngEnd)
		if not RoadSides.is_built_up(_objSides.kind_at(intRoad, objRoad.length())):
			objHouse.colWall = COL_WHITE
			objHouse.colRoof = COL_SLATE
		var vc3Way: Vector3 = way(objRoad, objRoad.length() - 2.0)
		var vc3At: Vector3 = objRoad.at(objRoad.length()) + vc3Way * (6.0 + objHouse.vc3Size.z * 0.5) + Vector3(0.0, 0.12, 0.0)
		var trnAt: Transform3D = Transform3D(Basis(Vector3.UP.cross(-vc3Way), Vector3.UP, -vc3Way), vc3At)
		if _fits(objHouse, trnAt, RoadNet.FLT_HALF_WIDTH + 1.5, -1 - arrHouses.size(), FLT_UNEVEN):
			_keep(objHouse, trnAt, -1 - arrHouses.size())


## Rows of narrow houses with bay windows, right behind the garden walls.
func _add_terraces(intRoad: int, fltSide: float, fltFrom: float, fltTo: float, rngSide: RandomNumberGenerator) -> void:
	var fltAt: float = fltFrom + rngSide.randf_range(0.0, 6.0)
	while fltAt < fltTo:
		var intRow: int = rngSide.randi_range(3, 8)
		var bolBay: bool = rngSide.randf() < 0.7
		var fltWide: float = rngSide.randf_range(5.0, 6.2) if intRow > 3 else rngSide.randf_range(7.5, 9.5)
		var fltOut: float = rngSide.randf_range(4.6, 5.4)
		var fltHigh: float = rngSide.randf_range(5.3, 5.9)
		var intStoreys: int = 2
		if rngSide.randf() < 0.22:
			intStoreys = 3
			fltHigh = rngSide.randf_range(8.0, 8.6)
		var colRoof: Color = ARR_ROOFS[rngSide.randi() % ARR_ROOFS.size()]
		var colRow: Color = ARR_WALLS[rngSide.randi() % ARR_WALLS.size()]
		var bolMixed: bool = rngSide.randf() < 0.55
		for intHouse: int in intRow:
			var objHouse: House = House.new()
			objHouse.vc3Size = Vector3(fltWide, fltHigh, 8.0)
			objHouse.fltRoof = 2.5
			objHouse.intStoreys = intStoreys
			objHouse.intWindows = 2 if fltWide < 7.0 else 3
			objHouse.colRoof = colRoof
			objHouse.colWall = ARR_WALLS[rngSide.randi() % ARR_WALLS.size()] if bolMixed else colRow
			objHouse.bolBay = bolBay
			objHouse.intDice = rngSide.randi() & 0xffff
			if fltAt + fltWide > fltTo:
				return
			_stand(objHouse, intRoad, fltSide, fltAt + fltWide * 0.5, fltOut, 0.0)
			fltAt += fltWide
		fltAt += rngSide.randf_range(2.5, 9.0)


## Cottages of every size, each its own way back from the road.
func _add_cottages(intRoad: int, fltSide: float, fltFrom: float, fltTo: float, rngSide: RandomNumberGenerator) -> void:
	var fltAt: float = fltFrom + rngSide.randf_range(0.0, 12.0)
	while true:
		var objHouse: House = _cottage(rngSide)
		if fltAt + objHouse.vc3Size.x > fltTo:
			return
		_stand(objHouse, intRoad, fltSide, fltAt + objHouse.vc3Size.x * 0.5, rngSide.randf_range(3.4, 6.5), rngSide.randf_range(-4.0, 4.0))
		fltAt += objHouse.vc3Size.x + (rngSide.randf_range(1.0, 7.0) if rngSide.randf() < 0.75 else rngSide.randf_range(12.0, 26.0))


func _cottage(rngSide: RandomNumberGenerator) -> House:
	var objHouse: House = House.new()
	var bolLow: bool = rngSide.randf() < 0.35
	objHouse.vc3Size = Vector3(rngSide.randf_range(7.5, 12.0), rngSide.randf_range(2.9, 3.3) if bolLow else rngSide.randf_range(4.9, 5.5), rngSide.randf_range(6.0, 7.5))
	objHouse.fltRoof = rngSide.randf_range(2.3, 3.0)
	objHouse.intStoreys = 1 if bolLow else 2
	objHouse.intWindows = 3 if objHouse.vc3Size.x < 10.0 else 4
	objHouse.colWall = COL_STONE if rngSide.randf() < 0.3 else ARR_WALLS[rngSide.randi() % 6]
	objHouse.colRoof = ARR_ROOFS[rngSide.randi() % ARR_ROOFS.size()]
	objHouse.bolPorch = rngSide.randf() < 0.6
	objHouse.intDice = rngSide.randi() & 0xffff
	return objHouse


## A white farmhouse with a barn beside it, about every fltEvery metres on each side.
func _add_farms(intRoad: int, fltSide: float, fltFrom: float, fltTo: float, fltEvery: float, rngSide: RandomNumberGenerator) -> void:
	var fltAt: float = fltFrom + fltEvery * rngSide.randf_range(0.1, 0.8)
	while fltAt < fltTo - 45.0:
		var objHouse: House = _cottage(rngSide)
		objHouse.vc3Size = Vector3(rngSide.randf_range(10.0, 13.0), 5.3, 6.4)
		objHouse.intStoreys = 2
		objHouse.intWindows = 4
		objHouse.colWall = COL_WHITE
		objHouse.colRoof = COL_SLATE
		objHouse.bolPorch = true
		var fltOut: float = rngSide.randf_range(6.0, 7.0)
		# Tried a little further along until there is level ground for it.
		for intTry: int in 6:
			if fltAt > fltTo - 45.0 or _stand(objHouse, intRoad, fltSide, fltAt, fltOut, 0.0) != null:
				break
			fltAt += 35.0
		if objHouse.trnAt != Transform3D.IDENTITY and rngSide.randf() < 0.75:
			var objBarn: House = House.new()
			objBarn.vc3Size = Vector3(rngSide.randf_range(11.0, 16.0), rngSide.randf_range(3.6, 4.4), 7.0)
			objBarn.fltRoof = 2.4
			objBarn.intStoreys = 0
			objBarn.colWall = COL_STONE
			objBarn.colRoof = Color(0.42, 0.2, 0.15) if rngSide.randf() < 0.5 else COL_SLATE
			objBarn.intDice = rngSide.randi() & 0xffff
			_stand(objBarn, intRoad, fltSide, fltAt + objHouse.vc3Size.x * 0.5 + 6.0 + objBarn.vc3Size.x * 0.5, fltOut + 0.4, 0.0)
		fltAt += fltEvery * rngSide.randf_range(0.6, 1.4)


## Hardly anything: a low white hut or a cairn once in a long while.
func _add_moor(intRoad: int, fltSide: float, fltFrom: float, fltTo: float, rngSide: RandomNumberGenerator) -> void:
	var fltAt: float = fltFrom + rngSide.randf_range(250.0, 1100.0)
	while fltAt < fltTo - 30.0:
		var bolHut: bool = false
		if rngSide.randf() < 0.65:
			var objHut: House = House.new()
			objHut.vc3Size = Vector3(5.0, 2.4, 3.6)
			objHut.fltRoof = 1.3
			objHut.intStoreys = 1
			objHut.colWall = COL_WHITE
			objHut.colRoof = COL_SLATE
			objHut.intDice = rngSide.randi() & 0xffff
			for intTry: int in 10: # Until there is level ground for it.
				bolHut = fltAt < fltTo - 30.0 and _stand(objHut, intRoad, fltSide, fltAt, 4.6, 0.0) != null
				if bolHut:
					break
				fltAt += 30.0
		if not bolHut and fltAt < fltTo - 30.0:
			_place(Sort.CAIRN, intRoad, fltAt, fltSide, 4.6, Vector3(2.0, 2.2, 2.0))
		fltAt += rngSide.randf_range(1100.0, 2200.0)


func _place(intSort: Sort, intRoad: int, fltAlong: float, fltSide: float, fltOut: float, vc3Size: Vector3) -> Place:
	var objPlace: Place = Place.new()
	objPlace.intSort = intSort
	objPlace.intRoad = intRoad
	objPlace.fltAlong = fltAlong
	objPlace.fltSide = fltSide
	objPlace.fltOut = fltOut
	objPlace.vc3Size = vc3Size
	if _arrRoads[intRoad].on_bridge(fltAlong, 0.0 if intSort in [Sort.CROSSING, Sort.BOARDS] else RoadSides.FLT_PARAPET_MORE): # There is no ground for it: it isn't put up.
		return objPlace
	if not intSort in [Sort.CROSSING, Sort.BOARDS, Sort.BUNTING] and _arrRoads[intRoad].on_rails(fltSide, fltAlong, vc3Size.x * 0.5): # Nor on a railway.
		return objPlace
	var arrLists: Array = _arrLists[intRoad]
	for intList: int in range(maxi(floori((fltAlong - vc3Size.x * 0.5) / FLT_LIST), 0), mini(floori((fltAlong + vc3Size.x * 0.5) / FLT_LIST), arrLists.size() - 1) + 1):
		var intHere: PackedInt32Array = arrLists[intList]
		intHere.append(arrPlaces.size())
		arrLists[intList] = intHere
	arrPlaces.append(objPlace)
	return objPlace


## Which way a road goes here (level), and to its right.
static func way(objRoad: RoadLine, fltAlong: float) -> Vector3:
	var vc3Way: Vector3 = objRoad.at(fltAlong + 2.0) - objRoad.at(fltAlong - 2.0)
	return Vector3(vc3Way.x, 0.0, vc3Way.z).normalized()


## Builds a house beside a road if the land allows it, or gives back null. fltTurnDeg turns it a little.
func _stand(objHouse: House, intRoad: int, fltSide: float, fltAlong: float, fltOut: float, fltTurnDeg: float, intOwner: int = -1, fltUneven: float = FLT_UNEVEN) -> Place:
	if intOwner == -1: # Everybody along one side of a road: they keep clear of each other by themselves.
		intOwner = intRoad * 2 + (1 if fltSide > 0.0 else 0)
	var objRoad: RoadLine = _arrRoads[intRoad]
	var vc3Way: Vector3 = way(objRoad, fltAlong)
	var vc3Out: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * fltSide
	var vc3Road: Vector3 = objRoad.at(fltAlong)
	var vc3At: Vector3 = vc3Road + vc3Out * (objRoad.edge(fltSide, fltAlong) + fltOut + objHouse.vc3Size.z * 0.5)
	vc3At.y = vc3Road.y + 0.12
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP.cross(-vc3Out), Vector3.UP, -vc3Out) * Basis(Vector3.UP, deg_to_rad(fltTurnDeg)), vc3At)
	# On the inside of a bend, or by a junction, its corners may come too near a road.
	if not _fits(objHouse, trnAt, RoadNet.FLT_HALF_WIDTH + fltOut - 0.9, intOwner, fltUneven):
		return null
	_keep(objHouse, trnAt, intOwner)
	var objPlace: Place = _place(Sort.HOUSE, intRoad, fltAlong, fltSide, fltOut, Vector3(objHouse.vc3Size.x, objHouse.vc3Size.y + objHouse.fltRoof, objHouse.vc3Size.z))
	objPlace.objHouse = objHouse
	return objPlace


## Is there room: dry, fairly level, out of the woods, clear of all roads and of other people's houses?
func _fits(objHouse: House, trnAt: Transform3D, fltFromRoads: float, intOwner: int, fltUneven: float) -> bool:
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	if _resIsland.moisture(trnAt.origin.x, trnAt.origin.z) > 0.42 or _resIsland.inland(trnAt.origin.x, trnAt.origin.z) < 40.0:
		return false
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(0.0, 1.0)]:
		var vc3At: Vector3 = trnAt * Vector3(vc3Half.x * vc2Corner.x, 0.0, vc3Half.z * vc2Corner.y)
		if _objGround.distance(vc3At.x, vc3At.z) < fltFromRoads:
			return false
		var fltGround: float = ground(vc3At.x, vc3At.z)
		if absf(fltGround - trnAt.origin.y) > fltUneven or fltGround < _resIsland.sea_level + 2.0:
			return false
	# Rough circles do for houses, but not for the wide ones of TownPlaces: clear of those by a metre and a half all round.
	var vc2Outline: PackedVector2Array = PackedVector2Array()
	for objSpecial: House in _arrSpecials:
		if Vector2(objSpecial.trnAt.origin.x - trnAt.origin.x, objSpecial.trnAt.origin.z - trnAt.origin.z).length() > (objSpecial.vc3Size.length() + objHouse.vc3Size.length()) * 0.5 + 2.0:
			continue
		if TownPlaces.DIC_FRONT.get(objHouse.intKind, -1) == objSpecial.intKind and objSpecial.strName == objHouse.strName:
			continue # Its own.
		if vc2Outline.is_empty():
			vc2Outline = _outline(objHouse.vc3Size, trnAt, 0.0)
		if not Geometry2D.intersect_polygons(vc2Outline, _outline(objSpecial.vc3Size, objSpecial.trnAt, maxf(objSpecial.fltPaved, 1.5))).is_empty():
			return false
	var fltReach: float = minf(vc3Half.x, vc3Half.z) + 1.0
	var vc2iAt: Vector2i = _square(trnAt.origin.x, trnAt.origin.z)
	for intSquare: int in 9:
		@warning_ignore("integer_division") # A row of three: rounding down is meant.
		var fltHere: PackedFloat32Array = _dicTaken.get(vc2iAt + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1), PackedFloat32Array())
		for intItem: int in range(0, fltHere.size(), 4):
			if int(fltHere[intItem + 3]) != intOwner and Vector2(fltHere[intItem] - trnAt.origin.x, fltHere[intItem + 1] - trnAt.origin.z).length() < fltHere[intItem + 2] + fltReach:
				return false
	return true


## The corners of a house seen from above, with this much more all round (m).
static func _outline(vc3Size: Vector3, trnAt: Transform3D, fltMore: float) -> PackedVector2Array:
	var vc2Points: PackedVector2Array = PackedVector2Array()
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var vc3At: Vector3 = trnAt * Vector3((vc3Size.x * 0.5 + fltMore) * vc2Corner.x, 0.0, (vc3Size.z * 0.5 + fltMore) * vc2Corner.y)
		vc2Points.append(Vector2(vc3At.x, vc3At.z))
	return vc2Points


func _keep(objHouse: House, trnAt: Transform3D, intOwner: int) -> void:
	objHouse.trnAt = trnAt
	arrHouses.append(objHouse)
	if objHouse.intKind != RealHouses.Kind.HOUSE:
		_arrSpecials.append(objHouse)
	var vc2iAt: Vector2i = _square(trnAt.origin.x, trnAt.origin.z)
	var fltHere: PackedFloat32Array = _dicTaken.get(vc2iAt, PackedFloat32Array())
	fltHere.append_array([trnAt.origin.x, trnAt.origin.z, maxf(objHouse.vc3Size.x, objHouse.vc3Size.z) * 0.5, float(intOwner)])
	_dicTaken[vc2iAt] = fltHere


## Is there a house within this many metres, give or take its corners? Safe on any thread.
func near_house(fltX: float, fltZ: float, fltMetres: float) -> bool:
	if objReal != null:
		return objReal.is_near(fltX, fltZ, fltMetres) or objReal.by_landmark(fltX, fltZ, fltMetres)
	var vc2iAt: Vector2i = _square(fltX, fltZ)
	for intSquare: int in 9:
		@warning_ignore("integer_division") # A row of three: rounding down is meant.
		var fltHere: PackedFloat32Array = _dicTaken.get(vc2iAt + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1), PackedFloat32Array())
		for intItem: int in range(0, fltHere.size(), 4):
			if Vector2(fltHere[intItem] - fltX, fltHere[intItem + 1] - fltZ).length() < fltHere[intItem + 2] + fltMetres:
				return true
	return false


static func _square(fltX: float, fltZ: float) -> Vector2i:
	return Vector2i(floori(fltX / FLT_SQUARE), floori(fltZ / FLT_SQUARE))


## The land with the roads cut in, before the island itself can answer that.
func ground(fltX: float, fltZ: float) -> float:
	return _objGround.shape(fltX, fltZ, _resIsland.natural_height(fltX, fltZ))


# ---------------------------------------------------------------- the streets behind

## More rows of houses behind those at the road, so that a town looks like one from the mountain.
func _add_streets(intRoad: int, dicStretch: Dictionary) -> void:
	if not RoadSides.is_built_up(dicStretch.kind) or dicStretch.kind == RoadSides.Kind.ESTATE:
		return
	var bolTown: bool = dicStretch.kind == RoadSides.Kind.TOWN
	var objRoad: RoadLine = _arrRoads[intRoad]
	var rngStreet: RandomNumberGenerator = RandomNumberGenerator.new()
	rngStreet.seed = hash([_resIsland.seed, objRoad.intWhole, roundi(objRoad.fltBefore + float(dicStretch.from)), "streets"])
	for fltSide: float in [-1.0, 1.0]:
		for intRow: int in (7 if bolTown and not is_lane(intRoad) else 2):
			var fltOut: float = 26.0 + float(intRow) * 21.0 + (float(intRow >> 1) * 8.0)
			var fltAt: float = float(dicStretch.from) + (20.0 if objRoad.fltBefore == 0.0 or float(dicStretch.from) > 0.0 else 0.0)
			while fltAt < float(dicStretch.to) - 10.0:
				var objHouse: House = _cottage(rngStreet)
				if bolTown and rngStreet.randf() < 0.6:
					objHouse.vc3Size = Vector3(rngStreet.randf_range(12.0, 24.0), 5.4, 7.5)
					objHouse.intStoreys = 2
					objHouse.intWindows = roundi(objHouse.vc3Size.x / 2.6)
				fltAt += objHouse.vc3Size.x * 0.5
				if rngStreet.randf() < 0.93 - 0.08 * float(intRow):
					var vc3Way: Vector3 = way(objRoad, fltAt)
					var vc3Out: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * fltSide
					var vc3At: Vector3 = objRoad.at(fltAt) + vc3Out * (objRoad.edge(fltSide, fltAt) + fltOut)
					# Two rows look at each other over a street.
					var vc3Front: Vector3 = -vc3Out if (intRow & 1) == 0 else vc3Out
					vc3At.y = ground(vc3At.x, vc3At.z) + 0.3
					var trnAt: Transform3D = Transform3D(Basis(Vector3.UP.cross(vc3Front), Vector3.UP, vc3Front), vc3At)
					if _fits(objHouse, trnAt, 15.0, -1 - arrHouses.size(), FLT_UNEVEN):
						_keep(objHouse, trnAt, -1 - arrHouses.size())
				fltAt += objHouse.vc3Size.x * 0.5 + rngStreet.randf_range(2.0, 9.0)


# ---------------------------------------------------------------- signs

## Where the houses begin: the place's name and a speed limit for those coming in, and the end of the
## limit for those going out. Everybody rides on the left, so that is where their signs stand.
func _add_limits(intRoad: int, fltAt: float, intBefore: RoadSides.Kind, intAfter: RoadSides.Kind, arrNodes: Array[Dictionary]) -> void:
	if _arrRoads[intRoad].bolLane or RoadSides.is_built_up(intBefore) == RoadSides.is_built_up(intAfter) or fltAt < _no_signs(intRoad, true) or fltAt > _arrRoads[intRoad].length() - _no_signs(intRoad, false):
		return
	var intIn: int = 1 if RoadSides.is_built_up(intAfter) else -1
	_sign(Sort.LIMIT, intRoad, fltAt, intIn).strText = "30"
	_sign(Sort.LIMIT_END, intRoad, fltAt, -intIn)
	if _bolStreets: # (Their junctions have the names of streets, not of places.)
		return
	var vc3At: Vector3 = _arrRoads[intRoad].at(fltAt)
	var strName: String = ""
	var fltNear: float = INF
	for dicNode: Dictionary in arrNodes:
		if not RoadSides.is_place(dicNode):
			continue
		if vc3At.distance_to(dicNode.at as Vector3) < fltNear:
			fltNear = vc3At.distance_to(dicNode.at as Vector3)
			strName = str(dicNode.name)
	_sign(Sort.NAME, intRoad, fltAt - 14.0 * float(intIn), intIn).strText = strName


## No sign stands nearer than this to one end of a road (m).
func _no_signs(intRoad: int, bolStart: bool) -> float:
	var objRoad: RoadLine = _arrRoads[intRoad]
	var dicNode: Dictionary = _arrNodes[objRoad.intFrom if bolStart else objRoad.intTo]
	return RoadNet.turn_of(dicNode) + 20.0 if dicNode.has("trunk") else maxf(FLT_JUNCTION, RoadNet.turn_of(dicNode)) + 20.0


## Speed limits, and the big blue boards before traffic lights that say what lies which way. Their text is the numbers of
## the writing: to the left, ahead and to the right, or -1.
func _add_city_signs() -> void:
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if objRoad.bolLane or is_lane(intRoad):
			continue
		var fltAt: float = 90.0
		while fltAt < objRoad.length() - 90.0:
			for intFacing: int in [1, -1]:
				_sign(Sort.LIMIT, intRoad, fltAt + 20.0 * float(intFacing), intFacing).strText = CityLook.STR_LIMIT
			fltAt += CityLook.FLT_LIMITS
		for bolStart: bool in [true, false]:
			var dicNode: Dictionary = _arrNodes[objRoad.intFrom if bolStart else objRoad.intTo]
			var fltBack: float = RoadNet.turn_of(dicNode) + 28.0
			if not dicNode.has("lights") or fltBack * 2.0 > objRoad.length():
				continue
			var fltAlong: float = fltBack if bolStart else objRoad.length() - fltBack
			var vc3Way: Vector3 = way(objRoad, fltAlong) * (-1.0 if bolStart else 1.0)
			var strText: String = _whither(intRoad, objRoad.intFrom if bolStart else objRoad.intTo, Vector2(vc3Way.x, vc3Way.z))
			if not strText.is_empty():
				_sign(Sort.DIRECTION, intRoad, fltAlong, -1 if bolStart else 1).strText = strText


## Which district lies to the left, ahead and to the right of a junction one rides up to this way, by the roads there.
func _whither(intRoad: int, intNode: int, vc2Way: Vector2) -> String:
	var vc3Node: Vector3 = _arrNodes[intNode].at
	var intOut: PackedInt32Array = PackedInt32Array([-1, -1, -1])
	var dicUsed: Dictionary = {}
	for intOther: int in _arrRoads.size():
		var objOther: RoadLine = _arrRoads[intOther]
		if intOther == intRoad or objOther.bolLane or (objOther.intFrom != intNode and objOther.intTo != intNode):
			continue
		var fltFar: float = minf(60.0, objOther.length())
		var vc3There: Vector3 = objOther.at(fltFar if objOther.intFrom == intNode else objOther.length() - fltFar)
		var vc2Out: Vector2 = Vector2(vc3There.x - vc3Node.x, vc3There.z - vc3Node.z).normalized()
		var fltTurn: float = vc2Way.angle_to(vc2Out)
		var intSide: int = 1 if absf(fltTurn) < 0.7 else (0 if fltTurn < 0.0 else 2)
		var fltBest: float = 0.35
		for intCell: int in dicDistricts:
			var fltFits: float = (dicDistricts[intCell] - Vector2(vc3Node.x, vc3Node.z)).normalized().dot(vc2Out)
			if fltFits > fltBest and not dicUsed.has(intCell) and dicDistricts[intCell].distance_to(Vector2(vc3Node.x, vc3Node.z)) > 250.0:
				fltBest = fltFits
				intOut[intSide] = intCell
		dicUsed[intOut[intSide]] = true
	return "" if intOut[0] + intOut[1] + intOut[2] < -1 else "%d %d %d" % [intOut[0], intOut[1], intOut[2]]


## A low street name at the corner of every side road where people live.
func _name_streets() -> void:
	var rngStreet: RandomNumberGenerator = RandomNumberGenerator.new()
	rngStreet.seed = hash([_resIsland.seed, "street names"])
	var dicUsed: Dictionary = {}
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if not _arrNodes[objRoad.intFrom].has("trunk") or not is_lane(intRoad) or not RoadSides.is_built_up(_objSides.kind_at(intRoad, 0.0)):
			continue
		var strName: String = objRoad.strName if not objRoad.intLooks.is_empty() else "" # Real streets have a name.
		for intTry: int in 60 if strName.is_empty() else 0:
			strName = "%s %s" % [ARR_FIRST[rngStreet.randi() % ARR_FIRST.size()], ARR_STREETS[rngStreet.randi() % ARR_STREETS.size()]]
			if not dicUsed.has(strName):
				break
		dicUsed[strName] = true
		# On the left as one turns in, facing the main road.
		var fltAt: float = RoadNet.turn_of(_arrNodes[objRoad.intFrom]) + 1.0
		_place(Sort.STREET, intRoad, fltAt, -1.0, 2.3, Vector3(0.2, 1.0, 1.4)).strText = strName


## The same where every street is there: at each corner where a street begins or ends, unless it only goes on.
func _name_all_streets() -> void:
	var arrAt: Array[PackedInt32Array] = []
	arrAt.resize(_arrNodes.size())
	for intRoad: int in _arrRoads.size():
		arrAt[_arrRoads[intRoad].intFrom].append(intRoad)
		arrAt[_arrRoads[intRoad].intTo].append(intRoad)
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		if objRoad.bolLane or objRoad.strName == "Road" or not RoadSides.is_built_up(_objSides.kind_at(intRoad, 0.0)):
			continue
		for bolStart: bool in [true, false]:
			var intNode: int = objRoad.intFrom if bolStart else objRoad.intTo
			if _arrNodes[intNode].has("end") or arrAt[intNode].size() < 3:
				continue
			var bolGoesOn: bool = false
			for intOther: int in arrAt[intNode]:
				bolGoesOn = bolGoesOn or (intOther != intRoad and _arrRoads[intOther].strName == objRoad.strName)
			var fltAt: float = RoadNet.turn_of(_arrNodes[intNode]) + 1.0
			if not bolGoesOn and fltAt * 2.0 < objRoad.length(): # On the left as one turns in.
				var objName: Place = _place(Sort.STREET, intRoad, fltAt if bolStart else objRoad.length() - fltAt, -1.0 if bolStart else 1.0, 2.3, Vector3(0.2, 1.0, 1.4))
				objName.strText = objRoad.strName
				objName.intFacing = 1 if bolStart else -1


## A sign on the left of those who read it, behind whatever stands along the road there.
func _sign(intSort: Sort, intRoad: int, fltAlong: float, intFacing: int) -> Place:
	var fltSide: float = -float(intFacing)
	var objSign: Place = _place(intSort, intRoad, fltAlong, fltSide, _behind(intRoad, fltAlong, fltSide), Vector3(0.25, 2.6, 0.4))
	objSign.intFacing = intFacing
	return objSign


## Yellow boards on every dual carriageway that leads to a large roundabout. RoadNet calls this once the junctions are
## there.
func warn_of_roundabouts(objNet: RoadNet) -> void:
	for objJunction: RoadJunction in objNet.arrJunctions:
		if objJunction.intRound != RoadJunction.Round.LARGE:
			continue
		for intEnd: int in objJunction.arrEnds.size():
			if objJunction.fltReserves[intEnd] <= 0.0:
				continue
			var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
			var fltNear: float = objJunction.fltTurn + FLT_ROUNDABOUT_LEAST * 0.5
			var intRoad: int = int(dicEnd.road)
			var bolTown: bool = RoadSides.is_built_up(_objSides.kind_at(intRoad, fltNear if bool(dicEnd.start) else _arrRoads[intRoad].length() - fltNear))
			var vc2Away: Vector2 = VC2_ROUNDABOUT_BUILT_UP if bolTown else VC2_ROUNDABOUT
			var arrBack: Array[Vector3] = _back_from(objNet, dicEnd, vc2Away.x)
			if arrBack.is_empty():
				continue
			var vc3First: Vector3 = arrBack[-1]
			_warn_here(vc3First, false)
			var vc3Second: Vector3 = Vector3.ZERO # As much nearer than the first as it should be.
			for vc3Place: Vector3 in arrBack:
				if vc3Place.z <= vc3First.z * vc2Away.y / vc2Away.x:
					vc3Second = vc3Place
			if vc3Second != Vector3.ZERO:
				_warn_here(vc3Second, true)


## Where such a sign can stand, from a roundabout back along the dual carriageway that leads to it and on past the
## junctions on its way, up to so many metres from it. Each is (road, metres along it, metres from the roundabout); a
## road ridden against its numbers is -1 - road.
func _back_from(objNet: RoadNet, dicEnd: Dictionary, fltMost: float) -> Array[Vector3]:
	var arrOut: Array[Vector3] = []
	var fltGone: float = 0.0
	for intStep: int in 40:
		var intRoad: int = int(dicEnd.road)
		var bolStart: bool = bool(dicEnd.start)
		var objRoad: RoadLine = _arrRoads[intRoad]
		var fltAway: float = 0.0
		while fltAway <= objRoad.length():
			var fltAlong: float = fltAway if bolStart else objRoad.length() - fltAway
			if fltGone + fltAway > fltMost + 0.01:
				return arrOut
			var bolMouth: bool = fltAlong < objRoad.fltMouths[0] or fltAlong > objRoad.fltMouths[1]
			if not bolMouth and objRoad.apart(fltAlong) < RoadWidths.FLT_LEAST_RESERVE - 0.001: # It is an ordinary road before.
				return arrOut
			if not bolMouth and fltGone + fltAway >= FLT_ROUNDABOUT_LEAST and objRoad.barrier(fltAlong).y >= 1.0 and not objRoad.on_bridge(fltAlong, RoadSides.FLT_PARAPET_MORE):
				arrOut.append(Vector3(float(intRoad if not bolStart else -1 - intRoad), fltAlong, fltGone + fltAway))
			fltAway += 5.0
		fltGone += objRoad.length()
		# On past the next junction, if the dual carriageway does.
		var intNode: int = objRoad.intTo if bolStart else objRoad.intFrom
		if _arrNodes[intNode].has("end"):
			return arrOut
		var objNext: RoadJunction = objNet.junction_of(intNode)
		var intHere: int = -1
		for intEnd: int in objNext.arrEnds.size():
			if int(objNext.arrEnds[intEnd].road) == intRoad and bool(objNext.arrEnds[intEnd].start) != bolStart:
				intHere = intEnd
		if objNext.intRound != RoadJunction.Round.NONE or (intHere != objNext.intMainA and intHere != objNext.intMainB):
			return arrOut
		var intOn: int = objNext.intMainB if intHere == objNext.intMainA else objNext.intMainA
		if intOn == intHere or objNext.fltReserves[intOn] <= 0.0:
			return arrOut
		dicEnd = objNext.arrEnds[intOn]
	return arrOut


## One of them, in the middle or on the left of those who ride to the roundabout. vc3Place is as _back_from() has it.
func _warn_here(vc3Place: Vector3, bolLeft: bool) -> void:
	var intFacing: int = 1 if vc3Place.x >= 0.0 else -1
	var intRoad: int = int(vc3Place.x) if intFacing > 0 else -1 - int(vc3Place.x)
	var fltSide: float = -float(intFacing)
	var vc3Size: Vector3 = Vector3(0.3, VC3_ROUNDABOUT.y + VC3_ROUNDABOUT.z, VC3_ROUNDABOUT.x - 0.4) # (Between its posts.)
	var objSign: Place = _place(Sort.ROUNDABOUT, intRoad, vc3Place.y, fltSide, _behind(intRoad, vc3Place.y, fltSide) + 0.2 if bolLeft else -_arrRoads[intRoad].edge(fltSide, vc3Place.y) - vc3Size.z * 0.5, vc3Size)
	objSign.intFacing = intFacing
	objSign.fltUp = maxf(_over(intRoad, vc3Place.y, fltSide) + 0.1 - VC3_ROUNDABOUT.z, 0.0) if bolLeft else 0.0
	objSign.vc3Size.y += objSign.fltUp


## Just outside the walls, hedges and banks here (m from the tarmac's edge).
func _behind(intRoad: int, fltAlong: float, fltSide: float) -> float:
	var fltOut: float = 1.2
	for intRun: int in _objSides.runs_in(intRoad, floori(fltAlong / FLT_LIST)):
		var objRun: RoadSides.Run = _objSides.arrRuns[intRun]
		if objRun.fltSide == fltSide and fltAlong > objRun.fltFrom - 3.0 and fltAlong < objRun.fltTo + 3.0:
			fltOut = maxf(fltOut, objRun.fltOut + objRun.fltWide * (0.6 if objRun.intPart == RoadSides.Part.BANK else 1.0) + 0.25)
	return fltOut


## How high what stands here reaches, so that a board can be read over it (m above the road).
func _over(intRoad: int, fltAlong: float, fltSide: float) -> float:
	var fltHigh: float = 0.4
	for intRun: int in _objSides.runs_in(intRoad, floori(fltAlong / FLT_LIST)):
		var objRun: RoadSides.Run = _objSides.arrRuns[intRun]
		if objRun.fltSide == fltSide and objRun.intPart != RoadSides.Part.LAMPS and fltAlong > objRun.fltFrom - 3.0 and fltAlong < objRun.fltTo + 3.0:
			fltHigh = maxf(fltHigh, objRun.fltHigh)
	return fltHigh


# ---------------------------------------------------------------- corners

## Finds every corner, puts arrows round the tight ones and gives names to the tightest.
func _name_corners() -> void:
	var arrFound: Array[Dictionary] = []
	for intRoad: int in _arrRoads.size():
		var objRoad: RoadLine = _arrRoads[intRoad]
		var fltStart: float = -1.0
		var fltSign: float = 0.0
		var fltMost: float = 0.0
		if is_lane(intRoad) or objRoad.bolLane or objRoad.bolTrack or (_bolStreets and RoadSides.is_built_up(_objSides.kind_at(intRoad, objRoad.length() * 0.5))):
			continue
		# Close to a turning too: the road is straight there.
		var fltAt: float = 30.0 if _arrNodes[objRoad.intFrom].has("trunk") else 90.0
		var fltStop: float = objRoad.length() - (30.0 if _arrNodes[objRoad.intTo].has("trunk") else 90.0)
		while fltAt < fltStop:
			var fltBend: float = RoadSides._bend(objRoad, fltAt)
			var bolIn: bool = absf(fltBend) > 1.0 / FLT_NAMED and (fltStart < 0.0 or signf(fltBend) == fltSign)
			if bolIn:
				if fltStart < 0.0:
					fltStart = fltAt
					fltSign = signf(fltBend)
					fltMost = 0.0
				fltMost = maxf(fltMost, absf(fltBend))
			elif fltStart >= 0.0:
				if fltAt - fltStart > 18.0:
					arrFound.append({"road": intRoad, "at": (fltStart + fltAt) * 0.5, "long": fltAt - fltStart, "turn": fltSign, "tight": fltMost})
				fltStart = -1.0
			fltAt += 6.0
	for dicOne: Dictionary in arrFound:
		if float(dicOne.tight) > 1.0 / FLT_ARROWS:
			_add_arrows(int(dicOne.road), float(dicOne.at), float(dicOne.long), float(dicOne.turn))
	# The roads between places first, then the links, so that the corners everyone knows keep their names.
	arrFound.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool:
		var bolLinkA: bool = _arrNodes[_arrRoads[_arrRoads[int(dicA.road)].intWhole].intFrom].has("trunk")
		var bolLinkB: bool = _arrNodes[_arrRoads[_arrRoads[int(dicB.road)].intWhole].intFrom].has("trunk")
		return float(dicA.tight) > float(dicB.tight) if bolLinkA == bolLinkB else bolLinkB)
	var rngName: RandomNumberGenerator = RandomNumberGenerator.new()
	rngName.seed = hash([_resIsland.seed, "corners"])
	var dicUsed: Dictionary = {}
	for dicOne: Dictionary in arrFound:
		var intRoad: int = int(dicOne.road)
		var fltAlong: float = float(dicOne.at)
		var vc3At: Vector3 = _arrRoads[intRoad].at(fltAlong)
		if not _arrRoads[intRoad].intLooks.is_empty(): # No invented names in a real place.
			continue
		if arrCorners.any(func(dicOther: Dictionary) -> bool: return vc3At.distance_to(dicOther.world as Vector3) < FLT_BETWEEN):
			continue
		var arrFirst: Array[String] = ARR_MOOR if _objSides.kind_at(intRoad, fltAlong) == RoadSides.Kind.MOOR else ARR_FIRST
		var strName: String = ""
		for intTry: int in 60:
			strName = "%s %s" % [arrFirst[rngName.randi() % arrFirst.size()], ARR_LAST[rngName.randi() % ARR_LAST.size()]]
			if not dicUsed.has(strName):
				break
		dicUsed[strName] = true
		arrCorners.append({"name": strName, "road": intRoad, "at": fltAlong, "world": vc3At})
		for intFacing: int in [1, -1]:
			var fltBoard: float = fltAlong - float(intFacing) * (FLT_WARNING + float(dicOne.long) * 0.5)
			if fltBoard > _no_signs(intRoad, true) - 20.0 and fltBoard < _arrRoads[intRoad].length() - _no_signs(intRoad, false) + 20.0:
				_sign(Sort.NAME, intRoad, fltBoard, intFacing).strText = strName


## Two boards each way on the outside of the corner.
func _add_arrows(intRoad: int, fltAlong: float, fltLong: float, fltTurn: float) -> void:
	for intFacing: int in [1, -1]:
		for fltShare: float in [0.02, 0.3]:
			var fltAt: float = fltAlong + float(intFacing) * fltShare * fltLong
			var objBoard: Place = _place(Sort.ARROWS, intRoad, fltAt, -fltTurn, _behind(intRoad, fltAt, -fltTurn) + 0.1, Vector3(1.6, 1.8, 0.3))
			objBoard.fltUp = _over(intRoad, fltAt, -fltTurn) + 0.1
			objBoard.intFacing = intFacing
			objBoard.intPoints = int(fltTurn) * intFacing


## The named corners along a route, in order: {"name", "at": metres round it}.
func corners_on(objRoute: RoadRoute) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	for dicCorner: Dictionary in arrCorners:
		if not objRoute.uses(int(dicCorner.road)):
			continue
		var vc3At: Vector3 = dicCorner.world
		var intBest: int = 0
		var fltBest: float = INF
		for intPoint: int in range(0, objRoute.vc3Points.size(), 5):
			var fltFar: float = objRoute.vc3Points[intPoint].distance_squared_to(vc3At)
			if fltFar < fltBest:
				fltBest = fltFar
				intBest = intPoint
		arrOut.append({"name": dicCorner.name, "at": float(intBest) * RoadRoute.FLT_STEP})
	arrOut.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return float(dicA.at) < float(dicB.at))
	return arrOut


# ---------------------------------------------------------------- what the bike asks

## What a bike going from one place to another beside this spot runs into: which way is out of it, or
## zero. As RoadSides.hit(); fltBike is half the bike's width.
func blocked(objSpot: RoadSides.Spot, vc3From: Vector3, vc3To: Vector3, fltUp: float, fltBike: float) -> Vector2:
	var vc2Way: Vector2 = objSpot.vc2Right.orthogonal() # Forwards, as in RoadSides.find().
	var vc2From: Vector2 = Vector2(vc3From.x, vc3From.z) - objSpot.vc2Middle
	var vc2To: Vector2 = Vector2(vc3To.x, vc3To.z) - objSpot.vc2Middle
	# Metres along the road, and across it.
	var vc2A: Vector2 = Vector2(objSpot.fltAlong + vc2From.dot(vc2Way), vc2From.dot(objSpot.vc2Right))
	var vc2B: Vector2 = Vector2(objSpot.fltAlong + vc2To.dot(vc2Way), vc2To.dot(objSpot.vc2Right))
	if maxf(absf(vc2A.y), absf(vc2B.y)) < RoadNet.FLT_HALF_WIDTH:
		return Vector2.ZERO
	for intPlace: int in places_in(objSpot.intRoad, floori(objSpot.fltAlong / FLT_LIST)):
		var objPlace: Place = arrPlaces[intPlace]
		if objPlace.vc3Size == Vector3.ZERO or fltUp > objPlace.vc3Size.y:
			continue
		var fltNear: float = _arrRoads[objPlace.intRoad].edge(objPlace.fltSide, objPlace.fltAlong) + objPlace.fltOut
		var recSolid: Rect2 = Rect2(objPlace.fltAlong - objPlace.vc3Size.x * 0.5, fltNear if objPlace.fltSide > 0.0 else -fltNear - objPlace.vc3Size.z, objPlace.vc3Size.x, objPlace.vc3Size.z).grow(fltBike)
		if not recSolid.has_point(vc2B) and not _crosses(recSolid, vc2A, vc2B):
			continue
		# Out through the side it came in by.
		if vc2A.x <= recSolid.position.x:
			return -vc2Way
		if vc2A.x >= recSolid.end.x:
			return vc2Way
		return objSpot.vc2Right * (1.0 if vc2A.y > recSolid.get_center().y else -1.0)
	return objReal.hit(vc3From, vc3To, fltUp, fltBike) if objReal != null else Vector2.ZERO


static func _crosses(recSolid: Rect2, vc2A: Vector2, vc2B: Vector2) -> bool:
	var fltIn: float = 0.0
	var fltOut: float = 1.0
	for intAxis: int in 2:
		var fltGo: float = vc2B[intAxis] - vc2A[intAxis]
		if absf(fltGo) < 0.00001:
			if vc2A[intAxis] < recSolid.position[intAxis] or vc2A[intAxis] > recSolid.end[intAxis]:
				return false
			continue
		var fltT1: float = (recSolid.position[intAxis] - vc2A[intAxis]) / fltGo
		var fltT2: float = (recSolid.end[intAxis] - vc2A[intAxis]) / fltGo
		fltIn = maxf(fltIn, minf(fltT1, fltT2))
		fltOut = minf(fltOut, maxf(fltT1, fltT2))
	return fltIn <= fltOut
