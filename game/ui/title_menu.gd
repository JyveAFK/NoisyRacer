class_name TitleMenu
extends Control
## The title card: which island (seed), route, time of day and how much help, then Ride. Another seed has to be loaded
## before its routes are known, so the main button then loads it and comes back here. The same goes
## for the tree distance on the options card. Every choice is saved when it is made.
##
## Drop it in: Main makes one in its Menus layer, with nodMain set, and listens to its signals.

signal ride_pressed
signal look_pressed
## Load the island again, for another seed or tree distance.
signal load_pressed
signal time_changed
signal route_changed
signal options_changed

var nodMain: Main

var _pnlCard: PanelContainer
var _nodOptions: OptionsMenu
var _spnSeed: SpinBox
var _btnFirst: Button
var _btnRide: Button
var _btnLook: Button
var _optRoute: OptionButton
var _lblRoute: Label
var _lblKeys: Label
var _sldHelp: HSlider


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	add_child(_pnlCard)
	var boxCard: VBoxContainer = Ui.fill_card(_pnlCard, 620.0)
	boxCard.add_child(Ui.title(str(ProjectSettings.get_setting("application/config/name")), 62))
	boxCard.add_child(Ui.title("Closed public roads, against the clock", 20))

	_spnSeed = SpinBox.new()
	_spnSeed.max_value = GameSettings.INT_MOST_SEED
	_spnSeed.value = GameSettings.intSeed
	_spnSeed.update_on_text_changed = true
	_spnSeed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spnSeed.value_changed.connect(func(fltValue: float) -> void:
		GameSettings.intSeed = int(fltValue)
		_show_choices())
	var btnRandom: Button = Ui.button("Random", func() -> void: _spnSeed.value = randi_range(2, GameSettings.INT_MOST_SEED))
	_btnFirst = Ui.button("Back to %d" % GameSettings.INT_FIRST_SEED, func() -> void: _spnSeed.value = GameSettings.INT_FIRST_SEED)
	btnRandom.size_flags_horizontal = Control.SIZE_FILL
	_btnFirst.size_flags_horizontal = Control.SIZE_FILL
	boxCard.add_child(Ui.row("Island seed", Ui.side_by_side([_spnSeed, btnRandom, _btnFirst])))

	var arrRoutes: Array[String] = []
	for arrPlan: Array in RoadNet.ARR_ROUTES:
		arrRoutes.append(str(arrPlan[0]))
	_optRoute = Ui.choice(arrRoutes, GameSettings.intRoute, func(intPick: int) -> void:
		GameSettings.intRoute = intPick
		GameSettings.save_settings()
		_show_choices()
		route_changed.emit())
	boxCard.add_child(Ui.row("Route", _optRoute))
	_lblRoute = Ui.text("", 18)
	boxCard.add_child(Ui.row("", _lblRoute))
	boxCard.add_child(Ui.row("Time of day", Ui.choice(GameSettings.ARR_TIME_NAMES, GameSettings.intTime, func(intPick: int) -> void:
		GameSettings.intTime = intPick
		GameSettings.save_settings()
		time_changed.emit())))

	var boxHelp: HBoxContainer = Ui.slider(0.05, GameSettings.fltHelp, GameSettings.help_name, func(fltValue: float) -> void:
		GameSettings.fltHelp = fltValue
		GameSettings.save_settings()
		options_changed.emit())
	_sldHelp = boxHelp.get_child(0) as HSlider
	boxCard.add_child(Ui.row("Riding help", boxHelp))

	_btnRide = Ui.button("", _on_ride, 62.0)
	_btnRide.add_theme_font_size_override("font_size", 28)
	boxCard.add_child(_btnRide)
	_btnLook = Ui.button("Look round the island", func() -> void: look_pressed.emit())
	boxCard.add_child(_btnLook)
	boxCard.add_child(Ui.side_by_side([Ui.button("Options", _show_options), Ui.button("Quit", func() -> void: get_tree().quit())]))
	_lblKeys = Ui.text("", 16)
	boxCard.add_child(_lblKeys)
	var lblVersion: Label = Ui.text("Version %s" % ProjectSettings.get_setting("application/config/version"), 13)
	add_child(lblVersion)
	lblVersion.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)

	_nodOptions = OptionsMenu.new()
	_nodOptions.visible = false
	add_child(_nodOptions)
	_nodOptions.changed.connect(func() -> void: options_changed.emit())
	_nodOptions.closed.connect(_hide_options)
	_show_choices()
	_btnRide.grab_focus.call_deferred()


func _show_choices() -> void:
	var bolLoad: bool = nodMain.needs_loading()
	var bolSameIsland: bool = nodMain.nodTerrain.settings.seed == GameSettings.intSeed
	_btnFirst.disabled = GameSettings.intSeed == GameSettings.INT_FIRST_SEED
	_btnLook.disabled = bolLoad
	_lblKeys.text = "On the bike: W throttle, S brakes, A and D lean, C rider's view, Esc pause\nGamepad: triggers, left stick, Y, Start"
	if GameSettings.touch_shown():
		_lblKeys.text = "On the bike: hold the left or right half of the screen to lean, further out\nfor more. Up arrow: accelerate. Down arrow: brakes."
	_btnRide.text = "Ride"
	if bolLoad:
		_btnRide.text = "Load the new tree distance" if bolSameIsland else "Make island %d" % GameSettings.intSeed
	if bolSameIsland:
		var objRoute: RoadRoute = nodMain.get_net().arrRoutes[GameSettings.intRoute]
		_lblRoute.text = "%.1f miles, about %s a lap" % [objRoute.length() / ViewHud.FLT_MILE, ViewHud.clock(objRoute.fltLapTime)]
	else:
		_lblRoute.text = "Its length shows once the island is made"


func _on_ride() -> void:
	GameSettings.save_settings()
	if nodMain.needs_loading():
		load_pressed.emit()
	else:
		ride_pressed.emit()


func in_options() -> bool:
	return _nodOptions.visible


func _show_options() -> void:
	_pnlCard.visible = false
	_nodOptions.open()


func _hide_options() -> void:
	_nodOptions.visible = false
	_pnlCard.visible = true
	_sldHelp.value = GameSettings.fltHelp
	_show_choices()
	_btnRide.grab_focus()


func _unhandled_input(evInput: InputEvent) -> void:
	if evInput.is_action_pressed("ui_cancel") and _nodOptions.visible:
		get_viewport().set_input_as_handled()
		_hide_options()
