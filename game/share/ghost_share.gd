class_name GhostShare
extends Node
## Shares the player's best laps through a NoisyServer, for friends to race as a ghost, and fetches theirs. Laps are
## only sent once the player has switched that on; before that, the server is only asked for what they ask to see.
## Everything it knows is in user://share: the settings, and the friend's lap picked for each route.
##
## A route is known on the server by board(): the map, the route and the version of the roads. With each lap come some
## places along the road (marks()), and only laps on the same road as the player's are offered (fits()).
##
## Drop it in: a Node with nodTerrain, nodGhost and nodFriend set. Call setup() once, and prepare() with each route after
## GhostRider has had it. ShareMenu is its card.

const STR_GAME: String = "noisyracer"
const STR_KIND: String = "ghosts"
## Places along the route that must be the same, and how far off they may be (m): another kind of computer may round
## a little differently.
const INT_MARKS: int = 16
const FLT_MARK_OFF: float = 4.0
const FLT_LENGTH_OFF: float = 8.0
## A lap that is unpacked may be at most this large (bytes): 90 minutes or so.
const INT_MOST_NOTES: int = 1300000
## Most of a lap must be this near the road (m).
const FLT_NEAR_ROAD: float = 60.0

## What is on the server or the friend being raced has changed.
signal changed

## The server of a player who has not typed one of their own.
static var objServer: ServerSettings = preload("res://server_settings.tres")

## The checks use another folder, to leave the player's own alone.
static var strFolder: String = "user://share"

@export var nodTerrain: NoiseTerrain
@export var nodGhost: GhostRider
@export var nodFriend: FriendGhost

var nodServer: NoisyServer
var bolUpload: bool = false
## The share code last looked up.
var strFriend: String = ""
## How sending is going, for the player.
var strState: String = ""

var _objRoute: RoadRoute = null
var _bolSending: bool = false
## Server and lap -> the time of the one that is there.
var _dicSent: Dictionary = {}


func _init() -> void:
	nodServer = NoisyServer.new()
	nodServer.strGame = STR_GAME
	add_child(nodServer)


## The player's settings, from before.
func setup() -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(_path()):
		var enmError: Error = cfgFile.load(_path())
		if enmError != OK:
			push_warning("GhostShare: could not read %s (%s)" % [_path(), error_string(enmError)])
	nodServer.strUrl = NoisyServer.clean_url(str(cfgFile.get_value("server", "address", "")))
	if nodServer.strUrl.is_empty():
		nodServer.strUrl = first_server()
	nodServer.strKey = str(cfgFile.get_value("player", "key", ""))
	nodServer.strCode = NoisyServer.clean_code(str(cfgFile.get_value("player", "code", "")))
	nodServer.strName = NoisyServer.clean_name(str(cfgFile.get_value("player", "name", "")))
	bolUpload = cfgFile.get_value("server", "upload", false) == true and not nodServer.strKey.is_empty()
	strFriend = NoisyServer.clean_code(str(cfgFile.get_value("friend", "code", "")))
	var varSent: Variant = cfgFile.get_value("server", "sent", {})
	_dicSent = varSent if varSent is Dictionary else {}
	nodServer.registered.connect(func(_strCode: String) -> void: save())
	nodGhost.best_kept.connect(send_laps)


func save() -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	# (Only one the player typed: the others follow when a later version of the game has another server.)
	cfgFile.set_value("server", "address", "" if nodServer.strUrl == first_server() else nodServer.strUrl)
	cfgFile.set_value("server", "upload", bolUpload)
	cfgFile.set_value("server", "sent", _dicSent)
	cfgFile.set_value("player", "key", nodServer.strKey)
	cfgFile.set_value("player", "code", nodServer.strCode)
	cfgFile.set_value("player", "name", nodServer.strName)
	cfgFile.set_value("friend", "code", strFriend)
	DirAccess.make_dir_recursive_absolute(strFolder)
	var enmError: Error = cfgFile.save(_path())
	if enmError != OK:
		push_warning("GhostShare: could not save %s (%s)" % [_path(), error_string(enmError)])


