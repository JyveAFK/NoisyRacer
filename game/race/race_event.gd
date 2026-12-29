class_name RaceEvent
extends Node
## A time trial or a race: the grid, the countdown, laps, split times, who is where, riders touching, the finish and what is
## kept of it. In a race it makes the computer riders (RivalBike) too. Practice and free rides need none of this.
##
## Drop it in: a Node with nodTerrain, nodBike, nodSides and nodStart set, after the bike in the tree. Main calls
## prepare() behind the loading screen with the player's bike on the route, go() once the ground is there, and stop()
## to leave. With a LiveRace the others are friends in place of computer riders, and go() only waits on the grid with them. RaceHud and ResultsCard show it, by the vars and signals here. The numbers of the rivals are on this node.
##
## More rivals: add names and colours; each takes the next place on the grid.

## The countdown says something new: "3", "2", "1", "GO!", or "" when it is over.
signal counted(strSays: String)
## The player came past one of the points in each lap where times are compared, or the line. fltBehind is in seconds, below 0
## is ahead, NAN is nothing to compare with; strWhom is who of.
signal split(strWhere: String, fltBehind: float, strWhom: String)
## The player touched another rider.
signal touched
## The player is over the line for the last time.
signal finished

enum Kind { PRACTICE, TRIAL, RACE }
enum State { OFF, READY, WAITING, COUNTING, RUNNING, FINISHED }

const ARR_KIND_NAMES: Array[String] = ["Practice", "Time trial", "Race"]
const INT_MOST_LAPS: int = 6
## Stops are only for events of this many laps or more.
const INT_STOP_LAPS: int = 3
## When each rider got this far is noted every so many metres.
const FLT_NOTE: float = 50.0
## Times are compared this often in a lap, the last one at the line.
const INT_SPLITS: int = 4
## Seconds for each number of the countdown.
const FLT_NUMBER: float = 1.0
## The grid: rows this far apart (m), each rider this far from the middle of the road. The last row is on the line, and
## the road is straight for 20 m from there.
const FLT_ROW: float = 8.0
const FLT_GRID_SIDE: float = 1.5
## Bikes touch when their middles are nearer than this along the road, and across it (m; a sidecar is wider).
const FLT_BIKE_LONG: float = 2.0
const FLT_BIKE_WIDE: float = 0.7
## Running into someone this much faster, or swerving into them, is a crash (m/s). Slower, it costs this share of the speed.
const FLT_HARD: float = 9.0
const FLT_HARD_ACROSS: float = 5.0
const FLT_TOUCH_LOSS: float = 0.03
## Pushed apart this fast (m/s), and only as far as this from the middle of the road (m).
const FLT_APART: float = 2.5
const FLT_PUSH_MOST: float = 3.2
## One touch is counted for so long (s).
const FLT_TOUCH_TIME: float = 0.7

