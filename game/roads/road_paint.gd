class_name RoadPaint
extends RefCounted
## Which lines are painted where, after the UK's rules (Traffic Signs Manual, chapters 3 and 5): along
## each road, the middle line by how far ahead a rider can see, and at each junction the give way lines
## of the side roads and the lines of the main road going past.
##
## Drop it in: you don't; RoadView asks it. Yellow lines along the edges go wherever people live.

## The middle line: dashes, longer dashes before a hazard, or two whole lines that nobody may cross.
enum Middle { DASHES, WARNING, DOUBLE }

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
func build(objJunction: RoadJunction) -> Array:
	_vc3Middle = objJunction.vc3At
	for intEnd: int in objJunction.arrEnds.size():
		var intNext: int = objJunction.next(intEnd)
		if objJunction.bolBuiltUp:
			_colPaint = Color.BLACK # Yellow, to the shader.
			_line(objJunction.edge(intEnd, intNext, -VC2_YELLOW.x), 0.0, INF, FLT_YELLOW)
			_line(objJunction.edge(intEnd, intNext, -VC2_YELLOW.y), 0.0, INF, FLT_YELLOW)
			_colPaint = Color.WHITE
		else:
			_line(objJunction.edge(intEnd, intNext, -FLT_EDGE), 0.0, INF, 0.12)
		if objJunction.gives_way(intEnd):
			_give_way(objJunction, intEnd)
	_main_road(objJunction)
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
	var vc3Line: PackedVector3Array = objJunction.edge(objJunction.intMainA, objJunction.intMainB, -RoadNet.FLT_HALF_WIDTH, 48)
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
	_line(vc3Straight, 0.0, fltDash, FLT_LINE)
	var fltDashAt: float = fltDash * 1.5
	while fltDashAt < objJunction.fltTurn - fltMouth - 1.0:
		_line(vc3Straight, fltDashAt, fltDashAt + fltDash, FLT_LINE)
		fltDashAt += fltDash * 1.5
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
