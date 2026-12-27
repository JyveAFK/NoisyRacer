class_name RailView
extends Node3D
## Shows the railway of a real place (RailNet): tracks, platforms and station roofs near the camera, built by squares on
## worker threads and freed well behind it. Sleepers, and the names on the platforms, are only there close by.
##
## Drop it in: TownView adds one if the place has a railway. It needs nodTerrain, nodSides and objRails set before it
## enters the tree.

const FLT_SQUARE: float = 200.0
## Tracks are seen up to the second distance, from the first on they fade (m); the same for their sleepers.
const VC2_FADE: Vector2 = Vector2(1300.0, 1500.0)
const VC2_FADE_SLEEPERS: Vector2 = Vector2(150.0, 210.0)
## Built this much before they are seen, and freed this much after (m).
const FLT_AHEAD: float = 60.0
const FLT_BEHIND: float = 160.0
const INT_AT_ONCE: int = 2
## A track is listed in squares by lengths of so many points.
const INT_PIECE: int = 16
## Squares this near throw shadows (m).
const FLT_SHADOWS: float = 260.0

var nodTerrain: NoiseTerrain
var nodSides: RoadSideView
var objRails: RailNet

var _matTracks: ShaderMaterial = null
var _matSleepers: ShaderMaterial = null
## Square -> [track, first point, last point, ...]; and what has a middle there: numbers in objRails' lists.
var _dicTracks: Dictionary[Vector2i, PackedInt32Array] = {}
var _dicBuffers: Dictionary[Vector2i, PackedInt32Array] = {}
var _dicPlatforms: Dictionary[Vector2i, PackedInt32Array] = {}
var _dicSheds: Dictionary[Vector2i, PackedInt32Array] = {}
var _dicAll: Dictionary[Vector2i, bool] = {}
## Vector3i(square x, square z, 1 for the sleepers) -> its Node3D.
var _dicShown: Dictionary[Vector3i, Node3D] = {}
var _dicBuilding: Dictionary[Vector3i, int] = {}
var _vc3iQueue: Array[Vector3i] = []
## Made by the workers: {"key", "middle": Vector3, "mesh": Array, "words": see RoadPlaceMesh.arrWords}
var _arrDone: Array[Dictionary] = []
var _mtxDone: Mutex = Mutex.new()
var _vc2Looked: Vector2 = Vector2.INF
## The worker that lays the tracks on the ground first, or -1 when that is done.
var _intSettling: int = -1


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for vc3iKey: Vector3i in _dicShown:
			_dicShown[vc3iKey].position -= vc3Offset
		share_look())
	_matTracks = nodSides.matSides.duplicate() as ShaderMaterial
	_matSleepers = nodSides.matSides.duplicate() as ShaderMaterial
	share_look()
	for intTrack: int in objRails.arrTracks.size():
		var objTrack: RailNet.Track = objRails.arrTracks[intTrack]
		var intLast: int = objTrack.vc2Points.size() - 1
		for intFrom: int in range(0, intLast, INT_PIECE):
			var intTo: int = mini(intFrom + INT_PIECE, intLast)
			_list(_dicTracks, objTrack.vc2Points[(intFrom + intTo) >> 1], [intTrack, intFrom, intTo])
	for intOne: int in objRails.arrBuffers.size():
		_list(_dicBuffers, objRails.arrBuffers[intOne].at as Vector2, [intOne])
	for intOne: int in objRails.arrPlatforms.size():
		var vc2Outline: PackedVector2Array = objRails.arrPlatforms[intOne].outline
		var vc2Mid: Vector2 = Vector2.ZERO
		for vc2At: Vector2 in vc2Outline:
			vc2Mid += vc2At / float(vc2Outline.size())
		_list(_dicPlatforms, vc2Mid, [intOne])
	for intOne: int in objRails.arrSheds.size():
		_list(_dicSheds, objRails.arrSheds[intOne].at as Vector2, [intOne])
	_intSettling = WorkerThreadPool.add_task(objRails.settle.bind(nodTerrain.settings.thread_copy()), false, "Railway")


func _exit_tree() -> void:
	if _intSettling >= 0:
		WorkerThreadPool.wait_for_task_completion(_intSettling)
		_intSettling = -1
	for vc3iKey: Vector3i in _dicBuilding:
		WorkerThreadPool.wait_for_task_completion(_dicBuilding[vc3iKey])
	_dicBuilding.clear()


