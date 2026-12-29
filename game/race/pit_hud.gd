class_name PitHud
extends Control
## In an event with stops: along the bottom how much fuel there is, how worn the tyres are and how badly the rider needs the
## toilet; a line of advice when the bay is near or the fuel gone; and in the bay a card with the jobs. Hold a job's key, its
## button on a gamepad (the cross of four), or the button itself on a touch screen, until it is done.
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It shows by itself while RaceEvent has stops on. It adds the
## actions in ARR_ACTIONS to the InputMap if they are missing.

const ARR_ACTIONS: Array[String] = ["pit_fuel", "pit_road_tyres", "pit_wet_tyres", "pit_toilet"]
const ARR_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]
const ARR_PAD: Array[JoyButton] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]
const ARR_JOBS: Array[String] = ["Fuel", "Road tyres", "Wet tyres", "Toilet"]
const FLT_BOTTOM: float = 14.0
## Below this many laps of fuel, above this much wear and need, the bar turns red.
const FLT_LOW_FUEL: float = 0.5
const FLT_WORN: float = 0.7
## The bay is announced this far before it (m).
const FLT_SOON: float = 600.0
const COL_GOOD: Color = Color(0.45, 0.85, 0.4)
const COL_BAD: Color = Color(1.0, 0.42, 0.32)

@export var nodMain: Main

var _lblAdvice: Label
var _pnlJobs: PanelContainer
var _lblJobs: Label
var _arrButtons: Array[Button] = []
var _arrShares: Array[ProgressBar] = []
var _arrBars: Array[ProgressBar] = []
var _arrTexts: Array[Label] = []
var _intHeld: int = -1                         # the button on the screen that is held


func _ready() -> void:
	_add_actions()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	var boxAll: VBoxContainer = VBoxContainer.new()
	boxAll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boxAll.add_theme_constant_override("separation", 8)
	add_child(boxAll)
	boxAll.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(FLT_BOTTOM))
	boxAll.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boxAll.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lblAdvice = Ui.text("", 28)
	_lblAdvice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lblAdvice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lblAdvice.add_theme_color_override("font_color", Ui.COL_EDGE)
	_lblAdvice.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_lblAdvice.add_theme_constant_override("outline_size", 8)
	boxAll.add_child(_lblAdvice)
	_pnlJobs = _panel(boxAll)
	var boxJobs: VBoxContainer = VBoxContainer.new()
	boxJobs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pnlJobs.add_child(boxJobs)
	_lblJobs = Ui.text("", 20)
	_lblJobs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boxJobs.add_child(_lblJobs)
	var rowJobs: HBoxContainer = HBoxContainer.new()
	rowJobs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rowJobs.add_theme_constant_override("separation", 10)
	boxJobs.add_child(rowJobs)
	for intJob: int in ARR_JOBS.size():
		_add_job(intJob, rowJobs)
	var pnlNeeds: PanelContainer = _panel(boxAll)
	pnlNeeds.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rowNeeds: HBoxContainer = HBoxContainer.new()
	rowNeeds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rowNeeds.add_theme_constant_override("separation", 22)
	pnlNeeds.add_child(rowNeeds)
	for intNeed: int in 3:
		var boxNeed: VBoxContainer = VBoxContainer.new()
		boxNeed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boxNeed.add_theme_constant_override("separation", 3)
		rowNeeds.add_child(boxNeed)
		var lblNeed: Label = Ui.text("", 17)
		lblNeed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lblNeed.custom_minimum_size.x = 158.0
		boxNeed.add_child(lblNeed)
		_arrTexts.append(lblNeed)
		_arrBars.append(_bar(boxNeed, 9.0))
	visible = false


static func _add_actions() -> void:
	for intJob: int in ARR_ACTIONS.size():
		if InputMap.has_action(ARR_ACTIONS[intJob]):
			continue
		InputMap.add_action(ARR_ACTIONS[intJob])
		var evKey: InputEventKey = InputEventKey.new()
		evKey.physical_keycode = ARR_KEYS[intJob]
		InputMap.action_add_event(ARR_ACTIONS[intJob], evKey)
		var evPad: InputEventJoypadButton = InputEventJoypadButton.new()
		evPad.button_index = ARR_PAD[intJob]
		InputMap.action_add_event(ARR_ACTIONS[intJob], evPad)


func _panel(boxInto: VBoxContainer) -> PanelContainer:
	var pnlNew: PanelContainer = PanelContainer.new()
	pnlNew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sbxBack: StyleBoxFlat = StyleBoxFlat.new()
	sbxBack.bg_color = RaceHud.COL_BACK
	sbxBack.set_corner_radius_all(12)
	sbxBack.set_content_margin_all(9.0)
	sbxBack.content_margin_left = 16.0
	sbxBack.content_margin_right = 16.0
	pnlNew.add_theme_stylebox_override("panel", sbxBack)
	boxInto.add_child(pnlNew)
	return pnlNew


func _add_job(intJob: int, rowJobs: HBoxContainer) -> void:
	var btnJob: Button = Button.new()
	btnJob.text = "%d  %s" % [intJob + 1, ARR_JOBS[intJob]] if not GameSettings.touch_shown() else ARR_JOBS[intJob]
	btnJob.focus_mode = Control.FOCUS_NONE
	btnJob.custom_minimum_size = Vector2(148.0, 54.0)
	btnJob.button_down.connect(func() -> void: _intHeld = intJob)
	btnJob.button_up.connect(func() -> void: _intHeld = -1)
	rowJobs.add_child(btnJob)
	_arrButtons.append(btnJob)
	var prgShare: ProgressBar = _bar(btnJob, 6.0)
	prgShare.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 4)
	_arrShares.append(prgShare)