@export var nodTerrain: NoiseTerrain
@export var nodBike: RoadBike
@export var nodSides: RoadSideView
@export var nodStart: StartArea
@export_group("Rivals")
## The best rider first. All invented.
@export var arrNames: Array[String] = ["Wren Calder", "Bryn Tolley", "Kit Harrow"]
@export var arrColours: Array[Color] = [Color(0.08, 0.3, 0.85), Color(0.06, 0.55, 0.22), Color(0.5, 0.16, 0.72)]
## The best and the last of them are this much above and below the skill that is chosen.
@export_range(0.0, 0.5, 0.01) var fltSpread: float = 0.05
## What riders of skill 0 and 1 do with top speed (x), cornering (y), braking (z) and acceleration (w), against the speeds that
## auto goes by. (A superbike's tyres hold 1.33 in y and in z 1.78.)
@export var vc4Slow: Vector4 = Vector4(0.8, 0.62, 0.6, 0.7)
@export var vc4Fast: Vector4 = Vector4(1.13, 1.12, 1.25, 1.2)
## More makes the middle of the slider slower. At 1.5 a rival of 0.5 is about as quick as auto.
@export_range(0.5, 3.0, 0.05) var fltSkillCurve: float = 1.5
## The chance of getting a bend wrong at skill 0 (x) and 1 (y).
@export var vc2Mistakes: Vector2 = Vector2(0.09, 0.01)
## Seconds after Go before a rival is off, at skill 0 (x) and 1 (y), give or take a third.
@export var vc2Reacts: Vector2 = Vector2(0.55, 0.2)
## Where each likes to be in bends: metres from the racing line to the outside, or below 0 to the inside.
@export var arrHabits: Array[float] = [0.0, 1.2, -1.2]
## The chance that a rival of skill 1 covers the inside of a bend from somebody close behind. At 0.5 and below they never do.
@export_range(0.0, 1.0, 0.05) var fltCovers: float = 0.6
@export_group("Slipstream")
## The share of the air's drag that is gone close behind another rider, for you and the rivals. 0 switches it off.
@export_range(0.0, 0.6, 0.01) var fltSlipstream: float = 0.2
@export_group("Stops")
## Seconds for a whole tank of fuel, a set of tyres, and the toilet.
@export_range(1.0, 30.0, 0.5) var fltFuelTime: float = 8.0
@export_range(1.0, 30.0, 0.5) var fltTyreTime: float = 6.0
@export_range(1.0, 30.0, 0.5) var fltToiletTime: float = 5.0
## The share of their grip that worn out tyres have left, and the share of the event that a set lasts.
@export_range(0.5, 1.0, 0.01) var fltWornGrip: float = 0.85
@export_range(0.5, 3.0, 0.05) var fltTyresLast: float = 1.25
## The share of the event after which a rider starts to get unsteady without a stop at the toilet.
@export_range(0.2, 1.0, 0.05) var fltPressingAt: float = 0.55

## Counts them, to tell one from the next.
var intEvent: int = 0
var enmKind: Kind = Kind.PRACTICE
var enmState: State = State.OFF
var intLaps: int = 3
var fltSkill: float = 0.5
## Fuel, tyres and the toilet matter, and there is a bay to stop in (PitBay).
var bolStops: bool = false
var objRoute: RoadRoute = null
## A race with friends who ride live, or null.
var objLive: LiveRace = null
## Everybody with a bike here, the player first; order() has them by place, and friends who ride live too.
var arrRiders: Array[Rider] = []
var objPlayer: Rider = null
var objRecords: RaceRecords = RaceRecords.new()
## The best time trial there was before this one.
var objBest: RaceRecords.Trial = RaceRecords.Trial.new()
## After the finish: whether it was a new best, and the score.
var bolNewBest: bool = false
var intScore: int = 0

var _fltCount: float = 0.0
var _strSaid: String = ""
var _intGate: int = 1                          # the next split
var _strFiled: String = ""
var _fltHelpWas: float = 0.0
## Slower speed tables still to work out, one a frame behind the loading screen.
var _arrToDo: Array[Callable] = []
## Pairs that touch: "2-0" -> seconds until it counts again.
var _dicTouching: Dictionary[String, float] = {}


## One rider in the event.
class Rider:
	var strName: String = ""
	var colDot: Color = Color.WHITE
	var nodRides: RoadBike = null
	var bolPlayer: bool = false
	## Laps done, how long each took, and all of them together (s).
	var fltLaps: PackedFloat64Array = PackedFloat64Array()
	var fltBefore: float = 0.0
	## The most help used, any of it on a wet road, and crashes.
	var fltHelp: float = 0.0
	var bolWet: bool = false
	var intCrashes: int = 0
	## The total, once over the line for the last time (s). fltOrder is the same to less than a frame.
	var fltTotal: float = INF
	var fltOrder: float = INF
	## When it got to every FLT_NOTE metres (s).
	var fltPassed: PackedFloat32Array = PackedFloat32Array()
	## In an event with stops: the fuel, tyres and so on, and how often and how long it stopped.
	var objNeeds: RideNeeds = null

	## Seconds since Go.
	func time() -> float:
		return fltBefore + nodRides.fltClock

	## Metres since the line, all laps together.
	func progress() -> float:
		return float(fltLaps.size()) * nodRides.objRoute.length() + nodRides.fltRound

	## Seconds from Go until it got this far, or NAN if that is still to come. Since the last note it goes by where it is now.
	func reached(fltMetres: float) -> float:
		var fltThen: float = RaceEvent.time_at(fltPassed, fltMetres)
		if not is_nan(fltThen) or fltPassed.is_empty() or is_done() or progress() < fltMetres:
			return fltThen
		var fltNoted: float = float(fltPassed.size() - 1) * FLT_NOTE
		return remap(fltMetres, fltNoted, progress(), fltPassed[-1], time()) if progress() > fltNoted else time()

	func is_done() -> bool:
		return is_finite(fltTotal)

	func best_lap() -> float:
		var fltBest: float = INF
		for fltLap: float in fltLaps:
			fltBest = minf(fltBest, fltLap)
		return fltBest


