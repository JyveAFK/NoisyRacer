class_name RoadPaint
extends RefCounted
## Which lines are painted where, after the UK's rules (Traffic Signs Manual, chapters 3 and 5): along
## each road, the middle line by how far ahead a rider can see, and at each junction the give way lines
## of the side roads and the lines of the main road going past.
##
## Drop it in: you don't; RoadView asks it. Yellow lines along the edges go wherever people live.

## The middle line: dashes, longer dashes before a hazard, or two whole lines that nobody may cross. On a dual
## carriageway the lines between the two lanes of each side, and where its sides come together those and two whole
## lines between the sides. (road.gdshader gets the number over INT_MIDDLES.)
enum Middle { DASHES, WARNING, DOUBLE, DUAL, TAPER }
const INT_MIDDLES: int = 4

## Looked at this often along a road (points of RoadLine, about 4 m each).
const INT_LOOK: int = 2
## Two whole lines where less of the road ahead than this can be seen, and longer dashes where less than
## the second (m): in the open, then in towns and villages.
const VC2_SEE_OPEN: Vector2 = Vector2(100.0, 160.0)
const VC2_SEE_BUILT_UP: Vector2 = Vector2(60.0, 100.0)
## How far to the side of the road's middle one can see past hedges and walls, and an eye's height (m).
const FLT_SEE_WIDE: float = 5.0
const FLT_EYE: float = 1.05
## A gap between two double lines shorter than this is closed, and none is shorter than the second (m).
const FLT_GAP: float = 80.0
const FLT_SHORTEST: float = 24.0
## Longer dashes for this far before a double line, and this far out of a junction (m).
const FLT_LEAD_IN: float = 45.0
const FLT_JUNCTION: float = 70.0

## Sizes at a junction (m): how thick lines are, the give way line's marks and the gap between them.
const FLT_LINE: float = 0.1
const FLT_GIVE_WAY: float = 0.2
const FLT_MARK: float = 0.6
const FLT_MARK_GAP: float = 0.3
## From the main road's edge: the first row, the second, and the tip of the triangle's base.
const FLT_ROW_ONE: float = 0.1
const FLT_ROW_TWO: float = 0.6
const FLT_TRIANGLE: float = 3.1
## The white edge line's middle, and the two yellow ones', from the tarmac's edge.
const FLT_EDGE: float = 0.28
const VC2_YELLOW: Vector2 = Vector2(0.2, 0.37)
const FLT_YELLOW: float = 0.08
## Between lanes that go the same way: how long the dashes are, and from one to the next; then the same where people
## live, for up to 40 mph.
const VC2_LANE_DASH: Vector2 = Vector2(2.0, 9.0)
const VC2_LANE_DASH_BUILT_UP: Vector2 = Vector2(1.0, 6.0)
## The solid white lines along both edges of each side of a dual carriageway, in towns too.
const FLT_EDGE_DUAL: float = 0.15
## The same on a large roundabout's circle; a lane into one is painted where there is room for this much of it (m).
const FLT_RING_EVERY: float = 5.0
const FLT_LEAST_LANE: float = 2.7
## From the middle of the road to the line beside its island there; the first arrows, from the circle, and from one row
## to the next (m), and the most rows.
const FLT_BY_ISLAND: float = 0.95
const VC2_ARROWS: Vector2 = Vector2(15.0, 26.0)
const INT_ARROW_ROWS: int = 4


## For every point of a road, the Middle of the stretch from there to the next.
static func middles(objRoad: RoadLine, bolBuiltUp: PackedByteArray, bolFrom: bool, bolTo: bool) -> PackedByteArray:
	var vc3Points: PackedVector3Array = objRoad.vc3Points
	var intLast: int = vc3Points.size() - 1
	var bytOut: PackedByteArray = PackedByteArray()
	bytOut.resize(intLast + 1)
	for intWhich: int in [1, 0]: # The longer view first, so that double lines win.
		for intPoint: int in range(0, intLast, INT_LOOK):
			var vc2See: Vector2 = VC2_SEE_BUILT_UP if bolBuiltUp[intPoint] == 1 else VC2_SEE_OPEN
			var intHalf: int = roundi(vc2See[intWhich] * 0.5 / objRoad.fltStep)
			if intPoint < intHalf or intPoint + intHalf > intLast or _sees(vc3Points, intPoint - intHalf, intPoint + intHalf):
				continue
			for intHere: int in range(intPoint, mini(intPoint + INT_LOOK, intLast + 1)):
				bytOut[intHere] = Middle.DOUBLE if intWhich == 0 else Middle.WARNING
	_tidy(bytOut, objRoad.fltStep)
	var intLead: int = roundi(FLT_LEAD_IN / objRoad.fltStep)
	var intNear: int = roundi(FLT_JUNCTION / objRoad.fltStep)
	var bytDone: PackedByteArray = bytOut.duplicate()
	for intPoint: int in intLast + 1:
		if bytOut[intPoint] == Middle.DOUBLE:
			if intPoint == 0 or bytOut[intPoint - 1] != Middle.DOUBLE:
				_warn(bytDone, intPoint - intLead, intPoint)
			if intPoint == intLast or bytOut[intPoint + 1] != Middle.DOUBLE:
				_warn(bytDone, intPoint + 1, intPoint + 1 + intLead)
	if bolFrom:
		_warn(bytDone, 0, intNear)
	if bolTo:
		_warn(bytDone, intLast - intNear, intLast + 1)
	for intPoint: int in mini(objRoad.fltApart.size(), intLast):
		var fltLess: float = minf(objRoad.fltApart[intPoint], objRoad.fltApart[intPoint + 1])
		if fltLess >= RoadWidths.FLT_LEAST_RESERVE - 0.001:
			bytDone[intPoint] = Middle.DUAL
		elif maxf(objRoad.fltApart[intPoint], objRoad.fltApart[intPoint + 1]) > 0.0:
			bytDone[intPoint] = Middle.TAPER
	return bytDone


## Can two riders at these points see each other, past the bend and over the crest between them?
static func _sees(vc3Points: PackedVector3Array, intA: int, intB: int) -> bool:
	var vc3A: Vector3 = vc3Points[intA]
	var vc3Way: Vector3 = vc3Points[intB] - vc3A
	var vc2Way: Vector2 = Vector2(vc3Way.x, vc3Way.z).normalized()
	for intPart: int in range(1, 8):
		var intHere: int = intA + roundi(float((intB - intA) * intPart) / 8.0)
		var vc3Off: Vector3 = vc3Points[intHere] - vc3A
		if absf(vc3Off.x * vc2Way.y - vc3Off.z * vc2Way.x) > FLT_SEE_WIDE:
			return false
		if vc3Off.y > vc3Way.y * float(intHere - intA) / float(intB - intA) + FLT_EYE:
			return false
	return true


