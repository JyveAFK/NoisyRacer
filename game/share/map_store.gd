class_name MapStore
extends RefCounted
## The maps that a NoisyServer offers: what there is, which of them the player has already and whether a newer one is there,
## and putting one in the game. The server's owner puts them there, with a .info beside each made by JyveAFK/NoisyMapMaker (its
## FORMAT.md says what is in one).
##
## Drop it in: make one with the NoisyServer to ask, call look(), and show arrMaps. install() fetches one to user://places, where
## the other map files are; save_copy() gives the player the file for themselves. MapsMenu is a card for it.

const STR_KIND: String = "maps"
## Which version of each map came from a server.
const STR_KEPT: String = "user://places/from_server.cfg"
## No more routes and points of one than this are shown.
const INT_MOST_ROUTES: int = 40
const INT_MOST_POINTS: int = 4000

enum State {
	NEW,    ## Not here yet.
	HAVE,   ## The same one is here.
	UPDATE, ## The one here came from a server, and this is another version.
	OTHER,  ## The player has a file of their own with that name.
}

## What is on the server. "entry" is for the server's functions; the rest is what the .info says, checked: "file", "bytes", "title",
## "about", "news", "based_on", "made" (Strings), "wide" and "long" (m, 0 if not known), "free", "routes" ({"name", "miles", "line"
## (PackedVector2Array, metres from the middle)}) and "picture" (Texture2D or null).
var arrMaps: Array[Dictionary] = []

var _nodServer: NoisyServer
## Path -> [time, size, hash], as working one out takes a moment.
static var _dicHashes: Dictionary[String, Array] = {}


func _init(nodServer: NoisyServer) -> void:
	_nodServer = nodServer


## Asks the server. Gives back "" or what went wrong.
func look() -> String:
	var dicAnswer: Dictionary = await _nodServer.fetch_files(STR_KIND)
	if not dicAnswer.ok:
		return dicAnswer.error
	arrMaps.clear()
	for dicEntry: Dictionary in dicAnswer.files:
		var strFile: String = dicEntry.name
		if strFile.get_extension().to_lower() == PlaceMap.STR_ENDING and strFile == strFile.get_file().validate_filename():
			arrMaps.append(_read(dicEntry))
	return ""


static func _read(dicEntry: Dictionary) -> Dictionary:
	var objJson: JSON = JSON.new() # (Unlike parse_string() it is quiet about nonsense.)
	var dicInfo: Dictionary = objJson.data if objJson.parse(str(dicEntry.info)) == OK and objJson.data is Dictionary else {}
	var arrRoutes: Array[Dictionary] = []
	if dicInfo.get("routes") is Array:
		for varRoute: Variant in (dicInfo.routes as Array).slice(0, INT_MOST_ROUTES):
			if varRoute is Dictionary:
				arrRoutes.append({"name": _text(varRoute, "name", 80), "miles": _number(varRoute, "miles"), "line": _line((varRoute as Dictionary).get("line"))})
	var strTitle: String = _text(dicInfo, "name", 80)
	return {
		"entry": dicEntry, "file": dicEntry.name, "bytes": int(dicEntry.bytes), "title": strTitle if not strTitle.is_empty() else PlaceMap.title_of(str(dicEntry.name)),
		"about": _text(dicInfo, "about", 600), "news": _text(dicInfo, "news", 300), "based_on": _text(dicInfo, "based_on", 120), "made": _text(dicInfo, "made", 20),
		"wide": _number(dicInfo, "wide"), "long": _number(dicInfo, "long"), "free": dicInfo.get("free") is bool and bool(dicInfo.free),
		"routes": arrRoutes, "picture": _picture(dicInfo.get("picture")),
	}


static func _text(dicFrom: Dictionary, strKey: String, intMost: int) -> String:
	return (dicFrom[strKey] as String).strip_edges().left(intMost) if dicFrom.get(strKey) is String else ""


static func _number(dicFrom: Dictionary, strKey: String) -> float:
	return maxf(float(dicFrom[strKey]), 0.0) if dicFrom.get(strKey) is float and is_finite(float(dicFrom[strKey])) else 0.0


