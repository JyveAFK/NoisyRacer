extends SceneTree
## Checks the campaign: the islands' names, the medals, which event opens what, extra riding help, the average for the final, what is
## saved, and that the player's own choices are left alone; then from the title screen on through whole events, with the locked
## vehicles, the switch that opens them, the results and the winner's helmet. And an event of each of the years round a lake.
## godot --headless --path . -s tools/campaign_check.gd [-- --part=rules|rides|lakes --out=FOLDER]
## --out saves a picture of each screen (needs a display). The player's own files are left alone.

const STR_CAMPAIGN: String = "user://campaign_check.cfg"
const STR_STATS: String = "user://campaign_check_stats"
const STR_EVENTS: String = "user://campaign_check_events"
const STR_SHARE: String = "user://campaign_check_share"

## How fast the riders are let go just before the line (m/s): slow enough for the bend there on a wet road.
const FLT_DROP_SPEED: float = 18.0

var _intBad: int = 0
var _strOut: String = ""


func _init() -> void:
	_run()


func _run() -> void:
	var strPart: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			strPart = strArg.trim_prefix("--part=")
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_PATH) if bolHad else PackedByteArray()
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	Campaign.strFile = STR_CAMPAIGN
	RideStats.strFolder = STR_STATS
	RaceRecords.strFolder = STR_EVENTS
	GhostShare.strFolder = STR_SHARE # Nothing is shared, and no server asked.
	_new_campaign()
	if strPart in ["", "rules"]:
		_check_names()
		_check_medals()
		_check_season()
		_check_stuck()
		_check_file()
		_check_choices()
		_new_campaign()
		_check_lake_years()
	_new_campaign()
	if strPart in ["", "rides"]:
		await _check_rides()
		current_scene.free() # (It saves on the way out.)
	_new_campaign()
	if strPart in ["", "lakes"]:
		await _check_lake_rides()
		current_scene.free()
	if bolHad:
		var objFile: FileAccess = FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE)
		objFile.store_buffer(bytHad)
		objFile.close()
	elif FileAccess.file_exists(GameSettings.STR_PATH):
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	_new_campaign()
	for strFolder: String in [STR_STATS, STR_SHARE, STR_EVENTS]:
		if not DirAccess.dir_exists_absolute(strFolder):
			continue
		for strFile: String in DirAccess.get_files_at(strFolder):
			DirAccess.remove_absolute(strFolder.path_join(strFile))
		DirAccess.remove_absolute(strFolder)
	print("[campaign_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[campaign_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _new_campaign() -> void:
	Campaign.leave()
	if FileAccess.file_exists(STR_CAMPAIGN):
		DirAccess.remove_absolute(STR_CAMPAIGN)
	Campaign.read()


# ---------------------------------------------------------------- the rules

func _check_names() -> void:
	var arrFirst: Array[String] = []
	for intSeed: int in range(1, 11):
		arrFirst.append(IslandNames.of(intSeed))
	_expect(arrFirst == ["Isle of Merrin", "Fennoway", "Isle of Pellick", "Isle of Varrey", "Thorranby", "Corraven", "Isle of Lorrenish", "Garroway", "Skarruna", "Isle of Haldock"], "the first ten islands: %s" % ", ".join(arrFirst))
	var dicAll: Dictionary[String, bool] = {}
	for intSeed: int in range(1, 201):
		dicAll[IslandNames.of(intSeed)] = true
	_expect(dicAll.size() == 200 and not IslandNames.of(GameSettings.INT_MOST_SEED).is_empty(), "two hundred islands all have a name of their own, and the last one has one")
	var strOwn: String = IslandList.strFile
	IslandList.strFile = "user://campaign_check_islands.cfg"
	var cfgOld: ConfigFile = ConfigFile.new()
	cfgOld.set_value("names", "2", "Island 2")
	cfgOld.set_value("names", "3", "Home")
	cfgOld.save(IslandList.strFile)
	_expect(IslandList.title_of(1) == "Isle of Merrin" and IslandList.title_of(2) == "Fennoway" and IslandList.title_of(3) == "Home", "a name the player gave stays, and a saved \"Island 2\" does not count as one")
	DirAccess.remove_absolute(IslandList.strFile)
	IslandList.strFile = strOwn


func _check_medals() -> void:
	var fltTimes: PackedFloat32Array = Campaign.medal_times(200.0, 2, false)
	_expect(is_equal_approx(fltTimes[0], 440.0) and is_equal_approx(fltTimes[1], 466.4) and is_equal_approx(fltTimes[2], 506.0), "two laps of 200 s: gold in %.0f s, silver in %.0f, bronze in %.0f" % [fltTimes[0], fltTimes[1], fltTimes[2]])
	var arrGot: Array[int] = []
	for fltTotal: float in [439.0, 450.0, 500.0, 507.0]:
		arrGot.append(Campaign.medal_for_time(fltTotal, fltTimes))
	_expect(arrGot == [3, 2, 1, 0], "a medal for each time, and none after that")
	arrGot.clear()
	for intPlace: int in range(0, 5):
		arrGot.append(Campaign.medal_for_place(intPlace))
	_expect(arrGot == [0, 3, 2, 1, 0], "and for each place in a race")
	_expect(Campaign.medal_times(200.0, 2, true)[0] > 460.0, "with more time on a wet road")


## Rides an event without riding it.
func _ride(objEvent: Campaign.Event, enmMedal: Campaign.Medal, fltUsed: float = 0.0, intRoute: int = -1) -> Campaign.Outcome:
	Campaign.begin(objEvent, intRoute if intRoute >= 0 else Campaign.routes_for(objEvent)[0], false)
	var objOut: Campaign.Outcome = Campaign.Outcome.new()
	Campaign.settle(objOut, enmMedal, 4 - int(enmMedal) if objEvent.enmKind == RaceEvent.Kind.RACE else 0, 300.0, fltUsed)
	Campaign.leave()
	return objOut


func _check_season() -> void:
	var arrAll: Array[Campaign.Event] = Campaign.events()
	_expect(arrAll.size() == 8 and arrAll[0].enmKind == RaceEvent.Kind.TRIAL and arrAll[1].enmKind == RaceEvent.Kind.RACE, "a time trial and a race on each of the four bikes")
	_expect(Campaign.has_bike(0) and not Campaign.has_bike(1) and not Campaign.final_open(), "only the Sportbike at first, and no final")
	_expect(Campaign.is_open(MotorbikeController.Class.SPORTBIKE) and Campaign.is_open(MotorbikeController.Class.KART) and not Campaign.is_open(MotorbikeController.Class.SUPERBIKE) and not Campaign.is_open(MotorbikeController.Class.SIDECAR), "outside the campaign the Superbike and the sidecar are closed, and what can't be earned yet is open")
	_ride(arrAll[0], Campaign.Medal.NONE)
	_expect(not Campaign.has_bike(1), "a ride without a medal opens nothing")
	var objOut: Campaign.Outcome = _ride(arrAll[0], Campaign.Medal.BRONZE)
	_expect(Campaign.has_bike(1) and not Campaign.has_bike(2) and Campaign.is_open(MotorbikeController.Class.SUPERSPORT) and objOut.arrNews.size() == 1, "a bronze opens the next bike, everywhere: \"%s\"" % "; ".join(objOut.arrNews))
	_expect(not Campaign.routes_for(arrAll[1]).has(4) and Campaign.routes_for(arrAll[0]).has(4) and Campaign.routes_for(arrAll[2]).has(4), "the route of its medal is taken for the bike's other event only")
	objOut = _ride(arrAll[1], Campaign.Medal.GOLD)
	_expect(Campaign.has_white_helmet() and objOut.arrNews.size() == 1, "winning a race gives the helmet: \"%s\"" % "; ".join(objOut.arrNews))
	_ride(arrAll[1], Campaign.Medal.BRONZE)
	_expect(Campaign.result(arrAll[1]).enmMedal == Campaign.Medal.GOLD, "a worse ride later takes nothing away")
	for intOne: int in range(2, 8):
		_ride(arrAll[intOne], Campaign.Medal.BRONZE)
	_expect(Campaign.has_bike(3) and Campaign.all_count() and is_equal_approx(Campaign.average(), 1.25) and not Campaign.final_open(), "all count, but an average of %.2f does not open the final" % Campaign.average())
	objOut = _ride(arrAll[7], Campaign.Medal.GOLD)
	_expect(is_equal_approx(Campaign.average(), 1.5) and Campaign.final_open() and objOut.arrNews.back() == "The spring final is open", "one of %.2f does: \"%s\"" % [Campaign.average(), "; ".join(objOut.arrNews)])
	var objFinal: Campaign.Event = Campaign.final_on(MotorbikeController.Class.SPORTBIKE)
	objOut = _ride(objFinal, Campaign.Medal.NONE)
	_expect(Campaign.is_season_done() and Campaign.is_open(MotorbikeController.Class.SIDECAR), "last in the final is enough to finish the season, and gives the sidecar: \"%s\"" % "; ".join(objOut.arrNews))
	_expect(Campaign.result(objFinal).intPlace == 4 and is_equal_approx(Campaign.average(), 1.5), "and leaves the average alone")


func _check_stuck() -> void:
	_new_campaign()
	var objFirst: Campaign.Event = Campaign.events()[0]
	var arrHelp: Array[float] = []
	for intTry: int in 9:
		arrHelp.append(snappedf(Campaign.most_help(objFirst), 0.01))
		if intTry == 4:
			_expect(_ride(objFirst, Campaign.Medal.GOLD, 0.55).enmMedal == Campaign.Medal.BRONZE and Campaign.result(objFirst).counts(), "a gold with more help than usual is a bronze")
			_new_campaign()
			for intAgain: int in 4:
				_ride(objFirst, Campaign.Medal.NONE)
		_ride(objFirst, Campaign.Medal.NONE)
		if intTry < 8 and Campaign.result(objFirst).counts():
			_expect(false, "it counts too early, after try %d" % (intTry + 1))
	_expect(str(arrHelp) == str([0.5, 0.5, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8]), "riding help on the Sportbike, try by try: %s" % [arrHelp])
	_expect(Campaign.result(objFirst).enmMedal == Campaign.Medal.BRONZE and Campaign.has_bike(1), "with the most of it, a finished ride is a bronze")
	_expect(is_equal_approx(Campaign.most_help(objFirst), 0.5), "after which the help is as usual again")
	_expect(is_equal_approx(Campaign.most_help(Campaign.events()[6]), 0.2), "the Superbike has up to 0.20")
	# Nobody is kept from the final by a low average.
	for objOne: Campaign.Event in Campaign.events():
		_ride(objOne, Campaign.Medal.BRONZE)
	_expect(not Campaign.final_open() and is_equal_approx(Campaign.needed(), 1.5), "eight bronzes are an average of %.2f, below the %.2f for the final" % [Campaign.average(), Campaign.needed()])
	var intRides: int = 0
	while not Campaign.final_open() and intRides < 50:
		_ride(objFirst, Campaign.Medal.NONE)
		intRides += 1
	_expect(intRides == 8 and is_equal_approx(Campaign.needed(), 1.0), "after %d more rides it takes %.2f, and the final opens" % [intRides, Campaign.needed()])


func _check_file() -> void:
	var fltAverage: float = Campaign.average()
	Campaign.read()
	_expect(is_equal_approx(Campaign.average(), fltAverage) and Campaign.final_open() and Campaign.has_bike(3) and Campaign.result(Campaign.events()[1]).intRoute >= 0, "all of it is in the file")
	var cfgBad: ConfigFile = ConfigFile.new()
	cfgBad.set_value("campaign", "extra_rides", "many")
	cfgBad.set_value("campaign", "vehicles", 7)
	cfgBad.set_value("campaign", "white_helmet", "yes")
	cfgBad.set_value(Campaign.events()[0].strKey, "medal", 9)
	cfgBad.set_value(Campaign.events()[0].strKey, "route", "somewhere")
	cfgBad.set_value(Campaign.events()[0].strKey, "time", NAN)
	cfgBad.set_value(Campaign.events()[1].strKey, "medal", 2)
	cfgBad.save(STR_CAMPAIGN)
	Campaign.read()
	_expect(Campaign.result(Campaign.events()[0]).enmMedal == Campaign.Medal.NONE and Campaign.result(Campaign.events()[0]).intRoute == -1 and not Campaign.has_white_helmet() and Campaign.intExtraRides == 0, "nonsense in it is left out")
	_expect(Campaign.result(Campaign.events()[1]).enmMedal == Campaign.Medal.SILVER and Campaign.has_bike(1) and not Campaign.has_bike(2), "the rest of it is kept, with the bike that it opens")


## An event has land, route, bike and so on of its own, and none of that may end up in the player's settings.
func _check_choices() -> void:
	_new_campaign()
	GameSettings.intSeed = 5
	GameSettings.intRoute = 2
	GameSettings.intBike = MotorbikeController.Class.KART
	GameSettings.intSeason = 4
	GameSettings.intLaps = 4
	GameSettings.fltRivals = 0.9
	GameSettings.fltHelp = 0.15
	Campaign.begin(Campaign.events()[1], 7, true)
	_expect(GameSettings.intSeed == 1 and GameSettings.intRoute == 7 and GameSettings.bolBack and GameSettings.intBike == MotorbikeController.Class.SPORTBIKE and GameSettings.season() == Seasons.Season.SPRING and GameSettings.intLaps == 1 and is_equal_approx(GameSettings.fltRivals, 0.2), "an event on island 1, in spring, on the Sportbike")
	_expect(is_equal_approx(GameSettings.fltHelp, 0.5), "with the most riding help there may be, for those who have it that high anyway")
	GameSettings.fltHelp = 1.0
	_expect(is_equal_approx(GameSettings.fltHelp, 0.5) and is_equal_approx(Campaign.next_help(), 0.0), "and never more, let alone auto")
	GameSettings.fltHelp = 0.3
	GameSettings.save_settings(STR_CAMPAIGN)
	_expect(GameSettings.intSeed == 1 and GameSettings.intBike == MotorbikeController.Class.SPORTBIKE, "saving the settings meanwhile changes nothing about it")
	Campaign.leave()
	_expect(GameSettings.intSeed == 5 and GameSettings.intBike == MotorbikeController.Class.KART and is_equal_approx(GameSettings.fltHelp, 0.15), "afterwards the player's own choices are back")
	GameSettings.intSeed = 1
	GameSettings.load_settings(STR_CAMPAIGN)
	_expect(GameSettings.intSeed == 5 and GameSettings.intRoute == 2 and GameSettings.intSeason == 4 and GameSettings.intLaps == 4 and is_equal_approx(GameSettings.dicHelp[MotorbikeController.Class.SPORTBIKE], 0.3), "and it was those that were saved, with the help the Sportbike had last")
	GameSettings.intSeed = 1
	GameSettings.intRoute = 0
	GameSettings.intLaps = 3
	GameSettings.dicHelp = GameSettings.DIC_FIRST_HELP.duplicate()


# ---------------------------------------------------------------- riding it

## Two of the years are ridden round a lake, which has laps of its own.
func _check_lake_years() -> void:
	_expect(Campaign.island() == 1 and Campaign.route_names()[4] == "Warm-up lap", "year 1 is on island 1")
	for intYear: int in [2, 6, 7, 8, 9]:
		Campaign.intYear = intYear
		var enmStyle: LandStyle.Style = LandStyle.style_of(Campaign.island())
		var enmWanted: LandStyle.Style = LandStyle.Style.ROUND_LAKE if intYear == 7 else LandStyle.Style.LONG_LAKE if intYear == 8 else LandStyle.Style.ISLAND
		_expect(enmStyle == enmWanted and LandStyle.number_of(Campaign.island()) == intYear, "year %d is on %s" % [intYear, LandStyle.text_of(Campaign.island())])
		var arrRoutes: Array[int] = Campaign.routes_for(Campaign.events()[0]) + Campaign.routes_for(Campaign.final_on(Campaign.ARR_BIKES[0]))
		_expect(arrRoutes.size() == 5 and arrRoutes.all(func(intRoute: int) -> bool: return intRoute < Campaign.route_names().size()), "with the routes %s" % ", ".join(arrRoutes.map(func(intRoute: int) -> String: return Campaign.route_names()[intRoute])))
	Campaign.intYear = 7
	Campaign.begin(Campaign.events()[0], 4, true)
	_expect(GameSettings.intSeed == 1000007 and GameSettings.strPlaceRoute == "Moor lap" and GameSettings.has_named_routes(), "an event there asks for its lap by name")
	Campaign.leave()


## The first event of a year round each lake, from the campaign's card to the finish.
func _check_lake_rides() -> void:
	for intYear: int in [7, 8]:
		_new_campaign()
		Campaign.intYear = intYear
		GameSettings.intSeason = 1
		change_scene_to_file("res://game/main.tscn")
		await _loaded()
		var nodMain: Main = current_scene as Main
		var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
		ctlTitle._btnCampaign.pressed.emit()
		await _frames(2)
		_expect(ctlTitle._nodCampaign._lblHeading.text.begins_with("Spring by "), "the campaign's card: \"%s\", \"%s\"" % [ctlTitle._nodCampaign._lblHeading.text, ctlTitle._nodCampaign._lblRoute.text])
		await _ride_event(nodMain, 0, 0.0)
		nodMain = current_scene as Main
		var objHad: Campaign.Result = Campaign.result(Campaign.events()[0])
		_expect(nodMain.nodTerrain.settings.seed == Campaign.island() and nodMain.nodRace.objRoute.strName == "Island lap" and objHad.enmMedal == Campaign.Medal.GOLD and objHad.intRoute == 1, "the time trial on the Island lap counts")
		(nodMain._ctlMenu as ResultsCard).title_pressed.emit()
		await _loaded()
		ctlTitle = nodMain._ctlMenu as TitleMenu
		await _frames(2)
		_expect(ctlTitle._nodCampaign._optRoute.item_count == 3 and ctlTitle._nodCampaign._lblRoute.text.begins_with("About "), "the race next, on one of the other laps: \"%s\", \"%s\"" % [ctlTitle._nodCampaign._optRoute.text, ctlTitle._nodCampaign._lblRoute.text])
		await _picture("campaign_year_%d" % intYear)


func _check_rides() -> void:
	GameSettings.intSeason = 2 # Summer, so that the campaign's spring has to be loaded.
	GameSettings.intWeather = Weather.Mode.DRY
	GameSettings.intBike = MotorbikeController.Class.SUPERBIKE
	change_scene_to_file("res://game/main.tscn")
	await _loaded()
	var nodMain: Main = current_scene as Main
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	var intSuper: int = GameSettings.ARR_BIKE_ORDER.find(MotorbikeController.Class.SUPERBIKE)
	_expect(GameSettings.intBike == MotorbikeController.Class.SPORTBIKE and nodMain.nodBike.enmClass == MotorbikeController.Class.SPORTBIKE and ctlTitle._optBike.is_item_disabled(intSuper), "a Superbike from before is closed now: the Sportbike in its place, \"%s\"" % ctlTitle._optBike.get_item_text(intSuper))
	_expect(ctlTitle._pnlCard.size.y < 880.0, "the title card still fits: %s" % ctlTitle._pnlCard.get_global_rect())
	await _picture("title")
	ctlTitle._show_options()
	await _frames(2)
	_expect(ctlTitle._nodOptions.size.y < 890.0, "so do the options: %s" % ctlTitle._nodOptions.get_global_rect())
	await _picture("options")
	GameSettings.bolUnlockAll = true
	ctlTitle._hide_options()
	_expect(not ctlTitle._optBike.is_item_disabled(intSuper), "the switch in the options opens every vehicle")
	ctlTitle._optBike.select(intSuper)
	ctlTitle._optBike.item_selected.emit(intSuper)
	_expect(nodMain.nodBike.enmClass == MotorbikeController.Class.SUPERBIKE and not Campaign.has_bike(3), "to ride, but not in the campaign")
	GameSettings.bolUnlockAll = false
	ctlTitle._hide_options()
	_expect(nodMain.nodBike.enmClass == MotorbikeController.Class.SPORTBIKE and ctlTitle._optBike.is_item_disabled(intSuper), "off again, the Sportbike is back")
	ctlTitle._btnCampaign.pressed.emit()
	await _frames(2)
	var ctlCampaign: CampaignMenu = ctlTitle._nodCampaign
	_expect(ctlTitle.in_card() and ctlCampaign.size == MapsMenu.VC2_CARD and ctlCampaign._lblHeading.text == "Spring on the Isle of Merrin" and ctlCampaign._arrButtons.size() == 9, "the campaign's card: \"%s\", %s" % [ctlCampaign._lblHeading.text, ctlCampaign.size])
	_expect(ctlCampaign._arrButtons.filter(func(btnOne: Button) -> bool: return not btnOne.disabled).size() == 2 and not ctlCampaign._btnStart.disabled, "two events to ride, both on the Sportbike: \"%s\"" % ctlCampaign._lblRoute.text.replace("\n", ", "))
	await _picture("campaign_new")
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(not ctlTitle.in_card() and ctlTitle._pnlCard.visible, "Esc goes back to the title card")
	# The time trial, with spring loaded for it.
	ctlTitle._btnCampaign.pressed.emit()
	await _frames(2)
	ctlCampaign._btnStart.pressed.emit()
	await _loaded()
	nodMain = current_scene as Main
	var nodRace: RaceEvent = nodMain.nodRace
	_expect(nodMain.enmSeason == Seasons.Season.SPRING and nodRace.enmState == RaceEvent.State.COUNTING and nodRace.enmKind == RaceEvent.Kind.TRIAL and nodRace.objRoute.strName == "Warm-up lap" and nodMain.nodBike.enmClass == MotorbikeController.Class.SPORTBIKE and nodRace.intLaps == 1, "Start loads the spring and goes on to the grid of the Warm-up lap")
	_press(KEY_F)
	await _frames(1)
	var fltOff: float = nodMain.nodBike.fltHelp
	_press(KEY_F)
	await _frames(1)
	_expect(is_equal_approx(fltOff, 0.0) and is_equal_approx(nodMain.nodBike.fltHelp, 0.5), "F goes between no help and 0.50, and never to auto")
	_press(KEY_ESCAPE)
	await _frames(2)
	var ctlPause: PauseMenu = nodMain._ctlMenu as PauseMenu
	ctlPause._show_options()
	_expect(is_equal_approx(ctlPause._nodOptions._sldHelp.max_value, 0.5), "nor does the slider: \"%s\"" % ctlPause._nodOptions._lblHelp.text)
	ctlPause._hide_options()
	ctlPause.resume_pressed.emit()
	await _frames(2) # (Else the card that goes still takes the next Esc.)
	_move_event(nodMain, 3.2)
	var ctlHud: RaceHud = nodMain.nodHud.get_node("RaceHud") as RaceHud
	_expect(ctlHud._lblGaps.text.begins_with("Gold until "), "the time for a medal is on the screen: \"%s\"" % ctlHud._lblGaps.text)
	_move_event(nodMain, 6.0)
	await _picture("trial")
	_press(KEY_ESCAPE)
	await _frames(2)
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _loaded()
	ctlTitle = nodMain._ctlMenu as TitleMenu
	ctlCampaign = ctlTitle._nodCampaign
	_expect(ctlCampaign.visible and Campaign.result(Campaign.events()[0]).intTries == 1 and GameSettings.intSeason == 2 and not Campaign.is_on(), "giving up is a try, goes back to the campaign's card, and brings back the player's summer")
	# The same again to the end.
	await _ride_event(nodMain, 0, 0.0)
	var ctlResults: ResultsCard = nodMain._ctlMenu as ResultsCard
	_expect(Campaign.objLast.enmMedal == Campaign.Medal.GOLD and Campaign.has_bike(1), "gold, and the Supersport is open")
	_expect(ctlResults._pnlCard.size.y < 890.0, "the results fit: %s" % ctlResults._pnlCard.get_global_rect())
	await _picture("results_trial")
	ctlResults.title_pressed.emit()
	await _loaded()
	await _ride_event(nodMain, 1, 0.0)
	ctlResults = nodMain._ctlMenu as ResultsCard
	_expect(nodRace.enmKind == RaceEvent.Kind.RACE and is_equal_approx(nodRace.fltSkill, 0.2) and Campaign.objLast.enmMedal == Campaign.Medal.GOLD and Campaign.has_white_helmet(), "the race is won, and the helmet with it")
	_expect(ctlResults._pnlCard.size.y < 890.0, "with results that fit: %s" % ctlResults._pnlCard.get_global_rect())
	await _picture("results_race")
	ctlResults.title_pressed.emit()
	await _loaded()
	ctlTitle = nodMain._ctlMenu as TitleMenu
	await _frames(2)
	_expect(ctlTitle._nodCampaign._objPicked.intClass == MotorbikeController.Class.SUPERSPORT, "the next event is picked: %s" % ctlTitle._nodCampaign._objPicked.strKey)
	await _picture("campaign_going")
	ctlTitle._nodCampaign.close()
	_expect(not ctlTitle._optBike.is_item_disabled(GameSettings.ARR_BIKE_ORDER.find(MotorbikeController.Class.SUPERSPORT)) and ctlTitle._optBike.is_item_disabled(intSuper), "the Supersport is there on the title card too, the Superbike not yet")
	# The helmet.
	ctlTitle._show_gear(true)
	await _frames(2)
	ctlTitle._pnlGear._btnWinner.button_pressed = true
	ctlTitle._pnlGear._btnWinner.pressed.emit()
	await _frames(2)
	_expect(ctlTitle._pnlGear._btnWinner.visible and _stripe(ctlTitle._pnlGear._nodModel) and _stripe(nodMain.nodBike.nodModel) and BikeSetup.paint(GameSettings.intBike)[2] == HelmetFinish.COL_WHITE, "the winner's helmet is on, on the picture and on the bike")
	_expect(ctlTitle._pnlGear.get_global_rect().end.x < 1560.0 and ctlTitle._pnlGear.size.y < 880.0, "and the card behind the gear still fits: %s" % ctlTitle._pnlGear.get_global_rect())
	ctlTitle._pnlGear.set_process(false) # (It turns: seen from the front the stripe shows.)
	ctlTitle._pnlGear._nodStage.rotation.y = -2.2
	await _picture("helmet")
	ctlTitle._pnlGear.set_process(true)
	ctlTitle._pnlGear._paint(BikeSetupCard.INT_HELMET, BikeSetup.ARR_COLOURS[0])
	_expect(not _stripe(ctlTitle._pnlGear._nodModel) and not _stripe(nodMain.nodBike.nodModel), "and a colour takes it off again")
	ctlTitle._show_gear(false)
	# The final, with everything before it done.
	for objOne: Campaign.Event in Campaign.events():
		_ride(objOne, Campaign.Medal.SILVER)
	ctlTitle._show_campaign()
	await _frames(2)
	_expect(ctlTitle._nodCampaign._objPicked.bolFinal and not ctlTitle._nodCampaign._arrButtons[8].disabled, "the final is open: \"%s\"" % ctlTitle._nodCampaign._lblRoute.text)
	await _picture("campaign_final")
	await _ride_event(nodMain, 8, 0.0)
	_expect(Campaign.is_season_done() and nodRace.intLaps == 2 and nodRace.objRoute.strName == "Test lap" and Campaign.is_open(MotorbikeController.Class.SIDECAR), "two laps of the Test lap finish the spring, and the sidecar is the player's")
	await _picture("results_final")
	(nodMain._ctlMenu as ResultsCard).title_pressed.emit()
	await _loaded()
	await _picture("campaign_done")
	_expect(GameSettings.objOwn == null and GameSettings.intSeason == 2 and GameSettings.intBike == MotorbikeController.Class.SPORTBIKE and nodMain.nodBike.enmClass == GameSettings.intBike, "and the player's own choices are as they were")


## Does this rider wear the helmet that is won?
func _stripe(nodModel: MotorbikeModel) -> bool:
	return nodModel.nodRider.find_child(HelmetFinish.STR_BAND, true, false) != null


## From the campaign's card through an event to its results: from the start straight to the last stretch of each lap, the player in front.
func _ride_event(nodMain: Main, intEvent: int, fltHelp: float) -> void:
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	await _frames(2)
	ctlTitle._nodCampaign._arrButtons[intEvent].pressed.emit()
	await _frames(1)
	GameSettings.dicHelp[ctlTitle._nodCampaign._objPicked.intClass as MotorbikeController.Class] = fltHelp
	ctlTitle._nodCampaign._btnStart.pressed.emit()
	await _loaded()
	nodMain = current_scene as Main # (Another one, if the land had to be loaded.)
	var nodRace: RaceEvent = nodMain.nodRace
	_move_event(nodMain, 3.2)
	for intLap: int in nodRace.intLaps:
		for intRider: int in nodRace.arrRiders.size():
			var nodRides: RoadBike = nodRace.arrRiders[intRider].nodRides
			nodRides.start(nodRides.objRoute, nodRides.objRoute.length() - 100.0 - 40.0 * float(intRider), FLT_DROP_SPEED, [0.0, 1.0, -1.0, 0.5][intRider])
			nodRides.intLap = 1
		_move_event(nodMain, 10.0)
	_expect(nodRace.enmState == RaceEvent.State.FINISHED, "over the line")
	while nodMain._ctlMenu == null:
		await process_frame
	await _frames(2)


## Moves the event on by hand, quicker than real time.
func _move_event(nodMain: Main, fltSeconds: float) -> void:
	nodMain.nodBike.bolUseOverride = true
	for intStep: int in roundi(fltSeconds * 60.0):
		if not nodMain.nodBike.bolCrashed and nodMain.nodRace.enmState == RaceEvent.State.RUNNING:
			nodMain.nodBike.ride_among(0.9, 0.0, 1.0 / 60.0)
		for objOne: RaceEvent.Rider in nodMain.nodRace.arrRiders:
			objOne.nodRides._process(1.0 / 60.0)
		nodMain.nodRace._process(1.0 / 60.0)
	nodMain.nodHud.get_node("RaceHud")._process(1.0 / 60.0)
	nodMain.nodBike.bolUseOverride = false


# ---------------------------------------------------------------- waiting, keys and pictures

func _frames(intCount: int) -> void:
	for intFrame: int in intCount:
		await process_frame


func _press(intKey: Key) -> void:
	for bolDown: bool in [true, false]:
		var evKey: InputEventKey = InputEventKey.new()
		evKey.keycode = intKey
		evKey.physical_keycode = intKey
		evKey.pressed = bolDown
		Input.parse_input_event(evKey)
	Input.flush_buffered_events()


func _loaded() -> void:
	await _frames(2)
	while current_scene == null or (current_scene as Main).nodLoading.is_covering():
		root.disable_3d = true # Nothing to draw behind it: much quicker without a graphics card.
		await process_frame
	root.disable_3d = false
	await _frames(2)


func _picture(strName: String) -> void:
	if _strOut.is_empty():
		return
	root.disable_3d = true
	for intFrame: int in 60:
		if not (current_scene as Main).nodTerrain.is_loading():
			break
		await process_frame
	root.disable_3d = false
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_strOut.path_join(strName + ".png"))
