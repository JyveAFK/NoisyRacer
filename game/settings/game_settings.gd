class_name GameSettings
extends RefCounted
## The player's choices, kept between runs in user://settings.cfg: the island (seed), the route, the bike, the season, the
## weather and the time of day from the title screen, and everything on the options card. Static, no autoload.
##
## Drop it in: nothing to add. Main calls setup() before the terrain starts; later calls do nothing.
## setup() also makes the audio buses that the volume sliders are for (make_buses()). There is nothing on Music yet.
## On a phone or tablet everything starts at its fastest (use_phone_settings()), and in the web build on a computer lighter
## than in the game itself (use_browser_settings()); saved choices still win. What the web build starts with is on the
## Main node, group "Web build". Of how much it draws, it only saves what the player picked (pick()), so new values
## there count for everyone who did not, and AutoQuality can change the rest.
## apply() does what needs no scene (volume, fullscreen, frame rate limit); Main does the rest.

const STR_PATH: String = "user://settings.cfg"
## Where the web build keeps them when it is tried on a computer, so that the usual ones stay as they are.
const STR_WEB_PATH: String = "user://settings_web.cfg"
## The island everyone starts with, and the title screen's button goes back to.
const INT_FIRST_SEED: int = 1
## (Of the number the player picks. A seed itself has the style of the land in it too: LandStyle.)
const INT_MOST_SEED: int = LandStyle.INT_MOST_NUMBER

const ARR_TIME_NAMES: Array[String] = ["Morning", "Midday", "Afternoon", "Evening", "Night", "Current machine time"]
## The hour each stands for (see DayLight). Below 0: the computer's own clock.
const ARR_TIME_HOURS: Array[float] = [8.0, 12.5, 16.0, 19.5, 0.0, -1.0]

## The order of the bikes in the lists on the title screen and the pause card. Move them round as you like, each one once:
## what is saved goes by the class itself, so settings, lap times and ghosts stay as they are.
const ARR_BIKE_ORDER: Array[MotorbikeController.Class] = [
	MotorbikeController.Class.SPORTBIKE,
	MotorbikeController.Class.SUPERSPORT,
	MotorbikeController.Class.SUPERSTOCK,
	MotorbikeController.Class.SUPERBIKE,
	MotorbikeController.Class.SIDECAR,
	MotorbikeController.Class.KART,
	MotorbikeController.Class.STOCK_CAR,
	MotorbikeController.Class.GRAND_PRIX,
	MotorbikeController.Class.TROLLEY,
	MotorbikeController.Class.SKATER,
]
## How much riding help each bike starts with, until the player moves its slider: most on the slowest, less on each faster one.
## 0 is none, 0.5 easy, 1 auto (RoadBike.fltHelp).
const DIC_FIRST_HELP: Dictionary[MotorbikeController.Class, float] = {
	MotorbikeController.Class.SPORTBIKE: 0.5,
	MotorbikeController.Class.SUPERSPORT: 0.4,
	MotorbikeController.Class.SUPERSTOCK: 0.3,
	MotorbikeController.Class.SUPERBIKE: 0.2,
	MotorbikeController.Class.SIDECAR: 0.5,
	MotorbikeController.Class.KART: 0.3,
	MotorbikeController.Class.SKATER: 0.3,
	MotorbikeController.Class.TROLLEY: 0.3,
	MotorbikeController.Class.GRAND_PRIX: 0.3,
	MotorbikeController.Class.STOCK_CAR: 0.3,
}

## The season: the one outside by the date, or one of Seasons.Season, plus 1.
const ARR_SEASON_NAMES: Array[String] = ["By the date", "Spring", "Summer", "Autumn", "Winter"]
## In the order of Weather.Mode.
const ARR_WEATHER_NAMES: Array[String] = ["Changing weather", "Always dry", "Always wet"]
## How much of the falling rain, snow and leaves is drawn (Weather.fltDrawn).
const ARR_FALLING_NAMES: Array[String] = ["Not drawn: fastest", "Light", "Normal"]
const ARR_FALLING: Array[float] = [0.0, 0.35, 1.0]

