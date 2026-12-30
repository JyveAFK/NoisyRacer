class_name RoadSideMesh
extends RefCounted
## Builds the shapes for a piece of roadside from its RoadSides parts: strips pulled along the road
## (paths, banks, hedges, walls), and posts, rails, gates, lamps, rocks and gorse. All in one mesh with
## one material: COLOR.r says what each face is made of (Stuff), read by game/shaders/road_side.gdshader.
## From RENDER on, the rest of COLOR is a colour of its own; on a KERB, white means painted black and white. Houses and signs are added by RoadPlaceMesh.
##
## Drop it in: you don't; RoadSideView calls build() on worker threads. It only reads the roads.

enum Stuff { GRASS, KERB, PATH, LEAVES, STONE, ROCK, METAL, WOOD, BLADES, GORSE, LAMP, TWIGS, RENDER, FACADE, ROOF, ARROWS, FLOWERS, GRAVEL, PAVING, BRICK,
	TOWER, BALCONIES, END_WALL, SIGN, SHOP, GLOW, CLADDING, TUNNEL, LIT, SASH, OLD_FRONT, RAILINGS }

## A field gate about this often in hedges, walls and fences, and how wide it is (m).
const FLT_GATE_EVERY: float = 280.0
const FLT_GATE: float = 4.4

## A rail of the barrier in the middle of a dual carriageway, from its foot up its folded front and down its back:
## metres towards the road, and up. And its colour, galvanised steel.
const ARR_RAIL: Array[Vector2] = [Vector2(-0.01, 0.46), Vector2(0.06, 0.51), Vector2(0.06, 0.56), Vector2(0.0, 0.62), Vector2(0.06, 0.68), Vector2(0.06, 0.73), Vector2(-0.01, 0.78), Vector2(-0.01, 0.46)]
const COL_CITY_RAIL: Color = Color(0.86, 0.87, 0.86)
const COL_RAIL: Color = Color(0.52, 0.54, 0.55)

var vc3Middle: Vector3 = Vector3.ZERO           # world position of the mesh
var _objRoad: RoadLine
## The colour of what is built next, for the kinds of Stuff that have one of their own.
var _colTint: Color = Color.BLACK
var _vc3Vertices: PackedVector3Array = PackedVector3Array()
var _vc3Normals: PackedVector3Array = PackedVector3Array()
var _vc2Uvs: PackedVector2Array = PackedVector2Array()
var _colStuff: PackedColorArray = PackedColorArray()


## The mesh's arrays for these parts between two distances along the road; empty if there is nothing.
func build(objRoad: RoadLine, arrRuns: Array[RoadSides.Run], fltFrom: float, fltTo: float) -> Array:
	_objRoad = objRoad
	vc3Middle = objRoad.at((fltFrom + fltTo) * 0.5).round()
	fltFrom = maxf(fltFrom, 0.0)
	fltTo = minf(fltTo, objRoad.length()) # (A part may go on past the end, into the next length of road.)
	for objRun: RoadSides.Run in arrRuns:
		var fltA: float = maxf(fltFrom, objRun.fltFrom)
		var fltB: float = minf(fltTo, objRun.fltTo)
		if fltB - fltA < 0.5:
			continue
		match objRun.intPart:
			RoadSides.Part.PATH:
				_path(objRun, fltA, fltB)
			RoadSides.Part.BANK:
				_bank(objRun, fltA, fltB)
			RoadSides.Part.HEDGE:
				_hedge(objRun, fltA, fltB)
			RoadSides.Part.WALL:
				_wall(objRun, fltA, fltB)
			RoadSides.Part.ROCKS:
				_rocks(objRun, fltA, fltB)
			RoadSides.Part.RAILING:
				_railing(objRun, fltA, fltB)
			RoadSides.Part.FENCE:
				_fence(objRun, fltA, fltB)
			RoadSides.Part.LAMPS:
				_lamps(objRun, fltA, fltB)
			RoadSides.Part.GRAVEL:
				_gravel(objRun, fltA, fltB)
			RoadSides.Part.PIT:
				_pit(objRun, fltA, fltB)
			RoadSides.Part.KERBS:
				_track_kerb(objRun, fltA, fltB)
			RoadSides.Part.BARRIER:
				_barrier(objRun, fltA, fltB)
			RoadSides.Part.PIT_WALL:
				_pit_wall(objRun, fltA, fltB)
	for intPart: int in objRoad.vc2Reserves.size():
		_reserve(maxf(fltFrom, objRoad.vc2Reserves[intPart].x), minf(fltTo, objRoad.vc2Reserves[intPart].y), objRoad.vc2Reserves[intPart], objRoad.intNoses[intPart])
	if objRoad.fltEndPath > 0.0 and fltTo > objRoad.length() - 0.01:
		_end_path(objRoad.fltEndPath)
	_extras(fltFrom, fltTo)
	return _arrays()


## For RoadPlaceMesh: more to build between these two distances.
func _extras(_fltFrom: float, _fltTo: float) -> void:
	pass


func _arrays() -> Array:
	if _vc3Vertices.is_empty():
		return []
	var arrMesh: Array = []
	arrMesh.resize(Mesh.ARRAY_MAX)
	arrMesh[Mesh.ARRAY_VERTEX] = _vc3Vertices
	arrMesh[Mesh.ARRAY_NORMAL] = _vc3Normals
	arrMesh[Mesh.ARRAY_TEX_UV] = _vc2Uvs
	arrMesh[Mesh.ARRAY_COLOR] = _colStuff
	return arrMesh


# ---------------------------------------------------------------- the parts