## Closes short gaps between double lines, and drops those too short to paint.
static func _tidy(bytLine: PackedByteArray, fltStep: float) -> void:
	var intGap: int = roundi(FLT_GAP / fltStep)
	var intShortest: int = roundi(FLT_SHORTEST / fltStep)
	var intEnded: int = -1
	for intPoint: int in bytLine.size():
		if bytLine[intPoint] != Middle.DOUBLE:
			continue
		if intEnded >= 0 and intPoint - intEnded > 1 and intPoint - intEnded <= intGap:
			for intHere: int in range(intEnded + 1, intPoint):
				bytLine[intHere] = Middle.DOUBLE
		intEnded = intPoint
	var intStart: int = -1
	for intPoint: int in bytLine.size() + 1:
		var bolDouble: bool = intPoint < bytLine.size() and bytLine[intPoint] == Middle.DOUBLE
		if bolDouble and intStart < 0:
			intStart = intPoint
		elif not bolDouble and intStart >= 0:
			if intPoint - intStart < intShortest:
				for intHere: int in range(intStart, intPoint):
					bytLine[intHere] = Middle.WARNING
			intStart = -1


static func _warn(bytLine: PackedByteArray, intFrom: int, intTo: int) -> void:
	for intPoint: int in range(maxi(intFrom, 0), mini(intTo, bytLine.size())):
		if bytLine[intPoint] == Middle.DASHES:
			bytLine[intPoint] = Middle.WARNING


# ---------------------------------------------------------------- junctions

var _vc3Middle: Vector3 = Vector3.ZERO
var _colPaint: Color = Color.WHITE
var _vc3Vertices: PackedVector3Array = PackedVector3Array()
var _vc2Uvs: PackedVector2Array = PackedVector2Array()
var _vc2Halves: PackedVector2Array = PackedVector2Array()
var _colPaints: PackedColorArray = PackedColorArray()


## The mesh arrays of all lines on one junction, round its middle, for road_marks.gdshader.
func build(objJunction: RoadJunction, objNet: RoadNet) -> Array:
	_vc3Middle = objJunction.vc3At
	if objJunction.fltHalves[objJunction.intMainA] < RoadNet.FLT_HALF_WIDTH - 0.5 and objJunction.fltHalves[objJunction.intMainB] < RoadNet.FLT_HALF_WIDTH - 0.5 and objJunction.intRound == RoadJunction.Round.NONE:
		return [] # Only small lanes.
	if objJunction.intRound != RoadJunction.Round.NONE:
		_roundabout(objJunction, objNet)
	elif objJunction.dicNode.has("lane"):
		_turning_lane(objJunction, objNet)
	elif objJunction.objLights != null:
		for intEnd: int in objJunction.arrEnds.size():
			_stop_line(objJunction, intEnd)
		if CityLook.bolOn and bool(objJunction.dicNode.get("scramble", false)):
			_scramble(objJunction)
	else:
		_main_road(objJunction)
	for dicReserve: Dictionary in objJunction.arrReserves:
		for fltSide: float in [-1.0, 1.0]:
			_line(RoadJunction.beside_reserve(dicReserve, fltSide, FLT_EDGE), 0.0, INF, FLT_EDGE_DUAL)
	for intEnd: int in objJunction.arrEnds.size():
		var intNext: int = objJunction.next(intEnd)
		if objJunction.fltReserves[intEnd] > 0.0 or objJunction.fltReserves[intNext] > 0.0:
			_line(objJunction.edge(intEnd, intNext, -FLT_EDGE), 0.0, INF, FLT_EDGE_DUAL)
		elif objJunction.bolBuiltUp and not CityLook.bolOn:
			_colPaint = Color.BLACK # Yellow, to the shader.
			_line(objJunction.edge(intEnd, intNext, -VC2_YELLOW.x), 0.0, INF, FLT_YELLOW)
			_line(objJunction.edge(intEnd, intNext, -VC2_YELLOW.y), 0.0, INF, FLT_YELLOW)
			_colPaint = Color.WHITE
		else:
			_line(objJunction.edge(intEnd, intNext, -FLT_EDGE), 0.0, INF, 0.12)
		if objJunction.gives_way(intEnd) and objJunction.objLights == null:
			if CityLook.bolOn:
				_stop_here(objJunction, intEnd)
			else:
				_give_way(objJunction, intEnd)
	var arrMesh: Array = []
	arrMesh.resize(Mesh.ARRAY_MAX)
	var vc3Normals: PackedVector3Array = PackedVector3Array()
	vc3Normals.resize(_vc3Vertices.size())
	vc3Normals.fill(Vector3.UP)
	arrMesh[Mesh.ARRAY_VERTEX] = _vc3Vertices
	arrMesh[Mesh.ARRAY_NORMAL] = vc3Normals
	arrMesh[Mesh.ARRAY_TEX_UV] = _vc2Uvs
	arrMesh[Mesh.ARRAY_TEX_UV2] = _vc2Halves
	arrMesh[Mesh.ARRAY_COLOR] = _colPaints
	return arrMesh


## The middle line of the main road, going past the side roads or round the bend.
func _main_road(objJunction: RoadJunction) -> void:
	var fltA: float = objJunction.fltReserves[objJunction.intMainA]
	var fltB: float = objJunction.fltReserves[objJunction.intMainB]
	if fltA > 0.0 and fltB > 0.0: # Between the two lanes of each side.
		for fltSide: float in [-1.0, 1.0]:
			_lane_dashes(objJunction.line_between(objJunction.intMainA, objJunction.intMainB, (fltA + RoadWidths.FLT_SIDE * 0.5) * fltSide, (fltB + RoadWidths.FLT_SIDE * 0.5) * fltSide, 48), objJunction.bolBuiltUp)
		return
	var vc3Line: PackedVector3Array = objJunction.line_between(objJunction.intMainA, objJunction.intMainB, 0.0, 0.0, 48)
	if objJunction.arrEnds.size() < 3 and objJunction.has_lane(): # Where a street becomes a small lane.
		return
	if objJunction.arrEnds.size() < 3 and objJunction.bolTrack: # A racetrack has none.
		return
	if objJunction.arrEnds.size() < 3: # No junction, only a sharp bend.
		for fltSide: float in [-0.1475, 0.1475]:
			_line(objJunction.edge(objJunction.intMainA, objJunction.intMainB, fltSide - RoadNet.FLT_HALF_WIDTH, 48), 0.0, INF, 0.12)
		return
	var fltDash: float = 4.0 if objJunction.bolBuiltUp else 6.0
	var fltLong: float = length(vc3Line)
	var intDashes: int = maxi(roundi(fltLong / (fltDash * 1.5)), 1)
	var fltEach: float = fltLong / float(intDashes)
	for intDash: int in intDashes:
		_line(vc3Line, (float(intDash) + 1.0 / 6.0) * fltEach, (float(intDash) + 5.0 / 6.0) * fltEach, FLT_LINE)


