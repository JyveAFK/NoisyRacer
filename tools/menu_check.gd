extends SceneTree
## Goes through the title, options and pause screens as a player would, and checks what each does:
## riding, pausing, looking round, the settings on the scene, saving them, and loading another seed.
## godot --headless --path . -s tools/menu_check.gd [-- --seed=2 --out=FOLDER --part=events|menus]
## --part=events does only the time trial, the race and the pit stops, --part=menus all the rest. The player's own settings file is put back at the end,
## and the numbers of their rides are not touched. --out saves a picture of each screen (needs a display). Another seed takes
## about 20 seconds the first time.

const STR_TEST: String = "user://menu_check.cfg"
const STR_STATS: String = "user://menu_check_stats"
const STR_SHARE: String = "user://menu_check_share"
const STR_EVENTS: String = "user://menu_check_events"

var _intBad: int = 0
var _strOut: String = ""


func _init() -> void:
	_run()


func _run() -> void:
	GameSettings.bolUnlockAll = true # Every vehicle, whatever was earned: tools/campaign_check.gd looks after that.
	var intOther: int = 2
	var bolAll: bool = true
	var bolEvents: bool = true
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intOther = int(strArg.trim_prefix("--seed="))
		elif strArg == "--part=events":
			bolAll = false
		elif strArg == "--part=menus":
			bolEvents = false
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_PATH) if bolHad else PackedByteArray()
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	_check_files()
	RideStats.strFolder = STR_STATS
	RaceRecords.strFolder = STR_EVENTS
	GhostShare.strFolder = STR_SHARE # Nothing is shared, and no server asked.
	GameSettings.intSeason = 2 # Summer and dry, whatever the date and the sky; _check_outside() has the rest.
	GameSettings.intWeather = Weather.Mode.DRY
	change_scene_to_file("res://game/main.tscn")
	await _loaded()
	if bolEvents:
		await _check_events(current_scene as Main)
	if bolAll:
		await _check_menus(intOther)
	if bolHad:
		var objFile: FileAccess = FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE)
		objFile.store_buffer(bytHad)
		objFile.close()
	elif FileAccess.file_exists(GameSettings.STR_PATH):
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	current_scene.free() # (It saves on the way out.)
	for strFolder: String in [STR_STATS, STR_SHARE, STR_EVENTS]:
		if not DirAccess.dir_exists_absolute(strFolder):
			continue
		for strFile: String in DirAccess.get_files_at(strFolder):
			DirAccess.remove_absolute(strFolder.path_join(strFile))
		DirAccess.remove_absolute(strFolder)
	print("[menu_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[menu_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _check_files() -> void:
	_check_help_files()
	ConfigFile.new().save(STR_TEST)
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.fltHelp == 0.0, "settings from before there was any keep riding alone")
	var cfgShown: ConfigFile = ConfigFile.new()
	cfgShown.set_value("options", "debug_readout", true)
	cfgShown.save(STR_TEST)
	GameSettings.load_settings(STR_TEST)
	_expect(not GameSettings.bolReadout, "a debug read-out left on in an older version starts hidden")
	GameSettings.bolReadout = true
	GameSettings.save_settings(STR_TEST)
	GameSettings.bolReadout = false
	GameSettings.load_settings(STR_TEST)
	_expect(not GameSettings.bolReadout, "and so does one left on in this version")
	GameSettings.intSeed = 77
	GameSettings.intShadows = 1
	GameSettings.intTouch = 1
	GameSettings.dicVolume.Music = 0.25
	GameSettings.save_settings(STR_TEST)
	GameSettings.intSeed = 1
	GameSettings.intShadows = 2
	GameSettings.intTouch = 0
	GameSettings.dicVolume.Music = 0.6
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.intSeed == 77 and GameSettings.intShadows == 1 and GameSettings.intTouch == 1 and is_equal_approx(GameSettings.dicVolume.Music, 0.25), "settings are saved and loaded")
	var cfgOld: ConfigFile = ConfigFile.new() # As versions up to 18 saved them.
	cfgOld.set_value("race", "help", 1)
	cfgOld.set_value("options", "map", false)
	cfgOld.set_value("options", "detail", 3)
	cfgOld.set_value("options", "sharpness", 1)
	cfgOld.save(STR_TEST)
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.fltHelp == RoadBike.FLT_EASY and GameSettings.intMap == RouteMap.View.OFF, "easy riding and the hidden map of an older settings file")
	_expect(is_equal_approx(GameSettings.fltSharp, 0.75) and GameSettings.intClouds == 0, "and its sharpness and the clouds of its detail")
	GameSettings.intDetail = 1
	GameSettings.fltSharp = 1.0
	GameSettings.intClouds = 2
	GameSettings.intSeason = 4
	GameSettings.intWeather = 2
	GameSettings.intFalling = 0
	GameSettings.bolWarmth = false
	GameSettings.intMap = RouteMap.View.ZOOMED
	GameSettings.intZoom = 3
	GameSettings.intDials = 1
	GameSettings.intBike = 4
	GameSettings.fltHelp = 0.35
	GameSettings.save_settings(STR_TEST)
	GameSettings.fltHelp = 0.0
	GameSettings.intBike = 0
	GameSettings.intMap = RouteMap.View.FULL
	GameSettings.intZoom = 2
	GameSettings.intDials = 2
	GameSettings.intSeason = 0
	GameSettings.intWeather = 0
	GameSettings.intFalling = 2
	GameSettings.bolWarmth = true
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.intBike == 4 and is_equal_approx(GameSettings.fltHelp, 0.35), "the bike is saved and loaded, with its riding help")
	GameSettings.intBike = 0
	_expect(GameSettings.intSeason == 4 and GameSettings.season() == Seasons.Season.WINTER and GameSettings.intWeather == 2 and GameSettings.intFalling == 0 and not GameSettings.bolWarmth, "season, weather and tyre warmth are saved and loaded")
	GameSettings.intFalling = 2
	GameSettings.bolWarmth = true
	_expect(GameSettings.fltHelp == RoadBike.FLT_EASY and GameSettings.intMap == RouteMap.View.ZOOMED and GameSettings.intZoom == 3 and GameSettings.intDials == 1, "the superbike's own riding help, map and dials are saved and loaded")
	GameSettings.fltHelp = 0.0
	GameSettings.intMap = RouteMap.View.FULL
	GameSettings.intZoom = 2
	GameSettings.intDials = 2
	var cfgBad: ConfigFile = ConfigFile.new()
	cfgBad.set_value("race", "seed", "words")
	cfgBad.set_value("race", "route", 99)
	cfgBad.set_value("race", "help_share", "lots")
	cfgBad.set_value("options", "shadows", -4)
	cfgBad.save(STR_TEST)
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.intSeed == 77 and GameSettings.intRoute == 0 and GameSettings.fltHelp == 0.0 and GameSettings.intShadows == 1, "nonsense in the file is ignored")
	DirAccess.remove_absolute(STR_TEST)
	GameSettings.intSeed = 1
	GameSettings.intShadows = 2
	GameSettings.intTouch = 0
	GameSettings.dicVolume.Music = 0.6
	# Old islands: eight seeds, of which the current one and the newest others stay.
	var strFolder: String = "user://menu_check_maps"
	DirAccess.make_dir_recursive_absolute(strFolder)
	for strFile: String in ["island_1.map", "roads_1.map", "island_2.map", "roads_2.map", "island_3.map", "island_4.map", "island_5.map", "island_6.map", "island_7.map", "island_8.map", "island_notes.map", "mine.txt"]:
		FileAccess.open(strFolder.path_join(strFile), FileAccess.WRITE).store_string("x")
	IslandMap.tidy(1, strFolder)
	var strLeft: PackedStringArray = DirAccess.get_files_at(strFolder)
	_expect(strLeft.has("island_1.map") and strLeft.has("roads_1.map") and strLeft.has("island_notes.map") and strLeft.has("mine.txt"), "tidying keeps this island and other files")
	var intIslands: int = 0
	for strFile: String in strLeft:
		intIslands += 1 if strFile.begins_with("island_") and strFile != "island_notes.map" else 0
		DirAccess.remove_absolute(strFolder.path_join(strFile))
	DirAccess.remove_absolute(strFolder)
	_expect(intIslands == IslandMap.INT_KEEP, "and the newest %d (%d)" % [IslandMap.INT_KEEP, intIslands])