## The route map, in the order of RouteMap.View; M goes through them.
const ARR_MAP_NAMES: Array[String] = ["Whole route", "Zoomed: the road ahead", "Off"]
## How far ahead the zoomed map shows, times RouteMap.fltZoomMiles.
const ARR_ZOOM_TIMES: Array[float] = [0.5, 0.75, 1.0, 1.5, 2.0]
## The speed and rev dials: times BikeDials.fltDiameter, or 0 for none.
const ARR_DIAL_NAMES: Array[String] = ["Off", "Small", "Normal", "Large"]
const ARR_DIAL_TIMES: Array[float] = [0.0, 0.75, 1.0, 1.35]

const ARR_CAMERA_NAMES: Array[String] = ["Close", "Normal", "Far"]
const ARR_CAMERA_TIMES: Array[float] = [0.8, 1.0, 1.35]     # times the bike's own distances
# New choices go at the end of a table, as the file holds their numbers.
const ARR_DETAIL_NAMES: Array[String] = ["Low: shorter view, faster", "Normal", "High: further view", "Phone: shortest view, fastest"]
const ARR_DETAIL_CELLS: Array[int] = [5, 8, 11, 3]          # NoiseTerrain.view_cells
const ARR_DETAIL_SIDES: Array[float] = [880.0, 880.0, 880.0, 480.0] # RoadSideView.fltNear (m)
const ARR_CLOUD_NAMES: Array[String] = ["Low: fastest", "Medium", "Normal"]
const ARR_CLOUDS: Array[int] = [6, 10, 16]                  # NoiseTerrainSky.cloud_steps
const ARR_SHADOW_NAMES: Array[String] = ["Off: fastest", "Short", "Normal", "Long"]
const ARR_SHADOW_TIMES: Array[float] = [0.0, 0.5, 1.0, 2.0] # times the Sun's own shadow distance
## Shadows of trees further off than the real ones: on the ground, on the trees themselves, or both.
const ARR_FAR_NAMES: Array[String] = ["Off", "On the ground", "On the trees", "Both"]
const ARR_TREE_NAMES: Array[String] = ["Shorter: thinner woods, faster", "Normal", "Phone: fewest trees, plain sea, fastest"]
const INT_TREES_PHONE: int = 2
## For each: what it changes on the NoiseTerrain, from what main.tscn has.
const ARR_TREE_TERRAIN: Array[Dictionary] = [
	{"tree_detail_boost": 0},
	{"tree_detail_boost": 1},
	{"tree_detail_boost": 0, "tree_grid": 14, "tree_model_cell_size": 64.0, "cell_resolution": 32, "lod_distance": 1.3,
		"impostor_normal_map": false, "cache_memory_mb": 40.0},
]
## The least of fltSharp.
const FLT_LEAST_SHARP: float = 0.3
## The choices for it that versions up to 18 saved by number.
const ARR_OLD_SHARP: Array[float] = [0.5, 0.75, 1.0]
const ARR_SMOOTH_NAMES: Array[String] = ["Off: fastest", "2x", "4x", "8x"]
const ARR_SMOOTH: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const ARR_LIMIT_NAMES: Array[String] = ["As the screen", "30", "60", "120", "144"]
const ARR_LIMITS: Array[int] = [0, 30, 60, 120, 144]
## The on-screen controls (TouchControls), in the order of intTouch.
const ARR_TOUCH_NAMES: Array[String] = ["On phones and tablets", "Always", "Never"]
## Audio buses besides Master, each playing through it.
const ARR_BUSES: Array[String] = ["Engine", "Wind", "Sound", "Music"]
## The volume sliders: what each bus is called. (Music gets one once there is any.)
const DIC_BUS_NAMES: Dictionary[String, String] = {"Master": "Volume", "Engine": "Engines", "Wind": "Wind", "Sound": "Road and rain"}

