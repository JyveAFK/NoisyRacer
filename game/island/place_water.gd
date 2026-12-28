class_name PlaceWater
extends RefCounted
## The docks and rivers inside a real place (`waters` in the map file): how high each stands, where its edge is, and the
## ground round it. The map's own heights have the top of the water, so the bed is dug here, round it a level strip
## behind a quay wall or a slope down a bank. WaterView shows the water and the walls. The sea is not in here.
##
## Drop it in: you don't; PlaceSettings makes one: setup() with what PlaceMap read, then settle() once the roads are
## known. Threads sharing one object queue up, so each gets its own thread_view() (the big arrays stay shared).

## The bed is this far below the water (m), but always above the sea, which is one flat sheet below all land.
const FLT_DEEP: float = 2.0
const FLT_OVER_SEA: float = 0.2
## Behind a quay wall the land is level so far, and its own again after the second (m).
const FLT_QUAY: float = 5.5
const FLT_QUAY_END: float = 10.0
## The ground's squares are up to 2.7 m, so they come down behind the wall, from the first to the second (m), or land
## would show in front of it. The top of the quay (WaterView) hides that.
const FLT_DROP: float = 2.7
const FLT_DROP_END: float = 2.0
## A quay is at least and at most so high above the water (m), and measured this far behind the wall.
const VC2_QUAY_HIGH: Vector2 = Vector2(0.8, 3.5)
const FLT_MEASURED: float = 6.0
## A bank goes down from this far out to this far in, starts at least so high above the water (m), and is part of the
## land again after the last.
const FLT_BANK_OUT: float = 3.0
const FLT_BANK_IN: float = 1.5
const FLT_BANK_HIGH: float = 0.35
const FLT_BANK_END: float = 8.0
## Edges are cut into pieces no longer than this (m).
const FLT_PIECE: float = 9.0

const FLT_SQUARE: float = 16.0
const FLT_UNIT: float = 1.0 / 256.0
## Edges further than this from a square don't matter to it (m), but where one does, all that could be the nearest are
## listed: as far as the square's own diagonal further.
const FLT_REACH: float = FLT_QUAY_END
const FLT_LISTED: float = FLT_REACH + FLT_SQUARE * 1.4143 + 0.1
## Numbers for each edge: x and z of both ends (water is on the right hand, seen from above, going from one to the other),
## 1 for a quay, how high the water is, and how high the land is behind each end.
const INT_EACH: int = 8

## One closed line of corners round a water, or round an island in it.
class Ring:
	extends RefCounted
	var vc2Points: PackedVector2Array = PackedVector2Array()
	## For the edge from each corner to the next: is it a quay?
	var bytQuay: PackedByteArray = PackedByteArray()
	## How high the land is behind each corner.
	var fltTops: PackedFloat32Array = PackedFloat32Array()
	## The first of its edges in _intEdges.
	var intFirst: int = 0

	## Away from the water at a corner: between its two edges, longer where they meet at an angle.
	func out_at(intPoint: int) -> Vector2:
		var intLast: int = vc2Points.size()
		var vc2Come: Vector2 = (vc2Points[intPoint] - vc2Points[(intPoint + intLast - 1) % intLast]).normalized()
		var vc2Go: Vector2 = (vc2Points[(intPoint + 1) % intLast] - vc2Points[intPoint]).normalized()
		var vc2Out: Vector2 = Vector2(vc2Come.y + vc2Go.y, -vc2Come.x - vc2Go.x)
		if vc2Out.length() < 0.2: # It turns right back.
			return Vector2(vc2Come.y, -vc2Come.x)
		vc2Out = vc2Out.normalized()
		return vc2Out / maxf(vc2Out.dot(Vector2(vc2Come.y, -vc2Come.x)), 0.5)


class Water:
	extends RefCounted
	var strName: String = ""
	var fltLevel: float = 0.0
	## The first goes round all of it, the others round its islands.
	var arrRings: Array[Ring] = []


var arrWaters: Array[Water] = []
var _fltSea: float = 0.0
var _vc2From: Vector2 = Vector2.ZERO
var _intWide: int = 0
var _intLong: int = 0
## For every square: 0 without water near, where its list starts in _intLists (the first number there is how many), or
## less than 0 where it is all water: minus its number, counted from 1.
var _intSquares: PackedInt32Array = PackedInt32Array()
var _intLists: PackedInt32Array = PackedInt32Array()
var _intEdges: PackedInt32Array = PackedInt32Array()
## The level of each water (1/256 m).
var _intLevels: PackedInt32Array = PackedInt32Array()


