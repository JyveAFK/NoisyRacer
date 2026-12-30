class_name LiveRide
extends Node3D
## Riding with friends at the same moment: sends where the player's bike is through a NoisyServer (LiveRoom), and has a
## LiveRider for every friend on the same land, who shows a moment late. Friends only see each other: they don't touch and give
## no slipstream. They can race for places, though (LiveRace, from new_race()). One opens a ride with open(), the others join() with that player's share code.
##
## Each says which land, route and light they ride in (about_me()), so that a friend can go there with one press (go_to()). If it is a
## real place whose map file the player doesn't have, that comes from the server first, if it is there. When the one whose ride it is goes
## to another land, whose_offer() says so, for FollowCard to ask.
## Which ride one is in lives on when the island is loaded again, but not when the game is closed.
##
## Drop it in: a Node3D with nodMain set, after the bike in the tree. Call setup() once GhostShare has its settings. LiveHud and
## ShareMenu show how it goes.

## The bike is noted this often (s).
const FLT_EVERY: float = 0.1
## Notes the server doesn't have yet are sent again, but no more than so many (LiveRider.INT_NOTE bytes each).
const INT_MOST_NOTES: int = 60
## Seconds between messages while riding, and in the menus. Over a WebSocket each note goes as soon as it is made, so it looks for one this
## often; FLT_RIDING is for asking the server again and again, where that doesn't work (LiveRoom).
const FLT_QUICK: float = 0.05
const FLT_RIDING: float = 0.33
const FLT_RESTING: float = 1.5
## Raise it when what is in a note or in about_me() changes: other versions can't be seen.
const INT_VERSION: int = 1
## The colour of each rider by their number in the ride, round again after the last. (The player's own bike is red, and so comes last.)
const ARR_COLOURS: Array[Color] = [
	Color(0.25, 0.55, 1.0), Color(0.3, 0.82, 0.38), Color(0.75, 0.42, 0.95), Color(0.2, 0.85, 0.85),
	Color(0.95, 0.45, 0.7), Color(0.9, 0.92, 0.95), Color(0.65, 0.9, 0.15), Color(0.95, 0.33, 0.28),
]
## Joining a friend on a free ride: this far behind them (m), and every next three riders so much more.
const FLT_BEHIND: float = 12.0
const FLT_NEXT_ROW: float = 8.0
## Beside each other at the start: metres right of the line, by the number in the ride.
const ARR_START_LINES: Array[float] = [0.0, 1.7, -1.7]

## Who is there, or how it goes, has changed.
signal changed
## Something for the player to know, such as who has come or gone.
signal told(strWhat: String)
## How far a friend's map is (strFetching).
signal fetching

## The share code of the ride one is in, or "", for when the island is loaded again. And whether it is the player's own.
static var strRide: String = ""
static var bolOwn: bool = false
## The island is being loaded to ride with a friend (Main.join_friend()): past the title card, if they still ride then.
static var bolStraightOn: bool = false
## The land where the one whose ride it is was last, and the other one they went to while the player was in their ride, until the
## player goes there too or says no.
static var strHostLand: String = ""
static var strMoved: String = ""
## Which map file has which land, and of what files that was worked out (_find_place()).
static var _dicPlaces: Dictionary[String, String] = {}
static var _strPlaces: String = ""

@export var nodMain: Main

var nodRoom: LiveRoom
## A friend's map is on its way: what to tell the player. "" if none is.
var strFetching: String = ""
## The friends who can be seen or could be, by number in the ride.
var dicRiders: Dictionary[int, LiveRider] = {}

var _bytNotes: PackedByteArray = PackedByteArray()  # not at the server yet
var _intSent: int = 0                               # bytes of them that are on their way
var _fltSinceNote: float = 0.0
var _objStore: MapStore = null
var _intFetch: int = 0                              # goes up when one begins or is stopped
var _dicNames: Dictionary[int, String] = {}         # who was there, to say who has gone
var _fltAsked: float = NAN                          # when the message that is on its way was made (s), NAN if it is empty
var _arrTrips: Array[Vector2] = []                  # x: when, y: how long the last ones took there and back (s)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # The others ride on while the player has the game paused.
	process_priority = 10 # After the bike has moved.


