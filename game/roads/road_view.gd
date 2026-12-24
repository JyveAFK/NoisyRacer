class_name RoadView
extends Node3D
## Draws all the public roads: a strip of tarmac for every road, in pieces, and a patch at every
## junction. All of them are kept, near and far, as together they are fewer triangles than one tree-
## covered hill, and the roads must show from the mountain.
##
## Drop it in: a Node3D with nodTerrain and a ShaderMaterial with game/shaders/road.gdshader. Call
## show_roads() once the island is prepared (Main does).

## Metres of road in one piece.
const FLT_PIECE: float = 400.0
## No paint this close to the middle of a junction, easing in over the next few metres (m).
const FLT_NO_PAINT: float = 24.0
## The tarmac's edges go down this far, so no gap shows beside it (m).
const FLT_SKIRT: float = 0.3
## Settings of the ground's material that the tarmac needs too, for the shadows of the clouds.
const ARR_SHARED: Array[String] = ["detail_noise", "sun_direction", "cloud_shadow_strength", "clouds_enabled", "cloud_noise", "cloud_scale", "cloud_coverage", "cloud_softness", "cloud_wisp", "cloud_base", "cloud_thickness", "cloud_wind", "world_origin"]

@export var nodTerrain: NoiseTerrain
@export var matRoad: ShaderMaterial

## The drawn pieces.
var _arrPieces: Array[MeshInstance3D] = []


func _ready() -> void:
	nodTerrain.origin_shifted.connect(_on_origin_shifted)


func show_roads(objNet: RoadNet) -> void:
	for nodOld: Node in get_children():
		nodOld.queue_free()
	_arrPieces.clear()
	for objRoad: RoadLine in objNet.arrRoads:
		var intLast: int = objRoad.vc3Points.size() - 1
		var intEach: int = roundi(FLT_PIECE / objRoad.fltStep)
		for intFrom: int in range(0, intLast, intEach):
			_add_strip(objRoad, intFrom, mini(intFrom + intEach, intLast))
	for intNode: int in objNet.arrNodes.size():
		_add_junction(objNet, intNode)
	share_look()


## Copies the clouds and the sun from the ground's material. Again after changing those.
func share_look() -> void:
	for strName: String in ARR_SHARED:
		var varValue: Variant = nodTerrain.terrain_material.get_shader_parameter(strName)
		if varValue != null:
			matRoad.set_shader_parameter(strName, varValue)
	matRoad.set_shader_parameter("half_width", RoadNet.FLT_HALF_WIDTH)


func _on_origin_shifted(vc3Offset: Vector3) -> void:
	for nodPiece: MeshInstance3D in _arrPieces:
		nodPiece.position -= vc3Offset
	share_look()


func _add_strip(objRoad: RoadLine, intFrom: int, intTo: int) -> void:
	var vc3Points: PackedVector3Array = objRoad.vc3Points
	var vc3Middle: Vector3 = vc3Points[(intFrom + intTo) >> 1].round()
	var vc3Vertices: PackedVector3Array = PackedVector3Array()
	var vc3Normals: PackedVector3Array = PackedVector3Array()
	var vc2Uvs: PackedVector2Array = PackedVector2Array()
	var colPaint: PackedColorArray = PackedColorArray()
	var intIndices: PackedInt32Array = PackedInt32Array()
	var fltHalf: float = RoadNet.FLT_HALF_WIDTH
	for intPoint: int in range(intFrom, intTo + 1):
		var vc3Along: Vector3 = (vc3Points[mini(intPoint + 1, vc3Points.size() - 1)] - vc3Points[maxi(intPoint - 1, 0)]).normalized()
		var vc3Right: Vector3 = Vector3(-vc3Along.z, 0.0, vc3Along.x).normalized()
		var vc3Up: Vector3 = vc3Right.cross(vc3Along)
		var fltAt: float = float(intPoint) * objRoad.fltStep
		var fltIn: float = minf(fltAt, objRoad.length() - fltAt)
		var colHere: Color = Color(smoothstep(FLT_NO_PAINT, FLT_NO_PAINT + 4.0, fltIn), 0.0, 0.0)
		for intSide: int in 4:
			var fltAcross: float = [-fltHalf - 0.12, -fltHalf, fltHalf, fltHalf + 0.12][intSide]
			var fltDown: float = FLT_SKIRT if intSide == 0 or intSide == 3 else 0.0
			vc3Vertices.append(vc3Points[intPoint] - vc3Middle + vc3Right * fltAcross - Vector3(0.0, fltDown, 0.0))
			vc3Normals.append(vc3Up)
			vc2Uvs.append(Vector2(fltAcross, fltAt))
			colPaint.append(colHere)
		if intPoint < intTo:
			var intBase: int = (intPoint - intFrom) * 4
			for intSide: int in 3:
				var intA: int = intBase + intSide
				intIndices.append_array([intA, intA + 4, intA + 1, intA + 1, intA + 4, intA + 5])
	_add_piece(vc3Middle, vc3Vertices, vc3Normals, vc2Uvs, colPaint, intIndices)


