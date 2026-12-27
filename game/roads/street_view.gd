class_name StreetView
extends Node3D
## Shows all the streets of a real place for free riding: too many to keep, so they are built on worker threads by
## squares before they can be seen and freed once they are well behind. The tarmac goes on to a few kilometres off,
## in big squares; the painted lines and kerbs of the junctions are only there nearby, in smaller ones. What stands
## beside the streets is RoadSideView's, which works that way for all roads.
##
## Drop it in: RoadView adds one when RoadNet.bolStreets is set. All vars below are to be set before it enters the
## tree.

## The tarmac comes in squares this big (m), the lines and kerbs in smaller ones.
const FLT_FAR_SQUARE: float = 400.0
const FLT_NEAR_SQUARE: float = 200.0
## Tarmac is there up to here from the ground (m), and further by the second for every metre up.
const FLT_FAR: float = 2600.0
const FLT_FAR_UP: float = 5.0
const FLT_FAR_BEHIND: float = 600.0
## Lines and kerbs are drawn up to the first (m), built so much before that, and freed so much after it.
const FLT_NEAR: float = 420.0
const FLT_AHEAD: float = 170.0
const FLT_BEHIND: float = 300.0
const INT_AT_ONCE: int = 3
## A road is listed in the square of every so many metres of it.
const FLT_PIECE: float = 120.0

var nodTerrain: NoiseTerrain
var nodSides: RoadSideView
var matRoad: ShaderMaterial
var matMarks: ShaderMaterial
var objNet: RoadNet

## Square -> [road, first point, last point, ...], and square -> numbers of nodes, for the big and the small ones.
var _dicRoads: Dictionary[Vector2i, PackedInt32Array] = {}
var _dicFarNodes: Dictionary[Vector2i, PackedInt32Array] = {}
var _dicNearNodes: Dictionary[Vector2i, PackedInt32Array] = {}
## Vector3i(square x, square z, 1 for the big ones) -> its Node3D.
var _dicShown: Dictionary[Vector3i, Node3D] = {}
var _dicBuilding: Dictionary[Vector3i, int] = {}
var _vc3iQueue: Array[Vector3i] = []
## Made by the workers: {"key", "middle": Vector3, "parts": [[mesh arrays, material]...]}
var _arrDone: Array[Dictionary] = []
var _mtxDone: Mutex = Mutex.new()
var _vc2Looked: Vector2 = Vector2.INF
var _fltFar: float = 0.0


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for vc3iKey: Vector3i in _dicShown:
			_dicShown[vc3iKey].position -= vc3Offset)
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		var intLast: int = objRoad.vc3Points.size() - 1
		var intParts: int = maxi(roundi(objRoad.length() / FLT_PIECE), 1)
		var intFrom: int = 0
		for intPart: int in intParts:
			var intTo: int = roundi(float(intLast) * float(intPart + 1) / float(intParts))
			_list(_dicRoads, objRoad.vc3Points[(intFrom + intTo) >> 1], FLT_FAR_SQUARE, [intRoad, intFrom, intTo])
			intFrom = intTo
	for objJunction: RoadJunction in objNet.arrJunctions:
		_list(_dicFarNodes, objJunction.vc3At, FLT_FAR_SQUARE, [objJunction.intNode])
		_list(_dicNearNodes, objJunction.vc3At, FLT_NEAR_SQUARE, [objJunction.intNode])


func _exit_tree() -> void:
	for vc3iKey: Vector3i in _dicBuilding:
		WorkerThreadPool.wait_for_task_completion(_dicBuilding[vc3iKey])
	_dicBuilding.clear()


static func _list(dicSquares: Dictionary[Vector2i, PackedInt32Array], vc3At: Vector3, fltSquare: float, arrWhat: Array[int]) -> void:
	var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / fltSquare), floori(vc3At.z / fltSquare))
	var intHere: PackedInt32Array = dicSquares.get(vc2iSquare, PackedInt32Array())
	intHere.append_array(arrWhat)
	dicSquares[vc2iSquare] = intHere


## Squares still to come about the camera.
func is_building() -> bool:
	return _vc2Looked == Vector2.INF or not _vc3iQueue.is_empty() or not _dicBuilding.is_empty()


## How many squares are there now: small ones, and big ones.
func count_shown() -> Vector2i:
	var vc2iCount: Vector2i = Vector2i.ZERO
	for vc3iKey: Vector3i in _dicShown:
		vc2iCount[vc3iKey.z] += 1
	return vc2iCount


func _process(_fltDelta: float) -> void:
	var nodSeen: Camera3D = get_viewport().get_camera_3d()
	if nodSeen == null:
		return
	var vc3At: Vector3 = nodTerrain.to_world(nodSeen.global_position)
	var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z)
	var fltFar: float = snappedf(FLT_FAR + maxf(vc3At.y - 60.0, 0.0) * FLT_FAR_UP, 200.0)
	if vc2At.distance_to(_vc2Looked) > 25.0 or fltFar != _fltFar:
		_vc2Looked = vc2At
		_fltFar = fltFar
		_choose()
	_add_finished()
	while _dicBuilding.size() < INT_AT_ONCE and not _vc3iQueue.is_empty():
		var vc3iKey: Vector3i = _vc3iQueue.pop_front()
		_dicBuilding[vc3iKey] = WorkerThreadPool.add_task(_build.bind(vc3iKey), false, "Streets")