## The line between two lanes that go the same way: short dashes, far apart, as road.gdshader has them.
func _lane_dashes(vc3Line: PackedVector3Array, bolBuiltUp: bool) -> void:
	var vc2Dash: Vector2 = VC2_LANE_DASH_BUILT_UP if bolBuiltUp else VC2_LANE_DASH
	var fltLong: float = length(vc3Line)
	var intDashes: int = maxi(roundi(fltLong / vc2Dash.y), 1)
	var fltEach: float = fltLong / float(intDashes)
	for intDash: int in intDashes:
		var fltAt: float = (float(intDash) + 0.5) * fltEach
		_line(vc3Line, fltAt - vc2Dash.x * 0.5, fltAt + vc2Dash.x * 0.5, FLT_LINE)


# ---------------------------------------------------------------- turning lanes and roundabouts

## The strip down the middle of a road that turns wider here: dashed lines along both its edges, and
## slanting stripes between them wherever nobody should ride.
func _turning_lane(objJunction: RoadJunction, objNet: RoadNet) -> void:
	var fltEnd: float = _strip_end(objJunction, objNet, 1.0, RoadWidths.FLT_ENDS)
	var fltStart: float = -_strip_end(objJunction, objNet, -1.0, -RoadWidths.FLT_BEGINS)
	_dashes_beside(objJunction, objNet, fltStart, RoadWidths.FLT_LANE, 1.0)
	_dashes_beside(objJunction, objNet, 13.0, fltEnd, 1.0)
	_dashes_beside(objJunction, objNet, fltStart, RoadWidths.FLT_LANE, -1.0)
	_dashes_beside(objJunction, objNet, 13.0, fltEnd, -1.0)
	_stripes(objJunction, objNet, fltStart, RoadWidths.FLT_LANE)
	_stripes(objJunction, objNet, 14.0, RoadWidths.VC2_ISLAND.x - 1.0)
	_stripes(objJunction, objNet, RoadWidths.VC2_ISLAND.y + 1.0, fltEnd)
	# The lane itself: a whole line towards those who come the other way, short dashes towards one's own side.
	var vc3Right: PackedVector3Array = _beside(objJunction, objNet, RoadWidths.FLT_LANE, RoadWidths.FLT_LANE_END, 1.0)
	_line(vc3Right, 0.0, INF, FLT_LINE)
	var vc3Left: PackedVector3Array = _beside(objJunction, objNet, RoadWidths.FLT_LANE, 13.0, -1.0)
	var fltAt: float = 0.5
	while fltAt < length(vc3Left):
		_line(vc3Left, fltAt, fltAt + 1.0, FLT_LINE)
		fltAt += 2.0
	for fltArrow: float in [-40.0, -26.0]:
		_arrow(objJunction, objNet, fltArrow, 0.0, 1.0)
		_arrow(objJunction, objNet, fltArrow, -RoadWidths.FLT_STRIP - RoadNet.FLT_HALF_WIDTH * 0.5, 0.0)


## Where the strip stops being this turning's, on one side of it: where the next one's begins (m).
func _strip_end(objJunction: RoadJunction, objNet: RoadNet, fltWay: float, fltMost: float) -> float:
	for dicEnd: Dictionary in objJunction.arrEnds:
		var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
		if objRoad.intWhole == int(objJunction.dicNode.trunk) and bool(dicEnd.start) == (float(objJunction.dicNode.side) * fltWay > 0.0):
			var dicOther: Dictionary = objNet.arrNodes[objRoad.intTo if bool(dicEnd.start) else objRoad.intFrom]
			if dicOther.has("lane") or dicOther.has("round"):
				return minf(fltMost, objRoad.length() * 0.5)
			return minf(fltMost, objRoad.length() - RoadNet.turn_of(dicOther))
	return 0.0


## A place on the main road, fltPast metres past the turning as RoadWidths counts them, and fltRight metres
## to the right as ridden that way.
func _on_strip(objJunction: RoadJunction, objNet: RoadNet, fltPast: float, fltRight: float) -> Vector3:
	var bolStart: bool = fltPast * float(objJunction.dicNode.side) >= 0.0
	for dicEnd: Dictionary in objJunction.arrEnds:
		var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
		if objRoad.intWhole == int(objJunction.dicNode.trunk) and bool(dicEnd.start) == bolStart:
			var fltAt: float = absf(fltPast) if bolStart else objRoad.length() - absf(fltPast)
			var vc3Way: Vector3 = (objRoad.at(fltAt + 2.0) - objRoad.at(fltAt - 2.0)) * float(objJunction.dicNode.side)
			return objRoad.at(fltAt) + Vector3(-vc3Way.z, 0.0, vc3Way.x).normalized() * fltRight
	return objJunction.vc3At


## The strip's edge from one place to another, on the right (1) or left (-1).
func _beside(objJunction: RoadJunction, objNet: RoadNet, fltFrom: float, fltTo: float, fltSide: float) -> PackedVector3Array:
	var vc3Line: PackedVector3Array = PackedVector3Array()
	var intSteps: int = maxi(ceili((fltTo - fltFrom) / 4.0), 1)
	for intStep: int in intSteps + 1:
		var fltPast: float = lerpf(fltFrom, fltTo, float(intStep) / float(intSteps))
		vc3Line.append(_on_strip(objJunction, objNet, fltPast, RoadWidths.strip(objJunction.dicNode, fltPast) * fltSide))
	return vc3Line


func _dashes_beside(objJunction: RoadJunction, objNet: RoadNet, fltFrom: float, fltTo: float, fltSide: float) -> void:
	var vc3Line: PackedVector3Array = _beside(objJunction, objNet, fltFrom, fltTo, fltSide)
	var fltAt: float = 0.0
	while fltAt < length(vc3Line) - 1.0:
		_line(vc3Line, fltAt, fltAt + 4.0, FLT_LINE)
		fltAt += 6.0


## Slanting stripes that lead a rider back to their own side.
func _stripes(objJunction: RoadJunction, objNet: RoadNet, fltFrom: float, fltTo: float) -> void:
	var fltPast: float = ceilf(fltFrom / 4.0) * 4.0
	while fltPast < fltTo:
		var fltHalf: float = RoadWidths.strip(objJunction.dicNode, fltPast) - 0.2
		if fltHalf > 0.15 and fltPast + fltHalf < fltTo and fltPast - fltHalf > fltFrom:
			_line(PackedVector3Array([_on_strip(objJunction, objNet, fltPast - fltHalf, fltHalf), _on_strip(objJunction, objNet, fltPast + fltHalf, -fltHalf)]), 0.0, INF, 0.2)
		fltPast += 4.0


