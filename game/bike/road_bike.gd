class_name RoadBike
extends MotorbikeController
## The motorbike on the island's roads: tells the controller about the tarmac, the grass and the sea,
## puts it back on the road after a crash, moves the chase camera in before each corner, and keeps
## count of the distance and time round the chosen route. It can also help, as much as fltHelp says: from a
## little lean and braking for the bends, with the player steering on top, to riding by itself (RoadRider).
##
## Drop it in: a Node3D with nodTerrain set. Call start() with a RoadRoute to get on, stop() to get
## off. How the bike rides is set on this node (see MotorbikeController, a copy of the one in
## JyveAFK/VehicleControllers: fix it there and copy it back).

## On the bike, this far round the route (m).
signal got_on(fltFrom: float)
## After every step, whether riding or tumbling.
signal moved
## Round the lap and over the line, this long after the last time or the start (s). The clock starts again after
## it. When intLap is still 0 it was no whole lap, only the way to the line.
signal lapped(fltSeconds: float)
## In an event (bolEvent): it had cut out part of the route, and is back where it left it.
signal put_back
## Brushed a marker post, and stayed on.
signal clipped

## How much help (fltHelp) is easy riding, the most that leaves the throttle alone, and how much rides by itself.
const FLT_EASY: float = 0.5
const FLT_AUTO: float = 1.0
## Help counts towards the lap (fltLapHelp) once the bike goes faster than this (m/s): choosing it before setting off does not.
const FLT_MOVING: float = 0.5
## Tyres hold this much on grass, against 1 on tarmac.
const FLT_GRASS: float = 0.45
## And on gravel, or the paving in the middle of a roundabout, which both slow it as well (m/s2): running
## wide there costs time, and is no crash by itself.
const FLT_GRAVEL: float = 0.86
const FLT_GRAVEL_DRAG: float = 5.0
## Further from the route than this it is looked for again all round the lap (m).
const FLT_LOST: float = 60.0
## Points of the route skipped over in that search.
const INT_SKIP: int = 8
## Less time than this in the air is a bump, not a jump (s).
const FLT_JUMP_TIME: float = 0.25
## When the player lets go, easy and auto take about
## this long to straighten up (s): gently, or sharply where the road edge is close.
const FLT_STRAIGHTEN: float = 1.2
const FLT_STRAIGHTEN_LEAST: float = 0.35
## Easy's line runs this far ahead of the bike while the player leans (s), so it holds on to the road.
const FLT_LEAD: float = 0.5
## How fast full lean shifts auto's line across the road (m/s).
const FLT_SHIFT: float = 3.5
## Found again this much further round the route, or back, it has cut across: that lap has no time (m).
const FLT_CUT: float = 250.0
## On a free ride, a crash this far from the way ahead (m) goes on from the road nearest to it.
const FLT_FAR_OFF: float = 12.0
## On this side of so much (m) it counts as on the route, for where it is put back.
const FLT_ON_ROUTE: float = 12.0
## Going round another rider, its line moves across the road at this speed (m/s).
const FLT_PASSING: float = 3.0
## Back on after a crash, it keeps this far from the others along the road, or else beside them (m), and to one side if
## somebody is coming within the last (m).
const VC2_FREE: Vector2 = Vector2(7.0, 1.6)
const FLT_COMING: float = 200.0
## The still air behind another rider: all of it as near as x and none from y, along the road and across it (m; a sidecar's is
## wider). It takes about this long to get into it or out (s), and those ahead need to go this fast to leave any (m/s).
const VC2_TOW_LONG: Vector2 = Vector2(9.0, 40.0)
const VC2_TOW_WIDE: Vector2 = Vector2(0.7, 1.7)
const FLT_TOW_TIME: float = 0.35
const FLT_TOW_FROM: float = 20.0
const FLT_TOW_FROM_SKATES: float = 6.0
## With its help the automatic rider goes faster only where the road takes no more than this sideways (m/s2), and the racing
## speed does not drop by more than this share, for so many seconds ahead.
const FLT_TOW_SIDEWAYS: float = 4.0
const FLT_TOW_DROP: float = 0.98
const INT_TOW_AHEAD: int = 3
## Riding help leaves the bay to the player below this speed (m/s), from so far before it (m).
const FLT_BAY_SPEED: float = 30.0
const FLT_LANE_SPEED: float = 45.0
const FLT_BAY_FROM: float = 25.0
## This slow counts as standing in the bay: with the brake still held it rolls back a little (m/s).
const FLT_BAY_STANDS: float = 2.5
## Turning round by itself is done at this speed (m/s).
const FLT_TURN_ROUND: float = 2.4
## A marker post is clipped by a bike passing this near its middle, and hit squarely nearer than the
## second (m).
const FLT_CLIP: float = 0.42
const FLT_SQUARE_ON: float = 0.13
## What a clip leaves of the speed, and how soon a second one is a crash (s).
const FLT_CLIP_SPEED: float = 0.93
const FLT_CLIP_AGAIN: float = 1.0
## A lap is a wet one once the weather has left the tyres less grip than this (fltSurface).
const FLT_WET_LAP: float = 0.93
## How warm the tyres are when getting on a bike that is already moving (fltTyreHeat).
const FLT_WARM_ON_THE_WAY: float = 0.7
## Racing speeds count on a trolley holding this many times what tips it (fltTipPull): it is taken round a bend with some to spare, as tyres are.
const FLT_TIP_COUNTS: float = 1.25
## What the names of laps, ghosts and numbers start with, for each MotorbikeController.Class. The superbike's have
## nothing in front: it is the bike there was before there were classes.
const ARR_FILED: Array[String] = ["", "superstock_", "supersport_", "sportbike_", "sidecar_", "kart_", "skates_", "trolley_", "grand_prix_", "stock_car_"]

@export var nodTerrain: NoiseTerrain
## Shows posts knocked over. Can be left empty.
@export var nodSides: RoadSideView
## How much of the riding is done for the player: 0 none, up to 0.5 more and more of the lean and the braking for
## bends, from there more and more of the throttle too, and at 1 it rides by itself.
@export_range(0.0, 1.0, 0.05) var fltHelp: float = 0.0
@export_group("Riding help")
## At 0.5 (easy): the share of the lean each bend needs that is given by itself.
@export_range(0.0, 1.0) var fltEasyLean: float = 0.9
## At 0.5 and below: the share of the speed a bend can be taken at that it brakes down to. Straights are ridden flat out.
@export_range(0.3, 1.0) var fltEasyPace: float = 0.85
## How the help grows from 0 to 0.5: 1 evenly, more keeps the low settings gentler.
@export_range(0.5, 3.0) var fltHelpCurve: float = 1.2