func _process(fltDelta: float) -> void:
	if enmState == State.READY and not _arrToDo.is_empty():
		(_arrToDo.pop_front() as Callable).call()
	elif enmState in [State.WAITING, State.COUNTING, State.RUNNING, State.FINISHED]:
		step(minf(fltDelta, 0.1))


## There is an event, from the loading screen to the results.
func is_on() -> bool:
	return enmState != State.OFF


## With rivals.
func is_race() -> bool:
	return is_on() and enmKind == Kind.RACE


## Against friends who ride live.
func is_live() -> bool:
	return is_on() and objLive != null


## The player's bike is at the start of the route: puts everybody on the grid. With bolWithStops they have to look after their fuel,
## tyres and so on, if there are laps enough for that. With objWithFriends it is a race against them, without rivals.
func prepare(enmWhat: Kind, intOfLaps: int, fltOfRivals: float, bolWithStops: bool = false, objWithFriends: LiveRace = null) -> void:
	stop()
	if enmWhat == Kind.PRACTICE:
		return
	intEvent += 1
	enmKind = enmWhat
	intLaps = clampi(intOfLaps, 1, INT_MOST_LAPS)
	fltSkill = clampf(fltOfRivals, 0.0, 1.0)
	objRoute = nodBike.objRoute
	enmState = State.READY
	_strSaid = ""
	_intGate = 1
	bolNewBest = false
	intScore = 0
	_fltHelpWas = nodBike.fltHelp
	objPlayer = _enter("You", RouteMap.COL_YOU, nodBike)
	objPlayer.bolPlayer = true
	objLive = objWithFriends if enmKind == Kind.RACE else null
	if objLive != null:
		objLive.nodRace = self
	elif enmKind == Kind.RACE:
		for intRival: int in arrNames.size():
			_add_rival(intRival)
		var intRows: int = ceili(float(arrRiders.size()) * 0.5)
		for intRider: int in arrRiders.size(): # The rivals in front, best first, and the player last.
			var intSpot: int = posmod(intRider - 1, arrRiders.size())
			var intRow: int = floori(float(intSpot) * 0.5)
			_line_up(arrRiders[intRider], float(intRows - 1 - intRow) * FLT_ROW, -FLT_GRID_SIDE if intSpot % 2 == 0 else FLT_GRID_SIDE)
		for objOne: Rider in arrRiders:
			for objOther: Rider in arrRiders:
				if objOther != objOne:
					objOne.nodRides.arrOthers.append(objOther.nodRides)
	for objOne: Rider in arrRiders:
		objOne.nodRides.bolHeld = true
		objOne.nodRides.bolEvent = true
	bolStops = bolWithStops and can_stop(intLaps, nodBike.enmClass) and objRoute.objPit != null
	if bolStops:
		_fill_up()
	_strFiled = RaceRecords.name_for(nodBike.enmClass, nodBike.bolWetLap, intLaps, bolStops)
	objBest = objRecords.trial(objRoute.strName, _strFiled)


