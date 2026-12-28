class_name RouteMap
extends Control
## A small map in the corner, in one of two views (View). FULL: the shape of the chosen route with the
## start line, where you are, the ghosts, friends who ride along live, and in a race the other riders; north is up. ZOOMED: the road ahead, with the way you face
## up and you near the bottom, the route bright and every other road faint. Only roads, not the land.
## On a free ride there is no route: it is the way ahead that is bright, the full map has every road of the land, and
## the name of the road stands where the time would.
## On the bike the time of this lap stands above either, or dashes when it has none (see RoadBike.intLap).
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It puts itself in the lower right
## corner, or the upper right with keep_high(), clear of the touch controls. M goes through the views (Main).

enum View { FULL, ZOOMED, OFF }

const FLT_SIZE: float = 230.0                   # the longer side of the full map (pixels)
const VC2_ZOOMED: Vector2 = Vector2(240.0, 290.0) # the zoomed map
const FLT_EDGE: float = 16.0                    # room round the route
const FLT_TIME: float = 38.0                    # the lap time's strip above the map
const FLT_LEAST: float = 124.0                  # the full map is at least this wide, for the time
const FLT_CORNER: float = 14.0                  # from the corner of the screen
## Points of the route drawn: every so many, on the full map and the zoomed one.
const INT_SKIP: int = 5
const INT_SKIP_ZOOMED: int = 2
## Roads are cut into pieces of so many points for the zoomed map, and only those near you are drawn.
const INT_PIECE: int = 40
## Going this far makes it look again for which pieces are near (m).
const FLT_LOOK_AGAIN: float = 250.0
## You are this far down the zoomed map, as a share of its height.
const FLT_YOU_DOWN: float = 0.86
const FLT_MILE: float = 1609.344
const COL_BACK: Color = Color(0.06, 0.12, 0.1, 0.55)
const COL_BACK_ZOOMED: Color = Color(0.06, 0.12, 0.1, 0.7)
const COL_YOU: Color = Color(0.96, 0.66, 0.13)
const COL_ROUTE: Color = Color(0.95, 0.96, 0.93)
const COL_OTHER: Color = Color(0.48, 0.55, 0.52)
const COL_STREETS: Color = Color(0.62, 0.69, 0.66, 0.4)
const COL_START: Color = Color(0.95, 0.2, 0.15)

@export var nodMain: Main
## How far ahead the zoomed map shows, from you to its top edge (miles). The options multiply it (fltZoomTimes).
@export_range(0.25, 5.0, 0.05) var fltZoomMiles: float = 1.0

var intView: View = View.FULL
var fltZoomTimes: float = 1.0

var _objRoute: RoadRoute = null
var _vc2Line: PackedVector2Array = PackedVector2Array()
var _vc2From: Vector2 = Vector2.ZERO            # the island's position in the map's corner
var _fltScale: float = 1.0
var _vc2Full: Vector2 = Vector2.ONE * FLT_SIZE  # the full map's size for this route
var _fltTop: float = 0.0                        # the map begins this far down: FLT_TIME, or 0 off the bike
var _bolHigh: bool = false
var _lblTime: Label
var _ctlYou: Control
var _ctlArrow: Control
var _ctlGhost: Control
var _ctlFriend: Control
var _arrRivals: Array[Control] = []             # their dots, in the order of RaceEvent.arrRiders
var _dicFriends: Dictionary[int, Control] = {}  # those who ride along live, as LiveRide.dicRiders
var _ctlRoads: Control                          # the zoomed map's roads, cut off at its edge
var _ctlLine: Control                           # the full map's bright line, over its roads
var _nodOther: MapRoads                         # every other road, on the zoomed map
var _nodStreets: MapRoads                       # and on a free ride's full map

