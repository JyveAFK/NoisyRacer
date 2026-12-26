class_name GhostRider
extends Node3D
## The ghost to race against: a see-through bike that rides the player's own best lap of the route again.
## Every lap ridden is recorded, whether the ghost is on or off. The best one from a standing start and
## the best flying one are kept, with laps ridden with any help, and those on a wet road, apart from the rest. A lap with a crash is not
## kept, nor one that missed out part of the route, or that the bike rode by itself.
##
## Drop it in: a Node3D with nodTerrain and nodBike set. Call prepare() with the route, and set bolOn.

const STR_FOLDER: String = "user://ghosts"
## Raise it when what is in the file changes. Old files are then not used.
const INT_VERSION: int = 2
## A place is noted this often (s): x, y, z, heading, lean and the distance ridden so far.
const FLT_EVERY: float = 0.1
const INT_EACH: int = 6
## Going further than this in one step is being put back on the road somewhere else (m).
const FLT_JUMPED: float = 40.0
## A lap may be this much shorter than the route, from riding on the inside (m).
const FLT_SHORT: float = 40.0
const COL_GHOST: Color = Color(0.62, 0.86, 1.0)

@export var nodTerrain: NoiseTerrain
## The player's bike, which is recorded, and whose clock the ghost keeps to.
@export var nodBike: RoadBike
@export var bolOn: bool = false

var objRoute: RoadRoute = null
## The laps kept for this route: "own_standing", "own_flying", "easy_standing" and "easy_flying" (easy
## for any help short of auto), and the same after "wet_" for a wet road, each with {"time": seconds, "notes": PackedFloat32Array}, or not there yet.
var dicBest: Dictionary = {}

## The notes of the lap being raced.
var _fltNotes: PackedFloat32Array = PackedFloat32Array()
var _nodModel: MotorbikeModel = null
var _arrMeshes: Array[MeshInstance3D] = []
var _fltFaint: float = -1.0
## The lap being ridden now: its notes, whether it can be kept, and how it was ridden.
var _fltNew: PackedFloat32Array = PackedFloat32Array()
var _bolGood: bool = false
var _bolEasy: bool = false
var _bolStanding: bool = false
var _fltRidden: float = 0.0
var _fltFurthest: float = 0.0
var _fltWasAlong: float = 0.0
## The bike at the last step, as a note, and what the lap's clock said.
var _fltWas: PackedFloat32Array = PackedFloat32Array()
var _fltWasClock: float = 0.0


func _ready() -> void:
	nodBike.got_on.connect(func(fltFrom: float) -> void: _begin(fltFrom == 0.0, true))
	nodBike.moved.connect(_on_moved)
	nodBike.lapped.connect(_on_lapped)
	nodBike.crashed.connect(func(_strWhy: String) -> void: _bolGood = false)
	_tidy()


## The laps kept for this route, from before.
func prepare(objFor: RoadRoute) -> void:
	if objRoute == objFor:
		return
	objRoute = objFor
	_bolGood = false
	dicBest = {}
	_load()


func _process(_fltDelta: float) -> void:
	_show()


# ---------------------------------------------------------------- racing it

## The lap to race now: one like this lap if there is one, or else the other kind.
func _to_race() -> PackedFloat32Array:
	if nodBike.is_auto():
		return PackedFloat32Array()
	var arrKinds: Array[String] = ["standing", "flying"]
	if nodBike.intLap > 1:
		arrKinds.reverse()
	for strKind: String in arrKinds:
		var strName: String = _name_for(nodBike.bolWetLap, nodBike.is_helped(), strKind)
		if dicBest.has(strName):
			return (dicBest[strName] as Dictionary).notes
	return PackedFloat32Array()


static func _name_for(bolWet: bool, bolEasy: bool, strKind: String) -> String:
	return ("wet_" if bolWet else "") + ("easy_" if bolEasy else "own_") + strKind


## The moment in the recording that the player's clock stands at, or -1 when there is no lap to compare.
func _moment() -> float:
	if not bolOn or nodBike.objRoute == null or nodBike.objRoute != objRoute or nodBike.intLap < 1 or _fltNotes.is_empty():
		return -1.0
	return nodBike.fltClock


