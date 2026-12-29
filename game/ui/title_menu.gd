class_name TitleMenu
extends Control
## The title card: which map (an island made from a seed, or the file of a real place), what kind of ride (practice, a time
## trial, a race or a free ride) on which route, how many laps, with or without pit stops, against how good rivals, class of
## bike, time of day and how much help, then Ride. Another seed or season has to be loaded before its routes are known, so the
## main button then loads it and comes back here. The same goes for the tree distance on the options card. Every choice is
## saved when it is made.
##
## Drop it in: Main makes one in its Menus layer, with nodMain set, and listens to its signals.

signal ride_pressed
signal look_pressed
## Load the island again, for another seed, season or tree distance.
signal load_pressed
signal time_changed
signal bike_changed
signal route_changed
## Free ride or a route.
signal free_changed
signal options_changed

## This many of a real place's credits fit on the card, with OpenStreetMap's first. All are on the About page.
const INT_CREDITS: int = 2

## What stands under the start of a free ride, and with a map file from before it had all the streets.
const STR_FREE: String = "No barriers and no clock: turn off anywhere"
const STR_OLD_MAP: String = "Only the routes' roads: make this map file again for every street"
const STR_ROUTES_ONLY: String = "Only the routes' roads: this city has no other streets to ride"

var nodMain: Main

