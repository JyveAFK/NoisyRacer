class_name CampaignMenu
extends PanelContainer
## The campaign's card: on the left the year with its seasons, the events of each bike with their medals, and the season's final with
## the average that opens it; on the right the picked event, where the player picks a route for it, and Start.
##
## Drop it in: the title menu makes one, sets nodMain, calls open() and listens for `closed` and `start_pressed`. Campaign has the rules
## and the player's progress; this only shows them.

signal closed
## The picked event is in GameSettings now (Campaign.begin()).
signal start_pressed

## In the order of Campaign.Medal.
const COL_MEDALS: Array[Color] = [Color(0.36, 0.45, 0.41), Color(0.8, 0.5, 0.28), Color(0.8, 0.84, 0.88), Color(1.0, 0.8, 0.25)]
const FLT_LEFT: float = 780.0
const FLT_NAME: float = 190.0

static var _dicIcons: Dictionary[String, Texture2D] = {}

var nodMain: Main

var _btnClose: Button
var _lblHeading: Label
var _boxEvents: VBoxContainer
var _arrButtons: Array[Button] = []
var _arrEvents: Array[Campaign.Event] = []
var _objPicked: Campaign.Event = null
var _boxRight: VBoxContainer
var _optRoute: OptionButton
var _chkBack: CheckButton
var _picRoute: MapPicture
var _lblRoute: Label
var _btnStart: Button
var _dicInfo: Dictionary = {}
var _arrRoutes: Array[int] = []
## What was last picked for each event: [route, backwards].
static var _dicPicked: Dictionary[String, Array] = {}
## The class for the final (MotorbikeController.Class), or -1 for the last one that is open.
static var _intFinalBike: int = -1
## Worked out already: "class route way round" -> seconds a lap.
var _dicLaps: Dictionary[String, float] = {}
## What each bike can do, by its class.
var _dicPaces: Dictionary[int, RoadRoute.Pace] = {}


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, MapsMenu.VC2_CARD.x)
	custom_minimum_size = MapsMenu.VC2_CARD
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	_btnClose = Ui.button("Close", close)
	var boxHeading: HBoxContainer = MapsMenu.heading("", _btnClose)
	_lblHeading = boxHeading.get_child(0) as Label
	boxCard.add_child(boxHeading)
	_boxEvents = VBoxContainer.new()
	_boxEvents.custom_minimum_size.x = FLT_LEFT
	_boxEvents.add_theme_constant_override("separation", 10)
	_boxRight = VBoxContainer.new()
	_boxRight.add_theme_constant_override("separation", 12)
	var pnlRight: PanelContainer = Ui.block(_boxRight, 22.0)
	pnlRight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var boxBoth: HBoxContainer = Ui.side_by_side([_boxEvents, pnlRight])
	boxBoth.add_theme_constant_override("separation", 28)
	boxBoth.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boxCard.add_child(boxBoth)


## Shows the card with the next event to ride picked.
func open() -> void:
	visible = true
	_dicLaps.clear()
	_dicPaces.clear()
	_dicInfo = MapInfo.of_island(Campaign.island())
	if _dicInfo.is_empty():
		_dicInfo = MapInfo.bare_island(Campaign.island())
	_lblHeading.text = "%s %s %s" % [Seasons.ARR_NAMES[Campaign.intSeason], "by" if LandStyle.is_lake(Campaign.island()) else "on", _island_name()]
	_objPicked = _next_event()
	_list()
	_focus_picked.call_deferred()


func close() -> void:
	visible = false
	closed.emit()


## "the Isle of Merrin", but "Fennoway".
static func _island_name() -> String:
	var strName: String = IslandList.title_of(Campaign.island())
	return "the %s" % strName if strName.begins_with("Isle of ") else strName


## The first that does not count yet on a bike that is open, else the final.
func _next_event() -> Campaign.Event:
	for intBike: int in Campaign.ARR_BIKES.size():
		if Campaign.has_bike(intBike):
			for objOne: Campaign.Event in Campaign.events_of(intBike):
				if not Campaign.result(objOne).counts():
					return objOne
	if Campaign.final_open():
		return _final()
	# To lift the average: the one with the least.
	var objLeast: Campaign.Event = null
	for objOne: Campaign.Event in Campaign.events():
		if objLeast == null or Campaign.result(objOne).enmMedal < Campaign.result(objLeast).enmMedal:
			objLeast = objOne
	return objLeast


