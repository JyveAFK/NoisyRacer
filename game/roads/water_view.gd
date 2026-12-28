class_name WaterView
extends Node3D
## Shows the docks and rivers inside a real place (PlaceWater), always there: the water, and the quay walls round the docks
## (WaterMesh). There are few enough of them to be made at the start. The sea is the terrain's own.
##
## Drop it in: TownView adds one if the place has any. It needs nodTerrain and nodSides set, then show_all().

## The water is seen as far as this, and the walls whole up to the first distance and gone by the second (m).
const FLT_SEEN: float = 11000.0
const VC2_FADE: Vector2 = Vector2(2600.0, 3000.0)
## A paved strip keeps this far from the level part of a road (m).
const FLT_FROM_ROAD: float = 0.3

var nodTerrain: NoiseTerrain
var nodSides: RoadSideView

var _matWater: ShaderMaterial = null
var _matWalls: ShaderMaterial = null


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for nodOne: Node in get_children():
			(nodOne as Node3D).position -= vc3Offset
		share_look())


## Returns how many waters there are.
func show_all(objWaters: PlaceWater, objGround: RoadGround) -> int:
	_matWater = ShaderMaterial.new()
	_matWater.shader = load("res://game/shaders/town_water.gdshader") as Shader
	_matWalls = nodSides.matSides.duplicate() as ShaderMaterial
	share_look()
	for objWater: PlaceWater.Water in objWaters.arrWaters:
		var vc3Middle: Vector3 = Vector3(objWater.arrRings[0].vc2Points[0].x, objWater.fltLevel, objWater.arrRings[0].vc2Points[0].y).round()
		var objMesh: WaterMesh = WaterMesh.new()
		objMesh.vc3Middle = vc3Middle
		_add(objMesh.surface(objWater), vc3Middle, _matWater, FLT_SEEN)
		objMesh = WaterMesh.new()
		objMesh.vc3Middle = vc3Middle
		_add(objMesh.quays(objWater, room.bind(objWaters, objGround)), vc3Middle, _matWalls, 0.0)
	return objWaters.arrWaters.size()


## How far back the strip behind a quay may go from here: to a road, or to half way over to other water.
static func room(vc2At: Vector2, vc2Out: Vector2, objWaters: PlaceWater, objGround: RoadGround) -> float:
	var fltRoom: float = 0.0
	while fltRoom < PlaceWater.FLT_QUAY:
		fltRoom += 0.5
		var vc2Here: Vector2 = vc2At + vc2Out * fltRoom
		var vc4Here: Vector4 = objWaters.find(vc2Here.x, vc2Here.y)
		if -vc4Here.x < fltRoom * 0.6 or (objGround != null and objGround.held(vc2Here.x + vc2Out.x * FLT_FROM_ROAD, vc2Here.y + vc2Out.y * FLT_FROM_ROAD) >= 1.0):
			return fltRoom - 0.5
	return PlaceWater.FLT_QUAY


func _add(arrMesh: Array, vc3Middle: Vector3, matLook: ShaderMaterial, fltSeen: float) -> void:
	if arrMesh.is_empty():
		return
	var mshOne: ArrayMesh = ArrayMesh.new()
	mshOne.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	var nodOne: MeshInstance3D = MeshInstance3D.new()
	nodOne.mesh = mshOne
	nodOne.material_override = matLook
	nodOne.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodOne.visibility_range_end = fltSeen
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodOne.position = vc3Middle - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	add_child(nodOne)


## The walls look as the roadside does, after that has changed.
func share_look() -> void:
	if _matWalls == null:
		return
	for dicSetting: Dictionary in nodSides.matSides.shader.get_shader_uniform_list():
		var varValue: Variant = nodSides.matSides.get_shader_parameter(str(dicSetting.name))
		if varValue != null:
			_matWalls.set_shader_parameter(str(dicSetting.name), varValue)
	_matWalls.set_shader_parameter("fade", VC2_FADE)
	_matWalls.set_shader_parameter("world_origin", nodTerrain.get_origin())
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	_matWater.set_shader_parameter("origin_wrap", Vector2(fposmod(vc2Origin.x, 1024.0), fposmod(vc2Origin.y, 1024.0)))
