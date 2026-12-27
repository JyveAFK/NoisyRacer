class_name MapRoads
extends Node2D
## Every road of the land as thin lines, for the small map: meshes made once, by squares, that are only moved, turned
## and scaled after that. (Godot's own antialiased lines are made anew each frame, piece by piece: with the streets
## of a town that took longer than drawing the land.)
##
## Drop it in: under what it is drawn on, with fltThick, colLines and bolLanes set. Call show_net() with the roads,
## then place() with where they go: from metres on the land to the parent's pixels. A second one of these with
## objShared set uses the first one's meshes.

## The meshes' squares (m): those out of sight are not drawn.
const FLT_SQUARE: float = 1000.0
## Points less than this off the line between their neighbours are left out (m).
const FLT_SAME: float = 1.0
const INT_MOST_SAME: int = 25
const FLT_SOFT: float = 0.75                    # the lines fade over this much either side of their edge (pixels)
const STR_SHADER: String = "shader_type canvas_item;
// VERTEX is on the middle of a line, UV points to its side and COLOR.r says which side: 0 or 1.
uniform vec4 paint : source_color;
uniform float half_line; // pixels
uniform float soft; // pixels
uniform float pixels; // pixels in a metre
varying float off;
void vertex() {
	VERTEX += UV * (half_line + soft) / pixels;
	off = (COLOR.r * 2.0 - 1.0) * (half_line + soft);
}
void fragment() {
	COLOR = vec4(paint.rgb, paint.a * clamp((half_line + soft - abs(off)) / (soft * 2.0), 0.0, 1.0));
}"

## The lines within one square, two triangles for each piece.
class Square:
	var vc2At: PackedVector2Array = PackedVector2Array()
	var vc2Sides: PackedVector2Array = PackedVector2Array()
	var colWhich: PackedColorArray = PackedColorArray()

static var _shdLines: Shader = null

var fltThick: float = 2.0
var colLines: Color = Color.WHITE
## The small lanes of a real place too?
var bolLanes: bool = true
var objShared: MapRoads = null

## [mesh, where its square begins (Vector2), are these lanes], of the roads they were made for.
var arrMeshes: Array[Array] = []
var _objNet: RoadNet = null
var _matLines: ShaderMaterial = ShaderMaterial.new()
var _intTask: int = -1
## Made by the worker: [arrays, square, are these lanes].
var _arrMade: Array[Array] = []
var _intShown: int = 0


func _ready() -> void:
	if _shdLines == null:
		_shdLines = Shader.new()
		_shdLines.code = STR_SHADER
	_matLines.shader = _shdLines
	_matLines.set_shader_parameter("paint", colLines)
	_matLines.set_shader_parameter("half_line", fltThick * 0.5)
	_matLines.set_shader_parameter("soft", FLT_SOFT)


func _exit_tree() -> void:
	if _intTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1


func show_net(objNet: RoadNet) -> void:
	if objNet == _objNet:
		return
	_exit_tree()
	_objNet = objNet
	for nodOld: Node in get_children():
		nodOld.queue_free()
	arrMeshes.clear()
	_intShown = 0
	if objShared == null:
		_intTask = WorkerThreadPool.add_task(func() -> void: _arrMade = _build(objNet.arrRoads), false, "Map")


## Is it all there?
func is_ready() -> bool:
	return _objNet != null and _intTask < 0 and _intShown == (arrMeshes if objShared == null else objShared.arrMeshes).size()


func place(xfmMap: Transform2D) -> void:
	transform = xfmMap
	_matLines.set_shader_parameter("pixels", xfmMap.get_scale().x)


