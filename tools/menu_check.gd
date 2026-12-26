extends SceneTree
## Goes through the title, options and pause screens as a player would, and checks what each does:
## riding, pausing, looking round, the settings on the scene, saving them, and loading another seed.
## godot --headless --path . -s tools/menu_check.gd [-- --seed=2 --out=FOLDER]
## The player's own settings file is put back at the end. --out saves a picture of each screen (needs a
## display). Another seed takes about 20 seconds the first time.

const STR_TEST: String = "user://menu_check.cfg"

var _intBad: int = 0
var _strOut: String = ""


func _init() -> void:
	_run()


func _run() -> void:
	var intOther: int = 2
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intOther = int(strArg.trim_prefix("--seed="))
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_PATH) if bolHad else PackedByteArray()
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	_check_files()
	change_scene_to_file("res://game/main.tscn")
	await _loaded()
	await _check_menus(intOther)
	if bolHad:
		var objFile: FileAccess = FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE)
		objFile.store_buffer(bytHad)
		objFile.close()
	elif FileAccess.file_exists(GameSettings.STR_PATH):
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	print("[menu_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[menu_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _check_files() -> void:
	GameSettings.intSeed = 77
	GameSettings.intShadows = 1
	GameSettings.dicVolume.Music = 0.25
	GameSettings.save_settings(STR_TEST)
	GameSettings.intSeed = 1
	GameSettings.intShadows = 2
	GameSettings.dicVolume.Music = 0.6
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.intSeed == 77 and GameSettings.intShadows == 1 and is_equal_approx(GameSettings.dicVolume.Music, 0.25), "settings are saved and loaded")
	var cfgBad: ConfigFile = ConfigFile.new()
	cfgBad.set_value("race", "seed", "words")
	cfgBad.set_value("race", "route", 99)
	cfgBad.set_value("options", "shadows", -4)
	cfgBad.save(STR_TEST)
	GameSettings.load_settings(STR_TEST)
	_expect(GameSettings.intSeed == 77 and GameSettings.intRoute == 0 and GameSettings.intShadows == 1, "nonsense in the file is ignored")
	DirAccess.remove_absolute(STR_TEST)
	GameSettings.intSeed = 1
	GameSettings.intShadows = 2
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


func _check_menus(intOther: int) -> void:
	var nodMain: Main = current_scene as Main
	var ctlTitle: TitleMenu = nodMain._ctlMenu as TitleMenu
	_expect(ctlTitle != null and nodMain.nodTitle.current and not nodMain.nodHud.visible, "the title screen comes up over its own camera")
	await _picture("title")
	_expect(not GameSettings.bolReadout, "the debug read-out is hidden at first")
	_press(KEY_B)
	await _frames(2)
	_expect(nodMain.nodBike.objRoute == null, "the riding keys do nothing there")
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
	ctlTitle._optRoute.select(3)
	ctlTitle._optRoute.item_selected.emit(3)
	_expect(nodMain.intRoute == 3 and ctlTitle._lblRoute.text.contains("20.3"), "another route: %s" % ctlTitle._lblRoute.text)
	ctlTitle._optRoute.item_selected.emit(0)
	# Options.
	ctlTitle._show_options()
	await _frames(2)
	await _picture("options")
	var fltNormal: float = nodMain._fltShadows
	GameSettings.intShadows = 1
	GameSettings.intCamera = 2
	GameSettings.intDetail = 0
	GameSettings.intSmooth = 2
	GameSettings.intLimit = 2
	GameSettings.bolReadout = true
	ctlTitle._nodOptions._change()
	_expect(is_equal_approx(nodMain.nodSun.directional_shadow_max_distance, fltNormal * 0.5) and nodMain.nodSun.shadow_enabled, "shorter shadows")
	_expect(nodMain.nodBike.fltChaseFar > nodMain._fltFar and nodMain.nodTerrain.view_cells == 5 and root.msaa_3d == Viewport.MSAA_4X and Engine.max_fps == 60 and (nodMain.nodHud.get_node("ViewHud") as Label).visible, "camera, detail, edges, frame limit and read-out")
	GameSettings.intShadows = 0
	ctlTitle._nodOptions._change()
	_expect(not nodMain.nodSun.shadow_enabled, "shadows off")
	GameSettings.intHelp = RoadBike.Help.EASY
	GameSettings.bolMap = false
	GameSettings.bolGhost = true
	ctlTitle._nodOptions._change()
	_expect(nodMain.nodBike.intHelp == RoadBike.Help.EASY and not nodMain.nodMap.visible and nodMain.nodGhost.bolOn, "easy mode, no map, and the ghost on")
	GameSettings.intHelp = RoadBike.Help.NONE
	GameSettings.bolMap = true
	GameSettings.bolGhost = false
	GameSettings.intShadows = 2
	GameSettings.intCamera = 1
	GameSettings.intDetail = 1
	GameSettings.intSmooth = 1
	GameSettings.intLimit = 0
	GameSettings.bolReadout = false
	GameSettings.intTrees = 0
	ctlTitle._nodOptions._change()
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(is_equal_approx(nodMain.nodSun.directional_shadow_max_distance, fltNormal) and ctlTitle._pnlCard.visible, "all back to normal, and Esc leaves the options")
	_expect(nodMain.needs_loading() and ctlTitle._btnRide.text.begins_with("Load"), "a new tree distance asks to load the island again")
	GameSettings.intTrees = 1
	ctlTitle._show_choices()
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
	_press(KEY_F)
	await _frames(2)
	_expect(nodMain.nodBike.intHelp == RoadBike.Help.EASY and GameSettings.intHelp == RoadBike.Help.EASY, "F asks for help")
	_press(KEY_F)
	_press(KEY_F)
	await _frames(2)
	_expect(nodMain.nodBike.intHelp == RoadBike.Help.NONE, "and round to riding alone")
	await _picture("ride")
	_press(KEY_ESCAPE)
	await _frames(2)
	var fltClock: float = nodMain.nodBike.fltClock
	await _frames(10)
	_expect(paused and nodMain._ctlMenu is PauseMenu and nodMain.nodBike.fltClock == fltClock, "Esc pauses, and the clock with it")
	await _picture("pause")
	_press(KEY_ESCAPE)
	await _frames(3)
	_expect(not paused and nodMain._ctlMenu == null and nodMain.nodBike.fltClock > fltClock, "Esc carries on")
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
	(nodMain._ctlMenu as TitleMenu).look_pressed.emit()
	await _loaded()
	_expect(nodMain.nodCamera.current and nodMain.bolPlaying, "looking round with the fly camera")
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
	ctlTitle._spnSeed.value = intOther
	_expect(ctlTitle._btnRide.text == "Make island %d" % intOther and ctlTitle._btnLook.disabled, "another seed asks to make that island")
	await _frames(2)
	await _picture("seed")
	ctlTitle._btnRide.pressed.emit()
	await _frames(3)
	await _loaded()
	nodMain = current_scene as Main
	_expect(nodMain.nodTerrain.settings.seed == intOther and (nodMain.nodTerrain.settings as IslandSettings).vc2Bay != vc2Bay and nodMain._ctlMenu is TitleMenu, "a different island, back at the title screen")
	_expect((load("res://game/island/island.tres") as IslandSettings).seed == 1, "the island in the project is untouched")
	await _picture("other_island")
	GameSettings.intSeed = GameSettings.INT_FIRST_SEED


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