var objRoute: RoadRoute = null
## Set by FreeRide: called with a place that is off the way ahead, to be put back on a road there (follow()).
var cbLost: Callable = Callable()
## Metres round the lap, metres right of the middle of the road, and seconds into the lap.
var fltAlong: float = 0.0
var fltAcross: float = 0.0
var fltClock: float = 0.0
## Metres ridden round this lap, less what was ridden back: below 0 after rolling back over the line. A lap is
## done when it gets to the length of the route, so the line crossed back and forward again is not one.
var fltRound: float = 0.0
var intJumps: int = 0
## 1 on a lap from a standing start, more on flying ones, 0 without a time until the line: after getting on
## somewhere along the way, cutting across, or riding round the wrong way.
var intLap: int = 0

## Some of this lap was on a wet road. Its time is kept apart from those in the dry.
var bolWetLap: bool = false
## The most help there has been while riding this lap.
var fltLapHelp: float = 0.0

## On the gravel beside the road.
var bolOnGravel: bool = false
## The line easy and auto keep to: metres right of the middle, where the player left it. For one that steers (bolSteers), of its racing line.
var fltLine: float = 0.0

## Held at the start: the engine answers the throttle, but it stays where it is and the clock stands still.
var bolHeld: bool = false
## In an event (RaceEvent): cutting out more than FLT_CUT puts it back where it left the route.
var bolEvent: bool = false
## Who else is on the road in a race. Rivals and auto ride round them (RaceTraffic).
var arrOthers: Array[RoadBike] = []
## The share of the air's drag that is gone right behind another rider (0: no slipstream), and how much of it is gone now.
var fltTowMost: float = 0.0
var fltTow: float = 0.0

## In an event with stops (RaceEvent), and otherwise null: the fuel, tyres and so on, and who takes the bike into the bay when it
## rides by itself.
var objNeeds: RideNeeds = null
var objStop: PitStop = null
## The RideNeeds.Job held on to, or -1. It is only done while the bike stands in the bay.
var intPitJob: int = -1

var _bolServed: bool = false                   # stands in the bay with something being done
var _bolInBay: bool = false
var _bolAway: bool = false                     # nobody on the bike: off to the toilet
var _bolEasing: bool = false                   # straightening up after the player's lean
var _fltTurning: float = 0.0                   # turning round by itself, to the left (-1) or the right

var _fltWasAlong: float = 0.0
var _fltOffAlong: float = 0.0                  # where it was last on the route, and how far it rode since (m)
var _fltOffRidden: float = 0.0
var _fltPass: float = 0.0                      # how far off its line it is to get round somebody (m, to the right)
var _fltCorner: float = 0.0
var _fltCornerWait: float = 0.0
var _fltLostWait: float = 0.0
var _objSides: RoadSides = null
var _objSpot: RoadSides.Spot = RoadSides.Spot.new()
var _objNet: RoadNet = null
var _fltSinceClip: float = INF


## Before the models under it are built: your own character on them.
func _enter_tree() -> void:
	for nodChild: Node in get_children():
		if nodChild is MotorbikeModel:
			OwnRider.dress(nodChild as MotorbikeModel)


func _ready() -> void:
	super()
	cbGroundHeight = _height
	cbGrip = _grip_at
	cbWall = _wall_at
	cbBank = _bank_at
	cbRespawn = _back_on
	cbCorner = func() -> float: return _fltCorner
	landed.connect(func(_fltFall: float) -> void:
		if fltAirTime > FLT_JUMP_TIME:
			intJumps += 1)
	nodTerrain.origin_shifted.connect(_on_origin_shifted)
	if nodCamera != null:
		nodCamera.clear_current(false)
	stop()


## What this class can do, for the racing speeds of a route: the usual ones (RoadNet), by how it differs from the superbike.
func pace() -> RoadRoute.Pace:
	var objOut: RoadRoute.Pace = RoadRoute.Pace.new()
	var fltOwnTop: float = own_number("fltTopSpeed")
	objOut.fltTop *= fltTopSpeed / fltOwnTop
	var fltHolds: float = fltTyreGrip if fltTipPull <= 0.0 else minf(fltTyreGrip, fltTipPull * FLT_TIP_COUNTS)
	objOut.fltCornering *= fltHolds / own_number("fltTyreGrip")
	objOut.fltBraking *= fltBraking / own_number("fltBraking")
	objOut.fltAcceleration *= minf(fltLaunch / own_number("fltLaunch"), fltPower / own_number("fltPower") * fltOwnTop / fltTopSpeed)
	if fltDownforce > 0.0:
		objOut.fltDownforce = objOut.fltCornering * fltDownforce / fltTyreGrip
		objOut.fltSlowBrakes = minf(fltTyreGrip / fltBraking, 1.0)
		objOut.fltFastBrakes = fltDownforce / fltBraking
		objOut.fltPressed = fltDownforce * FLT_PRESSED
	objOut.fltWider = fltWider if fltLonger == 0.0 else fltWider * 2.0 # (Cars cut in with their length too.)
	objOut.bolLine = bolSteers
	if bolSkates:
		objOut.fltSkating = lerpf(fltTiredPower, fltPower, 0.42) # Between sprints and rests.
		objOut.fltRolling = fltRolling
	if bolSidecar:
		objOut.fltToLeft = fltChairTurn
	return objOut


## The class that a lap of this name (GhostRider.dicBest, RideStats) was ridden in.
static func class_of(strLap: String) -> Class:
	for intOne: int in range(1, ARR_FILED.size()):
		if strLap.begins_with(ARR_FILED[intOne]):
			return intOne as Class
	return Class.SUPERBIKE


## On the bike, this far round the route and already going this fast; fltOnLine metres to the right, for a grid.
func start(objOn: RoadRoute, fltFrom: float = 0.0, fltAtSpeed: float = 0.0, fltOnLine: float = 0.0) -> void:
	objRoute = objOn
	fltAlong = fltFrom
	fltAcross = objRoute.aside(fltFrom, fltOnLine)
	fltLine = fltOnLine
	_bolEasing = false
	fltClock = 0.0
	fltRound = fltFrom
	_fltWasAlong = fltFrom
	_fltOffAlong = fltFrom
	_fltOffRidden = 0.0
	_fltPass = 0.0
	fltTow = 0.0
	leave_event()
	objLegs.reset(true)
	intJumps = 0
	intLap = 1 if fltFrom == 0.0 and not objRoute.bolOpen else 0
	bolWetLap = fltSurface < FLT_WET_LAP
	fltLapHelp = 0.0
	fltTyreHeat = 0.0 if fltAtSpeed == 0.0 else FLT_WARM_ON_THE_WAY
	_fltCornerWait = 0.0
	_fltSinceClip = INF
	_objNet = (nodTerrain.settings as IslandSettings).objRoads
	_objSides = _objNet.objSides
	_objSpot = RoadSides.Spot.new()
	if nodSides != null:
		nodSides.stand_up()
	place(_on_route(fltFrom, fltOnLine), fltAtSpeed)
	visible = true
	set_process(true)
	set_process_unhandled_input(true)
	if nodCamera != null:
		nodCamera.make_current()
	got_on.emit(fltFrom)