## Is an event of so many laps long enough for stops? Skaters have none: no tank and no tyres.
static func can_stop(intOfLaps: int, intClass: int) -> bool:
	return intOfLaps >= INT_STOP_LAPS and intClass != MotorbikeController.Class.SKATER


## How much of a lap past the line the stop is, or before it (below 0), if that is enough to matter: a racetrack's pit lane.
func _pit_part() -> float:
	return objRoute.pit_past() / objRoute.length() if objRoute.objPit != null and objRoute.objPit.is_lane() else 0.0


## Everybody starts with a full tank and new tyres for the road as it is. The rivals share the laps to stop on among them.
func _fill_up() -> void:
	var intStopLaps: Array = Array(PitStop.laps_for(intLaps, _pit_part()))
	intStopLaps.shuffle()
	for intRider: int in arrRiders.size():
		var nodRides: RoadBike = arrRiders[intRider].nodRides
		var objNeeds: RideNeeds = RideNeeds.new()
		objNeeds.fltTimes = PackedFloat32Array([fltFuelTime, fltTyreTime, fltTyreTime, fltToiletTime])
		objNeeds.fltWornGrip = fltWornGrip
		objNeeds.fltTyresLast = fltTyresLast
		objNeeds.fltPressingAt = fltPressingAt
		objNeeds.setup(objRoute.length(), intLaps, nodBike.fltSurface, _pit_part())
		arrRiders[intRider].objNeeds = objNeeds
		nodRides.objNeeds = objNeeds
		nodRides.objStop = PitStop.new()
		nodRides.objStop.setup(nodRides, intLaps, int(intStopLaps[intRider % intStopLaps.size()]))


func _enter(strName: String, colDot: Color, nodRides: RoadBike) -> Rider:
	var objNew: Rider = Rider.new()
	objNew.strName = strName
	objNew.colDot = colDot
	objNew.nodRides = nodRides
	arrRiders.append(objNew)
	nodRides.lapped.connect(_on_lapped.bind(objNew))
	nodRides.crashed.connect(_on_crashed.bind(objNew))
	return objNew


## How good this one of the rivals is: spread evenly round the chosen skill, all within 0 and 1.
func skill_of(intRival: int) -> float:
	var fltHalf: float = minf(fltSpread, 0.5)
	var fltMiddle: float = clampf(fltSkill, fltHalf, 1.0 - fltHalf)
	return fltMiddle if arrNames.size() < 2 else lerpf(fltMiddle + fltHalf, fltMiddle - fltHalf, float(intRival) / float(arrNames.size() - 1))


func _add_rival(intRival: int) -> void:
	var nodRival: RivalBike = RivalBike.new()
	nodRival.name = "Rival%d" % (intRival + 1)
	nodRival.nodTerrain = nodTerrain
	nodRival.nodSides = nodSides
	nodRival.set_like(nodBike)
	add_child(nodRival)
	var colPaint: Color = arrColours[intRival % arrColours.size()]
	nodRival.wear(colPaint)
	var nodShadow: BikeShadow = BikeShadow.new()
	nodShadow.nodBike = nodRival
	nodRival.add_child(nodShadow)
	nodRival.strRider = arrNames[intRival]
	nodRival.fltSkill = skill_of(intRival)
	nodRival.fltMistakes = lerpf(vc2Mistakes.x, vc2Mistakes.y, nodRival.fltSkill)
	nodRival.fltHabit = arrHabits[intRival % arrHabits.size()] if not arrHabits.is_empty() else 0.0
	nodRival.fltCovers = fltCovers * clampf(inverse_lerp(0.5, 1.0, nodRival.fltSkill), 0.0, 1.0)
	nodRival.rngLuck.randomize()
	nodRival.get_ready(lerpf(vc2Reacts.x, vc2Reacts.y, nodRival.fltSkill) * randf_range(0.67, 1.33))
	var objPace: RoadRoute.Pace = RivalBike.pace_for(nodBike, nodRival.fltSkill, vc4Slow, vc4Fast, fltSkillCurve)
	if objRoute.bolWalled:
		objPace.fltCornering *= RivalBike.VC2_WALLED.x
		objPace.fltDownforce *= RivalBike.VC2_WALLED.x
		objPace.fltBraking *= RivalBike.VC2_WALLED.y
	nodRival.objRoute = objRoute.ridden_by(objPace)
	for fltHold: float in RoadRoute.ARR_HOLDS:
		_arrToDo.append(nodRival.objRoute._speeds_for.bind(fltHold))
	_enter(nodRival.strRider, colPaint.lightened(0.35), nodRival)
	_share_weather(nodRival)


