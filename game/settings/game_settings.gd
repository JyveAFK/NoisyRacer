class_name GameSettings
extends RefCounted
## The player's choices, kept between runs in user://settings.cfg: the island (seed), the route and
## the time of day from the title screen, and everything on the options card. Static, no autoload.
##
## Drop it in: nothing to add. Main calls setup() before the terrain starts; later calls do nothing.
## setup() also makes the Sound and Music audio buses, for when there is something to play on them.
## apply() does what needs no scene (volume, fullscreen, frame rate limit); Main does the rest.

const STR_PATH: String = "user://settings.cfg"
## The island everyone starts with, and the title screen's button goes back to.
const INT_FIRST_SEED: int = 1
const INT_MOST_SEED: int = 999999

const ARR_TIME_NAMES: Array[String] = ["Morning", "Midday", "Afternoon", "Evening"]
## For each: the sun's angle (degrees), colour and strength; the haze; the light from the sky; the sky.
## Afternoon is how game/main.tscn is lit.
const ARR_TIMES: Array[Dictionary] = [
	{"sun": Vector3(-24.0, 105.0, 0.0), "colour": Color(1.0, 0.88, 0.72), "energy": 1.25,
		"fog": Color(0.86, 0.86, 0.88), "ambient": 1.0,
		"zenith": Color(0.2, 0.38, 0.7), "horizon": Color(0.92, 0.87, 0.82), "ground": Color(0.5, 0.52, 0.55),
		"cloud_lit": Color(1.0, 0.92, 0.85), "cloud_shade": Color(0.54, 0.55, 0.66)},
	{"sun": Vector3(-60.0, 25.0, 0.0), "colour": Color(1.0, 0.98, 0.94), "energy": 1.4,
		"fog": Color(0.7, 0.8, 0.91), "ambient": 1.0,
		"zenith": Color(0.12, 0.32, 0.74), "horizon": Color(0.72, 0.83, 0.94), "ground": Color(0.45, 0.5, 0.55),
		"cloud_lit": Color(1.0, 1.0, 0.98), "cloud_shade": Color(0.52, 0.58, 0.7)},
	{"sun": Vector3(-36.0, -40.0, 0.0), "colour": Color(1.0, 0.95, 0.86), "energy": 1.35,
		"fog": Color(0.72, 0.81, 0.9), "ambient": 1.0,
		"zenith": Color(0.13, 0.33, 0.72), "horizon": Color(0.74, 0.83, 0.92), "ground": Color(0.45, 0.5, 0.55),
		"cloud_lit": Color(1.0, 0.98, 0.95), "cloud_shade": Color(0.5, 0.56, 0.68)},
	{"sun": Vector3(-10.0, -105.0, 0.0), "colour": Color(1.0, 0.68, 0.42), "energy": 1.2,
		"fog": Color(0.93, 0.78, 0.66), "ambient": 0.9,
		"zenith": Color(0.2, 0.3, 0.6), "horizon": Color(1.0, 0.77, 0.57), "ground": Color(0.48, 0.45, 0.45),
		"cloud_lit": Color(1.0, 0.8, 0.6), "cloud_shade": Color(0.48, 0.44, 0.55)},
]

const ARR_CAMERA_NAMES: Array[String] = ["Close", "Normal", "Far"]
const ARR_CAMERA_TIMES: Array[float] = [0.8, 1.0, 1.35]     # times the bike's own distances
const ARR_DETAIL_NAMES: Array[String] = ["Low: shorter view, faster", "Normal", "High: further view"]
const ARR_DETAIL_CELLS: Array[int] = [5, 8, 11]             # NoiseTerrain.view_cells
const ARR_SHADOW_NAMES: Array[String] = ["Off: fastest", "Short", "Normal", "Long"]
const ARR_SHADOW_TIMES: Array[float] = [0.0, 0.5, 1.0, 2.0] # times the Sun's own shadow distance
const ARR_TREE_NAMES: Array[String] = ["Shorter: thinner woods, faster", "Normal"]
## For each: NoiseTerrain.tree_detail_boost, and the largest cells with full tree models (m).
const ARR_TREE_BOOST: Array[int] = [0, 1]
const ARR_TREE_MODELS: Array[float] = [128.0, 256.0]
const ARR_SMOOTH_NAMES: Array[String] = ["Off: fastest", "2x", "4x", "8x"]
const ARR_SMOOTH: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const ARR_LIMIT_NAMES: Array[String] = ["As the screen", "30", "60", "120", "144"]
const ARR_LIMITS: Array[int] = [0, 30, 60, 120, 144]
## Audio buses besides Master, each playing through it.
const ARR_BUSES: Array[String] = ["Sound", "Music"]

static var intSeed: int = INT_FIRST_SEED
static var intRoute: int = 0
static var intTime: int = 2
static var intCamera: int = 1
static var intDetail: int = 1
static var intShadows: int = 2
static var intTrees: int = 1
static var intSmooth: int = 1
static var intLimit: int = 0
static var bolReadout: bool = true
static var bolFullscreen: bool = false
## Volume of each bus, 0 (silent) to 1.
static var dicVolume: Dictionary = {"Master": 0.9, "Sound": 1.0, "Music": 0.6}