## Finds which road is there first: without it the height is that of the land, which is far below on a bridge.
func place(trnTo: Transform3D, fltAtSpeed: float = 0.0) -> void:
	if _objSides != null:
		_objSides.find(nodTerrain.to_world(trnTo.origin), _objSpot)
	super.place(trnTo, fltAtSpeed)


## On a free ride: another way ahead (RoadRoute.bolOpen), from the same place, which is this far along it.
func follow(objOn: RoadRoute, fltFrom: float) -> void:
	objRoute = objOn
	var vc3At: Vector3 = nodTerrain.to_world(global_position)
	fltAlong = objRoute.keep_on(_nearest(vc3At, fltFrom))
	fltAcross = _across(vc3At, fltAlong)
	if absf(fltAcross) > _most_line() * 1.5: # Turned into another road, or round.
		fltLine = 0.0
		_bolEasing = false


## Easy and auto keep at most this far from the middle (m).
func _most_line() -> float:
	return objRoute.fltMost if objRoute != null else RoadRoute.FLT_MOST


## Where it is on the road it is on, which on a free ride need not be the one ahead. Read it only.
func spot() -> RoadSides.Spot:
	return _objSpot


## How far the player leans, whatever the help makes of it.
func own_lean() -> float:
	return Input.get_axis("bike_left", "bike_right") if bolInputEnabled else 0.0


## And how hard the player brakes.
func own_brake() -> float:
	return Input.get_action_strength("bike_brake") if bolInputEnabled else 0.0


## No fuel, tyres or stops to look after any more.
func leave_event() -> void:
	objNeeds = null
	objStop = null
	intPitJob = -1
	_bolServed = false
	_bolInBay = false
	_show_rider()


## Nobody sits on it while the rider is off to the toilet (PitView shows them running).
func _show_rider() -> void:
	var bolNow: bool = objNeeds != null and objNeeds.is_away()
	if bolNow != _bolAway:
		_bolAway = bolNow
		nodModel.nodRider.visible = not bolNow


func stop() -> void:
	objRoute = null
	leave_event()
	visible = false
	set_process(false)
	set_process_unhandled_input(false)


## The terrain has already moved the camera it follows. Moved twice, that camera ends up far away, and while
## the bike stands still behind the loading screen nothing puts it back.
func _on_origin_shifted(vc3Offset: Vector3) -> void:
	shift(vc3Offset)
	if nodCamera != null and nodCamera.current and nodTerrain.target == null and nodTerrain.move_target_on_shift:
		nodCamera.global_position += vc3Offset


func _read_controls(fltDelta: float) -> void:
	if not is_helped() or bolUseOverride or bolCrashed or objRoute == null:
		fltLine = clampf(fltAcross - _shift(), -_most_line(), _most_line()) if not bolCrashed else 0.0
		var fltSway: float = _sway() if not bolCrashed else 0.0
		if fltSway == 0.0:
			super(fltDelta)
			return
		if not bolUseOverride:
			_by_hand()
		var bolWas: bool = bolUseOverride
		bolUseOverride = true
		fltSteerOverride += fltSway
		super(fltDelta)
		bolUseOverride = bolWas
		return
	_help(fltDelta)
	bolUseOverride = true
	fltSteerOverride += _sway()
	super(fltDelta)
	bolUseOverride = false


## The player does it all.
func _by_hand() -> void:
	fltSteerOverride = own_lean()
	fltThrottleOverride = Input.get_action_strength("bike_throttle") if bolInputEnabled else 0.0
	fltBrakeOverride = own_brake()


## A rider who needs the toilet is not quite steady; standing or walking it does not show.
func _sway() -> float:
	return objNeeds.sway() if objNeeds != null and fltSpeed > 8.0 else 0.0


## Tyres hold what the road and their warmth leave, less when they are worn, and more or less by their kind.
func hold() -> float:
	return super() * (objNeeds.hold(fltSurface) if objNeeds != null else 1.0)


## On the paving of the bay beside the start, off the road.
func is_in_bay() -> bool:
	return _bolInBay


## In the bay and slow enough to have something done, which then holds the bike still.
func stands_in_bay() -> bool:
	return _bolInBay and absf(fltSpeed) < FLT_BAY_STANDS


## The racing line here, metres right of the middle; 0 for a bike.
func _shift() -> float:
	return objRoute.shift_at(fltAlong) if objRoute != null else 0.0


func is_helped() -> bool:
	return fltHelp > 0.001


## It rides by itself.
func is_auto() -> bool:
	return fltHelp > FLT_AUTO - 0.001


## The next setting for the F key: none, easy, auto, and round again. From one in between, the next one up.
static func next_help(fltNow: float) -> float:
	if fltNow > FLT_AUTO - 0.001:
		return 0.0
	return FLT_AUTO if fltNow > FLT_EASY - 0.001 else FLT_EASY