## On the grid, this far past the line and this far right of the middle.
func _line_up(objOne: Rider, fltFrom: float, fltAside: float) -> void:
	var nodRides: RoadBike = objOne.nodRides
	nodRides.start(nodRides.objRoute, fltFrom, 0.0, fltAside - nodRides.objRoute.shift_at(fltFrom))
	nodRides.intLap = 1
	nodRides.set_process(false)


## On the grid with friends: here, until somebody else comes or goes.
func stand_at(fltFrom: float, fltAside: float) -> void:
	_line_up(objPlayer, fltFrom, fltAside)
	nodBike.set_process(true)
	if bolStops: # (Getting on the bike took them away.)
		_fill_up()


## The ground is there: the countdown starts, or with friends the wait for them.
func go() -> void:
	if enmState != State.READY:
		return
	for cbLeft: Callable in _arrToDo:
		cbLeft.call()
	_arrToDo.clear()
	for objOne: Rider in arrRiders:
		objOne.nodRides.set_process(true)
	enmState = State.COUNTING if objLive == null else State.WAITING
	_fltCount = FLT_NUMBER * 3.0


## Somebody on the grid with friends has started it (LiveRace).
func start_count() -> void:
	enmState = State.COUNTING


## Leaves the event. Before the finish of a race, it was not finished.
func stop() -> void:
	if enmState == State.RUNNING and enmKind == Kind.RACE and objLive == null and objPlayer.fltHelp < RoadBike.FLT_AUTO - 0.001 and objPlayer.progress() > FLT_NOTE:
		objRecords.add_race(objRoute.strName, _strFiled, 0)
	if enmState == State.FINISHED:
		nodBike.fltHelp = _fltHelpWas
	enmState = State.OFF
	enmKind = Kind.PRACTICE
	if objLive != null:
		objLive.stop()
	objLive = null
	for objOne: Rider in arrRiders:
		if objOne.bolPlayer:
			nodBike.lapped.disconnect(_on_lapped)
			nodBike.crashed.disconnect(_on_crashed)
		else:
			remove_child(objOne.nodRides)
			objOne.nodRides.queue_free()
	arrRiders.clear()
	_arrToDo.clear()
	_dicTouching.clear()
	nodBike.arrOthers.clear()
	nodBike.bolHeld = false
	nodBike.bolEvent = false
	nodBike.leave_event()
	bolStops = false
	nodBike.fltTowMost = 0.0
	nodBike.fltTow = 0.0
	nodBike.bolInputEnabled = true
	if _strSaid != "":
		_say("")


# ---------------------------------------------------------------- while it runs

## After every bike has moved.
func step(fltDelta: float) -> void:
	for objOne: Rider in arrRiders:
		objOne.nodRides.fltTowMost = fltSlipstream if enmKind == Kind.RACE else 0.0
		if not objOne.bolPlayer:
			_share_weather(objOne.nodRides)
	if enmState == State.WAITING:
		objLive.wait()
		return
	if objLive != null:
		objLive.follow()
	if enmState == State.COUNTING:
		if objLive != null: # By the clock, whatever the frames do.
			objLive.look_for_start()
			_fltCount = objLive.to_go() + fltDelta
		_count(fltDelta)
		return
	if _fltCount > -FLT_NUMBER: # GO! stays for a moment.
		_fltCount -= fltDelta
		if _fltCount <= -FLT_NUMBER:
			_say("")
	_feel_touches(fltDelta)
	for objOne: Rider in arrRiders:
		if not objOne.is_done():
			_note(objOne)
	_look_at_splits()
	if objPlayer.is_done() and enmState == State.RUNNING:
		_finish()


