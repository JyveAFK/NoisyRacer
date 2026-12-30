class_name RealTownView
extends Node3D
## Shows the buildings of a real place (RealHouses): whole houses near the camera, and plain blocks from
## there to a few kilometres off. Both are built on worker threads by squares before they can be seen,
## and freed once they are well behind, so only the land about the player takes memory.
##
## Drop it in: TownView adds one when the land has real houses. It needs nodTerrain and nodSides set
## before it enters the tree, and objHouses.

## Whole houses come in squares this big (m), blocks in bigger ones. Both a whole number of RealHouses.FLT_SQUARE.
const FLT_NEAR_SQUARE: float = 200.0
const FLT_FAR_SQUARE: float = 800.0
## Houses give way to blocks between these distances (m).
const VC2_CHANGE: Vector2 = Vector2(430.0, 560.0)
## Built this much before that, and freed this much after it (m).
const FLT_AHEAD: float = 170.0
const FLT_BEHIND: float = 380.0
## Blocks are drawn up to here from the ground (m), and further by the second for every metre up.
const FLT_FAR: float = 3600.0
const FLT_FAR_UP: float = 5.0
const FLT_FAR_BEHIND: float = 900.0
## Doors, chimneys and the like: on houses this near a road of the game, seen up to here (m).
const FLT_TRIMMED: float = 40.0
const VC2_TRIMMINGS: Vector2 = Vector2(260.0, 330.0)
## Squares this near throw shadows (m).
const FLT_SHADOWS: float = 260.0
const INT_AT_ONCE: int = 3

var nodTerrain: NoiseTerrain
var nodSides: RoadSideView
var objHouses: RealHouses
var objGround: RoadGround

var _matNear: ShaderMaterial
var _matTrimmings: ShaderMaterial
var _matFar: ShaderMaterial
var _matCity: ShaderMaterial
## [with a ridge, with a flat roof, for a big city]: one block, a metre each way.
var _arrBlocks: Array[ArrayMesh] = []
## Squares that have buildings.
var _dicNearSquares: Dictionary = {}
var _dicFarSquares: Dictionary = {}
## Vector3i(square x, square z, 1 for far) -> its Node3D.
var _dicShown: Dictionary = {}
var _dicBuilding: Dictionary = {}
var _vc3iQueue: Array[Vector3i] = []
## Made by the workers: {"key", "middle": Vector3, "arrays" or "buffers"}
var _arrDone: Array[Dictionary] = []
var _mtxDone: Mutex = Mutex.new()
var _vc2Looked: Vector2 = Vector2.INF
var _fltFar: float = 0.0


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for vc3iKey: Vector3i in _dicShown:
			(_dicShown[vc3iKey] as Node3D).position -= vc3Offset
		share_look())
	_matNear = nodSides.matSides.duplicate() as ShaderMaterial
	_matTrimmings = nodSides.matSides.duplicate() as ShaderMaterial
	_matFar = nodSides.matSides.duplicate() as ShaderMaterial
	_matCity = nodSides.matSides.duplicate() as ShaderMaterial
	_arrBlocks = [_make_block(true), _make_block(false), _make_block(false, true)]
	for vc2iSquare: Vector2i in objHouses.squares():
		_dicNearSquares[_bigger(vc2iSquare, FLT_NEAR_SQUARE)] = true
		_dicFarSquares[_bigger(vc2iSquare, FLT_FAR_SQUARE)] = true
	share_look()


func _exit_tree() -> void:
	for vc3iKey: Vector3i in _dicBuilding:
		WorkerThreadPool.wait_for_task_completion(int(_dicBuilding[vc3iKey]))
	_dicBuilding.clear()


static func _bigger(vc2iSquare: Vector2i, fltSquare: float) -> Vector2i:
	return Vector2i((Vector2(vc2iSquare) * RealHouses.FLT_SQUARE / fltSquare).floor())