func _list(dicSquares: Dictionary[Vector2i, PackedInt32Array], vc2At: Vector2, arrWhat: Array[int]) -> void:
	var vc2iSquare: Vector2i = Vector2i((vc2At / FLT_SQUARE).floor())
	var intHere: PackedInt32Array = dicSquares.get(vc2iSquare, PackedInt32Array())
	intHere.append_array(arrWhat)
	dicSquares[vc2iSquare] = intHere
	_dicAll[vc2iSquare] = true


## Squares still to come about the camera.
func is_building() -> bool:
	return _intSettling >= 0 or _vc2Looked == Vector2.INF or not _vc3iQueue.is_empty() or not _dicBuilding.is_empty()


## How many squares are there now: tracks, and sleepers.
func count_shown() -> Vector2i:
	var vc2iCount: Vector2i = Vector2i.ZERO
	for vc3iKey: Vector3i in _dicShown:
		vc2iCount[vc3iKey.z] += 1
	return vc2iCount


## The same look as the roadside, after that has changed.
func share_look() -> void:
	if _matTracks == null:
		return
	for matOne: ShaderMaterial in [_matTracks, _matSleepers]:
		for dicSetting: Dictionary in nodSides.matSides.shader.get_shader_uniform_list():
			var varValue: Variant = nodSides.matSides.get_shader_parameter(str(dicSetting.name))
			if varValue != null:
				matOne.set_shader_parameter(str(dicSetting.name), varValue)
		matOne.set_shader_parameter("world_origin", nodTerrain.get_origin())
		matOne.set_shader_parameter("fade", VC2_FADE if matOne == _matTracks else VC2_FADE_SLEEPERS)


func _process(_fltDelta: float) -> void:
	if _intSettling >= 0:
		if not WorkerThreadPool.is_task_completed(_intSettling):
			return
		WorkerThreadPool.wait_for_task_completion(_intSettling)
		_intSettling = -1
	var nodSeen: Camera3D = get_viewport().get_camera_3d()
	if nodSeen == null:
		return
	var vc3At: Vector3 = nodTerrain.to_world(nodSeen.global_position)
	var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z)
	if vc2At.distance_to(_vc2Looked) > 25.0:
		_vc2Looked = vc2At
		_choose()
	_add_finished()
	while _dicBuilding.size() < INT_AT_ONCE and not _vc3iQueue.is_empty():
		var vc3iKey: Vector3i = _vc3iQueue.pop_front()
		_dicBuilding[vc3iKey] = WorkerThreadPool.add_task(_build.bind(vc3iKey), false, "Railway")


## From the camera to the nearest edge of a square (m).
func _far_from(vc3iKey: Vector3i) -> float:
	var vc2Off: Vector2 = (_vc2Looked - (Vector2(float(vc3iKey.x), float(vc3iKey.y)) + Vector2(0.5, 0.5)) * FLT_SQUARE).abs() - Vector2(0.5, 0.5) * FLT_SQUARE
	return vc2Off.max(Vector2.ZERO).length()


## Frees what is too far off, and lists what to build, nearest first.
func _choose() -> void:
	for vc3iKey: Vector3i in _dicShown.keys():
		if _far_from(vc3iKey) > _reach(vc3iKey.z) + FLT_BEHIND:
			_dicShown[vc3iKey].queue_free()
			_dicShown.erase(vc3iKey)
		else:
			_set_shadows(vc3iKey)
	_vc3iQueue.clear()
	var vc2iHere: Vector2i = Vector2i((_vc2Looked / FLT_SQUARE).floor())
	for intSort: int in 2:
		var intReach: int = ceili(_reach(intSort) / FLT_SQUARE)
		for intU: int in range(vc2iHere.x - intReach, vc2iHere.x + intReach + 1):
			for intV: int in range(vc2iHere.y - intReach, vc2iHere.y + intReach + 1):
				var vc3iKey: Vector3i = Vector3i(intU, intV, intSort)
				var bolAny: bool = _dicAll.has(Vector2i(intU, intV)) if intSort == 0 else _dicTracks.has(Vector2i(intU, intV))
				if bolAny and _far_from(vc3iKey) < _reach(intSort) and not _dicShown.has(vc3iKey) and not _dicBuilding.has(vc3iKey):
					_vc3iQueue.append(vc3iKey)
	_vc3iQueue.sort_custom(func(vc3iA: Vector3i, vc3iB: Vector3i) -> bool: return _far_from(vc3iA) < _far_from(vc3iB))