func _bar(ctlInto: Control, fltHigh: float) -> ProgressBar:
	var prgNew: ProgressBar = ProgressBar.new()
	prgNew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prgNew.show_percentage = false
	prgNew.max_value = 1.0
	prgNew.step = 0.001
	prgNew.custom_minimum_size.y = fltHigh
	for strPart: String in ["background", "fill"]:
		var sbxPart: StyleBoxFlat = StyleBoxFlat.new()
		sbxPart.bg_color = Color(0.0, 0.0, 0.0, 0.5) if strPart == "background" else Color.WHITE
		sbxPart.set_corner_radius_all(3)
		prgNew.add_theme_stylebox_override(strPart, sbxPart)
	ctlInto.add_child(prgNew)
	return prgNew


func _process(_fltDelta: float) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objNeeds: RideNeeds = nodBike.objNeeds
	visible = nodMain.nodRace.is_on() and objNeeds != null
	if not visible:
		_intHeld = -1
		return
	if not nodBike.is_auto():
		nodBike.objStop.rest()
		nodBike.intPitJob = _wanted()
	_show_need(0, "Fuel: %.1f laps" % objNeeds.laps_left() if not objNeeds.is_empty() else "No fuel", objNeeds.fltFuel, objNeeds.laps_left() < FLT_LOW_FUEL)
	_show_need(1, "%s%s" % [RideNeeds.ARR_TYRE_NAMES[objNeeds.enmTyre], ": worn" if objNeeds.fltWear > FLT_WORN else ""], 1.0 - objNeeds.fltWear, objNeeds.fltWear > FLT_WORN)
	_show_need(2, "Toilet: %s" % ("fine" if objNeeds.fltToilet < RideNeeds.FLT_PRESSING * 0.6 else ("soon" if objNeeds.fltToilet < RideNeeds.FLT_PRESSING else "badly")), objNeeds.fltToilet, objNeeds.fltToilet >= RideNeeds.FLT_PRESSING)
	_lblAdvice.text = advice(nodMain.nodRace)
	_pnlJobs.visible = nodBike.is_in_bay() and not nodBike.is_auto()
	if _pnlJobs.visible:
		_show_jobs(nodBike)


func _show_need(intNeed: int, strText: String, fltShare: float, bolBad: bool) -> void:
	_arrTexts[intNeed].text = strText
	_arrTexts[intNeed].add_theme_color_override("font_color", COL_BAD if bolBad else Color.WHITE)
	_arrBars[intNeed].value = fltShare
	(_arrBars[intNeed].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = COL_BAD if bolBad else COL_GOOD


func _show_jobs(nodBike: RoadBike) -> void:
	var objNeeds: RideNeeds = nodBike.objNeeds
	var bolStands: bool = nodBike.stands_in_bay()
	_lblJobs.text = "Hold a job until it is done, then ride on" if bolStands else "Stop here"
	for intJob: int in ARR_JOBS.size():
		_arrButtons[intJob].disabled = not bolStands or not objNeeds.can_do(intJob) or (objNeeds.is_away() and intJob != RideNeeds.Job.TOILET)
		_arrShares[intJob].value = objNeeds.share(intJob)
		(_arrShares[intJob].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Ui.COL_EDGE if objNeeds.intDoing == intJob else COL_GOOD


## The job whose key or button is held, or -1.
func _wanted() -> int:
	for intJob: int in ARR_ACTIONS.size():
		if nodMain.nodBike.bolInputEnabled and Input.is_action_pressed(ARR_ACTIONS[intJob]):
			return intJob
	return _intHeld


## What the player should know now, or "".
static func advice(nodRace: RaceEvent) -> String:
	var nodBike: RoadBike = nodRace.nodBike
	var objNeeds: RideNeeds = nodBike.objNeeds
	if nodRace.enmState != RaceEvent.State.RUNNING or nodBike.is_in_bay() or nodBike.is_auto():
		return ""
	var objRoute: RoadRoute = nodRace.objRoute
	var fltTo: float = fposmod(objRoute.fltPit - nodBike.fltAlong, objRoute.length())
	var intAfter: int = roundi((nodRace.objPlayer.progress() + fltTo - objRoute.pit_past()) / objRoute.length()) # Laps done by then, or a little later at the line.
	var strBay: String = "pit lane" if objRoute.objPit.is_lane() else "pit bay"
	if intAfter < 1 or intAfter >= nodRace.intLaps:
		return "Out of fuel: slowly on to the finish" if objNeeds.is_empty() else ""
	if objNeeds.is_empty():
		return "Out of fuel: slowly on to the pit bay, just past the line" if not objRoute.objPit.is_lane() else "Out of fuel: slowly on to the pit lane in %s" % _far(fltTo)
	var bolMust: bool = objNeeds.laps_left() < minf(float(nodRace.intLaps - intAfter) - objNeeds.fltPart, 1.0) + fltTo / objRoute.length()
	if fltTo > FLT_SOON and not (bolMust and fltTo < FLT_SOON * 3.0):
		return ""
	if bolMust:
		return "Stop for fuel: %s on the left in %s" % [strBay, _far(fltTo)]
	if objNeeds.laps_left() - fltTo / objRoute.length() < float(nodRace.intLaps - intAfter) - objNeeds.fltPart or objNeeds.fltWear > FLT_WORN or objNeeds.fltToilet > RideNeeds.FLT_PRESSING:
		return "%s on the left in %s" % [strBay.capitalize(), _far(fltTo)]
	return ""


static func _far(fltMetres: float) -> String:
	return "%.1f miles" % (fltMetres / ViewHud.FLT_MILE) if fltMetres > ViewHud.FLT_MILE * 0.5 else "%d m" % (ceili(fltMetres / 50.0) * 50)
