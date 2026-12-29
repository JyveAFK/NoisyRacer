class_name RaceRecords
extends RefCounted
## What the player has done in events on this island (seed) or in this real place: the best time trials, with when each
## part of the route was reached so that the next one can be compared on the way, and how the races ended. Apart for each
## route, class of bike, number of laps, a dry or a wet road, and with or without stops.
##
## Drop it in: RaceEvent has one. prepare() once the land is known; then trial() and races() read, add_trial() and add_race()
## write. Laps are RideStats' business.

## Raise it when what is in the file changes so much that old files are no use.
const INT_VERSION: int = 1

## The checks use another folder, to leave the player's own alone.
static var strFolder: String = "user://events"

## Route name -> {"key": which road it is, "trials": {name_for(): Trial as a dictionary}, "races": {name_for(): the same for races}}.
var _dicRoutes: Dictionary = {}
var _strPath: String = ""


## The best time trial of one kind.
class Trial:
	## The quickest (s), and the most help used in it. INF: none yet.
	var fltTotal: float = INF
	var fltHelp: float = 0.0
	## The best score, which can be another one's.
	var intScore: int = 0
	var intFinished: int = 0
	## Of the quickest: seconds from the start to every RaceEvent.FLT_NOTE metres.
	var fltPassed: PackedFloat32Array = PackedFloat32Array()


## How races of one kind ended.
class Races:
	## How often first, second and so on.
	var intPlaces: PackedInt32Array = PackedInt32Array()
	var intLeft: int = 0
	var intScore: int = 0

	func finished() -> int:
		var intSum: int = 0
		for intOne: int in intPlaces:
			intSum += intOne
		return intSum

	func wins() -> int:
		return intPlaces[0] if not intPlaces.is_empty() else 0

	## 1 is first; 0 for none yet.
	func best() -> int:
		for intPlace: int in intPlaces.size():
			if intPlaces[intPlace] > 0:
				return intPlace + 1
		return 0


## What an event is filed under. With stops it is a race of its own.
static func name_for(enmClass: MotorbikeController.Class, bolWet: bool, intLaps: int, bolStops: bool = false) -> String:
	return "%s%s_%d%s" % [RoadBike.ARR_FILED[enmClass], "wet" if bolWet else "dry", intLaps, "_stops" if bolStops else ""]


## What was saved for this land, from before. Times on a road that has changed since are no use.
func prepare(objNet: RoadNet, strLand: String) -> void:
	_strPath = strFolder.path_join("events_%s.dat" % strLand)
	var dicOld: Dictionary = {}
	if FileAccess.file_exists(_strPath):
		var objFile: FileAccess = FileAccess.open(_strPath, FileAccess.READ)
		var varAll: Variant = objFile.get_var() if objFile != null else null
		if varAll is Dictionary and is_same((varAll as Dictionary).get("version"), INT_VERSION) and (varAll as Dictionary).get("routes") is Dictionary:
			dicOld = (varAll as Dictionary).routes
	_dicRoutes.clear()
	for objRoute: RoadRoute in objNet.every_route():
		var intKey: int = hash(objRoute.vc3Points)
		var varRoute: Variant = dicOld.get(objRoute.strName)
		var dicRoute: Dictionary = varRoute if varRoute is Dictionary else {}
		_dicRoutes[objRoute.strName] = {
			"key": intKey,
			"trials": dicRoute.get("trials") if is_same(dicRoute.get("key"), intKey) and dicRoute.get("trials") is Dictionary else {},
			"races": dicRoute.get("races") if dicRoute.get("races") is Dictionary else {},
		}


func trial(strRoute: String, strKind: String) -> Trial:
	var objOut: Trial = Trial.new()
	var dicSaved: Dictionary = _saved(strRoute, "trials", strKind)
	if dicSaved.get("total") is float and float(dicSaved.total) > 0.0 and dicSaved.get("passed") is PackedFloat32Array:
		objOut.fltTotal = dicSaved.total
		objOut.fltPassed = dicSaved.passed
		objOut.fltHelp = clampf(_number(dicSaved, "help"), 0.0, 1.0)
	objOut.intScore = roundi(_number(dicSaved, "score"))
	objOut.intFinished = roundi(_number(dicSaved, "finished"))
	return objOut


func races(strRoute: String, strKind: String) -> Races:
	var objOut: Races = Races.new()
	var dicSaved: Dictionary = _saved(strRoute, "races", strKind)
	if dicSaved.get("places") is PackedInt32Array:
		objOut.intPlaces = dicSaved.places
	objOut.intLeft = roundi(_number(dicSaved, "left"))
	objOut.intScore = roundi(_number(dicSaved, "score"))
	return objOut


## A time trial ridden to the end.
func add_trial(strRoute: String, strKind: String, fltTotal: float, fltHelp: float, intScore: int, fltPassed: PackedFloat32Array) -> void:
	if not _dicRoutes.has(strRoute):
		return
	var objWas: Trial = trial(strRoute, strKind)
	if fltTotal < objWas.fltTotal:
		objWas.fltTotal = fltTotal
		objWas.fltHelp = fltHelp
		objWas.fltPassed = fltPassed
	_dicRoutes[strRoute]["trials"][strKind] = {"total": objWas.fltTotal, "help": objWas.fltHelp, "passed": objWas.fltPassed,
			"score": maxi(objWas.intScore, intScore), "finished": objWas.intFinished + 1}
	_save()


## A race that ended in this place (1 is first), or with 0 was left before the end.
func add_race(strRoute: String, strKind: String, intPlace: int, intScore: int = 0) -> void:
	if not _dicRoutes.has(strRoute):
		return
	var objWas: Races = races(strRoute, strKind)
	if intPlace > 0:
		if objWas.intPlaces.size() < intPlace:
			objWas.intPlaces.resize(intPlace)
		objWas.intPlaces[intPlace - 1] += 1
	_dicRoutes[strRoute]["races"][strKind] = {"places": objWas.intPlaces, "left": objWas.intLeft + (1 if intPlace == 0 else 0), "score": maxi(objWas.intScore, intScore)}
	_save()


func _saved(strRoute: String, strWhat: String, strKind: String) -> Dictionary:
	if not _dicRoutes.has(strRoute):
		return {}
	var varKind: Variant = (_dicRoutes[strRoute][strWhat] as Dictionary).get(strKind)
	return varKind if varKind is Dictionary else {}


## Never trusts what comes from a file.
static func _number(dicFrom: Dictionary, strName: String) -> float:
	var varValue: Variant = dicFrom.get(strName)
	return maxf(float(varValue), 0.0) if (varValue is float or varValue is int) and is_finite(float(varValue)) else 0.0


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(strFolder)
	var objFile: FileAccess = FileAccess.open(_strPath, FileAccess.WRITE)
	if objFile == null:
		push_warning("RaceRecords: could not save %s" % _strPath)
		return
	objFile.store_var({"version": INT_VERSION, "routes": _dicRoutes})
	objFile.close()