var _pnlCard: PanelContainer
var _nodOptions: OptionsMenu
var _nodAbout: AboutMenu
var _btnAbout: Button
var _nodShare: ShareMenu
var _btnShare: Button
var _nodMaps: MapsMenu
var _btnMaps: Button
var _spnSeed: SpinBox
var _btnFirst: Button
var _optFree: OptionButton # Practice, time trial, race, free ride.
var _optLaps: OptionButton
var _chkStops: CheckButton
var _rowRivals: Control
var _lblMotto: Label
var _btnRide: Button
var _btnLook: Button
var _optRoute: OptionButton
var _lblRoute: Label
var _arrFiles: Array[String] = [] # The map files, in the order of the choice, after the island.
var _optMap: OptionButton
var _btnRemove: Button # In a browser only.
var _objPicker: MapPicker = null
var _arrRideRows: Array[Control] = [] # What only an island has.
var _lblPick: Label
var _rowPick: Control # These, and _btnLook, a real place with a route has too.
var _rowRoute: Control
var _rowHelp: Control
var _rowBike: Control # Shows whenever _rowPick does.
var _optBike: OptionButton
var _lblKeys: Label
var _sldHelp: HSlider


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	add_child(_pnlCard)
	var boxCard: VBoxContainer = Ui.fill_card(_pnlCard, 720.0) # (As wide as the row with the laps may get, so that it stays the same.)
	boxCard.add_theme_constant_override("separation", 10) # (Many rows, on a screen that may be only 900 high.)
	boxCard.add_child(Ui.title(str(ProjectSettings.get_setting("application/config/name")), 62))
	_lblMotto = Ui.title("Closed public roads, against the clock", 20)
	boxCard.add_child(_lblMotto)

	_optMap = Ui.choice([], -1, func(intPick: int) -> void:
		GameSettings.strPlace = "" if intPick == 0 else _arrFiles[intPick - 1]
		GameSettings.save_settings()
		_show_choices())
	var btnFolder: Button = Ui.button("Folder", _open_folder)
	btnFolder.tooltip_text = "Where to put map files of real places"
	btnFolder.size_flags_horizontal = Control.SIZE_FILL
	btnFolder.visible = not (GameSettings.is_handheld() or GameSettings.in_browser())
	_optMap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_optMap.fit_to_longest_item = false
	_optMap.clip_text = true
	_btnMaps = Ui.button(MapsMenu.button_text(), _show_maps)
	_btnMaps.tooltip_text = "Maps of real places on the server: put one in the game, or save its file"
	_btnMaps.size_flags_horizontal = Control.SIZE_FILL
	var arrMapRow: Array[Control] = [_optMap, _btnMaps, btnFolder]
	if GameSettings.in_browser():
		arrMapRow.append_array(_browser_buttons())
	boxCard.add_child(Ui.row("Map", Ui.side_by_side(arrMapRow)))
	_list_maps()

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
	_arrRideRows.append(Ui.row("Island seed", Ui.side_by_side([_spnSeed, btnRandom, _btnFirst])))
	boxCard.add_child(_arrRideRows[-1])

	var arrRides: Array[String] = ["Practice", "Time trial", "Race of %d" % (nodMain.nodRace.arrNames.size() + 1), "Free ride"]
	_optFree = Ui.choice(arrRides, GameSettings.intEvent if not GameSettings.bolFree else arrRides.size() - 1, func(intPick: int) -> void:
		var bolWas: bool = GameSettings.bolFree
		GameSettings.bolFree = intPick == arrRides.size() - 1
		if not GameSettings.bolFree:
			GameSettings.intEvent = intPick
		GameSettings.save_settings()
		if GameSettings.bolFree != bolWas:
			free_changed.emit()
		_show_choices())
	_optFree.tooltip_text = "Practice: laps without end on a closed route. Time trial: alone against the clock. Race: against computer riders. Free ride: anywhere, with every road open"
	_optFree.size_flags_horizontal = Control.SIZE_FILL
	_optRoute = Ui.choice([], -1, _on_route)
	_optRoute.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_optRoute.fit_to_longest_item = false # (Real places have long names.)
	_optRoute.clip_text = true
	_rowPick = Ui.row("Route", Ui.side_by_side([_optFree, _optRoute])) # (In one row: the card just fits on the screen.)
	_lblPick = _rowPick.get_child(0) as Label
	boxCard.add_child(_rowPick)
	_lblRoute = Ui.text("", 18)
	var arrLaps: Array[String] = []
	for intLaps: int in range(1, RaceEvent.INT_MOST_LAPS + 1):
		arrLaps.append("%d lap%s" % [intLaps, "" if intLaps == 1 else "s"])
	_optLaps = Ui.choice(arrLaps, GameSettings.intLaps - 1, func(intPick: int) -> void:
		GameSettings.intLaps = intPick + 1
		GameSettings.save_settings()
		_show_choices())
	_optLaps.size_flags_horizontal = Control.SIZE_FILL
	_lblRoute.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chkStops = Ui.tick("Pit stops", GameSettings.bolStops, func(bolOn: bool) -> void:
		GameSettings.bolStops = bolOn
		GameSettings.save_settings()
		_show_choices())
	_chkStops.tooltip_text = "From %d laps on. A tank of fuel does not last the distance, tyres wear, and so does your patience for the toilet: stop in the bay on the left just past the line" % RaceEvent.INT_STOP_LAPS
	_rowRoute = Ui.row("", Ui.side_by_side([_optLaps, _chkStops, _lblRoute]))
	boxCard.add_child(_rowRoute)
	_rowRivals = Ui.row("Rivals", Ui.slider(0.05, GameSettings.fltRivals, func(fltValue: float) -> String: return "%.2f" % fltValue, func(fltValue: float) -> void:
		GameSettings.fltRivals = fltValue
		GameSettings.save_settings()))
	_rowRivals.tooltip_text = "How good they are: 0 slow and careful, 0.5 about as quick as auto, 1 close to the limit"
	boxCard.add_child(_rowRivals)
	_optBike = Ui.bike_choice(GameSettings.intBike, func(intClass: int) -> void:
		GameSettings.intBike = intClass
		GameSettings.save_settings()
		bike_changed.emit()
		_sldHelp.value = GameSettings.fltHelp # Each bike has its own.
		_show_choices())
	_rowBike = Ui.row("Bike", _optBike)
	boxCard.add_child(_rowBike)
	boxCard.add_child(Ui.row("Time of day", Ui.choice(GameSettings.ARR_TIME_NAMES, GameSettings.intTime, func(intPick: int) -> void:
		GameSettings.intTime = intPick
		GameSettings.save_settings()
		time_changed.emit())))

	var rowSeason: HBoxContainer = Ui.side_by_side([
		Ui.choice(GameSettings.ARR_SEASON_NAMES, GameSettings.intSeason, func(intPick: int) -> void:
			GameSettings.intSeason = intPick
			GameSettings.save_settings()
			_show_choices()),
		Ui.choice(GameSettings.ARR_WEATHER_NAMES, GameSettings.intWeather, func(intPick: int) -> void:
			GameSettings.intWeather = intPick
			GameSettings.save_settings()
			options_changed.emit())])
	(rowSeason.get_child(-1) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxCard.add_child(Ui.row("Season", rowSeason))

	var boxHelp: HBoxContainer = Ui.slider(0.05, GameSettings.fltHelp, GameSettings.help_name, func(fltValue: float) -> void:
		GameSettings.fltHelp = fltValue
		GameSettings.save_settings()
		options_changed.emit())
	_sldHelp = boxHelp.get_child(0) as HSlider
	_rowHelp = Ui.row("Riding help", boxHelp)
	_rowHelp.tooltip_text = "Each bike has its own"
	boxCard.add_child(_rowHelp)

	_btnRide = Ui.button("", _on_ride, 62.0)
	_btnRide.add_theme_font_size_override("font_size", 28)
	boxCard.add_child(_btnRide)
	_btnLook = Ui.button("Look round the island", func() -> void: look_pressed.emit())
	boxCard.add_child(_btnLook)
	_btnAbout = Ui.button("About", _show_about)
	_btnShare = Ui.button("Friends", _show_share)
	_btnShare.tooltip_text = "Ride with friends live, share your best laps, and race their ghosts"
	var arrButtons: Array[Control] = [Ui.button("Options", _show_options), _btnShare, _btnAbout]
	if not GameSettings.in_browser():
		arrButtons.append(Ui.button("Quit", func() -> void: get_tree().quit()))
	boxCard.add_child(Ui.side_by_side(arrButtons))
	_lblKeys = Ui.text("", 16)
	_lblKeys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boxCard.add_child(_lblKeys)
	var lblVersion: Label = Ui.text("Version %s" % ProjectSettings.get_setting("application/config/version"), 13)
	add_child(lblVersion)
	lblVersion.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)

	_nodOptions = OptionsMenu.new()
	_nodOptions.visible = false
	add_child(_nodOptions)
	_nodOptions.changed.connect(func() -> void: options_changed.emit())
	_nodOptions.closed.connect(_hide_options)
	_nodAbout = AboutMenu.new()
	_nodAbout.visible = false
	add_child(_nodAbout)
	_nodAbout.closed.connect(_hide_about)
	_nodShare = ShareMenu.new()
	_nodShare.nodMain = nodMain
	_nodShare.visible = false
	add_child(_nodShare)
	_nodShare.closed.connect(_hide_share)
	_nodMaps = MapsMenu.new()
	_nodMaps.nodServer = nodMain.nodShare.nodServer
	_nodMaps.visible = false
	add_child(_nodMaps)
	_nodMaps.closed.connect(_hide_maps)
	_nodMaps.installed.connect(_pick_map)
	_show_choices()
	_btnRide.grab_focus.call_deferred()


