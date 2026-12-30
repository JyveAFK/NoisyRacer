class_name TitleMenu
extends Control
## The title card. It keeps the map, bike and kind of ride of last time, so that Start is mostly all there is to press: the map with "Change map"
## beside it, the campaign (CampaignMenu) in the corner, the kind of ride (practice, a time trial, a race or a free ride), the route, laps with or without pit stops, how good the
## rivals are, bike, time of day, season and weather. Start loads whatever that needs first, and then starts by itself; the line under it says
## so. The map with the picked route shows in the corner. Every choice is saved when it is made.
##
## Drop it in: Main makes one in its Menus layer, with nodMain set, and listens to its signals.

## Start, and a look round. Main loads first if it has to (needs_loading()).
signal ride_pressed
signal look_pressed
signal time_changed
## Another class, or other tuning.
signal bike_changed
## The same bike in other colours.
signal bike_painted
signal route_changed
## Free ride or a route.
signal free_changed
signal options_changed
## An event of the campaign: it is in GameSettings already.
signal campaign_pressed

const FLT_WIDE: float = 660.0
const FLT_HIGH: float = 840.0
## From here on the right is free of the card.
const FLT_BESIDE: float = 48.0 + FLT_WIDE + 24.0
const FLT_PICTURE: float = 400.0
const FLT_LABEL: float = 130.0

## What stands under the start of a free ride, and with a map file from before it had all the streets.
const STR_FREE: String = "Every road open: turn off anywhere, no clock"
const STR_OLD_MAP: String = "Only the routes' roads: make this map file again for every street"
const STR_ROUTES_ONLY: String = "Only the routes' roads: this city has no other streets to ride"
const STR_RIVALS: String = "Against computer riders"
## The gear beside the bike: teeth and a hole, drawn as the button's icon.
const STR_GEAR: String = "<svg xmlns='http://www.w3.org/2000/svg' width='28' height='28' viewBox='0 0 24 24' fill='none' stroke='white' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><circle cx='12' cy='12' r='3.2'/><circle cx='12' cy='12' r='7'/><path d='M12 1.8V5M12 19v3.2M1.8 12H5M19 12h3.2M4.8 4.8L7 7M17 17l2.2 2.2M4.8 19.2L7 17M17 7l2.2-2.2'/></svg>"

var nodMain: Main
## Opens on the campaign's card.
var bolCampaign: bool = false