func _path(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltAt: float = fltA
	for vc2Painted: Vector2 in objRun.vc2Painted:
		var fltFrom: float = maxf(vc2Painted.x, fltAt)
		var fltTo: float = minf(vc2Painted.y, fltB)
		if fltTo - fltFrom < 0.5:
			continue
		if fltFrom - fltAt > 0.01:
			_kerb_and_path(objRun, fltAt, fltFrom, false)
		_kerb_and_path(objRun, fltFrom, fltTo, true)
		fltAt = fltTo
	if fltB - fltAt > 0.01:
		_kerb_and_path(objRun, fltAt, fltB, false)


## The colour of a kerb says whether it is painted black and white.
func _kerb_and_path(objRun: RoadSides.Run, fltA: float, fltB: float, bolPainted: bool) -> void:
	var fltHigh: float = objRun.fltHigh
	var fltTop: float = RoadJunction.FLT_KERB if bolPainted else 0.16
	_colTint = Color.WHITE if bolPainted else Color.BLACK
	_strip(objRun, fltA, fltB, [[0.0, -0.2], [0.02, fltHigh], [fltTop, fltHigh]], Stuff.KERB, 0.0, 0.0)
	_colTint = Color.BLACK
	_strip(objRun, fltA, fltB, [[fltTop, fltHigh], [objRun.fltWide, fltHigh], [objRun.fltWide + 0.05, -0.3]], Stuff.PATH, 0.0, 0.0)


## The grass in the middle of a dual carriageway, with a kerb round it, between two distances along vc2Part, all of it.
func _reserve(fltA: float, fltB: float, vc2Part: Vector2, intNoses: int) -> void:
	if fltB - fltA < 0.01:
		return
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep)
	for intEnd: int in 2: # Closer together round its ends.
		if intNoses & (intEnd + 1) == 0:
			continue
		var fltTip: float = vc2Part.x if intEnd == 0 else vc2Part.y
		var fltWay: float = 1.0 if intEnd == 0 else -1.0
		for fltIn: float in [0.03, 0.12, 0.3, 0.6, 1.0]:
			var fltAt: float = fltTip + fltIn * _objRoad.apart(fltTip) * fltWay
			if fltAt > fltA + 0.01 and fltAt < fltB - 0.01:
				fltCuts.append(fltAt)
	fltCuts.sort()
	var vc3Lefts: PackedVector3Array = PackedVector3Array()
	var vc3Rights: PackedVector3Array = PackedVector3Array()
	for fltAt: float in fltCuts:
		var fltPoint: float = clampf(fltAt / _objRoad.fltStep, 0.0, float(_objRoad.vc3Points.size() - 1))
		var intPoint: int = mini(floori(fltPoint), _objRoad.vc3Points.size() - 2)
		var vc3Right: Vector3 = _objRoad.swing(_right_at(intPoint).lerp(_right_at(intPoint + 1), fltPoint - float(intPoint)), fltAt)
		var vc3At: Vector3 = _objRoad.at(fltAt) - vc3Middle
		vc3Lefts.append(vc3At - vc3Right * _objRoad.reserve(fltAt))
		vc3Rights.append(vc3At + vc3Right * _objRoad.reserve(fltAt))
	_kerbed_grass(vc3Lefts, vc3Rights, fltA)
	_rails_on_reserve(fltA, fltB, vc2Part)


## The barrier on that grass, between two distances along the road.
func _rails_on_reserve(fltA: float, fltB: float, vc2Part: Vector2) -> void:
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep)
	for fltTip: float in [vc2Part.x + RoadWidths.FLT_RAIL_CLEAR + 0.01, vc2Part.y - RoadWidths.FLT_RAIL_CLEAR - 0.01]: # Where it comes out of the ground.
		if fltTip > fltA + 0.01 and fltTip < fltB - 0.01:
			fltCuts.append(fltTip)
	fltCuts.sort()
	var vc3Line: PackedVector3Array = PackedVector3Array()
	var vc3Rights: PackedVector3Array = PackedVector3Array()
	var vc2Rails: PackedVector2Array = PackedVector2Array()
	for fltAt: float in fltCuts:
		var vc3On: Vector3 = _place(1.0, fltAt, -_objRoad.edge(1.0, fltAt), 0.0)
		vc3Line.append(vc3On)
		vc3Rights.append(_place(1.0, fltAt, 1.0 - _objRoad.edge(1.0, fltAt), 0.0) - vc3On)
		vc2Rails.append(_objRoad.barrier(fltAt))
	_rails(vc3Line, vc3Rights, vc2Rails, fltA)


## A low steel barrier along the middle of this line: a rail on posts towards each side. vc2Rails is what
## RoadLine.barrier() gives at each point; where its height is 0 there is none.
func _rails(vc3Line: PackedVector3Array, vc3Rights: PackedVector3Array, vc2Rails: PackedVector2Array, fltAlong: float) -> void:
	for intPoint: int in vc3Line.size() - 1:
		var fltNext: float = fltAlong + vc3Line[intPoint].distance_to(vc3Line[intPoint + 1])
		if vc2Rails[intPoint].y <= 0.0 and vc2Rails[intPoint + 1].y <= 0.0:
			fltAlong = fltNext
			continue
		_colTint = COL_RAIL
		for fltSide: float in [-1.0, 1.0]:
			var arrRows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
			for intEnd: int in 2:
				var intHere: int = intPoint + intEnd
				var vc2Here: Vector2 = vc2Rails[intHere] if vc2Rails[intHere].y > 0.0 else Vector2(vc2Rails[intPoint + 1 - intEnd].x, 0.0)
				for vc2Corner: Vector2 in ARR_RAIL: # It sinks in as a whole where it begins.
					arrRows[intEnd].append(vc3Line[intHere] + vc3Rights[intHere] * fltSide * (vc2Here.x + vc2Corner.x) + Vector3(0.0, vc2Corner.y - (1.0 - vc2Here.y) * RoadWidths.FLT_RAIL_HIGH, 0.0))
			var fltRound: float = 0.0
			for intCorner: int in ARR_RAIL.size() - 1:
				var vc2Face: Vector2 = ARR_RAIL[intCorner + 1] - ARR_RAIL[intCorner]
				_quad(arrRows[0][intCorner], arrRows[1][intCorner], arrRows[1][intCorner + 1], arrRows[0][intCorner + 1], Vector2(fltAlong, fltRound), Vector2(fltNext, fltRound + vc2Face.length()), Stuff.RENDER, false,
						Vector3.ZERO, vc3Rights[intPoint] * fltSide * vc2Face.y - Vector3.UP * vc2Face.x)
				fltRound += vc2Face.length()
			var bolBoth: bool = vc2Rails[intPoint].x > RoadWidths.FLT_RAIL_LEAST + 0.05
			if vc2Rails[intPoint].y > 0.3 and (bolBoth or fltSide > 0.0): # (One post holds two rails back to back.)
				_rail_post(vc3Line[intPoint] + vc3Rights[intPoint] * fltSide * (vc2Rails[intPoint].x - 0.06 if bolBoth else 0.0), vc3Rights[intPoint], vc2Rails[intPoint].y * RoadWidths.FLT_RAIL_HIGH - 0.06)
		fltAlong = fltNext
	_colTint = Color.BLACK


func _rail_post(vc3At: Vector3, vc3Right: Vector3, fltHigh: float) -> void:
	var vc3Along: Vector3 = Vector3(vc3Right.z, 0.0, -vc3Right.x) * 0.06
	var vc3Across: Vector3 = vc3Right * 0.05
	var vc3Up: Vector3 = Vector3(0.0, fltHigh, 0.0)
	var vc3Base: PackedVector3Array = PackedVector3Array([vc3At - vc3Across - vc3Along, vc3At + vc3Across - vc3Along, vc3At + vc3Across + vc3Along, vc3At - vc3Across + vc3Along])
	for intFace: int in 4:
		var vc3P: Vector3 = vc3Base[intFace]
		var vc3Q: Vector3 = vc3Base[(intFace + 1) % 4]
		_quad(vc3P, vc3Q, vc3Q + vc3Up, vc3P + vc3Up, Vector2.ZERO, Vector2(0.1, fltHigh), Stuff.RENDER, false, Vector3.ZERO, (vc3P + vc3Q) * 0.5 - vc3At)


