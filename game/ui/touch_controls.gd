class_name TouchControls
extends Control
## On-screen controls for phones and tablets, laid out like downhillsurf's: hold the left or right half
## of the screen to lean, further from the middle for more; brake in the bottom left corner, accelerate
## in the bottom right, pause and the rider's view at the top. Off the bike there is only pause.
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It works the same bike_... actions as
## the keys and the gamepad, so the bike needs to know nothing about it. GameSettings.touch_shown() says
## whether it is there. The mouse works as one finger, to try it on a computer.

enum Zone { LEFT, RIGHT, BRAKE, THROTTLE, PAUSE, VIEW }

## Lean with a finger just off the middle of the screen, and how far out it is full (0 the middle, 1 the edge).
const FLT_LEAN_LEAST: float = 0.25
const FLT_LEAN_NEAR: float = 0.04
const FLT_LEAN_FULL: float = 0.8
## Sizes, as shares of the screen's shorter side: the radius of the big and the small buttons.
const FLT_BIG: float = 0.13
const FLT_SMALL: float = 0.058
## A finger counts as on a button up to this many times its radius.
const FLT_REACH: float = 1.15
## The mouse, among the fingers' numbers (0 and up).
const INT_MOUSE: int = -1
const COL_HELD: Color = Color(0.96, 0.66, 0.13)
const ARR_ACTIONS: Array[String] = ["bike_left", "bike_right", "bike_brake", "bike_throttle"]

@export var nodMain: Main
## A finger on this card presses its buttons.
@export var nodFollow: FollowCard

var _dicFingers: Dictionary = {}                # finger -> [Zone, Vector2]
var _dicHeld: Dictionary = {}                   # action -> how hard it is held, only those that are
var _bolRiding: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS # To let go of everything when the game is paused.
	visible = false
	resized.connect(queue_redraw)


func _exit_tree() -> void:
	let_go()


func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_APPLICATION_FOCUS_OUT or intWhat == NOTIFICATION_APPLICATION_PAUSED:
		let_go() # The end of a touch may never be heard of from here.


## Out riding or looking round, with no menu up, nor the card with those on the grid (GridCard). The loading screen may still be in front, so a finger
## already waiting on accelerate counts from the moment it goes.
func _in_use() -> bool:
	return GameSettings.touch_shown() and nodMain.bolPlaying and nodMain._ctlMenu == null and nodMain.nodRace.enmState != RaceEvent.State.WAITING


func _process(_fltDelta: float) -> void:
	var bolUse: bool = _in_use()
	var bolRiding: bool = nodMain.nodBike.objRoute != null
	if not bolUse and not _dicFingers.is_empty():
		_dicFingers.clear()
	visible = bolUse and not nodMain.nodLoading.is_covering()
	if bolRiding != _bolRiding:
		_bolRiding = bolRiding
		queue_redraw()
	_use_fingers()


func let_go() -> void:
	_dicFingers.clear()
	_use_fingers()


func _input(evInput: InputEvent) -> void:
	if not _in_use():
		return
	var evTouch: InputEventScreenTouch = evInput as InputEventScreenTouch
	var evDrag: InputEventScreenDrag = evInput as InputEventScreenDrag
	var evButton: InputEventMouseButton = evInput as InputEventMouseButton
	var evMove: InputEventMouseMotion = evInput as InputEventMouseMotion
	if evTouch != null:
		_finger(evTouch.index, evTouch.position, evTouch.pressed)
	elif evDrag != null:
		_slide(evDrag.index, evDrag.position)
	elif evInput.device == InputEvent.DEVICE_ID_EMULATION: # A touch again, as a mouse.
		return
	elif evButton != null and evButton.button_index == MOUSE_BUTTON_LEFT:
		_finger(INT_MOUSE, evButton.position, evButton.pressed)
	elif evMove != null:
		_slide(INT_MOUSE, evMove.position)


