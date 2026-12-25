class_name RoadView
extends Node3D
## Draws all the public roads: a strip of tarmac for every road, in pieces, and the tarmac and painted
## lines of every junction (RoadJunction, RoadPaint). All of them are kept, near and far, as together they are fewer triangles than one tree-
## covered hill, and the roads must show from the mountain.
##
## Drop it in: a Node3D with nodTerrain, a ShaderMaterial with game/shaders/road.gdshader and one with
## game/shaders/road_marks.gdshader. Call show_roads() once the island is prepared (Main does).

## Metres of road in one piece.
const FLT_PIECE: float = 400.0
## The wheel tracks fade in over this far out of a junction (m).
const FLT_WEAR: float = 6.0
## A junction's lines are drawn up to here (m).
const FLT_MARKS: float = 900.0
## The tarmac's edges go down this far, so no gap shows beside it (m).
const FLT_SKIRT: float = 0.3
## Settings of the ground's material that the tarmac needs too, for the shadows of the clouds.
const ARR_SHARED: Array[String] = ["detail_noise", "sun_direction", "cloud_shadow_strength", "clouds_enabled", "cloud_noise", "cloud_scale", "cloud_coverage", "cloud_softness", "cloud_wisp", "cloud_base", "cloud_thickness", "cloud_wind", "world_origin"]

@export var nodTerrain: NoiseTerrain
@export var matRoad: ShaderMaterial
@export var matMarks: ShaderMaterial

## The drawn pieces.
var _arrPieces: Array[MeshInstance3D] = []


func _ready() -> void:
	nodTerrain.origin_shifted.connect(_on_origin_shifted)


func show_roads(objNet: RoadNet) -> void:
	for nodOld: Node in get_children():
		nodOld.queue_free()
	_arrPieces.clear()
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		var intLast: int = objRoad.vc3Points.size() - 1
		var bytBuiltUp: PackedByteArray = built_up(objNet, intRoad)
		var bytMiddles: PackedByteArray = RoadPaint.middles(objRoad, bytBuiltUp, objNet.roads_at(objRoad.intFrom).size() > 2, objNet.roads_at(objRoad.intTo).size() > 2)
		var intEach: int = roundi(FLT_PIECE / objRoad.fltStep)
		for intFrom: int in range(0, intLast, intEach):
			_add_strip(objRoad, intFrom, mini(intFrom + intEach, intLast), bytBuiltUp, bytMiddles, objNet.turn_at(objRoad, true), objRoad.length() - objNet.turn_at(objRoad, false))
	for objJunction: RoadJunction in objNet.arrJunctions:
		_add_junction(objNet, objJunction)
	share_look()


## Copies the clouds and the sun from the ground's material. Again after changing those.
func share_look() -> void:
	for strName: String in ARR_SHARED:
		var varValue: Variant = nodTerrain.terrain_material.get_shader_parameter(strName)
		if varValue != null:
			matRoad.set_shader_parameter(strName, varValue)
			matMarks.set_shader_parameter(strName, varValue)
	matRoad.set_shader_parameter("half_width", RoadNet.FLT_HALF_WIDTH)


## For every point of a road, 1 where people live beside the stretch from there to the next.
static func built_up(objNet: RoadNet, intRoad: int) -> PackedByteArray:
	var objRoad: RoadLine = objNet.arrRoads[intRoad]
	var bytOut: PackedByteArray = PackedByteArray()
	bytOut.resize(objRoad.vc3Points.size())
	for dicStretch: Dictionary in objNet.objSides.arrStretches[intRoad]:
		if RoadSides.is_built_up(dicStretch.kind):
			for intPoint: int in range(ceili(float(dicStretch.from) / objRoad.fltStep), mini(ceili(float(dicStretch.to) / objRoad.fltStep), bytOut.size())):
				bytOut[intPoint] = 1
	return bytOut


func _on_origin_shifted(vc3Offset: Vector3) -> void:
	for nodPiece: MeshInstance3D in _arrPieces:
		nodPiece.position -= vc3Offset
	share_look()


