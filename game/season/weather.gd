class_name Weather
extends Node3D
## The weather on the ride: what falls from the sky, how grey it gets, how wet the road is and what grip that
## leaves the bike. After SnowTrain's Weather, made to look right at 200 mph. In good weather the season's own drifts
## down (Seasons); bad weather comes over in spells of a few minutes, or stays, or never comes (intMode). The road
## gets wet in about half a minute of rain and takes a few minutes to dry. Above the snow line rain falls as snow.
##
## Drop it in: a Node3D with nodTerrain and nodBike set. Set enmSeason, intMode and fltDrawn; listen to
## `sky_changed` to light the scene again for fltBad (GameSettings.apply_time()).
##
## The falling itself is done by shaders/falling.gdshader, round the camera; this only sets how much.

## The sky is noticeably greyer or brighter than when this was last sent.
signal sky_changed

## In the order of GameSettings.ARR_WEATHER_NAMES.
enum Mode { CHANGING, DRY, WET }

const VC3_BOX: Vector3 = Vector3(64.0, 40.0, 64.0) # m round the camera; x and z must divide 4096, the step of the floating origin.
## Each kind: most at once, and falling.gdshader's settings.
const DIC_KINDS: Dictionary = {
	Seasons.Falling.SNOW: {"count": 6500, "drift": Vector3(0.7, -1.3, 0.35), "sway": 0.6, "size": Vector2(0.09, 0.09),
		"colour_a": Color(1.0, 1.0, 1.0), "colour_b": Color(0.92, 0.95, 1.0), "opacity": 0.85, "shape": 0},
	Seasons.Falling.RAIN: {"count": 9000, "drift": Vector3(0.9, -10.0, 0.4), "sway": 0.0, "size": Vector2(0.03, 0.7),
		"colour_a": Color(0.82, 0.87, 0.93), "colour_b": Color(0.7, 0.76, 0.84), "opacity": 0.65, "shape": 1},
	Seasons.Falling.LEAVES: {"count": 420, "drift": Vector3(1.3, -0.9, 0.6), "sway": 1.4, "size": Vector2(0.13, 0.2),
		"colour_a": Color(0.98, 0.78, 0.25), "colour_b": Color(0.6, 0.27, 0.1), "opacity": 1.0, "shape": 2},
	Seasons.Falling.PETALS: {"count": 1500, "drift": Vector3(1.0, -0.6, 0.45), "sway": 1.0, "size": Vector2(0.07, 0.09),
		"colour_a": Color(1.0, 0.85, 0.9), "colour_b": Color(1.0, 0.98, 0.96), "opacity": 1.0, "shape": 2},
}
## Seconds across one spell of weather (roughly), and over which it comes and goes.
const FLT_SPELL: float = 210.0
const FLT_EASE: float = 15.0
## How bad it is all the time when it is always wet.
const FLT_ALWAYS: float = 0.8
const FLT_SKY_STEP: float = 0.03

@export var nodTerrain: NoiseTerrain
@export var nodBike: RoadBike
## The share of the tyres' grip that a soaked road leaves.
@export_range(0.3, 1.0) var fltWetGrip: float = 0.75
## Seconds for heavy rain to soak a dry road, and for a soaked one to dry.
@export var fltSoaks: float = 35.0
@export var fltDries: float = 200.0
## -1: the weather does as it likes; 0 to 1 holds it there (0 fair, 1 the worst), for pictures and checks.
@export_range(-1.0, 1.0) var fltHold: float = -1.0

var enmSeason: Seasons.Season = Seasons.Season.SUMMER
var intMode: Mode = Mode.DRY:
	set(intNew):
		if intNew != intMode:
			intMode = intNew
			settle()
## Share of the rain, snow and leaves that is drawn. The road gets just as wet without.
var fltDrawn: float = 1.0
## How bad the weather is now, 0 (fair) to 1, and how wet the road, 0 (dry) to 1.
var fltBad: float = 0.0
var fltRoadWet: float = 0.0
## How fast the camera is going (m/s).
var vc3Moving: Vector3 = Vector3.ZERO