static var intSeed: int = INT_FIRST_SEED
## The map file of a real place (PlaceMap.files()), or "" for the island made from the seed.
static var strPlace: String = ""
static var intRoute: int = 0
## The route of a real place, by name: every map file has its own.
static var strPlaceRoute: String = ""
## The route is ridden backwards (RoadRoute.objBack), where it can be.
static var bolBack: bool = false
## Riding anywhere, with every road open, rather than round the route. That then says where it starts.
static var bolFree: bool = false
## The class of bike (MotorbikeController.Class).
static var intBike: int = 0
## What kind of ride on a route: RaceEvent.Kind. (Practice is laps without end.)
static var intEvent: int = 0
## And how many laps a time trial or a race has, and how good the rivals are (0 to 1).
static var intLaps: int = 3
static var fltRivals: float = 0.5
## With stops for fuel, tyres and the toilet, in events that are long enough.
static var bolStops: bool = false
## How high the sea is at a real place with beaches (PlaceSettings.any_tide()), or NAN before the first. Not saved: every
## time a map is loaded it is another, but not during a ride with friends, who all have the same.
static var fltTide: float = NAN
static var intTime: int = 2
static var intSeason: int = 0
static var intWeather: int = 0
static var intFalling: int = 2
## Cold tyres hold less until they are warm (MotorbikeController.bolTyreWarmth).
static var bolWarmth: bool = true
## How much of the riding is done for you on each class of bike, 0 to 1 (RoadBike.fltHelp).
static var dicHelp: Dictionary[MotorbikeController.Class, float] = DIC_FIRST_HELP.duplicate()
## That of the bike chosen now (intBike). Choose the bike first, then set this. In an event of the campaign it is what that one is
## ridden with, which has a limit.
static var fltHelp: float:
	get:
		return Campaign.fltHelp if Campaign.is_on() else dicHelp[intBike as MotorbikeController.Class]
	set(fltShare):
		if Campaign.is_on():
			fltShare = Campaign.take_help(fltShare)
		dicHelp[intBike as MotorbikeController.Class] = fltShare
static var intCamera: int = 1
static var intDetail: int = 1
static var intShadows: int = 2
static var intFar: int = 3
static var intTrees: int = 1
static var intClouds: int = 2
static var intSmooth: int = 1
## How sharp the island is drawn, in shares of the screen's own pixels. Menus are always at full sharpness.
static var fltSharp: float = 1.0
static var intLimit: int = 0
static var intTouch: int = 0
## Not saved: every start has it hidden until F3.
static var bolReadout: bool = false
static var intMap: int = 0
static var intZoom: int = 2
## RouteMap.fltZoomMiles in the scene, to name the choices of intZoom by. Not saved.
static var fltZoomMiles: float = 1.0
static var intDials: int = 2
static var bolGhost: bool = false
static var bolFullscreen: bool = false
## Every vehicle can be ridden outside the campaign, earned there or not (Campaign.is_open()).
static var bolUnlockAll: bool = false
## The player's own choice of what to ride, while an event of the campaign has taken its place (Campaign.begin()); else null.
static var objOwn: RideChoice = null
## Volume of each bus, 0 (silent) to 1.
static var dicVolume: Dictionary = {"Master": 0.9, "Engine": 1.0, "Wind": 1.0, "Sound": 1.0, "Music": 0.6}

## This is the web build, or it is being tried on a computer (Main.enmWebBuild).
static var bolWeb: bool = false
## The web build changes sharpness, clouds and smooth edges by the frame rate (AutoQuality).
static var bolAuto: bool = true
## What of how much is drawn the player has picked: the names it is saved by. Only the web build asks.
static var dicPicked: Dictionary[String, bool] = {}

static var _bolSetUp: bool = false