func _finger(intFinger: int, vc2At: Vector2, bolDown: bool) -> void:
	if not bolDown:
		_dicFingers.erase(intFinger)
		_use_fingers()
		return
	if nodFollow != null and nodFollow.covers(vc2At):
		return
	var intZone: Zone = zone_at(vc2At)
	_dicFingers[intFinger] = [intZone, vc2At]
	_use_fingers()
	if intZone == Zone.PAUSE and nodMain.can_pause():
		nodMain.pause()
	elif intZone == Zone.VIEW and visible:
		for bolPressed: bool in [true, false]:
			var evView: InputEventAction = InputEventAction.new()
			evView.action = "bike_view"
			evView.pressed = bolPressed
			Input.parse_input_event(evView)


## A finger that leans can slide out, in, and over to the other side; one on a button stays on it.
func _slide(intFinger: int, vc2At: Vector2) -> void:
	if not _dicFingers.has(intFinger):
		return
	var intZone: Zone = _dicFingers[intFinger][0]
	if intZone == Zone.LEFT or intZone == Zone.RIGHT:
		intZone = _side(vc2At)
	_dicFingers[intFinger] = [intZone, vc2At]
	_use_fingers()


## Holds the actions the fingers are on, and lets go of the others.
func _use_fingers() -> void:
	var dicNow: Dictionary = {}
	if visible and nodMain.nodBike.objRoute != null:
		for arrFinger: Array in _dicFingers.values():
			var intZone: Zone = arrFinger[0]
			if intZone > Zone.THROTTLE:
				continue
			var fltHard: float = lean_at(arrFinger[1]) if intZone == Zone.LEFT or intZone == Zone.RIGHT else 1.0
			dicNow[ARR_ACTIONS[intZone]] = maxf(fltHard, float(dicNow.get(ARR_ACTIONS[intZone], 0.0)))
	if dicNow == _dicHeld:
		return
	for strAction: String in _dicHeld:
		if not dicNow.has(strAction):
			Input.action_release(strAction)
	for strAction: String in dicNow:
		Input.action_press(strAction, float(dicNow[strAction]))
	_dicHeld = dicNow
	queue_redraw()


# ---------------------------------------------------------------- where things are

## Where each button is, and its radius: Zone -> [Vector2, float].
func buttons() -> Dictionary:
	var fltShort: float = minf(size.x, size.y)
	var fltBig: float = fltShort * FLT_BIG
	var fltSmall: float = fltShort * FLT_SMALL
	if nodMain.nodBike.objRoute == null:
		return {Zone.PAUSE: [Vector2(size.x * 0.5, fltSmall * 1.5), fltSmall]}
	return {
		Zone.BRAKE: [Vector2(fltBig * 1.35, size.y - fltBig * 1.35), fltBig],
		Zone.THROTTLE: [Vector2(size.x - fltBig * 1.35, size.y - fltBig * 1.35), fltBig],
		Zone.PAUSE: [Vector2(size.x * 0.5 - fltSmall * 1.4, fltSmall * 1.5), fltSmall],
		Zone.VIEW: [Vector2(size.x * 0.5 + fltSmall * 1.4, fltSmall * 1.5), fltSmall],
	}


func zone_at(vc2At: Vector2) -> Zone:
	var dicButtons: Dictionary = buttons()
	for intZone: Zone in dicButtons:
		if vc2At.distance_to(dicButtons[intZone][0]) < float(dicButtons[intZone][1]) * FLT_REACH:
			return intZone
	return _side(vc2At)


func _side(vc2At: Vector2) -> Zone:
	return Zone.LEFT if vc2At.x < size.x * 0.5 else Zone.RIGHT


