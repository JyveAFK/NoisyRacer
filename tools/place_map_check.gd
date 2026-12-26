extends SceneTree
## Map files of real places: reads good and bad ones, then picks one on the title card as a player
## would, flies over it, and goes back to the island.
## godot --headless --path . -s tools/place_map_check.gd [-- --file=PATH --out=FOLDER]
## Makes a small map of its own in user://places, and removes it at the end. --file uses that map file
## instead. --out saves pictures (needs a display). The player's own settings file is put back.

const STR_FILE: String = "place-map-check.nrmap"
const INT_WIDE: int = 501
const INT_LONG: int = 401
const FLT_STEP: float = 5.0

var _intBad: int = 0
var _strOut: String = ""


func _init() -> void:
	_run()


func _run() -> void:
	var strFrom: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--file="):
			strFrom = strArg.trim_prefix("--file=")
		elif strArg.begins_with("--out="):
			_strOut = strArg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_strOut)
	var bolHad: bool = FileAccess.file_exists(GameSettings.STR_PATH)
	var bytHad: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.STR_PATH) if bolHad else PackedByteArray()
	if bolHad:
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	var strPath: String = PlaceMap.STR_FOLDER.path_join(STR_FILE)
	_check_bad(strPath)
	if strFrom.is_empty():
		_write(strPath, _about(), _heights())
	else:
		DirAccess.copy_absolute(strFrom, strPath)
	await _check_game(strPath, strFrom.is_empty())
	DirAccess.remove_absolute(strPath)
	if bolHad:
		var objFile: FileAccess = FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE)
		objFile.store_buffer(bytHad)
		objFile.close()
	elif FileAccess.file_exists(GameSettings.STR_PATH):
		DirAccess.remove_absolute(GameSettings.STR_PATH)
	print("[place_map_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[place_map_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _about() -> Dictionary:
	return {
		"format": PlaceMap.INT_FORMAT, "name": "Testing", "based_on": "Nowhere, England", "warning": "Not for redistribution.", "credits": ["Nobody"],
		"wide": INT_WIDE, "long": INT_LONG, "step": FLT_STEP, "lowest": -100.0, "unit": 1.0 / 64.0, "sea": 0.0,
		"views": [{"name": "All of it", "x": 0.0, "z": 0.0}, {"name": "A corner", "x": 300.0, "z": -200.0}],
	}


## Land climbing from 2 m in the west to 52 m in the east.
static func _slope(intX: int) -> float:
	return 2.0 + float(intX) * 0.1


func _heights() -> PackedInt32Array:
	var intHeights: PackedInt32Array = PackedInt32Array()
	for intZ: int in INT_LONG:
		for intX: int in INT_WIDE:
			intHeights.append(roundi((_slope(intX) + 100.0) * 64.0))
	return intHeights


func _write(strPath: String, dicAbout: Dictionary, intHeights: PackedInt32Array) -> void:
	var zipFile: ZIPPacker = ZIPPacker.new()
	zipFile.open(strPath)
	zipFile.start_file("map.json")
	zipFile.write_file(JSON.stringify(dicAbout).to_utf8_buffer())
	zipFile.close_file()
	zipFile.start_file("heights")
	zipFile.write_file(intHeights.to_byte_array())
	zipFile.close_file()
	zipFile.close()


func _check_bad(strPath: String) -> void:
	_expect(not PlaceMap.open("user://places/not-there.nrmap").strFault.is_empty(), "a file that is not there is refused")
	var intFew: PackedInt32Array = PackedInt32Array([1, 2, 3])
	_write(strPath, _about(), intFew)
	_expect(not PlaceMap.open(strPath).strFault.is_empty(), "too few heights are refused")
	for arrWrong: Array in [["format", 99], ["wide", 1.0e18], ["wide", "many"], ["step", 0], ["unit", -1]]:
		var dicAbout: Dictionary = _about()
		dicAbout[arrWrong[0]] = arrWrong[1]
		_write(strPath, dicAbout, _heights())
		_expect(not PlaceMap.open(strPath).strFault.is_empty(), "%s of %s is refused" % arrWrong)


func _check_game(strPath: String, bolOwn: bool) -> void:
	GameSettings.setup()
	GameSettings.strPlace = STR_FILE
	GameSettings.save_settings()
	GameSettings.strPlace = ""
	GameSettings.load_settings()
	_expect(GameSettings.strPlace == STR_FILE, "the chosen map is saved and loaded")
	change_scene_to_file("res://game/main.tscn")
	var nodMain: Main = await _loaded()
	var objPlace: PlaceMap = nodMain.get_place()
	_expect(objPlace != null and nodMain.strPlaceFault.is_empty() and not nodMain.has_routes(), "the place is loaded, without roads")
	if objPlace == null:
		return
	var resLand: NoiseTerrainSettings = nodMain.nodTerrain.settings
	if bolOwn:
		_expect(absf(resLand.height(0.0, 0.0) - _slope(250)) < 0.05 and absf(resLand.height(-622.5, 333.0) - (_slope(125) + 0.05)) < 0.05, "its heights are right")
	else:
		_check_same(objPlace, resLand)
	var vc2Half: Vector2 = objPlace.half_size()
	_expect(resLand.height(vc2Half.x + 900.0, 0.0) <= IslandSettings.FLT_SEA_BED + 0.1 and resLand.height(0.0, -vc2Half.y - 9000.0) <= IslandSettings.FLT_SEA_BED + 0.1, "sea beyond its edges")
	_expect(not nodMain.nodStart.visible and nodMain._ctlMenu is TitleMenu, "the title card is up, and no start line")
	await _picture("title")
	nodMain.look_round()
	await _ready_again(nodMain)
	for intKey: Key in [KEY_B, KEY_R, KEY_N, KEY_M, KEY_F, KEY_2]:
		var evKey: InputEventKey = InputEventKey.new()
		evKey.physical_keycode = intKey
		evKey.pressed = true
		Input.parse_input_event(evKey)
		await process_frame
	_expect(nodMain.nodBike.objRoute == null and nodMain.nodRide.objRoute == null, "the riding keys do nothing")
	_expect(not nodMain.nodMap._ctlYou.visible and not nodMain.nodMap._ctlArrow.visible, "the route map stays empty")
	var vc3At: Vector3 = nodMain.nodTerrain.to_world(nodMain.nodCamera.global_position)
	var vc2View: Vector2 = objPlace.arrViews[1].at if objPlace.arrViews.size() > 1 else Vector2.ZERO
	_expect(Vector2(vc3At.x, vc3At.z).distance_to(vc2View) < 600.0, "2 goes to its second viewpoint")
	for intView: int in objPlace.arrViews.size() if not _strOut.is_empty() else 0:
		nodMain.nodCamera.go_to_view(intView)
		nodMain.nodLoading.cover()
		await _ready_again(nodMain)
		await _picture("view_%d" % (intView + 1))
	nodMain.pause()
	await process_frame
	_expect(nodMain._ctlMenu is PauseMenu and not nodMain.nodStats._bolReady, "it can be paused, and the island's ride numbers are left alone")
	await _picture("pause")
	(nodMain._ctlMenu as PauseMenu).title_pressed.emit()
	await _ready_again(nodMain)
	_expect(nodMain._ctlMenu is TitleMenu and not nodMain.needs_loading(), "and back to the title")
	# A damaged file: the island comes instead, and the card says why.
	DirAccess.remove_absolute(strPath)
	FileAccess.open(strPath, FileAccess.WRITE).store_string("nonsense")
	(nodMain._ctlMenu as TitleMenu).load_pressed.emit()
	await process_frame
	nodMain = await _loaded()
	_expect(nodMain.get_place() == null and not nodMain.strPlaceFault.is_empty() and nodMain.has_routes(), "a damaged file gives the island")
	await _picture("damaged")
	GameSettings.strPlace = ""
	_expect(nodMain.needs_loading(), "choosing the island again loads it")
	(nodMain._ctlMenu as TitleMenu).load_pressed.emit()
	await process_frame
	nodMain = await _loaded()
	_expect(nodMain.get_place() == null and nodMain.has_routes() and nodMain.nodStart.visible, "and the island is back, with its roads")
	await _picture("island")


## Every so often a height of the file against the land's.
func _check_same(objPlace: PlaceMap, resLand: NoiseTerrainSettings) -> void:
	var fltWorst: float = 0.0
	var vc2Half: Vector2 = objPlace.half_size()
	for intAt: int in range(0, objPlace.intHeights.size(), 997):
		var intX: int = intAt % objPlace.intWide
		@warning_ignore("integer_division") # The row: rounding down is meant.
		var intZ: int = intAt / objPlace.intWide
		var fltFile: float = objPlace.fltLowest + float(objPlace.intHeights[intAt]) * objPlace.fltUnit
		fltWorst = maxf(fltWorst, absf(resLand.height(float(intX) * objPlace.fltStep - vc2Half.x, float(intZ) * objPlace.fltStep - vc2Half.y) - fltFile))
	_expect(fltWorst < 0.02, "its heights are right (worst %.3f m)" % fltWorst)


func _loaded() -> Main:
	root.disable_3d = true # Nothing to draw behind the loading screen: much quicker without a graphics card.
	while current_scene == null or (current_scene as Main).nodLoading.is_covering() or (current_scene as Main)._ctlMenu == null:
		await process_frame
	root.disable_3d = false
	return current_scene as Main


func _ready_again(nodMain: Main) -> void:
	await process_frame
	root.disable_3d = true
	while nodMain.nodLoading.is_covering():
		await process_frame
	root.disable_3d = false


func _picture(strName: String) -> void:
	if _strOut.is_empty():
		return
	var nodMain: Main = current_scene as Main
	root.disable_3d = true
	while nodMain.nodTerrain.is_loading():
		await process_frame
	root.disable_3d = false
	nodMain.nodLoading.visible = false # (It would still be fading.)
	for intFrame: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_strOut.path_join(strName + ".png"))