var _pnlCard: PanelContainer
var _nodOptions: OptionsMenu
var _nodAbout: AboutMenu
var _btnAbout: Button
var _nodShare: ShareMenu
var _btnShare: Button
var _nodMaps: MapsMenu
var _nodBuild: BuildMenu
var _nodCampaign: CampaignMenu
var _btnCampaign: Button
var _btnMaps: Button
var _picMap: MapPicture
var _lblMap: Label
var _lblSize: Label
var _arrKinds: Array[Button] = [] # Practice, time trial, race, free ride.
var _optLaps: OptionButton
var _chkStops: CheckButton
var _lblTotal: Label
var _rowRivals: Control
var _btnRide: Button
var _lblStart: Label # What pressing it does first.
var _btnLook: Button
var _optRoute: OptionButton
var _chkBack: CheckButton
var _arrRoutes: Array[Dictionary] = [] # What is in it: {"name", "miles"}, 0 if not known.
var _lblPick: Label
var _rowPick: Control
var _rowRoute: Control # The laps.
var _rowBike: Control
var _optBike: OptionButton
var _btnGear: Button
var _pnlGear: BikeSetupCard
var _pnlCorner: PanelContainer
var _picRoute: MapPicture
var _lblRouteName: Label
var _lblRoute: Label
var _lblKeys: Label
## What is known of the picked map, whether that is more than its name, and of which it is.
var _dicInfo: Dictionary = {}
var _bolKnown: bool = false
var _strInfoOf: String = ""
var _bolLive: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	add_child(_pnlCard)
	var boxCard: VBoxContainer = Ui.fill_card(_pnlCard, FLT_WIDE)
	boxCard.add_theme_constant_override("separation", 12)
	_pnlCard.custom_minimum_size = Vector2(FLT_WIDE, FLT_HIGH) # (Always as high, so that Start stays where it is.)
	_pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	var lblName: Label = Ui.text(str(ProjectSettings.get_setting("application/config/name")), 46)
	lblName.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btnCampaign = Ui.main_button("Campaign", _show_campaign, 56.0)
	_btnCampaign.size_flags_horizontal = Control.SIZE_FILL
	_btnCampaign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btnCampaign.tooltip_text = "A year of racing: win medals to open bikes and rewards"
	boxCard.add_child(Ui.side_by_side([lblName, _btnCampaign]))
	boxCard.add_child(_map_block())

	var grpKinds: ButtonGroup = ButtonGroup.new()
	var arrNames: Array[String] = ["Practice", "Time trial", "Race of %d" % (nodMain.nodRace.arrNames.size() + 1), "Free ride"]
	var arrHelp: Array[String] = ["Laps without end on a closed route", "Alone against the clock", STR_RIVALS, "Anywhere, with every road open"]
	var arrKinds: Array[Control] = []
	for intKind: int in arrNames.size():
		var btnKind: Button = Ui.pick_button(arrNames[intKind], grpKinds, _on_kind.bind(intKind), 48.0)
		btnKind.custom_minimum_size.x = 100.0
		btnKind.tooltip_text = arrHelp[intKind]
		btnKind.add_theme_font_size_override("font_size", 20)
		arrKinds.append(btnKind)
		_arrKinds.append(btnKind)
	var rowKinds: HBoxContainer = Ui.side_by_side(arrKinds)
	rowKinds.add_theme_constant_override("separation", 8)
	boxCard.add_child(rowKinds)

	_optRoute = Ui.choice([], -1, _on_route)
	_optRoute.fit_to_longest_item = false # (Real places have long names.)
	_optRoute.clip_text = true
	_optRoute.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chkBack = Ui.tick("Backwards", GameSettings.bolBack, _on_back)
	_optRoute.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rowPick = _row("Route", Ui.side_by_side([_optRoute, _chkBack]))
	_lblPick = _rowPick.get_child(0) as Label
	boxCard.add_child(_rowPick)
	var arrLaps: Array[String] = []
	for intLaps: int in range(1, RaceEvent.INT_MOST_LAPS + 1):
		arrLaps.append("%d lap%s" % [intLaps, "" if intLaps == 1 else "s"])
	_optLaps = Ui.choice(arrLaps, GameSettings.intLaps - 1, func(intPick: int) -> void:
		GameSettings.intLaps = intPick + 1
		GameSettings.save_settings()
		_show_choices())
	_optLaps.size_flags_horizontal = Control.SIZE_FILL
	_chkStops = Ui.tick("Pit stops", GameSettings.bolStops, func(bolOn: bool) -> void:
		GameSettings.bolStops = bolOn
		GameSettings.save_settings()
		_show_choices())
	_chkStops.tooltip_text = "From %d laps on. A tank of fuel does not last the distance, tyres wear, and so does your patience for the toilet: stop in the bay on the left just past the line" % RaceEvent.INT_STOP_LAPS
	_lblTotal = Ui.text("", 18)
	_lblTotal.add_theme_color_override("font_color", Ui.COL_FAINT)
	_lblTotal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lblTotal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rowRoute = _row("Laps", Ui.side_by_side([_optLaps, _chkStops, _lblTotal]))
	boxCard.add_child(_rowRoute)
	_rowRivals = _row("Rivals", Ui.slider(0.05, GameSettings.fltRivals, func(fltValue: float) -> String: return "%.2f" % fltValue, func(fltValue: float) -> void:
		GameSettings.fltRivals = fltValue
		GameSettings.save_settings()))
	_rowRivals.tooltip_text = "How good they are: 0 slow and careful, 0.5 about as quick as auto, 1 close to the limit"
	boxCard.add_child(_rowRivals)

	_optBike = Ui.bike_choice(GameSettings.intBike, func(intClass: int) -> void:
		GameSettings.intBike = intClass
		GameSettings.save_settings()
		bike_changed.emit()
		_pnlGear.refresh() # Each bike has its own.
		_show_choices())
	_optBike.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btnGear = Ui.button("", func() -> void: _show_gear(not _pnlGear.visible))
	_btnGear.icon = _gear_icon()
	_btnGear.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btnGear.custom_minimum_size.x = 56.0
	_btnGear.size_flags_horizontal = Control.SIZE_FILL
	_btnGear.tooltip_text = "Colours, tuning and riding help of this vehicle"
	_rowBike = _row("Vehicle", Ui.side_by_side([_optBike, _btnGear]))
	boxCard.add_child(_rowBike)
	boxCard.add_child(_row("Time of day", Ui.choice(GameSettings.ARR_TIME_NAMES, GameSettings.intTime, func(intPick: int) -> void:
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
	boxCard.add_child(_row("Season", rowSeason))
	boxCard.add_child(Ui.gap())

	_btnRide = Ui.main_button("", _on_ride, 66.0)
	_btnRide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btnRide.add_theme_font_size_override("font_size", 28)
	boxCard.add_child(_btnRide)
	_lblStart = Ui.words("", 17, Ui.COL_FAINT)
	_lblStart.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boxCard.add_child(_lblStart)
	_btnLook = Ui.button("Look round", func() -> void:
		_pnlGear.settle()
		look_pressed.emit())
	_btnLook.tooltip_text = "Fly over the map with the camera"
	_btnAbout = Ui.button("About", _show_about)
	_btnShare = Ui.button("Friends", _show_share)
	_btnShare.tooltip_text = "Ride with friends live, share your best laps, and race their ghosts"
	var arrButtons: Array[Control] = [_btnLook, _btnShare, Ui.button("Options", _show_options), _btnAbout]
	if not GameSettings.in_browser():
		arrButtons.append(Ui.button("Quit", func() -> void: get_tree().quit()))
	for ctlButton: Control in arrButtons:
		ctlButton.add_theme_font_size_override("font_size", 19)
	var rowButtons: HBoxContainer = Ui.side_by_side(arrButtons)
	rowButtons.add_theme_constant_override("separation", 8)
	boxCard.add_child(rowButtons)
	_make_corner()
	_make_gear()
	_make_cards()
	nodMain.nodLive.changed.connect(_on_live)
	_show_choices()
	_btnRide.grab_focus.call_deferred()
	if bolCampaign:
		_show_campaign.call_deferred()


## A row whose label is narrower than on the other cards.
static func _row(strLabel: String, ctlControl: Control) -> HBoxContainer:
	var boxRow: HBoxContainer = Ui.row(strLabel, ctlControl)
	(boxRow.get_child(0) as Control).custom_minimum_size.x = FLT_LABEL
	return boxRow


## The picked map at the top of the card.
func _map_block() -> Control:
	_picMap = MapPicture.new()
	_picMap.custom_minimum_size = Vector2(140.0, 100.0)
	_picMap.bolNear = true
	_picMap.fltThick = 2.0
	_lblMap = Ui.words("", 25)
	_lblMap.max_lines_visible = 2
	_lblMap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lblSize = Ui.words("", 17, Ui.COL_FAINT)
	var boxWords: VBoxContainer = VBoxContainer.new()
	boxWords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxWords.alignment = BoxContainer.ALIGNMENT_CENTER
	boxWords.add_theme_constant_override("separation", 2)
	boxWords.add_child(_lblMap)
	boxWords.add_child(_lblSize)
	_btnMaps = Ui.button("Change map", _show_maps)
	_btnMaps.tooltip_text = "The maps you have, new ones from the server, and building your own"
	_btnMaps.size_flags_horizontal = Control.SIZE_FILL
	_btnMaps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var boxMap: HBoxContainer = Ui.side_by_side([_picMap, boxWords, _btnMaps])
	boxMap.add_theme_constant_override("separation", 16)
	return Ui.block(boxMap)


## Bottom right: the map with the route, and beside it the keys and whose map data it is.
func _make_corner() -> void:
	_picRoute = MapPicture.new()
	_picRoute.custom_minimum_size = Vector2(FLT_PICTURE - 28.0, 280.0)
	_picRoute.bolNear = true
	_lblRouteName = Ui.words("", 19)
	_lblRoute = Ui.words("", 17, Ui.COL_FAINT)
	var boxCorner: VBoxContainer = VBoxContainer.new()
	boxCorner.add_theme_constant_override("separation", 4)
	for ctlOne: Control in [_picRoute, _lblRouteName, _lblRoute] as Array[Control]:
		boxCorner.add_child(ctlOne)
	_pnlCorner = Ui.block(boxCorner, 14.0)
	_pnlCorner.custom_minimum_size.x = FLT_PICTURE
	add_child(_pnlCorner)
	_pnlCorner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	_pnlCorner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pnlCorner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var lblVersion: Label = Ui.text("Version %s" % ProjectSettings.get_setting("application/config/version"), 13)
	add_child(lblVersion)
	lblVersion.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	_lblKeys = Ui.words("", 15)
	_lblKeys.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_lblKeys.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.6))
	_lblKeys.add_theme_constant_override("outline_size", 5)
	add_child(_lblKeys)
	_lblKeys.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lblKeys.offset_left = FLT_BESIDE
	_lblKeys.offset_right = -FLT_PICTURE - 72.0
	_lblKeys.offset_bottom = -48.0
	_lblKeys.offset_top = 0.0
	_lblKeys.mouse_filter = Control.MOUSE_FILTER_IGNORE


## What the gear by the bike opens, in place of the corner.
func _make_gear() -> void:
	_pnlGear = BikeSetupCard.new()
	_pnlGear.visible = false
	_pnlGear.cbLap = _tuned_lap
	add_child(_pnlGear)
	_pnlGear.offset_left = FLT_BESIDE
	_pnlGear.offset_right = FLT_BESIDE + BikeSetupCard.FLT_WIDE
	_pnlGear.closed.connect(_show_gear.bind(false))
	_pnlGear.painted.connect(func() -> void: bike_painted.emit())
	_pnlGear.help_changed.connect(func() -> void: options_changed.emit())
	_pnlGear.tuned.connect(func() -> void:
		bike_changed.emit()
		_show_choices())


## What the tuning makes of a lap of the picked route, if it is there to be worked out.
func _tuned_lap() -> String:
	if GameSettings.bolFree or nodMain.needs_loading() or nodMain.bolFree or not nodMain.can_ride() or _optRoute.selected < 0:
		return ""
	var objRoute: RoadRoute = _picked_route()
	var strLap: String = "Top speed %.0f mph. A good lap of %s: about %s" % [nodMain.nodBike.fltTopSpeed * ViewHud.FLT_MPH, objRoute.strName, RideStats.time_text(objRoute.fltLapTime)]
	return strLap + (", not counting quicker steering" if BikeSetup.dial(GameSettings.intBike, BikeSetup.INT_STEERING) > 0.0 else "")


static func _gear_icon() -> Texture2D:
	var imgGear: Image = Image.new()
	return ImageTexture.create_from_image(imgGear) if imgGear.load_svg_from_string(STR_GEAR) == OK else null


func _show_gear(bolOn: bool) -> void:
	for ctlUnder: Control in [_pnlCorner, _lblKeys] as Array[Control]:
		ctlUnder.visible = not bolOn
	if bolOn:
		_pnlGear.open()
	else:
		_pnlGear.settle()
		_pnlGear.visible = false
		_btnGear.grab_focus()


## The other cards, which take the place of this one.
func _make_cards() -> void:
	_nodOptions = OptionsMenu.new()
	_nodAbout = AboutMenu.new()
	_nodShare = ShareMenu.new()
	_nodShare.nodMain = nodMain
	_nodMaps = MapsMenu.new()
	_nodMaps.nodServer = nodMain.nodShare.nodServer
	_nodBuild = BuildMenu.new()
	_nodCampaign = CampaignMenu.new()
	_nodCampaign.nodMain = nodMain
	for ctlOther: Control in [_nodOptions, _nodAbout, _nodShare, _nodMaps, _nodBuild, _nodCampaign] as Array[Control]:
		ctlOther.visible = false
		add_child(ctlOther)
	_nodOptions.changed.connect(func() -> void: options_changed.emit())
	_nodOptions.closed.connect(_hide_options)
	_nodAbout.closed.connect(_hide.bind(_nodAbout))
	_nodShare.closed.connect(_hide.bind(_nodShare))
	_nodMaps.closed.connect(_hide.bind(_nodMaps))
	_nodCampaign.closed.connect(_hide.bind(_nodCampaign))
	_nodCampaign.start_pressed.connect(func() -> void: campaign_pressed.emit())
	_nodMaps.used.connect(_use_map)
	_nodMaps.build_pressed.connect(func() -> void:
		_nodMaps.leave()
		_nodBuild.open())
	_nodBuild.closed.connect(func(intSeed: int) -> void:
		if intSeed > 0:
			_nodMaps.open("", intSeed)
		else:
			_nodMaps.open(GameSettings.strPlace, GameSettings.intSeed, _optRoute.selected))


# ---------------------------------------------------------------- choosing

## What was picked on the maps card. Nothing is loaded until Start.
func _use_map(strFile: String, intSeed: int, intRoute: int) -> void:
	GameSettings.strPlace = strFile
	if strFile.is_empty():
		GameSettings.intSeed = intSeed
	if intRoute >= 0 and not GameSettings.has_named_routes():
		GameSettings.intRoute = intRoute # (All islands have the same ones.)
	elif intRoute >= 0:
		var dicPicked: Dictionary = MapInfo.of_place(strFile) if not strFile.is_empty() else MapInfo.of_island(intSeed)
		if dicPicked.is_empty() and strFile.is_empty(): # A lake that nobody has made yet.
			dicPicked = MapInfo.bare_island(intSeed)
		if not dicPicked.is_empty() and intRoute < (dicPicked.routes as Array).size():
			GameSettings.strPlaceRoute = str(dicPicked.routes[intRoute].name)
	GameSettings.save_settings()
	_strInfoOf = "" # (It may be a new file of the same name.)
	_hide(_nodMaps)
	_show_choices()
	if not nodMain.needs_loading():
		free_changed.emit() # (With the route.)


func _on_kind(intKind: int) -> void:
	var bolWas: bool = GameSettings.bolFree
	GameSettings.bolFree = intKind == _arrKinds.size() - 1
	if not GameSettings.bolFree:
		GameSettings.intEvent = intKind
	GameSettings.save_settings()
	if GameSettings.bolFree != bolWas:
		free_changed.emit()
	_show_choices()


func _on_route(intPick: int) -> void:
	if not GameSettings.has_named_routes():
		GameSettings.intRoute = intPick
	else:
		GameSettings.strPlaceRoute = str(_arrRoutes[intPick].name)
	GameSettings.save_settings()
	_show_choices()
	if not nodMain.needs_loading():
		route_changed.emit()


func _on_back(bolOn: bool) -> void:
	GameSettings.bolBack = bolOn
	GameSettings.save_settings()
	if not nodMain.needs_loading():
		route_changed.emit()
	_show_choices()


## What kind of ride on a route is picked, if any.
static func event() -> RaceEvent.Kind:
	return GameSettings.intEvent as RaceEvent.Kind if not GameSettings.bolFree else RaceEvent.Kind.PRACTICE


# ---------------------------------------------------------------- showing it

## Main calls this too, when more is known of the loaded map.
func refresh() -> void:
	_strInfoOf = ""
	_show_choices()


func _look_up() -> void:
	var strWanted: String = "%s %d" % [GameSettings.strPlace, GameSettings.intSeed]
	if _strInfoOf == strWanted:
		return
	_strInfoOf = strWanted
	var bolIsland: bool = GameSettings.strPlace.is_empty()
	_dicInfo = MapInfo.of_island(GameSettings.intSeed) if bolIsland else MapInfo.of_place(GameSettings.strPlace)
	_bolKnown = not _dicInfo.is_empty()
	if not _bolKnown:
		_dicInfo = MapInfo.bare_island(GameSettings.intSeed) if bolIsland else MapInfo.bare_place(GameSettings.strPlace)


func _show_choices() -> void:
	_bolLive = nodMain.nodLive.is_on()
	_look_up()
	var bolLoad: bool = nodMain.needs_loading()
	var bolIsland: bool = GameSettings.strPlace.is_empty()
	var bolFault: bool = not bolLoad and not bolIsland and nodMain.get_place() == null
	_list_routes(bolLoad)
	# (A map with nothing to ride on is only flown over.)
	var bolRide: bool = not bolFault and (not _arrRoutes.is_empty() if not bolLoad else bolIsland or not _arrRoutes.is_empty() or bool(_dicInfo.free) or not _bolKnown)
	var bolCanFree: bool = bool(_dicInfo.free)

	_lblMap.text = str(_dicInfo.title)
	_lblSize.text = ", ".join([MapInfo.count_text(_dicInfo).capitalize() if (_dicInfo.routes as Array).is_empty() else MapInfo.count_text(_dicInfo), MapInfo.size_text(_dicInfo)].filter(func(strPart: String) -> bool: return not strPart.is_empty()))
	for intKind: int in _arrKinds.size():
		_arrKinds[intKind].set_pressed_no_signal(intKind == (GameSettings.intEvent if not GameSettings.bolFree else _arrKinds.size() - 1))
		_arrKinds[intKind].disabled = not bolRide and not (intKind == _arrKinds.size() - 1 and bolCanFree)
	_lblPick.text = "Start" if GameSettings.bolFree else "Route"
	var arrLoaded: Array[RoadRoute] = []
	if not bolLoad and nodMain.has_routes():
		arrLoaded = nodMain.get_net().arrRoutes
	_chkBack.visible = not GameSettings.bolFree
	_chkBack.disabled = not arrLoaded.is_empty() and _optRoute.selected >= 0 and arrLoaded[posmod(_optRoute.selected, arrLoaded.size())].objBack == null
	_chkBack.set_pressed_no_signal(GameSettings.bolBack and not _chkBack.disabled)
	_chkBack.tooltip_text = "Round the route the other way" if not _chkBack.disabled else "Not here: it would turn across a dual carriageway"
	_rowPick.visible = bolRide and not _arrRoutes.is_empty()
	_rowRoute.visible = bolRide and event() != RaceEvent.Kind.PRACTICE
	_chkStops.visible = RaceEvent.can_stop(GameSettings.intLaps, GameSettings.intBike)
	_rowRivals.visible = bolRide and event() == RaceEvent.Kind.RACE and not nodMain.nodLive.is_on()
	_arrKinds[RaceEvent.Kind.RACE].text = "Race of %d" % (nodMain.nodRace.arrNames.size() + 1) if not nodMain.nodLive.is_on() else "Race friends"
	_arrKinds[RaceEvent.Kind.RACE].tooltip_text = STR_RIVALS if not nodMain.nodLive.is_on() else "Against the friends in your ride, from one grid"
	_rowBike.visible = bolRide
	Ui.show_locks(_optBike)
	_btnLook.visible = bolRide

	var strTitle: String = str(_dicInfo.title)
	_btnRide.text = (["Ride", "Start the time trial", "Start the race" if not nodMain.nodLive.is_on() else "To the grid"][event()] if not GameSettings.bolFree else "Ride freely") if bolRide else "Fly over %s" % strTitle
	_btnRide.disabled = bolFault
	_btnLook.disabled = bolFault
	_lblStart.text = "%s could not be loaded: %s." % [strTitle, nodMain.strPlaceFault] if bolFault else "%s first, then starts by itself" % _what_loads() if bolLoad else "Already loaded: starts straight away"
	_show_route(bolLoad, bolRide, bolCanFree)
	var arrLines: Array[String] = [_riding_keys() if bolRide else "W A S D and Q E fly, right mouse or Tab looks round, 1 to 9 are viewpoints."]
	if not bolIsland and not bolFault:
		arrLines.append(MapsMenu.STR_CREDIT)
	_lblKeys.text = "\n\n".join(arrLines)
	_pnlGear.show_lap()


## The route's own lines: how far, and once it is loaded how long a lap takes and what there is to beat.
func _show_route(bolLoad: bool, bolRide: bool, bolCanFree: bool) -> void:
	var intPicked: int = _optRoute.selected if bolRide else -1
	var fltMiles: float = float(_arrRoutes[intPicked].miles) if intPicked >= 0 else 0.0
	_lblTotal.text = "%.1f miles in all" % (fltMiles * float(GameSettings.intLaps)) if fltMiles > 0.0 else ""
	var intShown: int = -1
	if intPicked >= 0:
		intShown = -1 if GameSettings.bolFree else _shown_as(str(_arrRoutes[intPicked].name))
	var bolBack: bool = not GameSettings.bolFree and not _chkBack.disabled and GameSettings.bolBack
	_picMap.show_map(_dicInfo, intShown)
	_picRoute.enmArrows = MapPicture.Arrows.NONE if GameSettings.bolFree else MapPicture.Arrows.BACK if bolBack else MapPicture.Arrows.ALONG
	_picRoute.show_map(_dicInfo, intShown)
	_lblRouteName.text = str(_dicInfo.title) if intPicked < 0 else str(_arrRoutes[intPicked].name) if not GameSettings.bolFree else "From %s" % _arrRoutes[intPicked].name
	if bolBack and intPicked >= 0:
		_lblRouteName.text += RoadRoute.STR_BACK
	_lblRoute.visible = bolRide
	if GameSettings.bolFree:
		_lblRoute.text = STR_FREE if bolCanFree or GameSettings.strPlace.is_empty() else STR_OLD_MAP if not _is_city() else STR_ROUTES_ONLY
	elif not bolLoad and nodMain.can_ride() and not nodMain.bolFree and intPicked >= 0:
		_lblRoute.text = _about(_picked_route())
	else:
		_lblRoute.text = "%.1f miles a lap" % fltMiles if fltMiles > 0.0 else "Its length shows once the map is made"


## The picked route of the loaded map, the way round it is picked, with its lap time for the chosen bike.
func _picked_route() -> RoadRoute:
	var objNet: RoadNet = nodMain.get_net()
	var objRoute: RoadRoute = objNet.arrRoutes[posmod(_optRoute.selected, objNet.arrRoutes.size())]
	if GameSettings.bolBack and objRoute.objBack != null:
		objRoute = objRoute.objBack
	objRoute.use_pace(objNet.objPace)
	return objRoute


## Which of the map's routes has this name, or -1.
func _shown_as(strName: String) -> int:
	var arrInfo: Array[Dictionary] = _dicInfo.routes
	return arrInfo.find_custom(func(dicRoute: Dictionary) -> bool: return str(dicRoute.name) == strName)


## Racing friends or the computer riders goes by whether one is in a ride.
func _on_live() -> void:
	if _bolLive != nodMain.nodLive.is_on():
		_show_choices()


func _is_city() -> bool:
	return nodMain.get_place() != null and not nodMain.get_place().strLook.is_empty() and not nodMain.needs_loading()


## The routes, or on a free ride the places to start: of the map that is loaded, or as far as they are known of another one.
func _list_routes(bolLoad: bool) -> void:
	_arrRoutes.clear()
	var bolIsland: bool = GameSettings.strPlace.is_empty()
	if not bolLoad:
		if nodMain.can_ride() and nodMain.get_place() != null or bolIsland:
			var arrNames: Array[String] = nodMain.route_names()
			for intRoute: int in arrNames.size():
				_arrRoutes.append({"name": arrNames[intRoute], "miles": nodMain.get_net().arrRoutes[intRoute].length() / ViewHud.FLT_MILE if not GameSettings.bolFree and not nodMain.bolFree else 0.0})
	else:
		for dicRoute: Dictionary in _dicInfo.routes:
			_arrRoutes.append({"name": str(dicRoute.name), "miles": float(dicRoute.miles) if not GameSettings.bolFree else 0.0})
	var intPicked: int = GameSettings.intRoute if not GameSettings.has_named_routes() else maxi(_arrRoutes.find_custom(func(dicRoute: Dictionary) -> bool: return str(dicRoute.name) == GameSettings.strPlaceRoute), 0)
	_optRoute.clear()
	for dicRoute: Dictionary in _arrRoutes:
		_optRoute.add_item(MapDetails.route_text(dicRoute))
	_optRoute.selected = intPicked if intPicked < _arrRoutes.size() else -1


## What Start has to load before the ride, in a few words.
func _what_loads() -> String:
	var strTitle: String = str(_dicInfo.title)
	var objPlace: PlaceMap = nodMain.get_place()
	if GameSettings.strPlace.is_empty():
		if objPlace != null or nodMain.nodTerrain.settings.seed != GameSettings.intSeed or not nodMain.strPlacePath.is_empty():
			return "%s %s" % ["Loads" if IslandBuilder.is_made(GameSettings.intSeed) else "Makes", strTitle]
	elif nodMain.strPlacePath.get_file() != GameSettings.strPlace:
		return "Loads %s" % strTitle
	if nodMain.enmSeason != GameSettings.season():
		return "Loads %s" % Seasons.ARR_NAMES[GameSettings.season()].to_lower()
	if objPlace != null and objPlace.bolHasStreets and GameSettings.bolFree != nodMain.bolFree:
		return "Loads every street" if GameSettings.bolFree else "Loads the routes"
	return "Loads %s" % ("the new tree distance" if nodMain.is_same_land() else strTitle)


## In an event: all its laps together, and what there is to beat.
func _about(objRoute: RoadRoute) -> String:
	if event() == RaceEvent.Kind.PRACTICE:
		return "%.1f miles, about %s a lap" % [objRoute.length() / ViewHud.FLT_MILE, ViewHud.clock(objRoute.fltLapTime)]
	var strAll: String = "%.1f miles, about %s in all" % [objRoute.length() * float(GameSettings.intLaps) / ViewHud.FLT_MILE, ViewHud.clock(objRoute.fltLapTime * float(GameSettings.intLaps))]
	var strKind: String = RaceRecords.name_for(GameSettings.intBike as MotorbikeController.Class, nodMain.nodWeather.grip() < RoadBike.FLT_WET_LAP, GameSettings.intLaps, GameSettings.bolStops and RaceEvent.can_stop(GameSettings.intLaps, GameSettings.intBike) and objRoute.objPit != null)
	if event() == RaceEvent.Kind.TRIAL:
		var objBest: RaceRecords.Trial = nodMain.nodRace.objRecords.trial(objRoute.strName, strKind)
		return strAll + ("\nBest %s" % RideStats.time_text(objBest.fltTotal) if is_finite(objBest.fltTotal) else "")
	var objRaces: RaceRecords.Races = nodMain.nodRace.objRecords.races(objRoute.strName, strKind)
	return strAll + ("\nWon %d of %d" % [objRaces.wins(), objRaces.finished()] if objRaces.finished() > 0 else "")


static func _riding_keys() -> String:
	if GameSettings.touch_shown():
		return "Riding: hold the left or right half of the screen to lean or steer, further out for more. Up arrow: accelerate. Down arrow: brakes."
	return "Riding: W throttle, S brakes, A and D lean or steer, C rider's view, Esc pause.\nGamepad: triggers, left stick, Y, Start."


func _on_ride() -> void:
	_pnlGear.settle()
	GameSettings.save_settings()
	ride_pressed.emit()


# ---------------------------------------------------------------- the other cards

## The options, Friends, the maps or the About page are up, in place of the title card.
func in_card() -> bool:
	return _nodOptions.visible or _nodAbout.visible or _nodShare.visible or _nodMaps.visible or _nodBuild.visible or _nodCampaign.visible


func _show_own(bolOn: bool) -> void:
	for ctlOwn: Control in [_pnlCard, _pnlCorner, _lblKeys] as Array[Control]:
		ctlOwn.visible = bolOn
	_pnlGear.settle()
	_pnlGear.visible = false


func _hide(ctlOther: Control) -> void:
	ctlOther.visible = false
	_show_own(true)
	({_nodAbout: _btnAbout, _nodShare: _btnShare, _nodCampaign: _btnCampaign}.get(ctlOther, _btnRide) as Button).grab_focus()


func _show_share() -> void:
	_show_own(false)
	_nodShare.open()


func _show_campaign() -> void:
	_show_own(false)
	_nodCampaign.open()


func _show_maps() -> void:
	_show_own(false)
	_nodMaps.open(GameSettings.strPlace, GameSettings.intSeed, _shown_as(str(_arrRoutes[_optRoute.selected].name)) if _optRoute.selected >= 0 else -1)


func _show_about() -> void:
	_show_own(false)
	_nodAbout.open()


func _show_options() -> void:
	_show_own(false)
	_nodOptions.open()


func _hide_options() -> void:
	_hide(_nodOptions)
	if not Campaign.is_open(GameSettings.intBike): # (It was only there while every vehicle was.)
		Campaign.mind_locks()
		_optBike.select(GameSettings.ARR_BIKE_ORDER.find(GameSettings.intBike))
		GameSettings.save_settings()
		bike_changed.emit()
	_pnlGear.refresh()
	_show_choices()


func _unhandled_input(evInput: InputEvent) -> void:
	if not evInput.is_action_pressed("ui_cancel"):
		return
	if not in_card():
		if _pnlGear.visible:
			get_viewport().set_input_as_handled()
			_show_gear(false)
		return
	get_viewport().set_input_as_handled()
	if _nodMaps.visible:
		_nodMaps.close()
	elif _nodBuild.visible:
		_nodBuild.close()
	elif _nodOptions.visible:
		_hide_options()
	elif _nodAbout.visible:
		_hide(_nodAbout)
	elif _nodCampaign.visible:
		_nodCampaign.close()
	else:
		_hide(_nodShare)