## An arrow in a lane, 4 m long: straight on (0) or to the right (1).
func _arrow(objJunction: RoadJunction, objNet: RoadNet, fltPast: float, fltAcross: float, fltTurns: float) -> void:
	var vc3From: Vector3 = _on_strip(objJunction, objNet, fltPast, fltAcross)
	var vc3Way: Vector3 = (_on_strip(objJunction, objNet, fltPast + 2.0, fltAcross) - vc3From).normalized()
	var vc3Side: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x)
	if fltTurns == 0.0:
		_line(PackedVector3Array([vc3From, vc3From + vc3Way * 2.8]), 0.0, INF, 0.16)
		_head(vc3From + vc3Way * 2.7, vc3Way, 0.42, 1.3)
		return
	vc3From -= vc3Side * 0.35
	_line(PackedVector3Array([vc3From, vc3From + vc3Way * 2.6, vc3From + vc3Way * 3.0 + vc3Side * 0.35]), 0.0, INF, 0.16)
	_head(vc3From + vc3Way * 2.95 + vc3Side * 0.25, vc3Side, 0.75, 0.75)


## An arrow's head: a triangle on this place that points this way.
func _head(vc3At: Vector3, vc3Way: Vector3, fltHalf: float, fltLong: float) -> void:
	var vc3Side: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * fltHalf
	_solid(vc3At - vc3Side, vc3At + vc3Way * fltLong, vc3At + vc3Side)


## A triangle painted all over, its corners clockwise seen from above.
func _solid(vc3A: Vector3, vc3B: Vector3, vc3C: Vector3) -> void:
	for vc3Corner: Vector3 in [vc3A, vc3B, vc3C]:
		_vc3Vertices.append(vc3Corner - _vc3Middle)
		_vc2Uvs.append(Vector2.ZERO)
		_vc2Halves.append(Vector2.ONE)
		_colPaints.append(_colPaint)


## Give way lines round the circle, stripes and lines that lead past the islands, and on a small one the
## white circle in the middle with its three arrows.
func _roundabout(objJunction: RoadJunction, objNet: RoadNet) -> void:
	var bolLarge: bool = objJunction.intRound == RoadJunction.Round.LARGE
	var bolStrip: bool = objJunction.dicNode.has("trunk")
	for intEnd: int in objJunction.arrEnds.size():
		_give_way_round(objJunction, intEnd)
		var vc2Way: Vector2 = objJunction.way_out(intEnd)
		var vc3Way: Vector3 = Vector3(vc2Way.x, 0.0, vc2Way.y)
		var vc3Left: Vector3 = Vector3(-vc2Way.y, 0.0, vc2Way.x)
		if bolLarge:
			_way_in(objJunction, objNet, intEnd)
		elif not bolStrip or objJunction.fltHalves[intEnd] < RoadNet.FLT_HALF_WIDTH + 0.5:
			var fltFrom: float = objJunction.fltGiveWay + 0.9
			if objJunction.fltTurn - fltFrom < 6.0 and not bolStrip: # No room for one: only a line.
				_line(PackedVector3Array([objJunction.vc3At + vc3Way * fltFrom, objJunction.vc3At + vc3Way * objJunction.fltTurn]), 0.0, INF, FLT_LINE)
			elif not bolStrip: # A painted island: two lines that part, with stripes between them.
				for fltSide: float in [-1.0, 1.0]:
					_line(PackedVector3Array([objJunction.vc3At + vc3Way * objJunction.fltTurn, objJunction.vc3At + vc3Way * fltFrom + vc3Left * 0.8 * fltSide]), 0.0, INF, FLT_LINE)
				_line(PackedVector3Array([objJunction.vc3At + vc3Way * fltFrom - vc3Left * 0.8, objJunction.vc3At + vc3Way * fltFrom + vc3Left * 0.8]), 0.0, INF, FLT_LINE)
				for intStripe: int in 3:
					var fltAt: float = fltFrom + 1.6 + float(intStripe) * 2.0
					var fltHalf: float = 0.8 * (objJunction.fltTurn - fltAt) / (objJunction.fltTurn - fltFrom) - 0.1
					_line(PackedVector3Array([objJunction.vc3At + vc3Way * (fltAt + fltHalf) - vc3Left * fltHalf, objJunction.vc3At + vc3Way * (fltAt - fltHalf) + vc3Left * fltHalf]), 0.0, INF, 0.2)
			elif objJunction.fltTurn - fltFrom > 0.8:
				_line(PackedVector3Array([objJunction.vc3At + vc3Way * fltFrom, objJunction.vc3At + vc3Way * objJunction.fltTurn]), 0.0, INF, FLT_LINE)
	if bolStrip:
		for fltWay: float in [-1.0, 1.0]:
			var fltEnd: float = _strip_end(objJunction, objNet, fltWay, RoadWidths.FLT_ROUND_ENDS)
			var fltNear: float = objJunction.fltGiveWay + 1.2
			for fltSide: float in [-1.0, 1.0]:
				_dashes_beside(objJunction, objNet, minf(fltNear * fltWay, fltEnd * fltWay), maxf(fltNear * fltWay, fltEnd * fltWay), fltSide)
			var fltPast: float = RoadWidths.VC2_ROUND_ISLAND.y + 1.0
			_stripes(objJunction, objNet, minf(fltPast * fltWay, fltEnd * fltWay), maxf(fltPast * fltWay, fltEnd * fltWay))
	if bolLarge:
		_ring_lanes(objJunction)
		return
	for intTurn: int in 20:
		_solid(objJunction.vc3At, objJunction.vc3At + _out(float(intTurn) * TAU / 20.0) * RoadJunction.FLT_PAINTED_MIDDLE, objJunction.vc3At + _out(float(intTurn + 1) * TAU / 20.0) * RoadJunction.FLT_PAINTED_MIDDLE)
	for intArrow: int in 3:
		var vc3Arc: PackedVector3Array = PackedVector3Array()
		var fltFirst: float = objJunction.way_out(0).angle() + float(intArrow) * TAU / 3.0
		for intStep: int in 7:
			vc3Arc.append(objJunction.vc3At + _out(fltFirst + float(intStep) * 0.13) * (RoadJunction.FLT_PAINTED_MIDDLE + 1.5))
		_line(vc3Arc, 0.0, INF, 0.16)
		_head(vc3Arc[-1] - (vc3Arc[-1] - vc3Arc[-2]) * 0.2, (vc3Arc[-1] - vc3Arc[-2]).normalized(), 0.45, 1.1)


## The lines between the lanes that go round a large roundabout.
func _ring_lanes(objJunction: RoadJunction) -> void:
	for intLine: int in range(1, objJunction.intRing):
		var fltFar: float = objJunction.fltSize - RoadJunction.FLT_IN_TO_MIDDLE * float(intLine) / float(objJunction.intRing)
		var intDashes: int = roundi(TAU * fltFar / FLT_RING_EVERY)
		for intDash: int in intDashes:
			var vc3Arc: PackedVector3Array = PackedVector3Array()
			for intStep: int in 4:
				vc3Arc.append(objJunction.vc3At + _out((float(intDash) + float(intStep) / 3.0 * VC2_LANE_DASH.x / FLT_RING_EVERY) * TAU / float(intDashes)) * fltFar)
			_line(vc3Arc, 0.0, INF, FLT_LINE)