static var _bolSetUp: bool = false


static func setup() -> void:
	if _bolSetUp:
		return
	_bolSetUp = true
	load_settings()
	for strBus: String in ARR_BUSES:
		if AudioServer.get_bus_index(strBus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, strBus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	apply()


static func apply() -> void:
	for strBus: String in dicVolume:
		var intBus: int = AudioServer.get_bus_index(strBus)
		if intBus >= 0:
			AudioServer.set_bus_volume_db(intBus, linear_to_db(maxf(float(dicVolume[strBus]), 0.0001)))
			AudioServer.set_bus_mute(intBus, float(dicVolume[strBus]) <= 0.001)
	Engine.max_fps = ARR_LIMITS[intLimit]
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	var intMode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var bolFull: bool = intMode == DisplayServer.WINDOW_MODE_FULLSCREEN or intMode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if bolFullscreen != bolFull:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bolFullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


static func save_settings(strPath: String = STR_PATH) -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	cfgFile.set_value("race", "seed", intSeed)
	cfgFile.set_value("race", "route", intRoute)
	cfgFile.set_value("race", "time", intTime)
	cfgFile.set_value("options", "camera", intCamera)
	cfgFile.set_value("options", "detail", intDetail)
	cfgFile.set_value("options", "shadows", intShadows)
	cfgFile.set_value("options", "trees", intTrees)
	cfgFile.set_value("options", "smooth_edges", intSmooth)
	cfgFile.set_value("options", "frame_limit", intLimit)
	cfgFile.set_value("options", "readout", bolReadout)
	cfgFile.set_value("options", "fullscreen", bolFullscreen)
	for strBus: String in dicVolume:
		cfgFile.set_value("volume", strBus, dicVolume[strBus])
	var intError: Error = cfgFile.save(strPath)
	if intError != OK:
		push_warning("GameSettings: could not save %s (%s)" % [strPath, error_string(intError)])


## Anything missing or out of range keeps its usual value.
static func load_settings(strPath: String = STR_PATH) -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	if cfgFile.load(strPath) != OK:
		return
	intSeed = _whole(cfgFile, "race", "seed", intSeed, INT_MOST_SEED + 1)
	intRoute = _whole(cfgFile, "race", "route", intRoute, RoadNet.ARR_ROUTES.size())
	intTime = _whole(cfgFile, "race", "time", intTime, ARR_TIMES.size())
	intCamera = _whole(cfgFile, "options", "camera", intCamera, ARR_CAMERA_TIMES.size())
	intDetail = _whole(cfgFile, "options", "detail", intDetail, ARR_DETAIL_CELLS.size())
	intShadows = _whole(cfgFile, "options", "shadows", intShadows, ARR_SHADOW_TIMES.size())
	intTrees = _whole(cfgFile, "options", "trees", intTrees, ARR_TREE_BOOST.size())
	intSmooth = _whole(cfgFile, "options", "smooth_edges", intSmooth, ARR_SMOOTH.size())
	intLimit = _whole(cfgFile, "options", "frame_limit", intLimit, ARR_LIMITS.size())
	bolReadout = cfgFile.get_value("options", "readout", bolReadout) == true
	bolFullscreen = cfgFile.get_value("options", "fullscreen", bolFullscreen) == true
	for strBus: String in dicVolume:
		var varVolume: Variant = cfgFile.get_value("volume", strBus, dicVolume[strBus])
		if varVolume is float or varVolume is int:
			dicVolume[strBus] = clampf(float(varVolume), 0.0, 1.0)


static func _whole(cfgFile: ConfigFile, strPart: String, strName: String, intUsual: int, intCount: int) -> int:
	var varValue: Variant = cfgFile.get_value(strPart, strName, intUsual)
	return int(varValue) if varValue is int and int(varValue) >= 0 and int(varValue) < intCount else intUsual


## Lights the scene for the chosen time of day.
static func apply_time(nodSun: DirectionalLight3D, envWorld: Environment) -> void:
	var dicTime: Dictionary = ARR_TIMES[intTime]
	nodSun.rotation_degrees = dicTime.sun
	nodSun.light_color = dicTime.colour
	nodSun.light_energy = dicTime.energy
	envWorld.fog_light_color = dicTime.fog
	envWorld.ambient_light_energy = dicTime.ambient
	var matSky: ShaderMaterial = envWorld.sky.sky_material as ShaderMaterial
	if matSky == null:
		return
	matSky.set_shader_parameter("zenith_color", dicTime.zenith)
	matSky.set_shader_parameter("horizon_color", dicTime.horizon)
	matSky.set_shader_parameter("ground_color", dicTime.ground)
	matSky.set_shader_parameter("cloud_lit_color", dicTime.cloud_lit)
	matSky.set_shader_parameter("cloud_shade_color", dicTime.cloud_shade)
