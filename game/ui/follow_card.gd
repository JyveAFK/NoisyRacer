class_name FollowCard
extends PanelContainer
## Asks whether to follow the friend whose ride it is, once they ride on another map (LiveRide.whose_offer()): the player rides on until
## they press it. If the map has to come from the server first it says how far that is, and why if it can't be had. Keys, a
## gamepad, a finger and the mouse all work.
##
## Drop it in: a PanelContainer under a CanvasLayer, with nodMain set. It shows by itself, at the top in the middle. TouchControls asks
## covers(), so that a finger on it doesn't steer.

const KEY_FOLLOW: Key = KEY_G
const KEY_STAY: Key = KEY_H
const JOY_FOLLOW: JoyButton = JOY_BUTTON_X
const JOY_STAY: JoyButton = JOY_BUTTON_B
const FLT_WIDE: float = 520.0
## Below the race's own lines, and the pause button for fingers.
const FLT_TOP: float = 170.0

@export var nodMain: Main

var _lblAsk: Label
var _btnFollow: Button
var _btnStay: Button
## What went wrong the last time, about the land in _strWrongOf.
var _strWrong: String = ""
var _strWrongOf: String = ""


func _ready() -> void:
	theme = Ui.theme()
	var boxCard: VBoxContainer = Ui.fill_card(self, FLT_WIDE)
	(get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(16.0)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END
	offset_top = FLT_TOP
	_lblAsk = Ui.words("", 21)
	_lblAsk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boxCard.add_child(_lblAsk)
	_btnFollow = Ui.main_button("", follow, 50.0)
	_btnStay = Ui.button("", stay, 50.0)
	for btnOne: Button in [_btnFollow, _btnStay] as Array[Button]:
		btnOne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btnOne.focus_mode = Control.FOCUS_NONE # (Riding uses the same keys.)
	boxCard.add_child(Ui.side_by_side([_btnFollow, _btnStay]))
	visible = false


func _process(_fltDelta: float) -> void:
	var nodLive: LiveRide = nodMain.nodLive
	var intHost: int = nodLive.whose_offer() if nodLive.nodRoom != null else 0
	var bolFetching: bool = not nodLive.strFetching.is_empty()
	visible = (intHost > 0 or bolFetching) and nodMain.bolPlaying and nodMain._ctlMenu == null and not nodMain.nodLoading.is_covering()
	if not visible:
		return
	if _strWrongOf != LiveRide.strMoved:
		_strWrong = ""
	var strAsk: String = nodLive.strFetching if bolFetching else _strWrong
	if strAsk.is_empty():
		strAsk = "%s moved to %s. Follow?" % [nodLive.who(intHost), nodLive.dicRiders[intHost].dicAbout.title]
	var bolPad: bool = not Input.get_connected_joypads().is_empty()
	var strFollow: String = "" if GameSettings.touch_shown() else "  (G%s)" % (" or X" if bolPad else "")
	var strStay: String = "" if GameSettings.touch_shown() else "  (H%s)" % (" or B" if bolPad else "")
	_lblAsk.text = strAsk
	_btnFollow.visible = not bolFetching
	_btnFollow.text = ("Follow" if _strWrong.is_empty() else "Try again") + strFollow
	_btnStay.text = ("Stop" if bolFetching else "Stay here") + strStay
	if size.y > get_combined_minimum_size().y: # (Words that wrap want too much at first, and a shorter text leaves it too high.)
		reset_size()


## This spot of the screen is the card's.
func covers(vc2At: Vector2) -> bool:
	return visible and get_global_rect().has_point(vc2At)


func follow() -> void:
	if not visible or not nodMain.nodLive.strFetching.is_empty():
		return
	_strWrong = ""
	_strWrongOf = LiveRide.strMoved
	_strWrong = await nodMain.nodLive.go_to(true)


## No, or no more of this map if it was on its way.
func stay() -> void:
	if not visible:
		return
	if not nodMain.nodLive.strFetching.is_empty():
		nodMain.nodLive.stop_fetching()
	LiveRide.strMoved = ""


func _unhandled_input(evInput: InputEvent) -> void:
	if not visible:
		return
	var evKey: InputEventKey = evInput as InputEventKey
	var evButton: InputEventJoypadButton = evInput as InputEventJoypadButton
	var bolKey: bool = evKey != null and evKey.pressed and not evKey.echo
	var bolButton: bool = evButton != null and evButton.pressed
	if (bolKey and evKey.physical_keycode == KEY_FOLLOW) or (bolButton and evButton.button_index == JOY_FOLLOW):
		get_viewport().set_input_as_handled()
		follow()
	elif (bolKey and evKey.physical_keycode == KEY_STAY) or (bolButton and evButton.button_index == JOY_STAY):
		get_viewport().set_input_as_handled()
		stay()