## Each bike has riding help of its own, new, saved, and out of files from before that.
func _check_help_files() -> void:
	var arrFirst: Array[float] = []
	for enmOne: MotorbikeController.Class in GameSettings.ARR_BIKE_ORDER:
		arrFirst.append(GameSettings.dicHelp[enmOne])
	_expect(arrFirst == ([0.5, 0.4, 0.3, 0.2, 0.5, 0.3, 0.3, 0.3, 0.3, 0.3] as Array[float]), "a new game has the most riding help on the slowest bike, less on each faster one, and the most on the sidecar: %s" % [arrFirst])
	for intClass: int in arrFirst.size():
		GameSettings.intBike = intClass
		GameSettings.fltHelp = 0.1 * float(intClass) + 0.05
	GameSettings.save_settings(STR_TEST)
	GameSettings.dicHelp = GameSettings.DIC_FIRST_HELP.duplicate()
	GameSettings.load_settings(STR_TEST)
	var bolOwn: bool = true
	for intClass: int in arrFirst.size():
		GameSettings.intBike = intClass
		bolOwn = bolOwn and is_equal_approx(GameSettings.fltHelp, 0.1 * float(intClass) + 0.05)
	_expect(bolOwn, "what is set on one bike leaves the others alone, saved and loaded")
	GameSettings.dicHelp = GameSettings.DIC_FIRST_HELP.duplicate()
	var cfgOne: ConfigFile = ConfigFile.new() # As it was saved before each had its own.
	cfgOne.set_value("race", "bike", 1)
	cfgOne.set_value("race", "help_share", 0.75)
	cfgOne.save(STR_TEST)
	GameSettings.load_settings(STR_TEST)
	var bolKept: bool = GameSettings.intBike == 1 and is_equal_approx(GameSettings.fltHelp, 0.75)
	GameSettings.dicHelp.erase(MotorbikeController.Class.SUPERSTOCK)
	for enmOne: MotorbikeController.Class in GameSettings.dicHelp:
		bolKept = bolKept and GameSettings.dicHelp[enmOne] == GameSettings.DIC_FIRST_HELP[enmOne]
	_expect(bolKept, "the one amount of an older file stays with the bike it was used on, and the others start with theirs")
	GameSettings.dicHelp = GameSettings.DIC_FIRST_HELP.duplicate()
	GameSettings.intBike = 0


## No jumps in the light all day and night, apart from the sun and moon changing places in the dark.
func _check_day() -> void:
	var fltMostTurn: float = 0.0
	var fltMostStep: float = 0.0
	var dicBefore: Dictionary = DayLight.at(23.99)
	for intMinute: int in 24 * 60:
		var dicNow: Dictionary = DayLight.at(float(intMinute) / 60.0)
		if maxf(float(dicNow.energy), float(dicBefore.energy)) > 0.05:
			fltMostTurn = maxf(fltMostTurn, (dicNow.sun as Vector3).distance_to(dicBefore.sun as Vector3))
		fltMostStep = maxf(fltMostStep, absf(float(dicNow.energy) - float(dicBefore.energy)))
		dicBefore = dicNow
	_expect(fltMostTurn < 1.0 and fltMostStep < 0.03, "the light moves smoothly all day: most in a minute %.2f degrees, %.3f of strength" % [fltMostTurn, fltMostStep])
	_expect(float(DayLight.at(0.0).lamp) > 0.5 and float(DayLight.at(13.0).lamp) < 0.5, "it needs a headlight at midnight and not at midday")
	var fltClock: float = DayLight.clock_hour()
	_expect(fltClock >= 0.0 and fltClock < 24.0, "the computer's clock says %.2f hours" % fltClock)


## The Friends card without a server. share_check.gd has the rest.
func _check_friends(nodMain: Main, ctlTitle: TitleMenu) -> void:
	ctlTitle._btnShare.pressed.emit()
	await _frames(2)
	var nodCard: ShareMenu = ctlTitle._nodShare
	_expect(nodCard.visible and not ctlTitle._pnlCard.visible and Rect2(Vector2.ZERO, ctlTitle.size).encloses(nodCard.get_global_rect()), "the Friends card fits on the screen (%s)" % nodCard.get_global_rect())
	_expect(nodCard._chkUpload.disabled and nodCard._btnFind.disabled and not nodMain.nodShare.bolUpload and not nodCard._btnNobody.visible, "without a server there is nothing to share or look up")
	await _picture("friends")
	nodCard._edtName.grab_focus()
	nodCard._edtName.text = " Jo "
	nodCard.closed.emit()
	await _frames(2)
	_expect(ctlTitle._pnlCard.visible and not nodCard.visible and nodMain.nodShare.nodServer.strName == "Jo", "a name typed is kept when the card goes")
	ctlTitle._show_share()
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(ctlTitle._pnlCard.visible, "and Esc leaves it")


## The list of bikes is in an order of its own (GameSettings.ARR_BIKE_ORDER): each name must still mean its own class.
func _check_bikes(nodMain: Main, ctlTitle: TitleMenu) -> void:
	var optBike: OptionButton = ctlTitle._optBike
	var bolAll: bool = GameSettings.ARR_BIKE_ORDER.size() == MotorbikeController.ARR_CLASS_NAMES.size() and optBike.item_count == GameSettings.ARR_BIKE_ORDER.size()
	for intClass: int in MotorbikeController.ARR_CLASS_NAMES.size():
		bolAll = bolAll and GameSettings.ARR_BIKE_ORDER.count(intClass) == 1
	_expect(bolAll and optBike.get_item_text(optBike.selected) == MotorbikeController.ARR_CLASS_NAMES[GameSettings.intBike], "every bike is in the list once, and the chosen one shows (%s)" % optBike.get_item_text(optBike.selected))
	var bolRight: bool = true
	var arrShown: Array[String] = []
	var bolHelp: bool = true
	GameSettings.dicHelp = GameSettings.DIC_FIRST_HELP.duplicate()
	var dicWant: Dictionary[MotorbikeController.Class, float] = GameSettings.DIC_FIRST_HELP.duplicate()
	for intPlace: int in optBike.item_count:
		optBike.select(intPlace)
		optBike.item_selected.emit(intPlace)
		await _frames(1)
		arrShown.append(optBike.get_item_text(intPlace))
		bolRight = bolRight and MotorbikeController.ARR_CLASS_NAMES[GameSettings.intBike] == arrShown[-1] and nodMain.nodBike.enmClass == GameSettings.intBike
		var fltOwn: float = GameSettings.dicHelp[GameSettings.ARR_BIKE_ORDER[intPlace]]
		ctlTitle._show_options()
		bolHelp = bolHelp and is_equal_approx(nodMain.nodBike.fltHelp, fltOwn) and is_equal_approx(ctlTitle._pnlGear._sldHelp.value, fltOwn) and is_equal_approx(ctlTitle._nodOptions._sldHelp.value, fltOwn) \
				and ctlTitle._nodOptions._lblHelp.text.contains(arrShown[-1].to_lower())
		if intPlace == 1:
			await _picture("options_help")
		# Moved for this bike only.
		ctlTitle._nodOptions._sldHelp.value = 0.15
		ctlTitle._hide_options()
		bolHelp = bolHelp and is_equal_approx(nodMain.nodBike.fltHelp, 0.15) and is_equal_approx(ctlTitle._pnlGear._sldHelp.value, 0.15)
		dicWant[GameSettings.ARR_BIKE_ORDER[intPlace]] = 0.15
		for enmOne: MotorbikeController.Class in dicWant:
			bolHelp = bolHelp and is_equal_approx(GameSettings.dicHelp[enmOne], dicWant[enmOne])
		var pnlStats: StatsPanel = StatsPanel.new()
		pnlStats.nodStats = nodMain.nodStats
		pnlStats.intBike = GameSettings.intBike
		root.add_child(pnlStats)
		var optLaps: OptionButton = pnlStats.find_children("*", "OptionButton", true, false)[0] as OptionButton
		bolRight = bolRight and optLaps.get_item_text(optLaps.selected) == arrShown[-1]
		optLaps.item_selected.emit(0)
		bolRight = bolRight and pnlStats.intBike == int(GameSettings.ARR_BIKE_ORDER[0])
		pnlStats.free()
	_expect(bolRight, "each name picks its own bike and its own laps: %s" % ", ".join(arrShown))
	_expect(bolHelp, "and brings its own riding help to the bike, the title card and the options, where moving it leaves the others alone")
	GameSettings.intBike = 0
	GameSettings.fltHelp = 0.0
	ctlTitle.bike_changed.emit()