## How hard a finger here leans, FLT_LEAN_LEAST to 1.
func lean_at(vc2At: Vector2) -> float:
	var fltOut: float = absf(vc2At.x - size.x * 0.5) / maxf(size.x * 0.5, 1.0)
	return lerpf(FLT_LEAN_LEAST, 1.0, clampf(inverse_lerp(FLT_LEAN_NEAR, FLT_LEAN_FULL, fltOut), 0.0, 1.0))


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var dicButtons: Dictionary = buttons()
	for intZone: Zone in dicButtons:
		var vc2Middle: Vector2 = dicButtons[intZone][0]
		var fltRadius: float = dicButtons[intZone][1]
		var bolHeld: bool = intZone <= Zone.THROTTLE and _dicHeld.has(ARR_ACTIONS[mini(intZone, Zone.THROTTLE)])
		draw_circle(vc2Middle, fltRadius, Color(0.0, 0.0, 0.0, 0.22), true, -1.0, true)
		draw_circle(vc2Middle, fltRadius, Color(COL_HELD, 0.45) if bolHeld else Color(1.0, 1.0, 1.0, 0.1), true, -1.0, true)
		draw_circle(vc2Middle, fltRadius, Color(1.0, 1.0, 1.0, 0.55), false, 2.5, true)
		_draw_icon(intZone, vc2Middle, fltRadius * 0.5)
	if nodMain.nodBike.objRoute == null:
		return
	# Three chevrons on each side, lit as far as you lean.
	for fltSide: float in [-1.0, 1.0]:
		var fltLean: float = float(_dicHeld.get("bike_left" if fltSide < 0.0 else "bike_right", 0.0))
		for intMark: int in 3:
			var fltTall: float = minf(size.x, size.y) * (0.035 + 0.01 * float(intMark))
			var vc2Tip: Vector2 = Vector2(size.x * (0.5 + fltSide * (0.16 + 0.13 * float(intMark))) + fltSide * fltTall * 0.5, size.y * 0.55)
			var bolLit: bool = fltLean > 0.0 and fltLean >= [0.0, 0.5, 0.85][intMark]
			draw_polyline(PackedVector2Array([vc2Tip + Vector2(-fltSide * fltTall, -fltTall), vc2Tip, vc2Tip + Vector2(-fltSide * fltTall, fltTall)]),
				Color(COL_HELD, 0.8) if bolLit else Color(1.0, 1.0, 1.0, 0.2), 5.0, true)


## Pictures, not words. fltHalf is half the picture's height.
func _draw_icon(intZone: Zone, vc2Middle: Vector2, fltHalf: float) -> void:
	var colIcon: Color = Color(1.0, 1.0, 1.0, 0.9)
	match intZone:
		Zone.BRAKE, Zone.THROTTLE:
			var fltUp: float = -fltHalf if intZone == Zone.THROTTLE else fltHalf
			var vc2Arrow: PackedVector2Array = PackedVector2Array()
			for vc2Corner: Vector2 in [Vector2(0.0, 1.0), Vector2(0.8, 0.1), Vector2(0.3, 0.1), Vector2(0.3, -0.9), Vector2(-0.3, -0.9), Vector2(-0.3, 0.1), Vector2(-0.8, 0.1)]:
				vc2Arrow.append(vc2Middle + vc2Corner * Vector2(fltHalf, fltUp))
			draw_colored_polygon(vc2Arrow, colIcon)
		Zone.PAUSE:
			for fltSide: float in [-0.5, 0.5]:
				draw_rect(Rect2(vc2Middle + Vector2(fltSide - 0.2, -0.8) * fltHalf, Vector2(0.4, 1.6) * fltHalf), colIcon)
		Zone.VIEW:
			draw_rect(Rect2(vc2Middle + Vector2(-1.0, -0.6) * fltHalf, Vector2(1.3, 1.2) * fltHalf), colIcon)
			draw_colored_polygon(PackedVector2Array([vc2Middle + Vector2(0.4, 0.0) * fltHalf, vc2Middle + Vector2(1.0, -0.55) * fltHalf, vc2Middle + Vector2(1.0, 0.55) * fltHalf]), colIcon)