## A road into a large roundabout and out of it: the lines past its island, those between the lanes, from where it
## begins to widen, and the arrows.
func _way_in(objJunction: RoadJunction, objNet: RoadNet, intEnd: int) -> void:
	var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
	var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
	var vc2Way: Vector2 = objRoad.vc2Ways[0 if bool(dicEnd.start) else 1]
	var fltFrom: float = objJunction.fltTurn + vc2Way.y # Where the road is an ordinary one again.
	var fltNear: float = objJunction.fltSize + 1.5
	if objJunction.fltReserves[intEnd] <= 0.0:
		# Two lines that part before the island, with stripes between them.
		for bolIn: bool in [true, false]:
			var vc3Line: PackedVector3Array = PackedVector3Array()
			var fltAway: float = fltFrom
			while fltAway > objJunction.fltSize + 3.5:
				vc3Line.append(_on_way(objJunction, objNet, intEnd, fltAway, _lane_sides(objJunction, objNet, intEnd, bolIn, fltAway).x * (1.0 if bolIn else -1.0)))
				fltAway -= 3.0
			_line(vc3Line, 0.0, INF, FLT_LINE)
		var fltStripe: float = objJunction.island_end() + 2.0
		while fltStripe < fltFrom:
			var vc2Across: Vector2 = Vector2(_lane_sides(objJunction, objNet, intEnd, true, fltStripe).x, -_lane_sides(objJunction, objNet, intEnd, false, fltStripe).x)
			var fltHalf: float = (vc2Across.x - vc2Across.y) * 0.5 - 0.12
			if fltHalf < 0.15:
				break
			var fltMiddle: float = (vc2Across.x + vc2Across.y) * 0.5
			_line(PackedVector3Array([_on_way(objJunction, objNet, intEnd, fltStripe + fltHalf, fltMiddle - fltHalf), _on_way(objJunction, objNet, intEnd, fltStripe - fltHalf, fltMiddle + fltHalf)]), 0.0, INF, 0.2)
			fltStripe += 3.2
	for bolIn: bool in [true, false]:
		var intLanes: int = objJunction.vc2iLanes[intEnd].x if bolIn else objJunction.vc2iLanes[intEnd].y
		var fltBegins: float = fltNear # Where there is room for all of them.
		while fltBegins < fltFrom:
			var vc2Sides: Vector2 = _lane_sides(objJunction, objNet, intEnd, bolIn, fltBegins + 1.0)
			if (vc2Sides.y - vc2Sides.x) / float(intLanes) < FLT_LEAST_LANE:
				break
			fltBegins += 1.0
		for intLine: int in range(1, intLanes):
			var vc3Line: PackedVector3Array = PackedVector3Array()
			var fltAway: float = minf(fltBegins, fltFrom)
			while fltAway > fltNear + 0.1:
				vc3Line.append(_in_lane(objJunction, objNet, intEnd, bolIn, fltAway, float(intLine) / float(intLanes)))
				fltAway -= 3.0
			vc3Line.append(_in_lane(objJunction, objNet, intEnd, bolIn, fltNear, float(intLine) / float(intLanes)))
			if vc3Line.size() > 2:
				_lane_dashes(vc3Line, objJunction.bolBuiltUp)
		if not bolIn or intLanes < 2:
			continue
		var strArrows: PackedStringArray = objJunction.arrows(intEnd)
		for intRow: int in INT_ARROW_ROWS:
			var fltAway: float = objJunction.fltSize + VC2_ARROWS.x + float(intRow) * VC2_ARROWS.y
			if fltAway > fltBegins - 2.0:
				break
			for intLane: int in intLanes:
				var vc3Tail: Vector3 = _in_lane(objJunction, objNet, intEnd, true, fltAway, (float(intLane) + 0.5) / float(intLanes))
				var vc3Tip: Vector3 = _in_lane(objJunction, objNet, intEnd, true, fltAway - 4.0, (float(intLane) + 0.5) / float(intLanes))
				_lane_arrow(vc3Tail, (vc3Tip - vc3Tail).normalized(), strArrows[intLanes - 1 - intLane]) # (Counted from the island, the arrows from the kerb.)


## Where the lanes on one side of a road at a large roundabout are, this far from its middle: from x to y metres from the
## middle of the road, x at the island or at the line between the two ways, y at the kerb.
func _lane_sides(objJunction: RoadJunction, objNet: RoadNet, intEnd: int, bolIn: bool, fltAway: float) -> Vector2:
	var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
	var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
	var fltMouth: float = objJunction.mouth(intEnd)
	var fltGrass: float = objJunction.fltReserves[intEnd]
	# With more lanes one way than the other the line between them is not in the middle.
	var vc2iLanes: Vector2i = objJunction.vc2iLanes[intEnd]
	var vc2Way: Vector2 = objRoad.vc2Ways[0 if bool(dicEnd.start) else 1]
	var fltOver: float = float(vc2iLanes.y - vc2iLanes.x) * RoadWidths.FLT_WAY_LANE * 0.5 * RoadWidths.way_share(vc2Way, fltAway - objJunction.fltTurn) * (1.0 if bolIn else -1.0)
	if fltAway >= fltMouth:
		return Vector2(fltOver if fltGrass <= 0.0 else fltGrass, objRoad.half(fltAway if bool(dicEnd.start) else objRoad.length() - fltAway))
	var fltShare: float = clampf((fltMouth - fltAway) / maxf(fltMouth - objJunction.island_end(), 0.1), 0.0, 1.0)
	return Vector2(lerpf(fltOver, FLT_BY_ISLAND, fltShare) if fltGrass <= 0.0 else lerpf(fltGrass, 0.85, fltShare), objJunction.edge_at(intEnd, bolIn, fltAway))


## A place on a road at a large roundabout, this far from its middle and so far left of the road's middle as one rides in.
func _on_way(objJunction: RoadJunction, objNet: RoadNet, intEnd: int, fltAway: float, fltLeft: float) -> Vector3:
	var vc2Way: Vector2 = objJunction.way_out(intEnd)
	if fltAway < objJunction.mouth(intEnd):
		return objJunction.vc3At + Vector3(vc2Way.x, 0.0, vc2Way.y) * fltAway + Vector3(-vc2Way.y, 0.0, vc2Way.x) * fltLeft
	var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
	var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
	var fltAlong: float = fltAway if bool(dicEnd.start) else objRoad.length() - fltAway
	var vc3Along: Vector3 = objRoad.at(fltAlong + objRoad.fltStep) - objRoad.at(fltAlong - objRoad.fltStep)
	var vc3Right: Vector3 = objRoad.swing(Vector3(-vc3Along.z, 0.0, vc3Along.x).normalized(), fltAlong)
	return objRoad.at(fltAlong) + vc3Right * fltLeft * (1.0 if bool(dicEnd.start) else -1.0)


