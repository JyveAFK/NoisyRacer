class_name GhostRider
extends Node3D
## The ghost to race against: a see-through bike that rides the route as it was recorded. The first
## ghost is the automatic rider (RoadRider). It is recorded by riding the route out of sight, a little
## in every frame, which takes under a minute, and kept in user://ghosts. It can be raced meanwhile:
## the recording is always far ahead.
##
## Drop it in: a Node3D with nodTerrain and nodBike set. Call prepare() with the route, and set bolOn.
##
## A recording is a standing lap and then a flying one, so later laps have a fair ghost too.

const STR_FOLDER: String = "user://ghosts"
## Raise it when the automatic rider or the way a bike rides changes, so old recordings are not used.
const INT_VERSION: int = 1
## A place is noted this often (s): x, y, z, heading, lean and the distance ridden so far.
const FLT_EVERY: float = 0.1
const INT_EACH: int = 6
const FLT_STEP: float = 1.0 / 60.0
const INT_STEPS: int = 6                        # of FLT_STEP in FLT_EVERY
## Recording may take this much of a frame (millionths of a second).
const INT_BUDGET: int = 1500
const COL_GHOST: Color = Color(0.62, 0.86, 1.0)

@export var nodTerrain: NoiseTerrain
## The player's bike: the ghost keeps to its clock, and the rider being recorded has one just like it.
@export var nodBike: RoadBike
@export var bolOn: bool = false

var objRoute: RoadRoute = null
var fltNotes: PackedFloat32Array = PackedFloat32Array()
## When the first lap ends (s), or INF before that is known.
var fltLapAt: float = INF
var bolDone: bool = false

var _nodModel: MotorbikeModel = null
var _arrMeshes: Array[MeshInstance3D] = []
var _nodRider: RoadBike = null
var _intStep: int = 0
var _fltPace: float = RoadRider.FLT_PACE
var _fltFaint: float = -1.0
var _bolCrashed: bool = false


## The ghost for this route: the one kept from before, or a new one.
func prepare(objFor: RoadRoute) -> void:
	if objRoute == objFor:
		return
	objRoute = objFor
	_fltPace = RoadRider.FLT_PACE
	_stop_recording()
	_clear()
	_load()


func is_recording() -> bool:
	return _nodRider != null


func _process(_fltDelta: float) -> void:
	if bolOn and objRoute != null and not bolDone:
		_record(INT_BUDGET)
	_show()


# ---------------------------------------------------------------- racing it

## The moment in the recording that the player's clock stands at, or -1 when there is no lap to compare.
func _moment() -> float:
	if not bolOn or nodBike.objRoute == null or nodBike.objRoute != objRoute or nodBike.intLap < 1 or nodBike.intHelp == RoadBike.Help.AUTO:
		return -1.0
	if nodBike.intLap == 1:
		return nodBike.fltClock
	return fltLapAt + nodBike.fltClock if is_finite(fltLapAt) else -1.0


func _show() -> void:
	var fltAt: float = _moment() / FLT_EVERY
	var intNote: int = floori(fltAt)
	if fltAt < 0.0 or (intNote + 2) * INT_EACH > fltNotes.size():
		visible = false
		return
	if _nodModel == null:
		_make_model()
	visible = true
	var fltPart: float = fltAt - float(intNote)
	var vc3From: Vector3 = _place(intNote)
	var vc3To: Vector3 = _place(intNote + 1)
	var vc3At: Vector3 = vc3From.cubic_interpolate(vc3To, _place(maxi(intNote - 1, 0)), _place(mini(intNote + 2, floori(float(fltNotes.size()) / INT_EACH) - 1)), fltPart)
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
	if _moment() < 0.0 or fltNotes.is_empty():
		return INF
	var fltRidden: float = nodBike.fltAlong
	if nodBike.fltClock < 10.0 and fltRidden > objRoute.length() * 0.5: # Not over the line yet.
		return INF
	if nodBike.intLap > 1:
		fltRidden += objRoute.length()
	var intLow: int = 0
	var intHigh: int = floori(float(fltNotes.size()) / INT_EACH) - 1
	if fltRidden > _note(intHigh, 5):
		return INF
	while intHigh - intLow > 1:
		var intMiddle: int = floori(float(intLow + intHigh) * 0.5)
		if _note(intMiddle, 5) <= fltRidden:
			intLow = intMiddle
		else:
			intHigh = intMiddle
	var fltWent: float = _note(intHigh, 5) - _note(intLow, 5)
	var fltThen: float = (float(intLow) + clampf((fltRidden - _note(intLow, 5)) / maxf(fltWent, 0.001), 0.0, 1.0)) * FLT_EVERY
	return _moment() - fltThen


