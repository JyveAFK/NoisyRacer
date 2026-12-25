class_name RoadRider
extends RefCounted
## The automatic rider: aims at the road a moment ahead and keeps to the route's racing speed. It
## rides the bike for the auto ride and the checks, and lends a hand in easy mode.
##
## Drop it in: nothing to add. Call ride() before each step of a RoadBike with bolUseOverride on, or
## ask for the parts: steer(), throttle() and brake().

const FLT_PACE: float = 0.92


## Sets the bike's overrides for a rider doing it all, fltLine metres right of the middle. fltPace is
## the share of racing speed.
static func ride(nodBike: RoadBike, objRoute: RoadRoute, fltPace: float = FLT_PACE, fltLine: float = 0.0) -> void:
	var fltWanted: float = speed(nodBike, objRoute, fltLine) * fltPace
	nodBike.fltSteerOverride = steer(nodBike, objRoute, fltLine)
	nodBike.fltThrottleOverride = throttle(nodBike, fltWanted)
	nodBike.fltBrakeOverride = brake(nodBike, fltWanted)


## How far to lean (-1 to 1) to be fltLine metres right of the middle a moment from now. fltFirm is how
## firmly the lean there already is gets corrected.
static func steer(nodBike: RoadBike, objRoute: RoadRoute, fltLine: float = 0.0, fltFirm: float = 0.8) -> float:
	var fltAim: float = nodBike.fltAlong + 7.0 + nodBike.fltSpeed * 0.45
	var vc3Aim: Vector3 = objRoute.at(fltAim)
	if fltLine != 0.0:
		var vc3Road: Vector3 = objRoute.at(fltAim + 1.0) - vc3Aim
		vc3Aim += Vector3(-vc3Road.z, 0.0, vc3Road.x).normalized() * fltLine
	var vc3To: Vector3 = vc3Aim - nodBike.nodTerrain.to_world(nodBike.global_position)
	var vc3Way: Vector3 = nodBike.forward()
	var fltRight: float = vc3To.z * vc3Way.x - vc3To.x * vc3Way.z
	var fltBend: float = 2.0 * fltRight / maxf(vc3To.x * vc3To.x + vc3To.z * vc3To.z, 1.0)
	var fltLean: float = atan(nodBike.fltSpeed * nodBike.fltSpeed * fltBend / MotorbikeController.FLT_GRAVITY)
	return clampf(fltLean / deg_to_rad(nodBike.fltMaxLeanDeg) + (fltLean - nodBike.fltLean) * fltFirm, -1.0, 1.0)


## Racing speed a moment from now on that line: the inside of a bend is tighter than its middle.
static func speed(nodBike: RoadBike, objRoute: RoadRoute, fltLine: float = 0.0) -> float:
	var fltPlace: float = nodBike.fltAlong + nodBike.fltSpeed * 0.25
	return objRoute.speed_at(fltPlace) * sqrt(clampf(1.0 - fltLine * objRoute.bend_at(fltPlace), 0.6, 1.0))


static func throttle(nodBike: RoadBike, fltWanted: float) -> float:
	return clampf((fltWanted - nodBike.fltSpeed) * 0.6 + 0.3, 0.0, 1.0)


static func brake(nodBike: RoadBike, fltWanted: float) -> float:
	return clampf((nodBike.fltSpeed - fltWanted) * 0.5, 0.0, 1.0)