## Colours and tuning on the card behind the gear, which is open.
func _check_setup(nodMain: Main, ctlTitle: TitleMenu) -> void:
	var nodCard: BikeSetupCard = ctlTitle._pnlGear
	var nodBike: RoadBike = nodMain.nodBike
	var arrPlain: Array[Color] = nodBike.nodModel.colours()
	(nodCard._arrRows[0][5] as Button).pressed.emit()
	(nodCard._arrRows[2][8] as Button).pressed.emit()
	await _frames(2)
	var arrWant: Array[Color] = [BikeSetup.ARR_COLOURS[5], arrPlain[1], BikeSetup.ARR_COLOURS[8], arrPlain[3]]
	_expect(nodBike.nodModel.colours() == arrWant and nodCard._nodModel.colours() == arrWant and (nodCard._arrRows[0][5] as Button).button_pressed and not nodCard._btnPlain.disabled, "colours picked are on the bike, and the other parts keep theirs")
	var fltTop: float = nodBike.fltTopSpeed
	var strLap: String = nodCard._lblLap.text
	nodCard._arrDials[0].value = 1.0
	_expect(is_equal_approx(nodBike.fltTopSpeed, fltTop), "a dial waits for the next move")
	await create_timer(BikeSetupCard.FLT_WAIT + 0.2).timeout
	_expect(nodBike.fltTopSpeed > fltTop * 1.03 and nodCard._lblLap.text != strLap, "and then tunes the bike: %s" % nodCard._lblLap.text)
	await _picture("gear_set_up")
	nodCard._arrDials[2].value = 0.0
	ctlTitle._show_gear(false)
	_expect(nodBike.fltTopSpeed > fltTop * 1.07 and ctlTitle._pnlCorner.visible, "shut at once, the last move still counts")
	GameSettings.save_settings(STR_TEST)
	var dicPaint: Dictionary = BikeSetup.dicPaint.duplicate(true)
	GameSettings.load_settings(STR_TEST)
	_expect(BikeSetup.paint(GameSettings.intBike) == BikeSetup.read_colours(BikeSetup.colours_text(arrWant)) and dicPaint.size() == 1 and BikeSetup.dial(GameSettings.intBike, 0) == 1.0, "and it is all in the settings file")
	GameSettings.intBike = 4
	ctlTitle.bike_changed.emit()
	ctlTitle._show_gear(true)
	await _frames(2)
	_expect(nodBike.arrPaint.is_empty() and nodBike.dicTune.is_empty() and nodCard._nodModel is SidecarModel and nodCard._btnLevel.disabled, "another class is as it comes")
	await _picture("gear_sidecar")
	GameSettings.intBike = 0
	ctlTitle.bike_changed.emit()
	nodCard.refresh()
	_expect(nodBike.nodModel.colours() != arrPlain and not nodCard._btnLevel.disabled, "and the first one still has its own")
	nodCard._btnPlain.pressed.emit()
	nodCard._btnLevel.pressed.emit()
	nodCard.settle()
	_expect(nodBike.nodModel.colours() == arrPlain and is_equal_approx(nodBike.fltTopSpeed, fltTop) and nodCard._lblLap.text == strLap and BikeSetup.dicPaint.is_empty() and BikeSetup.dicDials.is_empty(), "one press each brings back what it came with")


## The rest of the title card: the gear by the bike, and the way to the maps card, to the build card and back.
func _check_front(nodMain: Main, ctlTitle: TitleMenu) -> void:
	var recCard: Rect2 = ctlTitle._pnlCard.get_global_rect()
	_expect(not recCard.intersects(ctlTitle._pnlCorner.get_global_rect()) and Rect2(Vector2.ZERO, ctlTitle.size).encloses(ctlTitle._pnlCorner.get_global_rect()) and is_equal_approx(recCard.size.y, TitleMenu.FLT_HIGH), "the card %s, and the map in the corner %s" % [recCard, ctlTitle._pnlCorner.get_global_rect()])
	ctlTitle._btnGear.pressed.emit()
	await _frames(2)
	_expect(ctlTitle._pnlGear.visible and ctlTitle._pnlGear._lblName.text == MotorbikeController.ARR_CLASS_NAMES[GameSettings.intBike] and not ctlTitle._pnlGear.get_global_rect().intersects(recCard) and Rect2(Vector2.ZERO, ctlTitle.size).encloses(ctlTitle._pnlGear.get_global_rect()) and not ctlTitle._pnlCorner.visible, "the gear opens beside it, in place of the corner: %s" % ctlTitle._pnlGear.get_global_rect())
	await _picture("gear")
	ctlTitle._pnlGear._sldHelp.value = 0.6
	_expect(is_equal_approx(nodMain.nodBike.fltHelp, 0.6), "with the riding help")
	ctlTitle._pnlGear._sldHelp.value = 0.0
	await _check_setup(nodMain, ctlTitle)
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(not ctlTitle._pnlGear.visible and ctlTitle._pnlCard.visible, "Esc shuts it")
	ctlTitle._btnMaps.pressed.emit()
	await _frames(2)
	_expect(ctlTitle._nodMaps.visible and ctlTitle.in_card() and not ctlTitle._pnlCard.visible and not ctlTitle._pnlCorner.visible and ctlTitle._nodMaps._objPicked.intSeed == GameSettings.intSeed, "Change map, with the one in use picked")
	await _picture("maps")
	ctlTitle._nodMaps._btnBuild.pressed.emit()
	await _frames(2)
	_expect(ctlTitle._nodBuild.visible and not ctlTitle._nodMaps.visible, "from there to building one")
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(ctlTitle._nodMaps.visible and not ctlTitle._nodBuild.visible, "Esc leaves that for the maps")
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(ctlTitle._pnlCard.visible and not ctlTitle.in_card() and not nodMain.needs_loading(), "and those for the title card, with the same map")
	# Freely, on an island: its streets are always there.
	ctlTitle._arrKinds[3].pressed.emit()
	await _frames(2)
	_expect(nodMain.bolFree and ctlTitle._btnRide.text == "Ride freely" and ctlTitle._lblPick.text == "Start" and ctlTitle._lblStart.text.begins_with("Already") and not ctlTitle._rowRoute.visible, "a free ride, with nothing to load")
	await _picture("title_free")
	ctlTitle._arrKinds[0].pressed.emit()
	await _frames(2)
	_expect(not nodMain.bolFree and ctlTitle._lblPick.text == "Route", "and practice again")