func setup() -> void:
	nodRoom = LiveRoom.new()
	nodRoom.nodServer = nodMain.nodShare.nodServer
	nodRoom.cbSay = _say
	add_child(nodRoom)
	nodRoom.said.connect(func() -> void:
		if not is_nan(_fltAsked): # (Over a WebSocket nothing is sent if there is nothing to say, so that took no time.)
			_time_trip()
		_bytNotes = _bytNotes.slice(_intSent)
		_intSent = 0)
	nodRoom.heard.connect(_on_heard)
	nodRoom.changed.connect(_on_changed)
	if not strRide.is_empty():
		nodRoom.enter(strRide)


func is_on() -> bool:
	return nodRoom != null and nodRoom.enmState != LiveRoom.State.OUT


## Opens a ride of the player's own, for friends to join. Gives back "" or what went wrong.
func open() -> String:
	return await _go_in("")


## Joins the ride of whoever has this share code.
func join(strCode: String) -> String:
	return await _go_in(strCode)


func _go_in(strCode: String) -> String:
	leave()
	nodMain.nodShare.make_player()
	# (Only now is the player's own code certain.)
	var dicAnswer: Dictionary = await nodRoom.nodServer.register()
	if not dicAnswer.ok:
		return dicAnswer.error
	bolOwn = strCode.is_empty() or strCode == nodRoom.nodServer.strCode
	strRide = nodRoom.nodServer.strCode if bolOwn else strCode
	nodRoom.enter(strRide)
	return ""


func leave() -> void:
	stop_fetching()
	strRide = ""
	bolOwn = false
	_forget_host()
	_dicNames.clear()
	if nodRoom != null:
		nodRoom.leave()


## Metres right of the usual place to start from, so that friends don't stand in one another.
func start_line() -> float:
	return ARR_START_LINES[posmod(nodRoom.intNumber - 1, ARR_START_LINES.size())] if is_on() and nodRoom.intNumber > 0 else 0.0


func _time_trip() -> void:
	var fltNow: float = LiveRider.now()
	_arrTrips.append(Vector2(fltNow, fltNow - _fltAsked))
	while fltNow - _arrTrips[0].x > LiveRider.FLT_CLOCKS:
		_arrTrips.pop_front()


## How long a message takes to the server and back at the quickest (s).
func round_trip() -> float:
	var fltLeast: float = INF
	for vc2Trip: Vector2 in _arrTrips:
		fltLeast = minf(fltLeast, vc2Trip.y)
	return fltLeast if is_finite(fltLeast) else 0.0


## A race against the friends in this ride, for RaceEvent.prepare().
func new_race() -> LiveRace:
	var objNew: LiveRace = LiveRace.new()
	objNew.nodLive = self
	return objNew


# ---------------------------------------------------------------- the player

func _process(fltDelta: float) -> void:
	if not is_on():
		return
	var bolRiding: bool = _is_riding()
	# (While the ground is made as well: a friend is shown less late then, to start behind.)
	nodRoom.fltEvery = FLT_RESTING
	if nodMain.bolPlaying:
		nodRoom.fltEvery = FLT_RIDING if nodRoom._bolPolling else FLT_QUICK
	if nodMain.nodRace.is_live(): # Never in step with a friend's messages: to compare the clocks some have to be quick.
		nodRoom.fltEvery *= randf_range(0.7, 1.2)
	_fltSinceNote += fltDelta
	if bolRiding and _fltSinceNote >= FLT_EVERY:
		_fltSinceNote = fmod(_fltSinceNote, FLT_EVERY)
		_note()


func _is_riding() -> bool:
	return nodMain.bolPlaying and nodMain.nodBike.objRoute != null and not nodMain.nodLoading.is_covering()


