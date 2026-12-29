class_name RideStats
extends Node
## What the player has done on this island (seed): the laps of each route with their scores, the distance ridden
## and the crashes. A lap scores by its average speed, less the share of riding help used (score()), so laps with and
## without help are in one list. Those in each class of bike, and those on a wet road, are kept apart from the
## rest. What the bike rides by itself (auto) counts for nothing here. A lap with a crash counts, one that cut
## out part of the route does not (RoadBike.intLap is then 0).
##
## Drop it in: a Node with nodTerrain and nodBike set. Call prepare() once the island is known. Another
## number for the island: a var here, a line in save() and prepare(), and one in StatsPanel.totals().

## Raise it when what is in the file changes so much that old files are no use.
const INT_VERSION: int = 1
## The average is of this many laps, the latest ones.
const INT_LAST: int = 5
## And so many of the best are kept.
const INT_BEST: int = 5
## Points for each mph of a lap's average speed, without any help.
const FLT_POINTS: float = 10.0
## Lap.fltHelp of laps from before there were scores: ridden with help, but nobody noted how much.
const FLT_UNKNOWN: float = -1.0
## Further than this in one step is being put somewhere else, not riding (m).
const FLT_JUMPED: float = 40.0
## The kinds of lap in each class (kinds()): on a dry road or (some of it) on a wet one.
const STR_DRY: String = "dry"
const STR_WET: String = "wet"
const ARR_KINDS: Array[String] = [STR_DRY, STR_WET]
## What files from before there were scores have for each of those: ridden alone, and with any help.
const DIC_OLD: Dictionary[String, Array] = {STR_DRY: ["alone", "helped"], STR_WET: ["wet_alone", "wet_helped"]}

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
var _vc3Was: Vector3 = Vector3.ZERO


## One lap: its time, the most help used in it (0 to 1, or FLT_UNKNOWN), and its score, -1 if that can't be known.
class Lap:
	var fltSeconds: float = INF
	var fltHelp: float = 0.0
	var intScore: int = -1

	func _init(fltTime: float = INF, fltUsed: float = 0.0, fltMetresLong: float = 0.0) -> void:
		fltSeconds = fltTime
		fltHelp = fltUsed
		if is_finite(fltTime) and fltUsed >= 0.0:
			intScore = RideStats.score(fltMetresLong, fltTime, fltUsed)

	## Whether this one goes above another in the list: more points, or as many and quicker.
	func is_better(objThan: Lap) -> bool:
		return fltSeconds < objThan.fltSeconds if intScore == objThan.intScore else intScore > objThan.intScore


## The laps of one kind on one route.
class Laps:
	## The length of the route (m).
	var fltLong: float = 0.0
	var intCount: int = 0
	## The best scores, the best one first.
	var arrBest: Array[Lap] = []
	## The quickest, whatever help it had.
	var objQuickest: Lap = Lap.new()
	## The latest, in the order they were ridden.
	var arrLast: Array[Lap] = []

	func add(fltSeconds: float, fltHelp: float) -> void:
		intCount += 1
		keep(Lap.new(fltSeconds, fltHelp, fltLong))

	## Puts a lap where it belongs, without counting it.
	func keep(objLap: Lap) -> void:
		if objLap.fltSeconds < objQuickest.fltSeconds:
			objQuickest = objLap
		if objLap.intScore < 0:
			return
		rank(objLap)
		arrLast.append(objLap)
		if arrLast.size() > INT_LAST:
			arrLast.remove_at(0)

	## Only in the list of the best, if it is good enough.
	func rank(objLap: Lap) -> void:
		var intAt: int = 0
		while intAt < arrBest.size() and not objLap.is_better(arrBest[intAt]):
			intAt += 1
		arrBest.insert(intAt, objLap)
		if arrBest.size() > INT_BEST:
			arrBest.resize(INT_BEST)

	## The score of the last few laps, or -1 before the first.
	func average() -> int:
		var intSum: int = 0
		for objLap: Lap in arrLast:
			intSum += objLap.intScore
		return roundi(float(intSum) / float(arrLast.size())) if not arrLast.is_empty() else -1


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


## The points for a lap of this length in this time: 100 mph on average is 1000 without help, and the most help used in
## it (0 to 1) takes that share off.
static func score(fltMetresLong: float, fltSeconds: float, fltHelp: float) -> int:
	return roundi(fltMetresLong / fltSeconds * ViewHud.FLT_MPH * FLT_POINTS * clampf(1.0 - fltHelp, 0.0, 1.0)) if fltSeconds > 0.0 else 0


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
	_vc3Was = nodTerrain.to_world(nodBike.global_position)


func _on_moved() -> void:
	var vc3Now: Vector3 = nodTerrain.to_world(nodBike.global_position)
	var fltWent: float = Vector2(vc3Now.x - _vc3Was.x, vc3Now.z - _vc3Was.z).length()
	_vc3Was = vc3Now
	if fltWent > 0.0 and fltWent < FLT_JUMPED and not nodBike.bolCrashed and not nodBike.is_auto():
		fltMetres += fltWent
		_bolChanged = true


