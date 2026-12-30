class_name BikeSetupCard
extends PanelContainer
## What the gear beside the bike on the title card opens: the bike turning round in its colours, the colours of its parts, its
## tuning with what that makes of a lap, and its riding help. All of it is for the class chosen now (GameSettings.intBike) and
## kept for each apart (BikeSetup, GameSettings.dicHelp).
##
## Drop it in: TitleMenu makes one beside its card. open() shows it, refresh() after another bike was chosen.

signal closed
## Only the colours, which is quick to show; and the tuning, which makes other lap times too.
signal painted
signal tuned
signal help_changed

const FLT_WIDE: float = 820.0
const FLT_PICTURE: float = 196.0
const FLT_LABEL: float = 118.0
const FLT_SWATCH: float = 34.0
## After a dial was moved it waits so long for the next move before the lap is worked out again (s).
const FLT_WAIT: float = 0.35
## The helmet's place in BikeSetup.ARR_PARTS.
const INT_HELMET: int = 2
## How fast the bike turns round (radians/s).
const FLT_TURNS: float = 0.5

## Gives the line under the tuning: what a lap takes. Left out, there is none.
var cbLap: Callable = Callable()

var _lblName: Label
var _btnShut: Button
var _nodStage: Node3D
var _nodModel: MotorbikeModel = null
var _intShown: int = -1
var _arrDialNames: Array[Label] = []     # filled in for the class by refresh()
var _arrDialAbout: Array[Label] = []
var _arrRows: Array[Array] = []          # for each part, its buttons in the order of BikeSetup.ARR_COLOURS
var _arrOwn: Array[ColorPickerButton] = []
var _btnWinner: Button                   # the helmet that is won in the campaign, there once it is
var _btnPlain: Button
var _btnLevel: Button
var _arrDials: Array[HSlider] = []
var _lblLap: Label
var _sldHelp: HSlider
var _tmrTuned: Timer
var _bolFilling: bool = false


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, FLT_WIDE)
	boxCard.add_theme_constant_override("separation", 7)
	_lblName = Ui.text("", 28)
	_lblName.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btnShut = Ui.button("Done", func() -> void: closed.emit())
	_btnShut.size_flags_horizontal = Control.SIZE_FILL
	boxCard.add_child(Ui.side_by_side([_lblName, _btnShut]))
	boxCard.add_child(_make_picture())
	_btnPlain = _small_button("As it comes", _plain)
	_btnWinner = Ui.pick_button("Winner's helmet", null, _wear_winner, 32.0)
	_btnWinner.custom_minimum_size.x = 160.0
	_btnWinner.size_flags_horizontal = Control.SIZE_FILL
	_btnWinner.add_theme_font_size_override("font_size", 16)
	_btnWinner.tooltip_text = "Pearl white with a winner's stripe, for winning a race in the campaign"
	boxCard.add_child(_heading("Colours", _btnPlain, _btnWinner))
	for intPart: int in BikeSetup.ARR_PARTS.size():
		boxCard.add_child(_colour_row(intPart))
	_btnLevel = _small_button("Standard", _level)
	boxCard.add_child(_heading("Tuning", _btnLevel))
	for intDial: int in BikeSetup.ARR_DIALS.size():
		boxCard.add_child(_dial_row(intDial))
	_lblLap = Ui.words("", 17, Ui.COL_NEWS)
	boxCard.add_child(_lblLap)
	var boxHelp: HBoxContainer = Ui.slider(0.05, GameSettings.fltHelp, GameSettings.help_name, func(fltValue: float) -> void:
		if _bolFilling:
			return
		GameSettings.fltHelp = fltValue
		GameSettings.save_settings()
		help_changed.emit())
	_sldHelp = boxHelp.get_child(0) as HSlider
	boxCard.add_child(_row("Riding help", boxHelp))
	boxCard.add_child(Ui.words("0 leaves it all to you, 1 rides by itself. Each vehicle keeps its own colours, tuning and help.", 15, Ui.COL_FAINT))
	_tmrTuned = Timer.new()
	_tmrTuned.one_shot = true
	_tmrTuned.wait_time = FLT_WAIT
	_tmrTuned.timeout.connect(_tell_tuned)
	add_child(_tmrTuned)
	refresh()


