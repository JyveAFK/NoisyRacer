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

enum State {
	NEW,    ## Not here yet.
	HAVE,   ## The same one is here.
	UPDATE, ## The one here came from a server, and this is another version.
	OTHER,  ## The player has a file of their own with that name.
}

## What is on the server: for each what MapInfo.read() makes of its .info, with "file" (its name), "bytes" (its size) and "entry", which is
## for the server's functions.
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
	var dicMap: Dictionary = MapInfo.read(str(dicEntry.info), PlaceMap.title_of(str(dicEntry.name)))
	dicMap.merge({"entry": dicEntry, "file": str(dicEntry.name), "bytes": int(dicEntry.bytes)})
	return dicMap


## The one of that land (IslandSettings.file_key()), or else the one whose file has that name. Empty if the server has neither.
func find(strFile: String, strLand: String) -> Dictionary:
	var dicNamed: Dictionary = {}
	for dicMap: Dictionary in arrMaps:
		if PlaceSettings.key_of(str(dicMap.title)) == strLand:
			return dicMap
		if str(dicMap.file) == strFile:
			dicNamed = dicMap
	return dicNamed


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
	MapInfo.keep(str(dicMap.file), str(dicEntry.info))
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