func _process(_fltDelta: float) -> void:
	if _intTask >= 0 and WorkerThreadPool.is_task_completed(_intTask):
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1
		for arrOne: Array in _arrMade:
			var mshSquare: ArrayMesh = ArrayMesh.new()
			mshSquare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrOne[0] as Array)
			arrMeshes.append([mshSquare, arrOne[1], arrOne[2]])
		_arrMade = []
	var arrAll: Array[Array] = arrMeshes if objShared == null else objShared.arrMeshes
	while _intShown < arrAll.size():
		var arrOne: Array = arrAll[_intShown]
		_intShown += 1
		if bool(arrOne[2]) and not bolLanes:
			continue
		var nodSquare: MeshInstance2D = MeshInstance2D.new()
		nodSquare.mesh = arrOne[0]
		nodSquare.position = arrOne[1]
		nodSquare.material = _matLines
		add_child(nodSquare)


## On a worker thread. The meshes' arrays, for each square with roads.
static func _build(arrRoads: Array[RoadLine]) -> Array[Array]:
	var dicSquares: Dictionary[Vector3i, Square] = {}
	for objRoad: RoadLine in arrRoads:
		var vc2Line: PackedVector2Array = _plain(objRoad.vc3Points)
		for intPoint: int in vc2Line.size() - 1:
			var vc2A: Vector2 = vc2Line[intPoint]
			var vc2B: Vector2 = vc2Line[intPoint + 1]
			var vc3iKey: Vector3i = Vector3i(floori(vc2A.x / FLT_SQUARE), floori(vc2A.y / FLT_SQUARE), int(objRoad.bolLane))
			if not dicSquares.has(vc3iKey):
				dicSquares[vc3iKey] = Square.new()
			var objHere: Square = dicSquares[vc3iKey]
			var vc2From: Vector2 = Vector2(float(vc3iKey.x), float(vc3iKey.y)) * FLT_SQUARE
			var vc2Side: Vector2 = (vc2B - vc2A).normalized().orthogonal()
			vc2A -= vc2From
			vc2B -= vc2From
			objHere.vc2At.append_array([vc2A, vc2A, vc2B, vc2A, vc2B, vc2B])
			objHere.vc2Sides.append_array([-vc2Side, vc2Side, vc2Side, -vc2Side, vc2Side, -vc2Side])
			objHere.colWhich.append_array([Color.BLACK, Color.WHITE, Color.WHITE, Color.BLACK, Color.WHITE, Color.BLACK])
	var arrOut: Array[Array] = []
	for vc3iKey: Vector3i in dicSquares:
		var arrMesh: Array = []
		arrMesh.resize(Mesh.ARRAY_MAX)
		arrMesh[Mesh.ARRAY_VERTEX] = dicSquares[vc3iKey].vc2At
		arrMesh[Mesh.ARRAY_TEX_UV] = dicSquares[vc3iKey].vc2Sides
		arrMesh[Mesh.ARRAY_COLOR] = dicSquares[vc3iKey].colWhich
		arrOut.append([arrMesh, Vector2(float(vc3iKey.x), float(vc3iKey.y)) * FLT_SQUARE, vc3iKey.z == 1])
	return arrOut


## A road seen from above, without the points that a map doesn't need.
static func _plain(vc3Points: PackedVector3Array) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array([Vector2(vc3Points[0].x, vc3Points[0].z)])
	var intLast: int = 0
	for intPoint: int in range(1, vc3Points.size()):
		if intPoint < vc3Points.size() - 1 and intPoint - intLast < INT_MOST_SAME:
			var vc2Next: Vector2 = Vector2(vc3Points[intPoint + 1].x, vc3Points[intPoint + 1].z)
			var bolSame: bool = true
			for intBetween: int in range(intLast + 1, intPoint + 1):
				var vc2Here: Vector2 = Vector2(vc3Points[intBetween].x, vc3Points[intBetween].z)
				if Geometry2D.get_closest_point_to_segment(vc2Here, vc2Out[-1], vc2Next).distance_to(vc2Here) > FLT_SAME:
					bolSame = false
					break
			if bolSame:
				continue
		vc2Out.append(Vector2(vc3Points[intPoint].x, vc3Points[intPoint].z))
		intLast = intPoint
	return vc2Out