func open() -> void:
	visible = true
	refresh()
	_btnShut.grab_focus()


## Before anything goes by the tuning: a dial may just have been moved.
func settle() -> void:
	if not _tmrTuned.is_stopped():
		_tmrTuned.stop()
		_tell_tuned()


## Shows how the class chosen now is set up.
func refresh() -> void:
	if _tmrTuned == null:
		return
	_bolFilling = true
	_lblName.text = MotorbikeController.ARR_CLASS_NAMES[GameSettings.intBike]
	_sldHelp.value = GameSettings.fltHelp
	for intDial: int in _arrDials.size():
		var dicDial: Dictionary = BikeSetup.about(GameSettings.intBike, intDial)
		_arrDialNames[intDial].text = str(dicDial.name)
		_arrDialAbout[intDial].text = str(dicDial.about)
		(_arrDials[intDial].get_parent().get_child(1) as Label).text = BikeSetup.dial_text(GameSettings.intBike, intDial, BikeSetup.dial(GameSettings.intBike, intDial))
		_arrDials[intDial].value = (BikeSetup.dial(GameSettings.intBike, intDial) + 1.0) * 0.5
	show_lap()
	if is_visible_in_tree():
		_show_bike()
		var arrNow: Array[Color] = _nodModel.colours()
		for intPart: int in _arrRows.size():
			_arrOwn[intPart].color = arrNow[intPart]
			for intColour: int in _arrRows[intPart].size():
				(_arrRows[intPart][intColour] as Button).set_pressed_no_signal(_same(arrNow[intPart], BikeSetup.ARR_COLOURS[intColour]))
	_btnWinner.visible = Campaign.has_white_helmet()
	_btnWinner.set_pressed_no_signal(BikeSetup.helmet(GameSettings.intBike) == HelmetFinish.Kind.WHITE)
	_btnPlain.disabled = not BikeSetup.dicPaint.has(GameSettings.intBike)
	_btnLevel.disabled = not BikeSetup.dicDials.has(GameSettings.intBike)
	_bolFilling = false


## To the eye, and as saved.
static func _same(colOne: Color, colOther: Color) -> bool:
	return colOne.to_html(false) == colOther.to_html(false)


## The line under the tuning again, for when another route is picked.
func show_lap() -> void:
	if _lblLap == null:
		return
	_lblLap.text = str(cbLap.call()) if cbLap.is_valid() else ""
	_lblLap.visible = not _lblLap.text.is_empty()


# ---------------------------------------------------------------- the picture

## A little world of its own, with nothing in it but the bike.
func _make_picture() -> Control:
	var nodView: SubViewport = SubViewport.new()
	nodView.own_world_3d = true
	nodView.msaa_3d = Viewport.MSAA_4X
	nodView.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_nodStage = Node3D.new()
	_nodStage.rotation.y = -2.2
	nodView.add_child(_nodStage)
	var camView: Camera3D = Camera3D.new()
	camView.fov = 24.0
	camView.position = Vector3(0.0, 1.32, 4.9)
	camView.rotation.x = -0.135
	var envView: Environment = Environment.new()
	envView.background_mode = Environment.BG_COLOR
	envView.background_color = Color(0.3, 0.39, 0.36)
	envView.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	envView.ambient_light_color = Color(0.85, 0.92, 1.0)
	envView.ambient_light_energy = 0.55
	camView.environment = envView
	nodView.add_child(camView)
	var nodLight: DirectionalLight3D = DirectionalLight3D.new()
	nodLight.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	nodLight.light_energy = 1.3
	nodView.add_child(nodLight)
	var ctlView: SubViewportContainer = SubViewportContainer.new()
	ctlView.stretch = true
	ctlView.custom_minimum_size = Vector2(0.0, FLT_PICTURE)
	ctlView.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctlView.add_child(nodView)
	return Ui.block(ctlView, 0.0)


