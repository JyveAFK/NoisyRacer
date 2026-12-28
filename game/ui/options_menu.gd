class_name OptionsMenu
extends PanelContainer
## The options card, in two columns: riding, what is on the screen and volume on the left, how much is drawn
## and how sharp on the right. Every change is used and saved at once, except the tree distance, which needs the
## island loaded again.
##
## Drop it in: the title and pause menus each make one, and listen for `closed` and `changed`.

signal closed
signal changed

var _btnBack: Button


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, 1180.0)
	boxCard.add_child(Ui.title("Options", 34))
	var boxLeft: VBoxContainer = _column()
	var boxRight: VBoxContainer = _column()
	var boxBoth: HBoxContainer = Ui.side_by_side([boxLeft, boxRight])
	boxBoth.add_theme_constant_override("separation", 44)
	boxCard.add_child(boxBoth)

	boxLeft.add_child(Ui.row("Riding help", Ui.slider(0.05, GameSettings.fltHelp, GameSettings.help_name, func(fltValue: float) -> void:
		GameSettings.fltHelp = fltValue
		_change())))
	boxLeft.add_child(Ui.text("Up to Easy it leans and brakes more and more. Past that it also\nadds throttle, and at Auto it rides by itself. A lap's score is\nless by the help used: 0.30 takes off 30%.", 16))
	_add_choice(boxLeft, "Dials", GameSettings.ARR_DIAL_NAMES, GameSettings.intDials, func(intPick: int) -> void: GameSettings.intDials = intPick)
	_add_choice(boxLeft, "Route map (M)", GameSettings.ARR_MAP_NAMES, GameSettings.intMap, func(intPick: int) -> void: GameSettings.intMap = intPick)
	_add_choice(boxLeft, "Zoomed map", GameSettings.zoom_names(), GameSettings.intZoom, func(intPick: int) -> void: GameSettings.intZoom = intPick)
	_add_choice(boxLeft, "Chase camera", GameSettings.ARR_CAMERA_NAMES, GameSettings.intCamera, func(intPick: int) -> void: GameSettings.intCamera = intPick)
	_add_choice(boxLeft, "Touch controls", GameSettings.ARR_TOUCH_NAMES, GameSettings.intTouch, func(intPick: int) -> void: GameSettings.intTouch = intPick)
	for strBus: String in GameSettings.dicVolume:
		boxLeft.add_child(Ui.row("Volume" if strBus == "Master" else strBus, Ui.slider(0.05, float(GameSettings.dicVolume[strBus]), _percent, func(fltValue: float) -> void:
			GameSettings.dicVolume[strBus] = fltValue
			_change())))

	_add_choice(boxRight, "Detail", GameSettings.ARR_DETAIL_NAMES, GameSettings.intDetail, func(intPick: int) -> void: GameSettings.intDetail = intPick)
	if not GameSettings.can_shadow():
		var optNone: OptionButton = Ui.choice(["Not on the web or phones"], 0, func(_intPick: int) -> void: pass)
		optNone.disabled = true
		boxRight.add_child(Ui.row("Shadows", optNone))
	else:
		_add_choice(boxRight, "Shadows", GameSettings.ARR_SHADOW_NAMES, GameSettings.intShadows, func(intPick: int) -> void: GameSettings.intShadows = intPick)
	_add_choice(boxRight, "Far tree shadows", GameSettings.ARR_FAR_NAMES, GameSettings.intFar, func(intPick: int) -> void: GameSettings.intFar = intPick)
	_add_choice(boxRight, "Rain and snow", GameSettings.ARR_FALLING_NAMES, GameSettings.intFalling, func(intPick: int) -> void: GameSettings.intFalling = intPick)
	_add_choice(boxRight, "Tree distance", GameSettings.ARR_TREE_NAMES, GameSettings.intTrees, func(intPick: int) -> void: GameSettings.intTrees = intPick)
	_add_choice(boxRight, "Smooth edges", GameSettings.ARR_SMOOTH_NAMES, GameSettings.intSmooth, func(intPick: int) -> void: GameSettings.intSmooth = intPick)
	_add_choice(boxRight, "Sharpness", GameSettings.ARR_SHARP_NAMES, GameSettings.intSharp, func(intPick: int) -> void: GameSettings.intSharp = intPick)
	_add_choice(boxRight, "Frame limit", GameSettings.ARR_LIMIT_NAMES, GameSettings.intLimit, func(intPick: int) -> void: GameSettings.intLimit = intPick)
	boxLeft.add_child(Ui.tick("Tyres need warming up", GameSettings.bolWarmth, func(bolOn: bool) -> void:
		GameSettings.bolWarmth = bolOn
		_change()))
	boxRight.add_child(Ui.tick("Ghost of your best lap", GameSettings.bolGhost, func(bolOn: bool) -> void:
		GameSettings.bolGhost = bolOn
		_change()))
	boxRight.add_child(Ui.tick("Debug read-out (F3)", GameSettings.bolReadout, func(bolOn: bool) -> void:
		GameSettings.bolReadout = bolOn
		_change()))
	boxRight.add_child(Ui.tick("Fullscreen", GameSettings.bolFullscreen, func(bolOn: bool) -> void:
		GameSettings.bolFullscreen = bolOn
		_change()))

	boxCard.add_child(Ui.text("There is no sound or music yet. Tree distance changes the next time the island is loaded, everything else at once.", 16))
	_btnBack = Ui.button("Back", func() -> void: closed.emit(), 50.0)
	boxCard.add_child(_btnBack)


static func _column() -> VBoxContainer:
	var boxColumn: VBoxContainer = VBoxContainer.new()
	boxColumn.add_theme_constant_override("separation", 10)
	boxColumn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxColumn.custom_minimum_size = Vector2(540.0, 0.0)
	return boxColumn


static func _percent(fltShare: float) -> String:
	return "%d%%" % roundi(fltShare * 100.0)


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
