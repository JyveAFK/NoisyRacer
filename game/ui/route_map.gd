class_name RouteMap
extends Control
## A small map in the corner: the shape of the chosen route with the start line, where you are, and
## the ghost. North is up. Only the route, not the land.
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It puts itself in the lower right
## corner, or the upper right with keep_high(), clear of the touch controls. M hides it.

const FLT_SIZE: float = 230.0                   # the longer side (pixels)
const FLT_EDGE: float = 16.0                    # room round the route
const FLT_CORNER: float = 14.0                  # from the corner of the screen
## Points of the route drawn: every so many.
const INT_SKIP: int = 5
const COL_BACK: Color = Color(0.06, 0.12, 0.1, 0.55)
const COL_YOU: Color = Color(0.96, 0.66, 0.13)

@export var nodMain: Main

var _vc2Line: PackedVector2Array = PackedVector2Array()
var _vc2From: Vector2 = Vector2.ZERO            # the island's position in the map's corner
var _fltScale: float = 1.0
var _bolHigh: bool = false
var _ctlYou: Control
var _ctlGhost: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctlGhost = _dot(4.0, GhostRider.COL_GHOST)
	_ctlYou = _dot(5.5, COL_YOU)
	nodMain.route_changed.connect(func(objRoute: RoadRoute, _intClosed: int) -> void: show_route(objRoute))


func show_route(objRoute: RoadRoute) -> void:
	var recAll: Rect2 = Rect2(Vector2(objRoute.vc3Points[0].x, objRoute.vc3Points[0].z), Vector2.ZERO)
	for vc3Point: Vector3 in objRoute.vc3Points:
		recAll = recAll.expand(Vector2(vc3Point.x, vc3Point.z))
	_fltScale = (FLT_SIZE - FLT_EDGE * 2.0) / maxf(maxf(recAll.size.x, recAll.size.y), 1.0)
	_vc2From = recAll.position
	_vc2Line.clear()
	for intPoint: int in range(0, objRoute.vc3Points.size(), INT_SKIP):
		_vc2Line.append(on_map(objRoute.vc3Points[intPoint]))
	_vc2Line.append(_vc2Line[0])
	size = recAll.size * _fltScale + Vector2.ONE * FLT_EDGE * 2.0
	_place()
	queue_redraw()


func keep_high(bolHigh: bool) -> void:
	_bolHigh = bolHigh
	_place()


func _place() -> void:
	var vc2Size: Vector2 = size # (Moving the anchors changes it.)
	set_anchors_preset(Control.PRESET_TOP_RIGHT if _bolHigh else Control.PRESET_BOTTOM_RIGHT)
	offset_left = -vc2Size.x - FLT_CORNER
	offset_top = FLT_CORNER if _bolHigh else -vc2Size.y - FLT_CORNER
	offset_right = -FLT_CORNER
	offset_bottom = vc2Size.y + FLT_CORNER if _bolHigh else -FLT_CORNER


## Where a place on the island is on the map.
func on_map(vc3At: Vector3) -> Vector2:
	return (Vector2(vc3At.x, vc3At.z) - _vc2From) * _fltScale + Vector2.ONE * FLT_EDGE


func _draw() -> void:
	if _vc2Line.size() < 3:
		return
	var sbxBack: StyleBoxFlat = StyleBoxFlat.new()
	sbxBack.bg_color = COL_BACK
	sbxBack.set_corner_radius_all(12)
	draw_style_box(sbxBack, Rect2(Vector2.ZERO, size))
	draw_polyline(_vc2Line, Color(0.0, 0.0, 0.0, 0.6), 5.0, true)
	draw_polyline(_vc2Line, Color(0.95, 0.96, 0.93), 2.5, true)
	var vc2Across: Vector2 = (_vc2Line[1] - _vc2Line[0]).normalized().orthogonal() * 6.0
	draw_line(_vc2Line[0] - vc2Across, _vc2Line[0] + vc2Across, Color(0.95, 0.2, 0.15), 3.0, true)


func _process(_fltDelta: float) -> void:
	if not is_visible_in_tree() or _vc2Line.is_empty():
		return
	var nodYou: Node3D = nodMain.nodCamera
	if nodMain.nodBike.objRoute != null:
		nodYou = nodMain.nodBike
	elif nodMain.nodRide.objRoute != null:
		nodYou = nodMain.nodRide
	_ctlYou.position = on_map(nodMain.nodTerrain.to_world(nodYou.global_position))
	_ctlYou.visible = Rect2(Vector2.ZERO, size).has_point(_ctlYou.position) # (The fly camera goes further.)
	_ctlGhost.visible = nodMain.nodGhost.visible
	if _ctlGhost.visible:
		_ctlGhost.position = on_map(nodMain.nodTerrain.to_world(nodMain.nodGhost._nodModel.global_position))


func _dot(fltRadius: float, colDot: Color) -> Control:
	var ctlDot: Control = Control.new()
	ctlDot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctlDot.draw.connect(func() -> void:
		ctlDot.draw_circle(Vector2.ZERO, fltRadius + 1.5, Color(0.0, 0.0, 0.0, 0.75), true, -1.0, true)
		ctlDot.draw_circle(Vector2.ZERO, fltRadius, colDot, true, -1.0, true))
	add_child(ctlDot)
	return ctlDot