## The same in its lanes on one side: fltShare is 0 beside the island and 1 at the kerb.
func _in_lane(objJunction: RoadJunction, objNet: RoadNet, intEnd: int, bolIn: bool, fltAway: float, fltShare: float) -> Vector3:
	var vc2Sides: Vector2 = _lane_sides(objJunction, objNet, intEnd, bolIn, fltAway)
	return _on_way(objJunction, objNet, intEnd, fltAway, lerpf(vc2Sides.x, vc2Sides.y, fltShare) * (1.0 if bolIn else -1.0))


## An arrow 4 m long that points ahead (A), left (L), right (R), or more than one of these.
func _lane_arrow(vc3From: Vector3, vc3Way: Vector3, strWays: String) -> void:
	var vc3Right: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x)
	var bolAhead: bool = strWays.contains("A")
	if bolAhead:
		_line(PackedVector3Array([vc3From, vc3From + vc3Way * 2.8]), 0.0, INF, 0.16)
		_head(vc3From + vc3Way * 2.7, vc3Way, 0.42, 1.3)
	for strWay: String in ["L", "R"]:
		if not strWays.contains(strWay):
			continue
		var vc3Side: Vector3 = vc3Right * (1.0 if strWay == "R" else -1.0)
		var vc3Foot: Vector3 = vc3From if bolAhead or strWays.length() > 1 else vc3From - vc3Side * 0.35
		var fltBend: float = 1.0 if bolAhead else 2.6
		_line(PackedVector3Array([vc3Foot if not bolAhead else vc3Foot + vc3Way * (fltBend - 0.3), vc3Foot + vc3Way * fltBend, vc3Foot + vc3Way * (fltBend + 0.4) + vc3Side * 0.35]), 0.0, INF, 0.16)
		_head(vc3Foot + vc3Way * (fltBend + 0.35) + vc3Side * 0.25, vc3Side, 0.75 if not bolAhead else 0.6, 0.75)


static func _out(fltAngle: float) -> Vector3:
	return Vector3(cos(fltAngle), 0.0, sin(fltAngle))


## Two rows of marks across the half that comes up to a roundabout.
func _give_way_round(objJunction: RoadJunction, intEnd: int) -> void:
	var fltFirst: float = objJunction.way_out(intEnd).angle()
	for intRow: int in 2:
		var fltFar: float = objJunction.fltGiveWay + (FLT_ROW_ONE if intRow == 0 else FLT_ROW_TWO) + 0.1
		var vc3Arc: PackedVector3Array = PackedVector3Array()
		for intStep: int in 25: # On to the left, as one comes up to it.
			var vc3At: Vector3 = objJunction.vc3At + _out(fltFirst + float(intStep) * 0.75 / fltFar) * fltFar
			if intStep > 0 and (objJunction.surface(vc3At.x, vc3At.z) != RoadJunction.Surface.TARMAC or absf(float(intStep) * 0.75) > (13.5 if objJunction.intRound == RoadJunction.Round.LARGE else 6.5)):
				break
			vc3Arc.append(vc3At)
		var fltAt: float = 0.3
		while fltAt < length(vc3Arc) - 0.2:
			_line(vc3Arc, fltAt, fltAt + FLT_MARK, FLT_GIVE_WAY)
			fltAt += FLT_MARK + FLT_MARK_GAP


## A road up to traffic lights: a thick line across the half that comes in, and a whole line down the middle from there on.
func _stop_line(objJunction: RoadJunction, intEnd: int) -> void:
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	var vc3Way: Vector3 = Vector3(vc2Out.x, 0.0, vc2Out.y)
	var vc3Left: Vector3 = Vector3(-vc2Out.y, 0.0, vc2Out.x)
	var fltStop: float = objJunction.objLights.fltStops[intEnd]
	var fltReserve: float = objJunction.fltReserves[intEnd]
	var vc3Stop: Vector3 = objJunction.vc3At + vc3Way * fltStop
	_line(PackedVector3Array([vc3Stop + vc3Left * (fltReserve + 0.05), vc3Stop + vc3Left * (objJunction.objLights.fltKerbs[intEnd] - 0.5)]), 0.0, INF, RoadLights.FLT_STOP_LINE)
	if objJunction.fltHalves[intEnd] < RoadNet.FLT_HALF_WIDTH - 0.5: # A small lane has no lines of its own.
		return
	if objJunction.objLights.fltZebras[intEnd] > 0.0:
		_zebra(objJunction, intEnd)
	var fltLong: float = objJunction.mouth(intEnd) - fltStop
	if fltReserve <= 0.0:
		_line(PackedVector3Array([vc3Stop, vc3Stop + vc3Way * fltLong]), 0.0, INF, FLT_LINE)
		return
	# From where the grass between its two sides ends: lines on from its kerbs, with stripes between them, and the lines
	# between the lanes.
	for fltSide: float in [-1.0, 1.0]:
		var vc3Edge: Vector3 = vc3Stop + vc3Left * fltReserve * fltSide
		_line(PackedVector3Array([vc3Edge, vc3Edge + vc3Way * fltLong]), 0.0, INF, FLT_LINE)
		var vc3Lane: Vector3 = vc3Stop + vc3Left * (fltReserve + RoadWidths.FLT_SIDE * 0.5) * fltSide
		_line(PackedVector3Array([vc3Lane, vc3Lane + vc3Way * fltLong]), 0.0, INF, FLT_LINE)
	var fltHalf: float = fltReserve - 0.2
	var fltSlant: float = minf(fltHalf, 1.2)
	var fltAt: float = fltSlant + 0.4
	while fltAt + fltSlant < fltLong and fltHalf > 0.15:
		_line(PackedVector3Array([vc3Stop + vc3Way * (fltAt + fltSlant) - vc3Left * fltHalf, vc3Stop + vc3Way * (fltAt - fltSlant) + vc3Left * fltHalf]), 0.0, INF, 0.2)
		fltAt += 2.6


## White bars right across the road, for those on foot.
func _zebra(objJunction: RoadJunction, intEnd: int) -> void:
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	var vc3Way: Vector3 = Vector3(vc2Out.x, 0.0, vc2Out.y)
	var vc3Left: Vector3 = Vector3(-vc2Out.y, 0.0, vc2Out.x)
	var vc3Middle: Vector3 = objJunction.vc3At + vc3Way * objJunction.objLights.fltZebras[intEnd]
	var intBars: int = floori((objJunction.fltHalves[intEnd] + 3.0) / (CityLook.FLT_ZEBRA_BAR * 2.0))
	for intBar: int in range(-intBars, intBars + 1):
		var fltAcross: float = float(intBar) * CityLook.FLT_ZEBRA_BAR * 2.0
		var vc3At: Vector3 = vc3Middle + vc3Left * (fltAcross + 0.5 * signf(fltAcross))
		if absf(fltAcross) >= objJunction.fltReserves[intEnd] and objJunction.surface(vc3At.x, vc3At.z) == RoadJunction.Surface.TARMAC:
			vc3At = vc3Middle + vc3Left * fltAcross
			_line(PackedVector3Array([vc3At - vc3Way * CityLook.FLT_ZEBRA * 0.5, vc3At + vc3Way * CityLook.FLT_ZEBRA * 0.5]), 0.0, INF, CityLook.FLT_ZEBRA_BAR)