## The address the game was exported with, or "".
static func first_server() -> String:
	return NoisyServer.clean_url(objServer.strAddress)


static func _path() -> String:
	return strFolder.path_join("share.cfg")


## Another route: the friend's lap picked for it, and the player's laps of it that the server doesn't have yet.
func prepare(objFor: RoadRoute) -> void:
	_objRoute = objFor
	nodFriend.race(objFor, _load_friend())
	changed.emit()
	send_laps()


# ---------------------------------------------------------------- the player's own laps

## Starts or stops sending the best laps. The first time, this makes the player's key and share code.
func share(bolOn: bool) -> void:
	if bolOn:
		make_player()
	bolUpload = bolOn
	strState = ""
	save()
	changed.emit()
	send_laps()


## The player's key and share code, if they have none yet: the server is only told of them with the next thing sent.
func make_player() -> void:
	if not nodServer.strKey.is_empty():
		return
	nodServer.strKey = NoisyServer.new_key()
	nodServer.strCode = NoisyServer.new_code()
	save()


## Sends the best laps of this route that the server doesn't have. Does nothing unless the player wants them shared.
func send_laps() -> void:
	if not bolUpload or _bolSending or _objRoute == null or nodServer.strUrl.is_empty():
		return
	_bolSending = true
	_tell("Connecting...")
	var dicAnswer: Dictionary = await nodServer.register()
	while dicAnswer.ok and bolUpload:
		var strSlot: String = _next_to_send()
		if strSlot.is_empty():
			break
		_tell("Sending your laps...")
		var strSent: String = _sent_key(strSlot)
		var dicLap: Dictionary = nodGhost.dicBest[strSlot]
		dicAnswer = await nodServer.put_entry(STR_KIND, board(), strSlot, float(dicLap.time), JSON.stringify({"marks": marks(_objRoute), "help": dicLap.get("help", RideStats.FLT_UNKNOWN)}), pack(dicLap.notes))
		if dicAnswer.ok:
			_dicSent[strSent] = float(dicLap.time)
			save()
	_bolSending = false
	if not bolUpload:
		_tell("")
	elif dicAnswer.ok:
		_tell("Your best laps of this route are shared." if not nodGhost.dicBest.is_empty() else "Nothing to share on this route yet: ride a clean lap.")
	else:
		_tell("%s Your laps are kept, and sent later." % dicAnswer.error)


func _next_to_send() -> String:
	for strSlot: String in GhostRider.lap_names():
		if nodGhost.dicBest.has(strSlot) and absf(float(_dicSent.get(_sent_key(strSlot), 0.0)) - float((nodGhost.dicBest[strSlot] as Dictionary).time)) > 0.0005:
			return strSlot
	return ""


func _sent_key(strSlot: String) -> String:
	return "%s %s %s" % [nodServer.strUrl, board(), strSlot]


func _tell(strNow: String) -> void:
	strState = strNow
	changed.emit()


## Stops sharing and takes every lap off the server. Gives back "" or what went wrong.
func remove_laps() -> String:
	bolUpload = false
	save()
	var dicAnswer: Dictionary = await nodServer.remove_all(STR_KIND)
	if dicAnswer.ok:
		for strSent: String in _dicSent.keys():
			if strSent.begins_with(nodServer.strUrl + " "):
				_dicSent.erase(strSent)
		save()
	_tell("")
	return "" if dicAnswer.ok else str(dicAnswer.error)


# ---------------------------------------------------------------- a friend's

