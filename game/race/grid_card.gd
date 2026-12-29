class_name GridCard
extends Control
## The card on the grid of a race with friends (LiveRace): who is there, what the others in the ride are doing, and for the one who
## starts it the button to do so. It goes when the countdown begins.
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It shows by itself while RaceEvent waits for friends.

const FLT_WIDE: float = 460.0
const INT_TEXT: int = 21

@export var nodMain: Main

var _pnlCard: PanelContainer
var _lblRace: Label
var _boxRiders: VBoxContainer
var _lblWait: Label
var _btnStart: Button
var _btnTitle: Button
var _strShown: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	add_child(_pnlCard)
	var boxCard: VBoxContainer = Ui.fill_card(_pnlCard, FLT_WIDE)
	boxCard.add_child(Ui.title("On the grid", 40))
	_lblRace = Ui.words("", 18, Ui.COL_FAINT)
	_lblRace.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boxCard.add_child(_lblRace)
	_boxRiders = VBoxContainer.new()
	_boxRiders.add_theme_constant_override("separation", 3)
	boxCard.add_child(_boxRiders)
	_lblWait = Ui.words("", 18, Ui.COL_FAINT)
	boxCard.add_child(_lblWait)
	_btnStart = Ui.main_button("Start the race", func() -> void: nodMain.nodRace.objLive.press_start(), 62.0)
	boxCard.add_child(_btnStart)
	_btnTitle = Ui.button("Title screen", func() -> void: nodMain._leave_for_title())
	boxCard.add_child(_btnTitle)
	visible = false


func _process(_fltDelta: float) -> void:
	var bolWas: bool = visible
	visible = nodMain.nodRace.enmState == RaceEvent.State.WAITING and nodMain._ctlMenu == null and not nodMain.nodLoading.is_covering()
	if not visible:
		return
	if not bolWas:
		_strShown = ""
	_show_grid(nodMain.nodRace.objLive)


func _show_grid(objLive: LiveRace) -> void:
	var nodLive: LiveRide = nodMain.nodLive
	var arrLines: Array[Array] = [["You", RouteMap.COL_YOU]]
	for intNumber: int in nodLive.dicRiders:
		arrLines.append(["%s %s" % [nodLive.who(intNumber), doing(objLive, intNumber)], nodLive.dicRiders[intNumber].colRider.lightened(0.35)])
	var bolStarts: bool = objLive.is_starter()
	var strWait: String = ""
	if not nodLive.is_on():
		strWait = "You are not in a ride any more. %s" % nodLive.nodRoom.strTrouble
	elif nodLive.nodRoom.enmState == LiveRoom.State.WAITING:
		strWait = nodLive.nodRoom.strTrouble if not nodLive.nodRoom.strTrouble.is_empty() else "Connecting to your friends..."
	elif objLive.arrFriends.is_empty():
		strWait = "Waiting for friends. They join your ride with the share code %s, and then press the button with \"Race\" on their Friends card." % nodLive.nodRoom.strCode if LiveRide.bolOwn else "Waiting for the others to get here."
	elif not bolStarts:
		strWait = "%s starts the race." % nodLive.who(objLive.starter())
	var strNow: String = "%s %s %s %s" % [arrLines, strWait, bolStarts, objLive.arrFriends.size()]
	if strNow == _strShown:
		return
	_strShown = strNow
	_lblRace.text = "%s, %d lap%s%s" % [nodMain.nodRace.objRoute.strName, nodMain.nodRace.intLaps, "" if nodMain.nodRace.intLaps == 1 else "s", ", with pit stops" if nodMain.nodRace.bolStops else ""]
	for nodOld: Node in _boxRiders.get_children():
		_boxRiders.remove_child(nodOld)
		nodOld.queue_free()
	for arrLine: Array in arrLines:
		var lblLine: Label = Ui.words(str(arrLine[0]), INT_TEXT, arrLine[1])
		_boxRiders.add_child(lblLine)
	_lblWait.text = strWait
	_lblWait.visible = not strWait.is_empty()
	var bolFocus: bool = _btnStart.disabled or not _btnStart.visible
	_btnStart.visible = bolStarts
	_btnStart.disabled = objLive.arrFriends.is_empty()
	_btnStart.text = "Start the race" if objLive.arrFriends.is_empty() else "Start the race, %d riders" % (objLive.arrFriends.size() + 1)
	if bolFocus and bolStarts and not _btnStart.disabled:
		_btnStart.grab_focus.call_deferred()


## What somebody in the ride is up to.
static func doing(objLive: LiveRace, intNumber: int) -> String:
	var dicAbout: Dictionary = objLive.nodLive.dicRiders[intNumber].dicAbout
	if objLive.is_ready(intNumber):
		return "is ready"
	if dicAbout.is_empty() or int(dicAbout.v) != LiveRide.INT_VERSION:
		return "has another version of the game"
	if objLive.has_picked_it(dicAbout):
		return "is loading" if int(dicAbout.race.at) == LiveRace.At.GRID else "is still racing" if int(dicAbout.race.at) == LiveRace.At.RACING else "is looking at the results"
	return "is not here yet" if not bool(dicAbout.riding) else "is riding somewhere else"