func _note() -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var intHow: int = 0
	if nodBike.bolCrashed:
		intHow = LiveRider.INT_CRASHED
	elif get_tree().paused:
		intHow = LiveRider.INT_PAUSED
	_bytNotes.append_array(LiveRider.pack(Time.get_ticks_msec(), nodMain.nodTerrain.to_world(nodBike.global_position), nodBike.fltHeading, nodBike.model_lean(), intHow))
	var intMost: int = INT_MOST_NOTES * LiveRider.INT_NOTE
	if _bytNotes.size() > intMost: # The oldest go, some of them on their way already.
		_intSent = maxi(_intSent - (_bytNotes.size() - intMost), 0)
		_bytNotes = _bytNotes.slice(-intMost)


## What LiveRoom sends.
func _say() -> PackedByteArray:
	nodRoom.strInfo = about_me()
	_intSent = _bytNotes.size()
	_fltAsked = LiveRider.now() if not _bytNotes.is_empty() else NAN
	return _bytNotes


## Which land that is, as every player's game calls it. The roads of an island come from the game, so its version counts.
static func land_key(resLand: IslandSettings) -> String:
	return resLand.file_key() if resLand is PlaceSettings else "%s roads %d" % [resLand.file_key(), resLand.roads_version()]


func about_me() -> String:
	var resLand: IslandSettings = nodMain.nodTerrain.settings as IslandSettings
	var arrNames: Array[String] = nodMain.route_names()
	var dicMe: Dictionary = {
		"v": INT_VERSION, "land": land_key(resLand), "title": resLand.title(), "place": nodMain.strPlacePath.get_file() if resLand is PlaceSettings else "",
		"seed": resLand.seed, "free": nodMain.bolFree, "route": arrNames[nodMain.intRoute] if nodMain.intRoute < arrNames.size() else "",
		"back": nodMain.is_back(), "event": GameSettings.intEvent, "laps": GameSettings.intLaps, "season": int(nodMain.enmSeason), "weather": GameSettings.intWeather, "time": GameSettings.intTime,
		"bike": int(nodMain.nodBike.enmClass), "riding": _is_riding(), "stops": GameSettings.bolStops and RaceEvent.can_stop(GameSettings.intLaps, nodMain.nodBike.enmClass),
	}
	if nodMain.nodRace.is_live():
		dicMe["race"] = nodMain.nodRace.objLive.say()
	if resLand is PlaceSettings and (resLand as PlaceSettings).has_tide():
		dicMe["tide"] = resLand.tide
	if not nodMain.nodBike.arrPaint.is_empty():
		dicMe["paint"] = BikeSetup.colours_text(nodMain.nodBike.arrPaint)
	return JSON.stringify(dicMe)


# ---------------------------------------------------------------- the others

## What a friend says about themselves, checked: it comes from somebody else's computer. Empty if it makes no sense.
static func read_about(strInfo: String) -> Dictionary:
	var objJson: JSON = JSON.new()
	if objJson.parse(strInfo) != OK or not objJson.data is Dictionary:
		return {}
	var dicSaid: Dictionary = objJson.data
	var dicOut: Dictionary = {}
	for strText: String in ["land", "title", "place", "route"]:
		if not dicSaid.get(strText) is String:
			return {}
		dicOut[strText] = NoisyServer.clean_name(str(dicSaid[strText])) if strText == "title" else str(dicSaid[strText]).left(200)
	for strYes: String in ["free", "riding", "back"]:
		dicOut[strYes] = dicSaid.get(strYes) == true
	dicOut["stops"] = dicSaid.get("stops") == true
	dicOut["race"] = LiveRace.read(dicSaid.get("race"))
	# Each with how many choices there are.
	var dicMost: Dictionary[String, int] = {"v": 1 << 30, "seed": LandStyle.INT_MOST_SEED + 1, "event": RaceEvent.Kind.size(), "laps": RaceEvent.INT_MOST_LAPS + 1, "season": Seasons.ARR_NAMES.size(),
		"weather": GameSettings.ARR_WEATHER_NAMES.size(), "time": GameSettings.ARR_TIME_HOURS.size(), "bike": MotorbikeController.ARR_CLASS_NAMES.size()}
	for strNumber: String in dicMost:
		var varNumber: Variant = dicSaid.get(strNumber)
		if not varNumber is float or not is_finite(varNumber) or float(varNumber) < 0.0 or float(varNumber) >= float(dicMost[strNumber]):
			return {}
		dicOut[strNumber] = int(varNumber)
	# (Not everyone has one, so without it, or with a silly one, the rest still counts.)
	var varTide: Variant = dicSaid.get("tide")
	var bolTide: bool = varTide is float and float(varTide) >= PlaceSettings.VC2_TIDE.x - 0.01 and float(varTide) <= PlaceSettings.VC2_TIDE.y + 0.01
	dicOut["tide"] = float(varTide) if bolTide else NAN
	dicOut["paint"] = BikeSetup.read_colours(dicSaid.get("paint"))
	return dicOut


