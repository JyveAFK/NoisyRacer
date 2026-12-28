class_name RideStats
extends Node
## What the player has done on this island (seed): laps, the quickest and the last few lap times of each
## route, the distance ridden and the crashes. Laps in each class of bike, those ridden with any help, and those on a wet
## road, are kept apart from the rest. What the bike rides by itself (auto) counts for nothing here. A lap with a crash counts, one that
## cut out part of the route does not (RoadBike.intLap is then 0).
##
## Drop it in: a Node with nodTerrain and nodBike set. Call prepare() once the island is known. Another
## number for the island: a var here, a line in save() and prepare(), and one in StatsPanel.totals().

## Raise it when what is in the file changes so much that old files are no use.
const INT_VERSION: int = 1
## The average is of this many laps, the latest ones.
const INT_LAST: int = 5
## Further than this in one step is being put somewhere else, not riding (m).
const FLT_JUMPED: float = 40.0
## The kinds of lap in each class (kinds()): ridden alone or with help, on a dry road or (some of it) on a wet one.
const STR_ALONE: String = "alone"
const STR_HELPED: String = "helped"
const STR_WET: String = "wet_"
const ARR_KINDS: Array[String] = [STR_ALONE, STR_HELPED, STR_WET + STR_ALONE, STR_WET + STR_HELPED]

## The checks use another folder, to leave the player's own alone.
static var strFolder: String = "user://stats"

@export var nodTerrain: NoiseTerrain
@export var nodBike: RoadBike

var fltMetres: float = 0.0
var intCrashes: int = 0
## Route name -> {"key": which road the times are for, and Laps for each of kinds()}.
var dicRoutes: Dictionary = {}

var _bolReady: bool = false
var _bolChanged: bool = false
## The lap being ridden: whether any of it had help, or was ridden by itself.
var _bolHelped: bool = false
var _bolAuto: bool = false
var _vc3Was: Vector3 = Vector3.ZERO


## The laps of one kind on one route.
class Laps:
	var intCount: int = 0
	var fltBest: float = INF
	var fltLast: PackedFloat64Array = PackedFloat64Array()

	func add(fltSeconds: float) -> void:
		intCount += 1
		fltBest = minf(fltBest, fltSeconds)
		fltLast.append(fltSeconds)
		if fltLast.size() > INT_LAST:
			fltLast.remove_at(0)

	## Of the last few laps, or INF before the first.
	func average() -> float:
		var fltSum: float = 0.0
		for fltOne: float in fltLast:
			fltSum += fltOne
		return fltSum / float(fltLast.size()) if not fltLast.is_empty() else INF


func _ready() -> void:
	nodBike.got_on.connect(func(_fltFrom: float) -> void: _begin())
	nodBike.moved.connect(_on_moved)
	nodBike.lapped.connect(_on_lapped)
	nodBike.crashed.connect(_on_crashed)


func _exit_tree() -> void:
	save()


func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_WM_CLOSE_REQUEST or intWhat == NOTIFICATION_APPLICATION_PAUSED:
		save() # (Android may end the game any time after that.)


static func path(strLand: String) -> String:
	return strFolder.path_join("island_%s.cfg" % strLand)


## Minutes, seconds and tenths, or a dash for none (INF).
static func time_text(fltSeconds: float) -> String:
	if not is_finite(fltSeconds):
		return "–"
	var intTenths: int = floori(fltSeconds * 10.0 + 0.0001)
	return "%d:%04.1f" % [floori(float(intTenths) / 600.0), float(intTenths % 600) / 10.0]


## Every kind of lap: those of each class have RoadBike.ARR_FILED in front.
static func kinds() -> Array[String]:
	var arrAll: Array[String] = []
	for strClass: String in RoadBike.ARR_FILED:
		for strKind: String in ARR_KINDS:
			arrAll.append(strClass + strKind)
	return arrAll


## The laps of this kind on this route; none yet gives an empty one.
func laps(strRoute: String, strKind: String) -> Laps:
	return (dicRoutes[strRoute] as Dictionary)[strKind] if dicRoutes.has(strRoute) else Laps.new()


# ---------------------------------------------------------------- counting

func _begin() -> void:
	_bolHelped = false
	_bolAuto = false
	_vc3Was = nodTerrain.to_world(nodBike.global_position)


func _on_moved() -> void:
	var vc3Now: Vector3 = nodTerrain.to_world(nodBike.global_position)
	var fltWent: float = Vector2(vc3Now.x - _vc3Was.x, vc3Now.z - _vc3Was.z).length()
	_vc3Was = vc3Now
	if nodBike.is_auto():
		_bolAuto = true
		return
	_bolHelped = _bolHelped or nodBike.is_helped()
	if fltWent > 0.0 and fltWent < FLT_JUMPED and not nodBike.bolCrashed:
		fltMetres += fltWent
		_bolChanged = true