## The zoomed map. Pieces of road, in metres on the island: {"line": PackedVector2Array, "in": Rect2}.
var _arrRoute: Array[Dictionary] = []
var _arrNearRoute: Array[PackedVector2Array] = []
var _vc2Looked: Vector2 = Vector2.INF           # where it was when it last looked for them
var _fltLooked: float = 0.0                     # and how far (m)
var _vc2You: Vector2 = Vector2.ZERO
var _fltHeading: float = 0.0
var _xfmZoom: Transform2D = Transform2D.IDENTITY # from metres on the island to the zoomed map


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctlRoads = Control.new()
	_ctlRoads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctlRoads.clip_contents = true
	_ctlRoads.visible = false
	_ctlRoads.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	_ctlRoads.draw.connect(_draw_roads)
	add_child(_ctlRoads)
	_nodOther = MapRoads.new()
	_nodOther.colLines = COL_OTHER
	_nodOther.show_behind_parent = true # Under the route, which _ctlRoads draws.
	_ctlRoads.add_child(_nodOther)
	_nodStreets = MapRoads.new()
	_nodStreets.fltThick = 1.0
	_nodStreets.colLines = COL_STREETS
	_nodStreets.bolLanes = false
	_nodStreets.objShared = _nodOther
	add_child(_nodStreets)
	_ctlLine = Control.new()
	_ctlLine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctlLine.draw.connect(_draw_route)
	add_child(_ctlLine)
	_lblTime = Ui.text("", 27)
	_lblTime.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lblTime.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lblTime.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lblTime.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_lblTime.offset_bottom = FLT_TIME + 4.0
	add_child(_lblTime)
	_ctlGhost = _dot(4.0, GhostRider.COL_GHOST)
	_ctlFriend = _dot(4.0, FriendGhost.COL_FRIEND)
	_ctlYou = _dot(5.5, COL_YOU)
	_ctlArrow = _arrow()
	for ctlMark: Control in [_ctlGhost, _ctlFriend, _ctlYou, _ctlArrow]:
		ctlMark.visible = false # Until there is a route to show them on.
	nodMain.route_changed.connect(func(objRoute: RoadRoute, _intClosed: int) -> void: show_route(objRoute))
	nodMain.nodFree.changed.connect(_go_on)


func show_route(objRoute: RoadRoute) -> void:
	_objRoute = objRoute
	var recAll: Rect2 = Rect2(Vector2(objRoute.vc3Points[0].x, objRoute.vc3Points[0].z), Vector2.ZERO)
	if objRoute.bolOpen:
		for objRoad: RoadLine in nodMain.get_net().arrRoads:
			for vc3Point: Vector3 in [objRoad.vc3Points[0], objRoad.vc3Points[objRoad.vc3Points.size() >> 1], objRoad.vc3Points[-1]]:
				recAll = recAll.expand(Vector2(vc3Point.x, vc3Point.z))
	else:
		for vc3Point: Vector3 in objRoute.vc3Points:
			recAll = recAll.expand(Vector2(vc3Point.x, vc3Point.z))
	_fltScale = (FLT_SIZE - FLT_EDGE * 2.0) / maxf(maxf(recAll.size.x, recAll.size.y), 1.0)
	var vc2Room: Vector2 = Vector2(maxf(FLT_LEAST, recAll.size.x * _fltScale + FLT_EDGE * 2.0), recAll.size.y * _fltScale + FLT_EDGE * 2.0)
	_vc2From = recAll.get_center() - (vc2Room * 0.5 - Vector2.ONE * FLT_EDGE) / _fltScale
	_draw_line()
	_nodOther.show_net(nodMain.get_net())
	if objRoute.bolOpen:
		_nodStreets.show_net(nodMain.get_net())
	_vc2Full = vc2Room
	_cut_roads()
	_place()


## Another way ahead on a free ride: the rest of the map stays as it is.
func _go_on(objRoute: RoadRoute) -> void:
	if _objRoute == null or not _objRoute.bolOpen: # The whole map is still to come (show_route()).
		return
	_objRoute = objRoute
	_draw_line()
	_arrRoute.clear()
	_cut(objRoute.vc3Points, _arrRoute)
	_vc2Looked = Vector2.INF
	_ctlLine.queue_redraw()


## The bright line on the full map.
func _draw_line() -> void:
	_vc2Line.clear()
	for intPoint: int in range(0, _objRoute.vc3Points.size(), INT_SKIP):
		_vc2Line.append(on_map(_objRoute.vc3Points[intPoint]) - Vector2(0.0, _fltTop))
	_vc2Line.append(_vc2Line[0] if not _objRoute.bolOpen else on_map(_objRoute.vc3Points[-1]) - Vector2(0.0, _fltTop))


func show_view(intWanted: View) -> void:
	intView = intWanted
	visible = intView != View.OFF
	_ctlRoads.visible = intView == View.ZOOMED
	_ctlLine.visible = intView == View.FULL
	_place()


func keep_high(bolHigh: bool) -> void:
	_bolHigh = bolHigh
	_place()


