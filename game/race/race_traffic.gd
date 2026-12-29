class_name RaceTraffic
extends RefCounted
## How a rider that rides by itself gets past the others in a race: round them on the side with room, on straights
## and under braking, and behind them in tight bends or where there is no room. On a straight it first tucks in behind them for
## the slipstream (RoadBike.fltTow), and swings out once that has made it faster.
##
## Drop it in: nothing to add. RoadBike.ride_among() asks plan() before each step, for the rivals (RivalBike) and for the
## player's own bike on auto. Who the others are is RoadBike.arrOthers, set by RaceEvent.

## Metres between the middles of two bikes side by side; the extra width of a sidecar, a go-kart, a trolley or a car comes on top.
const FLT_BESIDE: float = 1.5
## (These are for bikes; the extra length of cars comes on top of whatever is along the road: _longer().)
## This near along the road they are beside each other (m), and this near one follows (m).
const FLT_LONG: float = 3.0
const FLT_FOLLOW: float = 5.5
## It starts to go round someone so many seconds before it would reach them, and this much sooner (m).
const FLT_SEEN: float = 3.0
const FLT_SEEN_MORE: float = 6.0
## A bend tighter than this (1 / m) is no place to pass, unless the other one is going slower than this share of what this
## one could.
const FLT_TIGHT: float = 0.012
const FLT_TIGHT_KART: float = 0.03 # They, skaters and trolleys go side by side round all but the tightest.
const FLT_CRAWLING: float = 0.5
## It counts on braking this hard behind someone (m/s2).
const FLT_BRAKES: float = 7.0
## Further from the middle than this someone is off the road, and not in the way (m).
const FLT_OFF_ROAD: float = 7.0
## Someone who has got a wheel alongside keeps their room: this far behind is still beside (m).
const FLT_WHEEL: float = 5.0
## And so much more of it (m) in a bend towards them: a bike leaning in cuts nearer than the line it aims at.
const FLT_LEAN_IN: float = 0.6
const FLT_LEAN_BEND: float = 0.002
## Tucking in behind someone up to this far ahead (m), if they go at least this fast (m/s).
const FLT_TUCK: float = 38.0
const FLT_TUCK_FROM: float = 28.0
## It swings out this near (m) and so many seconds before it would be there, when it gains at least this much (m/s).
const FLT_SWING: float = 7.5
const FLT_SWING_TIME: float = 1.1
const FLT_SWING_GAIN: float = 1.5
## It closes up only as fast as it could lose again at this rate (m/s2).
const FLT_CLOSING: float = 2.5


## For a rider who would like this line (as RoadRider's): how far to the right of it to ride (m), and the most speed (m/s, or INF).
static func plan(nodBike: RoadBike, fltLine: float) -> Vector2:
	if nodBike.arrOthers.is_empty():
		return Vector2(0.0, INF)
	var objRoute: RoadRoute = nodBike.objRoute
	var fltAim: float = nodBike.fltAlong + 7.0 + nodBike.fltSpeed * 0.45 # (Where RoadRider.steer() looks.)
	var fltLeast: float = objRoute.aside(fltAim, -100.0)
	var fltRight: float = objRoute.aside(fltAim, 100.0)
	var fltOwn: float = objRoute.aside(fltAim, fltLine)
	var fltFree: float = objRoute.shift_at(fltAim) + fltLine # (The same without the edges of the road: what the answer is added to.)
	var fltTo: float = fltOwn
	var fltMost: float = INF
	var bolSmall: bool = nodBike.enmClass in [MotorbikeController.Class.KART, MotorbikeController.Class.SKATER, MotorbikeController.Class.TROLLEY]
	var bolTight: bool = absf(objRoute.bend_at(nodBike.fltAlong + nodBike.fltSpeed * 0.7)) > (FLT_TIGHT_KART if bolSmall else FLT_TIGHT)
	var fltTurn: float = objRoute.bend_at(fltAim)
	var bolStraight: bool = nodBike.fltTowMost > 0.0 and nodBike.fltSpeed > FLT_TUCK_FROM and nodBike.is_flat_out()
	if bolStraight:
		var nodTowed: RoadBike = _to_tuck_in_behind(nodBike)
		if nodTowed != null:
			var fltGap: float = maxf(nodBike.ahead(nodTowed) - FLT_FOLLOW - _longer(nodBike, nodTowed), 0.0)
			return Vector2(clampf(nodTowed.fltAcross, fltLeast, fltRight) - fltFree, nodTowed.fltSpeed + sqrt(2.0 * FLT_CLOSING * fltGap))
	var arrNear: Array[RoadBike] = nodBike.arrOthers.filter(func(nodOther: RoadBike) -> bool: return _is_near(nodBike, nodOther))
	arrNear.sort_custom(func(nodOne: RoadBike, nodTwo: RoadBike) -> bool: return nodBike.ahead(nodOne) > nodBike.ahead(nodTwo)) # The nearest has the last word.
	for nodOther: RoadBike in arrNear:
		var fltAhead: float = nodBike.ahead(nodOther)
		var fltLonger: float = _longer(nodBike, nodOther)
		var fltClear: float = FLT_BESIDE + nodBike.fltWider + nodOther.fltWider
		var fltOff: float = nodBike.fltAcross - nodOther.fltAcross # This one is so far to the right of the other.
		if absf(fltAhead) <= FLT_WHEEL + fltLonger and fltTurn * signf(fltOff) < -FLT_LEAN_BEND:
			fltClear += FLT_LEAN_IN
		var bolLeft: bool = nodOther.fltAcross - fltClear >= fltLeast
		var bolRight: bool = nodOther.fltAcross + fltClear <= fltRight
		var fltSide: float = 1.0 if fltOff > 0.0 else -1.0
		if fltAhead > FLT_LONG + fltLonger and absf(fltOff) < fltClear * 0.6: # Still behind: whichever side has room, the nearer one if both.
			if bolLeft and bolRight:
				fltSide = 1.0 if fltTo > nodOther.fltAcross else -1.0
			elif bolLeft or bolRight:
				fltSide = 1.0 if bolRight else -1.0
		var bolRoom: bool = bolRight if fltSide > 0.0 else bolLeft
		var bolSlow: bool = nodOther.fltSpeed < objRoute.speed_at(nodBike.fltAlong) * FLT_CRAWLING
		if (fltTo - nodOther.fltAcross) * fltSide < fltClear: # In the way.
			if fltAhead > FLT_LONG + fltLonger and bolTight and not bolSlow:
				bolRoom = false
			else:
				fltTo = clampf(nodOther.fltAcross + fltSide * fltClear, fltLeast, fltRight)
		if fltAhead > (FLT_LONG + fltLonger if bolRoom else 0.5) and fltOff * fltSide < fltClear * 0.75: # Not past until it is out from behind.
			fltMost = minf(fltMost, _behind(nodOther, fltAhead - fltLonger))
	return Vector2(fltTo - fltFree if fltTo != fltOwn else 0.0, fltMost)


