class_name GhostRider
extends GhostBike
## The ghost to race against: a see-through bike that rides the player's own best lap of the route again.
## Every lap ridden is recorded, whether the ghost is on or off. The ones with the best score (RideStats.score()) from a
## standing start and from a flying one are kept, with each class of bike, laps ridden with any help, and those on a wet
## road, apart from the rest. The one raced is the better of those with and without help, at a pace that evens out the
## help (GhostBike.pace()). A lap with a crash is not kept, nor one that missed out part of the route, or that the
## bike rode by itself.
##
## Drop it in: a Node3D with nodTerrain and nodBike set. Call prepare() with the route, and set bolOn.

const STR_FOLDER: String = "user://ghosts"
## Raise it when what is in the file changes. Old files are then not used.
const INT_VERSION: int = 2
## Going further than this in one step is being put back on the road somewhere else (m).
const FLT_JUMPED: float = 40.0
## A lap may be this much shorter than the route, from riding on the inside (m).
const FLT_SHORT: float = 40.0
const COL_GHOST: Color = Color(0.62, 0.86, 1.0)
## The laps kept of a route, by name, in each class: with RoadBike.ARR_FILED in front (lap_names()).
const ARR_LAPS: Array[String] = ["own_standing", "own_flying", "easy_standing", "easy_flying", "wet_own_standing", "wet_own_flying", "wet_easy_standing", "wet_easy_flying"]

## A lap was better than the one kept until now, and has taken its place.
signal best_kept

## The laps kept for this route: "own_standing", "own_flying", "easy_standing" and "easy_flying" (easy
## for any help short of auto), the same after "wet_" for a wet road, and all of those after the name of a class, each with
## {"time": seconds, "help": the most used in it (none noted in laps from before there were scores), "notes": PackedFloat32Array}, or not there yet.
var dicBest: Dictionary = {}

## The lap being ridden now: its notes, whether it can be kept, and how it was ridden.
var _fltNew: PackedFloat32Array = PackedFloat32Array()
var _bolGood: bool = false
var _bolStanding: bool = false
var _fltRidden: float = 0.0
var _fltFurthest: float = 0.0
var _fltWasAlong: float = 0.0
## The bike at the last step, as a note, and what the lap's clock said.
var _fltWas: PackedFloat32Array = PackedFloat32Array()
var _fltWasClock: float = 0.0


func _ready() -> void:
	colGhost = COL_GHOST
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


# ---------------------------------------------------------------- racing it

func _to_race() -> PackedFloat32Array:
	return _lap_raced().get("notes", PackedFloat32Array())


func _help_raced() -> float:
	return known_help("", _lap_raced().get("help"))


## The help that a lap of this name had, if this is what was noted of it. Never trusts what comes from a file or the server.
static func known_help(strName: String, varHelp: Variant) -> float:
	if strName.contains("own_"):
		return 0.0
	return float(varHelp) if varHelp is float and float(varHelp) >= 0.0 and float(varHelp) < RoadBike.FLT_AUTO else RideStats.FLT_UNKNOWN


func _scored(dicLap: Dictionary) -> RideStats.Lap:
	return RideStats.Lap.new(float(dicLap.time), known_help("", dicLap.get("help")), objRoute.length())


## The lap to race now, from dicBest: one like this lap if there is one, or else the other kind. With or without help,
## whichever has the better score. Empty for none.
func _lap_raced() -> Dictionary:
	if nodBike.is_auto():
		return {}
	var arrKinds: Array[String] = ["standing", "flying"]
	if nodBike.intLap > 1:
		arrKinds.reverse()
	for strKind: String in arrKinds:
		var dicOwn: Dictionary = dicBest.get(_name_for(nodBike.enmClass, nodBike.bolWetLap, false, strKind), {})
		var dicHelped: Dictionary = dicBest.get(_name_for(nodBike.enmClass, nodBike.bolWetLap, true, strKind), {})
		if dicOwn.is_empty() and dicHelped.is_empty():
			continue
		if dicOwn.is_empty() or (not dicHelped.is_empty() and _scored(dicHelped).is_better(_scored(dicOwn))):
			return dicHelped
		return dicOwn
	return {}


static func _name_for(enmClass: MotorbikeController.Class, bolWet: bool, bolEasy: bool, strKind: String) -> String:
	return RoadBike.ARR_FILED[enmClass] + ("wet_" if bolWet else "") + ("easy_" if bolEasy else "own_") + strKind


## Every name a lap can have.
static func lap_names() -> Array[String]:
	var arrNames: Array[String] = []
	for strClass: String in RoadBike.ARR_FILED:
		for strLap: String in ARR_LAPS:
			arrNames.append(strClass + strLap)
	return arrNames


## How a lap of this name was ridden, in words.
static func about_lap(strName: String, fltHelp: float = RideStats.FLT_UNKNOWN) -> String:
	var strHelp: String = "with riding help" if fltHelp <= 0.0 else "riding help %.2f" % fltHelp
	return "%s, %s, %s road, %s" % [MotorbikeController.ARR_CLASS_NAMES[RoadBike.class_of(strName)], "standing start" if strName.ends_with("standing") else "flying start",
			"wet" if strName.contains("wet_") else "dry", strHelp if strName.contains("easy_") else "riding alone"]


# ---------------------------------------------------------------- recording

## A new lap, from the line or (then it is not kept) from somewhere along the route.
func _begin(bolFromLine: bool, bolStanding: bool) -> void:
	_fltNew = PackedFloat32Array()
	_bolGood = bolFromLine and nodBike.objRoute != null and nodBike.objRoute == objRoute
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
	return PackedFloat32Array([vc3At.x, vc3At.y, vc3At.z, nodBike.fltHeading, nodBike.model_lean(), _fltFurthest])


func _on_moved() -> void:
	if not _bolGood:
		return
	if nodBike.fltLapHelp > RoadBike.FLT_AUTO - 0.001:
		_bolGood = false
		return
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
		var strName: String = _name_for(nodBike.enmClass, nodBike.bolWetLap, nodBike.fltLapHelp > 0.001, "standing" if _bolStanding else "flying")
		var dicNew: Dictionary = {"time": fltSeconds, "help": nodBike.fltLapHelp, "notes": _fltNew}
		if not dicBest.has(strName) or _scored(dicNew).is_better(_scored(dicBest[strName])):
			dicBest[strName] = dicNew
			_save()
			best_kept.emit()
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
	for strName: String in lap_names():
		var varLap: Variant = dicAll.get(strName)
		if varLap is Dictionary and (varLap as Dictionary).get("notes") is PackedFloat32Array and (varLap as Dictionary).get("time") is float:
			(varLap as Dictionary)["help"] = known_help(strName, (varLap as Dictionary).get("help"))
			dicBest[strName] = varLap