## Grass between two lines on the tarmac, with a kerb along both. fltAlong is how far along the first point is.
func _kerbed_grass(vc3Lefts: PackedVector3Array, vc3Rights: PackedVector3Array, fltAlong: float) -> void:
	_colTint = Color.BLACK
	var vc3Up: Vector3 = Vector3(0.0, RoadSides.FLT_PATH_HIGH, 0.0)
	var vc3Down: Vector3 = Vector3(0.0, -0.05, 0.0)
	var arrLines: Array[PackedVector3Array] = [vc3Lefts, vc3Rights]
	var arrIn: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()] # The kerbs' inner edges.
	for intPoint: int in vc3Lefts.size():
		var vc3Across: Vector3 = vc3Rights[intPoint] - vc3Lefts[intPoint]
		var vc3Kerb: Vector3 = vc3Across * minf(0.16 / maxf(vc3Across.length(), 0.01), 0.5)
		arrIn[0].append(vc3Lefts[intPoint] + vc3Kerb)
		arrIn[1].append(vc3Rights[intPoint] - vc3Kerb)
	for intPoint: int in vc3Lefts.size() - 1:
		var fltNext: float = fltAlong + ((vc3Lefts[intPoint + 1] + vc3Rights[intPoint + 1]) * 0.5).distance_to((vc3Lefts[intPoint] + vc3Rights[intPoint]) * 0.5)
		for intSide: int in 2:
			var vc3P: Vector3 = arrLines[intSide][intPoint]
			var vc3Q: Vector3 = arrLines[intSide][intPoint + 1]
			var vc3Out: Vector3 = Vector3(vc3P.z - vc3Q.z, 0.0, vc3Q.x - vc3P.x) * (-1.0 if intSide == 0 else 1.0)
			_quad(vc3P + vc3Down, vc3Q + vc3Down, vc3Q + vc3Up, vc3P + vc3Up, Vector2(fltAlong, 0.0), Vector2(fltNext, 0.17), Stuff.KERB, false, Vector3.ZERO, vc3Out)
			_quad(vc3P + vc3Up, vc3Q + vc3Up, arrIn[intSide][intPoint + 1] + vc3Up, arrIn[intSide][intPoint] + vc3Up, Vector2(fltAlong, 0.17), Vector2(fltNext, 0.33), Stuff.KERB, false, Vector3.UP, Vector3.UP)
		_quad(arrIn[0][intPoint] + vc3Up, arrIn[0][intPoint + 1] + vc3Up, arrIn[1][intPoint + 1] + vc3Up, arrIn[1][intPoint] + vc3Up,
				Vector2(fltAlong, 0.0), Vector2(fltNext, vc3Lefts[intPoint].distance_to(vc3Rights[intPoint])), Stuff.GRASS, false, Vector3.UP, Vector3.UP)
		fltAlong = fltNext


## The kerb and pavement right across the end of a road that ends by itself, joining those along its sides.
func _end_path(fltWide: float) -> void:
	var fltEnd: float = _objRoad.length()
	var fltHigh: float = RoadSides.FLT_PATH_HIGH
	var vc3End: Vector3 = _objRoad.at(fltEnd) - vc3Middle
	var vc3Right: Vector3 = _right_at(_objRoad.vc3Points.size() - 1)
	var vc3On: Vector3 = Vector3(vc3Right.z, 0.0, -vc3Right.x)
	var fltHalf: float = _objRoad.half(fltEnd)
	# Metres right of the middle, past the end and up; where the sides' paths are there is no kerb in front.
	var cbAt: Callable = func(fltAcross: float, fltPast: float, fltUp: float) -> Vector3: return vc3End + vc3Right * fltAcross + vc3On * fltPast + Vector3(0.0, fltUp, 0.0)
	var fltFar: float = fltHalf + fltWide
	var arrOutline: Array[Vector2] = [Vector2(0.0, -0.2), Vector2(0.02, fltHigh), Vector2(0.16, fltHigh), Vector2(fltWide, fltHigh), Vector2(fltWide + 0.05, -0.3)]
	for arrPart: Array in [[-fltFar, -fltHalf, false], [-fltHalf, fltHalf, true], [fltHalf, fltFar, false]]:
		var fltA: float = arrPart[0]
		var fltB: float = arrPart[1]
		var fltRound: float = 0.0
		for intStrip: int in arrOutline.size() - 1:
			var vc2P: Vector2 = arrOutline[intStrip]
			var vc2Q: Vector2 = arrOutline[intStrip + 1]
			var vc3Out: Vector3 = -vc3On if intStrip == 0 else (vc3On if intStrip == 3 else Vector3.UP)
			_quad(cbAt.call(fltA, vc2P.x, vc2P.y), cbAt.call(fltB, vc2P.x, vc2P.y), cbAt.call(fltB, vc2Q.x, vc2Q.y), cbAt.call(fltA, vc2Q.x, vc2Q.y),
					Vector2(fltA, fltRound), Vector2(fltB, fltRound + vc2P.distance_to(vc2Q)), Stuff.KERB if intStrip < 2 and bool(arrPart[2]) else Stuff.PATH, false, Vector3.ZERO, vc3Out)
			fltRound += vc2P.distance_to(vc2Q)
	for fltSide: float in [-1.0, 1.0]:
		_quad(cbAt.call(fltSide * fltFar, 0.0, fltHigh), cbAt.call(fltSide * fltFar, fltWide, fltHigh), cbAt.call(fltSide * (fltFar + 0.05), fltWide, -0.3), cbAt.call(fltSide * (fltFar + 0.05), 0.0, -0.3),
				Vector2.ZERO, Vector2(fltWide, 0.4), Stuff.PATH, false, Vector3.ZERO, vc3Right * fltSide)


## The kerbs round every corner of a junction, with the pavement behind them where people live.
func build_corners(objJunction: RoadJunction) -> Array:
	vc3Middle = objJunction.vc3At
	var fltHigh: float = RoadSides.FLT_PATH_HIGH
	for intEnd: int in objJunction.arrEnds.size():
		var bolPainted: bool = objJunction.is_painted(intEnd)
		if not objJunction.bolPaved and objJunction.goes_straight(intEnd, objJunction.next(intEnd)):
			continue # Only a road's edge.
		var fltTop: float = RoadJunction.FLT_KERB if bolPainted or not objJunction.bolPaved else 0.16
		var arrOutline: Array[Vector2] = [Vector2(0.0, -0.2), Vector2(0.02, fltHigh), Vector2(fltTop, fltHigh), Vector2(maxf(objJunction.fltPath, fltTop + 0.01), fltHigh), Vector2(objJunction.fltPath + 0.05, -0.3)]
		var arrLines: Array[PackedVector3Array] = []
		for vc2Point: Vector2 in arrOutline:
			var vc3Line: PackedVector3Array = objJunction.edge(intEnd, objJunction.next(intEnd), vc2Point.x)
			for intPoint: int in vc3Line.size():
				vc3Line[intPoint] += Vector3(0.0, vc2Point.y, 0.0) - vc3Middle
			arrLines.append(vc3Line)
		var fltAlong: float = 0.0
		for intStep: int in arrLines[0].size() - 1:
			var fltLong: float = arrLines[0][intStep].distance_to(arrLines[0][intStep + 1])
			var fltRound: float = 0.0
			for intStrip: int in arrLines.size() - 1:
				var vc3A: Vector3 = arrLines[intStrip][intStep]
				var vc3D: Vector3 = arrLines[intStrip + 1][intStep]
				var bolKerb: bool = intStrip < 2 or not objJunction.bolPaved
				_colTint = Color.WHITE if bolKerb and bolPainted else Color.BLACK
				var vc3Out: Vector3 = Vector3.UP
				if intStrip != 1 and intStrip != 2: # The front faces the road, the back faces away.
					vc3Out = (vc3A - vc3D) * Vector3(1.0, 0.0, 1.0) * (1.0 if intStrip == 0 else -1.0)
				_quad(vc3A, arrLines[intStrip][intStep + 1], arrLines[intStrip + 1][intStep + 1], vc3D, Vector2(fltAlong, fltRound), Vector2(fltAlong + fltLong, fltRound + arrOutline[intStrip].distance_to(arrOutline[intStrip + 1])),
						Stuff.KERB if bolKerb else Stuff.PATH, false, Vector3.ZERO, vc3Out)
				fltRound += arrOutline[intStrip].distance_to(arrOutline[intStrip + 1])
			fltAlong += fltLong
	_colTint = Color.BLACK
	_islands(objJunction)
	return _arrays()