func _open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	OS.shell_open(ProjectSettings.globalize_path(PlaceMap.STR_FOLDER))


func _list_maps() -> void:
	_arrFiles = PlaceMap.files()
	_optMap.clear()
	_optMap.add_item("Island from a seed")
	for strFile: String in _arrFiles:
		_optMap.add_item(PlaceMap.title_of(strFile))
	_optMap.selected = _arrFiles.find(GameSettings.strPlace) + 1


## In place of the folder, which a browser can't show: adding a map file from the player's own computer or phone, and
## taking the picked one out again.
func _browser_buttons() -> Array[Control]:
	_objPicker = MapPicker.new()
	_objPicker.picked.connect(_on_map_file)
	_objPicker.failed.connect(func(strWhy: String) -> void: _lblKeys.text = strWhy + ".")
	tree_exiting.connect(_objPicker.close)
	var btnAdd: Button = Ui.button("Add", _objPicker.choose)
	btnAdd.tooltip_text = "Choose the map file of a real place (.nrmap). It stays in this browser and is not sent anywhere"
	btnAdd.size_flags_horizontal = Control.SIZE_FILL
	_btnRemove = Ui.button("×", _on_remove_map) # (Short, so that long names fit beside it.)
	_btnRemove.tooltip_text = "Take this map out of the browser. Your own file stays where it is"
	_btnRemove.size_flags_horizontal = Control.SIZE_FILL
	return [btnAdd, _btnRemove]


## A map file from the browser: keeps it and picks it.
func _on_map_file(strFrom: String, bytFile: PackedByteArray) -> void:
	var strFile: String = PlaceMap.add(strFrom, bytFile)
	if strFile.is_empty():
		_lblKeys.text = "%s is not a map file, or there is no room for it in the browser." % strFrom
		return
	_pick_map(strFile)


func _on_remove_map() -> void:
	PlaceMap.remove(GameSettings.strPlace)
	_pick_map("")
	_optMap.grab_focus() # (The button that had it is gone.)


func _pick_map(strFile: String) -> void:
	GameSettings.strPlace = strFile
	GameSettings.save_settings()
	_list_maps()
	_show_choices()