## On the bike that was last picked for it, or the first one, which has the most riding help.
static func _final() -> Campaign.Event:
	return Campaign.final_on(_intFinalBike if _intFinalBike >= 0 else int(Campaign.ARR_BIKES[0]))


# ---------------------------------------------------------------- the left

func _list() -> void:
	for ctlOld: Node in _boxEvents.get_children():
		_boxEvents.remove_child(ctlOld)
		ctlOld.queue_free()
	_arrButtons.clear()
	_arrEvents.clear()
	_boxEvents.add_child(_year())
	var grpEvents: ButtonGroup = ButtonGroup.new()
	for intBike: int in Campaign.ARR_BIKES.size():
		var bolOpen: bool = Campaign.has_bike(intBike)
		var boxName: VBoxContainer = VBoxContainer.new()
		boxName.custom_minimum_size.x = FLT_NAME
		boxName.alignment = BoxContainer.ALIGNMENT_CENTER
		boxName.add_theme_constant_override("separation", 0)
		boxName.add_child(Ui.text(MotorbikeController.ARR_CLASS_NAMES[Campaign.ARR_BIKES[intBike]], 24))
		var lblHelp: Label = Ui.text("Help up to %.2f" % Campaign.usual_help(Campaign.ARR_BIKES[intBike]) if bolOpen else "Needs a %s medal" % MotorbikeController.ARR_CLASS_NAMES[Campaign.ARR_BIKES[intBike - 1]], 15)
		lblHelp.add_theme_color_override("font_color", Ui.COL_FAINT)
		boxName.add_child(lblHelp)
		var arrRow: Array[Control] = [boxName]
		for objOne: Campaign.Event in Campaign.events_of(intBike):
			arrRow.append(_event_button(objOne, grpEvents, bolOpen, _state_of(objOne) if bolOpen else "Closed"))
		var pnlRow: PanelContainer = Ui.block(Ui.side_by_side(arrRow), 10.0)
		pnlRow.modulate.a = 1.0 if bolOpen else 0.8
		_boxEvents.add_child(pnlRow)
	_boxEvents.add_child(_final_block(grpEvents))
	_boxEvents.add_child(Ui.gap())
	_boxEvents.add_child(Ui.words("Any medal counts. Every event can be ridden again, and your best medal stays.", 17, Ui.COL_FAINT))
	_show_event()