## arrFrom is `waters` as in the map file. What makes no sense in it is left out.
func setup(arrFrom: Array, vc2Half: Vector2, fltSea: float) -> void:
	_fltSea = fltSea
	_vc2From = -vc2Half
	_intWide = ceili(vc2Half.x * 2.0 / FLT_SQUARE)
	_intLong = ceili(vc2Half.y * 2.0 / FLT_SQUARE)
	for varOne: Variant in arrFrom:
		var objWater: Water = _read(varOne)
		if objWater != null and objWater.fltLevel > fltSea:
			arrWaters.append(objWater)
	if arrWaters.is_empty():
		return
	_intSquares.resize(_intWide * _intLong)
	_intLists.append(0)
	var dicLists: Dictionary[int, PackedInt32Array] = {}
	for objWater: Water in arrWaters:
		_intLevels.append(roundi(objWater.fltLevel / FLT_UNIT))
		for objRing: Ring in objWater.arrRings:
			objRing.intFirst = roundi(float(_intEdges.size()) / float(INT_EACH))
			for intPoint: int in objRing.vc2Points.size():
				var vc2A: Vector2 = objRing.vc2Points[intPoint]
				var vc2B: Vector2 = objRing.vc2Points[(intPoint + 1) % objRing.vc2Points.size()]
				for intSquare: int in _squares_near(vc2A, vc2B, FLT_REACH):
					dicLists[intSquare] = PackedInt32Array()
				_intEdges.append_array([roundi(vc2A.x / FLT_UNIT), roundi(vc2A.y / FLT_UNIT), roundi(vc2B.x / FLT_UNIT), roundi(vc2B.y / FLT_UNIT), objRing.bytQuay[intPoint], _intLevels[-1], _intLevels[-1], _intLevels[-1]])
	for intEdge: int in range(0, _intEdges.size(), INT_EACH):
		var vc2A: Vector2 = Vector2(float(_intEdges[intEdge]), float(_intEdges[intEdge + 1])) * FLT_UNIT
		var vc2B: Vector2 = Vector2(float(_intEdges[intEdge + 2]), float(_intEdges[intEdge + 3])) * FLT_UNIT
		for intSquare: int in _squares_near(vc2A, vc2B, FLT_LISTED):
			if dicLists.has(intSquare):
				var intList: PackedInt32Array = dicLists[intSquare]
				intList.append(intEdge)
				dicLists[intSquare] = intList
	for intSquare: int in dicLists:
		_intSquares[intSquare] = _intLists.size()
		_intLists.append(dicLists[intSquare].size())
		_intLists.append_array(dicLists[intSquare])
	for intWater: int in arrWaters.size():
		_fill(intWater)


func _read(varFrom: Variant) -> Water:
	if not varFrom is Dictionary or not varFrom.get("rings") is Array:
		return null
	var dicFrom: Dictionary = varFrom
	var objWater: Water = Water.new()
	objWater.strName = str(dicFrom.get("name", ""))
	objWater.fltLevel = PlaceMap._number(dicFrom, "level")
	for varRing: Variant in dicFrom.rings as Array:
		if not varRing is Dictionary or not varRing.get("line") is Array or not varRing.get("quay") is Array:
			return null
		var arrLine: Array = varRing.line
		var arrQuay: Array = varRing.quay
		if arrQuay.size() < 3 or arrLine.size() != arrQuay.size() * 2:
			return null
		var vc2Points: PackedVector2Array = PackedVector2Array()
		for intPoint: int in arrQuay.size():
			if not arrLine[intPoint * 2] is float or not arrLine[intPoint * 2 + 1] is float:
				return null
			vc2Points.append(Vector2(float(arrLine[intPoint * 2]), float(arrLine[intPoint * 2 + 1])))
		objWater.arrRings.append(_ring(vc2Points, arrQuay, objWater.arrRings.is_empty()))
	return null if objWater.arrRings.is_empty() else objWater