func _on_lapped(fltSeconds: float) -> void:
	if nodBike.intLap > 0 and nodBike.fltLapHelp < RoadBike.FLT_AUTO - 0.001 and dicRoutes.has(nodBike.objRoute.strName):
		laps(nodBike.objRoute.strName, RoadBike.ARR_FILED[nodBike.enmClass] + (STR_WET if nodBike.bolWetLap else STR_DRY)).add(fltSeconds, nodBike.fltLapHelp)
		_bolChanged = true
		save()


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
	for objRoute: RoadRoute in objNet.every_route():
		var intKey: int = hash(objRoute.vc3Points)
		# Times on another road are no use. The laps were still ridden.
		var bolSame: bool = is_same(cfgFile.get_value(objRoute.strName, "key", 0), intKey)
		var dicRoute: Dictionary = {"key": intKey}
		for strKind: String in kinds():
			var objLaps: Laps = Laps.new()
			objLaps.fltLong = objRoute.length()
			_load_old(cfgFile, objRoute.strName, strKind, bolSame, objLaps)
			objLaps.intCount += floori(_number(cfgFile, objRoute.strName, strKind + "_laps"))
			if bolSame:
				for objLap: Lap in _unpack(cfgFile.get_value(objRoute.strName, strKind + "_quickest", PackedFloat64Array()), objLaps.fltLong):
					objLaps.objQuickest = objLap
				for objLap: Lap in _unpack(cfgFile.get_value(objRoute.strName, strKind + "_best", PackedFloat64Array()), objLaps.fltLong):
					objLaps.rank(objLap)
				objLaps.arrLast.append_array(_unpack(cfgFile.get_value(objRoute.strName, strKind + "_last", PackedFloat64Array()), objLaps.fltLong).slice(-INT_LAST))
			dicRoute[strKind] = objLaps
		dicRoutes[objRoute.strName] = dicRoute
	_bolReady = true
	_bolChanged = false


## Laps from before there were scores. Those ridden alone get theirs now. Of those with help only the time is known,
## so they count, and can be the quickest, but have no score. (Saving writes them the new way.)
func _load_old(cfgFile: ConfigFile, strRoute: String, strKind: String, bolSame: bool, objInto: Laps) -> void:
	var strRoad: String = STR_WET if strKind.ends_with(STR_WET) else STR_DRY
	for intHelped: int in 2:
		var strOld: String = strKind.trim_suffix(strRoad) + str(DIC_OLD[strRoad][intHelped])
		objInto.intCount += floori(_number(cfgFile, strRoute, strOld + "_laps"))
		var fltBest: float = _number(cfgFile, strRoute, strOld + "_best")
		if not bolSame or fltBest <= 0.0:
			continue
		var varLast: Variant = cfgFile.get_value(strRoute, strOld + "_last", PackedFloat64Array())
		var fltTimes: PackedFloat64Array = varLast if varLast is PackedFloat64Array else PackedFloat64Array()
		if not fltTimes.has(fltBest):
			fltTimes.insert(0, fltBest) # (Ridden before the last few, so it is the first to go out of the average.)
		for fltTime: float in fltTimes:
			if is_finite(fltTime) and fltTime > 0.0:
				objInto.keep(Lap.new(fltTime, 0.0 if intHelped == 0 else FLT_UNKNOWN, objInto.fltLong))


## Laps as they are in the file: the time and the help of each in turn.
static func _pack(arrLaps: Array[Lap]) -> PackedFloat64Array:
	var fltAll: PackedFloat64Array = PackedFloat64Array()
	for objLap: Lap in arrLaps:
		fltAll.append_array([objLap.fltSeconds, objLap.fltHelp])
	return fltAll


## And back; anything that is no lap is left out.
static func _unpack(varAll: Variant, fltMetresLong: float) -> Array[Lap]:
	var arrLaps: Array[Lap] = []
	if varAll is PackedFloat64Array:
		var fltAll: PackedFloat64Array = varAll
		for intAt: int in range(0, fltAll.size() - 1, 2):
			if is_finite(fltAll[intAt]) and fltAll[intAt] > 0.0 and (fltAll[intAt + 1] == FLT_UNKNOWN or (fltAll[intAt + 1] >= 0.0 and fltAll[intAt + 1] <= 1.0)):
				arrLaps.append(Lap.new(fltAll[intAt], fltAll[intAt + 1], fltMetresLong))
	return arrLaps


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
			if is_finite(objLaps.objQuickest.fltSeconds):
				cfgFile.set_value(strRoute, strKind + "_quickest", _pack([objLaps.objQuickest]))
				cfgFile.set_value(strRoute, strKind + "_best", _pack(objLaps.arrBest))
				cfgFile.set_value(strRoute, strKind + "_last", _pack(objLaps.arrLast))
	DirAccess.make_dir_recursive_absolute(strFolder)
	var intError: Error = cfgFile.save(path((nodTerrain.settings as IslandSettings).file_key()))
	if intError != OK:
		push_warning("RideStats: could not save %s (%s)" % [path((nodTerrain.settings as IslandSettings).file_key()), error_string(intError)])
		return
	_bolChanged = false