## The name of this one, or a number for somebody without one.
func who(intNumber: int) -> String:
	var strName: String = str(nodRoom.dicOthers[intNumber].name) if nodRoom.dicOthers.has(intNumber) else ""
	return strName if not strName.is_empty() else "Rider %d" % intNumber


static func colour(intNumber: int) -> Color:
	return ARR_COLOURS[posmod(intNumber - 1, ARR_COLOURS.size())]


## On the same land, with a version of the game that says the same things.
func is_here(dicAbout: Dictionary) -> bool:
	return not dicAbout.is_empty() and int(dicAbout.v) == INT_VERSION and str(dicAbout.land) == land_key(nodMain.nodTerrain.settings as IslandSettings)


func _on_changed() -> void:
	if not is_on():
		strRide = "" # The server put an end to it, or the player.
		bolOwn = false
		_forget_host()
	elif nodRoom.enmState == LiveRoom.State.IN:
		_tell_who()
	for intNumber: int in dicRiders.keys():
		if not nodRoom.dicOthers.has(intNumber):
			dicRiders[intNumber].queue_free()
			dicRiders.erase(intNumber)
	for intNumber: int in nodRoom.dicOthers:
		var dicAbout: Dictionary = read_about(str(nodRoom.dicOthers[intNumber].info))
		if not dicRiders.has(intNumber):
			var nodNew: LiveRider = LiveRider.new()
			nodNew.nodTerrain = nodMain.nodTerrain
			nodNew.nodBike = nodMain.nodBike
			nodNew.colRider = colour(intNumber)
			dicRiders[intNumber] = nodNew
			add_child(nodNew)
		var nodRider: LiveRider = dicRiders[intNumber]
		nodRider.strWho = who(intNumber)
		if nodRider.dicAbout.get("land") != dicAbout.get("land"): # What came before is of another land.
			nodRider.forget()
		nodRider.dicAbout = dicAbout
		nodRider.bolHere = is_here(dicAbout)
		if not dicAbout.is_empty():
			nodRider.enmClass = int(dicAbout.bike) as MotorbikeController.Class
			nodRider.arrPaint = dicAbout.paint
	_share_tide()
	_watch_host()
	changed.emit()


## The sea is as high for everyone as for the one whose ride it is.
func _share_tide() -> void:
	var intHost: int = leader() if is_on() and not bolOwn else 0
	if intHost == 0:
		return
	var dicAbout: Dictionary = read_about(str(nodRoom.dicOthers[intHost].info))
	if is_here(dicAbout) and not is_nan(float(dicAbout.tide)) and not is_equal_approx(float(dicAbout.tide), GameSettings.fltTide):
		nodMain.use_tide(dicAbout.tide)


static func _forget_host() -> void:
	strHostLand = ""
	strMoved = ""