func _add_strip(objRoad: RoadLine, intFrom: int, intTo: int, bytBuiltUp: PackedByteArray, bytMiddles: PackedByteArray, fltStart: float, fltEnd: float) -> void:
	var vc3Points: PackedVector3Array = objRoad.vc3Points
	var vc3Middle: Vector3 = vc3Points[(intFrom + intTo) >> 1].round()
	var vc3Vertices: PackedVector3Array = PackedVector3Array()
	var vc3Normals: PackedVector3Array = PackedVector3Array()
	var vc2Uvs: PackedVector2Array = PackedVector2Array()
	var colPaint: PackedColorArray = PackedColorArray()
	var intIndices: PackedInt32Array = PackedInt32Array()
	var vc2Wider: PackedVector2Array = PackedVector2Array()
	# Where it is cut: at every point, and where the junctions begin.
	var fltCuts: PackedFloat32Array = PackedFloat32Array()
	for intPoint: int in range(intFrom, intTo + 1):
		var fltAt: float = float(intPoint) * objRoad.fltStep
		if fltAt < fltStart and fltAt + objRoad.fltStep > fltStart and intPoint < intTo:
			fltCuts.append(fltStart)
		elif fltAt > fltEnd and fltAt - objRoad.fltStep < fltEnd and intPoint > intFrom:
			fltCuts.append(fltEnd)
		elif fltAt >= fltStart and fltAt <= fltEnd:
			fltCuts.append(fltAt)
	var colLast: Color = Color.TRANSPARENT
	for intCut: int in fltCuts.size():
		var fltAt: float = fltCuts[intCut]
		var fltHalf: float = objRoad.half(fltAt)
		var vc3Along: Vector3 = (objRoad.at(fltAt + objRoad.fltStep) - objRoad.at(fltAt - objRoad.fltStep)).normalized()
		var vc3Right: Vector3 = Vector3(-vc3Along.z, 0.0, vc3Along.x).normalized()
		var vc3Up: Vector3 = vc3Right.cross(vc3Along)
		# What is painted from here to the next cut. Where that changes the row is there twice, so that
		# one never blends into the other.
		var colNext: Color = colLast
		if intCut < fltCuts.size() - 1:
			var intHere: int = floori((fltAt + fltCuts[intCut + 1]) * 0.5 / objRoad.fltStep)
			colNext = Color(0.0, float(bytMiddles[intHere]) * 0.5, float(bytBuiltUp[intHere]))
		var arrRows: Array[Color] = [colNext]
		if intCut > 0 and colNext != colLast:
			arrRows = [colLast, colNext]
		for intRow: int in arrRows.size():
			var colHere: Color = arrRows[intRow]
			colHere.r = smoothstep(0.0, FLT_WEAR, minf(fltAt - fltStart, fltEnd - fltAt))
			for intSide: int in 4:
				var fltAcross: float = [-fltHalf - 0.12, -fltHalf, fltHalf, fltHalf + 0.12][intSide]
				var fltDown: float = FLT_SKIRT if intSide == 0 or intSide == 3 else 0.0
				vc3Vertices.append(objRoad.at(fltAt) - vc3Middle + vc3Right * fltAcross - Vector3(0.0, fltDown, 0.0))
				vc3Normals.append(vc3Up)
				vc2Uvs.append(Vector2(fltAcross, fltAt))
				colPaint.append(colHere)
				vc2Wider.append(Vector2(fltHalf - RoadNet.FLT_HALF_WIDTH, 0.0))
		colLast = colNext
		if intCut < fltCuts.size() - 1:
			var intBase: int = vc3Vertices.size() - 4
			# The next row to join is the first one of the next cut.
			for intSide: int in 3:
				var intA: int = intBase + intSide
				intIndices.append_array([intA, intA + 4, intA + 1, intA + 1, intA + 4, intA + 5])
	if not intIndices.is_empty():
		_add_piece(vc3Middle, vc3Vertices, vc3Normals, vc2Uvs, colPaint, intIndices, vc2Wider)