func _show_choices() -> void:
	if _btnRemove != null:
		_btnRemove.visible = not GameSettings.strPlace.is_empty()
	var bolLoad: bool = nodMain.needs_loading()
	for ctlRow: Control in _arrRideRows:
		ctlRow.visible = GameSettings.strPlace.is_empty()
	var bolRide: bool = GameSettings.strPlace.is_empty() or (not bolLoad and nodMain.get_place() != null and nodMain.can_ride())
	_list_routes()
	_lblPick.text = "Start" if GameSettings.bolFree else "Route"
	# (With streets to load, or the routes again, it can be put back.)
	_rowPick.visible = bolRide or (not GameSettings.strPlace.is_empty() and nodMain.get_place() != null and nodMain.strPlacePath.get_file() == GameSettings.strPlace and nodMain.get_place().bolHasStreets)
	_optRoute.visible = bolRide
	_rowBike.visible = _rowPick.visible # (The bike can be chosen before the streets are loaded, and is kept.)
	for ctlRow: Control in [_rowRoute, _rowHelp, _btnLook]:
		ctlRow.visible = bolRide
	_optLaps.visible = event() != RaceEvent.Kind.PRACTICE
	_chkStops.visible = _optLaps.visible and RaceEvent.can_stop(GameSettings.intLaps)
	(_rowRoute.get_child(0) as Label).text = "Laps" if _optLaps.visible else ""
	_rowRivals.visible = bolRide and event() == RaceEvent.Kind.RACE
	_lblMotto.visible = not _rowRivals.visible # (Or the card would be higher than the screen.)
	_btnLook.text = "Look round the island"
	_lblKeys.add_theme_font_size_override("font_size", 16 if GameSettings.strPlace.is_empty() else 13)
	if not GameSettings.strPlace.is_empty():
		_show_place(bolLoad)
		return
	_btnFirst.disabled = GameSettings.intSeed == GameSettings.INT_FIRST_SEED
	var bolSameIsland: bool = nodMain.get_place() == null and nodMain.can_ride() and nodMain.nodTerrain.settings.seed == GameSettings.intSeed
	_btnLook.disabled = bolLoad
	_lblKeys.text = _riding_keys()
	_btnRide.disabled = false
	_btnRide.text = _ride_text()
	if bolLoad:
		_btnRide.text = "Load the new tree distance"
		if not bolSameIsland:
			_btnRide.text = "Make island %d" % GameSettings.intSeed
		elif nodMain.enmSeason != GameSettings.season():
			_btnRide.text = "Load %s" % Seasons.ARR_NAMES[GameSettings.season()].to_lower()
	if GameSettings.bolFree:
		_lblRoute.text = STR_FREE
	elif bolSameIsland:
		var objRoute: RoadRoute = nodMain.get_net().arrRoutes[GameSettings.intRoute]
		_lblRoute.text = _about(objRoute)
	else:
		_lblRoute.text = "Its length shows once the island is made"


## The island's routes, or those of the real place that is loaded, with the picked one shown.
func _list_routes() -> void:
	var arrNames: Array[String] = []
	var intPicked: int = GameSettings.intRoute
	if GameSettings.strPlace.is_empty():
		for arrPlan: Array in RoadNet.ARR_ROUTES:
			arrNames.append(str(arrPlan[0]))
	elif nodMain.get_place() != null and nodMain.can_ride():
		arrNames = nodMain.route_names()
		intPicked = nodMain.wanted_route()
	_optRoute.clear()
	for strRoute: String in arrNames:
		_optRoute.add_item(strRoute)
	_optRoute.selected = intPicked if intPicked < arrNames.size() else -1


func _on_route(intPick: int) -> void:
	if GameSettings.strPlace.is_empty():
		GameSettings.intRoute = intPick
	else:
		GameSettings.strPlaceRoute = _optRoute.get_item_text(intPick)
	GameSettings.save_settings()
	_show_choices()
	route_changed.emit()


## What kind of ride on a route is picked, if any.
static func event() -> RaceEvent.Kind:
	return GameSettings.intEvent as RaceEvent.Kind if not GameSettings.bolFree else RaceEvent.Kind.PRACTICE


static func _ride_text() -> String:
	return ["Ride", "Start the time trial", "Start the race"][event()]


## In an event: all its laps together, and what there is to beat.
func _about(objRoute: RoadRoute) -> String:
	if event() == RaceEvent.Kind.PRACTICE:
		return _about_route(objRoute)
	var strAll: String = "%.1f miles, about %s" % [objRoute.length() * float(GameSettings.intLaps) / ViewHud.FLT_MILE, ViewHud.clock(objRoute.fltLapTime * float(GameSettings.intLaps))]
	var strKind: String = RaceRecords.name_for(GameSettings.intBike as MotorbikeController.Class, nodMain.nodWeather.grip() < RoadBike.FLT_WET_LAP, GameSettings.intLaps, GameSettings.bolStops and RaceEvent.can_stop(GameSettings.intLaps) and objRoute.objPit != null)
	var strNext: String = "\n" if _chkStops.visible else ". " # (Beside the pit stops there is less room.)
	if event() == RaceEvent.Kind.TRIAL:
		var objBest: RaceRecords.Trial = nodMain.nodRace.objRecords.trial(objRoute.strName, strKind)
		return strAll + (strNext + "Best %s" % RideStats.time_text(objBest.fltTotal) if is_finite(objBest.fltTotal) else "")
	var objRaces: RaceRecords.Races = nodMain.nodRace.objRecords.races(objRoute.strName, strKind)
	return strAll + (strNext + "Won %d of %d" % [objRaces.wins(), objRaces.finished()] if objRaces.finished() > 0 else "")