var _dicLayers: Dictionary[int, MultiMeshInstance3D] = {} # Seasons.Falling -> what falls, made when first needed.
var _dicAmounts: Dictionary[int, float] = {}    # Seasons.Falling -> how much falls now, 0 to 1.
var _nseSpells: FastNoiseLite = FastNoiseLite.new()
## The camera is in a tunnel: nothing falls there, and the road is dry.
var bolCovered: bool = false
var _fltTime: float = 0.0
var _bolWaits: bool = false
var _fltSkyWas: float = 0.0
var _vc3Eye: Vector3 = Vector3.INF


func _ready() -> void:
	_nseSpells.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nseSpells.frequency = 1.0 / FLT_SPELL
	_nseSpells.fractal_type = FastNoiseLite.FRACTAL_NONE
	_nseSpells.seed = randi() % 100000
	settle()


## For a race with friends: everyone who gives the same number has the same showers, from let_spells_go() on. Until then the
## weather stays as it is at the beginning of them.
func hold_spells(intSpells: int) -> void:
	_nseSpells.seed = intSpells
	_fltTime = 0.0
	_bolWaits = true
	settle()


func let_spells_go() -> void:
	_bolWaits = false


## Goes straight to the weather there should be now, with the road as wet as that makes it in the end.
func settle() -> void:
	fltBad = _wanted()
	fltRoadWet = _road_wanted()
	_dicAmounts.clear()
	_share()
	_fltSkyWas = fltBad
	sky_changed.emit()


func _process(fltDelta: float) -> void:
	step(fltDelta)
	var camNow: Camera3D = get_viewport().get_camera_3d()
	if camNow != null:
		_follow(camNow.global_position, fltDelta)
		bolCovered = _is_covered(camNow.global_position)
		show_falling(camNow.global_position, fltDelta)


## The weather and the road this much later (s). Checks can call it themselves.
func step(fltDelta: float) -> void:
	_fltTime += fltDelta if not _bolWaits else 0.0
	fltBad = move_toward(fltBad, _wanted(), fltDelta / FLT_EASE)
	var fltRoad: float = _road_wanted()
	fltRoadWet = move_toward(fltRoadWet, fltRoad, fltDelta * (maxf(fltBad, 0.3) / fltSoaks if fltRoad > fltRoadWet else 1.0 / fltDries))
	_share()
	if absf(fltBad - _fltSkyWas) > FLT_SKY_STEP or (fltBad != _fltSkyWas and fltBad == _wanted()):
		_fltSkyWas = fltBad
		sky_changed.emit()


## The share of the tyres' grip that this road leaves.
func grip() -> float:
	return lerpf(1.0, fltWetGrip, fltRoadWet)


func _share() -> void:
	RenderingServer.global_shader_parameter_set("road_wet", fltRoadWet)
	RenderingServer.global_shader_parameter_set("raining", fltBad if int(Seasons.look(enmSeason).wet) == Seasons.Falling.RAIN else 0.0)
	if nodBike != null:
		nodBike.fltSurface = 1.0 if bolCovered else grip()


func _wanted() -> float:
	if fltHold >= 0.0:
		return fltHold
	if intMode == Mode.DRY:
		return 0.0
	var fltSpells: float = badness_at(_fltTime, float(Seasons.look(enmSeason).wet_share))
	return fltSpells if intMode == Mode.CHANGING else lerpf(FLT_ALWAYS, 1.0, fltSpells)


## How wet the road ends up in this weather. In winter melting snow keeps it wet, unless it is always dry.
func _road_wanted() -> float:
	var fltLeast: float = float(Seasons.look(enmSeason).least_wet) if intMode != Mode.DRY else 0.0
	return maxf(smoothstep(0.02, 0.3, fltBad), fltLeast)


## How bad the weather is at a time (s), 0 to 1, being over 0 for about fltShare of the time.
func badness_at(fltSeconds: float, fltShare: float) -> float:
	# (Measured for SnowTrain: this noise is over 0.67 - 1.335 * share for about that share of the time.)
	var fltStart: float = 0.67 - 1.335 * fltShare
	return smoothstep(fltStart - 0.05, fltStart + 0.35, _nseSpells.get_noise_1d(fltSeconds))


# ---------------------------------------------------------------- what falls