## Turned so that the water is always on the same hand, and with its long edges cut up.
static func _ring(vc2Corners: PackedVector2Array, arrQuay: Array, bolOuter: bool) -> Ring:
	var fltArea: float = 0.0
	var intLast: int = vc2Corners.size()
	for intPoint: int in intLast:
		fltArea += vc2Corners[intPoint].cross(vc2Corners[(intPoint + 1) % intLast])
	var bolTurn: bool = (fltArea > 0.0) != bolOuter
	var objRing: Ring = Ring.new()
	for intStep: int in intLast:
		var intFrom: int = intLast - 1 - intStep if bolTurn else intStep
		var intTo: int = (intFrom + (intLast - 1 if bolTurn else 1)) % intLast
		var varQuay: Variant = arrQuay[intTo if bolTurn else intFrom]
		var intPieces: int = maxi(ceili(vc2Corners[intFrom].distance_to(vc2Corners[intTo]) / FLT_PIECE), 1)
		for intPiece: int in intPieces:
			objRing.vc2Points.append(vc2Corners[intFrom].lerp(vc2Corners[intTo], float(intPiece) / float(intPieces)))
			objRing.bytQuay.append(1 if varQuay is float and float(varQuay) > 0.5 else 0)
	objRing.fltTops.resize(objRing.vc2Points.size())
	return objRing


func _squares_near(vc2A: Vector2, vc2B: Vector2, fltReach: float) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array()
	var vc2iFrom: Vector2i = Vector2i(((vc2A.min(vc2B) - _vc2From - Vector2.ONE * fltReach) / FLT_SQUARE).floor())
	var vc2iTo: Vector2i = Vector2i(((vc2A.max(vc2B) - _vc2From + Vector2.ONE * fltReach) / FLT_SQUARE).floor())
	for intV: int in range(maxi(vc2iFrom.y, 0), mini(vc2iTo.y, _intLong - 1) + 1):
		for intU: int in range(maxi(vc2iFrom.x, 0), mini(vc2iTo.x, _intWide - 1) + 1):
			intOut.append(intV * _intWide + intU)
	return intOut


## The squares that no edge is near, but that are in the water.
func _fill(intWater: int) -> void:
	var recAll: Rect2 = Rect2(arrWaters[intWater].arrRings[0].vc2Points[0], Vector2.ZERO)
	for vc2Point: Vector2 in arrWaters[intWater].arrRings[0].vc2Points:
		recAll = recAll.expand(vc2Point)
	for intSquare: int in _squares_near(recAll.position, recAll.end, 0.0):
		if _intSquares[intSquare] != 0:
			continue
		@warning_ignore("integer_division") # The row: rounding down is meant.
		var intV: int = intSquare / _intWide
		var vc2Middle: Vector2 = _vc2From + (Vector2(float(intSquare % _intWide), float(intV)) + Vector2.ONE * 0.5) * FLT_SQUARE
		var bolIn: bool = false
		for intRing: int in arrWaters[intWater].arrRings.size():
			if Geometry2D.is_point_in_polygon(vc2Middle, arrWaters[intWater].arrRings[intRing].vc2Points):
				bolIn = intRing == 0
			elif intRing == 0:
				break
		if bolIn:
			_intSquares[intSquare] = -intWater - 1


## Measures how high the land behind every quay and bank is: cbLand(x, z) is the ground with the roads cut in, but
## without this water.
func settle(cbLand: Callable) -> void:
	for objWater: Water in arrWaters:
		for objRing: Ring in objWater.arrRings:
			var intLast: int = objRing.vc2Points.size()
			var fltTops: PackedFloat32Array = PackedFloat32Array()
			for intPoint: int in intLast:
				var vc2At: Vector2 = objRing.vc2Points[intPoint] + objRing.out_at(intPoint) * FLT_MEASURED
				fltTops.append(clampf(float(cbLand.call(vc2At.x, vc2At.y)), objWater.fltLevel + VC2_QUAY_HIGH.x, objWater.fltLevel + VC2_QUAY_HIGH.y))
			for intTime: int in 4: # Evened out along the wall.
				var fltWas: PackedFloat32Array = fltTops.duplicate()
				for intPoint: int in intLast:
					fltTops[intPoint] = fltWas[intPoint] * 0.5 + (fltWas[(intPoint + 1) % intLast] + fltWas[(intPoint + intLast - 1) % intLast]) * 0.25
			objRing.fltTops = fltTops
			for intPoint: int in intLast:
				var intAt: int = (objRing.intFirst + intPoint) * INT_EACH
				_intEdges[intAt + 6] = roundi(fltTops[intPoint] / FLT_UNIT)
				_intEdges[intAt + 7] = roundi(fltTops[(intPoint + 1) % intLast] / FLT_UNIT)