## For RoadIslandMesh: what stands in the middle of a junction.
func _islands(_objJunction: RoadJunction) -> void:
	pass


## A ridge of earth with long grass: up from the road, and down behind until the land takes over.
func _bank(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltOut: float = objRun.fltOut
	var fltWide: float = objRun.fltWide
	var fltHigh: float = objRun.fltHigh
	_strip(objRun, fltA, fltB, [[fltOut - 0.1, -0.2], [fltOut + 0.15, 0.04], [fltOut + fltWide * 0.18, fltHigh * 0.55], [fltOut + fltWide * 0.4, fltHigh * 0.95],
			[fltOut + fltWide * 0.65, fltHigh], [fltOut + fltWide, fltHigh * 0.35], [fltOut + fltWide + 0.8, -0.6]], Stuff.GRASS, 6.0, 0.16)
	_blades(objRun, fltA, fltB, fltOut + 0.1, 0.0, 0.32)
	_blades(objRun, fltA, fltB, fltOut + fltWide * 0.3, 0.72, 0.5)
	_blades(objRun, fltA, fltB, fltOut + fltWide * 0.62, 0.98, 0.6)
	if objRun.intKind == RoadSides.Kind.BANKS or objRun.intKind == RoadSides.Kind.COAST:
		_bushes(objRun, fltA, fltB, 9.0, fltOut + fltWide * 0.7, fltHigh * 0.8, 0.75)


func _hedge(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltOut: float = objRun.fltOut
	var fltWide: float = objRun.fltWide
	var fltHigh: float = objRun.fltHigh
	for vc2Part: Vector2 in _round_gates(objRun, fltA, fltB):
		_strip(objRun, vc2Part.x, vc2Part.y, [[fltOut + 0.05, -0.3], [fltOut - 0.05, fltHigh * 0.35], [fltOut + 0.02, fltHigh * 0.75], [fltOut + fltWide * 0.25, fltHigh],
				[fltOut + fltWide * 0.72, fltHigh * 0.98], [fltOut + fltWide, fltHigh * 0.7], [fltOut + fltWide, -0.5]], Stuff.LEAVES, 2.0, 0.28, 2.0)
		_blades(objRun, vc2Part.x, vc2Part.y, fltOut + fltWide * 0.3, 0.9, 0.42, Stuff.TWIGS)
		_blades(objRun, vc2Part.x, vc2Part.y, fltOut + fltWide * 0.75, 0.88, 0.42, Stuff.TWIGS)
	_blades(objRun, fltA, fltB, fltOut - 0.25, 0.0, 0.4)
	_blades(objRun, fltA, fltB, 0.3, 0.0, 0.2)


func _wall(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltOut: float = objRun.fltOut
	var fltWide: float = objRun.fltWide
	var fltHigh: float = objRun.fltHigh
	var bolTown: bool = objRun.intKind == RoadSides.Kind.TOWN
	for vc2Part: Vector2 in _round_gates(objRun, fltA, fltB):
		_strip(objRun, vc2Part.x, vc2Part.y, [[fltOut, -0.3], [fltOut + 0.03, fltHigh - 0.1], [fltOut - 0.03, fltHigh - 0.1], [fltOut, fltHigh],
				[fltOut + fltWide, fltHigh], [fltOut + fltWide, -0.5]], Stuff.STONE, 1.0, 0.0 if bolTown else 0.05)
	if objRun.intKind != RoadSides.Kind.TOWN and fltOut < 1.65:
		_blades(objRun, fltA, fltB, fltOut - 0.12, 0.0, 0.38)


## Big uneven rocks close to the line, with gorse in flower growing over them.
func _rocks(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltOut: float = objRun.fltOut
	var fltWide: float = objRun.fltWide
	var fltHigh: float = objRun.fltHigh
	_strip(objRun, fltA, fltB, [[fltOut + 0.05, -0.3], [fltOut, fltHigh * 0.45], [fltOut + 0.12, fltHigh * 0.85], [fltOut + fltWide * 0.5, fltHigh],
			[fltOut + fltWide, fltHigh * 0.8], [fltOut + fltWide + 0.3, -0.5]], Stuff.ROCK, 2.0, 0.24, 2.0)
	_bushes(objRun, fltA, fltB, 2.6, fltOut + fltWide * 0.95, fltHigh * 0.75, 0.75)
	_blades(objRun, fltA, fltB, fltOut - 0.1, 0.0, 0.3)


func _railing(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltOut: float = objRun.fltOut
	if CityLook.bolOn: # White pipes on white posts, on the pavement.
		_colTint = COL_CITY_RAIL
		for fltUp: float in [0.42, 0.78]:
			_rail(objRun, fltA, fltB, fltOut + 0.04, fltUp, 0.07, Stuff.RENDER)
		for fltAt: float in _every(objRun, fltA, fltB, 3.0):
			_box(objRun, fltAt, fltOut + 0.075, 0.0, Vector3(0.09, 0.9, 0.09), Stuff.RENDER)
		_colTint = Color.BLACK
		return
	_strip(objRun, fltA, fltB, [[fltOut, -0.3], [fltOut, 0.2], [fltOut + objRun.fltWide, 0.2], [fltOut + objRun.fltWide, -0.5]], Stuff.KERB, 0.0, 0.0)
	for fltUp: float in [0.68, 1.12]:
		_rail(objRun, fltA, fltB, fltOut + 0.13, fltUp, 0.05, Stuff.METAL)
	for fltAt: float in _every(objRun, fltA, fltB, 2.5):
		_box(objRun, fltAt, fltOut + 0.15, 0.1, Vector3(0.07, 1.07, 0.07), Stuff.METAL)


func _fence(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	for vc2Part: Vector2 in _round_gates(objRun, fltA, fltB):
		for fltUp: float in [0.45, 0.72, 1.0]:
			_rail(objRun, vc2Part.x, vc2Part.y, objRun.fltOut + 0.05, fltUp, 0.05, Stuff.WOOD)
	for fltAt: float in _every(objRun, fltA, fltB, 3.0):
		_box(objRun, fltAt, objRun.fltOut + 0.12, -0.3, Vector3(0.11, 1.45, 0.11), Stuff.WOOD)
	_blades(objRun, fltA, fltB, objRun.fltOut, 0.0, 0.42)
	_blades(objRun, fltA, fltB, 0.45, 0.0, 0.24)


func _lamps(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	for fltAt: float in _every(objRun, fltA, fltB, 45.0):
		if CityLook.bolOn: # An arm out over the road.
			_colTint = COL_RAIL
			_box(objRun, fltAt, objRun.fltOut + 0.08, 0.0, Vector3(0.16, objRun.fltHigh, 0.16), Stuff.RENDER)
			_box(objRun, fltAt, objRun.fltOut - 1.2, objRun.fltHigh - 0.05, Vector3(2.6, 0.09, 0.09), Stuff.RENDER)
			_colTint = Color.BLACK
			_box(objRun, fltAt, objRun.fltOut - 2.3, objRun.fltHigh - 0.16, Vector3(0.9, 0.12, 0.3), Stuff.LAMP)
			continue
		_box(objRun, fltAt, objRun.fltOut + 0.08, 0.0, Vector3(0.13, objRun.fltHigh, 0.13), Stuff.METAL)
		_box(objRun, fltAt, objRun.fltOut - 0.45, objRun.fltHigh - 0.05, Vector3(1.2, 0.07, 0.07), Stuff.METAL)
		_box(objRun, fltAt, objRun.fltOut - 0.9, objRun.fltHigh - 0.16, Vector3(0.5, 0.1, 0.2), Stuff.LAMP)


## Gravel from the tarmac's edge out. The shader breaks up its edges: UV.y is 0 there and 1 where it is whole.
func _gravel(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep)
	for intCut: int in fltCuts.size() - 1:
		var arrRows: Array[PackedVector3Array] = []
		for fltAt: float in [fltCuts[intCut], fltCuts[intCut + 1]]:
			var fltWide: float = _objRoad.gravel(objRun.fltSide, fltAt)
			var vc3Row: PackedVector3Array = PackedVector3Array()
			# (Places are measured from its outer edge.) A few loose stones lie on the tarmac, up to the white line.
			var fltLoose: float = minf(fltWide * 0.4, 0.16)
			vc3Row.append(_place(objRun.fltSide, fltAt, -fltWide - fltLoose, 0.015))
			vc3Row.append(_place(objRun.fltSide, fltAt, -fltWide + 0.12, 0.015))
			vc3Row.append(_place(objRun.fltSide, fltAt, minf(-0.7, -fltWide * 0.4), -0.03))
			vc3Row.append(_place(objRun.fltSide, fltAt, 0.5, -0.1))
			arrRows.append(vc3Row)
		for intStrip: int in 3:
			var fltFrom: float = [0.0, 1.0, 1.0][intStrip]
			var fltTo: float = [1.0, 1.0, 0.0][intStrip]
			_quad(arrRows[0][intStrip], arrRows[1][intStrip], arrRows[1][intStrip + 1], arrRows[0][intStrip + 1], Vector2(fltCuts[intCut], fltFrom), Vector2(fltCuts[intCut + 1], fltTo), Stuff.GRAVEL, false, Vector3.UP, Vector3.UP)


## The paving of a bay to stop in, level with the tarmac.
func _pit(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	_colTint = Color.BLACK
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep * 0.5)
	for intCut: int in fltCuts.size() - 1:
		var arrRows: Array[PackedVector3Array] = []
		var fltWides: PackedFloat32Array = PackedFloat32Array()
		for fltAt: float in [fltCuts[intCut], fltCuts[intCut + 1]]: # (Places are measured from its outer edge.)
			var fltWide: float = _objRoad.pit(objRun.fltSide, fltAt)
			fltWides.append(fltWide)
			arrRows.append(PackedVector3Array([_place(objRun.fltSide, fltAt, -fltWide - 0.03, 0.012), _place(objRun.fltSide, fltAt, 0.0, 0.012), _place(objRun.fltSide, fltAt, 0.3, -0.35)]))
		_quad(arrRows[0][0], arrRows[1][0], arrRows[1][1], arrRows[0][1], Vector2(fltCuts[intCut], 0.0), Vector2(fltCuts[intCut + 1], maxf(fltWides[0], fltWides[1])), Stuff.PATH, false, Vector3.UP, Vector3.UP)
		_quad(arrRows[0][1], arrRows[1][1], arrRows[1][2], arrRows[0][2], Vector2(fltCuts[intCut], 0.0), Vector2(fltCuts[intCut + 1], 0.5), Stuff.PATH, false, Vector3.UP, Vector3.UP)


## A racetrack's kerb: low enough to ride on, painted black and white, rising from the tarmac's edge.
func _track_kerb(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	_colTint = Color.WHITE
	var arrOutline: Array[Vector2] = [Vector2(-0.03, 0.012), Vector2(0.12, TrackSides.FLT_KERB_HIGH), Vector2(0.96, TrackSides.FLT_KERB_HIGH + 0.012), Vector2(1.0, -0.12)]
	var arrRows: Array[PackedVector3Array] = []
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep)
	for fltAt: float in fltCuts:
		var fltWide: float = _objRoad.kerb(objRun.fltSide, fltAt)
		var fltEdge: float = -_objRoad.gravel(objRun.fltSide, fltAt) - _objRoad.pit(objRun.fltSide, fltAt)
		var vc3Row: PackedVector3Array = PackedVector3Array()
		for vc2Corner: Vector2 in arrOutline:
			vc3Row.append(_place(objRun.fltSide, fltAt, fltEdge + vc2Corner.x * maxf(fltWide, 0.05), vc2Corner.y))
		arrRows.append(vc3Row)
	for intCut: int in fltCuts.size() - 1:
		for intStrip: int in 3:
			_quad(arrRows[intCut][intStrip], arrRows[intCut + 1][intStrip], arrRows[intCut + 1][intStrip + 1], arrRows[intCut][intStrip + 1], Vector2(fltCuts[intCut], arrOutline[intStrip].x), Vector2(fltCuts[intCut + 1], arrOutline[intStrip + 1].x), Stuff.KERB, false, Vector3.UP, Vector3.UP)
	_colTint = Color.BLACK


## A steel barrier of two rails on posts, one over the other, facing the track.
func _barrier(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	_colTint = COL_RAIL
	for fltDown: float in [0.0, 0.36]:
		var arrOutline: Array = []
		for vc2Corner: Vector2 in ARR_RAIL:
			arrOutline.append([objRun.fltOut + 0.06 - vc2Corner.x, vc2Corner.y - fltDown])
		_strip(objRun, fltA, fltB, arrOutline, Stuff.RENDER, 5.0, 0.0)
	for fltAt: float in _every(objRun, fltA, fltB, 4.0):
		if _shown(objRun, fltAt, 5.0) > 0.9:
			_box(objRun, fltAt, objRun.fltOut + 0.14, -0.4, Vector3(0.1, 1.16, 0.12), Stuff.RENDER)
	_colTint = Color.BLACK


## The low concrete wall between a racetrack and its pit lane, and a white line along the lane's boxes.
func _pit_wall(objRun: RoadSides.Run, fltA: float, fltB: float) -> void:
	var fltHigh: float = objRun.fltHigh
	var arrWall: Array[Vector2] = [Vector2(-0.12, 0.0), Vector2(0.03, fltHigh * 0.35), Vector2(0.06, fltHigh), Vector2(objRun.fltWide - 0.06, fltHigh), Vector2(objRun.fltWide - 0.03, fltHigh * 0.35), Vector2(objRun.fltWide + 0.12, 0.0)]
	var arrLine: Array[Vector2] = [Vector2(PitBay.FLT_LINE_OUT - objRun.fltOut, 0.02), Vector2(PitBay.FLT_LINE_OUT - objRun.fltOut + 0.12, 0.02)]
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep)
	for arrOutline: Array[Vector2] in [arrWall, arrLine]:
		_colTint = Color(0.62, 0.62, 0.6) if arrOutline.size() > 2 else Color(0.85, 0.85, 0.82)
		var arrRows: Array[PackedVector3Array] = []
		for fltAt: float in fltCuts:
			var fltEdge: float = objRun.fltOut - _objRoad.gravel(objRun.fltSide, fltAt) - _objRoad.pit(objRun.fltSide, fltAt)
			var vc3Row: PackedVector3Array = PackedVector3Array()
			for vc2Corner: Vector2 in arrOutline:
				vc3Row.append(_place(objRun.fltSide, fltAt, fltEdge + vc2Corner.x, vc2Corner.y))
			arrRows.append(vc3Row)
		for intCut: int in fltCuts.size() - 1:
			for intStrip: int in arrOutline.size() - 1:
				_quad(arrRows[intCut][intStrip], arrRows[intCut + 1][intStrip], arrRows[intCut + 1][intStrip + 1], arrRows[intCut][intStrip + 1], Vector2(fltCuts[intCut], float(intStrip)), Vector2(fltCuts[intCut + 1], float(intStrip) + 1.0), Stuff.RENDER, objRun.fltSide < 0.0)
		if arrOutline.size() > 2: # Its two ends.
			for intEnd: int in [0, arrRows.size() - 1]:
				if absf(fltCuts[intEnd] - (objRun.fltFrom if intEnd == 0 else objRun.fltTo)) > 0.05:
					continue
				var vc3Away: Vector3 = arrRows[0][0] - arrRows[1][0] if intEnd == 0 else arrRows[-1][0] - arrRows[-2][0]
				for vc2iPair: Vector2i in [Vector2i(0, 1), Vector2i(1, 2)]:
					_quad(arrRows[intEnd][vc2iPair.x], arrRows[intEnd][5 - vc2iPair.x], arrRows[intEnd][5 - vc2iPair.y], arrRows[intEnd][vc2iPair.y], Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, vc3Away)
	_colTint = Color.BLACK


# ---------------------------------------------------------------- gates

## Where a gate on one side of a road is, if there is a hedge, wall or fence for it (metres along).
static func gate_place(intGate: int, fltSide: float) -> float:
	return (float(intGate) + 0.2 + 0.6 * _chance(intGate, 31 + int(fltSide))) * FLT_GATE_EVERY


## The stretch between two distances with the gateways left out, and a gate put in each.
func _round_gates(objRun: RoadSides.Run, fltA: float, fltB: float) -> Array[Vector2]:
	var arrOut: Array[Vector2] = []
	var fltStart: float = fltA
	if objRun.intKind == RoadSides.Kind.HEDGES or objRun.intKind == RoadSides.Kind.FARMLAND:
		for intGate: int in range(floori(fltA / FLT_GATE_EVERY) - 1, ceili(fltB / FLT_GATE_EVERY) + 1):
			var fltGate: float = gate_place(intGate, objRun.fltSide)
			if fltGate < objRun.fltFrom + 12.0 or fltGate > objRun.fltTo - 12.0 or fltGate + FLT_GATE * 0.5 < fltA or fltGate - FLT_GATE * 0.5 > fltB:
				continue
			if fltGate - FLT_GATE * 0.5 > fltStart:
				arrOut.append(Vector2(fltStart, fltGate - FLT_GATE * 0.5))
			fltStart = fltGate + FLT_GATE * 0.5
			if fltGate >= fltA and fltGate < fltB: # The gate itself, once.
				for fltUp: float in [0.3, 0.5, 0.72, 0.95, 1.2]:
					_rail(objRun, fltGate - FLT_GATE * 0.5, fltGate + FLT_GATE * 0.5, objRun.fltOut + 0.2, fltUp, 0.045, Stuff.WOOD)
				for fltEnd: float in [-0.5, 0.5]:
					_box(objRun, fltGate + fltEnd * FLT_GATE, objRun.fltOut + 0.22, -0.3, Vector3(0.2, 1.75, 0.2), Stuff.WOOD)
	if fltB > fltStart:
		arrOut.append(Vector2(fltStart, fltB))
	return arrOut


# ---------------------------------------------------------------- shapes

## Where something fltOut metres outside the tarmac's edge and fltUp above the road is, in the mesh.
func _place(fltSide: float, fltAlong: float, fltOut: float, fltUp: float) -> Vector3:
	var fltPoint: float = clampf(fltAlong / _objRoad.fltStep, 0.0, float(_objRoad.vc3Points.size() - 1))
	var intPoint: int = mini(floori(fltPoint), _objRoad.vc3Points.size() - 2)
	var vc3Right: Vector3 = _right_at(intPoint).lerp(_right_at(intPoint + 1), fltPoint - float(intPoint))
	vc3Right = _objRoad.swing(vc3Right, fltAlong)
	var fltAcross: float = fltSide * (_objRoad.edge(fltSide, fltAlong) + fltOut)
	return _objRoad.at(fltAlong) + vc3Right * fltAcross + Vector3(0.0, fltUp + _objRoad.rise(fltAcross, fltAlong), 0.0) - vc3Middle


## The same sideways as RoadView gives the tarmac, so that the edges meet.
func _right_at(intPoint: int) -> Vector3:
	var vc3Points: PackedVector3Array = _objRoad.vc3Points
	var vc3Along: Vector3 = vc3Points[mini(intPoint + 1, vc3Points.size() - 1)] - vc3Points[maxi(intPoint - 1, 0)]
	return Vector3(-vc3Along.z, 0.0, vc3Along.x).normalized()


## Distances to cut a strip at: its ends, and evenly along the road in between, the same whichever
## piece of road is being built.
func _cuts(fltA: float, fltB: float, fltEach: float) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array([fltA])
	for intCut: int in range(floori(fltA / fltEach) + 1, ceili(fltB / fltEach)):
		if float(intCut) * fltEach - fltA > 0.2 and fltB - float(intCut) * fltEach > 0.2:
			fltOut.append(float(intCut) * fltEach)
	fltOut.append(fltB)
	return fltOut


## Pulls an outline (metres outside the tarmac, metres up) along the road. It sinks away over the last
## fltEase metres of its run at both ends; fltRough moves its corners about, so it looks grown or piled.
func _strip(objRun: RoadSides.Run, fltA: float, fltB: float, arrOutline: Array, intStuff: Stuff, fltEase: float, fltRough: float, fltEach: float = 4.0) -> void:
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep * fltEach / 4.0)
	var vc3Rows: Array[PackedVector3Array] = []
	for fltAt: float in fltCuts:
		var vc3Row: PackedVector3Array = PackedVector3Array()
		var fltShown: float = _shown(objRun, fltAt, fltEase)
		var intAt: int = roundi(fltAt * 4.0)
		for intCorner: int in arrOutline.size():
			var fltOut: float = float(arrOutline[intCorner][0])
			var fltUp: float = float(arrOutline[intCorner][1])
			if fltRough > 0.0 and fltUp > 0.05:
				fltUp *= 1.0 + (_chance(intAt, intCorner * 2) - 0.5) * fltRough * 1.2
				fltOut += (_chance(intAt, intCorner * 2 + 1) - 0.5) * fltRough * 0.8
			vc3Row.append(_place(objRun.fltSide, fltAt, fltOut, fltUp * fltShown if fltUp > 0.0 else fltUp))
		vc3Rows.append(vc3Row)
	for intRow: int in vc3Rows.size() - 1:
		var fltRound: float = 0.0
		for intCorner: int in arrOutline.size() - 1:
			var fltWide: float = Vector2(float(arrOutline[intCorner][0]), float(arrOutline[intCorner][1])).distance_to(Vector2(float(arrOutline[intCorner + 1][0]), float(arrOutline[intCorner + 1][1])))
			_quad(vc3Rows[intRow][intCorner], vc3Rows[intRow + 1][intCorner], vc3Rows[intRow + 1][intCorner + 1], vc3Rows[intRow][intCorner + 1],
					Vector2(fltCuts[intRow], fltRound), Vector2(fltCuts[intRow + 1], fltRound + fltWide), intStuff, objRun.fltSide < 0.0)
			fltRound += fltWide
	# Close the ends that stop dead.
	if fltEase < 2.5:
		for intEnd: int in [0, vc3Rows.size() - 1]:
			var vc3Row: PackedVector3Array = vc3Rows[intEnd]
			if absf(fltCuts[intEnd] - fltA) < 0.01 and fltA > objRun.fltFrom + 0.01 and intEnd == 0 and is_zero_approx(fposmod(fltA, RoadSides.FLT_LIST)):
				continue
			if intEnd > 0 and fltB < objRun.fltTo - 0.01 and is_zero_approx(fposmod(fltB, RoadSides.FLT_LIST)):
				continue
			for intCorner: int in range(1, vc3Row.size() - 1):
				_triangle(vc3Row[0], vc3Row[intCorner], vc3Row[intCorner + 1], intStuff, (objRun.fltSide > 0.0) == (intEnd > 0))


## How much of its height a part has here, near the ends of its run.
static func _shown(objRun: RoadSides.Run, fltAt: float, fltEase: float) -> float:
	if fltEase <= 0.0:
		return 1.0
	return clampf(minf(fltAt - objRun.fltFrom, objRun.fltTo - fltAt) / fltEase, 0.05, 1.0)


## A ribbon standing on end, on which the shader draws blades of grass. fltShare is how far up its run's height it stands.
func _blades(objRun: RoadSides.Run, fltA: float, fltB: float, fltOut: float, fltShare: float, fltHigh: float, intStuff: Stuff = Stuff.BLADES) -> void:
	var fltCuts: PackedFloat32Array = _cuts(fltA, fltB, _objRoad.fltStep)
	for intCut: int in fltCuts.size() - 1:
		var fltP: float = fltCuts[intCut]
		var fltQ: float = fltCuts[intCut + 1]
		var fltUpP: float = objRun.fltHigh * fltShare * _shown(objRun, fltP, 6.0) - 0.12
		var fltUpQ: float = objRun.fltHigh * fltShare * _shown(objRun, fltQ, 6.0) - 0.12
		var vc3A: Vector3 = _place(objRun.fltSide, fltP, fltOut, fltUpP)
		var vc3B: Vector3 = _place(objRun.fltSide, fltQ, fltOut, fltUpQ)
		var vc3Up: Vector3 = Vector3(0.0, fltHigh, 0.0)
		for bolBack: bool in [false, true]:
			_quad(vc3A, vc3B, vc3B + vc3Up, vc3A + vc3Up, Vector2(fltP, 0.0), Vector2(fltQ, 1.0), intStuff, bolBack, Vector3.UP)


func _rail(objRun: RoadSides.Run, fltA: float, fltB: float, fltOut: float, fltUp: float, fltThick: float, intStuff: Stuff) -> void:
	_strip(objRun, fltA, fltB, [[fltOut, fltUp], [fltOut, fltUp + fltThick], [fltOut + fltThick, fltUp + fltThick], [fltOut + fltThick, fltUp], [fltOut, fltUp]], intStuff, 0.0, 0.0)


## Even places along a part, the same whichever piece of road is being built.
static func _every(objRun: RoadSides.Run, fltA: float, fltB: float, fltEach: float) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	for intOne: int in range(ceili(fltA / fltEach), ceili(fltB / fltEach)):
		var fltAt: float = float(intOne) * fltEach
		if fltAt >= objRun.fltFrom and fltAt < objRun.fltTo:
			fltOut.append(fltAt)
	return fltOut


## A box: vc3Size is across the road, up, and along it.
func _box(objRun: RoadSides.Run, fltAlong: float, fltOut: float, fltUp: float, vc3Size: Vector3, intStuff: Stuff) -> void:
	var vc3At: Vector3 = _place(objRun.fltSide, fltAlong, fltOut, fltUp)
	var vc3Right: Vector3 = (_place(1.0, fltAlong, 1.0, 0.0) - _place(1.0, fltAlong, 0.0, 0.0)).normalized() * vc3Size.x * 0.5
	var vc3Along: Vector3 = Vector3(vc3Right.z, 0.0, -vc3Right.x).normalized() * vc3Size.z * 0.5
	var vc3Up: Vector3 = Vector3(0.0, vc3Size.y, 0.0)
	var vc3Base: PackedVector3Array = PackedVector3Array([vc3At - vc3Right - vc3Along, vc3At + vc3Right - vc3Along, vc3At + vc3Right + vc3Along, vc3At - vc3Right + vc3Along])
	for intFace: int in 4:
		var vc3A: Vector3 = vc3Base[intFace]
		var vc3B: Vector3 = vc3Base[(intFace + 1) % 4]
		_quad(vc3A, vc3B, vc3B + vc3Up, vc3A + vc3Up, Vector2.ZERO, Vector2(vc3A.distance_to(vc3B), vc3Size.y), intStuff, false, Vector3.ZERO, (vc3A + vc3B) * 0.5 - vc3At)
	_quad(vc3Base[0] + vc3Up, vc3Base[1] + vc3Up, vc3Base[2] + vc3Up, vc3Base[3] + vc3Up, Vector2.ZERO, Vector2.ONE, intStuff, false, Vector3.ZERO, Vector3.UP)


## Gorse: rough balls about fltEach metres apart, some left out.
func _bushes(objRun: RoadSides.Run, fltA: float, fltB: float, fltEach: float, fltOut: float, fltUp: float, fltSize: float) -> void:
	for fltAt: float in _every(objRun, fltA, fltB, fltEach):
		var intAt: int = roundi(fltAt * 4.0) + int(objRun.fltSide) * 7
		if _chance(intAt, 50) < 0.25:
			continue
		var fltHere: float = fltSize * (0.6 + 0.8 * _chance(intAt, 51))
		var fltShown: float = _shown(objRun, fltAt, 6.0)
		var vc3At: Vector3 = _place(objRun.fltSide, fltAt + (_chance(intAt, 52) - 0.5) * fltEach * 0.6, fltOut + (_chance(intAt, 53) - 0.3) * 0.7, fltUp * fltShown)
		_bush(vc3At, fltHere, intAt)


## One rough ball of leaves, always the same for the same number.
func _bush(vc3At: Vector3, fltHere: float, intAt: int, intStuff: Stuff = Stuff.GORSE) -> void:
	var vc3Balls: Array[PackedVector3Array] = []
	for intRing: int in 4: # From underneath to the top.
		var vc3Ring: PackedVector3Array = PackedVector3Array()
		var fltTilt: float = lerpf(-0.6, PI * 0.5, float(intRing) / 3.0)
		for intTurn: int in 7:
			var fltTurn: float = TAU * float(intTurn % 7) / 7.0 + float(intRing) * 0.4
			var fltBig: float = fltHere * (0.8 + 0.4 * _chance(intAt + intRing * 13, 60 + intTurn))
			vc3Ring.append(vc3At + Vector3(cos(fltTurn) * cos(fltTilt), sin(fltTilt) * 0.85, sin(fltTurn) * cos(fltTilt)) * (fltBig if intRing < 3 else fltHere))
		vc3Balls.append(vc3Ring)
	for intRing: int in 3:
		for intTurn: int in 7:
			var intNext: int = (intTurn + 1) % 7
			var vc3Out: Vector3 = vc3Balls[intRing][intTurn] + vc3Balls[intRing + 1][intNext] - vc3At * 2.0
			_quad(vc3Balls[intRing][intTurn], vc3Balls[intRing][intNext], vc3Balls[intRing + 1][intNext], vc3Balls[intRing + 1][intTurn], Vector2(float(intAt) * 0.25, 0.0), Vector2(float(intAt) * 0.25 + 0.6, 0.6), intStuff, false, Vector3.ZERO, vc3Out)


## Two triangles. They face the way bolTurn says, or towards vc3Out when that is given. vc3Light
## replaces the normal (for grass, which should be lit like the ground).
func _quad(vc3A: Vector3, vc3B: Vector3, vc3C: Vector3, vc3D: Vector3, vc2From: Vector2, vc2To: Vector2, intStuff: Stuff, bolTurn: bool, vc3Light: Vector3 = Vector3.ZERO, vc3Out: Vector3 = Vector3.ZERO) -> void:
	var vc3Normal: Vector3 = (vc3C - vc3A).cross(vc3D - vc3B).normalized()
	var bolFlip: bool = bolTurn if vc3Out == Vector3.ZERO else vc3Normal.dot(vc3Out) > 0.0
	if not bolFlip:
		vc3Normal = -vc3Normal
	var vc2B: Vector2 = Vector2(vc2To.x, vc2From.y)
	var vc2D: Vector2 = Vector2(vc2From.x, vc2To.y)
	if bolFlip: # Clockwise from the front.
		_vc3Vertices.append_array([vc3A, vc3C, vc3B, vc3A, vc3D, vc3C])
		_vc2Uvs.append_array([vc2From, vc2To, vc2B, vc2From, vc2D, vc2To])
	else:
		_vc3Vertices.append_array([vc3A, vc3B, vc3C, vc3A, vc3C, vc3D])
		_vc2Uvs.append_array([vc2From, vc2B, vc2To, vc2From, vc2To, vc2D])
	_finish(6, vc3Normal if vc3Light == Vector3.ZERO else vc3Light, intStuff)


## A round thing: each point of vc2Outline is how far out and how high, from its foot up. Closed at the top.
func _turned(trnAt: Transform3D, vc2Outline: PackedVector2Array, intSides: int, intStuff: Stuff, colTint: Color) -> void:
	_colTint = colTint
	for intSide: int in intSides:
		var vc3A: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(intSide) / float(intSides))
		var vc3B: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(intSide + 1) / float(intSides))
		for intPoint: int in vc2Outline.size() - 1:
			var vc2Low: Vector2 = vc2Outline[intPoint]
			var vc2High: Vector2 = vc2Outline[intPoint + 1]
			var vc3Out: Vector3 = (vc3A + vc3B) * (vc2High.y - vc2Low.y) + Vector3.UP * (vc2Low.x - vc2High.x) * 2.0
			_quad(trnAt * (vc3A * vc2Low.x + Vector3.UP * vc2Low.y), trnAt * (vc3B * vc2Low.x + Vector3.UP * vc2Low.y), trnAt * (vc3B * vc2High.x + Vector3.UP * vc2High.y), trnAt * (vc3A * vc2High.x + Vector3.UP * vc2High.y),
					Vector2(0.0, vc2Low.y), Vector2(vc2Low.x * TAU / float(intSides), vc2High.y), intStuff, false, Vector3.ZERO, trnAt.basis * vc3Out)
		var vc2Top: Vector2 = vc2Outline[-1]
		var vc3Top: Vector3 = trnAt * (Vector3.UP * vc2Top.y)
		_quad(vc3Top, vc3Top, trnAt * (vc3B * vc2Top.x + Vector3.UP * vc2Top.y), trnAt * (vc3A * vc2Top.x + Vector3.UP * vc2Top.y), Vector2.ZERO, Vector2.ONE, intStuff, false, Vector3.ZERO, trnAt.basis.y)


func _triangle(vc3A: Vector3, vc3B: Vector3, vc3C: Vector3, intStuff: Stuff, bolTurn: bool) -> void:
	var vc3Normal: Vector3 = (vc3B - vc3A).cross(vc3C - vc3A).normalized()
	_vc3Vertices.append_array([vc3A, vc3C, vc3B] if bolTurn else [vc3A, vc3B, vc3C])
	_vc2Uvs.append_array([Vector2.ZERO, Vector2.ONE, Vector2.RIGHT])
	_finish(3, vc3Normal if bolTurn else -vc3Normal, intStuff)


func _finish(intCount: int, vc3Normal: Vector3, intStuff: Stuff) -> void:
	for intVertex: int in intCount:
		_vc3Normals.append(vc3Normal)
		_colStuff.append(Color(float(intStuff) / 32.0, _colTint.r, _colTint.g, _colTint.b))


## 0 to 1, always the same for the same two numbers.
static func _chance(intA: int, intB: int) -> float:
	var intMix: int = (intA * 374761393 + intB * 668265263) & 0xFFFFFFFF
	intMix = ((intMix ^ (intMix >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((intMix ^ (intMix >> 16)) & 0xFFFF) / 65535.0