## The laps of whoever has this code on this route and the same road, quickest first: ok, name, laps ({"slot", "time", "help"})
## and others, the number of laps on a road that is not the same; or ok false and error.
func look_up(strCode: String) -> Dictionary:
	if strCode != strFriend:
		strFriend = strCode
		save()
	var objFor: RoadRoute = _objRoute
	var dicAnswer: Dictionary = await nodServer.fetch_list(STR_KIND, strCode, board())
	if not dicAnswer.ok:
		return dicAnswer
	var arrLaps: Array[Dictionary] = []
	var intOthers: int = 0
	for dicEntry: Dictionary in dicAnswer.entries:
		if not (dicEntry.slot in GhostRider.lap_names() and _is_time(dicEntry.score)):
			continue
		if fits(str(dicEntry.info), objFor):
			arrLaps.append({"slot": dicEntry.slot, "time": dicEntry.score, "help": _help_of(dicEntry.slot, dicEntry.info)})
		else:
			intOthers += 1
	arrLaps.sort_custom(func(dicOne: Dictionary, dicTwo: Dictionary) -> bool: return float(dicOne.time) < float(dicTwo.time))
	return {"ok": true, "name": dicAnswer.name, "laps": arrLaps, "others": intOthers}


## Fetches one of those and races it from now on. Gives back "" or what went wrong.
func race(strCode: String, strSlot: String) -> String:
	var objFor: RoadRoute = _objRoute
	var dicAnswer: Dictionary = await nodServer.fetch_entry(STR_KIND, strCode, board(), strSlot)
	if not dicAnswer.ok:
		return dicAnswer.error
	if objFor != _objRoute:
		return "The route has changed."
	var fltNotes: PackedFloat32Array = unpack(dicAnswer.data)
	if not fits(str(dicAnswer.info), objFor) or not is_lap(fltNotes, float(dicAnswer.score), objFor):
		return "That lap doesn't fit this road."
	var dicLap: Dictionary = {"name": dicAnswer.name, "code": strCode, "slot": strSlot, "time": float(dicAnswer.score), "help": _help_of(strSlot, str(dicAnswer.info)), "notes": fltNotes}
	nodFriend.race(objFor, dicLap)
	DirAccess.make_dir_recursive_absolute(strFolder)
	var objFile: FileAccess = FileAccess.open(_friend_path(), FileAccess.WRITE)
	if objFile == null:
		push_warning("GhostShare: could not save %s" % _friend_path())
	else:
		objFile.store_var({"marks": marks(objFor), "lap": dicLap})
		objFile.close()
	changed.emit()
	return ""


## No friend's ghost on this route any more.
func race_nobody() -> void:
	nodFriend.race(_objRoute, {})
	if FileAccess.file_exists(_friend_path()):
		DirAccess.remove_absolute(_friend_path())
	changed.emit()


func _friend_path() -> String:
	return strFolder.path_join("friend_%s.dat" % board())


func _load_friend() -> Dictionary:
	if not FileAccess.file_exists(_friend_path()):
		return {}
	var objFile: FileAccess = FileAccess.open(_friend_path(), FileAccess.READ)
	var varAll: Variant = objFile.get_var() if objFile != null else null
	if not varAll is Dictionary or not (varAll as Dictionary).get("lap") is Dictionary or not same_road((varAll as Dictionary).get("marks"), _objRoute):
		return {}
	var dicLap: Dictionary = (varAll as Dictionary).lap
	if not (dicLap.get("name") is String and dicLap.get("code") is String and dicLap.get("slot") in GhostRider.lap_names() and dicLap.get("notes") is PackedFloat32Array):
		return {}
	return dicLap if is_lap(dicLap.notes, dicLap.get("time"), _objRoute) else {}


# ---------------------------------------------------------------- which road it is, and packing laps

## What this map and route are called on the server, for these roads and this way of recording.
func board() -> String:
	var resLand: IslandSettings = nodTerrain.settings as IslandSettings
	# (The roads of a real place come from its map file, not from the game.)
	var intRoads: int = 0 if resLand is PlaceSettings else resLand.roads_version()
	var strWhole: String = "%s %s" % [resLand.file_key(), _objRoute.strName]
	var strRoads: String = "%d" % intRoads
	if _objRoute.bolDual and not resLand is PlaceSettings: # Laps from before there were any went through the grass.
		strRoads += " dual"
	var strPlain: String = ""
	for strLetter: String in strWhole.to_snake_case():
		strPlain += strLetter if strLetter in "abcdefghijklmnopqrstuvwxyz0123456789_" else ""
	return "%s_%s" % [strPlain.left(48), ("%s %s %d" % [strWhole, strRoads, GhostRider.INT_VERSION]).md5_text().left(12)]