## One for a single thread to use.
func thread_view() -> PlaceWater:
	var objView: PlaceWater = PlaceWater.new()
	objView._fltSea = _fltSea
	objView._vc2From = _vc2From
	objView._intWide = _intWide
	objView._intLong = _intLong
	objView._intSquares = _intSquares
	objView._intLists = _intLists
	objView._intEdges = _intEdges
	objView._intLevels = _intLevels
	return objView


## What is here: metres into the water (less than 0: out of it, as far as FLT_REACH, and -INF beyond), its level, how
## high the land behind its edge is, and 1 at a quay. (Only near an edge is the first exact.)
func find(fltX: float, fltZ: float) -> Vector4:
	var intU: int = floori((fltX - _vc2From.x) / FLT_SQUARE)
	var intV: int = floori((fltZ - _vc2From.y) / FLT_SQUARE)
	if intU < 0 or intV < 0 or intU >= _intWide or intV >= _intLong or _intSquares.is_empty():
		return Vector4(-INF, 0.0, 0.0, 0.0)
	var intList: int = _intSquares[intV * _intWide + intU]
	if intList == 0:
		return Vector4(-INF, 0.0, 0.0, 0.0)
	if intList < 0:
		var fltLevel: float = float(_intLevels[-intList - 1]) * FLT_UNIT
		return Vector4(FLT_REACH, fltLevel, fltLevel, 0.0)
	var fltNear: float = INF
	var fltSide: float = 0.0
	var fltAlong: float = 0.0
	var intNear: int = 0
	for intItem: int in range(intList + 1, intList + 1 + _intLists[intList]):
		var intAt: int = _intLists[intItem]
		var fltAx: float = float(_intEdges[intAt]) * FLT_UNIT
		var fltAz: float = float(_intEdges[intAt + 1]) * FLT_UNIT
		var fltBx: float = float(_intEdges[intAt + 2]) * FLT_UNIT - fltAx
		var fltBz: float = float(_intEdges[intAt + 3]) * FLT_UNIT - fltAz
		fltAx = fltX - fltAx
		fltAz = fltZ - fltAz
		var fltLong: float = maxf(fltBx * fltBx + fltBz * fltBz, 0.0001)
		var fltT: float = clampf((fltAx * fltBx + fltAz * fltBz) / fltLong, 0.0, 1.0)
		var fltOffX: float = fltAx - fltBx * fltT
		var fltOffZ: float = fltAz - fltBz * fltT
		var fltFar: float = fltOffX * fltOffX + fltOffZ * fltOffZ
		if fltFar > fltNear + 0.0001:
			continue
		# Two edges are as near where they meet at a corner: the one that is seen less from the side says where it is.
		var fltHere: float = (fltBx * fltAz - fltBz * fltAx) / sqrt(fltLong)
		if fltFar < fltNear - 0.0001 or absf(fltHere) > absf(fltSide):
			fltSide = fltHere
			intNear = intAt
			fltAlong = fltT
		fltNear = minf(fltFar, fltNear)
	var fltIn: float = sqrt(fltNear) * signf(fltSide)
	if fltIn < -FLT_REACH:
		return Vector4(-INF, 0.0, 0.0, 0.0)
	return Vector4(fltIn, float(_intEdges[intNear + 5]) * FLT_UNIT, lerpf(float(_intEdges[intNear + 6]), float(_intEdges[intNear + 7]), fltAlong) * FLT_UNIT, float(_intEdges[intNear + 4]))


## The ground here, with fltLand as it is without the water. vc4Here is what find() says.
func shape(vc4Here: Vector4, fltLand: float) -> float:
	var fltOut: float = -vc4Here.x
	var fltBed: float = maxf(vc4Here.y - FLT_DEEP, _fltSea + FLT_OVER_SEA)
	if vc4Here.w > 0.5:
		var fltTop: float = lerpf(vc4Here.z - 0.12, fltLand, smoothstep(FLT_QUAY, FLT_QUAY_END, fltOut))
		return lerpf(fltBed, fltTop, smoothstep(FLT_DROP_END, FLT_DROP, fltOut))
	var fltShore: float = lerpf(maxf(fltLand, vc4Here.y + FLT_BANK_HIGH), fltLand, smoothstep(FLT_BANK_OUT, FLT_BANK_END, fltOut))
	return lerpf(fltBed, fltShore, clampf((fltOut + FLT_BANK_IN) / (FLT_BANK_IN + FLT_BANK_OUT), 0.0, 1.0))