## Some of the lean for the bends, and the throttle shut and brakes on when it is too fast for what is
## coming: a little of both at a low fltHelp, most of the lean and all the braking from FLT_EASY. Above that it also
## works the throttle, more and more, once the player has set off. Auto does it all. On a straight, short of auto,
## nothing holds the bike back: it is as fast as without help until a bend comes near. Leaning moves the
## bike across the road, and it keeps the line it is left on (fltLine).
func _help(fltDelta: float) -> void:
	var bolAuto: bool = is_auto()
	var fltShare: float = pow(minf(fltHelp / FLT_EASY, 1.0), fltHelpCurve) # Of what easy does.
	var fltMore: float = clampf((fltHelp - FLT_EASY) / (FLT_AUTO - FLT_EASY), 0.0, 1.0) # From easy to auto.
	var fltOwn: float = own_lean()
	var fltOwnThrottle: float = Input.get_action_strength("bike_throttle") if bolInputEnabled else 0.0
	var fltOwnBrake: float = own_brake()
	var vc3Way: Vector3 = objRoute.at(fltAlong + 2.0) - objRoute.at(fltAlong)
	var vc2Way: Vector2 = Vector2(vc3Way.x, vc3Way.z).normalized()
	var vc2Facing: Vector2 = Vector2(forward().x, forward().z)
	var bolAstray: bool = absf(fltAcross) > 12.0 or vc2Way.dot(vc2Facing) < 0.5
	if bolAuto and objRoute.bolOpen and vc2Way.dot(vc2Facing) < (0.9 if _fltTurning != 0.0 else -0.2):
		_turn_round(vc2Way, vc2Facing)
		return
	_fltTurning = 0.0
	if bolAstray:
		fltLine = 0.0
		_bolEasing = false
	var bolBay: bool = not bolAuto and _uses_bay(fltOwn)
	if bolBay:
		fltLine = 0.0
		_bolEasing = false
	if not bolAuto and (bolAstray or bolBay or fltSpeed < 1.0): # Off somewhere, or turned round, or stopping: up to the player.
		_by_hand()
		return
	var fltPush: float = absf(fltOwn) if not bolAstray else 0.0
	var fltOut: float = vc2Way.cross(vc2Facing) * fltSpeed # How fast it crosses the road, m/s to the right.
	if bolAuto: # The player shifts the line and it follows, so it never runs off the road.
		if fltPush > 0.0 and not objRoute.bolOpen: # (On a free ride it chooses the next turning: FreeRide.)
			fltLine = clampf(fltLine + fltOwn * FLT_SHIFT * fltDelta, -_most_line(), _most_line())
	elif fltPush > 0.03:
		fltLine = clampf(fltAcross - _shift() + fltOut * FLT_LEAD, -_most_line(), _most_line())
	if bolAuto:
		ride_among(RoadRider.FLT_PACE, fltLine, fltDelta)
		if objRoute.bolOpen and absf(fltAcross - objRoute.aside(fltAlong, 0.0)) > 1.2 and fltSpeed < FLT_TURN_ROUND * 2.5: # Just turned round: back to the middle first.
			fltThrottleOverride = minf(fltThrottleOverride, RoadRider.throttle(self, FLT_TURN_ROUND * 1.2))
		fltBrakeOverride = maxf(fltBrakeOverride, fltOwnBrake)
		if fltOwnBrake > 0.0:
			fltThrottleOverride = 0.0
	else:
		var fltWanted: float = RoadRider.bend_speed(self, objRoute, fltLine) * lerpf(fltEasyPace, RoadRider.FLT_PACE, fltMore)
		var fltGiven: float = maxf(fltOwnThrottle, fltMore) if fltOwnBrake == 0.0 else fltOwnThrottle
		fltThrottleOverride = fltGiven * lerpf(1.0, RoadRider.throttle(self, fltWanted), fltShare)
		fltBrakeOverride = maxf(fltOwnBrake, RoadRider.brake(self, fltWanted) * fltShare)
		var fltHeld: float = RoadRider.steer(self, objRoute, fltLine, 0.8 * (1.0 - fltPush)) * lerpf(fltEasyLean, 1.0, fltMore) * fltShare
		fltSteerOverride = clampf(fltHeld * (1.0 - 0.4 * fltPush) + fltOwn * lerpf(1.0, 0.8, fltShare), -1.0, 1.0)
	if fltPush > 0.03:
		_bolEasing = true
	elif _bolEasing:
		_ease_straight(fltOut, fltShare)


## The player is riding into the bay or in it, where the help would bring the bike back to the road.
func _uses_bay(fltOwn: float) -> bool:
	if objNeeds == null or objRoute.objPit == null or fltSpeed > (FLT_LANE_SPEED if objRoute.objPit.is_lane() else FLT_BAY_SPEED):
		return false
	var fltInto: float = wrapf(fltAlong - objRoute.fltPit, -objRoute.length() * 0.5, objRoute.length() * 0.5)
	if fltInto < -FLT_BAY_FROM or fltInto > objRoute.objPit.fltLong:
		return false
	return fltAcross < -objRoute.objPit.edge(fltInto) + 0.5 or (fltOwn < -0.03 and fltInto < (objRoute.objPit.vc2Wall.x if objRoute.objPit.is_lane() else PitBay.FLT_LONG - PitBay.FLT_EASE))


## Rides by itself on this line, but round whoever is in the way, or behind them where there is no room.
func ride_among(fltPace: float, fltOnLine: float, fltDelta: float) -> void:
	if objStop != null and objStop.ride(self, fltPace, fltOnLine, fltDelta):
		_fltPass = 0.0
		return
	var vc2Plan: Vector2 = RaceTraffic.plan(self, fltOnLine)
	_fltPass = move_toward(_fltPass, vc2Plan.x, FLT_PASSING * fltDelta)
	RoadRider.ride(self, objRoute, fltPace, fltOnLine + _fltPass, vc2Plan.y, _fltPass != 0.0)


## How much of the slipstream of the others it is in, 0 to 1: the best there is, not all of them together.
func _tow_here() -> float:
	var fltBest: float = 0.0
	if bolCrashed:
		return fltBest
	for nodOther: RoadBike in arrOthers:
		var fltAhead: float = ahead(nodOther)
		if fltAhead <= 0.5 or fltAhead > VC2_TOW_LONG.y or nodOther.bolCrashed or nodOther.fltSpeed < (FLT_TOW_FROM if not bolSkates else FLT_TOW_FROM_SKATES):
			continue
		var fltAside: float = absf(fltAcross - nodOther.fltAcross) - nodOther.fltWider
		fltBest = maxf(fltBest, (1.0 - smoothstep(VC2_TOW_LONG.x, VC2_TOW_LONG.y, fltAhead)) * (1.0 - smoothstep(VC2_TOW_WIDE.x, VC2_TOW_WIDE.y, fltAside)))
	return fltBest


## Less air to push aside behind another rider: more speed, and less to slow it down as well.
func _drive(fltDelta: float) -> void:
	if _bolServed:
		fltSpeed = 0.0
		return
	if objNeeds != null and objNeeds.is_empty(): # What is left in the pipes.
		fltThrottle *= clampf((RideNeeds.FLT_CRAWL + 0.3 - fltSpeed) * 0.7, 0.0, 1.0)
	super(fltDelta)
	_feel_tow(fltDelta)


func _skate(fltDelta: float) -> void:
	super(fltDelta)
	if not bolCrashed:
		_feel_tow(fltDelta)


func _feel_tow(fltDelta: float) -> void:
	fltTow = move_toward(fltTow, fltTowMost * _tow_here(), fltTowMost / FLT_TOW_TIME * fltDelta) if fltTowMost > 0.0 else 0.0
	if fltTow > 0.0 and fltSpeed > 0.0:
		fltSpeed += fltTow * air_drag() * fltSpeed * fltSpeed * fltDelta


## No bend, braking or slower stretch for the next moments: the place to use a slipstream.
func is_flat_out() -> bool:
	var fltNow: float = objRoute.speed_at(fltAlong)
	for intLook: int in INT_TOW_AHEAD + 1:
		var fltPlace: float = fltAlong + fltSpeed * float(intLook)
		if fltSpeed * fltSpeed * absf(objRoute.bend_at(fltPlace)) > FLT_TOW_SIDEWAYS or objRoute.speed_at(fltPlace) < fltNow * FLT_TOW_DROP:
			return false
	return true


## How much faster than racing speed the slipstream lets it go here (1: no faster).
func tow_pace() -> float:
	return pow(1.0 - fltTow, -1.0 / 3.0) if fltTow > 0.01 and is_flat_out() else 1.0


