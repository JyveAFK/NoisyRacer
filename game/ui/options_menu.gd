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
# What AutoQuality changes, to show it.
var _optClouds: OptionButton
var _optSmooth: OptionButton
var _sldSharp: HSlider
var _sldHelp: HSlider
var _lblHelp: Label
var _bolShowing: bool = false # The values change by themselves, not by the player.


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, 1180.0)
	boxCard.add_child(Ui.title("Options", 34))
	var boxLeft: VBoxContainer = _column()
	var boxRight: VBoxContainer = _column()
	var boxBoth: HBoxContainer = Ui.side_by_side([boxLeft, boxRight])
	boxBoth.add_theme_constant_override("separation", 44)
	boxCard.add_child(boxBoth)

	var boxHelp: HBoxContainer = Ui.slider(0.05, GameSettings.fltHelp, GameSettings.help_name, func(fltValue: float) -> void:
		if _bolShowing:
			return
		GameSettings.fltHelp = fltValue
		_change())
	_sldHelp = boxHelp.get_child(0) as HSlider
	boxLeft.add_child(Ui.row("Riding help", boxHelp))
	_lblHelp = Ui.text("", 16)
	boxLeft.add_child(_lblHelp)
	boxLeft.add_child(Ui.text("Up to Easy it leans and brakes more and more. Past that it also\nadds throttle, and at Auto it rides by itself. A lap's score is\nless by the help used: 0.30 takes off 30%.", 16))
	_add_choice(boxLeft, "Dials", GameSettings.ARR_DIAL_NAMES, GameSettings.intDials, func(intPick: int) -> void: GameSettings.intDials = intPick)
	_add_choice(boxLeft, "Route map (M)", GameSettings.ARR_MAP_NAMES, GameSettings.intMap, func(intPick: int) -> void: GameSettings.intMap = intPick)
	_add_choice(boxLeft, "Zoomed map", GameSettings.zoom_names(), GameSettings.intZoom, func(intPick: int) -> void: GameSettings.intZoom = intPick)
	_add_choice(boxLeft, "Chase camera", GameSettings.ARR_CAMERA_NAMES, GameSettings.intCamera, func(intPick: int) -> void: GameSettings.intCamera = intPick)
	_add_choice(boxLeft, "Touch controls", GameSettings.ARR_TOUCH_NAMES, GameSettings.intTouch, func(intPick: int) -> void: GameSettings.intTouch = intPick)
	for strBus: String in GameSettings.DIC_BUS_NAMES:
		boxLeft.add_child(Ui.row(GameSettings.DIC_BUS_NAMES[strBus], Ui.slider(0.05, float(GameSettings.dicVolume[strBus]), _percent, func(fltValue: float) -> void:
			GameSettings.dicVolume[strBus] = fltValue
			_change())))

	_add_choice(boxRight, "Detail", GameSettings.ARR_DETAIL_NAMES, GameSettings.intDetail, func(intPick: int) -> void: GameSettings.intDetail = intPick, "detail")
	if not GameSettings.can_shadow():
		var optNone: OptionButton = Ui.choice(["Not on the web or phones"], 0, func(_intPick: int) -> void: pass)
		optNone.disabled = true
		boxRight.add_child(Ui.row("Shadows", optNone))
	else:
		_add_choice(boxRight, "Shadows", GameSettings.ARR_SHADOW_NAMES, GameSettings.intShadows, func(intPick: int) -> void: GameSettings.intShadows = intPick, "shadows")
	_add_choice(boxRight, "Far tree shadows", GameSettings.ARR_FAR_NAMES, GameSettings.intFar, func(intPick: int) -> void: GameSettings.intFar = intPick, "far_shadows")
	_add_choice(boxRight, "Rain and snow", GameSettings.ARR_FALLING_NAMES, GameSettings.intFalling, func(intPick: int) -> void: GameSettings.intFalling = intPick, "falling")
	_add_choice(boxRight, "Tree distance", GameSettings.ARR_TREE_NAMES, GameSettings.intTrees, func(intPick: int) -> void: GameSettings.intTrees = intPick, "trees")
	if AutoQuality.is_offered():
		var chkAuto: CheckButton = Ui.tick("Automatic quality", GameSettings.bolAuto, func(bolOn: bool) -> void:
			AutoQuality.switch(bolOn)
			_show_quality()
			_change())
		chkAuto.tooltip_text = "Changes clouds, smooth edges and sharpness during the ride to keep the frame rate up,
except those you pick yourself. Off and on again hands them all back to it"
		boxRight.add_child(chkAuto)
	_optClouds = _add_choice(boxRight, "Clouds", GameSettings.ARR_CLOUD_NAMES, GameSettings.intClouds, func(intPick: int) -> void: GameSettings.intClouds = intPick, "clouds")
	_optSmooth = _add_choice(boxRight, "Smooth edges", GameSettings.ARR_SMOOTH_NAMES, GameSettings.intSmooth, func(intPick: int) -> void: GameSettings.intSmooth = intPick, "smooth_edges")
	var boxSharp: HBoxContainer = Ui.slider(0.05, GameSettings.fltSharp, _percent, func(fltValue: float) -> void:
		if _bolShowing:
			return
		GameSettings.fltSharp = fltValue
		GameSettings.pick("render_scale")
		_change())
	_sldSharp = boxSharp.get_child(0) as HSlider
	_sldSharp.min_value = GameSettings.FLT_LEAST_SHARP
	boxRight.add_child(Ui.row("Sharpness", boxSharp))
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

	var chkUnlock: CheckButton = Ui.tick("Unlock every vehicle", GameSettings.bolUnlockAll, func(bolOn: bool) -> void:
		GameSettings.bolUnlockAll = bolOn
		_change())
	chkUnlock.tooltip_text = "To ride those you have not earned yet too, outside the campaign. It gives no medals or rewards"
	boxRight.add_child(chkUnlock)

	boxCard.add_child(Ui.text("Tree distance changes the next time the island is loaded, everything else at once.", 16))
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
	_show_quality()
	_show_help()
	visible = true
	_btnBack.grab_focus.call_deferred()


## strPick: for how much is drawn, the name it is saved by (GameSettings.pick()).
func _add_choice(boxCard: VBoxContainer, strLabel: String, arrNames: Array[String], intNow: int, cbPicked: Callable, strPick: String = "") -> OptionButton:
	var optNew: OptionButton = Ui.choice(arrNames, intNow, func(intPick: int) -> void:
		cbPicked.call(intPick)
		if not strPick.is_empty():
			GameSettings.pick(strPick)
		_change())
	boxCard.add_child(Ui.row(strLabel, optNew))
	return optNew


func _show_quality() -> void:
	_bolShowing = true
	_optClouds.select(GameSettings.intClouds)
	_optSmooth.select(GameSettings.intSmooth)
	_sldSharp.value = GameSettings.fltSharp
	_bolShowing = false


## The help of the bike chosen now, which the title card or F may have changed since.
func _show_help() -> void:
	_bolShowing = true
	_sldHelp.max_value = Campaign.most_help(Campaign.objNow) if Campaign.is_on() else 1.0
	_sldHelp.value = GameSettings.fltHelp
	_bolShowing = false
	_lblHelp.text = "In this event there can be up to %.2f." % _sldHelp.max_value if Campaign.is_on() else "This is for the %s: each vehicle has its own." % MotorbikeController.ARR_CLASS_NAMES[GameSettings.intBike].to_lower()


func _change() -> void:
	GameSettings.apply()
	GameSettings.save_settings()
	changed.emit()