## Squares still to come about the camera.
func is_building() -> bool:
	return _vc2Looked == Vector2.INF or not _vc3iQueue.is_empty() or not _dicBuilding.is_empty()


## How many squares are there now: whole houses, and blocks.
func count_shown() -> Vector2i:
	var vc2iCount: Vector2i = Vector2i.ZERO
	for vc3iKey: Vector3i in _dicShown:
		vc2iCount[vc3iKey.z] += 1
	return vc2iCount


## The same look as the roadside, after that has changed.
func share_look() -> void:
	if _matNear == null:
		return
	for matOne: ShaderMaterial in [_matNear, _matTrimmings, _matFar, _matCity]:
		for dicSetting: Dictionary in nodSides.matSides.shader.get_shader_uniform_list():
			var varValue: Variant = nodSides.matSides.get_shader_parameter(str(dicSetting.name))
			if varValue != null:
				matOne.set_shader_parameter(str(dicSetting.name), varValue)
		matOne.set_shader_parameter("world_origin", nodTerrain.get_origin())
	_matNear.set_shader_parameter("fade", VC2_CHANGE)
	_matTrimmings.set_shader_parameter("fade", VC2_TRIMMINGS)
	for matOne: ShaderMaterial in [_matFar, _matCity]:
		matOne.set_shader_parameter("fade_in", VC2_CHANGE)
		matOne.set_shader_parameter("fade", Vector2(_fltFar * 0.85, _fltFar))
	_matCity.set_shader_parameter("unit_blocks", true)
	_matCity.set_shader_parameter("block_foot", RoadPlaces.FLT_FOOT)
	var colTop: Color = CityLook.flat_top()
	_matCity.set_shader_parameter("flat_top", Vector3(colTop.r, colTop.g, colTop.b))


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
		for matOne: ShaderMaterial in [_matFar, _matCity]:
			matOne.set_shader_parameter("fade", Vector2(_fltFar * 0.85, _fltFar))
		_choose()
	_add_finished()
	while _dicBuilding.size() < INT_AT_ONCE and not _vc3iQueue.is_empty():
		var vc3iKey: Vector3i = _vc3iQueue.pop_front()
		_dicBuilding[vc3iKey] = WorkerThreadPool.add_task(_build.bind(vc3iKey), false, "Real town")


## From the camera to the nearest edge of a square (m).
func _far_from(vc3iKey: Vector3i) -> float:
	var fltSquare: float = FLT_FAR_SQUARE if vc3iKey.z == 1 else FLT_NEAR_SQUARE
	var vc2Off: Vector2 = (_vc2Looked - (Vector2(float(vc3iKey.x), float(vc3iKey.y)) + Vector2(0.5, 0.5)) * fltSquare).abs() - Vector2(0.5, 0.5) * fltSquare
	return vc2Off.max(Vector2.ZERO).length()


## Frees what is too far off, and lists what to build, nearest first.
func _choose() -> void:
	for vc3iKey: Vector3i in _dicShown.keys():
		var fltOff: float = _far_from(vc3iKey)
		if fltOff > (_fltFar + FLT_FAR_BEHIND if vc3iKey.z == 1 else VC2_CHANGE.y + FLT_BEHIND):
			(_dicShown[vc3iKey] as Node3D).queue_free()
			_dicShown.erase(vc3iKey)
		elif vc3iKey.z == 0:
			_set_shadows(_dicShown[vc3iKey] as Node3D, fltOff)
	_vc3iQueue.clear()
	_list(0, FLT_NEAR_SQUARE, VC2_CHANGE.y + FLT_AHEAD, _dicNearSquares)
	_list(1, FLT_FAR_SQUARE, _fltFar + FLT_AHEAD, _dicFarSquares)
	_vc3iQueue.sort_custom(func(vc3iA: Vector3i, vc3iB: Vector3i) -> bool: return _far_from(vc3iA) + float(vc3iA.z) * 150.0 < _far_from(vc3iB) + float(vc3iB.z) * 150.0)


