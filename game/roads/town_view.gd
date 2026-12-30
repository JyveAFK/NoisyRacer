class_name TownView
extends Node3D
## Shows the walls and roofs of every building on the island (RoadPlaces.arrHouses) at any distance, so
## that the towns can be seen from the mountain: about 16 triangles each, in one mesh for every square
## of FLT_SQUARE metres. RoadSideView adds the doors, chimneys and flowers of those near the camera.
## A real place has far too many for that: RealTownView does it there, and
## LandmarkView shows its bridges and landmarks, RailView its railway, WaterView its docks and rivers.
##
## Drop it in: a Node3D with nodTerrain and nodSides set. Call show_towns() once the island is prepared
## (Main does). It uses RoadSideView's material, with the distance it fades out at moved further away.

const FLT_SQUARE: float = 400.0
## Houses are drawn whole up to the first distance and gone by the second (m).
const VC2_FADE: Vector2 = Vector2(9000.0, 11000.0)
## Squares this near throw shadows (m).
const FLT_SHADOWS: float = 450.0

@export var nodTerrain: NoiseTerrain
@export var nodSides: RoadSideView

var _nodReal: RealTownView = null
var _nodLandmarks: LandmarkView = null
var _nodRails: RailView = null
var _nodWater: WaterView = null
var _matFar: ShaderMaterial
## The squares' meshes, and where their middles are in the world.
var _arrSquares: Array[MeshInstance3D] = []
var _vc3Middles: PackedVector3Array = PackedVector3Array()
var _intTask: int = -1
## Made by the worker: {"mesh": Array, "middle": Vector3}.
var _arrDone: Array[Dictionary] = []
var _fltWait: float = 0.0


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for nodSquare: MeshInstance3D in _arrSquares:
			nodSquare.position -= vc3Offset
		share_look())
	set_process(false)


func _exit_tree() -> void:
	if _intTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1


func show_towns(objNet: RoadNet) -> void:
	var bolPlace: bool = nodTerrain.settings is PlaceSettings
	if bolPlace or nodTerrain.settings is LakeSettings:
		_nodLandmarks = LandmarkView.new()
		_nodLandmarks.name = "Landmarks"
		_nodLandmarks.nodTerrain = nodTerrain
		_nodLandmarks.nodSides = nodSides
		add_child(_nodLandmarks)
	if not bolPlace and _nodLandmarks != null: # A lake has bridges, and nothing else of it.
		_nodLandmarks.show_all(objNet, [] as Array[Dictionary])
	if bolPlace:
		_nodLandmarks.show_all(objNet, (nodTerrain.settings as PlaceSettings).objPlace.arrLandmarks)
		_nodLandmarks.show_viaducts((nodTerrain.settings as PlaceSettings).objPlace.arrViaducts)
		_nodLandmarks.show_boats((nodTerrain.settings as PlaceSettings).objPlace.arrBoats)
		var objWater: PlaceWater = (nodTerrain.settings as PlaceSettings).real_water()
		if objWater != null:
			_nodWater = WaterView.new()
			_nodWater.name = "Water"
			_nodWater.nodTerrain = nodTerrain
			_nodWater.nodSides = nodSides
			add_child(_nodWater)
			_nodWater.show_all(objWater, objNet.objGround)
	if objNet.objRails != null:
		_nodRails = RailView.new()
		_nodRails.name = "Rails"
		_nodRails.nodTerrain = nodTerrain
		_nodRails.nodSides = nodSides
		_nodRails.objRails = objNet.objRails
		add_child(_nodRails)
	if objNet.objPlaces.objReal != null:
		_nodReal = RealTownView.new()
		_nodReal.name = "Real"
		_nodReal.nodTerrain = nodTerrain
		_nodReal.nodSides = nodSides
		_nodReal.objHouses = objNet.objPlaces.objReal
		_nodReal.objGround = objNet.objGround
		add_child(_nodReal)
		return
	_matFar = nodSides.matSides.duplicate() as ShaderMaterial
	share_look()
	_intTask = WorkerThreadPool.add_task(_build.bind(objNet.objPlaces.arrHouses), false, "Towns")
	set_process(true)


