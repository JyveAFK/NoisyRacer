class_name PitBay
extends RefCounted
## The bay beside the start and finish of a route, where riders stop for fuel, tyres and the toilet: a paved strip on the
## left, as wide as RoadLine.pit() says, with a box for each rider. lay() finds each route its place: the first clear
## stretch past the line, without a turning, bridge, railway, roundabout or sharp bend. What stands beside the road steps
## back by itself, as for gravel.
##
## On a racetrack whose map says where (RoadRoute.vc2Pit) it is a pit lane instead: longer, wider, and behind a wall. All
## measures of a bay are therefore its own: the constants are those of the usual one.
##
## Drop it in: you don't; RoadSides calls lay() at every start, and RoadRoute.objPit is the answer, or null where there is
## no room. The paving is always there. What stands on it is PitView's, and only for an event with stops.
##
## A place in the bay is metres past its beginning, as ridden, and metres out from the tarmac's edge.

## How far past the line it is looked for (m). The gantry and the hut stand before that.
const VC2_SEARCH: Vector2 = Vector2(16.0, 600.0)
const FLT_LOOK: float = 4.0
## How wide it is (m), over how many metres it gets that wide and narrow again, and how long all of it is.
const FLT_WIDE: float = 5.0
const FLT_EASE: float = 14.0
const FLT_LONG: float = 70.0
## The middle of each box, and how far out it is. Riders come in on a line this far out, and turn in from there.
const ARR_BOXES: Array[float] = [22.0, 31.0, 40.0, 49.0]
const FLT_BOX_OUT: float = 2.2
const FLT_LANE_OUT: float = 0.4
## The toilet cabin's middle, between the boxes.
const VC2_CABIN: Vector2 = Vector2(35.5, 4.35)
## No sharper bend than this along it (radius, m), and this clear of junctions of whole roads, bridges and railways.
const FLT_BEND: float = 120.0
const FLT_JUNCTION: float = 40.0
const FLT_BRIDGE: float = 16.0
const FLT_RAILS: float = 6.0
## A pit lane: the same measures, and the wall between it and the track, from and to (m into it).
const FLT_TRACK_WIDE: float = 10.0
const FLT_TRACK_EASE: float = 52.0
const FLT_TRACK_LONG: float = 260.0
const ARR_TRACK_BOXES: Array[float] = [100.0, 114.0, 128.0, 142.0]
const FLT_TRACK_BOX_OUT: float = 7.2
const FLT_TRACK_LANE_OUT: float = 3.8
const VC2_TRACK_CABIN: Vector2 = Vector2(121.0, 9.35)
const VC2_TRACK_WALL: Vector2 = Vector2(66.0, 194.0)
const FLT_TRACK_BEND: float = 200.0
## The wall is this far out of the tarmac's edge, so wide and high; and the line between the lane and its boxes.
const FLT_WALL_OUT: float = 1.2
const FLT_WALL_WIDE: float = 0.4
const FLT_WALL_HIGH: float = 0.95
const FLT_LINE_OUT: float = 5.7
## It is looked for this far either way from where the map wants it (m).
const FLT_NEAR: float = 240.0
## Gravel comes and goes this far from it (m).
const FLT_GRAVEL: float = 8.0

var objRoad: RoadLine = null
## Its number in RoadNet.arrRoads.
var intRoad: int = -1
## Which side of the road that is (-1 left, 1 right of its middle), and whether it is ridden from its first point on.
var fltSide: float = -1.0
var bolForward: bool = true
## Where along the road it begins and ends, the lower first (m).
var fltFrom: float = 0.0
var fltTo: float = 0.0
## Its measures, as those above.
var fltWide: float = FLT_WIDE
var fltEase: float = FLT_EASE
var fltLong: float = FLT_LONG
var arrBoxes: Array[float] = ARR_BOXES
var fltBoxOut: float = FLT_BOX_OUT
var fltLaneOut: float = FLT_LANE_OUT
var vc2Cabin: Vector2 = VC2_CABIN
var vc2Wall: Vector2 = Vector2.ZERO
var fltLeastBend: float = FLT_BEND


## Is it a racetrack's pit lane?
func is_lane() -> bool:
	return vc2Wall.y > vc2Wall.x


func _make_lane() -> void:
	fltWide = FLT_TRACK_WIDE
	fltEase = FLT_TRACK_EASE
	fltLong = FLT_TRACK_LONG
	arrBoxes = ARR_TRACK_BOXES
	fltBoxOut = FLT_TRACK_BOX_OUT
	fltLaneOut = FLT_TRACK_LANE_OUT
	vc2Cabin = VC2_TRACK_CABIN
	vc2Wall = VC2_TRACK_WALL
	fltLeastBend = FLT_TRACK_BEND