func _list(intFar: int, fltSquare: float, fltReach: float, dicSquares: Dictionary) -> void:
	var vc2iHere: Vector2i = Vector2i((_vc2Looked / fltSquare).floor())
	var intReach: int = ceili(fltReach / fltSquare)
	for intU: int in range(vc2iHere.x - intReach, vc2iHere.x + intReach + 1):
		for intV: int in range(vc2iHere.y - intReach, vc2iHere.y + intReach + 1):
			var vc3iKey: Vector3i = Vector3i(intU, intV, intFar)
			if dicSquares.has(Vector2i(intU, intV)) and _far_from(vc3iKey) < fltReach and not _dicShown.has(vc3iKey) and not _dicBuilding.has(vc3iKey):
				_vc3iQueue.append(vc3iKey)


## On a worker thread.
func _build(vc3iKey: Vector3i) -> void:
	var fltSquare: float = FLT_FAR_SQUARE if vc3iKey.z == 1 else FLT_NEAR_SQUARE
	var intEach: int = roundi(fltSquare / RealHouses.FLT_SQUARE)
	var resLand: IslandSettings = nodTerrain.settings.thread_copy() as IslandSettings # Threads sharing one are slow.
	var vc3Middle: Vector3 = Vector3((float(vc3iKey.x) + 0.5) * fltSquare, 0.0, (float(vc3iKey.y) + 0.5) * fltSquare)
	vc3Middle.y = roundf(resLand.height(vc3Middle.x, vc3Middle.z))
	var cbGround: Callable = func(fltX: float, fltZ: float) -> float: # What is in a dock is a boat.
		return maxf(resLand.ride_height(fltX, fltZ), resLand.water_level(fltX, fltZ))
	var objWater: PlaceWater = (resLand as PlaceSettings).real_water() if resLand is PlaceSettings else null
	var arrAll: Array[RoadPlaces.House] = []
	var arrTrimmed: Array[RoadPlaces.House] = []
	var arrOwn: Array[RoadPlaces.House] = [] # With a model that the map file has itself.
	var arrCity: Array[RoadPlaces.House] = [] # Far off: see CityMesh.far_blocks().
	for intU: int in intEach:
		for intV: int in intEach:
			for intBox: int in objHouses.boxes_in(Vector2i(vc3iKey.x * intEach + intU, vc3iKey.y * intEach + intV)):
				var objHouse: RoadPlaces.House = objHouses.house(intBox, cbGround)
				if objWater != null:
					BargeMesh.launch(objHouse, objWater)
				if vc3iKey.z == 1 and objHouse.intKind in [RealHouses.Kind.CANOPY, RealHouses.Kind.CARPARK]: # As a block it would be a hall.
					continue
				if vc3iKey.z == 0 and objHouses.has_model(intBox) and not objHouse.bolAfloat:
					arrOwn.append(objHouse)
					continue
				if CityMesh.is_city(objHouse.intKind):
					if not objHouses.is_on_tunnel(intBox): # (No street goes past those.)
						CityMesh.find_shown(objHouse, objGround)
					(arrCity if vc3iKey.z == 1 else arrAll).append(objHouse)
					if vc3iKey.z == 0 and BritishMesh.is_british(objHouse) and objHouse.intShown >= 0:
						arrTrimmed.append(objHouse)
					continue
				arrAll.append(objHouse)
				var objTower: RoadPlaces.House = RoadKindMesh.far_tower(objHouse) if vc3iKey.z == 1 and not objHouses.has_model(intBox) else null
				if objTower != null:
					arrAll.append(objTower)
				if RoadKindMesh.is_special(objHouse.intKind):
					if vc3iKey.z == 0 and (objHouse.bolMain or objHouse.intKind in [RealHouses.Kind.CHURCH, RealHouses.Kind.BRICK_CHURCH, RealHouses.Kind.CARPARK]):
						arrTrimmed.append(objHouse)
				elif vc3iKey.z == 0 and objHouses.kind(intBox) == RealHouses.Kind.HOUSE and not objHouses.is_wing(intBox) and objHouse.intWindows >= 2 and objGround.distance(objHouse.trnAt.origin.x, objHouse.trnAt.origin.z) < FLT_TRIMMED:
					arrTrimmed.append(objHouse)
	var dicDone: Dictionary = {"key": vc3iKey, "middle": vc3Middle}
	if vc3iKey.z == 1:
		dicDone["buffers"] = [_blocks(arrAll, vc3Middle, true), _blocks(arrAll, vc3Middle, false), CityMesh.far_blocks(arrCity, vc3Middle)]
	else:
		var objTrimmings: CityMesh = BritishMesh.new()
		dicDone["arrays"] = [BritishMesh.new().shells(arrAll, vc3Middle), objTrimmings.trimmings(arrTrimmed, vc3Middle), MapModelMesh.new().buildings(arrOwn, objHouses.dicModels, vc3Middle)]
		dicDone["words"] = objTrimmings.arrWords
	_mtxDone.lock()
	_arrDone.append(dicDone)
	_mtxDone.unlock()


