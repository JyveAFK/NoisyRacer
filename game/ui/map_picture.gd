class_name MapPicture
extends Control
## A map from above with its routes on it, the picked one bright: from what MapInfo knows. It shows the whole land, or with
## bolNear only what is round the picked route, so that this fills it.
##
## Drop it in: like any control, give it a size, and call show_map() whenever something else is picked.

const COL_ROUTE: Color = Color(0.1, 0.14, 0.12)
## Room round a route (share of its size), and never less land than this (m).
const FLT_ROOM: float = 0.3
const FLT_LEAST: float = 2400.0

## How thick the picked route is.
var fltThick: float = 3.0
var bolNear: bool = false

var _dicInfo: Dictionary = {}
## Which way the picked route is ridden, with a few arrows on its line.
enum Arrows { NONE, ALONG, BACK }
const FLT_ARROW: float = 13.0 # How long each is, on the picture.
const INT_ARROWS: int = 4
var enmArrows: Arrows = Arrows.NONE
var _intRoute: int = -1


func _init() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Empty info shows nothing. intRoute -1: all of them alike. -2: none.
func show_map(dicInfo: Dictionary, intRoute: int = -1) -> void:
	_dicInfo = dicInfo
	_intRoute = intRoute
	queue_redraw()


## Which part of the land shows (m from its middle).
func _seen(vc2Land: Vector2) -> Rect2:
	var recAll: Rect2 = Rect2(-vc2Land * 0.5, vc2Land)
	var arrRoutes: Array[Dictionary] = _dicInfo.routes
	if not bolNear or _intRoute < 0 or _intRoute >= arrRoutes.size() or (arrRoutes[_intRoute].line as PackedVector2Array).size() < 2:
		return recAll
	var vc2Line: PackedVector2Array = arrRoutes[_intRoute].line
	var recRoute: Rect2 = Rect2(vc2Line[0], Vector2.ZERO)
	for vc2At: Vector2 in vc2Line:
		recRoute = recRoute.expand(vc2At)
	var vc2Middle: Vector2 = recRoute.get_center()
	var vc2Size: Vector2 = (recRoute.size * (1.0 + FLT_ROOM)).max(Vector2.ONE * FLT_LEAST)
	# As wide for its height as this control, and not past the land's edges if it can be helped.
	vc2Size = Vector2(maxf(vc2Size.x, vc2Size.y * size.x / size.y), maxf(vc2Size.y, vc2Size.x * size.y / size.x))
	var vc2Free: Vector2 = ((vc2Land - vc2Size) * 0.5).max(Vector2.ZERO)
	return Rect2(vc2Middle.clamp(-vc2Free, vc2Free) - vc2Size * 0.5, vc2Size)


func _draw() -> void:
	var bolIsland: bool = bool(_dicInfo.get("island", false))
	draw_rect(Rect2(Vector2.ZERO, size), MapInfo.COL_SEA if bolIsland else Ui.COL_CARD.darkened(0.4))
	if size.x < 1.0 or size.y < 1.0:
		return
	if _dicInfo.get("picture") == null and (_dicInfo.is_empty() or _dicInfo.routes.all(func(dicRoute: Dictionary) -> bool: return (dicRoute.line as PackedVector2Array).is_empty())):
		var fntMark: Font = get_theme_default_font()
		var intMark: int = roundi(size.y * 0.5)
		draw_string(fntMark, Vector2(0.0, size.y * 0.5 + fntMark.get_ascent(intMark) * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, intMark, Color(Ui.COL_FAINT, 0.4))
		return
	var vc2Land: Vector2 = Vector2(float(_dicInfo.wide), float(_dicInfo.long))
	if vc2Land.x <= 0.0 or vc2Land.y <= 0.0:
		return
	var recSeen: Rect2 = _seen(vc2Land)
	var fltScale: float = minf(size.x / recSeen.size.x, size.y / recSeen.size.y)
	var vc2Zero: Vector2 = size * 0.5 - recSeen.get_center() * fltScale
	var recLand: Rect2 = Rect2(vc2Zero - vc2Land * fltScale * 0.5, vc2Land * fltScale)
	if _dicInfo.picture != null:
		draw_texture_rect(_dicInfo.picture as Texture2D, recLand, false)
	else:
		draw_rect(recLand, MapInfo.COL_LOW.darkened(0.2))
	if _intRoute < -1:
		return
	var arrRoutes: Array[Dictionary] = _dicInfo.routes
	for bolBright: bool in [false, true]:
		for intRoute: int in arrRoutes.size():
			if (_intRoute in [-1, intRoute]) != bolBright:
				continue
			var vc2Line: PackedVector2Array = PackedVector2Array()
			for vc2At: Vector2 in arrRoutes[intRoute].line:
				vc2Line.append(vc2Zero + vc2At * fltScale)
			if vc2Line.size() < 2:
				continue
			draw_polyline(vc2Line, COL_ROUTE if bolBright else Color(COL_ROUTE, 0.35), fltThick * 2.0 if bolBright else 1.5, true)
			if bolBright:
				draw_polyline(vc2Line, Ui.COL_EDGE, fltThick, true)
				if enmArrows != Arrows.NONE and _intRoute >= 0:
					_draw_arrows(vc2Line)


## Evenly spread along the line, which is ridden from its first point on.
func _draw_arrows(vc2Line: PackedVector2Array) -> void:
	var fltLong: float = 0.0
	for intPoint: int in range(1, vc2Line.size()):
		fltLong += vc2Line[intPoint].distance_to(vc2Line[intPoint - 1])
	var fltDone: float = 0.0
	var intDrawn: int = 0
	for intPoint: int in range(1, vc2Line.size()):
		var vc2On: Vector2 = vc2Line[intPoint] - vc2Line[intPoint - 1]
		while intDrawn < INT_ARROWS and vc2On.length() > 0.0 and fltDone + vc2On.length() >= fltLong * (float(intDrawn) + 0.5) / float(INT_ARROWS):
			var vc2At: Vector2 = vc2Line[intPoint - 1] + vc2On.normalized() * (fltLong * (float(intDrawn) + 0.5) / float(INT_ARROWS) - fltDone)
			for bolInner: bool in [false, true]: # White, with a dark edge.
				var vc2Way: Vector2 = vc2On.normalized() * FLT_ARROW * (-1.0 if enmArrows == Arrows.BACK else 1.0) * (1.0 if bolInner else 1.7)
				var vc2Side: Vector2 = vc2Way.orthogonal() * 0.5
				draw_colored_polygon(PackedVector2Array([vc2At + vc2Way * 0.6, vc2At - vc2Way * 0.4 + vc2Side, vc2At - vc2Way * 0.4 - vc2Side]), Color.WHITE if bolInner else COL_ROUTE)
			intDrawn += 1
		fltDone += vc2On.length()