static func _line(varLine: Variant) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	if varLine is Array:
		var arrLine: Array = varLine
		for intAt: int in range(0, mini(arrLine.size() - 1, INT_MOST_POINTS * 2), 2):
			if arrLine[intAt] is float and arrLine[intAt + 1] is float:
				vc2Out.append(Vector2(float(arrLine[intAt]), float(arrLine[intAt + 1])))
	return vc2Out


static func _picture(varData: Variant) -> Texture2D:
	if not varData is String or (varData as String).is_empty():
		return null
	var bytData: PackedByteArray = Marshalls.base64_to_raw(varData as String)
	if bytData.size() < 4 or bytData[0] != 0xFF or bytData[1] != 0xD8:
		return null
	var imgLand: Image = Image.new()
	return ImageTexture.create_from_image(imgLand) if imgLand.load_jpg_from_buffer(bytData) == OK else null


static func state_of(dicMap: Dictionary) -> State:
	var strPath: String = _path(dicMap)
	if not FileAccess.file_exists(strPath):
		return State.NEW
	var strHere: String = _hash(strPath)
	if strHere == str((dicMap.entry as Dictionary).hash):
		return State.HAVE
	return State.UPDATE if _kept().get_value("maps", str(dicMap.file), "") == strHere else State.OTHER


static func _path(dicMap: Dictionary) -> String:
	return PlaceMap.STR_FOLDER.path_join(str(dicMap.file))


static func _hash(strPath: String) -> String:
	var intTime: int = FileAccess.get_modified_time(strPath)
	var intSize: int = FileAccess.get_size(strPath)
	var arrOld: Array = _dicHashes.get(strPath, [])
	if arrOld.is_empty() or arrOld[0] != intTime or arrOld[1] != intSize:
		arrOld = [intTime, intSize, FileAccess.get_sha256(strPath)]
		_dicHashes[strPath] = arrOld
	return arrOld[2]


static func _kept() -> ConfigFile:
	var cfgKept: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(STR_KEPT):
		cfgKept.load(STR_KEPT)
	return cfgKept


## Fetches this map and keeps it with the others, in place of one with the same name. cbProgress gets the share that is there.
## Gives back "" or what went wrong; then nothing has changed.
func install(dicMap: Dictionary, cbProgress: Callable = Callable()) -> String:
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	var strPath: String = _path(dicMap)
	var strNew: String = strPath + ".new"
	var dicEntry: Dictionary = dicMap.entry
	var dicAnswer: Dictionary = await _nodServer.download_file(STR_KIND, dicEntry, strNew, cbProgress)
	if not dicAnswer.ok:
		return dicAnswer.error
	var varFormat: Variant = PlaceMap.about(strNew).get("format")
	var strWrong: String = ""
	if not varFormat is float:
		strWrong = "That is not a map file."
	elif int(varFormat) != PlaceMap.INT_FORMAT:
		strWrong = "That map is for another version of the game."
	elif DirAccess.rename_absolute(strNew, strPath) != OK:
		strWrong = "The map could not be kept."
	if not strWrong.is_empty():
		DirAccess.remove_absolute(strNew)
		return strWrong
	_dicHashes.erase(strPath)
	var cfgKept: ConfigFile = _kept()
	cfgKept.set_value("maps", str(dicMap.file), str(dicEntry.hash))
	cfgKept.save(STR_KEPT)
	PlaceMap.keep(true)
	return ""


func stop() -> void:
	_nodServer.stop_download()


func is_busy() -> bool:
	return _nodServer.is_downloading()


## The map file for the player themselves, to keep, change or pass on: their browser fetches and saves it. This is also what the
## licence of the map data asks for (see AboutMenu). Call it right after a click: in a browser it opens a new page.
func save_copy(dicMap: Dictionary) -> String:
	return "" if OS.shell_open(_nodServer.file_url(STR_KIND, str(dicMap.file))) == OK else "Your browser could not be opened."