func _check_menus(intOther: int) -> void:
	var nodMain: Main = current_scene as Main
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	_expect(ctlTitle != null and nodMain.nodTitle.current and not nodMain.nodHud.visible, "the title screen comes up over its own camera")
	await _picture("title")
	_expect(not GameSettings.bolReadout, "the debug read-out is hidden at first")
	_press(KEY_B)
	await _frames(2)
	_expect(nodMain.nodBike.objRoute == null, "the riding keys do nothing there")
	await _check_bikes(nodMain, ctlTitle)
	# The time of day and the route.
	for intTime: int in GameSettings.ARR_TIME_HOURS.size():
		GameSettings.intTime = intTime
		nodMain.use_time()
		await _frames(4)
		await _picture("time_%s" % GameSettings.ARR_TIME_NAMES[intTime].to_snake_case())
		_expect(nodMain.nodSun.rotation_degrees.is_equal_approx(DayLight.at(GameSettings.hour()).sun) and (nodMain.nodRoads.matRoad.get_shader_parameter("sun_direction") as Vector3).is_equal_approx(nodMain.nodSun.global_basis.z), "%s lights the scene and the roads" % GameSettings.ARR_TIME_NAMES[intTime])
		_expect(nodMain.nodBike.nodModel.bolHeadlight == (float(DayLight.at(GameSettings.hour()).lamp) > 0.5), "the headlight is %s" % ("on" if nodMain.nodBike.nodModel.bolHeadlight else "off"))
	_check_day()
	GameSettings.intTime = 2
	nodMain.use_time()
	_check_seasons()
	await _check_about(ctlTitle)
	await _check_friends(nodMain, ctlTitle)
	ctlTitle._optRoute.select(3)
	ctlTitle._optRoute.item_selected.emit(3)
	_expect(nodMain.intRoute == 3 and ctlTitle._lblRoute.text.contains("20.3"), "another route: %s" % ctlTitle._lblRoute.text)
	ctlTitle._chkBack.button_pressed = true
	_expect(GameSettings.bolBack and nodMain.is_back() and nodMain.nodGhost.objRoute.strName == "Northern plain lap backwards" and ctlTitle._lblRouteName.text == "Northern plain lap backwards"
			and nodMain.nodStats.dicRoutes.has("Northern plain lap backwards") and ctlTitle._lblRoute.text.contains("a lap"), "and backwards: %s" % ctlTitle._lblRoute.text)
	_expect(ctlTitle._pnlGear._lblLap.text.contains("Northern plain lap backwards: about %s" % RideStats.time_text(nodMain.chosen_route().fltLapTime)), "the gear tells of the lap backwards: %s" % ctlTitle._pnlGear._lblLap.text)
	ctlTitle._on_kind(3)
	_expect(not ctlTitle._chkBack.visible and not nodMain.is_back(), "but not on a free ride")
	ctlTitle._on_kind(0)
	_expect(ctlTitle._chkBack.visible and ctlTitle._chkBack.button_pressed and nodMain.is_back(), "and is as it was after one")
	await _picture("title_backwards")
	ctlTitle._chkBack.button_pressed = false
	_expect(not nodMain.is_back(), "and forwards again")
	ctlTitle._optRoute.item_selected.emit(0)
	# Options.
	ctlTitle._show_options()
	await _frames(2)
	await _picture("options")
	var recCard: Rect2 = ctlTitle._nodOptions.get_global_rect()
	_expect(Rect2(Vector2.ZERO, ctlTitle.size).encloses(recCard), "the options fit on the screen (%s)" % recCard)
	var fltNormal: float = nodMain._fltShadows
	GameSettings.intShadows = 1
	GameSettings.intCamera = 2
	GameSettings.intDetail = 0
	GameSettings.intSmooth = 2
	GameSettings.intLimit = 2
	GameSettings.fltSharp = 0.5
	GameSettings.bolReadout = true
	ctlTitle._nodOptions._change()
	_expect(is_equal_approx(nodMain.nodSun.directional_shadow_max_distance, fltNormal * 0.5) and nodMain.nodSun.shadow_enabled, "shorter shadows")
	_expect(nodMain.nodBike.fltChaseFar > nodMain._fltFar and nodMain.nodTerrain.view_cells == 5 and root.msaa_3d == Viewport.MSAA_4X and Engine.max_fps == 60 and (nodMain.nodHud.get_node("ViewHud") as Label).visible, "camera, detail, edges, frame limit and read-out")
	_expect(is_equal_approx(root.scaling_3d_scale, 0.5), "half sharpness")
	GameSettings.fltSharp = 1.0
	GameSettings.intDetail = 3
	GameSettings.intClouds = 0
	GameSettings.intShadows = 0
	ctlTitle._nodOptions._change()
	_expect(nodMain.nodTerrain.view_cells == 3 and nodMain.nodSides.fltNear < 500.0 and nodMain.nodClouds.cloud_steps < 16 and root.scaling_3d_scale == 1.0, "the detail for phones, and full sharpness")
	_expect(not nodMain.nodSun.shadow_enabled, "shadows off")
	var fltFar: Array[float] = []
	for intFar: int in GameSettings.ARR_FAR_NAMES.size():
		GameSettings.intFar = intFar
		nodMain.use_options()
		fltFar.append_array([nodMain.nodTerrain.tree_cast_strength, nodMain.nodTerrain.tree_sun_shade_strength])
	_expect(fltFar[0] + fltFar[1] + fltFar[3] + fltFar[4] == 0.0 and minf(minf(fltFar[2], fltFar[5]), minf(fltFar[6], fltFar[7])) > 0.0, "shadows of far trees: off, on the ground, on the trees, both")
	GameSettings.fltHelp = RoadBike.FLT_EASY
	GameSettings.intMap = RouteMap.View.OFF
	GameSettings.bolGhost = true
	ctlTitle._nodOptions._change()
	_expect(nodMain.nodBike.fltHelp == RoadBike.FLT_EASY and not nodMain.nodMap.visible and nodMain.nodGhost.bolOn, "easy mode, no map, and the ghost on")
	GameSettings.intMap = RouteMap.View.ZOOMED
	GameSettings.intZoom = 4
	GameSettings.intDials = 3
	ctlTitle._nodOptions._change()
	_expect(is_equal_approx(nodMain.nodMap.ahead(), RouteMap.FLT_MILE * 2.0) and nodMain.nodMap.size == RouteMap.VC2_ZOOMED and nodMain.nodDials.size.y > nodMain.nodDials.fltDiameter, "the zoomed map with 2 miles, and large dials")
	GameSettings.intZoom = 2
	GameSettings.intDials = 2
	GameSettings.fltHelp = 0.0
	GameSettings.intMap = RouteMap.View.FULL
	GameSettings.bolGhost = false
	GameSettings.intShadows = 2
	GameSettings.intCamera = 1
	GameSettings.intDetail = 1
	GameSettings.intClouds = 2
	GameSettings.intSmooth = 1
	GameSettings.intLimit = 0
	GameSettings.bolReadout = false
	GameSettings.intTrees = 0
	ctlTitle._nodOptions._change()
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(is_equal_approx(nodMain.nodSun.directional_shadow_max_distance, fltNormal) and ctlTitle._pnlCard.visible, "all back to normal, and Esc leaves the options")
	_expect(nodMain.needs_loading() and ctlTitle._lblStart.text.begins_with("Loads the new tree distance first"), "a new tree distance has to load the island again: %s" % ctlTitle._lblStart.text)
	GameSettings.intTrees = 1
	ctlTitle._show_choices()
	_expect(ctlTitle._btnRide.text == "Ride" and ctlTitle._lblStart.text.begins_with("Already loaded"), "and back it does not")
	await _check_front(nodMain, ctlTitle)
	# Riding and pausing.
	ctlTitle._btnRide.pressed.emit()
	await _frames(2)
	_expect(nodMain.nodLoading.is_covering() and nodMain.nodBike.objRoute != null and nodMain.nodBike.fltClock == 0.0, "Ride waits for the ground, with the clock stopped")
	await _loaded()
	await _frames(5)
	_expect(nodMain.nodBike.is_processing() and nodMain.nodBike.nodCamera.current and nodMain.nodHud.visible and nodMain._ctlMenu == null, "then you are on the bike")
	_expect(nodMain.nodMap.is_visible_in_tree() and not nodMain.nodGhost.bolOn and nodMain.nodGhost._bolGood, "with the map, no ghost, and the lap being recorded")
	var lblReadout: Label = nodMain.nodHud.get_node("ViewHud") as Label
	var bolHidden: bool = not lblReadout.is_visible_in_tree()
	_press(KEY_F3)
	await _frames(2)
	_expect(bolHidden and lblReadout.is_visible_in_tree() and GameSettings.bolReadout, "F3 shows the read-out")
	_press(KEY_F3)
	await _frames(2)
	_expect(not lblReadout.is_visible_in_tree() and not GameSettings.bolReadout, "and hides it")
	_expect(nodMain.nodDials.is_visible_in_tree() and not nodMain.nodDials.get_global_rect().intersects(nodMain.nodMap.get_global_rect()), "the dials, clear of the map")
	var arrViews: Array[int] = []
	for intPress: int in 3:
		_press(KEY_M)
		await _frames(2)
		arrViews.append(nodMain.nodMap.intView if nodMain.nodMap.visible else RouteMap.View.OFF)
		if intPress == 0:
			await _picture("zoomed")
	_expect(arrViews == [RouteMap.View.ZOOMED, RouteMap.View.OFF, RouteMap.View.FULL], "M: zoomed, off, and the whole route again")
	_press(KEY_F)
	await _frames(2)
	_expect(nodMain.nodBike.fltHelp == RoadBike.FLT_EASY and GameSettings.fltHelp == RoadBike.FLT_EASY, "F asks for help")
	_press(KEY_F)
	_press(KEY_F)
	await _frames(2)
	_expect(nodMain.nodBike.fltHelp == 0.0, "and round to riding alone")
	await _picture("ride")
	await _check_touch(nodMain)
	_press(KEY_ESCAPE)
	await _frames(2)
	var fltClock: float = nodMain.nodBike.fltClock
	await _frames(10)
	_expect(paused and nodMain._ctlMenu is PauseMenu and nodMain.nodBike.fltClock == fltClock, "Esc pauses, and the clock with it")
	var pnlCard: PanelContainer = (nodMain._ctlMenu as PauseMenu)._pnlCard
	_expect(Rect2(Vector2.ZERO, (nodMain._ctlMenu as Control).size).encloses(pnlCard.get_global_rect()) and pnlCard.size.x > 900.0, "the card with the numbers fits on the screen (%s)" % pnlCard.get_global_rect())
	await _picture("pause")
	_press(KEY_ESCAPE)
	await _frames(3)
	_expect(not paused and nodMain._ctlMenu == null and nodMain.nodBike.fltClock > fltClock, "Esc carries on")
	_expect(nodMain.nodMap._lblTime.is_visible_in_tree() and nodMain.nodMap._lblTime.text == RideStats.time_text(nodMain.nodBike.fltClock), "the lap time on the map: %s" % nodMain.nodMap._lblTime.text)
	_press(KEY_TAB)
	await _frames(2)
	_expect(paused and nodMain._ctlMenu is PauseMenu, "Tab pauses as well")
	(nodMain._ctlMenu as PauseMenu)._show_options()
	await _frames(2)
	_press(KEY_TAB)
	await _frames(2)
	_expect(paused and (nodMain._ctlMenu as PauseMenu)._nodOptions.visible, "in the options Tab goes to the next one")
	_press(KEY_ESCAPE)
	await _frames(2)
	_press(KEY_TAB)
	await _frames(3)
	_expect(not paused and nodMain._ctlMenu == null, "and on the card it carries on")
	nodMain.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_expect(paused and nodMain._ctlMenu is PauseMenu, "going back on Android pauses too")
	nodMain.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_expect(not paused and nodMain._ctlMenu == null, "and going back again carries on")
	_press(KEY_ESCAPE)
	await _frames(2)
	(nodMain._ctlMenu as PauseMenu).restart_pressed.emit()
	await _loaded()
	_expect(not paused and nodMain.nodBike.fltAlong < 1.0 and nodMain.nodBike.objRoute != null, "back to the start of the route")
	_press(KEY_ESCAPE)
	await _frames(2)
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _loaded()
	_expect(nodMain._ctlMenu is TitleMenu and nodMain.nodTitle.current and nodMain.nodBike.objRoute == null and not paused, "back to the title screen")
	# The line about saved files.
	var nodLoading: LoadingScreen = nodMain.nodLoading
	var resIsland: IslandSettings = nodMain.nodTerrain.settings as IslandSettings
	var arrWas: Array[bool] = [resIsland.bolMapWasSaved, resIsland.objRoads.bolWasSaved]
	nodLoading._lblNote.text = ""
	resIsland.bolMapWasSaved = false
	resIsland.objRoads.bolWasSaved = false
	nodLoading._on_stage(2, 3, "")
	var bolSilent: bool = nodLoading._lblNote.text.is_empty()
	resIsland.bolMapWasSaved = true
	resIsland.objRoads.bolWasSaved = true
	nodLoading._on_stage(2, 3, "")
	_expect(bolSilent and nodLoading._lblNote.text == "Saved files found and loaded: Isle of Merrin and its roads", "a saved island is announced, a new one is not")
	resIsland.bolMapWasSaved = arrWas[0]
	resIsland.objRoads.bolWasSaved = arrWas[1]
	nodLoading._lblNote.text = ""
	(nodMain._ctlMenu as TitleMenu).look_pressed.emit()
	await _loaded()
	_expect(nodMain.nodCamera.current and nodMain.bolPlaying, "looking round with the fly camera")
	_press(KEY_TAB)
	await _frames(2)
	_expect(not paused and nodMain._ctlMenu == null and nodMain.nodCamera._bolLooking and not nodMain.nodMap._lblTime.visible, "where Tab still looks, and the map has no lap time")
	_press(KEY_TAB)
	await _frames(2)
	GameSettings.intTouch = 1
	await _frames(2)
	_touch(0, _touch_spot(nodMain, TouchControls.Zone.PAUSE), true)
	await _frames(2)
	_expect(paused and nodMain._ctlMenu is PauseMenu, "which the pause button on the screen also leaves")
	_touch(0, Vector2.ZERO, false)
	GameSettings.intTouch = 2
	_press(KEY_ESCAPE)
	await _frames(2)
	_press(KEY_ESCAPE)
	await _frames(2)
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _loaded()
	# Every route starts, however far from the title screen's view: the world's origin moves there once.
	var intMoves: Array[int] = [0]
	nodMain.nodTerrain.origin_shifted.connect(func(_vc3Offset: Vector3) -> void: intMoves[0] += 1)
	for intRoute: int in nodMain.get_net().arrRoutes.size():
		nodMain.choose_route(intRoute)
		intMoves[0] = 0
		nodMain.start_ride()
		while nodMain.nodLoading.is_covering() and intMoves[0] < 5:
			root.disable_3d = true
			await process_frame
		root.disable_3d = false
		_expect(intMoves[0] < 5, "%s starts" % nodMain.get_net().arrRoutes[intRoute].strName)
		nodMain._to_title()
		nodMain.nodLoading.cover()
		await _loaded()
	# Another island.
	var vc2Bay: Vector2 = (nodMain.nodTerrain.settings as IslandSettings).vc2Bay
	ctlTitle = nodMain._ctlMenu as TitleMenu
	GameSettings.use_phone_settings() # Loaded the way a phone does.
	ctlTitle._use_map("", intOther, 2)
	_expect(ctlTitle._lblMap.text == IslandList.title_of(intOther) and ctlTitle._btnRide.text == "Ride" and not ctlTitle._btnRide.disabled and ctlTitle._lblStart.text.contains("%s first" % IslandList.title_of(intOther)) and ctlTitle._optRoute.selected == 2, "another island is picked, with a route, and nothing is loaded yet: %s" % ctlTitle._lblStart.text)
	await _frames(2)
	await _picture("seed")
	GameSettings.intSeason = 4
	GameSettings.intWeather = Weather.Mode.WET
	ctlTitle._btnRide.pressed.emit()
	await _frames(3)
	await _loaded()
	nodMain = current_scene as Main
	_expect(nodMain.bolPlaying and nodMain.nodBike.objRoute != null and nodMain.intRoute == 2 and nodMain._ctlMenu == null and Main.enmAfter == Main.After.TITLE, "one press loads it and gets on the bike")
	_press(KEY_ESCAPE)
	await _frames(2)
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _loaded()
	_expect(nodMain.nodTerrain.settings.seed == intOther and (nodMain.nodTerrain.settings as IslandSettings).vc2Bay != vc2Bay and nodMain._ctlMenu is TitleMenu, "a different island, and back to the title screen")
	_expect(nodMain.nodTerrain.cell_resolution == 32 and nodMain.nodTerrain.water_material.shader.resource_path.ends_with("sea_light.gdshader") and not nodMain.nodSun.shadow_enabled and not nodMain.needs_loading(), "with the settings of a phone")
	_expect((load("res://game/island/island.tres") as IslandSettings).seed == 1, "the island in the project is untouched")
	await _picture("other_island")
	GameSettings.intRoute = 0
	nodMain.choose_route(0)
	await _check_outside(nodMain)
	GameSettings.intSeed = GameSettings.INT_FIRST_SEED


