class_name BikeDials
extends Control
## Two round dials while you are on the bike, drawn in code: the rev counter, with its red zone, the gear and how
## much riding help is on, and the speedometer in mph. On roller skates the first one says how fresh the legs are and what they do. Beside them a small tyre says how warm the tyres are and
## whether the road is wet, by colour and in a word. After SnowTrain's TrainDials.
##
## Drop it in: a Control under a CanvasLayer, with nodMain set. It puts itself in the lower left corner, or the
## upper left with keep_high(), clear of the touch controls and the route map. fltTimes makes it larger or smaller,
## or 0 hides it (GameSettings).

const FLT_CORNER: float = 14.0                  # from the corner of the screen (pixels)
const FLT_GAP: float = 10.0                     # between the dials
const COL_FACE: Color = Color(0.06, 0.12, 0.1, 0.78)
const COL_RIM: Color = Color(0.96, 0.66, 0.13)
const COL_INK: Color = Color(0.95, 0.96, 0.93)
const COL_NEEDLE: Color = Color(1.0, 0.5, 0.12)
const COL_RED: Color = Color(0.93, 0.2, 0.15)
const COL_COLD: Color = Color(0.4, 0.7, 1.0)
const COL_WARM: Color = Color(0.45, 0.85, 0.4)
## The tyre's share of a dial's height, and how warm is ready.
const FLT_TYRE: float = 0.46
const FLT_READY: float = 0.9
## The scales go from lower left round the top to lower right.
const FLT_SWEEP_FROM: float = PI * 0.75
const FLT_SWEEP: float = PI * 1.5

@export var nodMain: Main
## Across each dial (pixels on a screen 900 high). The options multiply it (fltTimes).
@export var fltDiameter: float = 160.0
## The end of the speed scale (mph), in twenties.
@export var fltTopMph: float = 220.0
## The rev scale, in thousands a minute: its end, where red begins, and what the engine does at full revs.
@export var fltTopRevs: float = 14.0
@export var fltRedFrom: float = 12.0
@export var fltFullRevs: float = 13.0
@export_group("Roller skates")
## The end of the speed scale on skates (mph). Their other dial has how fresh the legs are, in percent, red below the second.
@export var fltTopMphSkates: float = 60.0
@export var fltTiredLegs: float = 25.0

var fltTimes: float = 1.0

var _bolHigh: bool = false
## What the needles show, eased so that a change of gear swings the needle.
var _fltRevs: float = 0.0
var _fltMph: float = 0.0
var _bolSkates: bool = false
var _strMiddle: String = ""                     # what is written on both, to draw the text only when it changes
var _ctlNeedles: Control
var _ctlText: Control
var _fntDial: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fntDial = ThemeDB.fallback_font
	_ctlText = _layer(_draw_text)
	_ctlNeedles = _layer(_draw_needles)
	_place()


func _layer(cbDraw: Callable) -> Control:
	var ctlLayer: Control = Control.new()
	ctlLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctlLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctlLayer.draw.connect(cbDraw)
	add_child(ctlLayer)
	return ctlLayer


func keep_high(bolHigh: bool) -> void:
	_bolHigh = bolHigh
	_place()


func _place() -> void:
	var fltAcross: float = fltDiameter * fltTimes
	# Up there the debug read-out comes first.
	var lblReadout: Label = nodMain.nodHud.get_node("ViewHud") as Label
	var fltTop: float = lblReadout.get_rect().end.y + 6.0 if _bolHigh and lblReadout.visible else FLT_CORNER
	set_anchors_preset(Control.PRESET_TOP_LEFT if _bolHigh else Control.PRESET_BOTTOM_LEFT)
	offset_left = FLT_CORNER
	offset_right = FLT_CORNER + fltAcross * (2.0 + FLT_TYRE) + FLT_GAP * 2.0
	offset_top = fltTop if _bolHigh else -FLT_CORNER - fltAcross
	offset_bottom = offset_top + fltAcross
	for ctlLayer: Control in [self, _ctlText, _ctlNeedles]:
		ctlLayer.queue_redraw()