func _place() -> void:
	var vc2Size: Vector2 = (VC2_ZOOMED if intView == View.ZOOMED else _vc2Full) + Vector2(0.0, _fltTop)
	_ctlRoads.offset_top = _fltTop + (0.0 if _fltTop > 0.0 else 5.0)
	_lblTime.visible = _fltTop > 0.0
	set_anchors_preset(Control.PRESET_TOP_RIGHT if _bolHigh else Control.PRESET_BOTTOM_RIGHT)
	offset_left = -vc2Size.x - FLT_CORNER
	offset_top = FLT_CORNER if _bolHigh else -vc2Size.y - FLT_CORNER
	offset_right = -FLT_CORNER
	offset_bottom = vc2Size.y + FLT_CORNER if _bolHigh else -FLT_CORNER
	_ctlLine.position.y = _fltTop
	_nodStreets.visible = intView == View.FULL and _objRoute != null and _objRoute.bolOpen
	_nodStreets.place(Transform2D(0.0, Vector2.ONE * _fltScale, 0.0, Vector2(FLT_EDGE, FLT_EDGE + _fltTop) - _vc2From * _fltScale))
	queue_redraw()
	_ctlLine.queue_redraw()


## Where a place on the island is on the full map.
func on_map(vc3At: Vector3) -> Vector2:
	return (Vector2(vc3At.x, vc3At.z) - _vc2From) * _fltScale + Vector2(FLT_EDGE, FLT_EDGE + _fltTop)


## And on the zoomed one.
func on_zoomed(vc3At: Vector3) -> Vector2:
	return _xfmZoom * Vector2(vc3At.x, vc3At.z)


func _draw() -> void:
	if _vc2Line.size() < 2:
		return
	var sbxBack: StyleBoxFlat = StyleBoxFlat.new()
	sbxBack.bg_color = COL_BACK_ZOOMED if intView == View.ZOOMED else COL_BACK
	sbxBack.set_corner_radius_all(12)
	draw_style_box(sbxBack, Rect2(Vector2.ZERO, size))


func _draw_route() -> void:
	if _vc2Line.size() < 2:
		return
	_ctlLine.draw_polyline(_vc2Line, Color(0.0, 0.0, 0.0, 0.6), 5.0, true)
	_ctlLine.draw_polyline(_vc2Line, COL_ROUTE, 2.5, true)
	if _objRoute.bolOpen:
		return
	var vc2Across: Vector2 = (_vc2Line[1] - _vc2Line[0]).normalized().orthogonal() * 6.0
	_ctlLine.draw_line(_vc2Line[0] - vc2Across, _vc2Line[0] + vc2Across, COL_START, 3.0, true)


func _process(fltDelta: float) -> void:
	if not is_visible_in_tree() or _vc2Line.is_empty():
		return
	var nodYou: Node3D = nodMain.nodCamera
	_show_time(nodMain.nodBike)
	if nodMain.nodBike.objRoute != null:
		nodYou = nodMain.nodBike
	elif nodMain.nodRide.objRoute != null:
		nodYou = nodMain.nodRide
	var vc3You: Vector3 = nodMain.nodTerrain.to_world(nodYou.global_position)
	var bolZoomed: bool = intView == View.ZOOMED
	if bolZoomed:
		_turn_to(vc3You, -nodYou.global_basis.z, fltDelta)
	var recMap: Rect2 = Rect2(0.0, _fltTop, size.x, size.y - _fltTop)
	_ctlArrow.visible = bolZoomed
	_ctlArrow.position = on_zoomed(vc3You)
	_ctlYou.position = on_map(vc3You)
	_ctlYou.visible = not bolZoomed and recMap.has_point(_ctlYou.position) # (The fly camera goes further.)
	_show_ghost(_ctlGhost, nodMain.nodGhost, recMap)
	_show_ghost(_ctlFriend, nodMain.nodFriend, recMap)
	_show_rivals(recMap)
	_show_friends(recMap)


func _show_ghost(ctlDot: Control, nodGhost: GhostBike, recMap: Rect2) -> void:
	ctlDot.visible = nodGhost.visible
	if ctlDot.visible:
		_put_dot(ctlDot, nodGhost._nodModel, recMap)


func _put_dot(ctlDot: Control, nodOn: Node3D, recMap: Rect2) -> void:
	var vc3At: Vector3 = nodMain.nodTerrain.to_world(nodOn.global_position)
	ctlDot.position = on_zoomed(vc3At) if intView == View.ZOOMED else on_map(vc3At)
	ctlDot.visible = recMap.grow(-6.0).has_point(ctlDot.position)