## Whose slipstream to stay in on this straight: the next one ahead, until it is time to swing out. Null for nobody.
static func _to_tuck_in_behind(nodBike: RoadBike) -> RoadBike:
	var nodNext: RoadBike = null
	var fltNext: float = FLT_TUCK
	for nodOther: RoadBike in nodBike.arrOthers:
		if nodOther.objRoute == null or nodOther.bolCrashed or absf(nodOther.fltAcross) > FLT_OFF_ROAD:
			continue
		var fltAhead: float = nodBike.ahead(nodOther)
		if absf(fltAhead) <= FLT_WHEEL + _longer(nodBike, nodOther) and absf(nodOther.fltAcross - nodBike.fltAcross) < FLT_BESIDE * 2.0 + nodBike.fltWider + nodOther.fltWider: # Someone alongside: stay there.
			return null
		if fltAhead > 0.0 and fltAhead < fltNext:
			nodNext = nodOther
			fltNext = fltAhead
	if nodNext == null or nodNext.fltSpeed < FLT_TUCK_FROM:
		return null
	var fltSwing: float = FLT_SWING + _longer(nodBike, nodNext)
	var fltGains: float = nodBike.fltSpeed - nodNext.fltSpeed
	var bolOut: bool = absf(nodBike.fltAcross - nodNext.fltAcross) > (FLT_BESIDE + nodBike.fltWider + nodNext.fltWider) * 0.6
	if bolOut and fltNext < fltSwing * 2.0 and fltGains > -1.0: # On its way past.
		return null
	if fltGains > FLT_SWING_GAIN and fltNext < fltSwing + fltGains * FLT_SWING_TIME:
		return null
	if fltNext < fltSwing and nodBike.objRoute.speed_at(nodBike.fltAlong, nodBike.hold()) > nodNext.fltSpeed + FLT_SWING_GAIN:
		return null
	return nodNext


## How much further apart the middles of these two are than those of two bikes, one behind the other (m).
static func _longer(nodBike: RoadBike, nodOther: RoadBike) -> float:
	return (nodBike.fltLonger + nodOther.fltLonger) * 0.5


## Beside this one, or ahead and soon caught up with?
static func _is_near(nodBike: RoadBike, nodOther: RoadBike) -> bool:
	if nodOther.objRoute == null or absf(nodOther.fltAcross) > FLT_OFF_ROAD:
		return false
	var fltAhead: float = nodBike.ahead(nodOther)
	var fltLonger: float = _longer(nodBike, nodOther)
	return fltAhead > -FLT_WHEEL - fltLonger and fltAhead < FLT_LONG + fltLonger + FLT_SEEN_MORE + maxf(nodBike.fltSpeed - nodOther.fltSpeed, 0.0) * FLT_SEEN


## The most speed to stay behind someone this far ahead.
static func _behind(nodOther: RoadBike, fltAhead: float) -> float:
	var fltTheirs: float = maxf(nodOther.fltSpeed, 0.0)
	if fltAhead < FLT_FOLLOW:
		return fltTheirs * 0.97 - (FLT_FOLLOW - fltAhead) * 0.4
	return sqrt(fltTheirs * fltTheirs + 2.0 * FLT_BRAKES * (fltAhead - FLT_FOLLOW))