## From the camera to the nearest edge of a square (m).
func _far_from(vc3iKey: Vector3i) -> float:
	var fltSquare: float = FLT_FAR_SQUARE if vc3iKey.z == 1 else FLT_NEAR_SQUARE
	var vc2Off: Vector2 = (_vc2Looked - (Vector2(float(vc3iKey.x), float(vc3iKey.y)) + Vector2(0.5, 0.5)) * fltSquare).abs() - Vector2(0.5, 0.5) * fltSquare
	return vc2Off.max(Vector2.ZERO).length()


## Frees what is too far off, and lists what to build, nearest first.
func _choose() -> void:
	for vc3iKey: Vector3i in _dicShown.keys():
		if _far_from(vc3iKey) > (_fltFar + FLT_FAR_BEHIND if vc3iKey.z == 1 else FLT_NEAR + FLT_BEHIND):
			_dicShown[vc3iKey].queue_free()
			_dicShown.erase(vc3iKey)
	_vc3iQueue.clear()
	var dicFar: Dictionary[Vector3i, float] = {}
	for intFar: int in 2:
		var fltSquare: float = FLT_FAR_SQUARE if intFar == 1 else FLT_NEAR_SQUARE
		var fltReach: float = _fltFar if intFar == 1 else FLT_NEAR + FLT_AHEAD
		var vc2iHere: Vector2i = Vector2i((_vc2Looked / fltSquare).floor())
		var intReach: int = ceili(fltReach / fltSquare)
		for intU: int in range(vc2iHere.x - intReach, vc2iHere.x + intReach + 1):
			for intV: int in range(vc2iHere.y - intReach, vc2iHere.y + intReach + 1):
				var vc3iKey: Vector3i = Vector3i(intU, intV, intFar)
				var vc2iSquare: Vector2i = Vector2i(intU, intV)
				var bolThere: bool = _dicRoads.has(vc2iSquare) or _dicFarNodes.has(vc2iSquare) if intFar == 1 else _dicNearNodes.has(vc2iSquare)
				if bolThere and _far_from(vc3iKey) < fltReach and not _dicShown.has(vc3iKey) and not _dicBuilding.has(vc3iKey):
					dicFar[vc3iKey] = _far_from(vc3iKey) + (100.0 if intFar == 0 else 0.0)
					_vc3iQueue.append(vc3iKey)
	_vc3iQueue.sort_custom(func(vc3iA: Vector3i, vc3iB: Vector3i) -> bool: return dicFar[vc3iA] < dicFar[vc3iB])


## On a worker thread.
func _build(vc3iKey: Vector3i) -> void:
	var vc2iSquare: Vector2i = Vector2i(vc3iKey.x, vc3iKey.y)
	var intNodes: PackedInt32Array = (_dicFarNodes if vc3iKey.z == 1 else _dicNearNodes).get(vc2iSquare, PackedInt32Array())
	var intRoads: PackedInt32Array = _dicRoads.get(vc2iSquare, PackedInt32Array()) if vc3iKey.z == 1 else PackedInt32Array()
	var vc3First: Vector3 = objNet.arrNodes[intNodes[0]].at if not intNodes.is_empty() else objNet.arrRoads[intRoads[0]].vc3Points[intRoads[1]]
	var fltSquare: float = FLT_FAR_SQUARE if vc3iKey.z == 1 else FLT_NEAR_SQUARE
	var vc3Middle: Vector3 = Vector3((float(vc3iKey.x) + 0.5) * fltSquare, roundf(vc3First.y), (float(vc3iKey.y) + 0.5) * fltSquare)
	var arrParts: Array[Array] = []
	if vc3iKey.z == 1:
		var arrTarmac: Array[Array] = []
		for intItem: int in range(0, intRoads.size(), 3):
			arrTarmac.append(_strip(intRoads[intItem], intRoads[intItem + 1], intRoads[intItem + 2], vc3Middle))
		for intNode: int in intNodes:
			arrTarmac.append(RoadView.tarmac(objNet.junction_of(intNode), vc3Middle))
		arrParts.append([together(arrTarmac, []), matRoad])
	else:
		var arrMarks: Array[Array] = []
		var arrKerbs: Array[Array] = []
		var arrLamps: Array[Array] = []
		var vc3Off: PackedVector3Array = PackedVector3Array()
		for intNode: int in intNodes:
			var objJunction: RoadJunction = objNet.junction_of(intNode)
			arrMarks.append(RoadPaint.new().build(objJunction, objNet))
			arrKerbs.append(RoadIslandMesh.new().build_corners(objJunction))
			arrLamps.append(RoadIslandMesh.lamps(objJunction))
			vc3Off.append(objJunction.vc3At - vc3Middle)
		arrParts.append([together(arrMarks, vc3Off), matMarks])
		arrParts.append([together(arrKerbs, vc3Off), nodSides.matSides])
		arrParts.append([together(arrLamps, vc3Off), nodSides.matLights])
	_mtxDone.lock()
	_arrDone.append({"key": vc3iKey, "middle": vc3Middle, "parts": arrParts})
	_mtxDone.unlock()


