class_name WaterMesh
extends RoadSideMesh
## Builds a dock or river of a real place (PlaceWater): its surface, and the quay walls round it with their coping and
## a paved strip behind. Same material as the rest of the roadside, but for the water itself.
##
## Drop it in: you don't; WaterView uses it: set vc3Middle, then call surface() or quays().

## The water goes on so far into a bank, where the ground comes up through it (m).
const FLT_INTO_BANK: float = 2.4
## Walls go down this far below the water (m).
const FLT_FOOT: float = 0.7
const FLT_COPING: float = 0.55
const FLT_COPING_HIGH: float = 0.08
## The coping stands over the water by this much (m).
const FLT_COPING_OUT: float = 0.06
const COL_WALL: Color = Color(0.52, 0.5, 0.46)
const COL_COPING: Color = Color(0.68, 0.67, 0.63)
const COL_PAVED: Color = Color(0.5, 0.49, 0.46)


## The surface, level all over; islands in it stand higher and need no hole.
func surface(objWater: PlaceWater.Water) -> Array:
	var fltUp: float = objWater.fltLevel - vc3Middle.y
	var vc2Points: PackedVector2Array = objWater.arrRings[0].vc2Points
	var intCorners: PackedInt32Array = Geometry2D.triangulate_polygon(vc2Points)
	if intCorners.is_empty():
		push_warning("WaterMesh: the outline of a water crosses itself: %s" % objWater.strName)
	for intItem: int in range(0, intCorners.size(), 3):
		var vc3A: Vector3 = _at(vc2Points[intCorners[intItem]], fltUp)
		var vc3B: Vector3 = _at(vc2Points[intCorners[intItem + 1]], fltUp)
		var vc3C: Vector3 = _at(vc2Points[intCorners[intItem + 2]], fltUp)
		if (vc3B - vc3A).cross(vc3C - vc3A).y > 0.0: # Clockwise from the front.
			_vc3Vertices.append_array([vc3A, vc3C, vc3B])
		else:
			_vc3Vertices.append_array([vc3A, vc3B, vc3C])
	for objRing: PlaceWater.Ring in objWater.arrRings:
		for intPoint: int in objRing.vc2Points.size():
			if objRing.bytQuay[intPoint] > 0:
				continue
			var intNext: int = (intPoint + 1) % objRing.vc2Points.size()
			var vc3A: Vector3 = _at(objRing.vc2Points[intPoint], fltUp)
			var vc3B: Vector3 = _at(objRing.vc2Points[intNext], fltUp)
			var vc3C: Vector3 = _at(objRing.vc2Points[intNext] + objRing.out_at(intNext) * FLT_INTO_BANK, fltUp)
			var vc3D: Vector3 = _at(objRing.vc2Points[intPoint] + objRing.out_at(intPoint) * FLT_INTO_BANK, fltUp)
			_vc3Vertices.append_array([vc3A, vc3C, vc3B, vc3A, vc3D, vc3C])
	if _vc3Vertices.is_empty():
		return []
	var arrMesh: Array = []
	arrMesh.resize(Mesh.ARRAY_MAX)
	arrMesh[Mesh.ARRAY_VERTEX] = _vc3Vertices
	return arrMesh


## The walls. cbRoom(corner, way out) says how far back the paved strip may go there (m).
func quays(objWater: PlaceWater.Water, cbRoom: Callable) -> Array:
	for objRing: PlaceWater.Ring in objWater.arrRings:
		var intLast: int = objRing.vc2Points.size()
		var fltRooms: PackedFloat32Array = PackedFloat32Array()
		for intPoint: int in intLast:
			var bolQuay: bool = objRing.bytQuay[intPoint] > 0 or objRing.bytQuay[(intPoint + intLast - 1) % intLast] > 0
			fltRooms.append(float(cbRoom.call(objRing.vc2Points[intPoint], objRing.out_at(intPoint))) if bolQuay else 0.0)
		var fltAlong: float = 0.0
		for intPoint: int in intLast:
			var intNext: int = (intPoint + 1) % intLast
			var fltLong: float = objRing.vc2Points[intPoint].distance_to(objRing.vc2Points[intNext])
			if objRing.bytQuay[intPoint] > 0:
				_quay(objWater.fltLevel, objRing, intPoint, intNext, Vector2(fltRooms[intPoint], fltRooms[intNext]), Vector2(fltAlong, fltAlong + fltLong))
			fltAlong += fltLong
	_colTint = Color.BLACK
	return _arrays()