static func _reach(intSort: int) -> float:
	return (VC2_FADE if intSort == 0 else VC2_FADE_SLEEPERS).y + FLT_AHEAD


## Only what stands up throws one: platforms and roofs.
func _set_shadows(vc3iKey: Vector3i) -> void:
	var bolShadow: bool = vc3iKey.z == 0 and _far_from(vc3iKey) < FLT_SHADOWS and (_dicPlatforms.has(Vector2i(vc3iKey.x, vc3iKey.y)) or _dicSheds.has(Vector2i(vc3iKey.x, vc3iKey.y)))
	(_dicShown[vc3iKey].get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bolShadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## On a worker thread.
func _build(vc3iKey: Vector3i) -> void:
	var vc2iSquare: Vector2i = Vector2i(vc3iKey.x, vc3iKey.y)
	var resLand: NoiseTerrainSettings = nodTerrain.settings.thread_copy() # Threads sharing one are slow.
	var objMesh: RailMesh = RailMesh.new()
	objMesh.vc3Middle = Vector3((float(vc3iKey.x) + 0.5) * FLT_SQUARE, 0.0, (float(vc3iKey.y) + 0.5) * FLT_SQUARE)
	objMesh.vc3Middle.y = roundf(resLand.height(objMesh.vc3Middle.x, objMesh.vc3Middle.z))
	var intTracks: PackedInt32Array = _dicTracks.get(vc2iSquare, PackedInt32Array())
	for intItem: int in range(0, intTracks.size(), 3):
		var objTrack: RailNet.Track = objRails.arrTracks[intTracks[intItem]]
		if vc3iKey.z == 1:
			objMesh.sleepers(objTrack, intTracks[intItem + 1], intTracks[intItem + 2])
		else:
			objMesh.track(objTrack, intTracks[intItem + 1], intTracks[intItem + 2])
	if vc3iKey.z == 0:
		for intOne: int in _dicBuffers.get(vc2iSquare, PackedInt32Array()):
			var fltBed: float = objRails.bed(objRails.arrBuffers[intOne].at as Vector2)
			if not is_nan(fltBed):
				objMesh.buffer(objRails.arrBuffers[intOne], fltBed)
		for intOne: int in _dicPlatforms.get(vc2iSquare, PackedInt32Array()):
			objMesh.platform(objRails.arrPlatforms[intOne], func(vc2At: Vector2) -> float:
				var fltBed: float = objRails.bed(vc2At)
				return (resLand.height(vc2At.x, vc2At.y) if is_nan(fltBed) else fltBed) + RailMesh.FLT_PLATFORM, objRails)
		for intOne: int in _dicSheds.get(vc2iSquare, PackedInt32Array()):
			var vc2At: Vector2 = objRails.arrSheds[intOne].at
			objMesh.shed(objRails.arrSheds[intOne], resLand.height(vc2At.x, vc2At.y), objRails)
	_mtxDone.lock()
	_arrDone.append({"key": vc3iKey, "middle": objMesh.vc3Middle, "mesh": objMesh.arrays(), "words": objMesh.arrWords})
	_mtxDone.unlock()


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
	var nodMesh: MeshInstance3D = MeshInstance3D.new()
	if not (dicDone.mesh as Array).is_empty():
		var mshSquare: ArrayMesh = ArrayMesh.new()
		mshSquare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dicDone.mesh as Array)
		nodMesh.mesh = mshSquare
	nodMesh.material_override = _matTracks if vc3iKey.z == 0 else _matSleepers
	nodSquare.add_child(nodMesh)
	for dicWords: Dictionary in dicDone.words as Array[Dictionary]:
		dicWords.at = (dicWords.at as Transform3D).translated(-(dicDone.middle as Vector3))
		nodSquare.add_child(RoadSideView.make_words(dicWords))
	add_child(nodSquare)
	_dicShown[vc3iKey] = nodSquare
	_set_shadows(vc3iKey)