func _show() -> void:
	_fltNotes = _to_race()
	var fltAt: float = _moment() / FLT_EVERY
	var intNote: int = floori(fltAt)
	if fltAt < 0.0 or (intNote + 2) * INT_EACH > _fltNotes.size():
		visible = false
		return
	if _nodModel == null:
		_make_model()
	visible = true
	var fltPart: float = fltAt - float(intNote)
	var vc3From: Vector3 = _place(intNote)
	var vc3To: Vector3 = _place(intNote + 1)
	var vc3At: Vector3 = vc3From.cubic_interpolate(vc3To, _place(maxi(intNote - 1, 0)), _place(mini(intNote + 2, floori(float(_fltNotes.size()) / INT_EACH) - 1)), fltPart)
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var fltHeading: float = lerp_angle(_note(intNote, 3), _note(intNote + 1, 3), fltPart)
	_nodModel.global_transform = Transform3D(Basis(Vector3.UP, fltHeading), vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y))
	var vc3Went: Vector3 = vc3To - vc3From
	var fltFlat: float = Vector2(vc3Went.x, vc3Went.z).length()
	var fltSpeed: float = fltFlat / FLT_EVERY
	_nodModel.pose({
		"lean": lerpf(_note(intNote, 4), _note(intNote + 1, 4), fltPart), "slope": atan2(vc3Went.y, fltFlat) if fltFlat > 0.5 else 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "steer": 0.0,
		"tuck": smoothstep(0.35, 0.75, fltSpeed / nodBike.fltTopSpeed), "speed": fltSpeed, "air": false, "standing": false,
	}, get_process_delta_time())
	# Fainter close to the camera, so it never hides the road.
	var camNow: Camera3D = get_viewport().get_camera_3d()
	var fltFaint: float = 0.55
	if camNow != null:
		fltFaint = lerpf(0.95, 0.55, smoothstep(2.0, 9.0, camNow.global_position.distance_to(_nodModel.global_position)))
	if absf(fltFaint - _fltFaint) > 0.01:
		_fltFaint = fltFaint
		for nodMesh: MeshInstance3D in _arrMeshes:
			nodMesh.transparency = fltFaint


## Seconds the player is behind the ghost (less than 0: in front), or INF when that can't be said.
func gap() -> float:
	if _moment() < 0.0:
		return INF
	var fltAlong: float = nodBike.fltAlong
	if nodBike.fltRound < 0.0: # Rolled back over the line.
		return INF
	var intLow: int = 0
	var intHigh: int = floori(float(_fltNotes.size()) / INT_EACH) - 1
	if fltAlong > _note(intHigh, 5):
		return INF
	while intHigh - intLow > 1:
		var intMiddle: int = floori(float(intLow + intHigh) * 0.5)
		if _note(intMiddle, 5) <= fltAlong:
			intLow = intMiddle
		else:
			intHigh = intMiddle
	var fltWent: float = _note(intHigh, 5) - _note(intLow, 5)
	var fltThen: float = (float(intLow) + clampf((fltAlong - _note(intLow, 5)) / maxf(fltWent, 0.001), 0.0, 1.0)) * FLT_EVERY
	return _moment() - fltThen


func _note(intNote: int, intWhat: int) -> float:
	return _fltNotes[intNote * INT_EACH + intWhat]


func _place(intNote: int) -> Vector3:
	return Vector3(_note(intNote, 0), _note(intNote, 1), _note(intNote, 2))


func _make_model() -> void:
	_nodModel = MotorbikeModel.new()
	_nodModel.name = "Model"
	_nodModel.colBike = COL_GHOST
	_nodModel.colStripe = Color.WHITE
	_nodModel.colSuit = COL_GHOST.darkened(0.25)
	_nodModel.colHelmet = Color.WHITE
	add_child(_nodModel)
	for nodPart: Node in _nodModel.find_children("*", "MeshInstance3D", true, false):
		var nodMesh: MeshInstance3D = nodPart as MeshInstance3D
		nodMesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrMeshes.append(nodMesh)


# ---------------------------------------------------------------- recording

## A new lap, from the line or (then it is not kept) from somewhere along the route.
func _begin(bolFromLine: bool, bolStanding: bool) -> void:
	_fltNew = PackedFloat32Array()
	_bolGood = bolFromLine and nodBike.objRoute != null and nodBike.objRoute == objRoute
	_bolEasy = false
	_bolStanding = bolStanding
	_fltRidden = 0.0
	_fltFurthest = 0.0
	_fltWasAlong = nodBike.fltAlong
	_fltWasClock = 0.0
	_fltWas = _now()
	_fltNew.append_array(_fltWas)