## Notices when the one whose ride it is has gone to another land.
func _watch_host() -> void:
	var intHost: int = leader() if is_on() and not bolOwn else 0
	if intHost == 0 or int(dicRiders[intHost].dicAbout.v) != INT_VERSION:
		return
	var strLand: String = str(dicRiders[intHost].dicAbout.land)
	if not strHostLand.is_empty() and strLand != strHostLand:
		strMoved = strLand
	strHostLand = strLand
	if dicRiders[intHost].bolHere:
		strMoved = ""


## The one whose ride it is, if they went to another land and ride there now, so that the player could follow. 0 if not, or if the
## player said no to that.
func whose_offer() -> int:
	var intHost: int = leader() if is_on() and not bolOwn and not strMoved.is_empty() else 0
	return intHost if intHost > 0 and bool(dicRiders[intHost].dicAbout.riding) and str(dicRiders[intHost].dicAbout.land) == strMoved else 0


## Who has come and who has gone.
func _tell_who() -> void:
	for intNumber: int in nodRoom.dicOthers:
		if not _dicNames.has(intNumber):
			told.emit("%s is here" % who(intNumber))
		_dicNames[intNumber] = who(intNumber)
	for intNumber: int in _dicNames.keys():
		if not nodRoom.dicOthers.has(intNumber):
			told.emit("%s has left" % _dicNames[intNumber])
			_dicNames.erase(intNumber)


func _on_heard(intNumber: int, arrData: Array[PackedByteArray]) -> void:
	if dicRiders.has(intNumber):
		dicRiders[intNumber].hear(arrData)


# ---------------------------------------------------------------- going where a friend is

## Whose settings to take: the one whose ride it is, or else the first of the others. 0 for nobody.
func leader() -> int:
	var intFirst: int = 0
	for intNumber: int in nodRoom.dicOthers:
		if read_about(str(nodRoom.dicOthers[intNumber].info)).is_empty():
			continue
		if bool(nodRoom.dicOthers[intNumber].host):
			return intNumber
		if intFirst == 0:
			intFirst = intNumber
	return intFirst if bolOwn else 0


## The friend to start behind on a free ride, or null: the one whose ride it is, or else the first, of those who can be seen
## riding freely on this land now.
func to_ride_with() -> LiveRider:
	if not is_on() or not nodMain.bolFree:
		return null
	var nodFirst: LiveRider = null
	for intNumber: int in dicRiders:
		var nodRider: LiveRider = dicRiders[intNumber]
		if not nodRider.visible or not rides_freely(nodRider.dicAbout):
			continue
		if nodRoom.dicOthers.has(intNumber) and bool(nodRoom.dicOthers[intNumber].host):
			return nodRider
		if nodFirst == null:
			nodFirst = nodRider
	return nodFirst


static func rides_freely(dicAbout: Dictionary) -> bool:
	return not dicAbout.is_empty() and bool(dicAbout.free) and bool(dicAbout.riding)


## In a race with friends, or on the grid of one.
static func races(dicAbout: Dictionary) -> bool:
	return not dicAbout.is_empty() and not bool(dicAbout.free) and int(dicAbout.event) == RaceEvent.Kind.RACE and not (dicAbout.race as Dictionary).is_empty()


## The friend whose settings one took is at a race on this route, so there is a grid to go to.
func has_race() -> bool:
	if not is_on() or leader() == 0 or not dicRiders.has(leader()):
		return false
	var dicAbout: Dictionary = dicRiders[leader()].dicAbout
	return races(dicAbout) and is_with(dicAbout) and GameSettings.intEvent == RaceEvent.Kind.RACE


## The friend whose settings one took rides on the player's route now, by themselves or against the clock.
func rides_route() -> bool:
	if not is_on() or leader() == 0 or not dicRiders.has(leader()):
		return false
	var dicAbout: Dictionary = dicRiders[leader()].dicAbout
	return not dicAbout.is_empty() and bool(dicAbout.riding) and not bool(dicAbout.free) and int(dicAbout.event) != RaceEvent.Kind.RACE and is_with(dicAbout)