## Where the blocks go, as a MultiMesh wants it: three rows of a transform and a colour for each.
func _blocks(arrHouses: Array[RoadPlaces.House], vc3Middle: Vector3, bolRidge: bool) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	for objHouse: RoadPlaces.House in arrHouses:
		if (objHouse.fltRoof > 0.0) != bolRidge:
			continue
		var fltHigh: float = objHouse.vc3Size.y + objHouse.fltRoof + RoadPlaces.FLT_FOOT
		var vc3X: Vector3 = objHouse.trnAt.basis.x * objHouse.vc3Size.x
		var vc3Z: Vector3 = objHouse.trnAt.basis.z * objHouse.vc3Size.z
		var vc3At: Vector3 = objHouse.trnAt.origin - vc3Middle
		var colWall: Color = objHouse.colWall
		fltOut.append_array([vc3X.x, 0.0, vc3Z.x, vc3At.x, 0.0, fltHigh, 0.0, vc3At.y - RoadPlaces.FLT_FOOT, vc3X.z, 0.0, vc3Z.z, vc3At.z, 1.0, colWall.r, colWall.g, colWall.b])
	return fltOut


func _add_finished() -> void:
	_mtxDone.lock()
	var dicDone: Dictionary = {} if _arrDone.is_empty() else _arrDone.pop_front() as Dictionary
	_mtxDone.unlock()
	if dicDone.is_empty():
		return
	var vc3iKey: Vector3i = dicDone.key
	WorkerThreadPool.wait_for_task_completion(int(_dicBuilding[vc3iKey]))
	_dicBuilding.erase(vc3iKey)
	var nodSquare: Node3D = Node3D.new()
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodSquare.position = (dicDone.middle as Vector3) - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	if vc3iKey.z == 1:
		for intSort: int in 3:
			_add_blocks(nodSquare, dicDone.buffers[intSort] as PackedFloat32Array, _arrBlocks[intSort], _matCity if intSort == 2 else _matFar)
	else:
		for intPart: int in 3:
			_add_mesh(nodSquare, dicDone.arrays[intPart] as Array, _matTrimmings if intPart == 1 else _matNear)
		for dicWords: Dictionary in dicDone.words as Array[Dictionary]:
			nodSquare.add_child(RoadSideView.make_words(dicWords))
		_set_shadows(nodSquare, _far_from(vc3iKey))
	add_child(nodSquare)
	_dicShown[vc3iKey] = nodSquare


func _add_mesh(nodSquare: Node3D, arrMesh: Array, matLook: ShaderMaterial) -> void:
	if arrMesh.is_empty():
		return
	var mshHouses: ArrayMesh = ArrayMesh.new()
	mshHouses.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	var nodHouses: MeshInstance3D = MeshInstance3D.new()
	nodHouses.mesh = mshHouses
	nodHouses.material_override = matLook
	nodSquare.add_child(nodHouses)