## In their own colours. New ones when the riders are others.
func _show_rivals(recMap: Rect2) -> void:
	var arrRiders: Array[RaceEvent.Rider] = nodMain.nodRace.arrRiders if nodMain.nodRace.is_race() else ([] as Array[RaceEvent.Rider])
	while _arrRivals.size() > maxi(arrRiders.size() - 1, 0):
		(_arrRivals.pop_back() as Control).queue_free()
	for intRider: int in range(1, arrRiders.size()): # (The first is the player.)
		if intRider > _arrRivals.size():
			_arrRivals.append(_dot(4.5, arrRiders[intRider].colDot))
			move_child(_arrRivals[-1], _ctlYou.get_index()) # Under you.
		_put_dot(_arrRivals[intRider - 1], arrRiders[intRider].nodRides, recMap)


## Friends who ride along live, in the colours of their bikes.
func _show_friends(recMap: Rect2) -> void:
	for intNumber: int in _dicFriends.keys():
		if not nodMain.nodLive.dicRiders.has(intNumber):
			_dicFriends[intNumber].queue_free()
			_dicFriends.erase(intNumber)
	for intNumber: int in nodMain.nodLive.dicRiders:
		var nodRider: LiveRider = nodMain.nodLive.dicRiders[intNumber]
		if not _dicFriends.has(intNumber):
			_dicFriends[intNumber] = _dot(4.5, nodRider.colRider)
			move_child(_dicFriends[intNumber], _ctlYou.get_index()) # Under you.
		_dicFriends[intNumber].visible = nodRider.visible
		if nodRider.visible:
			_put_dot(_dicFriends[intNumber], nodRider._nodModel, recMap)


## The strip with the time is only there on the bike.
func _show_time(nodBike: RoadBike) -> void:
	var fltTop: float = FLT_TIME if nodBike.objRoute != null else 0.0
	if fltTop != _fltTop:
		_fltTop = fltTop
		_place()
	if fltTop > 0.0 and nodBike.objRoute.bolOpen:
		_lblTime.add_theme_font_size_override("font_size", 17)
		_lblTime.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_lblTime.text = nodMain.nodFree.road_name()
	elif fltTop > 0.0:
		_lblTime.add_theme_font_size_override("font_size", 27)
		_lblTime.text = RideStats.time_text(nodBike.fltClock) if nodBike.intLap > 0 else "-:--.-"


# ---------------------------------------------------------------- the zoomed map

## Cuts the route into pieces.
func _cut_roads() -> void:
	_arrRoute.clear()
	_vc2Looked = Vector2.INF
	var vc3Round: PackedVector3Array = _objRoute.vc3Points.duplicate()
	if not _objRoute.bolOpen:
		vc3Round.append(vc3Round[0])
	_cut(vc3Round, _arrRoute)


func _cut(vc3Points: PackedVector3Array, arrInto: Array[Dictionary]) -> void:
	var intLast: int = vc3Points.size() - 1
	var intFrom: int = 0
	while intFrom < intLast:
		var intTo: int = mini(intFrom + INT_PIECE, intLast)
		var vc2Line: PackedVector2Array = PackedVector2Array()
		for intPoint: int in range(intFrom, intTo, INT_SKIP_ZOOMED):
			vc2Line.append(Vector2(vc3Points[intPoint].x, vc3Points[intPoint].z))
		vc2Line.append(Vector2(vc3Points[intTo].x, vc3Points[intTo].z)) # The next one starts there.
		var recIn: Rect2 = Rect2(vc2Line[0], Vector2.ZERO)
		for vc2Point: Vector2 in vc2Line:
			recIn = recIn.expand(vc2Point)
		arrInto.append({"line": vc2Line, "in": recIn})
		intFrom = intTo


## How far ahead it shows now (m).
func ahead() -> float:
	return maxf(fltZoomMiles * fltZoomTimes, 0.05) * FLT_MILE