## The bars of the famous crossing's other ways over: straight through the middle, from one corner to that opposite.
func _scramble(objJunction: RoadJunction) -> void:
	var vc3Corners: PackedVector3Array = PackedVector3Array()
	for intEnd: int in objJunction.arrEnds.size():
		var vc3Edge: PackedVector3Array = objJunction.edge(intEnd, objJunction.next(intEnd), 0.0)
		vc3Corners.append(vc3Edge[vc3Edge.size() >> 1])
	var fltHalf: float = CityLook.FLT_SCRAMBLE * 0.5
	for intWay: int in vc3Corners.size() >> 1:
		var vc3From: Vector3 = vc3Corners[intWay]
		var vc3To: Vector3 = vc3Corners[intWay + (vc3Corners.size() >> 1)]
		var vc3On: Vector3 = (vc3To - vc3From).normalized()
		var vc3Side: Vector3 = vc3On.cross(Vector3.UP) * fltHalf
		var fltAt: float = CityLook.FLT_ZEBRA_BAR * 2.0
		while fltAt < vc3From.distance_to(vc3To) - CityLook.FLT_ZEBRA_BAR:
			var vc3At: Vector3 = vc3From + vc3On * fltAt
			fltAt += CityLook.FLT_ZEBRA_BAR * 2.0
			if intWay > 0 and Geometry2D.get_closest_point_to_segment(Vector2(vc3At.x, vc3At.z), Vector2(vc3Corners[0].x, vc3Corners[0].z), Vector2(vc3Corners[vc3Corners.size() >> 1].x, vc3Corners[vc3Corners.size() >> 1].z)).distance_to(Vector2(vc3At.x, vc3At.z)) < fltHalf * 1.7:
				continue # The first one has its bars there.
			_line(PackedVector3Array([vc3At - vc3Side, vc3At + vc3Side]), 0.0, INF, CityLook.FLT_ZEBRA_BAR)


## A side road's end in a big city: a thick line across the half that comes up to the main road, and the word for stop
## written before it, as they do in Japan.
func _stop_here(objJunction: RoadJunction, intEnd: int) -> void:
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	var vc3Way: Vector3 = Vector3(vc2Out.x, 0.0, vc2Out.y)
	var vc3Left: Vector3 = Vector3(-vc2Out.y, 0.0, vc2Out.x)
	var fltStop: float = minf(RoadLights._stop_at(objJunction, intEnd), objJunction.mouth(intEnd) - 0.6)
	var vc3Stop: Vector3 = objJunction.vc3At + vc3Way * fltStop
	var fltHalf: float = objJunction.fltHalves[intEnd]
	_line(PackedVector3Array([vc3Stop + vc3Left * (objJunction.fltReserves[intEnd] + 0.05), vc3Stop + vc3Left * (fltHalf - 0.4)]), 0.0, INF, 0.45)
	if fltHalf < RoadNet.FLT_HALF_WIDTH - 0.5 or objJunction.mouth(intEnd) - fltStop < 6.5:
		return
	# Upright, as read by those who come up to it: its foot nearer to them.
	var vc3Foot: Vector3 = vc3Stop + vc3Way * 6.3 + vc3Left * fltHalf * 0.5 - _vc3Middle
	var recCell: Rect2 = CityLook.upright(CityLook.INT_STOP)
	var vc3Corners: PackedVector3Array = PackedVector3Array([vc3Foot + vc3Left, vc3Foot - vc3Left, vc3Foot - vc3Left - vc3Way * 5.0, vc3Foot + vc3Left - vc3Way * 5.0])
	var vc2Corners: PackedVector2Array = PackedVector2Array([recCell.position, Vector2(recCell.end.x, recCell.position.y), recCell.end, Vector2(recCell.position.x, recCell.end.y)])
	for intCorner: int in [0, 2, 1, 0, 3, 2]:
		_vc3Vertices.append(vc3Corners[intCorner])
		_vc2Uvs.append(vc2Corners[intCorner])
		_vc2Halves.append(Vector2.ONE)
		_colPaints.append(Color(1.0, 0.0, 0.0))


## A side road's end: two rows of marks across the half that comes up to the main road, a thin one across
## the other, a whole line down the middle, and the triangle.
func _give_way(objJunction: RoadJunction, intEnd: int) -> void:
	var intCount: int = objJunction.arrEnds.size()
	var intBefore: int = (intEnd + intCount - 1) % intCount
	var intAfter: int = objJunction.next(intEnd)
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	# Riding up to the junction, so along -vc2Out, the left is here:
	var vc2Left: Vector2 = Vector2(-vc2Out.y, vc2Out.x)
	var fltMouth: float = 0.0
	for intRow: int in 3:
		var fltOut: float = [FLT_ROW_ONE, FLT_ROW_TWO, FLT_LINE * 0.5][intRow]
		var vc3Edge: PackedVector3Array = objJunction.edge(intBefore, intAfter, fltOut, 96)
		var fltCross: float = _crossing(vc3Edge, objJunction.vc3At, vc2Out)
		var vc3Cross: Vector3 = along(vc3Edge, fltCross)
		if intRow == 0:
			fltMouth = Vector2(vc3Cross.x - objJunction.vc3At.x, vc3Cross.z - objJunction.vc3At.z).dot(vc2Out)
		var vc3On: Vector3 = along(vc3Edge, fltCross + 0.5) - vc3Cross
		var fltTurn: float = signf(Vector2(vc3On.x, vc3On.z).dot(vc2Left)) * (1.0 if intRow < 2 else -1.0)
		var fltFrom: float = 0.0 if intRow < 2 else FLT_MARK_GAP
		while true:
			var fltA: float = fltCross + fltFrom * fltTurn
			var fltB: float = fltCross + (fltFrom + FLT_MARK) * fltTurn
			var vc3End: Vector3 = along(vc3Edge, fltB)
			if fltFrom > 20.0 or objJunction.surface(vc3End.x, vc3End.z) != RoadJunction.Surface.TARMAC or not _is_nearest(objJunction, intEnd, vc3End):
				break
			_line(vc3Edge, minf(fltA, fltB), maxf(fltA, fltB), FLT_GIVE_WAY if intRow < 2 else FLT_LINE)
			fltFrom += FLT_MARK + FLT_MARK_GAP
	var vc3Way: Vector3 = Vector3(vc2Out.x, 0.0, vc2Out.y)
	var vc3Mouth: Vector3 = objJunction.vc3At + vc3Way * fltMouth
	var fltDash: float = 4.0 if objJunction.bolBuiltUp else 6.0
	var vc3Straight: PackedVector3Array = PackedVector3Array([vc3Mouth, objJunction.vc3At + vc3Way * objJunction.fltTurn])
	if objJunction.fltHalves[intEnd] < RoadNet.FLT_HALF_WIDTH - 0.5: # A small lane has no lines of its own.
		return
	if objJunction.fltReserves[intEnd] > 0.0: # Its two sides end here: a line between their lanes.
		for fltSide: float in [-1.0, 1.0]:
			var vc3Lane: Vector3 = Vector3(vc2Left.x, 0.0, vc2Left.y) * (objJunction.fltReserves[intEnd] + RoadWidths.FLT_SIDE * 0.5) * fltSide
			_lane_dashes(PackedVector3Array([vc3Mouth + vc3Lane, objJunction.vc3At + vc3Way * objJunction.fltTurn + vc3Lane]), objJunction.bolBuiltUp)
		return
	_line(vc3Straight, 0.0, fltDash, FLT_LINE)
	var fltDashAt: float = fltDash * 1.5
	while fltDashAt < objJunction.fltTurn - fltMouth - 1.0:
		_line(vc3Straight, fltDashAt, fltDashAt + fltDash, FLT_LINE)
		fltDashAt += fltDash * 1.5
	if fltMouth + FLT_TRIANGLE + 3.6 > objJunction.fltTurn + 0.5 and objJunction.dicNode.has("street"): # Past the level part.
		return
	# The triangle: 3.75 m long and 1.25 m wide, its base towards the main road.
	var vc3Left: Vector3 = Vector3(vc2Left.x, 0.0, vc2Left.y)
	var vc3Base: Vector3 = vc3Mouth + vc3Way * FLT_TRIANGLE + vc3Left * (RoadNet.FLT_HALF_WIDTH * 0.5)
	var vc3Tip: Vector3 = vc3Base + vc3Way * 3.6
	_line(PackedVector3Array([vc3Base - vc3Left * 0.625 + vc3Way * 0.2, vc3Base + vc3Left * 0.625 + vc3Way * 0.2]), 0.0, INF, 0.4)
	for fltSide: float in [-1.0, 1.0]:
		_line(PackedVector3Array([vc3Base + vc3Left * fltSide * 0.545, vc3Tip + vc3Left * fltSide * 0.04]), 0.0, INF, 0.15)


