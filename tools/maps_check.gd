extends SceneTree
## Checks what the menus know of maps (MapInfo), the maps card (MapsMenu) and the one that builds an island (BuildMenu); and the maps from a
## server (MapStore): what is made of its list, also a wrong one, and with a server fetching a map, noticing a newer one, not taking the
## player's own for an old one, and what is refused.
## godot --headless --path . -s tools/maps_check.gd [-- --server=http://localhost:5090 --files=FOLDER --out=FOLDER]
## --server is a running NoisyServer (JyveAFK/NoisyServer), --files its folder for these maps (files/noisyracer/maps), where this
## puts a small one for a moment. --out saves pictures of the cards with what else is there (needs a display). Building an island takes
## about 20 seconds. The player's own maps and settings stay as they are.

const STR_FILE: String = "maps-check.nrmap"
## An island nobody will have.
const INT_SEED: int = 424243

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var dicArgs: Dictionary[String, String] = {"server": "", "files": "", "out": ""}
	for strArg: String in OS.get_cmdline_user_args():
		dicArgs[strArg.get_slice("=", 0).trim_prefix("--")] = strArg.get_slice("=", 1)
	await process_frame # (Before that nothing is in the tree.)
	var strWas: String = IslandList.strFile
	IslandList.strFile = "user://maps_check_islands.cfg"
	_check_list()
	await _check_cards(dicArgs.out)
	if dicArgs.server.is_empty() or dicArgs.files.is_empty():
		print("[maps_check] no --server and --files given: the rest needs both")
	else:
		await _check_server(dicArgs.server, dicArgs.files)
		if not dicArgs.out.is_empty():
			await _take_pictures(dicArgs.server, dicArgs.out)
	if FileAccess.file_exists(IslandList.strFile):
		DirAccess.remove_absolute(IslandList.strFile)
	IslandList.strFile = strWas
	print("[maps_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[maps_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _check_list() -> void:
	var dicEntry: Dictionary = {"name": "old-town.nrmap", "bytes": 5.0, "hash": "x", "info": ""}
	var dicBare: Dictionary = MapStore._read(dicEntry)
	_expect(dicBare.title == "Old Town" and (dicBare.routes as Array).is_empty() and dicBare.picture == null, "a map without words of its own has its file's name")
	dicEntry.info = JSON.stringify({"name": 7, "about": ["x"], "wide": "x", "routes": [3, {"name": "Loop", "miles": 2.5, "line": [0, 0, 5, "x", 10, 20, 7]}, {}], "picture": "nonsense"})
	var dicOdd: Dictionary = MapStore._read(dicEntry)
	_expect(dicOdd.title == "Old Town" and dicOdd.about == "" and dicOdd.wide == 0.0 and dicOdd.picture == null, "nonsense in them does no harm")
	_expect((dicOdd.routes as Array).size() == 2 and dicOdd.land == Vector2.ZERO and MapInfo.size_text(dicOdd).is_empty() and dicOdd.routes[0].miles == 2.5 and dicOdd.routes[0].line == PackedVector2Array([Vector2.ZERO, Vector2(10.0, 20.0)]), "and what is good is kept")


## A map file with a slope from the sea up to 60 m and one route, there and back again on two roads.
static func _write_land(strPath: String) -> void:
	var intHeights: PackedInt32Array = PackedInt32Array()
	for intAt: int in 101 * 51:
		intHeights.append((intAt % 101) * 70)
	var arrRoads: Array[Dictionary] = []
	for intRoad: int in 2:
		var arrLine: Array[float] = []
		for intPoint: int in 101:
			arrLine.append_array([-400.0 + 8.0 * float(intPoint), 20.0, 100.0 * float(intRoad) * sin(PI * float(intPoint) / 100.0)])
		arrRoads.append({"name": "Road %d" % intRoad, "from": 0, "to": 1, "step": 8.0, "line": arrLine, "beside": []})
	var zipFile: ZIPPacker = ZIPPacker.new()
	zipFile.open(strPath)
	zipFile.start_file("map.json")
	zipFile.write_file(JSON.stringify({"format": PlaceMap.INT_FORMAT, "name": "Slope", "about": "A test", "based_on": "Nowhere", "wide": 101, "long": 51, "step": 10.0, "lowest": -10.0, "unit": 0.01, "sea": 0.0,
		"course": {"nodes": [{"name": "A", "x": -400.0, "y": 20.0, "z": 0.0, "turn": 26.0}, {"name": "B", "x": 400.0, "y": 20.0, "z": 0.0, "turn": 26.0}], "roads": arrRoads, "routes": [{"name": "Round", "roads": [0, -2]}]}}).to_utf8_buffer())
	zipFile.close_file()
	zipFile.start_file("heights")
	zipFile.write_file(intHeights.to_byte_array())
	zipFile.close_file()
	zipFile.close()


## On a screen of 1600 by 900. (Without a display the window is another shape.)
static func _fits(ctlCard: Control) -> bool:
	return ctlCard.size.y <= 860.0 and ctlCard.get_global_rect().position.x >= 0.0 and ctlCard.get_global_rect().end.x <= 1600.0


## A card on a plain background.
func _show(ctlCard: Control) -> ColorRect:
	var ctlBack: ColorRect = ColorRect.new()
	ctlBack.color = Color(0.45, 0.55, 0.6)
	ctlBack.theme = Ui.theme()
	ctlBack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(ctlBack)
	ctlBack.add_child(ctlCard)
	return ctlBack


## The maps card and the build card as a player would use them, with no server set.
func _check_cards(strOut: String) -> void:
	var arrWas: Array = [GameSettings.strPlace, GameSettings.intSeed]
	GameSettings.strPlace = ""
	GameSettings.intSeed = GameSettings.INT_FIRST_SEED
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	var strPath: String = PlaceMap.STR_FOLDER.path_join(STR_FILE)
	_write_land(strPath)
	var dicInfo: Dictionary = await MapInfo.make_place(STR_FILE)
	_expect(dicInfo.title == "Slope" and MapInfo.routes_text(dicInfo) == "1 route, 1.0 miles" and MapInfo.size_text(dicInfo) == "1.0 by 0.5 km" and not dicInfo.free, "a map file nobody told of is looked into: %s, %s" % [MapInfo.routes_text(dicInfo), MapInfo.size_text(dicInfo)])
	var imgLand: Image = (dicInfo.picture as Texture2D).get_image() if dicInfo.picture != null else Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	_expect(imgLand.get_width() == 101 and imgLand.get_pixel(3, 20).b > imgLand.get_pixel(3, 20).r and imgLand.get_pixel(90, 20).g > imgLand.get_pixel(90, 20).b, "with a picture: sea in the west, land in the east")
	var nodServer: NoisyServer = NoisyServer.new()
	root.add_child(nodServer)
	var nodMaps: MapsMenu = MapsMenu.new()
	nodMaps.nodServer = nodServer
	nodMaps.visible = false
	var ctlBack: ColorRect = _show(nodMaps)
	var arrUsed: Array = []
	nodMaps.used.connect(func(strFile: String, intSeed: int, intRoute: int) -> void: arrUsed.append_array([strFile, intSeed, intRoute]))
	nodMaps.open("", GameSettings.INT_FIRST_SEED)
	await process_frame
	await process_frame
	_expect(nodMaps._objPicked.intSeed == GameSettings.INT_FIRST_SEED and nodMaps._btnMain.text == "Keep using this map" and not nodMaps._btnRemove.visible and not nodMaps._btnSave.visible, "the card opens with the map in use, which can't be removed")
	_expect(nodMaps.size.is_equal_approx(MapsMenu.VC2_CARD) and _fits(nodMaps), "and fits on the screen (%s)" % nodMaps.get_global_rect())
	nodMaps._pick(nodMaps._find(STR_FILE, 0))
	_expect(nodMaps._nodDetails._lblTitle.text == "Slope" and nodMaps._btnMain.text == "Use this map" and nodMaps._btnRemove.visible and nodMaps._btnSave.text == "Show the file" and nodMaps._lblCredit.text.contains("OpenStreetMap"), "another one can be used or removed, and its file had")
	nodMaps._nodDetails._pick(0)
	await nodMaps.find()
	_expect(nodMaps._lblState.text.begins_with("No server is set"), "without a server it says so")
	nodMaps._on_main()
	_expect(arrUsed == [STR_FILE, 0, 0] and not nodMaps.visible, "using it goes back with the picked route")
	nodMaps.open(STR_FILE, 0)
	nodMaps._remove()
	_expect(FileAccess.file_exists(strPath) and nodMaps._btnRemove.text == "Really remove it?", "Remove asks first")
	nodMaps._remove()
	_expect(not FileAccess.file_exists(strPath) and nodMaps._find(STR_FILE, 0) == null and MapInfo.of_place(STR_FILE).is_empty() and nodMaps._objPicked.intSeed == GameSettings.INT_FIRST_SEED, "then it is gone, and the one in use is picked")
	nodMaps.leave()
	# Building one.
	IslandList.remove(INT_SEED)
	var nodBuild: BuildMenu = BuildMenu.new()
	nodBuild.visible = false
	ctlBack.add_child(nodBuild)
	var arrKept: Array[int] = []
	nodBuild.closed.connect(func(intSeed: int) -> void: arrKept.append(intSeed))
	nodBuild.open()
	await process_frame
	await process_frame
	_expect(_fits(nodBuild) and not nodBuild._boxBuilt.visible, "the build card fits as well (%s)" % nodBuild.get_global_rect())
	if not strOut.is_empty():
		DirAccess.make_dir_recursive_absolute(strOut)
		await _picture(strOut.path_join("build_empty.png"))
	nodBuild._spnSeed.value = INT_SEED
	nodBuild._make()
	var intStart: int = Time.get_ticks_msec()
	var intLongest: int = 0
	var intLast: int = intStart
	var bolShot: bool = strOut.is_empty()
	while nodBuild._objBuilder != null:
		await process_frame
		intLongest = maxi(intLongest, Time.get_ticks_msec() - intLast)
		intLast = Time.get_ticks_msec()
		if not bolShot and nodBuild._objBuilder != null and nodBuild._objBuilder.progress() > 0.3:
			bolShot = true
			await _picture(strOut.path_join("build_going.png"))
			intLast = Time.get_ticks_msec()
	_expect(nodBuild._boxBuilt.visible and nodBuild._nodDetails._arrRoutes.size() == RoadNet.ARR_ROUTES.size() and nodBuild._btnMake.disabled, "an island is built in %.1f s, the menu never standing still for more than %d ms: %s, %s" % [float(Time.get_ticks_msec() - intStart) / 1000.0, intLongest, MapInfo.size_text(nodBuild._nodDetails._dicInfo), MapInfo.routes_text(nodBuild._nodDetails._dicInfo)])
	if not strOut.is_empty():
		await _picture(strOut.path_join("build_done.png"))
		nodBuild._nodDetails._pick(4)
		await _picture(strOut.path_join("build_route.png"))
	nodBuild.close()
	_expect(arrKept == [0] and INT_SEED not in IslandList.seeds() and MapInfo.of_island(INT_SEED).is_empty(), "left without saving, nothing of it stays")
	nodBuild.open()
	nodBuild._spnSeed.value = INT_SEED
	nodBuild._make()
	while nodBuild._objBuilder != null:
		await process_frame
	nodBuild._edtName.text = "  Windy island "
	nodBuild._save()
	_expect(arrKept == [0, INT_SEED] and IslandList.title_of(INT_SEED) == "Windy island" and INT_SEED in IslandList.seeds() and IslandBuilder.is_made(INT_SEED), "saved, it is in the list under its name")
	nodMaps.open("", INT_SEED)
	_expect(nodMaps._objPicked.intSeed == INT_SEED and nodMaps._nodDetails._lblTitle.text == "Windy island" and nodMaps._btnMain.text == "Use this map", "and picked on the maps card")
	if not strOut.is_empty():
		await _picture(strOut.path_join("maps_named.png"))
	# Its picture is lost: it comes again out of the saved island.
	MapInfo.forget_island(INT_SEED)
	nodMaps.open("", INT_SEED)
	while not nodMaps._objPicked.bolKnown:
		await process_frame
	_expect((nodMaps._objPicked.dicInfo.routes as Array).size() == RoadNet.ARR_ROUTES.size() and nodMaps._objPicked.dicInfo.picture != null, "and what is lost of it is found again")
	nodMaps._remove()
	nodMaps._remove()
	_expect(INT_SEED not in IslandList.seeds() and not IslandBuilder.is_made(INT_SEED), "until it is removed")
	# A lake: the same number is another map in each style.
	var intLake: int = LandStyle.seed_for(LandStyle.Style.ROUND_LAKE, INT_SEED)
	IslandList.remove(intLake)
	nodBuild.open()
	nodBuild._pick_style(LandStyle.Style.ROUND_LAKE)
	nodBuild._spnSeed.value = INT_SEED
	nodBuild._make()
	while nodBuild._objBuilder != null:
		await process_frame
	var dicLake: Dictionary = nodBuild._nodDetails._dicInfo
	_expect(nodBuild._intBuilt == intLake and _fits(nodBuild) and not dicLake.is_empty() and nodBuild._nodDetails._arrRoutes.size() >= 4 and dicLake.picture != null, "a round lake is built the same way: %s, %s, %s" % [dicLake.get("title", ""), MapInfo.size_text(dicLake), MapInfo.routes_text(dicLake)])
	if not strOut.is_empty():
		await _picture(strOut.path_join("build_lake.png"))
	nodBuild.close()
	_expect(not IslandBuilder.is_made(intLake), "and goes again when it is not saved")
	while nodMaps._bolFilling:
		await process_frame
	ctlBack.free()
	nodServer.free()
	GameSettings.strPlace = arrWas[0]
	GameSettings.intSeed = arrWas[1]
	GameSettings.save_settings()


## A map file with this name in it.
static func _write(strPath: String, strName: String, intFormat: int = PlaceMap.INT_FORMAT) -> void:
	var zipFile: ZIPPacker = ZIPPacker.new()
	zipFile.open(strPath)
	zipFile.start_file("map.json")
	zipFile.write_file(JSON.stringify({"format": intFormat, "name": strName}).to_utf8_buffer())
	zipFile.close_file()
	zipFile.close()


func _find(objStore: MapStore) -> Dictionary:
	for dicMap: Dictionary in objStore.arrMaps:
		if dicMap.file == STR_FILE:
			return dicMap
	return {}


func _check_server(strServer: String, strFiles: String) -> void:
	var nodServer: NoisyServer = NoisyServer.new()
	nodServer.strGame = GhostShare.STR_GAME
	nodServer.strUrl = NoisyServer.clean_url(strServer)
	root.add_child(nodServer)
	var strThere: String = strFiles.path_join(STR_FILE)
	var strHere: String = PlaceMap.STR_FOLDER.path_join(STR_FILE)
	var objStore: MapStore = MapStore.new(nodServer)
	_write(strThere, "One")
	_expect((await objStore.look()).is_empty(), "the server has a list")
	var dicMap: Dictionary = _find(objStore)
	_expect(not dicMap.is_empty() and MapStore.state_of(dicMap) == MapStore.State.NEW, "a map that is not here is new")
	var arrShares: Array[float] = []
	_expect((await objStore.install(dicMap, func(fltShare: float) -> void: arrShares.append(fltShare))).is_empty() and PlaceMap.about(strHere).get("name") == "One", "and can be put in the game")
	_expect(MapStore.state_of(dicMap) == MapStore.State.HAVE and STR_FILE in PlaceMap.files(), "where it is with the others")
	_write(strThere, "Number two")
	var strOld: String = await objStore.install(dicMap)
	_expect(not strOld.is_empty() and PlaceMap.about(strHere).get("name") == "One", "one that changed since the list came is refused: %s" % strOld)
	await objStore.look()
	dicMap = _find(objStore)
	_expect(MapStore.state_of(dicMap) == MapStore.State.UPDATE, "then it shows as an update")
	var nodCard: MapsMenu = MapsMenu.new()
	nodCard.nodServer = nodServer
	var ctlBack: ColorRect = _show(nodCard)
	nodCard.open(STR_FILE, 0)
	await nodCard.find()
	_expect(nodCard._objPicked.strFile == STR_FILE and nodCard._btnMain.text.begins_with("Update, ") and nodCard._btnUse.visible and nodCard._btnSave.text == "Download the file" and nodCard._tag(nodCard._objPicked) == "Update", "on the card too, where the old one can still be used")
	await nodCard._install()
	while not nodCard._objPicked.bolKnown:
		await process_frame
	_expect(PlaceMap.about(strHere).get("name") == "Number two" and nodCard._btnMain.text == "Use this map" and nodCard._nodDetails._lblTitle.text == "Number two", "or the new one takes its place")
	nodCard.leave()
	ctlBack.queue_free()
	dicMap = _find(objStore)
	_write(strHere, "The player's own")
	MapStore._dicHashes.clear() # (Within the same second and size nobody could tell.)
	_expect(MapStore.state_of(dicMap) == MapStore.State.OTHER, "the player's own file is not taken for an old one")
	_write(strThere, "Three", 99)
	await objStore.look()
	var strWrong: String = await objStore.install(_find(objStore))
	_expect(strWrong.contains("version") and PlaceMap.about(strHere).get("name") == "The player's own", "a map for another version is refused: %s" % strWrong)
	var objFile: FileAccess = FileAccess.open(strThere, FileAccess.WRITE)
	objFile.store_string("nonsense")
	objFile.close()
	await objStore.look()
	strWrong = await objStore.install(_find(objStore))
	_expect(strWrong.contains("not a map"), "nonsense is refused: %s" % strWrong)
	dicMap = _find(objStore)
	DirAccess.remove_absolute(strThere)
	_expect(not (await objStore.install(dicMap)).is_empty(), "and one that is gone")
	var arrLeft: Array[String] = []
	for strFile: String in DirAccess.get_files_at(PlaceMap.STR_FOLDER):
		if strFile.begins_with(STR_FILE) and strFile != STR_FILE:
			arrLeft.append(strFile)
	_expect(arrLeft.is_empty(), "nothing half fetched is left %s" % [arrLeft])
	DirAccess.remove_absolute(strHere)
	var cfgKept: ConfigFile = MapStore._kept()
	cfgKept.erase_section_key("maps", STR_FILE)
	cfgKept.save(MapStore.STR_KEPT)
	nodServer.strUrl = "http://127.0.0.1:9"
	strWrong = await objStore.look()
	_expect(not strWrong.is_empty(), "no server: %s" % strWrong)
	nodServer.queue_free()


## The card, with the maps the server has: before and after looking, and after putting one in the game.
func _take_pictures(strServer: String, strOut: String) -> void:
	DirAccess.make_dir_recursive_absolute(strOut)
	var nodServer: NoisyServer = NoisyServer.new()
	nodServer.strGame = GhostShare.STR_GAME
	nodServer.strUrl = NoisyServer.clean_url(strServer)
	root.add_child(nodServer)
	var nodCard: MapsMenu = MapsMenu.new()
	nodCard.nodServer = nodServer
	var ctlBack: ColorRect = _show(nodCard)
	nodCard.open("", GameSettings.INT_FIRST_SEED)
	while nodCard._bolFilling:
		await process_frame
	await _picture(strOut.path_join("maps.png"))
	await nodCard.find()
	for intMap: int in nodCard._arrMaps.size():
		nodCard._pick(nodCard._arrMaps[intMap], intMap - 1)
		await _picture(strOut.path_join("maps_%d.png" % (intMap + 1)))
	for objMap: MapsMenu.Entry in nodCard._arrMaps.duplicate():
		if objMap.is_new():
			nodCard._pick(objMap)
			await nodCard._install()
			_expect(nodCard._objPicked.strFile == objMap.strFile and nodCard._btnMain.text == "Use this map" and nodCard._objPicked.bolKnown and nodCard._objPicked.dicInfo.picture != null, "%s is put in the game from the card" % objMap.strFile)
			await _picture(strOut.path_join("maps_installed.png"))
			PlaceMap.remove(objMap.strFile)
			MapInfo.forget(objMap.strFile)
			break
	nodCard.leave()
	var nodAbout: AboutMenu = AboutMenu.new()
	ctlBack.add_child(nodAbout)
	nodAbout.open()
	await process_frame
	nodAbout._scrText.scroll_vertical = 230
	await _picture(strOut.path_join("about.png"))


func _picture(strPath: String) -> void:
	for intFrame: int in 4:
		await process_frame
	root.get_texture().get_image().save_png(strPath)