func is_building() -> bool:
	if _nodRails != null and _nodRails.is_building():
		return true
	return _nodReal.is_building() if _nodReal != null else _intTask >= 0


## The same look as the roadside, after that has changed.
func share_look() -> void:
	if _nodLandmarks != null:
		_nodLandmarks.share_look()
	if _nodRails != null:
		_nodRails.share_look()
	if _nodWater != null:
		_nodWater.share_look()
	if _nodReal != null:
		_nodReal.share_look()
	if _matFar == null:
		return
	for dicSetting: Dictionary in nodSides.matSides.shader.get_shader_uniform_list():
		var varValue: Variant = nodSides.matSides.get_shader_parameter(str(dicSetting.name))
		if varValue != null:
			_matFar.set_shader_parameter(str(dicSetting.name), varValue)
	_matFar.set_shader_parameter("fade", VC2_FADE)
	_matFar.set_shader_parameter("world_origin", nodTerrain.get_origin())


## On a worker thread.
func _build(arrHouses: Array[RoadPlaces.House]) -> void:
	var dicSquares: Dictionary = {}
	for objHouse: RoadPlaces.House in arrHouses:
		var vc2iSquare: Vector2i = Vector2i(floori(objHouse.trnAt.origin.x / FLT_SQUARE), floori(objHouse.trnAt.origin.z / FLT_SQUARE))
		if not dicSquares.has(vc2iSquare):
			var arrNew: Array[RoadPlaces.House] = []
			dicSquares[vc2iSquare] = arrNew
		(dicSquares[vc2iSquare] as Array[RoadPlaces.House]).append(objHouse)
	for vc2iSquare: Vector2i in dicSquares:
		var arrHere: Array[RoadPlaces.House] = dicSquares[vc2iSquare]
		var vc3Middle: Vector3 = Vector3((float(vc2iSquare.x) + 0.5) * FLT_SQUARE, roundf(arrHere[0].trnAt.origin.y), (float(vc2iSquare.y) + 0.5) * FLT_SQUARE)
		_arrDone.append({"mesh": RoadCivicMesh.new().shells(arrHere, vc3Middle), "middle": vc3Middle})


func _process(fltDelta: float) -> void:
	if _intTask >= 0:
		if not WorkerThreadPool.is_task_completed(_intTask):
			return
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1
		for dicDone: Dictionary in _arrDone:
			_add_square(dicDone.mesh as Array, dicDone.middle as Vector3)
		_arrDone.clear()
		_fltWait = 0.0
	_fltWait -= fltDelta
	if _fltWait > 0.0:
		return
	_fltWait = 0.5
	var nodSeen: Camera3D = get_viewport().get_camera_3d()
	if nodSeen == null:
		return
	var vc3At: Vector3 = nodTerrain.to_world(nodSeen.global_position)
	for intSquare: int in _arrSquares.size():
		var bolNear: bool = Vector2(_vc3Middles[intSquare].x - vc3At.x, _vc3Middles[intSquare].z - vc3At.z).length() < FLT_SHADOWS
		_arrSquares[intSquare].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bolNear else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_square(arrMesh: Array, vc3Middle: Vector3) -> void:
	var mshSquare: ArrayMesh = ArrayMesh.new()
	mshSquare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	var nodSquare: MeshInstance3D = MeshInstance3D.new()
	nodSquare.mesh = mshSquare
	nodSquare.material_override = _matFar
	nodSquare.visibility_range_end = VC2_FADE.y + FLT_SQUARE
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodSquare.position = vc3Middle - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	add_child(nodSquare)
	_arrSquares.append(nodSquare)
	_vc3Middles.append(vc3Middle)