func _count(fltDelta: float) -> void:
	_fltCount -= fltDelta
	if _fltCount > 0.0:
		_say(str(ceili(_fltCount / FLT_NUMBER)) if _fltCount <= FLT_NUMBER * 3.0 else "Get ready")
		return
	_fltCount = 0.0
	enmState = State.RUNNING
	for objOne: Rider in arrRiders:
		objOne.nodRides.bolHeld = false
	if objLive != null:
		objLive.go()
	_say("GO!")


func _say(strNow: String) -> void:
	if strNow == _strSaid:
		return
	_strSaid = strNow
	nodStart.show_count(strNow)
	counted.emit(strNow)


## The rivals ride in the player's weather, with the lights on when the player has.
func _share_weather(nodRides: RoadBike) -> void:
	nodRides.fltSurface = nodBike.fltSurface
	nodRides.bolTyreWarmth = nodBike.bolTyreWarmth
	if nodRides.nodModel.bolHeadlight != nodBike.nodModel.bolHeadlight:
		nodRides.nodModel.bolHeadlight = nodBike.nodModel.bolHeadlight
		if NoiseTerrain.is_compatibility_renderer(): # There every light costs each thing it touches: only the lamps.
			for nodBeam: Node in nodRides.nodModel.find_children("*", "SpotLight3D", true, false):
				(nodBeam as SpotLight3D).visible = false


func _note(objOne: Rider) -> void:
	objOne.bolWet = objOne.bolWet or objOne.nodRides.bolWetLap
	objOne.fltHelp = maxf(objOne.fltHelp, objOne.nodRides.fltLapHelp)
	var fltNow: float = objOne.time()
	while float(objOne.fltPassed.size()) * FLT_NOTE <= objOne.progress():
		objOne.fltPassed.append(fltNow)


func _on_lapped(fltSeconds: float, objOne: Rider) -> void:
	if objOne.is_done():
		return
	objOne.fltHelp = maxf(objOne.fltHelp, objOne.nodRides.fltLapHelp)
	objOne.bolWet = objOne.bolWet or objOne.nodRides.bolWetLap
	objOne.fltLaps.append(fltSeconds)
	objOne.fltBefore += fltSeconds
	if objOne.fltLaps.size() < intLaps:
		return
	objOne.fltTotal = objOne.fltBefore
	objOne.fltOrder = objOne.fltBefore - clampf(objOne.nodRides.fltRound / maxf(objOne.nodRides.fltSpeed, 1.0), 0.0, 0.1)
	# The next note is a little past the line: when it would have got there.
	var fltRest: float = float(objOne.fltPassed.size()) * FLT_NOTE - objRoute.length() * float(intLaps)
	objOne.fltPassed.append(objOne.fltBefore + fltRest / maxf(objOne.nodRides.fltSpeed, 1.0))
	objOne.nodRides.leave_event()
	if not objOne.bolPlayer:
		(objOne.nodRides as RivalBike).bolDone = true


func _on_crashed(_strWhy: String, objOne: Rider) -> void:
	if enmState == State.RUNNING:
		objOne.intCrashes += 1


## The player is home: the bike rides on by itself, and what is worth keeping is kept.
func _finish() -> void:
	enmState = State.FINISHED
	_fltHelpWas = nodBike.fltHelp
	nodBike.fltHelp = RoadBike.FLT_AUTO
	nodBike.bolInputEnabled = false
	_strFiled = RaceRecords.name_for(nodBike.enmClass, objPlayer.bolWet, intLaps, bolStops)
	objBest = objRecords.trial(objRoute.strName, _strFiled)
	if has_result():
		intScore = RideStats.score(objRoute.length() * float(intLaps), objPlayer.fltTotal, objPlayer.fltHelp)
		if enmKind == Kind.TRIAL:
			bolNewBest = objPlayer.fltTotal < objBest.fltTotal
			objRecords.add_trial(objRoute.strName, _strFiled, objPlayer.fltTotal, objPlayer.fltHelp, intScore, objPlayer.fltPassed)
		elif objLive == null: # (The wins are those against the computer riders.)
			objRecords.add_race(objRoute.strName, _strFiled, place_of(objPlayer), intScore)
	finished.emit()