## By itself, with the way ahead behind it: slowly round, towards the side with more room.
func _turn_round(vc2Way: Vector2, vc2Facing: Vector2) -> void:
	if _fltTurning == 0.0:
		_fltTurning = signf(fltAcross) if absf(fltAcross) > 1.0 else signf(vc2Facing.cross(vc2Way))
		_fltTurning = 1.0 if _fltTurning == 0.0 else _fltTurning
	fltLine = 0.0
	_bolEasing = false
	fltSteerOverride = _fltTurning
	fltThrottleOverride = RoadRider.throttle(self, FLT_TURN_ROUND)
	fltBrakeOverride = RoadRider.brake(self, FLT_TURN_ROUND)


## The line is wherever the bike ends up once it has straightened, not one it must swing back to: that
## took as hard a lean the other way. With little help (fltShare) it does little of that.
func _ease_straight(fltOut: float, fltShare: float) -> void:
	var fltRoom: float = maxf((objRoute.aside(fltAlong, _most_line() * signf(fltOut) - _shift()) - fltAcross) * signf(fltOut), 0.0) # (Less by an island.)
	var fltTime: float = clampf(fltRoom / maxf(absf(fltOut), 0.01), FLT_STRAIGHTEN_LEAST, FLT_STRAIGHTEN)
	fltLine = clampf(fltAcross - _shift() + fltOut * fltTime, -_most_line(), _most_line())
	_bolEasing = absf(fltOut) > 0.12
	var fltPull: float = fltSpeed * fltSpeed * objRoute.bend_at(fltAlong + fltSpeed * 0.2) - fltOut / fltTime
	var fltWanted: float = atan(fltPull / FLT_GRAVITY)
	fltSteerOverride = clampf(steer_for(fltWanted, 0.8), -1.0, 1.0) * fltShare


## Held at the start, the throttle can still be heard.
func _pose(fltDelta: float) -> void:
	super(fltDelta)
	if bolHeld:
		fltRevs = lerpf(0.12, 0.75, fltThrottle)
	_show_rider()


func step(fltDelta: float) -> void:
	if bolHeld:
		return
	var vc3Before: Vector3 = nodTerrain.to_world(global_position)
	_objSides.find(vc3Before, _objSpot)
	fltCamber = _feel_bank_tilt()
	super(fltDelta)
	_feel_gravel(fltDelta)
	_look_after(fltDelta)
	fltClock += fltDelta
	bolWetLap = bolWetLap or fltSurface < FLT_WET_LAP
	if not bolCrashed and absf(fltSpeed) > FLT_MOVING:
		fltLapHelp = maxf(fltLapHelp, fltHelp)
	var vc3At: Vector3 = nodTerrain.to_world(global_position)
	_fltSinceClip += fltDelta
	if not bolCrashed:
		_feel_posts(vc3Before, vc3At)
	var fltNow: float = _nearest(vc3At, fltAlong)
	_fltLostWait -= fltDelta
	if absf(fltAcross) > FLT_LOST and _fltLostWait <= 0.0 and not objRoute.bolOpen:
		_fltLostWait = 1.0
		fltNow = _nearest(vc3At, _search(vc3At))
	fltAlong = objRoute.keep_on(fltNow)
	fltAcross = _across(vc3At, fltAlong)
	if bolEvent and _has_cut(fltDelta):
		fltAlong = _fltOffAlong
		if not bolCrashed: # (After a crash _back_on() goes there.)
			fltAcross = objRoute.aside(fltAlong, 0.0)
			place(_on_route(fltAlong), fltRestartSpeed)
			put_back.emit()
	if not objRoute.bolOpen:
		_count_lap()
	var fltWater: float = (nodTerrain.settings as IslandSettings).water_level(vc3At.x, vc3At.z)
	if vc3At.y < fltWater - 0.4:
		crash("in the sea" if fltWater <= nodTerrain.settings.sea_level + nodTerrain.settings.tide else "in the water")
	_fltCornerWait -= fltDelta
	if _fltCornerWait <= 0.0:
		_fltCornerWait = 0.1
		_look_ahead()
	moved.emit()


## Uses fuel and tyres, and has done in the bay what is wanted.
func _look_after(fltDelta: float) -> void:
	_bolServed = false
	_bolInBay = objNeeds != null and objRoute.objPit != null and not bolCrashed and objRoute.objPit.is_in(_objSpot)
	if objNeeds == null:
		return
	if not stands_in_bay():
		if not _bolInBay:
			objNeeds.leave()
		if not bolCrashed:
			var fltCornering: float = side_pull() / maxf(tyre_grip() * hold(), 0.1)
			objNeeds.ride(absf(fltSpeed) * fltDelta, fltThrottle, maxf(fltCornering, fltBrake), fltSurface, fltDelta)
		return
	var bolTyres: bool = intPitJob == RideNeeds.Job.ROAD_TYRES or intPitJob == RideNeeds.Job.WET_TYRES
	if objNeeds.serve(intPitJob, fltDelta) and bolTyres:
		fltTyreHeat = 0.0
	_bolServed = objNeeds.intDoing >= 0 or objNeeds.is_away()


## More than FLT_CUT further round the route, or back, than it has ridden since it was last on it?
func _has_cut(fltDelta: float) -> bool:
	_fltOffRidden += absf(fltSpeed) * fltDelta
	var fltLap: float = objRoute.length()
	if absf(wrapf(fltAlong - _fltOffAlong, -fltLap * 0.5, fltLap * 0.5)) - _fltOffRidden > FLT_CUT:
		return true
	if absf(fltAcross) < FLT_ON_ROUTE and not bolCrashed:
		_fltOffAlong = fltAlong
		_fltOffRidden = 0.0
	return false


## Adds this step to the lap, and starts the next one at the line.
func _count_lap() -> void:
	var fltLap: float = objRoute.length()
	var fltWent: float = wrapf(fltAlong - _fltWasAlong, -fltLap * 0.5, fltLap * 0.5)
	_fltWasAlong = fltAlong
	fltRound += fltWent
	if bolEvent:
		pass # It can't have cut, and riding back only takes away.
	elif absf(fltWent) > FLT_CUT:
		fltRound = fltAlong
		intLap = 0
	elif fltRound < (0.0 if intLap == 0 else -fltLap * 0.5): # Back over the line without a time, or far round the wrong way.
		fltRound += fltLap
		intLap = 0
	if fltRound < fltLap:
		return
	fltRound -= fltLap
	lapped.emit(fltClock)
	fltClock = 0.0
	bolWetLap = fltSurface < FLT_WET_LAP
	fltLapHelp = 0.0
	intJumps = 0
	intLap = maxi(intLap, 1) + 1