## dicWeb: what the web build starts with (Main.web_start()), or empty for the game itself.
static func setup(dicWeb: Dictionary[String, Variant] = {}) -> void:
	if _bolSetUp:
		return
	_bolSetUp = true
	bolWeb = not dicWeb.is_empty()
	if bolWeb:
		use_browser_settings()
		intClouds = dicWeb.clouds
		intDetail = dicWeb.detail
		fltSharp = dicWeb.sharp
		intSmooth = 1 if dicWeb.smooth else 0
		bolAuto = dicWeb.auto
	if is_handheld():
		use_phone_settings()
	if bolWeb:
		AutoQuality.set_up(float(dicWeb.target_fps), float(dicWeb.lowest_sharp))
	load_settings()
	make_buses()
	apply()


static func make_buses() -> void:
	for strBus: String in ARR_BUSES:
		make_bus(strBus, "Master")


## The number of the audio bus of this name, made if there is none yet.
static func make_bus(strBus: String, strInto: String) -> int:
	if AudioServer.get_bus_index(strBus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, strBus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, strInto)
	return AudioServer.get_bus_index(strBus)


## Everything that costs speed at its fastest: what a phone starts with.
static func use_phone_settings() -> void:
	intDetail = 3
	intShadows = 0
	intFar = 0
	intTrees = INT_TREES_PHONE
	intClouds = 0
	intSmooth = 0
	fltSharp = 0.5
	intLimit = 2
	intFalling = 1


## What the web build starts with on a computer, between a phone and the game itself, besides what the Main node says.
static func use_browser_settings() -> void:
	intShadows = 0
	intFar = 1
	intTrees = INT_TREES_PHONE
	intFalling = 1


## The player chose this one (by the name it is saved by): AutoQuality leaves it alone from now on, and it is saved.
static func pick(strName: String) -> void:
	dicPicked[strName] = true


## A browser has its own way to leave a page, and shows no folders.
static func in_browser() -> bool:
	return OS.has_feature("web")


static func path() -> String:
	return STR_WEB_PATH if bolWeb and not in_browser() else STR_PATH


## Whether the Sun can throw real shadows. The web's and phones' renderer adds the light of a sun with shadows on top of the
## finished picture, which makes everything in the sun far too bright.
static func can_shadow() -> bool:
	return not NoiseTerrain.is_compatibility_renderer()


static func apply() -> void:
	for strBus: String in dicVolume:
		var intBus: int = AudioServer.get_bus_index(strBus)
		if intBus >= 0:
			AudioServer.set_bus_volume_db(intBus, linear_to_db(maxf(float(dicVolume[strBus]), 0.0001)))
			AudioServer.set_bus_mute(intBus, float(dicVolume[strBus]) <= 0.001)
	Engine.max_fps = ARR_LIMITS[intLimit]
	# (A phone is always fullscreen; asking for a window would bring its system bars back.)
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor() or OS.has_feature("mobile"):
		return
	var intMode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var bolFull: bool = intMode == DisplayServer.WINDOW_MODE_FULLSCREEN or intMode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if bolFullscreen != bolFull:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bolFullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## In an event of the campaign too it is the player's own choice of what to ride that is saved.
static func save_settings(strPath: String = path()) -> void:
	if objOwn == null:
		_write(strPath)
		return
	var objLent: RideChoice = RideChoice.now()
	objOwn.use()
	_write(strPath)
	objLent.use()