func _note(intNote: int, intWhat: int) -> float:
	return fltNotes[intNote * INT_EACH + intWhat]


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

func _clear() -> void:
	fltNotes = PackedFloat32Array()
	fltLapAt = INF
	bolDone = false
	_intStep = 0


func _stop_recording() -> void:
	if _nodRider != null:
		_nodRider.queue_free()
		_nodRider = null


## Rides on for up to this long (millionths of a second).
func _record(intBudget: int) -> void:
	var intStart: int = Time.get_ticks_usec()
	if _nodRider == null:
		_start_rider()
	while Time.get_ticks_usec() - intStart < intBudget:
		if _intStep % INT_STEPS == 0:
			_nodRider._pose(0.0) # Works out the lean that shows.
			var vc3At: Vector3 = nodTerrain.to_world(_nodRider.global_position)
			var fltRidden: float = _nodRider.fltAlong + objRoute.length() * float(_nodRider.intLap - 1)
			if fltRidden > objRoute.length() * 0.5 and _intStep < 600: # Just behind the line at the start.
				fltRidden = 0.0
			fltNotes.append_array([vc3At.x, vc3At.y, vc3At.z, _nodRider.fltHeading, _nodRider.fltShownLean, fltRidden])
		RoadRider.ride(_nodRider, objRoute, _fltPace)
		_nodRider._read_controls(FLT_STEP)
		_nodRider.step(FLT_STEP)
		_intStep += 1
		if _bolCrashed and _fltPace > 0.65: # Not on this island: again, a little slower.
			_fltPace -= 0.06
			_stop_recording()
			_clear()
			return
		if _nodRider.intLap == 2 and not is_finite(fltLapAt):
			fltLapAt = float(_intStep) * FLT_STEP
		if _nodRider.intLap > 2:
			bolDone = true
			_stop_recording()
			_save()
			return
		if float(_intStep) * FLT_STEP > objRoute.fltLapTime * 5.0: # Stuck somewhere: what there is will do.
			bolDone = true
			_stop_recording()
			push_warning("GhostRider: the automatic rider did not get round %s" % objRoute.strName)
			return


func _start_rider() -> void:
	_nodRider = RoadBike.new()
	_nodRider.name = "Recording"
	_nodRider.nodTerrain = nodTerrain
	_nodRider.bolPlayerControlled = false
	_nodRider.bolUseOverride = true
	for strName: String in _tuning():
		_nodRider.set(strName, nodBike.get(strName))
	add_child(_nodRider)
	_bolCrashed = false
	_nodRider.crashed.connect(func(_strWhy: String) -> void: _bolCrashed = true)
	_nodRider.start(objRoute)
	_nodRider.visible = false
	_nodRider.set_process(false)
	_nodRider.set_process_unhandled_input(false)


## The names of the settings that decide how a bike rides.
func _tuning() -> PackedStringArray:
	var strNames: PackedStringArray = PackedStringArray()
	for dicOne: Dictionary in nodBike.get_property_list():
		var strName: String = str(dicOne.name)
		if int(dicOne.type) == TYPE_FLOAT and (int(dicOne.usage) & PROPERTY_USAGE_EDITOR) != 0 and strName.begins_with("flt") \
				and not strName.begins_with("fltChase") and not strName.begins_with("fltRider") and not strName.ends_with("Fov"):
			strNames.append(strName)
	return strNames


# ---------------------------------------------------------------- the file

func _path() -> String:
	return STR_FOLDER.path_join("ghost_%d_%s.dat" % [nodTerrain.settings.seed, objRoute.strName.to_snake_case().validate_filename()])


## Another road, another bike or another version of this script needs another recording.
func _key() -> int:
	var arrTuning: Array = []
	for strName: String in _tuning():
		arrTuning.append(snappedf(float(nodBike.get(strName)), 0.0001))
	return hash([INT_VERSION, hash(objRoute.vc3Points), arrTuning])


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var objFile: FileAccess = FileAccess.open(_path(), FileAccess.WRITE)
	if objFile == null:
		push_warning("GhostRider: could not save %s" % _path())
		return
	objFile.store_var({"key": _key(), "lap_at": fltLapAt, "notes": fltNotes})
	objFile.close()


func _load() -> void:
	if not FileAccess.file_exists(_path()):
		return
	var objFile: FileAccess = FileAccess.open(_path(), FileAccess.READ)
	var varAll: Variant = objFile.get_var() if objFile != null else null
	if not varAll is Dictionary:
		return
	var dicAll: Dictionary = varAll
	if dicAll.get("key") != _key() or not dicAll.get("notes") is PackedFloat32Array or not dicAll.get("lap_at") is float:
		return
	fltNotes = dicAll.notes
	fltLapAt = dicAll.lap_at
	bolDone = true