## How much the coming corners need the camera in close: how far a rider at racing speed leans in
## each, counting for less the more seconds away it is.
func _look_ahead() -> void:
	_fltCorner = 0.0
	for intLook: int in 8:
		var fltAway: float = float(intLook) * 0.4 # seconds
		var fltPlace: float = fltAlong + maxf(fltSpeed, 8.0) * fltAway
		var fltRacing: float = objRoute.speed_at(fltPlace)
		var fltLeaning: float = atan(fltRacing * fltRacing * absf(objRoute.bend_at(fltPlace)) / FLT_GRAVITY) / deg_to_rad(45.0)
		_fltCorner = maxf(_fltCorner, clampf(fltLeaning, 0.0, 1.0) * (1.0 - smoothstep(1.2, 3.2, fltAway)))


# ---------------------------------------------------------------- what the controller asks

## The tarmac follows the route's smooth line; beside it is the land.
func _height(fltX: float, fltZ: float) -> float:
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var vc3At: Vector3 = Vector3(fltX + vc2Origin.x, 0.0, fltZ + vc2Origin.y)
	var objJunction: RoadJunction = _objNet.junction_near(vc3At.x, vc3At.z) if _objNet != null else null
	if objJunction != null and objJunction.on_island(vc3At.x, vc3At.z):
		return objJunction.vc3At.y + RoadSides.FLT_PATH_HIGH
	if objJunction != null and objJunction.is_over(vc3At.x, vc3At.z):
		return objJunction.height(vc3At.x, vc3At.z, (nodTerrain.settings as IslandSettings).ride_height(vc3At.x, vc3At.z))
	if objRoute != null and objRoute.bolOpen:
		return _height_by_road(vc3At)
	if objRoute != null and absf(fltAcross) < FLT_LOST:
		var fltHere: float = _nearest(vc3At, fltAlong)
		var fltOn: float = _on_reserve(vc3At)
		if fltOn > 0.0: # Up the kerb of the grass in the middle.
			return objRoute.at(fltHere).y + RoadSides.FLT_PATH_HIGH * clampf(fltOn / 0.15, 0.0, 1.0)
		var fltOff: float = _off_tarmac(vc3At, fltHere)
		if fltOff > 0.0 and _is_on_bridge(fltOff): # The strip as far as its walls: the land is far below.
			return objRoute.at(fltHere).y + _rise(vc3At)
		if fltOff < maxf(1.0, _path_beside(vc3At)):
			var fltRoad: float = objRoute.at(fltHere).y + _rise(vc3At)
			var fltPath: float = _path_beside(vc3At)
			if fltPath > 0.0 and fltOff > 0.0: # Up a kerb and along the path.
				return fltRoad + RoadSides.FLT_PATH_HIGH * clampf(fltOff / 0.15, 0.0, 1.0)
			return fltRoad if fltOff <= 0.0 else lerpf(fltRoad, (nodTerrain.settings as IslandSettings).ride_height(vc3At.x, vc3At.z), fltOff)
	return (nodTerrain.settings as IslandSettings).ride_height(vc3At.x, vc3At.z)


## On a free ride it goes by the road that is there, not by the way ahead.
func _height_by_road(vc3At: Vector3) -> float:
	var fltLand: float = (nodTerrain.settings as IslandSettings).ride_height(vc3At.x, vc3At.z)
	if _objSpot.intRoad < 0:
		return fltLand
	var objRoad: RoadLine = _objNet.arrRoads[_objSpot.intRoad]
	var fltAhead: float = (Vector2(vc3At.x, vc3At.z) - _objSpot.vc2Middle).dot(_objSpot.vc2Right.orthogonal())
	var fltHere: float = _objSpot.fltAlong + fltAhead
	if fltHere < -1.0 or fltHere > objRoad.length() + 1.0: # Past where the road stops.
		return fltLand
	var fltOff: float = _off_paved(objRoad, _objSpot.across(vc3At.x, vc3At.z), fltHere)
	var fltPath: float = _path_beside(vc3At)
	if fltOff > 0.0 and _is_on_bridge(fltOff):
		return objRoad.smooth(fltHere).y
	if fltOff >= maxf(1.0, fltPath):
		return fltLand
	var fltRoad: float = objRoad.smooth(fltHere).y + _rise(vc3At)
	var fltOn: float = _on_reserve(vc3At)
	if fltOn > 0.0:
		return fltRoad + RoadSides.FLT_PATH_HIGH * clampf(fltOn / 0.15, 0.0, 1.0)
	if fltPath > 0.0 and fltOff > 0.0:
		return fltRoad + RoadSides.FLT_PATH_HIGH * clampf(fltOff / 0.15, 0.0, 1.0)
	return fltRoad if fltOff <= 0.0 else lerpf(fltRoad, fltLand, fltOff)


## So far beyond the edge of a banked bend it no longer helps the bike round (m).
const FLT_BANK_ENDS: float = 1.5


## In a banked bend: how much higher than its middle the road is at this place in the world, near the bike (m).
func _rise(vc3At: Vector3) -> float:
	if _objSpot.intRoad < 0 or _objNet.arrRoads[_objSpot.intRoad].fltBank.is_empty():
		return 0.0
	var fltAhead: float = (Vector2(vc3At.x, vc3At.z) - _objSpot.vc2Middle).dot(_objSpot.vc2Right.orthogonal())
	return _objNet.arrRoads[_objSpot.intRoad].rise(_objSpot.across(vc3At.x, vc3At.z), _objSpot.fltAlong + fltAhead)


## How high the road is beside this place near the bike, given as the bike's own places are.
func _road_height(vc3Here: Vector3) -> float:
	return _objSpot.fltRoadHeight + _rise(nodTerrain.to_world(vc3Here))


## How the road under it tilts.
func _feel_bank_tilt() -> float:
	if not bolGrounded or bolCrashed or _objSpot.intRoad < 0:
		return 0.0
	var objRoad: RoadLine = _objNet.arrRoads[_objSpot.intRoad]
	var vc3Here: Vector3 = nodTerrain.to_world(global_position)
	if objRoad.fltBank.is_empty():
		return 0.0
	# (All of it on the kerbs too, or a bike that cuts in would lose its grip at once.)
	var fltShare: float = 1.0 - clampf(_off_paved(objRoad, _objSpot.across(vc3Here.x, vc3Here.z), _objSpot.fltAlong) / FLT_BANK_ENDS, 0.0, 1.0)
	var vc2Along: Vector2 = _objSpot.vc2Right.orthogonal()
	return atan(objRoad.bank(_objSpot.fltAlong) * fltShare * (forward().x * vc2Along.x + forward().z * vc2Along.y))


## Is a place this far off the tarmac still on a bridge that the bike is on?
func _is_on_bridge(fltOff: float) -> bool:
	return _objSpot.intRoad >= 0 and fltOff < RoadSides.FLT_PARAPET + 0.1 and _objNet.arrRoads[_objSpot.intRoad].on_bridge(_objSpot.fltAlong, 1.0)