func _show_bike() -> void:
	if _nodModel == null or _intShown != GameSettings.intBike:
		if _nodModel != null:
			_nodModel.queue_free()
		_intShown = GameSettings.intBike
		_nodModel = GhostBike.new_model(_intShown as MotorbikeController.Class)
		OwnRider.dress(_nodModel)
		_nodModel.arrPaint = BikeSetup.paint(_intShown)
		_nodModel.show_class(_intShown)
		_nodStage.add_child(_nodModel)
		var fltFits: float = 0.82 if _nodModel is SkaterModel or _nodModel is TrolleyModel else 1.0 # Taller than the picture,
		if _nodModel is GrandPrixModel or _nodModel is StockCarModel: # or longer.
			fltFits = 0.5
		_nodStage.scale = Vector3.ONE * fltFits
	else:
		_nodModel.arrPaint = BikeSetup.paint(_intShown)
		_nodModel.show_class(_intShown)
	HelmetFinish.wear(_nodModel, BikeSetup.helmet(_intShown))


func _process(fltDelta: float) -> void:
	if _nodModel == null or not is_visible_in_tree():
		return
	_nodStage.rotate_y(FLT_TURNS * fltDelta)
	_nodModel.pose({"lean": 0.0, "slope": 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "steer": 0.0, "tuck": 0.35, "speed": 0.0, "air": false, "standing": false}, fltDelta)


# ---------------------------------------------------------------- the rows

func _row(strLabel: String, ctlControl: Control) -> HBoxContainer:
	var boxRow: HBoxContainer = Ui.row(strLabel, ctlControl)
	(boxRow.get_child(0) as Label).custom_minimum_size.x = FLT_LABEL
	return boxRow


func _heading(strText: String, btnBack: Button, btnMore: Button = null) -> Control:
	var lblHeading: Label = Ui.text(strText)
	lblHeading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lblHeading.add_theme_color_override("font_color", Ui.COL_EDGE)
	var arrInRow: Array[Control] = [lblHeading, btnBack]
	if btnMore != null:
		arrInRow.insert(1, btnMore)
	return Ui.side_by_side(arrInRow)


func _small_button(strText: String, cbPressed: Callable) -> Button:
	var btnNew: Button = Ui.button(strText, cbPressed, 32.0)
	btnNew.size_flags_horizontal = Control.SIZE_FILL
	btnNew.add_theme_font_size_override("font_size", 16)
	for strState: String in ["normal", "hover", "pressed", "disabled"]:
		btnNew.add_theme_stylebox_override(strState, _flat(Color(0.13, 0.23, 0.19) if strState != "hover" else Color(0.2, 0.3, 0.26), Color.TRANSPARENT, 12.0))
	return btnNew


static func _flat(colBack: Color, colEdge: Color, fltBeside: float = 0.0, intEdge: int = 3) -> StyleBoxFlat:
	var sbxNew: StyleBoxFlat = StyleBoxFlat.new()
	sbxNew.bg_color = colBack
	sbxNew.border_color = colEdge
	sbxNew.set_border_width_all(intEdge if colEdge.a > 0.0 else 0)
	sbxNew.set_corner_radius_all(8)
	sbxNew.content_margin_left = fltBeside
	sbxNew.content_margin_right = fltBeside
	return sbxNew