## The tarmac where roads meet, with rounded corners, and the lines painted on it.
func _add_junction(objNet: RoadNet, objJunction: RoadJunction) -> void:
	var vc3Node: Vector3 = objJunction.vc3At
	var vc2Edge: PackedVector2Array = objJunction.outline(0.0)
	var vc3Vertices: PackedVector3Array = PackedVector3Array()
	var vc3Normals: PackedVector3Array = PackedVector3Array()
	var vc2Uvs: PackedVector2Array = PackedVector2Array()
	var colPaint: PackedColorArray = PackedColorArray()
	var intIndices: PackedInt32Array = Geometry2D.triangulate_polygon(vc2Edge)
	if intIndices.is_empty():
		push_warning("RoadView: the junction at %s has no tarmac" % vc3Node)
	for intCorner: int in range(0, intIndices.size(), 3): # All clockwise seen from above.
		var vc2A: Vector2 = vc2Edge[intIndices[intCorner]]
		if (vc2Edge[intIndices[intCorner + 1]] - vc2A).cross(vc2Edge[intIndices[intCorner + 2]] - vc2A) < 0.0:
			var intSwap: int = intIndices[intCorner + 1]
			intIndices[intCorner + 1] = intIndices[intCorner + 2]
			intIndices[intCorner + 2] = intSwap
	for vc2At: Vector2 in vc2Edge:
		vc3Vertices.append(Vector3(vc2At.x - vc3Node.x, 0.0, vc2At.y - vc3Node.z))
	# And down at the edges, as beside a road.
	var intEdge: int = vc2Edge.size()
	for vc2At: Vector2 in objJunction.outline(0.12):
		vc3Vertices.append(Vector3(vc2At.x - vc3Node.x, -FLT_SKIRT, vc2At.y - vc3Node.z))
	for intPoint: int in intEdge:
		var intNext: int = (intPoint + 1) % intEdge
		if not objJunction.is_mouth(vc2Edge[intPoint], vc2Edge[intNext]): # Not across a road.
			intIndices.append_array([intPoint, intEdge + intPoint, intNext, intNext, intEdge + intPoint, intEdge + intNext])
	for vc3At: Vector3 in vc3Vertices:
		vc3Normals.append(Vector3.UP)
		vc2Uvs.append(Vector2(RoadNet.FLT_HALF_WIDTH * 0.5, vc3At.x))
		colPaint.append(Color(0.0, 0.0, 0.0, 0.0))
	_add_piece(vc3Node, vc3Vertices, vc3Normals, vc2Uvs, colPaint, intIndices)
	var mshMarks: ArrayMesh = ArrayMesh.new()
	mshMarks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, RoadPaint.new().build(objJunction, objNet))
	var nodMarks: MeshInstance3D = _add_mesh(vc3Node, mshMarks, matMarks)
	nodMarks.name = "Marks%d" % objJunction.intNode
	nodMarks.visibility_range_end = FLT_MARKS


func _add_piece(vc3World: Vector3, vc3Vertices: PackedVector3Array, vc3Normals: PackedVector3Array, vc2Uvs: PackedVector2Array, colPaint: PackedColorArray, intIndices: PackedInt32Array, vc2Wider: PackedVector2Array = PackedVector2Array()) -> void:
	var arrMesh: Array = []
	arrMesh.resize(Mesh.ARRAY_MAX)
	arrMesh[Mesh.ARRAY_VERTEX] = vc3Vertices
	arrMesh[Mesh.ARRAY_NORMAL] = vc3Normals
	arrMesh[Mesh.ARRAY_TEX_UV] = vc2Uvs
	arrMesh[Mesh.ARRAY_COLOR] = colPaint
	arrMesh[Mesh.ARRAY_INDEX] = intIndices
	if not vc2Wider.is_empty():
		arrMesh[Mesh.ARRAY_TEX_UV2] = vc2Wider
	var mshPiece: ArrayMesh = ArrayMesh.new()
	mshPiece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	_add_mesh(vc3World, mshPiece, matRoad)


func _add_mesh(vc3World: Vector3, mshPiece: Mesh, matPiece: Material) -> MeshInstance3D:
	var nodPiece: MeshInstance3D = MeshInstance3D.new()
	nodPiece.mesh = mshPiece
	nodPiece.material_override = matPiece
	nodPiece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodPiece.position = vc3World - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
	add_child(nodPiece)
	_arrPieces.append(nodPiece)
	return nodPiece