## The bike as it is now, as a note.
func _now() -> PackedFloat32Array:
	var vc3At: Vector3 = nodTerrain.to_world(nodBike.global_position)
	return PackedFloat32Array([vc3At.x, vc3At.y, vc3At.z, nodBike.fltHeading, nodBike.fltShownLean, _fltFurthest])


func _on_moved() -> void:
	if not _bolGood:
		return
	if nodBike.is_auto():
		_bolGood = false
		return
	_bolEasy = _bolEasy or nodBike.is_helped()
	_ride_to(nodBike.fltAlong, nodBike.fltClock)


## Notes every FLT_EVERY seconds between the last step and this one.
func _ride_to(fltAlong: float, fltClock: float) -> void:
	var fltWent: float = wrapf(fltAlong - _fltWasAlong, -objRoute.length() * 0.5, objRoute.length() * 0.5)
	_fltWasAlong = fltAlong
	_fltRidden += fltWent
	_fltFurthest = maxf(_fltFurthest, _fltRidden)
	if absf(fltWent) > FLT_JUMPED:
		_bolGood = false
		return
	var fltNow: PackedFloat32Array = _now()
	var intNotes: int = floori(float(_fltNew.size()) / INT_EACH)
	while float(intNotes) * FLT_EVERY <= fltClock:
		var fltPart: float = clampf((float(intNotes) * FLT_EVERY - _fltWasClock) / maxf(fltClock - _fltWasClock, 0.0001), 0.0, 1.0)
		for intWhat: int in INT_EACH:
			_fltNew.append(lerp_angle(_fltWas[intWhat], fltNow[intWhat], fltPart) if intWhat == 3 else lerpf(_fltWas[intWhat], fltNow[intWhat], fltPart))
		intNotes += 1
	_fltWas = fltNow
	_fltWasClock = fltClock


## Over the line. Better than the last best? Then it is the one to race from the next lap on.
func _on_lapped(fltSeconds: float) -> void:
	if _bolGood:
		_ride_to(0.0, fltSeconds)
	if _bolGood and _fltRidden > objRoute.length() - FLT_SHORT:
		_fltNew.append_array(_fltWas) # One more, so that the ghost gets to the line.
		var strName: String = _name_for(nodBike.bolWetLap, _bolEasy, "standing" if _bolStanding else "flying")
		if not dicBest.has(strName) or fltSeconds < float((dicBest[strName] as Dictionary).time):
			dicBest[strName] = {"time": fltSeconds, "notes": _fltNew}
			_save()
	_begin(true, false)


# ---------------------------------------------------------------- the file

func _path() -> String:
	return STR_FOLDER.path_join("best_%s_%s.dat" % [(nodTerrain.settings as IslandSettings).file_key(), objRoute.strName.to_snake_case().validate_filename()])


## The same lap on another road is no use.
func _key() -> int:
	return hash([INT_VERSION, hash(objRoute.vc3Points)])


## Removes the recordings that earlier versions made of the automatic rider.
static func _tidy() -> void:
	if not DirAccess.dir_exists_absolute(STR_FOLDER):
		return
	for strFile: String in DirAccess.get_files_at(STR_FOLDER):
		if strFile.begins_with("ghost_") and strFile.ends_with(".dat"):
			DirAccess.remove_absolute(STR_FOLDER.path_join(strFile))


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var objFile: FileAccess = FileAccess.open(_path(), FileAccess.WRITE)
	if objFile == null:
		push_warning("GhostRider: could not save %s" % _path())
		return
	objFile.store_var({"key": _key(), "best": dicBest})
	objFile.close()


func _load() -> void:
	if not FileAccess.file_exists(_path()):
		return
	var objFile: FileAccess = FileAccess.open(_path(), FileAccess.READ)
	var varAll: Variant = objFile.get_var() if objFile != null else null
	if not varAll is Dictionary or (varAll as Dictionary).get("key") != _key() or not (varAll as Dictionary).get("best") is Dictionary:
		return
	var dicAll: Dictionary = (varAll as Dictionary).best
	for strName: String in ["own_standing", "own_flying", "easy_standing", "easy_flying", "wet_own_standing", "wet_own_flying", "wet_easy_standing", "wet_easy_flying"]:
		var varLap: Variant = dicAll.get(strName)
		if varLap is Dictionary and (varLap as Dictionary).get("notes") is PackedFloat32Array and (varLap as Dictionary).get("time") is float:
			dicBest[strName] = varLap