## The seasons in a row, this one bright.
func _year() -> Control:
	var arrParts: Array[Control] = []
	for strName: String in Seasons.ARR_NAMES + (["Championship"] as Array[String]):
		var bolNow: bool = strName == Seasons.ARR_NAMES[Campaign.intSeason]
		var lblPart: Label = Ui.title(strName, 18)
		lblPart.add_theme_color_override("font_color", Ui.COL_DARK if bolNow else Ui.COL_FAINT)
		var pnlPart: PanelContainer = Ui.block(lblPart, 6.0)
		pnlPart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bolNow:
			(pnlPart.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Ui.COL_EDGE
		else:
			pnlPart.modulate.a = 0.6
			pnlPart.tooltip_text = "Not in the game yet"
		arrParts.append(pnlPart)
	return Ui.side_by_side(arrParts)


func _event_button(objEvent: Campaign.Event, grpEvents: ButtonGroup, bolOpen: bool, strBelow: String) -> Button:
	var btnEvent: Button = Ui.pick_button("%s\n%s" % [objEvent.title(), strBelow], grpEvents, _pick.bind(objEvent), 74.0)
	btnEvent.icon = medal_icon(Campaign.result(objEvent).enmMedal, 40)
	btnEvent.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btnEvent.add_theme_font_size_override("font_size", 17)
	btnEvent.add_theme_constant_override("h_separation", 12)
	btnEvent.add_theme_constant_override("line_spacing", 0)
	btnEvent.disabled = not bolOpen
	btnEvent.set_pressed_no_signal(_objPicked.strKey == objEvent.strKey)
	_arrButtons.append(btnEvent)
	_arrEvents.append(objEvent)
	return btnEvent


## What was done in it so far.
static func _state_of(objEvent: Campaign.Event) -> String:
	var objHad: Campaign.Result = Campaign.result(objEvent)
	if objHad.enmMedal == Campaign.Medal.NONE and objHad.intPlace == 0:
		return "Not ridden yet" if objHad.intTries == 0 else "%d tr%s so far" % [objHad.intTries, "y" if objHad.intTries == 1 else "ies"]
	var strRoute: String = Campaign.route_names()[objHad.intRoute].trim_suffix(" lap") if objHad.intRoute >= 0 else ""
	return "%s, %s" % [RaceHud.place_text(objHad.intPlace) if objHad.intPlace > 0 else RideStats.time_text(objHad.fltTime), strRoute]


## The final, and how far the average is.
func _final_block(grpEvents: ButtonGroup) -> Control:
	var bolOpen: bool = Campaign.final_open()
	var intCount: int = 0
	var arrAll: Array[Campaign.Event] = Campaign.events()
	for objOne: Campaign.Event in arrAll:
		intCount += 1 if Campaign.result(objOne).counts() else 0
	var strAll: String = "%d of %d events count" % [intCount, arrAll.size()]
	var strAverage: String = "Average %.2f, the final needs %.2f" % [Campaign.average(), Campaign.needed()]
	var boxWords: VBoxContainer = VBoxContainer.new()
	boxWords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxWords.alignment = BoxContainer.ALIGNMENT_CENTER
	boxWords.add_theme_constant_override("separation", 0)
	boxWords.add_child(Ui.words("%s is done" % Seasons.ARR_NAMES[Campaign.intSeason] if Campaign.is_season_done() else strAll, 20))
	boxWords.add_child(Ui.words(strAverage if not Campaign.is_season_done() else "The next season is not in the game yet. Your medals are kept for it.", 17, Ui.COL_FAINT))
	boxWords.add_child(Ui.words("Gold is 3, silver 2 and bronze 1", 15, Ui.COL_FAINT))
	var objFinal: Campaign.Event = _final()
	var btnFinal: Button = _event_button(objFinal, grpEvents, bolOpen, _state_of(objFinal) if bolOpen else "Every event, and the average")
	return Ui.block(Ui.side_by_side([boxWords, btnFinal]), 10.0)


func _pick(objEvent: Campaign.Event) -> void:
	_objPicked = objEvent
	_show_event()


func _focus_picked() -> void:
	for intOne: int in _arrEvents.size():
		if _arrEvents[intOne].strKey == _objPicked.strKey and not _arrButtons[intOne].disabled:
			_arrButtons[intOne].grab_focus()
			return
	_btnClose.grab_focus()


# ---------------------------------------------------------------- the right

func _show_event() -> void:
	for ctlOld: Node in _boxRight.get_children():
		_boxRight.remove_child(ctlOld)
		ctlOld.queue_free()
	var strBike: String = MotorbikeController.ARR_CLASS_NAMES[_objPicked.intClass]
	_boxRight.add_child(Ui.words(_objPicked.title() if _objPicked.bolFinal else "%s on the %s" % [_objPicked.title(), strBike.to_lower()], 29))
	_boxRight.add_child(Ui.words(_about_event(), 18, Ui.COL_FAINT))
	if _objPicked.bolFinal:
		_boxRight.add_child(Ui.row("Bike", _final_bikes()))
	_arrRoutes = Campaign.routes_for(_objPicked)
	var arrNames: Array[String] = []
	for intRoute: int in _arrRoutes:
		var arrInfo: Array[Dictionary] = _dicInfo.routes
		var intKnown: int = arrInfo.find_custom(func(dicRoute: Dictionary) -> bool: return str(dicRoute.name) == Campaign.route_names()[intRoute])
		arrNames.append(MapDetails.route_text(arrInfo[intKnown]) if intKnown >= 0 else Campaign.route_names()[intRoute])
	_optRoute = Ui.choice(arrNames, maxi(_arrRoutes.find(_picked_route()), 0), func(intPick: int) -> void: _choose(_arrRoutes[intPick], _picked_back()))
	_optRoute.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_optRoute.disabled = _arrRoutes.size() < 2
	_chkBack = Ui.tick("Backwards", _picked_back(), func(bolOn: bool) -> void: _choose(_picked_route(), bolOn))
	_chkBack.visible = not _objPicked.bolFinal
	_boxRight.add_child(Ui.row("Route", Ui.side_by_side([_optRoute, _chkBack])))
	(_boxRight.get_child(-1).get_child(0) as Control).custom_minimum_size.x = 80.0
	_picRoute = MapPicture.new()
	_picRoute.custom_minimum_size = Vector2(0.0, 240.0)
	_picRoute.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picRoute.bolNear = true
	_boxRight.add_child(_picRoute)
	_lblRoute = Ui.words("", 18)
	_boxRight.add_child(_lblRoute)
	_btnStart = Ui.main_button("", _start, 62.0)
	_boxRight.add_child(_btnStart)
	_show_route()


func _about_event() -> String:
	var arrLines: Array[String] = []
	if _objPicked.bolFinal:
		arrLines.append("%d laps in the evening against %s. Finish it in any place, and the season is done." % [Campaign.laps_of(_objPicked), _rivals()])
	elif _objPicked.enmKind == RaceEvent.Kind.RACE:
		arrLines.append("Against %s. First is gold, second silver, third bronze." % _rivals())
	else:
		arrLines.append("Alone against the clock.")
	var fltExtra: float = Campaign.extra_help(_objPicked)
	if fltExtra > 0.0:
		arrLines.append("Riding help up to %.2f this time, which is %.2f more. With more than %.2f in use it is a bronze at best." % [Campaign.most_help(_objPicked), fltExtra, Campaign.usual_help(_objPicked.intClass)])
	else:
		arrLines.append("Riding help up to %.2f." % Campaign.most_help(_objPicked))
	return "\n".join(arrLines)


func _rivals() -> String:
	var arrNames: Array[String] = nodMain.nodRace.arrNames
	return arrNames[0] if arrNames.size() == 1 else "%s and %s" % [", ".join(arrNames.slice(0, -1)), arrNames[-1]]


func _final_bikes() -> OptionButton:
	var arrClasses: Array[int] = []
	var arrNames: Array[String] = []
	for intBike: int in Campaign.ARR_BIKES.size():
		if Campaign.has_bike(intBike):
			arrClasses.append(Campaign.ARR_BIKES[intBike])
			arrNames.append(MotorbikeController.ARR_CLASS_NAMES[Campaign.ARR_BIKES[intBike]])
	return Ui.choice(arrNames, arrClasses.find(_objPicked.intClass), func(intPick: int) -> void:
		_intFinalBike = arrClasses[intPick]
		_objPicked = _final()
		_show_event.call_deferred())


## What was picked for this event before, or the route its medal was won on, or the first there is.
func _picked_route() -> int:
	if _dicPicked.has(_objPicked.strKey) and _arrRoutes.has(int(_dicPicked[_objPicked.strKey][0])):
		return int(_dicPicked[_objPicked.strKey][0])
	var intWas: int = Campaign.result(_objPicked).intRoute
	return intWas if _arrRoutes.has(intWas) else _arrRoutes[0]


func _picked_back() -> bool:
	return bool(_dicPicked[_objPicked.strKey][1]) if _dicPicked.has(_objPicked.strKey) else Campaign.result(_objPicked).bolBack


func _choose(intRoute: int, bolBack: bool) -> void:
	_dicPicked[_objPicked.strKey] = [intRoute, bolBack]
	_show_route()


func _show_route() -> void:
	var intRoute: int = _picked_route()
	var bolBack: bool = _picked_back()
	var strName: String = Campaign.route_names()[intRoute]
	var arrInfo: Array[Dictionary] = _dicInfo.routes
	_picRoute.enmArrows = MapPicture.Arrows.BACK if bolBack else MapPicture.Arrows.ALONG
	_picRoute.show_map(_dicInfo, arrInfo.find_custom(func(dicRoute: Dictionary) -> bool: return str(dicRoute.name) == strName))
	var arrLines: Array[String] = []
	var fltLap: float = _lap_time(intRoute, bolBack)
	if _objPicked.enmKind == RaceEvent.Kind.TRIAL and fltLap > 0.0:
		var fltTimes: PackedFloat32Array = Campaign.medal_times(fltLap, Campaign.laps_of(_objPicked), false)
		arrLines.append("Gold %s, silver %s, bronze %s" % [RideStats.time_text(fltTimes[0]), RideStats.time_text(fltTimes[1]), RideStats.time_text(fltTimes[2])])
		arrLines.append("On a wet road there is more time")
	elif fltLap > 0.0:
		arrLines.append("About %s in all" % ViewHud.clock(fltLap * float(Campaign.laps_of(_objPicked))))
	else:
		arrLines.append("The times show once the %s is loaded" % ("lake" if LandStyle.is_lake(Campaign.island()) else "island") if _objPicked.enmKind == RaceEvent.Kind.TRIAL else "%d lap%s" % [Campaign.laps_of(_objPicked), "" if Campaign.laps_of(_objPicked) == 1 else "s"])
	_lblRoute.text = "\n".join(arrLines)
	var bolLive: bool = nodMain.nodLive.is_on()
	_btnStart.text = "Leave your friends' ride first" if bolLive else "Start the final" if _objPicked.bolFinal else "Start the %s" % _objPicked.title().to_lower()
	_btnStart.disabled = bolLive


## How long RoadRoute says a lap takes on this bike as the player tuned it, or 0 if the island is not the one that is loaded.
func _lap_time(intRoute: int, bolBack: bool) -> float:
	if nodMain.get_place() != null or nodMain.nodTerrain.settings.seed != Campaign.island() or not nodMain.has_routes():
		return 0.0
	var strKey: String = "%d %d %s" % [_objPicked.intClass, intRoute, bolBack]
	if not _dicLaps.has(strKey):
		var objRoute: RoadRoute = nodMain.get_net().arrRoutes[intRoute]
		_dicLaps[strKey] = (objRoute.objBack if bolBack and objRoute.objBack != null else objRoute).ridden_by(_pace(_objPicked.intClass)).fltLapTime
	return _dicLaps[strKey]


## What a bike can do, asked of the player's own: it is that one for a moment.
func _pace(intClass: int) -> RoadRoute.Pace:
	if not _dicPaces.has(intClass):
		var enmWas: MotorbikeController.Class = nodMain.nodBike.enmClass
		BikeSetup.put_on(nodMain.nodBike, intClass as MotorbikeController.Class)
		_dicPaces[intClass] = nodMain.nodBike.pace()
		BikeSetup.put_on(nodMain.nodBike, enmWas)
	return _dicPaces[intClass]


func _start() -> void:
	Campaign.begin(_objPicked, _picked_route(), _picked_back())
	start_pressed.emit()


# ---------------------------------------------------------------- the medals

## A medal on its ribbon, or an empty ring for none.
static func medal_icon(enmMedal: Campaign.Medal, intSize: int) -> Texture2D:
	var strKey: String = "%d %d" % [enmMedal, intSize]
	if not _dicIcons.has(strKey):
		var strColour: String = COL_MEDALS[enmMedal].to_html(false)
		var strShape: String = "<circle cx='12' cy='15' r='6.2' fill='none' stroke='#%s' stroke-width='1.4' stroke-dasharray='2.4 1.6'/>" % strColour
		if enmMedal != Campaign.Medal.NONE:
			strShape = "<path d='M7 1h4l2 7-3 2z' fill='#b5202a'/><path d='M17 1h-4l-2 7 3 2z' fill='#1f4f8f'/><circle cx='12' cy='15.5' r='7' fill='#%s'/><circle cx='12' cy='15.5' r='4.9' fill='none' stroke='#%s' stroke-width='1.1'/>" % [strColour, COL_MEDALS[enmMedal].darkened(0.35).to_html(false)]
		var imgMedal: Image = Image.new()
		var intError: Error = imgMedal.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24'>%s</svg>" % strShape, float(intSize) / 24.0)
		_dicIcons[strKey] = ImageTexture.create_from_image(imgMedal) if intError == OK else null
	return _dicIcons[strKey]