## The tarmac of a part of a road. Where it is straight and level it needs only a few of its points.
func _strip(intRoad: int, intFrom: int, intTo: int, vc3Middle: Vector3) -> Array:
	var objRoad: RoadLine = objNet.arrRoads[intRoad]
	var bytBuiltUp: PackedByteArray = RoadView.built_up(objNet, intRoad)
	var bytMiddles: PackedByteArray = PackedByteArray()
	if objRoad.bolLane:
		bytMiddles.resize(objRoad.vc3Points.size())
	else:
		bytMiddles = RoadPaint.middles(objRoad, bytBuiltUp, objNet.roads_at(objRoad.intFrom).size() > 2, objNet.roads_at(objRoad.intTo).size() > 2)
	return RoadView.strip(objRoad, intFrom, intTo, bytBuiltUp, bytMiddles, objNet.turn_at(objRoad, true), objRoad.length() - objNet.turn_at(objRoad, false), vc3Middle, true)


## Several meshes' arrays as one, each moved by its vc3Off if there are any. Empty ones are passed over. They must
## all have the same kinds of array.
static func together(arrMeshes: Array[Array], vc3Off: PackedVector3Array) -> Array:
	var vc3Vertices: PackedVector3Array = PackedVector3Array()
	var vc3Normals: PackedVector3Array = PackedVector3Array()
	var vc2Uvs: PackedVector2Array = PackedVector2Array()
	var vc2Seconds: PackedVector2Array = PackedVector2Array()
	var colAll: PackedColorArray = PackedColorArray()
	var intIndices: PackedInt32Array = PackedInt32Array()
	for intMesh: int in arrMeshes.size():
		var arrOne: Array = arrMeshes[intMesh]
		if arrOne.is_empty():
			continue
		var vc3Here: PackedVector3Array = arrOne[Mesh.ARRAY_VERTEX]
		if arrOne[Mesh.ARRAY_INDEX] != null:
			for intIndex: int in arrOne[Mesh.ARRAY_INDEX] as PackedInt32Array:
				intIndices.append(intIndex + vc3Vertices.size())
		vc3Vertices.append_array(vc3Here if vc3Off.is_empty() else Transform3D(Basis.IDENTITY, vc3Off[intMesh]) * vc3Here)
		vc3Normals.append_array(arrOne[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		vc2Uvs.append_array(arrOne[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		colAll.append_array(arrOne[Mesh.ARRAY_COLOR] as PackedColorArray)
		if arrOne[Mesh.ARRAY_TEX_UV2] != null:
			vc2Seconds.append_array(arrOne[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)
	if vc3Vertices.is_empty():
		return []
	var arrOut: Array = []
	arrOut.resize(Mesh.ARRAY_MAX)
	arrOut[Mesh.ARRAY_VERTEX] = vc3Vertices
	arrOut[Mesh.ARRAY_NORMAL] = vc3Normals
	arrOut[Mesh.ARRAY_TEX_UV] = vc2Uvs
	arrOut[Mesh.ARRAY_COLOR] = colAll
	if not vc2Seconds.is_empty():
		arrOut[Mesh.ARRAY_TEX_UV2] = vc2Seconds
	if not intIndices.is_empty():
		arrOut[Mesh.ARRAY_INDEX] = intIndices
	return arrOut


func _add_finished() -> void:
	_mtxDone.lock()
	var dicDone: Dictionary = {} if _arrDone.is_empty() else _arrDone.pop_front() as Dictionary
	_mtxDone.unlock()
	if dicDone.is_empty():
		return
	var vc3iKey: Vector3i = dicDone.key
	WorkerThreadPool.wait_for_task_completion(_dicBuilding[vc3iKey])
	_dicBuilding.erase(vc3iKey)
	var nodSquare: Node3D = Node3D.new()
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodSquare.position = (dicDone.middle as Vector3) - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	for arrPart: Array in dicDone.parts as Array:
		if (arrPart[0] as Array).is_empty():
			continue
		var mshPart: ArrayMesh = ArrayMesh.new()
		mshPart.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrPart[0] as Array)
		var nodPart: MeshInstance3D = MeshInstance3D.new()
		nodPart.mesh = mshPart
		nodPart.material_override = arrPart[1] as ShaderMaterial
		nodPart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodSquare.add_child(nodPart)
	add_child(nodSquare)
	_dicShown[vc3iKey] = nodSquare
