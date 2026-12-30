class_name RaceHud
extends Control
## What an event shows while riding: along the top the place or the time so far, the lap, and how far it is to the riders ahead
## and behind or to your best; in the middle the countdown, the split times, and the chequered flag at the end.
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It shows by itself while RaceEvent is on. (The map has
## the riders as dots: RouteMap.)

const FLT_WIDE: float = 620.0
const FLT_TOP: float = 14.0
## With the touch controls their round buttons are up there.
const FLT_TOP_TOUCH: float = 118.0
const FLT_SPLIT_TIME: float = 4.0
## Each square of the flag (pixels), and how long it is there before the results (s).
const FLT_SQUARE: float = 34.0
const FLT_FLAG_TIME: float = 3.0
## In at least this share of the slipstream there is, it says so.
const FLT_TOW_SHOWN: float = 0.4
const COL_BACK: Color = Color(0.06, 0.12, 0.1, 0.7)
const COL_AHEAD: Color = Color(0.45, 0.95, 0.5)
const COL_BEHIND: Color = Color(1.0, 0.5, 0.42)

@export var nodMain: Main

var _pnlTop: PanelContainer
var _lblMain: Label
var _lblGaps: Label
var _lblBig: Label
var _lblWhere: Label
var _lblSplit: Label
var _fltSplitLeft: float = 0.0
var _fltFlag: float = INF                      # seconds since the finish


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pnlTop = PanelContainer.new()
	_pnlTop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sbxBack: StyleBoxFlat = StyleBoxFlat.new()
	sbxBack.bg_color = COL_BACK
	sbxBack.set_corner_radius_all(12)
	sbxBack.set_content_margin_all(8.0)
	_pnlTop.add_theme_stylebox_override("panel", sbxBack)
	_pnlTop.custom_minimum_size.x = FLT_WIDE
	add_child(_pnlTop)
	_pnlTop.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_pnlTop.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var boxTop: VBoxContainer = VBoxContainer.new()
	boxTop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boxTop.add_theme_constant_override("separation", 0)
	_pnlTop.add_child(boxTop)
	_lblMain = _label(27, boxTop)
	_lblGaps = _label(19, boxTop)
	_lblBig = _label(150, self, 0.2)
	_lblBig.add_theme_color_override("font_color", Ui.COL_EDGE)
	_lblWhere = _label(26, self, 0.2)
	_lblSplit = _label(44, self, 0.24)
	nodMain.nodRace.counted.connect(func(strSays: String) -> void: _lblBig.text = strSays)
	nodMain.nodRace.split.connect(_on_split)
	nodMain.nodRace.finished.connect(func() -> void:
		_fltFlag = 0.0
		_fltSplitLeft = 0.0)
	visible = false


## Writing with a dark edge; with fltDown that far down the screen (0 to 1), across all of it.
func _label(intSize: int, ctlInto: Control, fltDown: float = -1.0) -> Label:
	var lblNew: Label = Ui.text("", intSize)
	lblNew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lblNew.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctlInto.add_child(lblNew)
	if fltDown >= 0.0:
		lblNew.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		lblNew.anchor_top = fltDown
		lblNew.anchor_bottom = fltDown
		lblNew.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
		lblNew.add_theme_constant_override("outline_size", maxi(roundi(float(intSize) * 0.2), 8))
	return lblNew


func _on_split(strWhere: String, fltBehind: float, strWhom: String) -> void:
	_fltSplitLeft = FLT_SPLIT_TIME
	_lblWhere.text = strWhere
	var bolRace: bool = nodMain.nodRace.enmKind == RaceEvent.Kind.RACE
	var bolBehind: bool = fltBehind > 0.0 or (bolRace and not is_nan(fltBehind)) # (In a race it is the leader who is compared with.)
	_lblSplit.text = "" if is_nan(fltBehind) else "%s %s %s" % [gap_text(absf(fltBehind)), "behind" if bolBehind else "ahead of", strWhom]
	if bolRace and is_nan(fltBehind):
		_lblSplit.text = "In the lead"
	_lblSplit.add_theme_color_override("font_color", COL_BEHIND if bolBehind else COL_AHEAD)


## "1.4 s", or minutes if it is more than one.
static func gap_text(fltSeconds: float) -> String:
	return "%.1f s" % fltSeconds if fltSeconds < 60.0 else RideStats.time_text(fltSeconds)


## 1st, 2nd, 3rd, 4th.
static func place_text(intPlace: int) -> String:
	if intPlace % 100 >= 11 and intPlace % 100 <= 13:
		return "%dth" % intPlace
	var arrEnds: Array[String] = ["th", "st", "nd", "rd"]
	return "%d%s" % [intPlace, arrEnds[intPlace % 10] if intPlace % 10 < arrEnds.size() else "th"]


func _process(fltDelta: float) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	visible = nodRace.is_on()
	if not visible:
		_fltFlag = INF
		_fltSplitLeft = 0.0
		return
	var bolFinished: bool = nodRace.enmState == RaceEvent.State.FINISHED
	if bolFinished:
		_fltFlag += fltDelta
		queue_redraw()
	else:
		_fltFlag = INF
	_fltSplitLeft = maxf(_fltSplitLeft - fltDelta, 0.0)
	_lblWhere.visible = _fltSplitLeft > 0.0
	_lblSplit.visible = _fltSplitLeft > 0.0
	_lblSplit.modulate.a = minf(_fltSplitLeft * 2.0, 1.0)
	_lblWhere.modulate.a = _lblSplit.modulate.a
	_pnlTop.visible = not bolFinished and nodRace.enmState != RaceEvent.State.WAITING
	var fltTop: float = FLT_TOP_TOUCH if GameSettings.touch_shown() else FLT_TOP
	_pnlTop.offset_top = fltTop
	_pnlTop.offset_bottom = fltTop # (It grows down as it needs.)
	if bolFinished:
		_lblBig.text = "" # (The flag says it.)
		return
	_show_top(nodRace)


func _show_top(nodRace: RaceEvent) -> void:
	var objYou: RaceEvent.Rider = nodRace.objPlayer
	var strLap: String = "Lap %d of %d" % [mini(objYou.fltLaps.size() + 1, nodRace.intLaps), nodRace.intLaps]
	var strTime: String = RideStats.time_text(objYou.time())
	if nodRace.enmKind == RaceEvent.Kind.TRIAL:
		_lblMain.text = "%s     %s" % [strTime, strLap]
		var fltBehind: float = nodRace.behind_best()
		_lblGaps.text = "No time to beat yet" if not is_finite(nodRace.objBest.fltTotal) else "Best %s" % RideStats.time_text(nodRace.objBest.fltTotal)
		if not is_nan(fltBehind):
			_lblGaps.text = "%s %s your best" % [gap_text(absf(fltBehind)), "behind" if fltBehind > 0.0 else "ahead of"]
		if Campaign.is_on():
			_lblGaps.text = "%s      %s" % [_medal_text(nodRace), _lblGaps.text]
		return
	var arrOrder: Array[RaceEvent.Rider] = nodRace.order()
	var intAt: int = arrOrder.find(objYou)
	_lblMain.text = "%s of %d     %s     %s" % [place_text(intAt + 1), arrOrder.size(), strLap, strTime]
	var arrGaps: Array[String] = []
	if intAt > 0:
		arrGaps.append("Ahead: %s%s" % [arrOrder[intAt - 1].strName, _gap(nodRace.gap(objYou, arrOrder[intAt - 1]))])
	if intAt < arrOrder.size() - 1:
		arrGaps.append("Behind: %s%s" % [arrOrder[intAt + 1].strName, _gap(nodRace.gap(arrOrder[intAt + 1], objYou))])
	if nodRace.fltSlipstream > 0.0 and objYou.nodRides.fltTow > nodRace.fltSlipstream * FLT_TOW_SHOWN:
		arrGaps.append("In the slipstream")
	_lblGaps.text = "      ".join(arrGaps)


## The best medal there is still time for.
func _medal_text(nodRace: RaceEvent) -> String:
	var fltTimes: PackedFloat32Array = Campaign.medal_times(nodRace.objRoute.fltLapTime, nodRace.intLaps, nodRace.objPlayer.bolWet)
	var enmStill: Campaign.Medal = Campaign.medal_for_time(nodRace.objPlayer.time(), fltTimes)
	if enmStill == Campaign.Medal.NONE:
		return "Too late for a medal"
	return "%s until %s" % [Campaign.ARR_MEDAL_NAMES[enmStill], RideStats.time_text(fltTimes[int(Campaign.Medal.GOLD) - int(enmStill)])]


func _gap(fltSeconds: float) -> String:
	return "" if is_nan(fltSeconds) else "  " + gap_text(fltSeconds)


## The chequered flag: a waving band across the screen, with what it means on it.
func _draw() -> void:
	if _fltFlag > FLT_FLAG_TIME:
		return
	var fltAlpha: float = minf(_fltFlag * 4.0, 1.0) * clampf((FLT_FLAG_TIME - _fltFlag) * 2.0, 0.0, 1.0)
	var intRows: int = 5
	var fltUp: float = size.y * 0.2
	for intColumn: int in ceili(size.x / FLT_SQUARE):
		var fltWave: float = sin(float(intColumn) * 0.35 - _fltFlag * 6.0) * FLT_SQUARE * 0.35
		for intRow: int in intRows:
			var colSquare: Color = Color(0.96, 0.96, 0.94) if (intColumn + intRow) % 2 == 0 else Color(0.05, 0.05, 0.06)
			draw_rect(Rect2(float(intColumn) * FLT_SQUARE, fltUp + float(intRow) * FLT_SQUARE + fltWave, FLT_SQUARE + 1.0, FLT_SQUARE + 1.0), Color(colSquare, fltAlpha * 0.9))