## What falls at a height above the sea in this weather: Seasons.Falling -> amount, 0 to 1.
func falling_at(fltHigh: float) -> Dictionary[int, float]:
	var dicSeason: Dictionary = Seasons.look(enmSeason)
	var dicOut: Dictionary[int, float] = {}
	if int(dicSeason.fair) != Seasons.Falling.NOTHING and not (int(dicSeason.fair) == Seasons.Falling.SNOW and intMode == Mode.DRY):
		dicOut[int(dicSeason.fair)] = float(dicSeason.fair_amount) * (1.0 - 0.6 * fltBad) # (Leaves and petals thin out in the rain.)
	var intWet: int = int(dicSeason.wet)
	var vc3Snow: Vector3 = dicSeason.snow
	if intWet == Seasons.Falling.RAIN and vc3Snow.x > 0.0 and fltHigh > vc3Snow.x:
		intWet = Seasons.Falling.SNOW
	dicOut[intWet] = maxf(dicOut.get(intWet, 0.0), fltBad)
	return dicOut


func _is_covered(vc3Eye: Vector3) -> bool:
	var objRoads: RoadNet = (nodTerrain.settings as IslandSettings).objRoads
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	return objRoads != null and objRoads.is_covered(vc3Eye + Vector3(vc2Origin.x, 0.0, vc2Origin.y))


## The camera's speed slants what falls. Cuts and the floating origin's jumps don't count.
func _follow(vc3Eye: Vector3, fltDelta: float) -> void:
	if _vc3Eye.is_finite() and fltDelta > 0.0:
		var vc3Speed: Vector3 = (vc3Eye - _vc3Eye) / fltDelta
		if vc3Speed.length() < 130.0:
			vc3Moving = vc3Moving.lerp(vc3Speed, 1.0 - exp(-8.0 * fltDelta))
	_vc3Eye = vc3Eye


## Draws what falls round this place.
func show_falling(vc3Eye: Vector3, fltDelta: float) -> void:
	var dicWant: Dictionary[int, float] = falling_at(vc3Eye.y - nodTerrain.settings.sea_level)
	for intKind: int in DIC_KINDS:
		var fltNow: float = dicWant.get(intKind, 0.0)
		if _dicAmounts.has(intKind):
			fltNow = move_toward(_dicAmounts[intKind], fltNow, fltDelta / FLT_EASE * 2.0)
		_dicAmounts[intKind] = fltNow
		_show_kind(intKind, 0.0 if bolCovered else fltNow * fltDrawn)


func _show_kind(intKind: int, fltAmount: float) -> void:
	if not _dicLayers.has(intKind):
		if fltAmount <= 0.002:
			return
		_dicLayers[intKind] = _make_layer(DIC_KINDS[intKind])
	var nodLayer: MultiMeshInstance3D = _dicLayers[intKind]
	nodLayer.visible = fltAmount > 0.002
	if nodLayer.visible:
		nodLayer.multimesh.visible_instance_count = ceili(float(nodLayer.multimesh.instance_count) * clampf(fltAmount, 0.0, 1.0))
		(nodLayer.material_override as ShaderMaterial).set_shader_parameter("camera_velocity", vc3Moving)


func _make_layer(dicKind: Dictionary) -> MultiMeshInstance3D:
	var matNew: ShaderMaterial = ShaderMaterial.new()
	matNew.shader = load("res://game/shaders/falling.gdshader") as Shader
	matNew.set_shader_parameter("box", VC3_BOX)
	for strName: String in dicKind:
		if strName != "count":
			matNew.set_shader_parameter(strName, dicKind[strName])
	var mmsNew: MultiMesh = MultiMesh.new()
	mmsNew.transform_format = MultiMesh.TRANSFORM_3D
	mmsNew.mesh = QuadMesh.new()
	mmsNew.instance_count = int(dicKind.count)
	var rngPlace: RandomNumberGenerator = RandomNumberGenerator.new()
	rngPlace.seed = 11
	for intOne: int in mmsNew.instance_count:
		mmsNew.set_instance_transform(intOne, Transform3D(Basis.IDENTITY, Vector3(rngPlace.randf(), rngPlace.randf(), rngPlace.randf()) * VC3_BOX))
	var nodNew: MultiMeshInstance3D = MultiMeshInstance3D.new()
	nodNew.multimesh = mmsNew
	nodNew.material_override = matNew
	nodNew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodNew.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0) # Always round the camera.
	add_child(nodNew)
	return nodNew
