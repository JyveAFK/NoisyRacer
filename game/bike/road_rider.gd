class_name RoadRider
extends RefCounted
## The automatic rider: aims at the road a moment ahead and keeps to the route's racing speed. It
## rides the bike for the auto ride and the checks, and lends a hand with the riding help.
##
## Drop it in: nothing to add. Call ride() before each step of a RoadBike with bolUseOverride on, or
## ask for the parts: steer(), throttle() and brake().

const FLT_PACE: float = 0.92
## The bike answers the bars about this late (s), so it steers from where it will be by then. Without this a
## swerve at top speed turns into a weave that grows until it leaves the road.
const FLT_ANSWER: float = 0.3
## It aims this far down the road (m), and further the faster it goes. The further, the more it cuts the inside of tight bends,
## and something as wide as a car has no room for that.
const FLT_AIM: float = 7.0
const FLT_AIM_CAR: float = 4.0
## Well off its line, it comes back with at most this much sideways pull on top of what the bend takes (m/s2),
## not with full lean one way and then the other.
const FLT_BACK: float = 6.0


## Sets the bike's overrides for a rider doing it all, fltLine metres right of the middle (or of the racing line that a
## sidecar, a go-kart or a trolley has). fltPace is
## the share of racing speed, and fltMost holds it back further (m/s). bolRound: the line is not the usual one but round somebody (steer()).
static func ride(nodBike: RoadBike, objRoute: RoadRoute, fltPace: float = FLT_PACE, fltLine: float = 0.0, fltMost: float = INF, bolRound: bool = false) -> void:
	var fltWanted: float = minf(speed(nodBike, objRoute, fltLine) * fltPace, fltMost)
	nodBike.fltSteerOverride = steer(nodBike, objRoute, fltLine, 0.8, bolRound)
	nodBike.fltThrottleOverride = throttle(nodBike, fltWanted)
	if nodBike.bolSkates: # Rolling faster than they could have pushed is no reason to brake: only what is coming is.
		fltWanted = minf(bend_speed(nodBike, objRoute, fltLine) * fltPace, fltMost)
	nodBike.fltBrakeOverride = brake(nodBike, fltWanted)


## How far to lean (-1 to 1) to be fltLine metres right of the middle a moment from now, or as near as
## islands leave room for. fltFirm is how
## firmly the lean there already is gets corrected. bolRound is for a line that moves to stay clear of somebody: it goes by where
## that will be, not by how far off it is now, which in a bend would let it drift back towards them.
static func steer(nodBike: RoadBike, objRoute: RoadRoute, fltLine: float = 0.0, fltFirm: float = 0.8, bolRound: bool = false) -> float:
	var fltAhead: float = (FLT_AIM if nodBike.fltLonger == 0.0 else FLT_AIM_CAR) + nodBike.fltSpeed * 0.45
	var fltAim: float = nodBike.fltAlong + fltAhead
	var fltOff: float = nodBike.fltAcross - objRoute.aside(nodBike.fltAlong, fltLine)
	if bolRound and absf(nodBike.fltAcross - objRoute.aside(fltAim, fltLine)) < absf(fltOff):
		fltOff = nodBike.fltAcross - objRoute.aside(fltAim, fltLine)
	var fltMost: float = FLT_BACK * fltAhead * fltAhead * 0.5 / maxf(nodBike.fltSpeed * nodBike.fltSpeed, 1.0)
	var vc3Along: Vector3 = objRoute.at(fltAim + 1.0) - objRoute.at(fltAim - 1.0)
	var vc3Aim: Vector3 = objRoute.beside(fltAim, fltLine) + Vector3(-vc3Along.z, 0.0, vc3Along.x).normalized() * (fltOff - clampf(fltOff, -fltMost, fltMost))
	var fltGoes: float = nodBike.fltSpeed * FLT_ANSWER
	var fltTurns: float = nodBike.bend() * fltGoes
	var vc3Soon: Vector3 = nodBike.nodTerrain.to_world(nodBike.global_position) + nodBike.forward().rotated(Vector3.UP, -fltTurns * 0.5) * fltGoes
	var vc3To: Vector3 = vc3Aim - vc3Soon
	var vc3Way: Vector3 = nodBike.forward().rotated(Vector3.UP, -fltTurns)
	var fltRight: float = vc3To.z * vc3Way.x - vc3To.x * vc3Way.z
	var fltBend: float = 2.0 * fltRight / maxf(vc3To.x * vc3To.x + vc3To.z * vc3To.z, 1.0)
	var fltLean: float = atan(nodBike.fltSpeed * nodBike.fltSpeed * fltBend / MotorbikeController.FLT_GRAVITY)
	return clampf(nodBike.steer_for(fltLean, fltFirm), -1.0, 1.0)


## Racing speed a moment from now on that line, for the grip the tyres have now (wet road, cold tyres): the inside of a bend is tighter than its middle. More in a slipstream.
static func speed(nodBike: RoadBike, objRoute: RoadRoute, fltLine: float = 0.0) -> float:
	var fltPlace: float = _soon(nodBike)
	return objRoute.speed_at(fltPlace, nodBike.hold()) * _on_line(objRoute, fltPlace, fltLine) * nodBike.tow_pace()


## The same, but only what the bends ahead allow: on a straight it is faster than any bike goes.
static func bend_speed(nodBike: RoadBike, objRoute: RoadRoute, fltLine: float = 0.0) -> float:
	var fltPlace: float = _soon(nodBike)
	return objRoute.bend_speed_at(fltPlace, nodBike.hold()) * _on_line(objRoute, fltPlace, fltLine)


static func _soon(nodBike: RoadBike) -> float:
	return nodBike.fltAlong + nodBike.fltSpeed * 0.25


## The share of the speed in the middle of the road (or on the racing line) that this line takes.
static func _on_line(objRoute: RoadRoute, fltPlace: float, fltLine: float) -> float:
	return sqrt(clampf(1.0 - (objRoute.aside(fltPlace, fltLine) - objRoute.shift_at(fltPlace)) * objRoute.bend_at(fltPlace), 0.6, 1.0))


static func throttle(nodBike: RoadBike, fltWanted: float) -> float:
	if nodBike.bolSkates: # Pushes and rests, never half of each.
		if not nodBike.objLegs.should_push(nodBike.fltSpeed, nodBike.fltSlope):
			return 0.0
		return 1.0 if nodBike.fltSpeed < fltWanted + (0.25 if nodBike.objLegs.fltEffort > 0.5 else -0.25) else 0.0
	return clampf((fltWanted - nodBike.fltSpeed) * 0.6 + 0.3, 0.0, 1.0)


static func brake(nodBike: RoadBike, fltWanted: float) -> float:
	return clampf((nodBike.fltSpeed - fltWanted) * 0.5, 0.0, 1.0)
