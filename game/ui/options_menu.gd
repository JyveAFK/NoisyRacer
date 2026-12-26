class_name OptionsMenu
extends PanelContainer
## The options card: volume, chase camera, how much is drawn and how sharp, the touch controls, read-out, map, ghost and
## fullscreen. Every
## change is used and saved at once, except the tree distance, which needs the island loaded again.
##
## Drop it in: the title and pause menus each make one, and listen for `closed` and `changed`.

signal closed
signal changed

var _btnBack: Button


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, 620.0)
	boxCard.add_theme_constant_override("separation", 8) # It only just fits the screen.
	boxCard.add_child(Ui.title("Options", 34))
	for strBus: String in GameSettings.dicVolume:
		var sldVolume: HSlider = HSlider.new()
		sldVolume.max_value = 1.0
		sldVolume.step = 0.05
		sldVolume.value = float(GameSettings.dicVolume[strBus])
		sldVolume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sldVolume.value_changed.connect(func(fltValue: float) -> void:
			GameSettings.dicVolume[strBus] = fltValue
			_change())
		boxCard.add_child(Ui.row("Volume" if strBus == "Master" else strBus, sldVolume))
	_add_choice(boxCard, "Chase camera", GameSettings.ARR_CAMERA_NAMES, GameSettings.intCamera, func(intPick: int) -> void: GameSettings.intCamera = intPick)
	_add_choice(boxCard, "Detail", GameSettings.ARR_DETAIL_NAMES, GameSettings.intDetail, func(intPick: int) -> void: GameSettings.intDetail = intPick)
	_add_choice(boxCard, "Shadows", GameSettings.ARR_SHADOW_NAMES, GameSettings.intShadows, func(intPick: int) -> void: GameSettings.intShadows = intPick)
	_add_choice(boxCard, "Far tree shadows", GameSettings.ARR_FAR_NAMES, GameSettings.intFar, func(intPick: int) -> void: GameSettings.intFar = intPick)
	_add_choice(boxCard, "Tree distance", GameSettings.ARR_TREE_NAMES, GameSettings.intTrees, func(intPick: int) -> void: GameSettings.intTrees = intPick)
	_add_choice(boxCard, "Smooth edges", GameSettings.ARR_SMOOTH_NAMES, GameSettings.intSmooth, func(intPick: int) -> void: GameSettings.intSmooth = intPick)
	_add_choice(boxCard, "Sharpness", GameSettings.ARR_SHARP_NAMES, GameSettings.intSharp, func(intPick: int) -> void: GameSettings.intSharp = intPick)
	_add_choice(boxCard, "Frame limit", GameSettings.ARR_LIMIT_NAMES, GameSettings.intLimit, func(intPick: int) -> void: GameSettings.intLimit = intPick)
	_add_choice(boxCard, "Touch controls", GameSettings.ARR_TOUCH_NAMES, GameSettings.intTouch, func(intPick: int) -> void: GameSettings.intTouch = intPick)
	var chkReadout: CheckButton = Ui.tick("Debug read-out (F3)", GameSettings.bolReadout, func(bolOn: bool) -> void:
		GameSettings.bolReadout = bolOn
		_change())
	var chkFull: CheckButton = Ui.tick("Fullscreen", GameSettings.bolFullscreen, func(bolOn: bool) -> void:
		GameSettings.bolFullscreen = bolOn
		_change())
	chkReadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxCard.add_child(Ui.side_by_side([chkReadout, chkFull]))
	var chkMap: CheckButton = Ui.tick("Show the route map", GameSettings.bolMap, func(bolOn: bool) -> void:
		GameSettings.bolMap = bolOn
		_change())
	var chkGhost: CheckButton = Ui.tick("Ghost of your best lap", GameSettings.bolGhost, func(bolOn: bool) -> void:
		GameSettings.bolGhost = bolOn
		_change())
	chkMap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxCard.add_child(Ui.side_by_side([chkMap, chkGhost]))
	boxCard.add_child(Ui.text("There is no sound or music yet. Tree distance changes the next\ntime the island is loaded, everything else at once.", 16))
	_btnBack = Ui.button("Back", func() -> void: closed.emit(), 50.0)
	boxCard.add_child(_btnBack)


## Shows the card, ready for the keys or a gamepad.
func open() -> void:
	visible = true
	_btnBack.grab_focus.call_deferred()


func _add_choice(boxCard: VBoxContainer, strLabel: String, arrNames: Array[String], intNow: int, cbPicked: Callable) -> void:
	boxCard.add_child(Ui.row(strLabel, Ui.choice(arrNames, intNow, func(intPick: int) -> void:
		cbPicked.call(intPick)
		_change())))


func _change() -> void:
	GameSettings.apply()
	GameSettings.save_settings()
	changed.emit()