## How far beyond the edge of the tarmac a place near this one on the route is; below 0 it is on it (m).
func _off_tarmac(vc3At: Vector3, fltHere: float) -> float:
	# (The road knows best: it may be wider than usual, or the route keep to one side of it.)
	if _objSpot.intRoad >= 0 and (objRoute.bolOpen or objRoute.uses(_objSpot.intRoad)):
		return _off_paved(_objNet.arrRoads[_objSpot.intRoad], _objSpot.across(vc3At.x, vc3At.z), _objSpot.fltAlong)
	return absf(_across(vc3At, fltHere)) - RoadNet.FLT_HALF_WIDTH


## How far beyond the tarmac of a road, or beyond the bay to stop in or the kerb of a racetrack beside it, somebody this far across it is; below 0 is on it (m).
static func _off_paved(objRoad: RoadLine, fltAcrossRoad: float, fltAlongRoad: float) -> float:
	return absf(fltAcrossRoad) - objRoad.half(fltAlongRoad) - maxf(objRoad.pit(signf(fltAcrossRoad), fltAlongRoad), objRoad.kerb(signf(fltAcrossRoad), fltAlongRoad))


## How far in from the edge of the kerbed grass in the middle of a dual carriageway a place near this one is, or 0 if it
## isn't on it (m).
func _on_reserve(vc3At: Vector3) -> float:
	if _objSpot.intRoad < 0:
		return 0.0
	var objRoad: RoadLine = _objNet.arrRoads[_objSpot.intRoad]
	if objRoad.vc2Reserves.is_empty():
		return 0.0
	var fltAhead: float = (Vector2(vc3At.x, vc3At.z) - _objSpot.vc2Middle).dot(_objSpot.vc2Right.orthogonal())
	return maxf(objRoad.reserve(_objSpot.fltAlong + fltAhead) - absf(_objSpot.across(vc3At.x, vc3At.z)), 0.0)


## Gravel beside the road, and the paving round the middle of a roundabout.
func _feel_gravel(fltDelta: float) -> void:
	bolOnGravel = false
	if bolCrashed or not bolGrounded or _objSpot.intRoad < 0:
		return
	var vc3At: Vector3 = nodTerrain.to_world(global_position)
	var objJunction: RoadJunction = _objNet.junction_near(vc3At.x, vc3At.z)
	if objJunction != null and objJunction.surface(vc3At.x, vc3At.z) != RoadJunction.Surface.NONE:
		if objJunction.surface(vc3At.x, vc3At.z) == RoadJunction.Surface.PAVING:
			fltSpeed = move_toward(fltSpeed, minf(fltSpeed, 4.0), FLT_GRAVEL_DRAG * fltDelta)
		return
	var fltAcrossNow: float = _objSpot.across(vc3At.x, vc3At.z)
	var objRoad: RoadLine = _objNet.arrRoads[_objSpot.intRoad]
	var fltOff: float = absf(fltAcrossNow) - objRoad.half(_objSpot.fltAlong)
	if fltOff > objRoad.kerb(signf(fltAcrossNow), _objSpot.fltAlong) and fltOff < objRoad.gravel(signf(fltAcrossNow), _objSpot.fltAlong):
		bolOnGravel = true
		fltSpeed = move_toward(fltSpeed, minf(fltSpeed, 4.0), FLT_GRAVEL_DRAG * fltDelta)


## How wide the path is on the side of the road this place is on, or 0 without one.
func _path_beside(vc3At: Vector3) -> float:
	if _objSides == null or _objSpot.intRoad < 0:
		return 0.0
	var objPath: RoadSides.Run = _objSides.part_at(_objSpot, 1.0 if _objSpot.across(vc3At.x, vc3At.z) >= 0.0 else -1.0, RoadSides.Part.PATH)
	return objPath.fltWide if objPath != null else 0.0


## The hedges and walls are not in the physics world; the roads know where they are.
func _wall_at(vc3From: Vector3, vc3To: Vector3) -> Vector3:
	var vc3World: Vector3 = nodTerrain.to_world(vc3To)
	var objJunction: RoadJunction = _objNet.junction_near(vc3World.x, vc3World.z)
	if objJunction != null:
		var vc2Back: Vector2 = objJunction.hit(nodTerrain.to_world(vc3From), vc3World, vc3From.y - objJunction.vc3At.y)
		if vc2Back != Vector2.ZERO:
			return Vector3(vc2Back.x, 0.0, vc2Back.y)
	var vc2Out: Vector2 = _objSides.hit(_objSpot, nodTerrain.to_world(vc3From), nodTerrain.to_world(vc3To), vc3From.y - _road_height(vc3From))
	return Vector3(vc2Out.x, 0.0, vc2Out.y)


## Grass banks are ridden, not hit.
func _bank_at(vc3From: Vector3, vc3To: Vector3) -> Vector3:
	return _objSides.climb(_objSpot, nodTerrain.to_world(vc3To), vc3From.y - _road_height(vc3From))


## Marker posts: a slight clip of one costs a little speed; hitting it squarely, or a second one
## within a second, is a crash.
func _feel_posts(vc3Before: Vector3, vc3Now: Vector3) -> void:
	if _objSpot.intRoad < 0 or vc3Now.y - _objSpot.fltRoadHeight > 0.95:
		return
	var fltAcrossNow: float = _objSpot.across(vc3Now.x, vc3Now.z)
	var fltSide: float = signf(fltAcrossNow)
	var fltEdge: float = _objNet.arrRoads[_objSpot.intRoad].edge(fltSide, _objSpot.fltAlong)
	if absf(fltAcrossNow) < fltEdge - fltWider:
		return
	var objPosts: RoadSides.Run = _objSides.part_at(_objSpot, fltSide, RoadSides.Part.POSTS)
	if objPosts == null:
		return
	# How far along the road it went in this step, and whether a post was in between.
	var vc2Way: Vector2 = _objSpot.vc2Right.orthogonal()
	var fltWent: float = Vector2(vc3Now.x - vc3Before.x, vc3Now.z - vc3Before.z).dot(vc2Way)
	var intPost: int = ceili(minf(_objSpot.fltAlong, _objSpot.fltAlong + fltWent) / RoadSides.FLT_POST_EVERY - 0.5)
	var fltPost: float = RoadSides.post_place(intPost)
	if fltPost >= maxf(_objSpot.fltAlong, _objSpot.fltAlong + fltWent) or fltPost < objPosts.fltFrom or fltPost > objPosts.fltTo:
		return
	var fltMiss: float = absf(absf(fltAcrossNow) - fltEdge - objPosts.fltOut - objPosts.fltWide * 0.5)
	if fltMiss > FLT_CLIP + fltWider or (nodSides != null and nodSides.is_down(_objSpot.intRoad, fltSide, intPost)):
		return
	if nodSides != null:
		nodSides.knock_over(_objSpot.intRoad, fltSide, intPost, forward())
	var bolSquare: bool = fltMiss < FLT_SQUARE_ON + fltWider * 0.5
	if bolSquare or _fltSinceClip < FLT_CLIP_AGAIN:
		crash("hit a post" if bolSquare else "hit two posts")
		return
	_fltSinceClip = 0.0
	fltSpeed *= FLT_CLIP_SPEED
	clipped.emit()