## How far behind a friend this player starts (m): those who come at the same moment are not to stand in one another.
func gap() -> float:
	return FLT_BEHIND + FLT_NEXT_ROW * floorf(float(maxi(nodRoom.intNumber - 1, 0)) / float(ARR_START_LINES.size()))


## Already on the same roads, and riding the same way.
func is_with(dicAbout: Dictionary) -> bool:
	if not is_here(dicAbout) or bool(dicAbout.free) != nodMain.bolFree:
		return false
	if not nodMain.bolFree and bool(dicAbout.back) != nodMain.is_back():
		return false
	return nodMain.route_names().find(str(dicAbout.route)) in [nodMain.intRoute, -1]


## To where the leader() is, fetching the map from the server first if it is one the player lacks (strFetching says how that goes, and
## stop_fetching() ends it). Straight on to ride if they are on a free ride or at a race, or with bolRide whatever they ride.
## Gives back "" or why it can't be done.
func go_to(bolRide: bool = false) -> String:
	if not strFetching.is_empty() or leader() == 0:
		return ""
	var dicAbout: Dictionary = dicRiders[leader()].dicAbout
	if lacks_map(dicAbout):
		var strWho: String = who(leader())
		var strWrong: String = await _fetch_map(dicAbout, strWho)
		if not strWrong.is_empty():
			return strWrong
		var strLand: String = str(dicAbout.land)
		if leader() == 0: # Meanwhile anything can have happened.
			return "You have %s now, but %s is not there any more." % [dicAbout.title, strWho]
		dicAbout = dicRiders[leader()].dicAbout
		if str(dicAbout.land) != strLand and lacks_map(dicAbout):
			return "%s has gone on to %s." % [who(leader()), dicAbout.title]
	return nodMain.join_friend(dicAbout, bolRide or rides_freely(dicAbout) or races(dicAbout))


## Whether this friend is on a real place whose map file the player doesn't have.
static func lacks_map(dicAbout: Dictionary) -> bool:
	return not dicAbout.is_empty() and not str(dicAbout.place).is_empty() and _find_place(str(dicAbout.place), str(dicAbout.land)).is_empty()


## Puts the map this friend is on in the game, if the server has it. Gives back "" or what the player is to know.
func _fetch_map(dicAbout: Dictionary, strWho: String) -> String:
	_intFetch += 1
	var intFetch: int = _intFetch
	_objStore = MapStore.new(nodMain.nodShare.nodServer)
	_tell_fetching("Looking for %s on the server..." % dicAbout.title)
	var strWrong: String = await _objStore.look()
	if intFetch != _intFetch:
		return "Stopped."
	var dicMap: Dictionary = _objStore.find(str(dicAbout.place), str(dicAbout.land)) if strWrong.is_empty() else {}
	if not strWrong.is_empty():
		strWrong = "You don't have the map %s. %s" % [dicAbout.title, strWrong]
	elif dicMap.is_empty():
		strWrong = "You don't have the map %s, and it isn't on the server. Ask %s for the file %s, and add it under Change map on the title screen." % [dicAbout.title, strWho, dicAbout.place]
	elif MapStore.state_of(dicMap) == MapStore.State.OTHER: # (Of another place, or it would not be needed.)
		strWrong = "The map %s can't be put in the game: you have another map in a file called %s. Give that one another name first." % [dicAbout.title, dicMap.file]
	else:
		var strOf: String = "Fetching %s, %%d%%%% of %s" % [str(dicAbout.title).replace("%", "%%"), MapsMenu._bytes_text(int(dicMap.bytes))]
		_tell_fetching(strOf % 0)
		strWrong = await _objStore.install(dicMap, func(fltShare: float) -> void:
			if intFetch == _intFetch:
				_tell_fetching(strOf % roundi(fltShare * 100.0)))
		if intFetch != _intFetch:
			return "Stopped."
		if strWrong.is_empty() and lacks_map(dicAbout):
			strWrong = "The map on the server is not the one %s has. Ask them for the file %s." % [strWho, dicAbout.place]
	_tell_fetching("")
	return strWrong