## What the bike rode all by itself is no result.
func has_result() -> bool:
	return objPlayer.fltHelp < RoadBike.FLT_AUTO - 0.001


## Wins and places in races like this one.
func races_like_this() -> RaceRecords.Races:
	return objRecords.races(objRoute.strName, _strFiled)


# ---------------------------------------------------------------- who is where

## Everybody, the leader first.
func order() -> Array[Rider]:
	if objLive != null:
		return objLive.order()
	var arrOut: Array[Rider] = arrRiders.duplicate()
	arrOut.sort_custom(func(objOne: Rider, objTwo: Rider) -> bool:
		if objOne.is_done() or objTwo.is_done():
			return objOne.fltOrder < objTwo.fltOrder
		var fltMore: float = objOne.progress() - objTwo.progress()
		return fltMore > 0.0 if fltMore != 0.0 else objTwo.bolPlayer)
	return arrOut


## 1 is the lead.
func place_of(objOne: Rider) -> int:
	return order().find(objOne) + 1


## Seconds from Go until this rider got this far, or NAN if that is still to come.
static func time_at(fltPassed: PackedFloat32Array, fltMetres: float) -> float:
	var fltNote: float = maxf(fltMetres, 0.0) / FLT_NOTE
	var intNote: int = floori(fltNote)
	if intNote >= fltPassed.size():
		return NAN
	if intNote + 1 >= fltPassed.size():
		return fltPassed[intNote] if is_equal_approx(fltNote, float(intNote)) else NAN
	return lerpf(fltPassed[intNote], fltPassed[intNote + 1], fltNote - float(intNote))


## How many seconds one rider is behind another who is further on, or NAN right after the start.
func gap(objBehind: Rider, objAhead: Rider) -> float:
	if objLive != null:
		return objLive.gap(objBehind, objAhead)
	if objBehind.is_done() and objAhead.is_done():
		return objBehind.fltTotal - objAhead.fltTotal
	var fltThen: float = objAhead.reached(objBehind.progress())
	return maxf(objBehind.time() - fltThen, 0.0) if objBehind.progress() > FLT_NOTE and not is_nan(fltThen) else NAN


## Seconds the player is behind the best time trial like this one (below 0: ahead), or NAN without one.
func behind_best() -> float:
	if objPlayer.is_done():
		return objPlayer.fltTotal - objBest.fltTotal if is_finite(objBest.fltTotal) else NAN
	return objPlayer.time() - time_at(objBest.fltPassed, objPlayer.progress()) if objPlayer.progress() > FLT_NOTE else NAN


func _look_at_splits() -> void:
	var fltGate: float = objRoute.length() * float(_intGate) / float(INT_SPLITS)
	if enmState != State.RUNNING or objPlayer.progress() < fltGate:
		return
	var bolLine: bool = _intGate % INT_SPLITS == 0
	var strWhere: String = "Split %d" % (_intGate % INT_SPLITS)
	if bolLine:
		strWhere = "Lap %d  %s" % [objPlayer.fltLaps.size(), RideStats.time_text(objPlayer.fltLaps[-1])]
	_intGate += 1
	if objPlayer.is_done():
		return
	if enmKind == Kind.TRIAL:
		split.emit(strWhere, behind_best(), "your best")
		return
	var objLeads: Rider = order()[0]
	split.emit(strWhere, gap(objPlayer, objLeads) if objLeads != objPlayer else NAN, objLeads.strName)


# ---------------------------------------------------------------- riders touching

func _feel_touches(fltDelta: float) -> void:
	for strPair: String in _dicTouching.keys():
		_dicTouching[strPair] -= fltDelta
		if _dicTouching[strPair] <= 0.0:
			_dicTouching.erase(strPair)
	for intOne: int in arrRiders.size():
		for intTwo: int in range(intOne + 1, arrRiders.size()):
			_feel_touch(intOne, intTwo, fltDelta)


