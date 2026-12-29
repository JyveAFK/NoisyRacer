class_name LoadingScreen
extends CanvasLayer
## Covers the start: says what is being made and how far along it is, then fades away once the
## ground near the camera and ahead of it is there in full detail. cover() does the same again after a
## jump to somewhere else on the island. When the island, its roads or the pictures of its trees were saved
## by an earlier start, a line at the bottom says so. On the web and phones it also waits for ShaderWarmup, and until
## frames come steadily.
##
## Drop it in: a CanvasLayer in the main scene, with nodTerrain set. It makes its own labels.

signal finished

## Where NoiseTerrain keeps the pictures it takes of its trees (TreeBakeCache.folder).
const STR_BAKES: String = "user://noise_terrain_cache"

@export var nodTerrain: NoiseTerrain
@export var fltReadyRadius: float = 500.0           # full detail this far all round (m)
@export var fltReadyAhead: float = 3000.0           # and this far in front of the camera (m)
@export var fltMovingRadius: float = 300.0          # the same two for a place that moves on meanwhile (cover(true)), as the
@export var fltMovingAhead: float = 1000.0          # ground further on is never finished then (m)
@export var fltLongest: float = 120.0               # give up waiting for the ground after this long (s)
@export var fltMovingLongest: float = 30.0          # and for such a place (s)
@export var fltFade: float = 0.6
@export var fltSettle: float = 1.5                  # web and phones: this long without a slow frame (s),
@export var fltSettleMost: float = 8.0              # but no longer than this (s)
@export var fltNote: float = 4.0                    # the line about saved files stays at least this long (s)

## Set by Main where there is something to wait for (ShaderWarmup.is_needed()), else null.
var nodWarmup: ShaderWarmup = null

var _fltMap: float = 0.0
var _bolMoves: bool = false
var _intDone: int = 0
var _intTotal: int = 0
var _intStart: int = 0
var _intGround: int = 0 # When it began to wait for the ground.
var _bolHiding: bool = false
var _intSettle: int = 0 # Frames until the terrain has noticed the camera's new place.
var _twnFade: Tween = null
var _intTargetFps: int = 0
var _ctlRoot: ColorRect
var _lblStage: Label
var _barDone: ProgressBar
var _lblNote: Label
var _intNoted: int = 0 # When the line came up.
var _bolMaking: bool = false # The island is being worked out, not loaded.
var _intFrame: int = 0 # When the last frame came (us).
var _fltFrame: float = 0.0 # How long it took, and the usual one (s).
var _fltUsual: float = 0.0
var _fltSteady: float = 0.0 # Since the last slow frame, and since all was ready (s).
var _fltReady: float = 0.0
var _strBakes: PackedStringArray = PackedStringArray() # The saved tree pictures there before this start.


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
	_lblNote = Label.new()
	_lblNote.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lblNote.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lblNote.offset_bottom = -20.0
	_lblNote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lblNote.add_theme_font_size_override("font_size", 22)
	_lblNote.add_theme_color_override("font_color", Ui.COL_EDGE)
	_lblNote.add_theme_color_override("font_outline_color", Color.BLACK)
	_lblNote.add_theme_constant_override("outline_size", 5)
	add_child(_lblNote)
	_strBakes = _bakes()
	nodTerrain.stage_started.connect(_on_stage)
	nodTerrain.progress.connect(_on_progress)
	(nodTerrain.settings as IslandSettings).map_progress.connect(_on_map_progress)


## Hides the world again until the ground round the current camera is ready; then `finished` is sent. bolMoves: the camera is moved
## on meanwhile, so less ground will do.
func cover(bolMoves: bool = false) -> void:
	_bolMoves = bolMoves
	if _twnFade != null:
		_twnFade.kill()
	if _bolHiding:
		_intTargetFps = nodTerrain.target_fps
		nodTerrain.target_fps = 0
	_bolHiding = false
	_intSettle = 3
	_intStart = Time.get_ticks_msec()
	_intGround = _intStart
	_fltSteady = 0.0
	_fltReady = 0.0
	_ctlRoot.modulate.a = 1.0
	_ctlRoot.visible = true
	_lblNote.text = ""
	_show_stage("Building the ground…", 0.0)
	visible = true


func is_covering() -> bool:
	return not _bolHiding


func _on_progress(intDone: int, intTotal: int) -> void:
	_intDone = intDone
	_intTotal = intTotal


func _on_map_progress(fltDone: float) -> void:
	_fltMap = fltDone
	_bolMaking = _bolMaking or fltDone < 1.0