## Moves and turns the zoomed map, so that this place is near the bottom and that way is up.
func _turn_to(vc3You: Vector3, vc3Facing: Vector3, fltDelta: float) -> void:
	var vc2Now: Vector2 = Vector2(vc3You.x, vc3You.z)
	var vc2Facing: Vector2 = Vector2(vc3Facing.x, vc3Facing.z)
	if vc2Facing.length() > 0.1: # (Looking straight down there is no ahead.)
		var fltWanted: float = vc2Facing.angle()
		# Eased, so that it doesn't shake; at once after a jump to somewhere else.
		var bolJumped: bool = vc2Now.distance_to(_vc2You) > 60.0
		_fltHeading = fltWanted if bolJumped else lerp_angle(_fltHeading, fltWanted, 1.0 - exp(-9.0 * fltDelta))
	_vc2You = vc2Now
	var fltScale: float = VC2_ZOOMED.y * FLT_YOU_DOWN / ahead()
	_xfmZoom = Transform2D(-PI * 0.5 - _fltHeading, Vector2.ONE * fltScale, 0.0, Vector2(VC2_ZOOMED.x * 0.5, _fltTop + VC2_ZOOMED.y * FLT_YOU_DOWN)) * Transform2D(0.0, -vc2Now)
	# As far as the furthest corner, and what is ridden before it looks again.
	var fltFar: float = VC2_ZOOMED.length() / fltScale + FLT_LOOK_AGAIN
	if vc2Now.distance_to(_vc2Looked) > FLT_LOOK_AGAIN or not is_equal_approx(fltFar, _fltLooked):
		_vc2Looked = vc2Now
		_fltLooked = fltFar
		_arrNearRoute = _near(_arrRoute, fltFar)
	_nodOther.place(Transform2D(0.0, -_ctlRoads.position) * _xfmZoom)
	_ctlRoads.queue_redraw()


func _near(arrPieces: Array[Dictionary], fltFar: float) -> Array[PackedVector2Array]:
	var arrNear: Array[PackedVector2Array] = []
	var recNear: Rect2 = Rect2(_vc2You, Vector2.ZERO).grow(fltFar)
	for dicPiece: Dictionary in arrPieces:
		var recIn: Rect2 = dicPiece["in"]
		if recNear.intersects(recIn, true):
			arrNear.append(dicPiece["line"])
	return arrNear


func _draw_roads() -> void:
	var xfmHere: Transform2D = Transform2D(0.0, -_ctlRoads.position) * _xfmZoom
	for vc2Line: PackedVector2Array in _arrNearRoute:
		_ctlRoads.draw_polyline(xfmHere * vc2Line, Color(0.03, 0.06, 0.05), 7.5, true)
	for vc2Line: PackedVector2Array in _arrNearRoute:
		_ctlRoads.draw_polyline(xfmHere * vc2Line, COL_ROUTE, 4.0, true)
	if _objRoute.bolOpen:
		return
	var vc2Start: Vector2 = xfmHere * Vector2(_objRoute.vc3Points[0].x, _objRoute.vc3Points[0].z)
	var vc2Next: Vector2 = xfmHere * Vector2(_objRoute.vc3Points[1].x, _objRoute.vc3Points[1].z)
	var vc2Across: Vector2 = (vc2Next - vc2Start).normalized().orthogonal() * 8.0
	_ctlRoads.draw_line(vc2Start - vc2Across, vc2Start + vc2Across, COL_START, 3.5, true)


# ---------------------------------------------------------------- you and the ghost

func _dot(fltRadius: float, colDot: Color) -> Control:
	var ctlDot: Control = Control.new()
	ctlDot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctlDot.draw.connect(func() -> void:
		ctlDot.draw_circle(Vector2.ZERO, fltRadius + 1.5, Color(0.0, 0.0, 0.0, 0.75), true, -1.0, true)
		ctlDot.draw_circle(Vector2.ZERO, fltRadius, colDot, true, -1.0, true))
	add_child(ctlDot)
	return ctlDot


## You on the zoomed map: always pointing up.
func _arrow() -> Control:
	var ctlArrow: Control = Control.new()
	ctlArrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctlArrow.visible = false
	var vc2Shape: PackedVector2Array = PackedVector2Array([Vector2(0.0, -10.0), Vector2(7.5, 8.0), Vector2(0.0, 4.0), Vector2(-7.5, 8.0)])
	var vc2Round: PackedVector2Array = vc2Shape.duplicate()
	vc2Round.append(vc2Shape[0])
	ctlArrow.draw.connect(func() -> void:
		ctlArrow.draw_colored_polygon(vc2Shape, COL_YOU)
		ctlArrow.draw_polyline(vc2Round, Color(0.0, 0.0, 0.0, 0.85), 2.0, true))
	add_child(ctlArrow)
	return ctlArrow