func _feel_touch(intOne: int, intTwo: int, fltDelta: float) -> void:
	var nodOne: RoadBike = arrRiders[intOne].nodRides
	var nodTwo: RoadBike = arrRiders[intTwo].nodRides
	var vc3To: Vector3 = nodTwo.global_position - nodOne.global_position
	var fltReach: float = FLT_BIKE_LONG + (nodOne.fltLonger + nodTwo.fltLonger) * 0.5
	if nodOne.bolCrashed or nodTwo.bolCrashed or absf(vc3To.y) > 1.2 or vc3To.length_squared() > (fltReach + 3.0) * (fltReach + 3.0):
		return
	var vc3Way: Vector3 = nodOne.forward() + nodTwo.forward()
	vc3Way = vc3Way.normalized() if vc3Way.length_squared() > 0.1 else nodOne.forward()
	var vc3Right: Vector3 = vc3Way.cross(Vector3.UP)
	var fltLong: float = vc3To.dot(vc3Way)
	var fltAcross: float = vc3To.dot(vc3Right)
	var fltWide: float = FLT_BIKE_WIDE + nodOne.fltWider + nodTwo.fltWider
	if absf(fltLong) > fltReach or absf(fltAcross) > fltWide:
		return
	var nodBack: RoadBike = nodOne if fltLong > 0.0 else nodTwo
	var nodFront: RoadBike = nodTwo if fltLong > 0.0 else nodOne
	var vc3Closing: Vector3 = nodOne.forward() * nodOne.fltSpeed - nodTwo.forward() * nodTwo.fltSpeed
	var fltInto: float = vc3Closing.dot(vc3Way) * signf(fltLong)
	var fltSwerve: float = vc3Closing.dot(vc3Right) * signf(fltAcross)
	var bolFromBehind: bool = absf(fltLong) > fltReach * (0.5 if nodOne.fltLonger + nodTwo.fltLonger == 0.0 else 0.8)
	if enmState == State.RUNNING and bolFromBehind and fltInto > FLT_HARD * nodBack.fltSturdy:
		nodBack.crash("ran into another rider")
		return
	if enmState == State.RUNNING and fltSwerve > FLT_HARD_ACROSS * minf(nodOne.fltSturdy, nodTwo.fltSturdy): # Whoever swerved the most.
		(nodOne if absf(nodOne.forward().dot(vc3Right)) * nodOne.fltSpeed > absf(nodTwo.forward().dot(vc3Right)) * nodTwo.fltSpeed else nodTwo).crash("swerved into another rider")
		return
	if bolFromBehind and fltInto > 0.0:
		nodBack.fltSpeed = maxf(minf(nodBack.fltSpeed, nodFront.fltSpeed - 0.5), 0.0)
	var strPair: String = "%d-%d" % [intOne, intTwo]
	if not _dicTouching.has(strPair):
		nodOne.fltSpeed *= 1.0 - FLT_TOUCH_LOSS
		nodTwo.fltSpeed *= 1.0 - FLT_TOUCH_LOSS
		if intOne == 0:
			touched.emit()
	_dicTouching[strPair] = FLT_TOUCH_TIME
	var fltSide: float = signf(fltAcross) if fltAcross != 0.0 else 1.0
	var fltMove: float = minf((fltWide - absf(fltAcross)) * 0.5, FLT_APART * fltDelta)
	_push(nodOne, -vc3Right * fltSide * fltMove, -fltSide)
	_push(nodTwo, vc3Right * fltSide * fltMove, fltSide)


## Aside, but not into what stands beside the road.
func _push(nodRides: RoadBike, vc3By: Vector3, fltTowards: float) -> void:
	if nodRides.fltAcross * fltTowards < FLT_PUSH_MOST:
		nodRides.global_position += Vector3(vc3By.x, 0.0, vc3By.z)