func _tell_fetching(strNow: String) -> void:
	if strNow != strFetching:
		strFetching = strNow
		fetching.emit()


func stop_fetching() -> void:
	if strFetching.is_empty():
		return
	_intFetch += 1
	_objStore.stop()
	_tell_fetching("")


## Picks the land, route, season, weather and light that this friend has, as if on the title card. Gives back "" or why it can't be done.
## Main.join_friend() then loads what has to be loaded.
static func take(dicAbout: Dictionary) -> String:
	var strFile: String = ""
	if not str(dicAbout.place).is_empty():
		strFile = _find_place(str(dicAbout.place), str(dicAbout.land))
		if strFile.is_empty():
			return "You need the map file of %s for that." % dicAbout.title
	elif not LandStyle.is_seed(int(dicAbout.seed)) or not str(dicAbout.land).ends_with(" roads %d" % IslandBuilder.settings_for(int(dicAbout.seed)).roads_version()):
		return "You both need the same version of the game for that."
	GameSettings.strPlace = strFile
	if strFile.is_empty():
		GameSettings.intSeed = dicAbout.seed
	if not GameSettings.has_named_routes():
		for intRoute: int in RoadNet.ARR_ROUTES.size():
			if str(RoadNet.ARR_ROUTES[intRoute][0]) == str(dicAbout.route):
				GameSettings.intRoute = intRoute
	else:
		GameSettings.strPlaceRoute = dicAbout.route
	GameSettings.bolFree = dicAbout.free
	GameSettings.bolBack = dicAbout.back
	if int(dicAbout.event) != RaceEvent.Kind.RACE or races(dicAbout): # (Older games only race the computer riders.)
		GameSettings.intEvent = dicAbout.event
		GameSettings.intLaps = maxi(int(dicAbout.laps), 1)
		if RaceEvent.can_stop(GameSettings.intLaps, int(dicAbout.bike)): # (A skater can't say.)
			GameSettings.bolStops = dicAbout.stops
	else:
		GameSettings.intEvent = RaceEvent.Kind.PRACTICE
	if GameSettings.season() != int(dicAbout.season):
		GameSettings.intSeason = int(dicAbout.season) + 1
	GameSettings.intWeather = dicAbout.weather
	GameSettings.intTime = dicAbout.time
	if not is_nan(float(dicAbout.tide)): # (Main keeps it while in a ride.)
		GameSettings.fltTide = dicAbout.tide
	GameSettings.save_settings()
	return ""


## The player's own map file of that place, whatever its name is. "" if there is none. (Menus ask often, so it is kept until the files change.)
static func _find_place(strFile: String, strLand: String) -> String:
	var arrFiles: Array[String] = PlaceMap.files()
	var strNow: String = ""
	for strOne: String in arrFiles:
		var strPath: String = PlaceMap.STR_FOLDER.path_join(strOne)
		strNow += "%s %d %d\n" % [strOne, FileAccess.get_modified_time(strPath), FileAccess.get_size(strPath)]
	if strNow != _strPlaces:
		_strPlaces = strNow
		_dicPlaces.clear()
	var strKey: String = strFile + "\n" + strLand
	if _dicPlaces.has(strKey):
		return _dicPlaces[strKey]
	if arrFiles.has(strFile): # The likeliest first.
		arrFiles.erase(strFile)
		arrFiles.push_front(strFile)
	_dicPlaces[strKey] = ""
	for strOne: String in arrFiles:
		if PlaceSettings.key_of(str(PlaceMap.about(PlaceMap.STR_FOLDER.path_join(strOne)).get("name", PlaceMap.title_of(strOne)))) == strLand:
			_dicPlaces[strKey] = strOne
			break
	return _dicPlaces[strKey]