static func _about_route(objRoute: RoadRoute) -> String:
	return "%.1f miles, about %s a lap" % [objRoute.length() / ViewHud.FLT_MILE, ViewHud.clock(objRoute.fltLapTime)]


static func _riding_keys() -> String:
	if GameSettings.touch_shown():
		return "On the bike: hold the left or right half of the screen to lean, further out\nfor more. Up arrow: accelerate. Down arrow: brakes."
	return "On the bike: W throttle, S brakes, A and D lean, C rider's view, Esc pause\nGamepad: triggers, left stick, Y, Start"


## A real place, with who its data is from: to ride if its file has a route, or only to fly over.
func _show_place(bolLoad: bool) -> void:
	var strTitle: String = PlaceMap.title_of(GameSettings.strPlace)
	var objPlace: PlaceMap = nodMain.get_place()
	if bolLoad or objPlace == null:
		_btnRide.text = "Load %s" % strTitle
		if objPlace != null and nodMain.strPlacePath.get_file() == GameSettings.strPlace and objPlace.bolHasStreets and GameSettings.bolFree != nodMain.bolFree:
			_btnRide.text = "Load every street" if GameSettings.bolFree else "Load the routes"
		_btnRide.disabled = not bolLoad
		_lblKeys.text = "" if bolLoad or nodMain.strPlaceFault.is_empty() else "%s could not be loaded: %s." % [strTitle, nodMain.strPlaceFault]
		return
	_btnRide.text = "Fly over %s" % objPlace.strName
	var strKeys: String = "This map has no route to ride. W A S D and Q E fly, right mouse or Tab looks round, 1 to 9 are viewpoints."
	if nodMain.can_ride():
		_btnRide.text = _ride_text()
		_btnLook.text = "Look round %s" % objPlace.strName
		_btnLook.disabled = false
		if not nodMain.bolFree:
			_lblRoute.text = _about(nodMain.get_net().arrRoutes[nodMain.wanted_route()])
		elif objPlace.bolHasStreets:
			_lblRoute.text = STR_FREE
		else:
			_lblRoute.text = STR_OLD_MAP if objPlace.strLook.is_empty() else STR_ROUTES_ONLY
		strKeys = _riding_keys()
	var arrLines: Array[String] = [strKeys, "", "Based on %s" % objPlace.strBasedOn]
	arrLines.append_array(objPlace.arrCredits.slice(0, INT_CREDITS))
	if objPlace.arrCredits.size() > INT_CREDITS:
		arrLines.append("The other credits are under About.")
	arrLines.append(objPlace.strWarning)
	_lblKeys.text = "\n".join(arrLines)


func _on_ride() -> void:
	GameSettings.save_settings()
	if nodMain.needs_loading():
		load_pressed.emit()
	elif not nodMain.can_ride():
		look_pressed.emit()
	else:
		ride_pressed.emit()


## The options, Friends, the server's maps or the About page are up, in place of the title card.
func in_card() -> bool:
	return _nodOptions.visible or _nodAbout.visible or _nodShare.visible or _nodMaps.visible


func _show_share() -> void:
	_pnlCard.visible = false
	_nodShare.open()


func _hide_share() -> void:
	_nodShare.visible = false
	_pnlCard.visible = true
	_btnShare.grab_focus()


func _show_maps() -> void:
	_pnlCard.visible = false
	_nodMaps.open()


func _hide_maps() -> void:
	_pnlCard.visible = true
	_btnMaps.grab_focus()


func _show_about() -> void:
	_pnlCard.visible = false
	_nodAbout.open()


func _hide_about() -> void:
	_nodAbout.visible = false
	_pnlCard.visible = true
	_btnAbout.grab_focus()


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
	if evInput.is_action_pressed("ui_cancel") and in_card():
		get_viewport().set_input_as_handled()
		if _nodAbout.visible:
			_hide_about()
		elif _nodShare.visible:
			_hide_share()
		elif _nodMaps.visible:
			_nodMaps.close()
		else:
			_hide_options()