static func _write(strPath: String) -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	cfgFile.set_value("race", "seed", intSeed)
	cfgFile.set_value("race", "place", strPlace)
	cfgFile.set_value("race", "route", intRoute)
	cfgFile.set_value("race", "place_route", strPlaceRoute)
	cfgFile.set_value("race", "backwards", bolBack)
	cfgFile.set_value("race", "free_ride", bolFree)
	cfgFile.set_value("race", "bike", intBike)
	cfgFile.set_value("race", "event", intEvent)
	cfgFile.set_value("race", "laps", intLaps)
	cfgFile.set_value("race", "rivals", fltRivals)
	cfgFile.set_value("race", "stops", bolStops)
	cfgFile.set_value("race", "time", intTime)
	cfgFile.set_value("race", "season", intSeason)
	cfgFile.set_value("race", "weather", intWeather)
	for enmOne: MotorbikeController.Class in dicHelp:
		cfgFile.set_value("riding_help", _help_key(enmOne), dicHelp[enmOne])
	BikeSetup.store(cfgFile)
	_store(cfgFile, "falling", intFalling)
	cfgFile.set_value("options", "tyre_warmth", bolWarmth)
	cfgFile.set_value("options", "camera", intCamera)
	_store(cfgFile, "detail", intDetail)
	_store(cfgFile, "shadows", intShadows)
	_store(cfgFile, "far_shadows", intFar)
	_store(cfgFile, "trees", intTrees)
	_store(cfgFile, "smooth_edges", intSmooth)
	_store(cfgFile, "clouds", intClouds)
	_store(cfgFile, "render_scale", fltSharp)
	if bolWeb:
		cfgFile.set_value("options", "auto_quality", bolAuto)
	cfgFile.set_value("options", "frame_limit", intLimit)
	cfgFile.set_value("options", "touch", intTouch)
	cfgFile.set_value("options", "map_view", intMap)
	cfgFile.set_value("options", "map_zoom", intZoom)
	cfgFile.set_value("options", "dials", intDials)
	# Not "ghost": older versions saved that as on for everyone, chosen or not.
	cfgFile.set_value("options", "own_ghost", bolGhost)
	cfgFile.set_value("options", "fullscreen", bolFullscreen)
	cfgFile.set_value("options", "unlock_all", bolUnlockAll)
	for strBus: String in dicVolume:
		cfgFile.set_value("volume", strBus, dicVolume[strBus])
	var intError: Error = cfgFile.save(strPath)
	if intError != OK:
		push_warning("GameSettings: could not save %s (%s)" % [strPath, error_string(intError)])


## One of how much is drawn: in the web build only if the player picked it.
static func _store(cfgFile: ConfigFile, strName: String, varValue: Variant) -> void:
	if not bolWeb or dicPicked.has(strName):
		cfgFile.set_value("options", strName, varValue)


## Is the route kept by its name (strPlaceRoute)? Every island has the same ones, so there its number will do (intRoute); real
## places and lakes each have their own.
static func has_named_routes() -> bool:
	return not strPlace.is_empty() or LandStyle.is_lake(intSeed)