func _grip_at(fltX: float, fltZ: float) -> float:
	var vc2World: Vector2 = Vector2(fltX, fltZ) + nodTerrain.get_origin()
	if bolOnGravel:
		return FLT_GRAVEL
	var vc3World: Vector3 = Vector3(vc2World.x, 0.0, vc2World.y)
	var objHere: RoadJunction = _objNet.junction_near(vc2World.x, vc2World.y)
	var fltOn: float = 1.0 if objHere != null and objHere.on_reserve(vc2World.x, vc2World.y) else _on_reserve(vc3World)
	if fltOn > 0.0:
		return lerpf(1.0, FLT_GRASS, minf(fltOn, 1.0))
	var fltOff: float = RoadNet.FLT_HALF_WIDTH + _off_tarmac(vc3World, fltAlong)
	if fltOff > RoadNet.FLT_HALF_WIDTH and fltOff < RoadNet.FLT_HALF_WIDTH + _path_beside(nodTerrain.to_world(global_position)):
		return 1.0
	if fltOff > RoadNet.FLT_HALF_WIDTH: # Perhaps it is on another road.
		if objHere != null and objHere.surface(vc2World.x, vc2World.y) != RoadJunction.Surface.NONE:
			return FLT_GRAVEL if objHere.surface(vc2World.x, vc2World.y) == RoadJunction.Surface.PAVING else 1.0
		if _objSpot.intRoad < 0 or not objRoute.uses(_objSpot.intRoad):
			fltOff = minf(fltOff, _objNet.objGround.distance(vc2World.x, vc2World.y))
	return lerpf(1.0, FLT_GRASS, clampf(fltOff - RoadNet.FLT_HALF_WIDTH, 0.0, 1.0))


func _back_on(vc3Crashed: Vector3) -> Transform3D:
	var vc3At: Vector3 = nodTerrain.to_world(vc3Crashed)
	if objRoute.bolOpen and cbLost.is_valid() and absf(_across(vc3At, _nearest(vc3At, fltAlong))) > FLT_FAR_OFF:
		cbLost.call(vc3At)
	if not objRoute.bolOpen and absf(_across(vc3At, _nearest(vc3At, fltAlong))) > FLT_LOST:
		fltAlong = _search(vc3At) if not bolEvent else _fltOffAlong
		vc3At = objRoute.at(fltAlong)
	fltAlong = objRoute.keep_on(_nearest(vc3At, fltAlong))
	if objRoute.bolDeadEnd: # (It gets going again at some speed.)
		fltAlong = minf(fltAlong, maxf(objRoute.length() - 40.0, 0.0))
	var fltFree: float = _free_line()
	fltAcross = objRoute.aside(fltAlong, fltFree)
	return _on_route(fltAlong, fltFree)


## Where across the road nobody is, a little further back if need be, to get back on there. To one side if somebody is coming.
func _free_line() -> float:
	if arrOthers.is_empty():
		return 0.0
	var fltFrom: float = fltAlong
	for intBack: int in arrOthers.size() + 1:
		fltAlong = objRoute.keep_on(fltFrom - float(intBack) * (VC2_FREE.x + fltLonger))
		for fltTry: float in [-1.8, 1.8] if _is_coming() else [0.0, -1.8, 1.8]:
			var bolFree: bool = true
			for nodOther: RoadBike in arrOthers:
				if absf(ahead(nodOther)) < VC2_FREE.x + (fltLonger + nodOther.fltLonger) * 0.5 and absf(nodOther.fltAcross - objRoute.aside(fltAlong, fltTry)) < VC2_FREE.y + fltWider + nodOther.fltWider:
					bolFree = false
			if bolFree:
				return fltTry
	return 0.0


func _is_coming() -> bool:
	for nodOther: RoadBike in arrOthers:
		if ahead(nodOther) < 0.0 and ahead(nodOther) > -FLT_COMING and not nodOther.bolCrashed:
			return true
	return false


## How far ahead of this one another is along the route, or below 0 behind (m).
func ahead(nodOther: RoadBike) -> float:
	var fltLap: float = objRoute.length()
	return wrapf(nodOther.fltAlong - fltAlong, -fltLap * 0.5, fltLap * 0.5)


# ---------------------------------------------------------------- where it is on the route

func _on_route(fltPlace: float, fltOnLine: float = 0.0) -> Transform3D:
	var vc3At: Vector3 = objRoute.beside(fltPlace, fltOnLine)
	var vc3Way: Vector3 = objRoute.at(fltPlace + 2.0) - objRoute.at(fltPlace)
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	return Transform3D(Basis.looking_at(Vector3(vc3Way.x, 0.0, vc3Way.z)), vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y))


## The place on the route nearest to this spot, starting from a guess not far from it.
func _nearest(vc3At: Vector3, fltGuess: float) -> float:
	var fltPlace: float = fltGuess
	for intTry: int in 4:
		var vc3Middle: Vector3 = objRoute.at(fltPlace)
		var vc3Way: Vector3 = objRoute.at(fltPlace + 1.0) - vc3Middle
		var fltMore: float = clampf((vc3At.x - vc3Middle.x) * vc3Way.x + (vc3At.z - vc3Middle.z) * vc3Way.z, -20.0, 20.0)
		fltPlace += fltMore
		if absf(fltMore) < 0.05:
			break
	return fltPlace


## Metres to the right of the middle of the route, at this place on it.
func _across(vc3At: Vector3, fltPlace: float) -> float:
	var vc3Middle: Vector3 = objRoute.at(fltPlace)
	var vc3Way: Vector3 = objRoute.at(fltPlace + 1.0) - vc3Middle
	return ((vc3At.z - vc3Middle.z) * vc3Way.x - (vc3At.x - vc3Middle.x) * vc3Way.z) / maxf(Vector2(vc3Way.x, vc3Way.z).length(), 0.01)


func _search(vc3At: Vector3) -> float:
	var fltBest: float = INF
	var intBest: int = 0
	for intPoint: int in range(0, objRoute.vc3Points.size(), INT_SKIP):
		var vc3Point: Vector3 = objRoute.vc3Points[intPoint]
		var fltFar: float = Vector2(vc3Point.x - vc3At.x, vc3Point.z - vc3At.z).length_squared()
		if fltFar < fltBest:
			fltBest = fltFar
			intBest = intPoint
	return float(intBest) * RoadRoute.FLT_STEP
