class_name RaceTraffic
extends RefCounted
## How a rider that rides by itself gets past the others in a race: round them on the side with room, on straights
## and under braking, and behind them in tight bends or where there is no room.
##
## Drop it in: nothing to add. RoadBike.ride_among() asks plan() before each step, for the rivals (RivalBike) and for the
## player's own bike on auto. Who the others are is RoadBike.arrOthers, set by RaceEvent.

## Metres between the middles of two bikes side by side; a sidecar's extra width comes on top.
const FLT_BESIDE: float = 1.5
## This near along the road they are beside each other (m), and this near one follows (m).
const FLT_LONG: float = 3.0
const FLT_FOLLOW: float = 5.5
## It starts to go round someone so many seconds before it would reach them, and this much sooner (m).
const FLT_SEEN: float = 3.0
const FLT_SEEN_MORE: float = 6.0
## A bend tighter than this (1 / m) is no place to pass, unless the other one is going slower than this share of what this
## one could.
const FLT_TIGHT: float = 0.012
const FLT_CRAWLING: float = 0.5
## It counts on braking this hard behind someone (m/s2).
const FLT_BRAKES: float = 7.0
## Further from the middle than this someone is off the road, and not in the way (m).
const FLT_OFF_ROAD: float = 7.0


## For a rider who would like this line (as RoadRider's): how far to the right of it to ride (m), and the most speed (m/s, or INF).
static func plan(nodBike: RoadBike, fltLine: float) -> Vector2:
	if nodBike.arrOthers.is_empty():
		return Vector2(0.0, INF)
	var objRoute: RoadRoute = nodBike.objRoute
	var fltAim: float = nodBike.fltAlong + 7.0 + nodBike.fltSpeed * 0.45 # (Where RoadRider.steer() looks.)
	var fltLeast: float = objRoute.aside(fltAim, -100.0)
	var fltRight: float = objRoute.aside(fltAim, 100.0)
	var fltOwn: float = objRoute.aside(fltAim, fltLine)
	var fltTo: float = fltOwn
	var fltMost: float = INF
	var bolTight: bool = absf(objRoute.bend_at(nodBike.fltAlong + nodBike.fltSpeed * 0.7)) > FLT_TIGHT
	var arrNear: Array[RoadBike] = nodBike.arrOthers.filter(func(nodOther: RoadBike) -> bool: return _is_near(nodBike, nodOther))
	arrNear.sort_custom(func(nodOne: RoadBike, nodTwo: RoadBike) -> bool: return nodBike.ahead(nodOne) > nodBike.ahead(nodTwo)) # The nearest has the last word.
	for nodOther: RoadBike in arrNear:
		var fltAhead: float = nodBike.ahead(nodOther)
		var fltClear: float = FLT_BESIDE + nodBike.fltWider + nodOther.fltWider
		var fltOff: float = nodBike.fltAcross - nodOther.fltAcross # This one is so far to the right of the other.
		var bolLeft: bool = nodOther.fltAcross - fltClear >= fltLeast
		var bolRight: bool = nodOther.fltAcross + fltClear <= fltRight
		var fltSide: float = 1.0 if fltOff > 0.0 else -1.0
		if fltAhead > FLT_LONG and absf(fltOff) < fltClear * 0.6: # Still behind: whichever side has room, the nearer one if both.
			if bolLeft and bolRight:
				fltSide = 1.0 if fltTo > nodOther.fltAcross else -1.0
			elif bolLeft or bolRight:
				fltSide = 1.0 if bolRight else -1.0
		var bolRoom: bool = bolRight if fltSide > 0.0 else bolLeft
		var bolSlow: bool = nodOther.fltSpeed < objRoute.speed_at(nodBike.fltAlong) * FLT_CRAWLING
		if (fltTo - nodOther.fltAcross) * fltSide < fltClear: # In the way.
			if fltAhead > FLT_LONG and bolTight and not bolSlow:
				bolRoom = false
			else:
				fltTo = clampf(nodOther.fltAcross + fltSide * fltClear, fltLeast, fltRight)
		if fltAhead > (FLT_LONG if bolRoom else 0.5) and fltOff * fltSide < fltClear * 0.75: # Not past until it is out from behind.
			fltMost = minf(fltMost, _behind(nodOther, fltAhead))
	return Vector2(fltTo - fltOwn, fltMost)


## Beside this one, or ahead and soon caught up with?
static func _is_near(nodBike: RoadBike, nodOther: RoadBike) -> bool:
	if nodOther.objRoute == null or absf(nodOther.fltAcross) > FLT_OFF_ROAD:
		return false
	var fltAhead: float = nodBike.ahead(nodOther)
	return fltAhead > -FLT_LONG and fltAhead < FLT_LONG + FLT_SEEN_MORE + maxf(nodBike.fltSpeed - nodOther.fltSpeed, 0.0) * FLT_SEEN


## The most speed to stay behind someone this far ahead.
static func _behind(nodOther: RoadBike, fltAhead: float) -> float:
	var fltTheirs: float = maxf(nodOther.fltSpeed, 0.0)
	if fltAhead < FLT_FOLLOW:
		return fltTheirs * 0.97 - (FLT_FOLLOW - fltAhead) * 0.4
	return sqrt(fltTheirs * fltTheirs + 2.0 * FLT_BRAKES * (fltAhead - FLT_FOLLOW))