func _on_lapped(fltSeconds: float) -> void:
	if nodBike.intLap > 0 and not _bolAuto and dicRoutes.has(nodBike.objRoute.strName):
		laps(nodBike.objRoute.strName, RoadBike.ARR_FILED[nodBike.enmClass] + (STR_WET if nodBike.bolWetLap else "") + (STR_HELPED if _bolHelped else STR_ALONE)).add(fltSeconds)
		_bolChanged = true
		save()
	_bolHelped = false
	_bolAuto = false


func _on_crashed(_strWhy: String) -> void:
	if nodBike.is_auto():
		return
	intCrashes += 1
	_bolChanged = true
	save()


# ---------------------------------------------------------------- the file

## What was saved for this island, from before. Main calls it once the roads are known.
func prepare(objNet: RoadNet) -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	var strPath: String = path((nodTerrain.settings as IslandSettings).file_key())
	if FileAccess.file_exists(strPath):
		var intError: Error = cfgFile.load(strPath)
		if intError != OK:
			push_warning("RideStats: could not read %s (%s)" % [strPath, error_string(intError)])
		elif not is_same(cfgFile.get_value("island", "version", 0), INT_VERSION):
			cfgFile.clear()
	fltMetres = _number(cfgFile, "island", "metres")
	intCrashes = floori(_number(cfgFile, "island", "crashes"))
	dicRoutes.clear()
	for objRoute: RoadRoute in objNet.arrRoutes:
		var intKey: int = hash(objRoute.vc3Points)
		# Times on another road are no use. The laps were still ridden.
		var bolSame: bool = is_same(cfgFile.get_value(objRoute.strName, "key", 0), intKey)
		var dicRoute: Dictionary = {"key": intKey}
		for strKind: String in kinds():
			var objLaps: Laps = Laps.new()
			objLaps.intCount = floori(_number(cfgFile, objRoute.strName, strKind + "_laps"))
			var varLast: Variant = cfgFile.get_value(objRoute.strName, strKind + "_last", PackedFloat64Array())
			var fltBest: float = _number(cfgFile, objRoute.strName, strKind + "_best")
			if bolSame and fltBest > 0.0 and varLast is PackedFloat64Array:
				objLaps.fltBest = fltBest
				objLaps.fltLast = (varLast as PackedFloat64Array).slice(-INT_LAST)
			dicRoute[strKind] = objLaps
		dicRoutes[objRoute.strName] = dicRoute
	_bolReady = true
	_bolChanged = false


## Anything missing, or that is no number of 0 or more, is 0.
static func _number(cfgFile: ConfigFile, strPart: String, strName: String) -> float:
	var varValue: Variant = cfgFile.get_value(strPart, strName, 0.0)
	if not (varValue is float or varValue is int):
		return 0.0
	return float(varValue) if is_finite(float(varValue)) and float(varValue) > 0.0 else 0.0


## Does nothing when nothing has changed.
func save() -> void:
	if not _bolReady or not _bolChanged:
		return
	var cfgFile: ConfigFile = ConfigFile.new()
	if dicRoutes.is_empty() and cfgFile.load(path((nodTerrain.settings as IslandSettings).file_key())) == OK \
			and not is_same(cfgFile.get_value("island", "version", 0), INT_VERSION): # (Free ride in a real place knows no routes; their laps stay.)
		cfgFile.clear()
	cfgFile.set_value("island", "version", INT_VERSION)
	cfgFile.set_value("island", "metres", fltMetres)
	cfgFile.set_value("island", "crashes", intCrashes)
	for strRoute: String in dicRoutes:
		cfgFile.set_value(strRoute, "key", dicRoutes[strRoute]["key"])
		for strKind: String in kinds():
			var objLaps: Laps = laps(strRoute, strKind)
			if objLaps.intCount == 0:
				continue
			cfgFile.set_value(strRoute, strKind + "_laps", objLaps.intCount)
			if not objLaps.fltLast.is_empty():
				cfgFile.set_value(strRoute, strKind + "_best", objLaps.fltBest)
				cfgFile.set_value(strRoute, strKind + "_last", objLaps.fltLast)
	DirAccess.make_dir_recursive_absolute(strFolder)
	var intError: Error = cfgFile.save(path((nodTerrain.settings as IslandSettings).file_key()))
	if intError != OK:
		push_warning("RideStats: could not save %s (%s)" % [path((nodTerrain.settings as IslandSettings).file_key()), error_string(intError)])
		return
	_bolChanged = false