func _quay(fltLevel: float, objRing: PlaceWater.Ring, intA: int, intB: int, vc2Rooms: Vector2, vc2Along: Vector2) -> void:
	var vc2A: Vector2 = objRing.vc2Points[intA]
	var vc2B: Vector2 = objRing.vc2Points[intB]
	var vc2OutA: Vector2 = objRing.out_at(intA)
	var vc2OutB: Vector2 = objRing.out_at(intB)
	var fltTopA: float = objRing.fltTops[intA] - vc3Middle.y
	var fltTopB: float = objRing.fltTops[intB] - vc3Middle.y
	var fltFoot: float = fltLevel - FLT_FOOT - vc3Middle.y
	var vc3Out: Vector3 = Vector3(vc2A.y - vc2B.y, 0.0, vc2B.x - vc2A.x).normalized() # Over the water.
	_colTint = COL_WALL
	_quad(_at(vc2A, fltFoot), _at(vc2B, fltFoot), _at(vc2B, fltTopB), _at(vc2A, fltTopA), Vector2(vc2Along.x, 0.0), Vector2(vc2Along.y, fltTopA - fltFoot), Stuff.STONE, false, Vector3.ZERO, vc3Out)
	_colTint = COL_COPING
	var fltBackA: float = minf(FLT_COPING, vc2Rooms.x)
	var fltBackB: float = minf(FLT_COPING, vc2Rooms.y)
	var vc3LipA: Vector3 = _at(vc2A - vc2OutA * FLT_COPING_OUT, fltTopA + FLT_COPING_HIGH)
	var vc3LipB: Vector3 = _at(vc2B - vc2OutB * FLT_COPING_OUT, fltTopB + FLT_COPING_HIGH)
	var vc3BackA: Vector3 = _at(vc2A + vc2OutA * fltBackA, fltTopA + FLT_COPING_HIGH)
	var vc3BackB: Vector3 = _at(vc2B + vc2OutB * fltBackB, fltTopB + FLT_COPING_HIGH)
	_quad(vc3LipA + Vector3.DOWN * 0.3, vc3LipB + Vector3.DOWN * 0.3, vc3LipB, vc3LipA, Vector2(vc2Along.x, 0.0), Vector2(vc2Along.y, 0.3), Stuff.RENDER, false, Vector3.ZERO, vc3Out)
	_quad(vc3LipA, vc3LipB, vc3BackB, vc3BackA, Vector2(vc2Along.x, 0.3), Vector2(vc2Along.y, 0.9), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	if vc2Rooms.x <= FLT_COPING and vc2Rooms.y <= FLT_COPING:
		return
	_colTint = COL_PAVED
	var vc3EndA: Vector3 = _at(vc2A + vc2OutA * maxf(vc2Rooms.x, fltBackA), fltTopA)
	var vc3EndB: Vector3 = _at(vc2B + vc2OutB * maxf(vc2Rooms.y, fltBackB), fltTopB)
	_quad(vc3BackA + Vector3.DOWN * 0.03, vc3BackB + Vector3.DOWN * 0.03, vc3EndB, vc3EndA, Vector2(vc2Along.x, 0.9), Vector2(vc2Along.y, 0.9 + vc2Rooms.x), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	# Its edge, down into the ground.
	_quad(vc3EndA, vc3EndB, vc3EndB + Vector3.DOWN * 0.5, vc3EndA + Vector3.DOWN * 0.5, Vector2(vc2Along.x, 0.0), Vector2(vc2Along.y, 0.5), Stuff.RENDER, false, Vector3.ZERO, -vc3Out)


func _at(vc2At: Vector2, fltUp: float) -> Vector3:
	return Vector3(vc2At.x - vc3Middle.x, fltUp, vc2At.y - vc3Middle.z)