## The seasons of the year and the length of their days.
func _check_seasons() -> void:
	var arrMonths: Array[Seasons.Season] = []
	for intMonth: int in [12, 2, 3, 5, 6, 8, 9, 11]:
		arrMonths.append(Seasons.from_month(intMonth))
	_expect(arrMonths == [Seasons.Season.WINTER, Seasons.Season.WINTER, Seasons.Season.SPRING, Seasons.Season.SPRING, Seasons.Season.SUMMER, Seasons.Season.SUMMER, Seasons.Season.AUTUMN, Seasons.Season.AUTUMN], "each month has its season")
	var bolSame: bool = true
	var bolRises: bool = true
	for intMinute: int in 24 * 60:
		var fltHour: float = float(intMinute) / 60.0
		bolSame = bolSame and is_equal_approx(DayLight.table_hour(fltHour, DayLight.FLT_SUNRISE, DayLight.FLT_SUNSET), fltHour)
		var fltWinter: float = DayLight.table_hour(fltHour, 8.4, 16.0)
		bolRises = bolRises and fltWinter >= 0.0 and fltWinter < 24.0 and (float(DayLight.at(fltWinter).lamp) < 0.5) == (fltHour > 8.5 and fltHour < 16.0 - 0.2) or absf(fltHour - 8.5) < 0.2 or absf(fltHour - 15.8) < 0.4
	_expect(bolSame and bolRises, "a summer's day as it was, and a winter's from about 8:25 to 16:00")