## How far along the road this place is.
func along(fltInto: float) -> float:
	return fltFrom + fltInto if bolForward else fltTo - fltInto


## The other way round.
func into(fltAlong: float) -> float:
	return fltAlong - fltFrom if bolForward else fltTo - fltAlong


## From the middle of the route's line to the edge of the tarmac there (m).
func edge(fltInto: float) -> float:
	return objRoad.half(along(fltInto)) - objRoad.own_side(along(fltInto))


## How wide it is there: 0 before it and after it (m).
func wide(fltInto: float) -> float:
	return fltWide * smoothstep(0.0, fltEase, minf(fltInto, fltLong - fltInto))


## A place on it in the world, facing the way it is ridden and sloping with the road.
func place(fltInto: float, fltOut: float) -> Transform3D:
	var fltAlong: float = along(fltInto)
	var vc3Way: Vector3 = (objRoad.smooth(fltAlong + 2.0) - objRoad.smooth(fltAlong - 2.0)) * (1.0 if bolForward else -1.0)
	var vc3Left: Vector3 = Vector3(vc3Way.z, 0.0, -vc3Way.x).normalized()
	return Transform3D(Basis.looking_at(vc3Way), objRoad.smooth(fltAlong) + vc3Left * (objRoad.half(fltAlong) + fltOut))


## Is this spot on its full part, off the road? Room for a bike that stands there.
func is_in(objSpot: RoadSides.Spot) -> bool:
	var fltInto: float = into(objSpot.fltAlong)
	var fltOut: float = objSpot.fltAcross * fltSide - objRoad.half(objSpot.fltAlong)
	var fltEnds: float = vc2Wall.x if is_lane() else fltEase * 0.7
	return objSpot.intRoad == intRoad and fltInto > fltEnds and fltInto < fltLong - fltEnds and fltOut > (FLT_WALL_OUT if is_lane() else 0.2) and fltOut < fltWide + 1.0


## Finds a bay for each route, and gives all of them. Two that ride the same stretch the same way share one.
static func lay(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], arrRoutes: Array[RoadRoute], objSides: RoadSides) -> Array[PitBay]:
	var arrBays: Array[PitBay] = []
	for objEach: RoadLine in arrRoads:
		objEach.fltPitLeft = PackedFloat32Array()
		objEach.fltPitRight = PackedFloat32Array()
	for objRoute: RoadRoute in arrRoutes:
		objRoute.objPit = null
		if objRoute.vc2Pit.is_finite() and _lay_lane(arrRoads, arrNodes, objRoute, objSides):
			arrBays.append(objRoute.objPit)
		var fltPast: float = VC2_SEARCH.x
		while objRoute.objPit == null and fltPast < VC2_SEARCH.y:
			var objNew: PitBay = _try(arrRoads, arrNodes, objRoute, fltPast, objSides, false)
			for objBay: PitBay in arrBays:
				if objNew == null or objBay.intRoad != objNew.intRoad or objBay.fltTo < objNew.fltFrom - FLT_LONG or objBay.fltFrom > objNew.fltTo + FLT_LONG: # (No route has both sorts.)
					continue
				# (Across the road from it there is no room for a second one: further on, then.)
				var fltMoved: float = objNew.into(objBay.along(0.0))
				if objBay.fltSide == objNew.fltSide and fltPast + fltMoved > VC2_SEARCH.x - FLT_LOOK:
					objNew = objBay
					fltPast += fltMoved
				else:
					objNew = null
				break
			if objNew != null:
				objRoute.objPit = objNew
				objRoute.fltPit = fltPast
				if not arrBays.has(objNew):
					arrBays.append(objNew)
					objNew._pave()
			fltPast += FLT_LOOK
		if objRoute.objPit == null:
			push_warning("[PitBay] no room for a bay on %s" % objRoute.strName)
	return arrBays