func _process(fltDelta: float) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	visible = fltTimes > 0.0 and nodBike.objRoute != null
	if not visible:
		return
	if _bolHigh:
		_place() # (The read-out comes and goes, and grows.)
	var fltEase: float = 1.0 - exp(-16.0 * fltDelta)
	if nodBike.bolSkates != _bolSkates:
		_bolSkates = nodBike.bolSkates
		queue_redraw()
	var fltRevs: float = lerpf(_fltRevs, nodBike.fltRevs * fltFullRevs if not _bolSkates else nodBike.objLegs.fltStamina * 100.0, fltEase)
	var fltMph: float = lerpf(_fltMph, absf(nodBike.fltSpeed) * ViewHud.FLT_MPH, fltEase)
	if absf(fltRevs - _fltRevs) > 0.001 or absf(fltMph - _fltMph) > 0.01:
		_fltRevs = fltRevs
		_fltMph = fltMph
		_ctlNeedles.queue_redraw()
	var strMiddle: String = "%s %d %s %s %d %s" % [_doing(), roundi(absf(nodBike.fltSpeed) * ViewHud.FLT_MPH), nodBike.fltHelp, nodBike.bolTyreWarmth, roundi(nodBike.fltTyreHeat * 50.0), road_word()]
	if strMiddle != _strMiddle:
		_strMiddle = strMiddle
		_ctlText.queue_redraw()


# ---------------------------------------------------------------- drawing

func _radius() -> float:
	return size.y * 0.5


func _middle(intDial: int) -> Vector2:
	return Vector2(_radius() + float(intDial) * (size.y + FLT_GAP), _radius())


## The faces and scales, which stay the same.
func _draw() -> void:
	var fltR: float = _radius()
	for intDial: int in 2:
		draw_circle(_middle(intDial), fltR, COL_FACE, true, -1.0, true)
		draw_arc(_middle(intDial), fltR - 1.5, 0.0, TAU, 64, COL_RIM, 2.5, true)
	if _bolSkates:
		draw_arc(_middle(0), fltR * 0.86, _angle(0.0), _angle(fltTiredLegs / 100.0), 24, COL_RED, fltR * 0.1, true)
		for intMark: int in 11:
			_mark(0, float(intMark) / 10.0, intMark % 2 == 0, str(intMark * 10), COL_RED if float(intMark) * 10.0 < fltTiredLegs else COL_INK)
	else:
		draw_arc(_middle(0), fltR * 0.86, _angle(fltRedFrom / fltTopRevs), _angle(1.0), 24, COL_RED, fltR * 0.1, true)
		for intMark: int in roundi(fltTopRevs) + 1:
			_mark(0, float(intMark) / fltTopRevs, intMark % 2 == 0, str(intMark), COL_RED if float(intMark) >= fltRedFrom else COL_INK)
	var fltEach: float = 20.0 if not _bolSkates else 5.0
	for intMark: int in roundi(_top_mph() / fltEach) + 1:
		_mark(1, float(intMark) * fltEach / _top_mph(), intMark % 2 == 0, str(roundi(float(intMark) * fltEach)), COL_INK)
	_text(self, _middle(0) + Vector2(0.0, -fltR * 0.3), "x1000" if not _bolSkates else "legs", fltR * 0.13, Color(COL_INK, 0.7))
	_text(self, _middle(1) + Vector2(0.0, fltR * 0.72), "mph", fltR * 0.17, Color(COL_INK, 0.7))


func _mark(intDial: int, fltShare: float, bolLong: bool, strNumber: String, colMark: Color) -> void:
	var fltR: float = _radius()
	var vc2Out: Vector2 = Vector2.from_angle(_angle(fltShare))
	draw_line(_middle(intDial) + vc2Out * fltR * (0.76 if bolLong else 0.82), _middle(intDial) + vc2Out * fltR * 0.91, COL_INK, 2.0 if bolLong else 1.2, true)
	if bolLong:
		_text(self, _middle(intDial) + vc2Out * fltR * 0.6, strNumber, fltR * 0.17, colMark)


func _top_mph() -> float:
	return fltTopMph if not _bolSkates else fltTopMphSkates


## The gear, or what a skater does.
func _doing() -> String:
	var nodBike: RoadBike = nodMain.nodBike
	if not nodBike.bolSkates:
		return str(nodBike.intGear)
	var objLegs: SkateLegs = nodBike.objLegs
	if objLegs.fltWobble > 0.15:
		return "steady!"
	if objLegs.fltDrag > 0.3:
		return "brake"
	if objLegs.fltEffort > 0.3:
		return "push"
	return "tuck" if objLegs.fltTuck > 0.5 else "roll"