func _check_about(ctlTitle: TitleMenu) -> void:
	ctlTitle._btnAbout.pressed.emit()
	await _frames(3)
	var ctlAbout: AboutMenu = ctlTitle._nodAbout
	var strAll: String = ""
	var strLinks: String = ""
	for ctlLine: Node in ctlAbout._boxText.get_children():
		strAll += (ctlLine as Label).text + "\n" if ctlLine is Label else ""
		strLinks += (ctlLine as LinkButton).uri + "\n" if ctlLine is LinkButton else ""
	_expect(ctlAbout.visible and not ctlTitle._pnlCard.visible and Rect2(Vector2.ZERO, ctlTitle.size).encloses(ctlAbout.get_global_rect()), "the About page, all on the screen (%s)" % ctlAbout.get_global_rect())
	_expect(strAll.contains("Map data © OpenStreetMap contributors\n") and strAll.contains("Available under the Open Database License (openstreetmap.org/copyright)") and strLinks.contains(AboutMenu.STR_OSM), "with whose map data it is, and a link")
	_expect(strAll.contains("Godot Engine") and strAll.contains("Permission is hereby granted") and strAll.contains(str(ProjectSettings.get_setting("application/config/version"))), "Godot's licence, and the version")
	await _picture("about")
	ctlAbout._btnParts.pressed.emit()
	await _frames(3)
	_press(KEY_PAGEDOWN)
	await _frames(2)
	_expect(ctlAbout._boxText.get_child_count() > 100 and ctlAbout._scrText.scroll_vertical > 0, "what Godot is made with, and it scrolls")
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(ctlTitle._pnlCard.visible and not ctlAbout.visible, "Esc leaves it")
	var arrLines: Array[String] = AboutMenu.place_lines({"lat": 1.5, "lon": -0.25, "release": "May", "credits": ["Map data © OpenStreetMap contributors", "Heights: someone"], "warning": "Mine"})
	_expect(arrLines == ["Middle of the map: 1.50000° north, 0.25000° west", "Map data of May", "Heights: someone", "Mine"], "a place's position and its other credits: %s" % "; ".join(arrLines))