## A pit lane as near as there is room to where the map wants it, or false.
static func _lay_lane(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], objRoute: RoadRoute, objSides: RoadSides) -> bool:
	var fltWanted: float = 0.0
	var fltBest: float = INF
	for intPoint: int in objRoute.vc3Points.size():
		var fltFar: float = Vector2(objRoute.vc3Points[intPoint].x, objRoute.vc3Points[intPoint].z).distance_squared_to(objRoute.vc2Pit)
		if fltFar < fltBest:
			fltBest = fltFar
			fltWanted = float(intPoint) * RoadRoute.FLT_STEP - FLT_TRACK_LONG * 0.5
	for intTry: int in roundi(FLT_NEAR / FLT_LOOK) * 2:
		var fltPast: float = fltWanted + float(ceili(float(intTry) * 0.5)) * FLT_LOOK * (1.0 if intTry % 2 == 0 else -1.0)
		if fltPast < VC2_SEARCH.x or fltPast > objRoute.length() - FLT_TRACK_LONG:
			continue
		var objNew: PitBay = _try(arrRoads, arrNodes, objRoute, fltPast, objSides, true)
		if objNew != null:
			objRoute.objPit = objNew
			objRoute.fltPit = fltPast
			objNew._pave()
			return true
	push_warning("[PitBay] no room for the pit lane of %s where the map wants it" % objRoute.strName)
	return false


## The bay that begins this far past the line, or null if something is in its way.
static func _try(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], objRoute: RoadRoute, fltPast: float, objSides: RoadSides, bolLane: bool) -> PitBay:
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	if not objSides.find(objRoute.at(fltPast), objSpot) or not objRoute.uses(objSpot.intRoad):
		return null
	var objBay: PitBay = PitBay.new()
	if bolLane:
		objBay._make_lane()
	objBay.intRoad = objSpot.intRoad
	objBay.objRoad = arrRoads[objSpot.intRoad]
	var vc3Way: Vector3 = objRoute.at(fltPast + 2.0) - objRoute.at(fltPast)
	objBay.bolForward = Vector2(vc3Way.x, vc3Way.z).dot(objSpot.vc2Right.orthogonal()) > 0.0
	objBay.fltSide = -1.0 if objBay.bolForward else 1.0
	objBay.fltFrom = objSpot.fltAlong if objBay.bolForward else objSpot.fltAlong - objBay.fltLong
	objBay.fltTo = objBay.fltFrom + objBay.fltLong
	if not objBay._has_room(arrNodes) or (bolLane and not TrackSides._has_room(arrRoads, objBay.intRoad, objSides, objBay.fltSide, objBay.fltFrom, objBay.fltTo, objBay.fltWide)):
		return null
	return objBay


func _has_room(arrNodes: Array[Dictionary]) -> bool:
	var fltClear: float = maxf(RoadNet.clear_of(arrNodes[objRoad.intFrom], objRoad, fltSide, FLT_JUNCTION), 0.0)
	var fltClearTo: float = maxf(RoadNet.clear_of(arrNodes[objRoad.intTo], objRoad, fltSide, FLT_JUNCTION), 0.0)
	if fltFrom < fltClear or fltTo > objRoad.length() - fltClearTo:
		return false
	var fltHere: float = fltFrom
	while fltHere <= fltTo:
		if objRoad.on_bridge(fltHere, FLT_BRIDGE) or objRoad.on_rails(fltSide, fltHere, FLT_RAILS):
			return false
		if absf(RoadSides._bend(objRoad, fltHere)) > 1.0 / fltLeastBend or objRoad.half(fltHere) > maxf(RoadNet.FLT_HALF_WIDTH, objRoad.fltWide * 0.5) + objRoad.own_side(fltHere) + 0.02:
			return false
		fltHere += FLT_LOOK
	return true


## Makes room for it beside the road, and takes the gravel away there.
func _pave() -> void:
	var intPoints: int = objRoad.vc3Points.size()
	var fltPits: PackedFloat32Array = (objRoad.fltPitRight if fltSide > 0.0 else objRoad.fltPitLeft).duplicate()
	var fltGravel: PackedFloat32Array = (objRoad.fltGravelRight if fltSide > 0.0 else objRoad.fltGravelLeft).duplicate()
	fltPits.resize(intPoints)
	for intPoint: int in intPoints:
		var fltAt: float = float(intPoint) * objRoad.fltStep
		fltPits[intPoint] = maxf(fltPits[intPoint], wide(into(fltAt)))
		if intPoint < fltGravel.size():
			fltGravel[intPoint] *= smoothstep(0.0, FLT_GRAVEL, maxf(fltFrom - fltAt, fltAt - fltTo) - objRoad.fltStep)
	if fltSide > 0.0:
		objRoad.fltPitRight = fltPits
		objRoad.fltGravelRight = fltGravel
	else:
		objRoad.fltPitLeft = fltPits
		objRoad.fltGravelLeft = fltGravel