## The gear, the help and the speed as a number.
func _draw_text() -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var fltR: float = _radius()
	_text(_ctlText, _middle(0) + Vector2(0.0, fltR * (0.42 if not _bolSkates else 0.3)), _doing(), fltR * (0.42 if not _bolSkates else 0.26), COL_INK if not _bolSkates or nodBike.objLegs.fltWobble <= 0.15 else COL_RED)
	if nodBike.is_helped():
		var strHelp: String = GameSettings.help_name(nodBike.fltHelp)
		_text(_ctlText, _middle(0) + Vector2(0.0, fltR * 0.74), "help " + strHelp if strHelp.is_valid_float() else strHelp, fltR * 0.17, COL_RIM)
	_text(_ctlText, _middle(1) + Vector2(0.0, fltR * 0.45), str(roundi(absf(nodBike.fltSpeed) * ViewHud.FLT_MPH)), fltR * 0.34, COL_INK) # (Three figures, between 0 and 200.)

	_draw_tyre()


## What to say about the road: nothing when it is dry.
func road_word() -> String:
	var fltWet: float = nodMain.nodWeather.fltRoadWet
	return "wet road" if fltWet > 0.5 else ("damp road" if fltWet > 0.1 else "")


static func tyre_word(fltHeat: float) -> String:
	return "ready" if fltHeat >= FLT_READY else ("warming" if fltHeat > 0.35 else "cold")


func _draw_tyre() -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var strRoad: String = road_word()
	var bolWarmth: bool = nodBike.bolTyreWarmth and not nodBike.bolSkates
	if not bolWarmth and strRoad.is_empty():
		return
	var fltWide: float = size.y * FLT_TYRE
	var recBack: Rect2 = Rect2(size.x - fltWide, size.y * 0.3, fltWide, size.y * 0.7)
	_ctlText.draw_rect(recBack, COL_FACE)
	var fltHigh: float = size.y * 0.095 # of the words
	if bolWarmth:
		var fltHeat: float = nodBike.fltTyreHeat
		var colHeat: Color = COL_COLD.lerp(COL_RIM, clampf(fltHeat / 0.6, 0.0, 1.0)).lerp(COL_WARM, smoothstep(0.7, FLT_READY, fltHeat))
		var vc2Hub: Vector2 = recBack.position + Vector2(fltWide * 0.5, fltWide * 0.44)
		var fltRound: float = fltWide * 0.32
		_ctlText.draw_arc(vc2Hub, fltRound, 0.0, TAU, 40, Color(COL_INK, 0.2), fltWide * 0.12, true)
		_ctlText.draw_arc(vc2Hub, fltRound, -PI * 0.5, -PI * 0.5 + TAU * maxf(fltHeat, 0.02), 40, colHeat, fltWide * 0.12, true)
		_text(_ctlText, vc2Hub, "tyres", fltHigh * 0.85, COL_INK)
		_text(_ctlText, recBack.position + Vector2(fltWide * 0.5, recBack.size.y * 0.72), tyre_word(fltHeat), fltHigh, colHeat)
	if not strRoad.is_empty():
		_text(_ctlText, recBack.position + Vector2(fltWide * 0.5, recBack.size.y * 0.89), strRoad, fltHigh, COL_COLD)


func _draw_needles() -> void:
	_needle(_middle(0), _angle(_fltRevs / (fltTopRevs if not _bolSkates else 100.0)))
	_needle(_middle(1), _angle(_fltMph / _top_mph()))


func _needle(vc2Middle: Vector2, fltAngle: float) -> void:
	var fltR: float = _radius()
	var vc2Out: Vector2 = Vector2.from_angle(fltAngle)
	var vc2Side: Vector2 = vc2Out.orthogonal() * fltR * 0.045
	var vc2Tail: Vector2 = vc2Middle - vc2Out * fltR * 0.16
	_ctlNeedles.draw_colored_polygon(PackedVector2Array([vc2Tail + vc2Side, vc2Middle + vc2Out * fltR * 0.84, vc2Tail - vc2Side]), COL_NEEDLE)
	_ctlNeedles.draw_circle(vc2Middle, fltR * 0.075, COL_NEEDLE.darkened(0.45), true, -1.0, true)


## Where on the dial this share of its scale is (radians, 0 to the right, clockwise).
func _angle(fltShare: float) -> float:
	return FLT_SWEEP_FROM + FLT_SWEEP * clampf(fltShare, 0.0, 1.0)


## Text with its middle here.
func _text(ctlOn: Control, vc2At: Vector2, strText: String, fltTall: float, colText: Color) -> void:
	var intTall: int = maxi(roundi(fltTall), 1)
	var fltWide: float = _fntDial.get_string_size(strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intTall).x
	ctlOn.draw_string(_fntDial, vc2At + Vector2(-fltWide * 0.5, fltTall * 0.36), strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intTall, colText)
