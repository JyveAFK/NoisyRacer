extends SceneTree
## Checks the maps from a server (MapStore, MapsMenu): what is made of its list, also a wrong one, and with a server fetching a
## map, noticing a newer one, not taking the player's own for an old one, and what is refused.
## godot --headless --path . -s tools/maps_check.gd [-- --server=http://localhost:5090 --files=FOLDER --out=FOLDER]
## --server is a running NoisyServer (JyveAFK/NoisyServer), --files its folder for these maps (files/noisyracer/maps), where this
## puts a small one for a moment. --out saves pictures of the card with what else is there (needs a display).

const STR_FILE: String = "maps-check.nrmap"

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var dicArgs: Dictionary[String, String] = {"server": "", "files": "", "out": ""}
	for strArg: String in OS.get_cmdline_user_args():
		dicArgs[strArg.get_slice("=", 0).trim_prefix("--")] = strArg.get_slice("=", 1)
	await process_frame # (Before that nothing is in the tree.)
	_check_list()
	if dicArgs.server.is_empty() or dicArgs.files.is_empty():
		print("[maps_check] no --server and --files given: the rest needs both")
	else:
		await _check_server(dicArgs.server, dicArgs.files)
		if not dicArgs.out.is_empty():
			await _take_pictures(dicArgs.server, dicArgs.out)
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
	_expect((dicOdd.routes as Array).size() == 2 and dicOdd.routes[0].miles == 2.5 and dicOdd.routes[0].line == PackedVector2Array([Vector2.ZERO, Vector2(10.0, 20.0)]), "and what is good is kept")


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
	_expect((await objStore.install(dicMap)).is_empty() and PlaceMap.about(strHere).get("name") == "Number two", "which takes the old one's place")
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


## The card, with the maps the server has; the first one is fetched and stopped halfway.
func _take_pictures(strServer: String, strOut: String) -> void:
	DirAccess.make_dir_recursive_absolute(strOut)
	var ctlBack: ColorRect = ColorRect.new()
	ctlBack.color = Color(0.45, 0.55, 0.6)
	ctlBack.theme = Ui.theme()
	ctlBack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(ctlBack)
	var nodServer: NoisyServer = NoisyServer.new()
	nodServer.strGame = GhostShare.STR_GAME
	nodServer.strUrl = NoisyServer.clean_url(strServer)
	root.add_child(nodServer)
	var nodCard: MapsMenu = MapsMenu.new()
	nodCard.nodServer = nodServer
	ctlBack.add_child(nodCard)
	await nodCard.open()
	for intMap: int in nodCard._objStore.arrMaps.size():
		nodCard._pick(intMap)
		if intMap == 1:
			nodCard._optRoutes.selected = 1
		await _picture(strOut.path_join("maps_%d.png" % (intMap + 1)))
	var nodAbout: AboutMenu = AboutMenu.new()
	nodCard.visible = false
	ctlBack.add_child(nodAbout)
	nodAbout.open()
	await process_frame
	nodAbout._scrText.scroll_vertical = 230
	await _picture(strOut.path_join("about.png"))


func _picture(strPath: String) -> void:
	for intFrame: int in 4:
		await process_frame
	root.get_texture().get_image().save_png(strPath)