## Is this place on this side road's part of the junction, not on that of another one beside it?
static func _is_nearest(objJunction: RoadJunction, intEnd: int, vc3At: Vector3) -> bool:
	var vc2Way: Vector2 = Vector2(vc3At.x - objJunction.vc3At.x, vc3At.z - objJunction.vc3At.z)
	for intOther: int in objJunction.arrEnds.size():
		if intOther != intEnd and objJunction.gives_way(intOther) and vc2Way.dot(objJunction.way_out(intOther)) > vc2Way.dot(objJunction.way_out(intEnd)):
			return false
	return true


## How far along a line it crosses the middle of a road going this way out of the junction.
static func _crossing(vc3Line: PackedVector3Array, vc3At: Vector3, vc2Out: Vector2) -> float:
	var fltDone: float = 0.0
	for intPoint: int in vc3Line.size() - 1:
		var vc2A: Vector2 = Vector2(vc3Line[intPoint].x - vc3At.x, vc3Line[intPoint].z - vc3At.z)
		var vc2B: Vector2 = Vector2(vc3Line[intPoint + 1].x - vc3At.x, vc3Line[intPoint + 1].z - vc3At.z)
		var fltA: float = vc2Out.cross(vc2A)
		var fltB: float = vc2Out.cross(vc2B)
		if fltA * fltB <= 0.0 and (vc2A + vc2B).dot(vc2Out) > -12.0:
			return fltDone + vc2A.distance_to(vc2B) * absf(fltA) / maxf(absf(fltA) + absf(fltB), 0.0001)
		fltDone += vc2A.distance_to(vc2B)
	return fltDone * 0.5


static func length(vc3Line: PackedVector3Array) -> float:
	var fltLong: float = 0.0
	for intPoint: int in vc3Line.size() - 1:
		fltLong += vc3Line[intPoint].distance_to(vc3Line[intPoint + 1])
	return fltLong


static func along(vc3Line: PackedVector3Array, fltAt: float) -> Vector3:
	var fltLeft: float = maxf(fltAt, 0.0)
	for intPoint: int in vc3Line.size() - 1:
		var fltPart: float = vc3Line[intPoint].distance_to(vc3Line[intPoint + 1])
		if fltLeft <= fltPart:
			return vc3Line[intPoint].lerp(vc3Line[intPoint + 1], fltLeft / maxf(fltPart, 0.0001))
		fltLeft -= fltPart
	return vc3Line[-1]


## Paints along a line from one distance to another. It is made a little bigger than the paint, so the
## shader can soften its edges: UV is the place from the paint's middle, UV2 half its size.
func _line(vc3Line: PackedVector3Array, fltFrom: float, fltTo: float, fltThick: float) -> void:
	var fltEnd: float = minf(fltTo, length(vc3Line))
	var fltHalf: float = (fltEnd - fltFrom) * 0.5
	if fltHalf <= 0.0:
		return
	var fltMore: float = 0.06
	var fltWide: float = fltThick * 0.5 + fltMore
	var fltStops: PackedFloat32Array = PackedFloat32Array([fltFrom])
	var fltDone: float = 0.0
	for intPoint: int in vc3Line.size() - 1:
		fltDone += vc3Line[intPoint].distance_to(vc3Line[intPoint + 1])
		if fltDone > fltFrom + 0.05 and fltDone < fltEnd - 0.05:
			fltStops.append(fltDone)
	fltStops.append(fltEnd)
	var vc3Rows: PackedVector3Array = PackedVector3Array()
	var vc2Rows: PackedVector2Array = PackedVector2Array()
	for intStop: int in fltStops.size():
		var fltAt: float = fltStops[intStop]
		var vc3Way: Vector3 = along(vc3Line, fltAt + 0.02) - along(vc3Line, fltAt - 0.02)
		vc3Way = Vector3(vc3Way.x, 0.0, vc3Way.z).normalized()
		var fltPast: float = -fltMore if intStop == 0 else (fltMore if intStop == fltStops.size() - 1 else 0.0)
		var vc3Here: Vector3 = along(vc3Line, fltAt) + vc3Way * fltPast - _vc3Middle
		var vc3Right: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * fltWide
		vc3Rows.append_array([vc3Here - vc3Right, vc3Here + vc3Right])
		vc2Rows.append_array([Vector2(-fltWide, fltAt + fltPast - fltFrom - fltHalf), Vector2(fltWide, fltAt + fltPast - fltFrom - fltHalf)])
	for intStop: int in fltStops.size() - 1:
		var intA: int = intStop * 2
		for intCorner: int in [intA, intA + 2, intA + 1, intA + 1, intA + 2, intA + 3]:
			_vc3Vertices.append(vc3Rows[intCorner])
			_vc2Uvs.append(vc2Rows[intCorner])
			_vc2Halves.append(Vector2(fltThick * 0.5, fltHalf))
			_colPaints.append(_colPaint)