## Anything missing or out of range keeps its usual value.
static func load_settings(strPath: String = path()) -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	if cfgFile.load(strPath) != OK:
		return
	var intKept: int = _whole(cfgFile, "race", "seed", intSeed, LandStyle.INT_MOST_SEED + 1)
	intSeed = intKept if LandStyle.is_seed(intKept) else intSeed
	var strFile: String = str(cfgFile.get_value("race", "place", strPlace))
	strPlace = strFile if strFile in PlaceMap.files() else ""
	intRoute = _whole(cfgFile, "race", "route", intRoute, RoadNet.ARR_ROUTES.size())
	strPlaceRoute = str(cfgFile.get_value("race", "place_route", strPlaceRoute))
	bolBack = cfgFile.get_value("race", "backwards", bolBack) == true
	bolFree = cfgFile.get_value("race", "free_ride", bolFree) == true
	intBike = _whole(cfgFile, "race", "bike", intBike, MotorbikeController.ARR_CLASS_NAMES.size())
	intEvent = _whole(cfgFile, "race", "event", intEvent, RaceEvent.Kind.size())
	intLaps = maxi(_whole(cfgFile, "race", "laps", intLaps, RaceEvent.INT_MOST_LAPS + 1), 1)
	var varRivals: Variant = cfgFile.get_value("race", "rivals", fltRivals)
	if varRivals is float or varRivals is int:
		fltRivals = clampf(float(varRivals), 0.0, 1.0)
	bolStops = cfgFile.get_value("race", "stops", bolStops) == true
	intTime = _whole(cfgFile, "race", "time", intTime, ARR_TIME_HOURS.size())
	intSeason = _whole(cfgFile, "race", "season", intSeason, ARR_SEASON_NAMES.size())
	intWeather = _whole(cfgFile, "race", "weather", intWeather, ARR_WEATHER_NAMES.size())
	intFalling = _whole(cfgFile, "options", "falling", intFalling, ARR_FALLING.size())
	bolWarmth = cfgFile.get_value("options", "tyre_warmth", bolWarmth) != false
	if cfgFile.has_section("riding_help"):
		for enmOne: MotorbikeController.Class in dicHelp:
			dicHelp[enmOne] = _share(cfgFile.get_value("riding_help", _help_key(enmOne), dicHelp[enmOne]), dicHelp[enmOne])
	else:
		# One amount for every bike, from before each had its own: it stays with the bike it was last used on.
		# (Even older versions saved you, easy or auto as 0, 1 or 2, and the map as on or off. Before that there was no help.)
		fltHelp = _share(cfgFile.get_value("race", "help_share", float(_whole(cfgFile, "race", "help", 0, 3)) * 0.5), fltHelp)
	BikeSetup.load_from(cfgFile)
	intCamera = _whole(cfgFile, "options", "camera", intCamera, ARR_CAMERA_TIMES.size())
	intDetail = _whole(cfgFile, "options", "detail", intDetail, ARR_DETAIL_CELLS.size())
	intShadows = _whole(cfgFile, "options", "shadows", intShadows, ARR_SHADOW_TIMES.size())
	intFar = _whole(cfgFile, "options", "far_shadows", intFar, ARR_FAR_NAMES.size())
	intTrees = _whole(cfgFile, "options", "trees", intTrees, ARR_TREE_TERRAIN.size())
	intSmooth = _whole(cfgFile, "options", "smooth_edges", intSmooth, ARR_SMOOTH.size())
	# (Up to version 18 the detail for phones, number 3, had the low clouds, and sharpness was one of three.)
	intClouds = _whole(cfgFile, "options", "clouds", 0 if intDetail == 3 else intClouds, ARR_CLOUDS.size())
	var intOldSharp: int = _whole(cfgFile, "options", "sharpness", -1, ARR_OLD_SHARP.size())
	var varSharp: Variant = cfgFile.get_value("options", "render_scale", ARR_OLD_SHARP[intOldSharp] if intOldSharp >= 0 else fltSharp)
	if varSharp is float or varSharp is int:
		fltSharp = clampf(float(varSharp), FLT_LEAST_SHARP, 1.0)
	bolAuto = cfgFile.get_value("options", "auto_quality", bolAuto) == true
	for strName: String in ["falling", "detail", "shadows", "far_shadows", "trees", "smooth_edges", "clouds", "render_scale"]:
		if cfgFile.has_section_key("options", strName):
			pick(strName)
	intLimit = _whole(cfgFile, "options", "frame_limit", intLimit, ARR_LIMITS.size())
	intTouch = _whole(cfgFile, "options", "touch", intTouch, ARR_TOUCH_NAMES.size())
	intMap = _whole(cfgFile, "options", "map_view", 2 if cfgFile.get_value("options", "map", true) == false else intMap, ARR_MAP_NAMES.size())
	intZoom = _whole(cfgFile, "options", "map_zoom", intZoom, ARR_ZOOM_TIMES.size())
	intDials = _whole(cfgFile, "options", "dials", intDials, ARR_DIAL_TIMES.size())
	bolGhost = cfgFile.get_value("options", "own_ghost", bolGhost) == true
	bolFullscreen = cfgFile.get_value("options", "fullscreen", bolFullscreen) == true
	bolUnlockAll = cfgFile.get_value("options", "unlock_all", bolUnlockAll) == true
	for strBus: String in dicVolume:
		var varVolume: Variant = cfgFile.get_value("volume", strBus, dicVolume[strBus])
		if varVolume is float or varVolume is int:
			dicVolume[strBus] = clampf(float(varVolume), 0.0, 1.0)