## A time trial and a race, from the title card to the results and back. (tools/race_check.gd rides them for real: here everybody is
## set down near the finish.)
func _check_events(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	_expect(ctlTitle._arrKinds.size() == 4 and ctlTitle._arrKinds[0].button_pressed and not ctlTitle._rowRoute.visible and not ctlTitle._rowRivals.visible, "practice at first, without laps or rivals to pick")
	for intKind: int in [RaceEvent.Kind.RACE, RaceEvent.Kind.TRIAL]:
		var bolRace: bool = intKind == RaceEvent.Kind.RACE
		var strKind: String = "race" if bolRace else "trial"
		ctlTitle = nodMain._ctlMenu as TitleMenu
		ctlTitle._arrKinds[intKind].pressed.emit()
		ctlTitle._optLaps.select(1)
		ctlTitle._optLaps.item_selected.emit(1)
		await _frames(2)
		_expect(ctlTitle._pnlCard.size.y < 880.0 and ctlTitle._rowRoute.visible and ctlTitle._rowRivals.visible == bolRace, "the %s on the title card, which still fits: %s, \"%s\"" % [strKind, ctlTitle._pnlCard.get_global_rect(), ctlTitle._lblRoute.text])
		await _picture("title_" + strKind)
		ctlTitle._btnRide.pressed.emit()
		await _frames(2)
		_expect(nodRace.enmState == RaceEvent.State.READY and nodRace.intLaps == 2 and nodRace.arrRiders.size() == (4 if bolRace else 1), "it is set up behind the loading screen")
		await _loaded()
		await _frames(3)
		var ctlHud: RaceHud = nodMain.nodHud.get_node("RaceHud") as RaceHud
		_expect(nodRace.enmState == RaceEvent.State.COUNTING and ctlHud._lblBig.text == "3" and ctlHud._pnlTop.is_visible_in_tree(), "the countdown, once the ground is there")
		await _picture("start_" + strKind)
		_expect(ctlHud._pnlTop.get_global_rect().size.y < 100.0 and not ctlHud._pnlTop.get_global_rect().intersects(nodMain.nodMap.get_global_rect()), "with \"%s\" along the top" % ctlHud._lblMain.text)
		_press(KEY_B)
		_press(KEY_N)
		_press(KEY_R)
		await _frames(2)
		_expect(nodMain.nodBike.objRoute == nodRace.objRoute and nodMain.nodRide.objRoute == null, "B, N and R do nothing now")
		_press(KEY_ESCAPE)
		await _frames(2)
		_expect(paused and (nodMain._ctlMenu as PauseMenu).strEvent == strKind.replace("trial", "time trial"), "it can be paused")
		await _picture("pause_" + strKind)
		(nodMain._ctlMenu as PauseMenu).restart_pressed.emit()
		await _loaded()
		_expect(nodRace.enmState == RaceEvent.State.COUNTING and nodRace.arrRiders.size() == (4 if bolRace else 1) and nodRace.get_child_count() == nodRace.arrRiders.size() - 1, "and started again, with new rivals")
		_move_event(nodMain, 3.2)
		_expect(not nodMain.nodBike.bolHeld and ctlHud._lblBig.text == "GO!", "Go")
		if bolRace:
			_expect(nodMain.nodMap._arrRivals.size() == 3, "three dots on the map")
			_move_event(nodMain, 4.0)
			await _frames(1)
			await _picture("riding_race")
		for intLap: int in 2: # Near the line, the player in front of two of them.
			for intRider: int in nodRace.arrRiders.size():
				_set_down(nodRace.arrRiders[intRider], [-150.0, -120.0, -190.0, -260.0][intRider], 45.0)
			_move_event(nodMain, 2.0)
			if intLap == 0 and bolRace:
				await _frames(1)
				await _picture("bunch_race")
			_move_event(nodMain, 4.5)
			await _frames(1)
			if intLap == 0:
				_expect(ctlHud._lblWhere.visible and ctlHud._lblWhere.text.begins_with("Lap 1"), "over the line: \"%s\", \"%s\"" % [ctlHud._lblWhere.text, ctlHud._lblSplit.text])
				await _picture("split_" + strKind)
		_expect(nodRace.enmState == RaceEvent.State.FINISHED and not nodMain.can_pause() and nodMain.nodBike.is_auto(), "two laps, and the bike rides on by itself")
		await _picture("flag_" + strKind)
		while nodMain._ctlMenu == null:
			await process_frame
		await _frames(2)
		var ctlResults: ResultsCard = nodMain._ctlMenu as ResultsCard
		_expect(ctlResults._pnlCard.size.y < 880.0, "then the results, which fit: %s" % ctlResults._pnlCard.get_global_rect())
		await _picture("results_" + strKind)
		if bolRace:
			_expect(ctlResults._grdRiders.get_child_count() == 16 and nodRace.place_of(nodRace.objPlayer) == 2, "with all four, and the player second")
			ctlResults.again_pressed.emit()
			await _loaded()
			_expect(nodRace.enmState == RaceEvent.State.COUNTING and is_equal_approx(nodMain.nodBike.fltHelp, GameSettings.fltHelp) and nodMain.nodBike.bolInputEnabled and nodRace.objPlayer.fltLaps.is_empty(), "racing again starts afresh, with the player's own help")
			_press(KEY_ESCAPE)
			await _frames(2)
			(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
		else:
			_press(KEY_ESCAPE)
		await _loaded()
		_expect(nodMain._ctlMenu is TitleMenu and not nodRace.is_on() and nodRace.get_child_count() == 0, "back on the title card, and the event is gone")
	ctlTitle = nodMain._ctlMenu as TitleMenu
	_expect(ctlTitle._lblTotal.text.ends_with(" miles in all"), "how far it is altogether: %s" % ctlTitle._lblTotal.text)
	_expect(ctlTitle._lblRoute.text.contains("Best "), "with the time to beat: \"%s\"" % ctlTitle._lblRoute.text)
	await _check_stops(nodMain)
	ctlTitle = nodMain._ctlMenu as TitleMenu
	ctlTitle._arrKinds[0].pressed.emit()
	GameSettings.intLaps = 3
	nodMain.nodMap._show_time(nodMain.nodBike) # (Hidden here, it still has room for the lap time.)


## Pit stops: the choice for three laps or more, the pits by the road and the display while riding, a job by its key, and all of
## it gone again on the title card.
func _check_stops(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	var nodBike: RoadBike = nodMain.nodBike
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	var ctlPits: PitHud = nodMain.nodHud.get_node("PitHud") as PitHud
	ctlTitle._arrKinds[RaceEvent.Kind.RACE].pressed.emit()
	var bolFew: bool = ctlTitle._chkStops.visible
	ctlTitle._optLaps.select(2)
	ctlTitle._optLaps.item_selected.emit(2)
	await _frames(2)
	_expect(not bolFew and ctlTitle._chkStops.visible and not ctlTitle._chkStops.button_pressed and not GameSettings.bolStops, "pit stops can be picked from three laps on, and are off at first")
	_expect(nodMain.nodPits.get_child_count() == 0 and not ctlPits.visible, "no pits by the road until then")
	ctlTitle._chkStops.button_pressed = true
	await _frames(2)
	GameSettings.bolStops = false
	GameSettings.load_settings()
	_expect(GameSettings.bolStops and ctlTitle._pnlCard.size.y < 880.0, "picked, it is saved, and the card fits: %s" % ctlTitle._pnlCard.get_global_rect())
	await _picture("title_stops")
	ctlTitle._btnRide.pressed.emit()
	await _loaded()
	await _frames(3)
	_expect(nodRace.bolStops and nodBike.objNeeds != null and nodMain.nodPits.get_child_count() > 5 and ctlPits.is_visible_in_tree() and not ctlPits._pnlJobs.visible, "the pits and the display are there")
	_expect(not ctlPits._arrBars[2].get_global_rect().intersects(nodMain.nodMap.get_global_rect()), "clear of the map")
	_move_event(nodMain, 3.2)
	# Set down in the bay with half a tank, standing.
	_stand_in(nodMain, PitBay.ARR_BOXES[0], PitBay.FLT_BOX_OUT)
	nodBike.fltThrottleOverride = 0.0
	nodBike.fltBrakeOverride = 1.0
	nodBike.objNeeds.fltFuel = 0.5
	nodBike.bolUseOverride = true
	await _frames(3)
	_expect(nodBike.is_in_bay() and ctlPits._pnlJobs.visible and ctlPits._arrButtons[0].text.begins_with("1"), "in the bay, the card with the jobs: %s" % ctlPits._pnlJobs.get_global_rect())
	Input.action_press("pit_fuel")
	await _frames(20)
	_expect(nodBike.objNeeds.fltFuel > 0.5 and nodBike.objNeeds.intDoing == RideNeeds.Job.FUEL, "fuel goes in while its key is held")
	await _picture("pit_jobs")
	Input.action_release("pit_fuel")
	await _frames(3)
	var fltHas: float = nodBike.objNeeds.fltFuel
	await _frames(5)
	_expect(is_equal_approx(nodBike.objNeeds.fltFuel, fltHas) and nodBike.objNeeds.intDoing < 0, "and stops when it is let go")
	nodBike.bolUseOverride = false
	_press(KEY_ESCAPE)
	await _frames(2)
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _loaded()
	_expect(nodMain._ctlMenu is TitleMenu and nodBike.objNeeds == null and not nodRace.bolStops and nodMain.nodPits.get_child_count() == 0 and not ctlPits.visible, "back on the title card it is all gone")
	(nodMain._ctlMenu as TitleMenu)._chkStops.button_pressed = false


## Sets the player down in the bay, so far into it and out from the road.
func _stand_in(nodMain: Main, fltInto: float, fltOut: float) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var trnAt: Transform3D = nodBike.objRoute.objPit.place(fltInto, fltOut)
	var vc2Origin: Vector2 = nodMain.nodTerrain.get_origin()
	nodBike.fltAlong = nodBike.objRoute.objPit.along(fltInto)
	nodBike.place(Transform3D(Basis.looking_at(Vector3(-trnAt.basis.z.x, 0.0, -trnAt.basis.z.z)), trnAt.origin - Vector3(vc2Origin.x, 0.0, vc2Origin.y)))


## So many metres from the line on the same lap, already going.
func _set_down(objOne: RaceEvent.Rider, fltFrom: float, fltAtSpeed: float) -> void:
	var nodRides: RoadBike = objOne.nodRides
	nodRides.start(nodRides.objRoute, nodRides.objRoute.length() + fltFrom, fltAtSpeed, [0.0, 1.0, -1.0, 0.5][(current_scene as Main).nodRace.arrRiders.find(objOne)])
	nodRides.intLap = 1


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
	nodMain.nodMap._process(1.0 / 60.0)
	nodMain.nodBike.bolUseOverride = false


## The island loaded for a wet winter, and what the weather does to the bike.
func _check_outside(nodMain: Main) -> void:
	var nodWeather: Weather = nodMain.nodWeather
	_expect(nodMain.enmSeason == Seasons.Season.WINTER and nodMain.nodTerrain.tree_mesh != null and nodMain.nodTerrain.fields.color_a == (Seasons.look(Seasons.Season.WINTER).fields as Dictionary).color_a, "in winter colours")
	_expect(nodWeather.fltRoadWet == 1.0 and is_equal_approx(nodMain.nodBike.fltSurface, nodWeather.fltWetGrip) and nodWeather.falling_at(5.0).has(Seasons.Falling.SNOW) and not nodWeather.falling_at(5.0).has(Seasons.Falling.RAIN), "snow falls, and the road is soaked: %.0f%% of the grip" % (nodMain.nodBike.fltSurface * 100.0))
	_expect(nodMain.nodSun.light_energy < 0.6 * float(DayLight.at(GameSettings.hour()).energy) and nodMain.nodSky.environment.fog_density > 1.4e-5 * 3.0, "under a grey sky with haze")
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	GameSettings.intSeason = 3
	ctlTitle._show_choices()
	_expect(ctlTitle._btnRide.text == "Ride" and ctlTitle._lblStart.text.begins_with("Loads autumn first"), "another season is loaded first: %s" % ctlTitle._lblStart.text)
	GameSettings.intSeason = 4
	GameSettings.intWeather = Weather.Mode.DRY
	nodMain.use_options()
	_expect(nodMain.nodBike.fltSurface == 1.0 and nodWeather.fltRoadWet == 0.0 and nodWeather.fltBad == 0.0, "always dry: full grip, also in winter")
	GameSettings.intWeather = Weather.Mode.CHANGING
	nodMain.use_options()
	nodWeather.set_process(false)
	for enmSeason: Seasons.Season in [Seasons.Season.SUMMER, Seasons.Season.WINTER]:
		nodWeather.enmSeason = enmSeason
		nodWeather.fltHold = -1.0
		nodWeather.settle()
		var intWet: int = 0
		var fltDriest: float = 1.0
		for intStep: int in 40000: # Eleven hours.
			nodWeather.step(1.0)
			intWet += int(nodWeather.fltBad > 0.02)
			fltDriest = minf(fltDriest, nodWeather.fltRoadWet)
		var fltShare: float = float(Seasons.look(enmSeason).wet_share)
		_expect(absf(float(intWet) / 40000.0 - fltShare) < 0.12 and is_equal_approx(fltDriest, float(Seasons.look(enmSeason).least_wet)), "%s: bad weather %.0f%% of the time, the road at its driest %.0f%% wet" % [Seasons.ARR_NAMES[enmSeason], float(intWet) / 400.0, fltDriest * 100.0])
	nodWeather.enmSeason = Seasons.Season.SUMMER
	nodWeather.fltHold = 0.0
	nodWeather.settle()
	nodWeather.fltHold = 1.0
	var intSoak: int = 0
	while nodWeather.fltRoadWet < 1.0 and intSoak < 1000:
		nodWeather.step(1.0)
		intSoak += 1
	nodWeather.fltHold = 0.0
	var intDry: int = 0
	while nodWeather.fltRoadWet > 0.0 and intDry < 1000:
		nodWeather.step(1.0)
		intDry += 1
	_expect(intSoak > 30 and intSoak < 70 and intDry > 150 and intDry < 260, "rain soaks the road in %d s, and it dries in %d s" % [intSoak, intDry])
	nodWeather.enmSeason = Seasons.Season.WINTER
	nodWeather.fltHold = 1.0
	nodWeather.settle()
	nodWeather.set_process(true)
	ctlTitle.ride_pressed.emit()
	await _loaded()
	await _frames(5)
	_expect(nodMain.nodBike.bolTyreWarmth and nodMain.nodBike.bolWetLap and nodMain.nodBike.hold() < 0.7, "on the bike: cold tyres on a wet road, a lap for the wet table")
	_expect(nodMain.nodDials.road_word() == "wet road" and BikeDials.tyre_word(nodMain.nodBike.fltTyreHeat) == "cold", "which the tyre beside the dials says")
	await _picture("ride_winter")
	_press(KEY_ESCAPE)
	await _frames(2)
	await _picture("pause_winter")
	paused = false


## The on-screen controls, with two fingers at once.
func _check_touch(nodMain: Main) -> void:
	var ctlTouch: TouchControls = nodMain.nodHud.get_node("TouchControls") as TouchControls
	var nodBike: RoadBike = nodMain.nodBike
	GameSettings.intTouch = 2
	await _frames(2)
	_expect(not ctlTouch.visible, "no touch controls when they are off")
	GameSettings.intTouch = 1
	nodMain.use_options()
	await _frames(2)
	await _picture("touch")
	var recMap: Rect2 = nodMain.nodMap.get_global_rect()
	_expect(ctlTouch.visible and not recMap.has_point(_touch_spot(nodMain, TouchControls.Zone.THROTTLE)) and recMap.position.y < 100.0, "the touch controls, with the map out of their way")
	var bolClear: bool = nodMain.nodDials.is_visible_in_tree()
	for intView: int in [RouteMap.View.FULL, RouteMap.View.ZOOMED]:
		nodMain.nodMap.show_view(intView as RouteMap.View)
		await _frames(2)
		for arrButton: Array in ctlTouch.buttons().values():
			var recButton: Rect2 = Rect2(arrButton[0], Vector2.ZERO).grow(float(arrButton[1]))
			bolClear = bolClear and not recButton.intersects(nodMain.nodMap.get_global_rect()) and not recButton.intersects(nodMain.nodDials.get_global_rect())
	await _picture("touch_zoomed")
	nodMain.nodMap.show_view(RouteMap.View.FULL)
	_expect(bolClear, "the dials and both maps are clear of every button")
	_touch(0, _touch_spot(nodMain, TouchControls.Zone.THROTTLE), true)
	_touch(1, ctlTouch.size * Vector2(0.3, 0.5), true)
	await _frames(3)
	var fltSome: float = Input.get_axis("bike_left", "bike_right")
	_expect(nodBike.fltThrottle == 1.0 and fltSome < -0.3 and fltSome > -0.9, "one finger accelerates while another leans a little to the left (%.2f)" % fltSome)
	await _picture("touch_held")
	_slide(1, ctlTouch.size * Vector2(0.95, 0.5))
	await _frames(2)
	_expect(Input.get_axis("bike_left", "bike_right") == 1.0 and nodBike.fltThrottle == 1.0, "slid over to the right edge it leans fully right")
	_touch(0, Vector2.ZERO, false)
	_touch(1, Vector2.ZERO, false)
	_touch(0, _touch_spot(nodMain, TouchControls.Zone.BRAKE), true)
	await _frames(2)
	_expect(nodBike.fltThrottle == 0.0 and nodBike.fltBrake == 1.0 and Input.get_axis("bike_left", "bike_right") == 0.0, "let go, and the brake")
	var bolView: bool = nodBike.bolRiderView
	_touch(2, _touch_spot(nodMain, TouchControls.Zone.VIEW), true)
	_touch(2, Vector2.ZERO, false)
	await _frames(3)
	_expect(nodBike.bolRiderView != bolView, "the rider's view")
	nodBike.bolRiderView = bolView
	_touch(3, _touch_spot(nodMain, TouchControls.Zone.PAUSE), true)
	await _frames(2)
	_expect(paused and nodMain._ctlMenu is PauseMenu and not ctlTouch.visible and Input.get_action_strength("bike_brake") == 0.0, "pause, which lets go of everything")
	await _picture("touch_pause")
	(nodMain._ctlMenu as PauseMenu).resume_pressed.emit()
	await _frames(3)
	_expect(not paused and nodBike.fltBrake == 0.0, "and on again")
	GameSettings.intTouch = 2
	nodMain.use_options()
	await _frames(2)
	_expect(nodMain.nodMap.get_global_rect().position.y > 300.0, "the map goes back down without them")


func _touch_spot(nodMain: Main, intZone: TouchControls.Zone) -> Vector2:
	return (nodMain.nodHud.get_node("TouchControls") as TouchControls).buttons()[intZone][0]


func _touch(intFinger: int, vc2At: Vector2, bolDown: bool) -> void:
	var evTouch: InputEventScreenTouch = InputEventScreenTouch.new()
	evTouch.index = intFinger
	evTouch.position = vc2At
	evTouch.pressed = bolDown
	root.push_input(evTouch, true)


func _slide(intFinger: int, vc2At: Vector2) -> void:
	var evDrag: InputEventScreenDrag = InputEventScreenDrag.new()
	evDrag.index = intFinger
	evDrag.position = vc2At
	root.push_input(evDrag, true)


func _frames(intCount: int) -> void:
	for intFrame: int in intCount:
		await process_frame


func _press(intKey: Key) -> void:
	for bolDown: bool in [true, false]:
		var evKey: InputEventKey = InputEventKey.new()
		evKey.keycode = intKey
		evKey.physical_keycode = intKey
		evKey.pressed = bolDown
		root.push_input(evKey)


## Until the loading screen has gone.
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
	var ctlLoading: ColorRect = (current_scene as Main).nodLoading._ctlRoot
	var fltShown: float = ctlLoading.modulate.a
	ctlLoading.modulate.a = 0.0
	await _frames(2)
	await RenderingServer.frame_post_draw
	ctlLoading.modulate.a = fltShown
	root.get_texture().get_image().save_png(_strOut.path_join(strName + ".png"))