static func _bakes() -> PackedStringArray:
	return DirAccess.get_files_at(STR_BAKES) if DirAccess.dir_exists_absolute(STR_BAKES) else PackedStringArray()


## Stage 2: the island and roads are there. Stage 3: the trees too.
func _on_stage(intStep: int, _intSteps: int, _strTitle: String) -> void:
	if intStep < 2:
		return
	if intStep == 3:
		_intGround = Time.get_ticks_msec() # Not before: a slow phone may need minutes just for the island.
	var resIsland: IslandSettings = nodTerrain.settings as IslandSettings
	var arrFound: Array[String] = []
	if resIsland.bolMapWasSaved:
		arrFound.append("island %d" % resIsland.seed)
	if resIsland.objRoads != null and resIsland.objRoads.bolWasSaved:
		arrFound.append("its roads")
	if intStep == 3 and not _strBakes.is_empty() and _bakes() == _strBakes: # Nothing new had to be made.
		arrFound.append("tree pictures")
	note_saved(arrFound)


func note_saved(arrFound: Array[String]) -> void:
	if arrFound.is_empty():
		return
	var strLast: String = arrFound[-1]
	var strAll: String = strLast if arrFound.size() == 1 else "%s and %s" % [", ".join(arrFound.slice(0, -1)), strLast]
	_lblNote.text = "Saved files found and loaded: %s" % strAll
	_intNoted = Time.get_ticks_msec()


func _process(_fltDelta: float) -> void:
	if _bolHiding:
		return
	var intNow: int = Time.get_ticks_usec() # (The real clock: Godot cuts delta short after a long frame.)
	_fltFrame = float(intNow - _intFrame) / 1000000.0
	_intFrame = intNow
	if _intSettle > 0:
		_intSettle -= 1
		return
	match nodTerrain.start_stage:
		0, 1:
			_show_stage("Shaping the island… (saved for next time)" if _bolMaking else "Loading %s…" % (nodTerrain.settings as IslandSettings).land_name(), _fltMap)
		2:
			_show_stage("Growing the trees…", 1.0)
		_:
			var fltShare: float = float(_intDone) / float(maxi(_intTotal, 1))
			var bolWarming: bool = nodWarmup != null and nodWarmup.is_running()
			if bolWarming:
				_show_stage("Preparing materials…   %d%%" % floori(nodWarmup.progress() * 100.0), nodWarmup.progress())
			else:
				_show_stage("Building the ground…   %d%%" % floori(fltShare * 100.0), fltShare)
			if not bolWarming and nodTerrain.is_ready_around(fltMovingRadius if _bolMoves else fltReadyRadius, fltMovingAhead if _bolMoves else fltReadyAhead) and _has_settled():
				_hide()
	if nodTerrain.start_stage >= 3 and float(Time.get_ticks_msec() - _intGround) / 1000.0 > (fltMovingLongest if _bolMoves else fltLongest):
		_hide()


## All is ready: whether frames have come steadily for a while, or it has waited long enough for that. Against the usual
## frame, so that a slow machine is not kept waiting.
func _has_settled() -> bool:
	if nodWarmup == null:
		return true
	if _fltReady == 0.0:
		_fltUsual = _fltFrame
	_fltReady += _fltFrame
	_fltSteady = 0.0 if _fltFrame > _fltUsual * 2.0 + 0.02 else _fltSteady + _fltFrame
	_fltUsual = lerpf(_fltUsual, _fltFrame, 0.1)
	return _fltSteady >= fltSettle or _fltReady >= fltSettleMost


func _show_stage(strText: String, fltShare: float) -> void:
	_lblStage.text = strText
	_barDone.value = fltShare


func _hide() -> void:
	if _bolHiding:
		return
	_bolHiding = true
	if nodWarmup != null:
		nodWarmup.stop() # (Had it given up waiting.)
	nodTerrain.target_fps = _intTargetFps
	LoadTimings.note("Ready: %.2f s in all" % (float(Time.get_ticks_msec() - _intStart) / 1000.0))
	finished.emit()
	_twnFade = create_tween()
	_twnFade.tween_property(_ctlRoot, "modulate:a", 0.0, fltFade)
	_twnFade.tween_callback(_ctlRoot.hide) # (It would be in the way of the menu.)
	var fltLeft: float = fltNote - float(Time.get_ticks_msec() - _intNoted) / 1000.0 - fltFade
	if not _lblNote.text.is_empty() and fltLeft > 0.0:
		_twnFade.tween_interval(fltLeft)
	_twnFade.tween_callback(hide)