func _colour_row(intPart: int) -> Control:
	var boxColours: HBoxContainer = HBoxContainer.new()
	boxColours.add_theme_constant_override("separation", 9)
	var arrButtons: Array[Button] = []
	for colOne: Color in BikeSetup.ARR_COLOURS:
		var btnColour: Button = Button.new()
		btnColour.toggle_mode = true
		btnColour.custom_minimum_size = Vector2(FLT_SWATCH + 10.0, FLT_SWATCH)
		btnColour.add_theme_stylebox_override("normal", _flat(colOne, Color(1.0, 1.0, 1.0, 0.14), 0.0, 1))
		btnColour.add_theme_stylebox_override("hover", _flat(colOne.lightened(0.15), Color.TRANSPARENT))
		for strState: String in ["pressed", "hover_pressed"]:
			btnColour.add_theme_stylebox_override(strState, _flat(colOne, Color.WHITE))
		btnColour.pressed.connect(_paint.bind(intPart, colOne))
		boxColours.add_child(btnColour)
		arrButtons.append(btnColour)
	_arrRows.append(arrButtons)
	var btnOwn: ColorPickerButton = ColorPickerButton.new()
	btnOwn.edit_alpha = false
	btnOwn.custom_minimum_size = Vector2(0.0, FLT_SWATCH)
	btnOwn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btnOwn.tooltip_text = "Any other colour"
	btnOwn.color_changed.connect(func(colNew: Color) -> void: _paint(intPart, colNew))
	_arrOwn.append(btnOwn)
	boxColours.add_child(btnOwn)
	return _row(BikeSetup.ARR_PARTS[intPart], boxColours)


func _dial_row(intDial: int) -> Control:
	var boxDial: HBoxContainer = Ui.slider(0.5 / float(BikeSetup.INT_STEPS), 0.5, func(fltValue: float) -> String: return BikeSetup.dial_text(GameSettings.intBike, intDial, fltValue * 2.0 - 1.0), _turn.bind(intDial))
	(boxDial.get_child(1) as Label).custom_minimum_size.x = 104.0
	(boxDial.get_child(0) as HSlider).custom_minimum_size.y = 26.0
	_arrDials.append(boxDial.get_child(0) as HSlider)
	var boxBoth: VBoxContainer = VBoxContainer.new()
	boxBoth.add_theme_constant_override("separation", -3)
	var boxRow: HBoxContainer = _row("", boxDial)
	_arrDialNames.append(boxRow.get_child(0) as Label)
	boxBoth.add_child(boxRow)
	var lblAbout: Label = Ui.text("", 15)
	_arrDialAbout.append(lblAbout)
	lblAbout.add_theme_color_override("font_color", Ui.COL_FAINT)
	var ctlIndent: Control = Control.new()
	ctlIndent.custom_minimum_size.x = FLT_LABEL
	boxBoth.add_child(Ui.side_by_side([ctlIndent, lblAbout]))
	return boxBoth


# ---------------------------------------------------------------- choosing

func _paint(intPart: int, colNew: Color) -> void:
	var arrNow: Array[Color] = _nodModel.colours()
	arrNow[intPart] = colNew
	BikeSetup.dicPaint[GameSettings.intBike] = arrNow
	if intPart == INT_HELMET:
		BikeSetup.dicHelmets.erase(GameSettings.intBike)
	_tell_painted()


## The helmet that was won. Pressed again it is a plain white one.
func _wear_winner() -> void:
	var bolOn: bool = _btnWinner.button_pressed
	_paint(INT_HELMET, HelmetFinish.COL_WHITE)
	if bolOn:
		BikeSetup.dicHelmets[GameSettings.intBike] = HelmetFinish.Kind.WHITE
		_tell_painted()


## The colours this class comes with.
func _plain() -> void:
	BikeSetup.dicPaint.erase(GameSettings.intBike)
	BikeSetup.dicHelmets.erase(GameSettings.intBike)
	_tell_painted()
	_btnShut.grab_focus() # (The button can't be pressed now.)


func _tell_painted() -> void:
	GameSettings.save_settings()
	refresh()
	painted.emit()


func _turn(fltValue: float, intDial: int) -> void:
	if _bolFilling:
		return
	BikeSetup.set_dial(GameSettings.intBike, intDial, roundf((fltValue * 2.0 - 1.0) * BikeSetup.INT_STEPS) / BikeSetup.INT_STEPS)
	_btnLevel.disabled = not BikeSetup.dicDials.has(GameSettings.intBike)
	_tmrTuned.start()


func _level() -> void:
	BikeSetup.dicDials.erase(GameSettings.intBike)
	refresh()
	_btnShut.grab_focus()
	_tmrTuned.start()


func _tell_tuned() -> void:
	GameSettings.save_settings()
	tuned.emit()
	show_lap()