## The length of the route and some places along it, in whole metres.
static func marks(objOf: RoadRoute) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array([roundi(objOf.length())])
	for intMark: int in INT_MARKS:
		var vc3At: Vector3 = objOf.at(objOf.length() * float(intMark) / float(INT_MARKS))
		intOut.append_array([roundi(vc3At.x), roundi(vc3At.y), roundi(vc3At.z)])
	return intOut


## Whether these marks, from a file or the server, are of this same road.
static func same_road(varMarks: Variant, objOf: RoadRoute) -> bool:
	if not (varMarks is Array or varMarks is PackedInt32Array):
		return false
	var intOwn: PackedInt32Array = marks(objOf)
	var arrTheirs: Array = Array(varMarks)
	if arrTheirs.size() != intOwn.size():
		return false
	for intPlace: int in intOwn.size():
		if not (arrTheirs[intPlace] is float or arrTheirs[intPlace] is int):
			return false
		if absf(float(arrTheirs[intPlace]) - float(intOwn[intPlace])) > (FLT_LENGTH_OFF if intPlace == 0 else FLT_MARK_OFF):
			return false
	return true


## The same for the info that comes with a lap on the server.
static func fits(strInfo: String, objOf: RoadRoute) -> bool:
	var objJson: JSON = JSON.new() # (Unlike parse_string() it is quiet about nonsense.)
	if objJson.parse(strInfo) != OK or not objJson.data is Dictionary:
		return false
	return same_road((objJson.data as Dictionary).get("marks"), objOf)


## The help that a lap on the server had, or RideStats.FLT_UNKNOWN: laps sent by older versions don't say.
static func _help_of(strSlot: String, strInfo: String) -> float:
	var objJson: JSON = JSON.new()
	var bolRead: bool = objJson.parse(strInfo) == OK and objJson.data is Dictionary
	return GhostRider.known_help(strSlot, (objJson.data as Dictionary).get("help") if bolRead else null)


static func pack(fltNotes: PackedFloat32Array) -> PackedByteArray:
	return fltNotes.to_byte_array().compress(FileAccess.COMPRESSION_GZIP)


## Empty if it is no packed lap.
static func unpack(bytPacked: PackedByteArray) -> PackedFloat32Array:
	if bytPacked.size() < 18 or bytPacked[0] != 0x1F or bytPacked[1] != 0x8B:
		return PackedFloat32Array()
	var bytNotes: PackedByteArray = bytPacked.decompress_dynamic(INT_MOST_NOTES, FileAccess.COMPRESSION_GZIP)
	return bytNotes.to_float32_array() if bytNotes.size() % 4 == 0 else PackedFloat32Array()


static func _is_time(varSeconds: Variant) -> bool:
	return varSeconds is float and is_finite(float(varSeconds)) and float(varSeconds) > 1.0


## Whether these notes are a lap of this route in that time. They come from somebody else's computer.
static func is_lap(fltNotes: PackedFloat32Array, varSeconds: Variant, objOf: RoadRoute) -> bool:
	if not _is_time(varSeconds) or fltNotes.size() % GhostBike.INT_EACH != 0:
		return false
	var intNotes: int = floori(float(fltNotes.size()) / GhostBike.INT_EACH)
	if intNotes < 10 or absf(float(intNotes) * GhostBike.FLT_EVERY - float(varSeconds)) > 1.0:
		return false
	for fltOne: float in fltNotes:
		if not is_finite(fltOne):
			return false
	var intOff: int = 0
	for intNote: int in intNotes:
		var vc3Road: Vector3 = objOf.at(fltNotes[intNote * GhostBike.INT_EACH + 5])
		var vc2Off: Vector2 = Vector2(fltNotes[intNote * GhostBike.INT_EACH] - vc3Road.x, fltNotes[intNote * GhostBike.INT_EACH + 2] - vc3Road.z)
		intOff += 1 if vc2Off.length() > FLT_NEAR_ROAD else 0
	return intOff * 10 < intNotes