func _add_blocks(nodSquare: Node3D, fltBuffer: PackedFloat32Array, mshBlock: ArrayMesh, matLook: ShaderMaterial) -> void:
	if fltBuffer.is_empty():
		return
	var mshBlocks: MultiMesh = MultiMesh.new()
	mshBlocks.transform_format = MultiMesh.TRANSFORM_3D
	mshBlocks.use_colors = true
	mshBlocks.mesh = mshBlock
	mshBlocks.instance_count = fltBuffer.size() >> 4
	mshBlocks.buffer = fltBuffer
	var nodBlocks: MultiMeshInstance3D = MultiMeshInstance3D.new()
	nodBlocks.multimesh = mshBlocks
	nodBlocks.material_override = matLook
	nodBlocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodSquare.add_child(nodBlocks)


func _set_shadows(nodSquare: Node3D, fltOff: float) -> void:
	for nodPart: Node in nodSquare.get_children():
		if nodPart is Label3D:
			(nodPart as Label3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		(nodPart as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if fltOff < FLT_SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A plain house in the colour of its instance, a metre long, wide and high. For a city that says what it is made of too.
static func _make_block(bolRidge: bool, bolCity: bool = false) -> ArrayMesh:
	var fltEaves: float = 0.76 if bolRidge else 1.0
	var srfBlock: SurfaceTool = SurfaceTool.new()
	srfBlock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colWalls: Color = Color(float(RoadSideMesh.Stuff.RENDER) / 32.0, 0.92, 0.92, 0.92)
	var colRoof: Color = Color(float(RoadSideMesh.Stuff.RENDER) / 32.0, 0.62, 0.58, 0.6)
	if bolCity:
		colWalls = Color.WHITE
		colRoof = Color.WHITE
	for fltFace: float in [1.0, -1.0]:
		var fltX: float = 0.5 * fltFace
		_side(srfBlock, [Vector3(-fltX, 0.0, fltX), Vector3(fltX, 0.0, fltX), Vector3(fltX, fltEaves, fltX), Vector3(-fltX, fltEaves, fltX)], Vector3(0.0, 0.0, fltFace), colWalls)
		_side(srfBlock, [Vector3(fltX, 0.0, fltX), Vector3(fltX, 0.0, -fltX), Vector3(fltX, fltEaves, -fltX), Vector3(fltX, fltEaves, fltX)], Vector3(fltFace, 0.0, 0.0), colWalls)
		if bolRidge:
			_side(srfBlock, [Vector3(fltX, fltEaves, fltX), Vector3(fltX, fltEaves, -fltX), Vector3(fltX, 1.0, 0.0)], Vector3(fltFace, 0.0, 0.0), colWalls)
			_side(srfBlock, [Vector3(-fltX, fltEaves, fltX), Vector3(fltX, fltEaves, fltX), Vector3(fltX, 1.0, 0.0), Vector3(-fltX, 1.0, 0.0)], Vector3(0.0, 0.9, 0.44 * fltFace), colRoof)
	if not bolRidge:
		_side(srfBlock, [Vector3(-0.5, 1.0, 0.5), Vector3(0.5, 1.0, 0.5), Vector3(0.5, 1.0, -0.5), Vector3(-0.5, 1.0, -0.5)], Vector3.UP, colRoof)
	return srfBlock.commit()


## Corners the other way round from Godot's front.
static func _side(srfBlock: SurfaceTool, arrCorners: Array[Vector3], vc3Out: Vector3, colSide: Color) -> void:
	for intCorner: int in range(1, arrCorners.size() - 1):
		for vc3At: Vector3 in [arrCorners[0], arrCorners[intCorner + 1], arrCorners[intCorner]]:
			srfBlock.set_color(colSide)
			srfBlock.set_normal(vc3Out.normalized())
			srfBlock.set_uv(Vector2(vc3At.x + vc3At.z, vc3At.y) * 8.0)
			srfBlock.add_vertex(vc3At)
