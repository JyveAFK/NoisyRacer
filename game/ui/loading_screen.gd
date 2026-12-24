class_name LoadingScreen
extends CanvasLayer
## Covers the start: says what is being made and how far along it is, then fades away once the
## ground near the camera and ahead of it is there in full detail. cover() does the same again after a
## jump to somewhere else on the island.
##
## Drop it in: a CanvasLayer in the main scene, with nodTerrain set. It makes its own labels.

signal finished

@export var nodTerrain: NoiseTerrain
@export var fltReadyRadius: float = 500.0           # full detail this far all round (m)
@export var fltReadyAhead: float = 3000.0           # and this far in front of the camera (m)
@export var fltLongest: float = 120.0               # give up waiting after this long (s)
@export var fltFade: float = 0.6

var _fltMap: float = 0.0
var _intDone: int = 0
var _intTotal: int = 0
var _intStart: int = 0
var _bolHiding: bool = false
var _intSettle: int = 0 # Frames until the terrain has noticed the camera's new place.
var _twnFade: Tween = null
var _intTargetFps: int = 0
var _ctlRoot: ColorRect
var _lblStage: Label
var _barDone: ProgressBar


func _ready() -> void:
	_intStart = Time.get_ticks_msec()
	layer = 100
	_intTargetFps = nodTerrain.target_fps # Nothing to keep smooth behind this screen: full speed.
	nodTerrain.target_fps = 0
	_ctlRoot = ColorRect.new()
	_ctlRoot.color = Color(0.05, 0.08, 0.11)
	_ctlRoot.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ctlRoot)
	var boxLines: VBoxContainer = VBoxContainer.new()
	boxLines.set_anchors_preset(Control.PRESET_FULL_RECT)
	boxLines.alignment = BoxContainer.ALIGNMENT_CENTER
	boxLines.add_theme_constant_override("separation", 18)
	_ctlRoot.add_child(boxLines)
	var lblTitle: Label = Label.new()
	lblTitle.text = str(ProjectSettings.get_setting("application/config/name"))
	lblTitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lblTitle.add_theme_font_size_override("font_size", 64)
	boxLines.add_child(lblTitle)
	_lblStage = Label.new()
	_lblStage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lblStage.add_theme_font_size_override("font_size", 22)
	boxLines.add_child(_lblStage)
	_barDone = ProgressBar.new()
	_barDone.custom_minimum_size = Vector2(480.0, 10.0)
	_barDone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_barDone.show_percentage = false
	_barDone.max_value = 1.0
	_barDone.step = 0.001
	boxLines.add_child(_barDone)
	nodTerrain.progress.connect(_on_progress)
	(nodTerrain.settings as IslandSettings).map_progress.connect(_on_map_progress)


## Hides the world again until the ground round the current camera is ready; then `finished` is sent.
func cover() -> void:
	if _twnFade != null:
		_twnFade.kill()
	if _bolHiding:
		_intTargetFps = nodTerrain.target_fps
		nodTerrain.target_fps = 0
	_bolHiding = false
	_intSettle = 3
	_intStart = Time.get_ticks_msec()
	_ctlRoot.modulate.a = 1.0
	_show_stage("Building the ground…", 0.0)
	visible = true


func is_covering() -> bool:
	return not _bolHiding


func _on_progress(intDone: int, intTotal: int) -> void:
	_intDone = intDone
	_intTotal = intTotal


func _on_map_progress(fltDone: float) -> void:
	_fltMap = fltDone


func _process(_fltDelta: float) -> void:
	if _bolHiding:
		return
	if _intSettle > 0:
		_intSettle -= 1
		return
	match nodTerrain.start_stage:
		0, 1:
			_show_stage("Shaping the island… (saved for next time)", _fltMap)
		2:
			_show_stage("Growing the trees…", 1.0)
		_:
			var fltShare: float = float(_intDone) / float(maxi(_intTotal, 1))
			_show_stage("Building the ground…   %d%%" % floori(fltShare * 100.0), fltShare)
			if nodTerrain.is_ready_around(fltReadyRadius, fltReadyAhead):
				_hide()
	if float(Time.get_ticks_msec() - _intStart) / 1000.0 > fltLongest:
		_hide()


func _show_stage(strText: String, fltShare: float) -> void:
	_lblStage.text = strText
	_barDone.value = fltShare


func _hide() -> void:
	if _bolHiding:
		return
	_bolHiding = true
	nodTerrain.target_fps = _intTargetFps
	print("[LoadingScreen] ready in %.1f s" % (float(Time.get_ticks_msec() - _intStart) / 1000.0))
	finished.emit()
	_twnFade = create_tween()
	_twnFade.tween_property(_ctlRoot, "modulate:a", 0.0, fltFade)
	_twnFade.tween_callback(hide)