## The tarmac between each two roads that meet, with the inside of the turn rounded off.
func _add_junction(objNet: RoadNet, intNode: int) -> void:
	var vc3Node: Vector3 = objNet.arrNodes[intNode].at
	var arrWays: Array[Vector3] = []
	for dicEnd: Dictionary in objNet.roads_at(intNode):
		arrWays.append(objNet.out_of(dicEnd, RoadRoute.FLT_TURN))
	arrWays.sort_custom(func(vc3A: Vector3, vc3B: Vector3) -> bool:
		return atan2(vc3A.z - vc3Node.z, vc3A.x - vc3Node.x) < atan2(vc3B.z - vc3Node.z, vc3B.x - vc3Node.x))
	var vc3Vertices: PackedVector3Array = PackedVector3Array()
	var vc3Normals: PackedVector3Array = PackedVector3Array()
	var vc2Uvs: PackedVector2Array = PackedVector2Array()
	var colPaint: PackedColorArray = PackedColorArray()
	var intIndices: PackedInt32Array = PackedInt32Array()
	var vc3Lift: Vector3 = Vector3(0.0, 0.03, 0.0) # Just over the strips, so they don't flicker.
	for intWay: int in arrWays.size():
		var vc3A: Vector3 = arrWays[intWay]
		var vc3B: Vector3 = arrWays[(intWay + 1) % arrWays.size()]
		var fltBetween: float = Vector2(vc3A.x - vc3Node.x, vc3A.z - vc3Node.z).angle_to(Vector2(vc3B.x - vc3Node.x, vc3B.z - vc3Node.z))
		var vc3Edge: PackedVector3Array = PackedVector3Array()
		if fltBetween > 0.0 and fltBetween < deg_to_rad(150.0):
			vc3Edge = RoadNet.corner(vc3Node, vc3A, vc3B, RoadNet.FLT_HALF_WIDTH)
		else: # The outside of a bend: round it off beside the middle.
			var fltStart: float = atan2(vc3A.z - vc3Node.z, vc3A.x - vc3Node.x)
			var fltSweep: float = fposmod(fltBetween, TAU)
			for intStep: int in 13:
				var vc2Out: Vector2 = Vector2.from_angle(fltStart + fltSweep * float(intStep) / 12.0) * RoadNet.FLT_HALF_WIDTH
				vc3Edge.append(vc3Node + Vector3(vc2Out.x, 0.0, vc2Out.y))
		var intBase: int = vc3Vertices.size()
		vc3Vertices.append(vc3Lift)
		for vc3At: Vector3 in vc3Edge:
			vc3Vertices.append(vc3At - vc3Node + vc3Lift)
		for intPoint: int in range(1, vc3Edge.size()):
			intIndices.append_array([intBase, intBase + intPoint, intBase + intPoint + 1])
	for vc3At: Vector3 in vc3Vertices:
		vc3Normals.append(Vector3.UP)
		vc2Uvs.append(Vector2(RoadNet.FLT_HALF_WIDTH * 0.5, vc3At.x))
		colPaint.append(Color.BLACK)
	_add_piece(vc3Node, vc3Vertices, vc3Normals, vc2Uvs, colPaint, intIndices)


func _add_piece(vc3World: Vector3, vc3Vertices: PackedVector3Array, vc3Normals: PackedVector3Array, vc2Uvs: PackedVector2Array, colPaint: PackedColorArray, intIndices: PackedInt32Array) -> void:
	var arrMesh: Array = []
	arrMesh.resize(Mesh.ARRAY_MAX)
	arrMesh[Mesh.ARRAY_VERTEX] = vc3Vertices
	arrMesh[Mesh.ARRAY_NORMAL] = vc3Normals
	arrMesh[Mesh.ARRAY_TEX_UV] = vc2Uvs
	arrMesh[Mesh.ARRAY_COLOR] = colPaint
	arrMesh[Mesh.ARRAY_INDEX] = intIndices
	var mshPiece: ArrayMesh = ArrayMesh.new()
	mshPiece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	var nodPiece: MeshInstance3D = MeshInstance3D.new()
	nodPiece.mesh = mshPiece
	nodPiece.material_override = matRoad
	nodPiece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodPiece.position = vc3World - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	add_child(nodPiece)
	_arrPieces.append(nodPiece)