static func _whole(cfgFile: ConfigFile, strPart: String, strName: String, intUsual: int, intCount: int) -> int:
	var varValue: Variant = cfgFile.get_value(strPart, strName, intUsual)
	return int(varValue) if varValue is int and int(varValue) >= 0 and int(varValue) < intCount else intUsual


## 0 to 1, or the usual one if it is not a number.
static func _share(varValue: Variant, fltUsual: float) -> float:
	return clampf(float(varValue), 0.0, 1.0) if varValue is float or varValue is int else fltUsual


## What the help of this class is saved by.
static func _help_key(enmClass: MotorbikeController.Class) -> String:
	return MotorbikeController.ARR_CLASS_NAMES[enmClass].to_lower()


## What the riding help is called at this setting.
static func help_name(fltShare: float) -> String:
	if fltShare < 0.001:
		return "None"
	if fltShare > RoadBike.FLT_AUTO - 0.001:
		return "Auto"
	return "Easy" if is_equal_approx(fltShare, RoadBike.FLT_EASY) else "%.2f" % fltShare


## The choices of intZoom, in miles.
static func zoom_names() -> Array[String]:
	var arrNames: Array[String] = []
	for fltTimes: float in ARR_ZOOM_TIMES:
		var fltMiles: float = snappedf(fltZoomMiles * fltTimes, 0.01)
		arrNames.append("%s mile%s ahead" % [str(fltMiles).trim_suffix(".0"), "" if fltMiles == 1.0 else "s"])
	return arrNames


## Whether the on-screen controls are there.
static func touch_shown() -> bool:
	return intTouch == 1 or (intTouch == 0 and is_handheld())


## A phone or tablet, also in its browser. An iPad's browser says it is a Mac, but no Mac has a touch
## screen. Other computers with one do not count: they have keys.
static func is_handheld() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
			or (OS.has_feature("web_macos") and DisplayServer.is_touchscreen_available())


## The season chosen, or the one outside.
static func season() -> Seasons.Season:
	return Seasons.from_date() if intSeason == 0 else (intSeason - 1) as Seasons.Season


## The hour chosen, 0 to 24, as DayLight's table has it: by the computer's clock, a season's day has its own length.
static func hour(enmSeason: Seasons.Season = Seasons.Season.SUMMER) -> float:
	if ARR_TIME_HOURS[intTime] >= 0.0:
		return ARR_TIME_HOURS[intTime]
	var dicSeason: Dictionary = Seasons.look(enmSeason)
	return DayLight.table_hour(DayLight.clock_hour(), float(dicSeason.sunrise), float(dicSeason.sunset))


## Lights the scene for the chosen time of day in this season, under a sky that is greyed over by fltGrey (0 to 1),
## and gives back the look used.
static func apply_time(nodSun: DirectionalLight3D, envWorld: Environment, enmSeason: Seasons.Season = Seasons.Season.SUMMER, fltGrey: float = 0.0) -> Dictionary:
	var dicTime: Dictionary = DayLight.outside(hour(enmSeason), float(Seasons.look(enmSeason).sun_height), fltGrey)
	nodSun.rotation_degrees = dicTime.sun
	nodSun.light_color = dicTime.colour
	nodSun.light_energy = dicTime.energy
	envWorld.fog_light_color = dicTime.fog
	envWorld.ambient_light_energy = dicTime.ambient
	var matSky: ShaderMaterial = envWorld.sky.sky_material as ShaderMaterial
	if matSky == null:
		return dicTime
	matSky.set_shader_parameter("zenith_color", dicTime.zenith)
	matSky.set_shader_parameter("horizon_color", dicTime.horizon)
	matSky.set_shader_parameter("ground_color", dicTime.ground)
	matSky.set_shader_parameter("cloud_lit_color", dicTime.cloud_lit)
	matSky.set_shader_parameter("cloud_shade_color", dicTime.cloud_shade)
	return dicTime
