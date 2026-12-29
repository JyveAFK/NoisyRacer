class_name LiveRace
extends RefCounted
## A race against friends who ride live (LiveRide), without computer riders: everybody waits on one grid, one of them starts it
## and the countdown ends at the same moment for all, everyone sees who is where, and the totals make one list at the end.
##
## Each game times its own rider, from its own Go, and tells the others each lap and the total: so the result is fair whatever the network
## does. In between a friend's place comes from where they are seen on the road, half a second or more ago. To put riders in order
## they are all compared at the same time since Go, the last one that is known of everybody (common()).
##
## Who races together: those in the same ride with the same land, route, laps and stops picked (has_picked_it()). The one whose
## ride it is starts it, or else the lowest number of those on the grid. What the friends' games say about it is "race" in
## LiveRide.about_me(): say() makes it and read() checks it.
##
## Drop it in: LiveRide.new_race() makes one for RaceEvent.prepare(), which calls the rest. GridCard shows the grid.

## How far one is: on the grid, off (or counting down), or over the line for the last time.
enum At { GRID = 1, RACING = 2, HOME = 3 }

## From pressing Start to Go (s): the others have to hear of it before the "3".
const FLT_LEAD: float = 5.5
## Hearing of it so much later than Go is still in time to join in, and those who did not in so long are left out (s).
const FLT_LATE: float = 8.0
const FLT_NOT_COMING: float = 12.0
## The grid: two in a row, the rows this far apart or less, and all within the straight behind the line (m).
const FLT_STRAIGHT: float = 20.0
## Somebody not heard of for so long is not waited for to say who is where (s).
const FLT_SILENT: float = 4.0
## When one's own clock has shifted this much against the race's (a hitch), the others are told (ms).
const INT_SHIFTED: int = 150
## Further from where a friend is looked for on the route than this, they are looked for all round it (m).
const FLT_LOST: float = 60.0
const INT_MOST_ID: int = 0x7FFFFFFF
const FLT_MOST_TIME: float = 1.0e6

## The last race this player was in: leaving it does not put them back in. And the places in it, by number in the ride.
static var intLast: int = 0
static var dicPlaces: Dictionary[int, int] = {}

var nodLive: LiveRide
var nodRace: RaceEvent
## The others in this race, or on the grid for it.
var arrFriends: Array[Friend] = []
## Which race it is, once somebody has started it; 0 before that. And when Go is or was, on this computer's clock (ms).
var intId: int = 0
var intGo: int = 0
## The weather that this player would bring (Weather.hold_spells()); the starter's counts.
var intSky: int = randi() & INT_MOST_ID

var _intSkyNow: int = -1
var _intSpot: int = -1


## A friend in the race. The numbers are what is known of them: fltNow seconds after their Go they were fltFar metres on.
class Friend:
	extends RaceEvent.Rider
	var intNumber: int = 0
	var enmClass: MotorbikeController.Class = MotorbikeController.Class.SUPERBIKE
	var fltNow: float = 0.0
	var fltFar: float = 0.0
	## Has taken part in this race, and has left it before the end.
	var bolIn: bool = false
	var bolOut: bool = false
	var _bolFound: bool = false

	func time() -> float:
		return fltNow

	func progress() -> float:
		return fltFar


# ---------------------------------------------------------------- what is said about it

## For LiveRide.about_me(). It only changes when something happens, as it is sent each time it does.
func say() -> Dictionary:
	var dicOut: Dictionary = {"at": At.GRID, "sky": intSky}
	if intId == 0:
		return dicOut
	var objYou: RaceEvent.Rider = nodRace.objPlayer
	dicOut.at = At.HOME if objYou.is_done() else At.RACING
	dicOut["id"] = intId
	dicOut["go"] = intGo
	var arrLaps: Array[float] = []
	for fltLap: float in objYou.fltLaps:
		arrLaps.append(snappedf(fltLap, 0.0001))
	dicOut["laps"] = arrLaps
	dicOut["crashes"] = objYou.intCrashes
	dicOut["help"] = snappedf(objYou.fltHelp, 0.01)
	if objYou.is_done():
		dicOut["total"] = snappedf(objYou.fltTotal, 0.0001)
	return dicOut


## The same from somebody else's computer, checked. Empty if they are in no race with friends, or if it makes no sense.
static func read(varSaid: Variant) -> Dictionary:
	if not varSaid is Dictionary:
		return {}
	var dicSaid: Dictionary = varSaid
	var dicOut: Dictionary = {"id": 0, "go": 0, "crashes": 0, "help": 0.0, "total": INF}
	for strNumber: String in ["at", "sky", "id", "go", "crashes", "help", "total"]:
		if not dicSaid.has(strNumber) and dicOut.has(strNumber):
			continue
		var varNumber: Variant = dicSaid.get(strNumber)
		if not (varNumber is float or varNumber is int) or not is_finite(float(varNumber)) or float(varNumber) < 0.0 or float(varNumber) > 1.0e15:
			return {}
		if strNumber in ["help", "total"]:
			dicOut[strNumber] = float(varNumber)
		else:
			dicOut[strNumber] = int(varNumber)
	if int(dicOut.at) < At.GRID or int(dicOut.at) > At.HOME or int(dicOut.sky) > INT_MOST_ID or int(dicOut.id) > INT_MOST_ID or (int(dicOut.at) != At.GRID and int(dicOut.id) == 0):
		return {}
	if (int(dicOut.at) == At.HOME) != is_finite(float(dicOut.total)):
		return {}
	var fltLaps: PackedFloat64Array = PackedFloat64Array()
	var varLaps: Variant = dicSaid.get("laps", [])
	if not varLaps is Array or (varLaps as Array).size() > RaceEvent.INT_MOST_LAPS:
		return {}
	for varLap: Variant in varLaps:
		if not (varLap is float or varLap is int) or not is_finite(float(varLap)) or float(varLap) <= 0.0 or float(varLap) > FLT_MOST_TIME:
			return {}
		fltLaps.append(float(varLap))
	dicOut["laps"] = fltLaps
	dicOut.help = clampf(dicOut.help, 0.0, 1.0)
	return dicOut


## Has this friend (LiveRide.read_about()) picked the same race? A skater races along without stops, whatever the others picked.
func has_picked_it(dicAbout: Dictionary) -> bool:
	return nodLive.is_with(dicAbout) and not bool(dicAbout.free) and int(dicAbout.event) == RaceEvent.Kind.RACE and not (dicAbout.race as Dictionary).is_empty() \
			and int(dicAbout.laps) == nodRace.intLaps and _agrees_on_stops(dicAbout)


func _agrees_on_stops(dicAbout: Dictionary) -> bool:
	var bolBothCould: bool = RaceEvent.can_stop(nodRace.intLaps, nodLive.nodMain.nodBike.enmClass) and RaceEvent.can_stop(nodRace.intLaps, int(dicAbout.bike))
	return not bolBothCould or bool(dicAbout.stops) == GameSettings.bolStops


# ---------------------------------------------------------------- on the grid

## Is this friend standing on the grid of this race, with everything loaded?
func is_ready(intNumber: int) -> bool:
	if not nodLive.dicRiders.has(intNumber):
		return false
	var dicAbout: Dictionary = nodLive.dicRiders[intNumber].dicAbout
	return has_picked_it(dicAbout) and bool(dicAbout.riding) and int(dicAbout.race.at) == At.GRID


## The number of whoever starts it; 0 while the player is in no ride.
func starter() -> int:
	if not nodLive.is_on() or nodLive.nodRoom.intNumber == 0:
		return 0
	if LiveRide.bolOwn:
		return nodLive.nodRoom.intNumber
	var intLowest: int = nodLive.nodRoom.intNumber
	for objFriend: Friend in arrFriends:
		if nodLive.nodRoom.dicOthers.has(objFriend.intNumber) and bool(nodLive.nodRoom.dicOthers[objFriend.intNumber].host):
			return objFriend.intNumber
		intLowest = mini(intLowest, objFriend.intNumber)
	return intLowest


func is_starter() -> bool:
	return nodLive.is_on() and starter() == nodLive.nodRoom.intNumber


## The starter wants to go.
func press_start() -> void:
	if intId == 0 and is_starter() and not arrFriends.is_empty():
		_begin(maxi(randi() & INT_MOST_ID, 1), FLT_LEAD)


## Every frame on the grid.
func wait() -> void:
	look_for_start() # First: whoever has started is no longer waiting on the grid.
	if intId != 0:
		return
	arrFriends = arrFriends.filter(func(objOne: Friend) -> bool: return is_ready(objOne.intNumber))
	for intNumber: int in nodLive.dicRiders:
		if is_ready(intNumber) and find(intNumber) == null:
			_add(intNumber)
	_take_spot()
	_take_sky()


## Has somebody started it? If two did at once, the lower one counts.
func look_for_start() -> void:
	for intNumber: int in nodLive.dicRiders:
		var nodRider: LiveRider = nodLive.dicRiders[intNumber]
		if not has_picked_it(nodRider.dicAbout):
			continue
		var dicSaid: Dictionary = nodRider.dicAbout.race
		if int(dicSaid.at) != At.RACING or int(dicSaid.id) == intLast or (intId != 0 and int(dicSaid.id) >= intId) or is_nan(nodRider.clock_gap()):
			continue
		# When Go is on this computer's clock. Their notes took a moment to get here, about as long as a message of this one's to the server and back.
		var fltIn: float = float(dicSaid.go) * 0.001 + nodRider.clock_gap() - nodLive.round_trip() - LiveRider.now()
		if fltIn > -FLT_LATE and fltIn < FLT_LEAD * 2.0:
			if find(intNumber) == null:
				_add(intNumber)
			_begin(int(dicSaid.id), fltIn)
			return


func _begin(intRace: int, fltIn: float) -> void:
	intId = intRace
	intLast = intRace
	intGo = roundi((LiveRider.now() + fltIn) * 1000.0)
	nodRace.start_count()


## Seconds until Go.
func to_go() -> float:
	return float(intGo) * 0.001 - LiveRider.now()


func find(intNumber: int) -> Friend:
	for objFriend: Friend in arrFriends:
		if objFriend.intNumber == intNumber:
			return objFriend
	return null


func _add(intNumber: int) -> void:
	var objNew: Friend = Friend.new()
	objNew.intNumber = intNumber
	objNew.strName = nodLive.who(intNumber)
	objNew.colDot = LiveRide.colour(intNumber)
	arrFriends.append(objNew)


## Where the player stands: in the order of the last race the other way round, whoever is new in front, or else by number.
func _take_spot() -> void:
	var intNumbers: Array[int] = [nodLive.nodRoom.intNumber]
	for objFriend: Friend in arrFriends:
		intNumbers.append(objFriend.intNumber)
	intNumbers.sort_custom(func(intOne: int, intTwo: int) -> bool:
		var intMore: int = dicPlaces.get(intOne, 99) - dicPlaces.get(intTwo, 99)
		return intMore > 0 if intMore != 0 else intOne < intTwo)
	var intSpot: int = intNumbers.find(nodLive.nodRoom.intNumber)
	var intCode: int = intSpot + intNumbers.size() * 100
	if intCode == _intSpot:
		return
	_intSpot = intCode
	var vc2Spot: Vector2 = spot(intSpot, intNumbers.size())
	nodRace.stand_at(vc2Spot.x, vc2Spot.y)


## The place on the grid of the first (0), second and so on of so many: metres past the line, and right of the middle.
static func spot(intSpot: int, intOf: int) -> Vector2:
	var intRows: int = ceili(float(intOf) * 0.5)
	var fltRow: float = minf(RaceEvent.FLT_ROW, FLT_STRAIGHT / maxf(float(intRows - 1), 1.0))
	return Vector2(float(intRows - 1 - floori(float(intSpot) * 0.5)) * fltRow, RaceEvent.FLT_GRID_SIDE * (-1.0 if intSpot % 2 == 0 else 1.0))


## The same showers for everyone: those of the starter.
func _take_sky() -> void:
	var intStarter: int = starter()
	var intWanted: int = intSky
	if find(intStarter) != null:
		intWanted = int(nodLive.dicRiders[intStarter].dicAbout.race.sky)
	if intWanted != _intSkyNow:
		_intSkyNow = intWanted
		nodLive.nodMain.nodWeather.hold_spells(intWanted)


# ---------------------------------------------------------------- under way

## Go: from here the weather runs.
func go() -> void:
	nodLive.nodMain.nodWeather.let_spells_go()


## Leaving it, or going back to the grid.
func stop() -> void:
	if intId != 0:
		keep_places()
	nodLive.nodMain.nodWeather.let_spells_go()


## Every frame from the countdown on.
func follow() -> void:
	var objYou: RaceEvent.Rider = nodRace.objPlayer
	if nodRace.enmState == RaceEvent.State.RUNNING:
		var intShould: int = roundi((LiveRider.now() - objYou.time()) * 1000.0)
		if absi(intShould - intGo) > INT_SHIFTED:
			intGo = intShould
	for intNumber: int in nodLive.dicRiders:
		var dicSaid: Dictionary = nodLive.dicRiders[intNumber].dicAbout.get("race", {})
		if not dicSaid.is_empty() and int(dicSaid.id) == intId and find(intNumber) == null:
			_add(intNumber)
	for objFriend: Friend in arrFriends.duplicate():
		_hear(objFriend)
		if not objFriend.bolIn and to_go() < -FLT_NOT_COMING:
			arrFriends.erase(objFriend)


## What is new of this friend.
func _hear(objFriend: Friend) -> void:
	var nodRider: LiveRider = nodLive.dicRiders.get(objFriend.intNumber)
	if objFriend.is_done() and objFriend.fltNow >= objFriend.fltTotal:
		return
	if nodRider == null:
		objFriend.bolOut = objFriend.bolIn and not objFriend.is_done()
		return
	objFriend.strName = nodRider.strWho
	objFriend.enmClass = nodRider.enmClass
	var dicSaid: Dictionary = nodRider.dicAbout.get("race", {})
	if dicSaid.is_empty() or int(dicSaid.id) != intId:
		objFriend.bolOut = objFriend.bolIn and not objFriend.is_done()
		return
	objFriend.bolIn = true
	objFriend.bolOut = false
	objFriend.fltLaps = dicSaid.laps
	objFriend.intCrashes = dicSaid.crashes
	objFriend.fltHelp = dicSaid.help
	objFriend.fltTotal = dicSaid.total
	objFriend.fltOrder = dicSaid.total
	if nodRider.visible:
		_place(objFriend, nodRider.place(), nodRider.moment() - float(dicSaid.go) * 0.001)


## They are seen there, so many seconds after their Go. Which lap it is comes from the lap times they gave.
func _place(objFriend: Friend, vc3At: Vector3, fltTime: float) -> void:
	if fltTime < 0.0:
		return
	var fltLap: float = nodRace.objRoute.length()
	if objFriend.is_done() and fltTime >= objFriend.fltTotal:
		objFriend.fltNow = objFriend.fltTotal
		objFriend.fltFar = fltLap * float(nodRace.intLaps)
		_note(objFriend)
		return
	var intDone: int = 0
	var fltAt: float = 0.0
	for fltOne: float in objFriend.fltLaps:
		fltAt += fltOne
		intDone += int(fltAt <= fltTime)
	intDone = mini(intDone, nodRace.intLaps - 1)
	var fltBefore: float = float(intDone) * fltLap
	var fltRound: float = _nearest(vc3At, objFriend.fltFar if objFriend._bolFound else 0.0)
	objFriend._bolFound = true
	# The place on the route nearest to where they were, whichever lap that is in.
	var fltFar: float = objFriend.fltFar + wrapf(fltRound - objFriend.fltFar, -fltLap * 0.5, fltLap * 0.5)
	if fltFar < fltBefore - fltLap * 0.5 or fltFar > fltBefore + fltLap * 1.5:
		fltFar = fltBefore + fposmod(fltRound, fltLap)
	objFriend.fltNow = maxf(fltTime, objFriend.fltNow)
	objFriend.fltFar = clampf(fltFar, fltBefore, fltBefore + fltLap - 0.01)
	_note(objFriend)


func _note(objFriend: Friend) -> void:
	while float(objFriend.fltPassed.size()) * RaceEvent.FLT_NOTE <= objFriend.fltFar:
		objFriend.fltPassed.append(objFriend.fltNow)


## Metres along the route, from a guess.
func _nearest(vc3At: Vector3, fltGuess: float) -> float:
	var nodBike: RoadBike = nodRace.nodBike
	var fltAt: float = nodBike._nearest(vc3At, fltGuess)
	var vc3There: Vector3 = nodRace.objRoute.at(fltAt)
	if Vector2(vc3There.x - vc3At.x, vc3There.z - vc3At.z).length() > FLT_LOST:
		fltAt = nodBike._nearest(vc3At, nodBike._search(vc3At))
	return fltAt


# ---------------------------------------------------------------- who is where

## The player and the friends.
func everybody() -> Array[RaceEvent.Rider]:
	var arrOut: Array[RaceEvent.Rider] = [nodRace.objPlayer]
	for objFriend: Friend in arrFriends:
		arrOut.append(objFriend)
	return arrOut


static func is_out(objOne: RaceEvent.Rider) -> bool:
	return objOne is Friend and (objOne as Friend).bolOut


## The time since Go up to which it is known where everybody was; INF once all are home.
func common() -> float:
	var fltOut: float = INF
	for objOne: RaceEvent.Rider in everybody():
		if not objOne.is_done() and not is_out(objOne) and objOne.time() > nodRace.objPlayer.time() - FLT_SILENT:
			fltOut = minf(fltOut, objOne.time())
	return fltOut


## How far this one had come so many seconds after Go; the last that is known, if that was before it (m).
func progress_at(objOne: RaceEvent.Rider, fltTime: float) -> float:
	var intNote: int = objOne.fltPassed.bsearch(fltTime, false)
	if intNote == 0:
		return minf(objOne.progress(), 0.0) if not objOne.fltPassed.is_empty() else objOne.progress()
	var fltFrom: float = float(intNote - 1) * RaceEvent.FLT_NOTE
	if intNote < objOne.fltPassed.size():
		return remap(fltTime, objOne.fltPassed[intNote - 1], objOne.fltPassed[intNote], fltFrom, fltFrom + RaceEvent.FLT_NOTE)
	if objOne is Friend and objOne.is_done() and objOne.time() < objOne.fltTotal: # The total came before they were seen to get there.
		var fltShare: float = clampf(inverse_lerp(objOne.time(), objOne.fltTotal, fltTime), 0.0, 1.0)
		return lerpf(objOne.progress(), nodRace.objRoute.length() * float(nodRace.intLaps), fltShare)
	if objOne.is_done() or fltTime >= objOne.time() or objOne.time() <= objOne.fltPassed[-1]:
		return objOne.progress()
	return remap(fltTime, objOne.fltPassed[-1], objOne.time(), fltFrom, objOne.progress())


## Those in the race, the leader first; with bolAll those who have left it too, at the end.
func order(bolAll: bool = false) -> Array[RaceEvent.Rider]:
	var fltAt: float = common()
	var arrOut: Array[RaceEvent.Rider] = everybody()
	if not bolAll:
		arrOut = arrOut.filter(func(objOne: RaceEvent.Rider) -> bool: return not is_out(objOne))
	var dicFar: Dictionary[RaceEvent.Rider, float] = {}
	for objOne: RaceEvent.Rider in arrOut: # Over the line by then: before all others, the quickest first.
		dicFar[objOne] = 1.0e12 - objOne.fltTotal if objOne.is_done() and objOne.fltTotal <= fltAt else progress_at(objOne, fltAt) - (1.0e12 if is_out(objOne) else 0.0)
	arrOut.sort_custom(func(objOne: RaceEvent.Rider, objTwo: RaceEvent.Rider) -> bool: return dicFar[objOne] > dicFar[objTwo] if dicFar[objOne] != dicFar[objTwo] else number(objOne) < number(objTwo))
	return arrOut


func number(objOne: RaceEvent.Rider) -> int:
	return (objOne as Friend).intNumber if objOne is Friend else nodLive.nodRoom.intNumber


## How many seconds one is behind another who is further on, or NAN right after the start.
func gap(objBehind: RaceEvent.Rider, objAhead: RaceEvent.Rider) -> float:
	if objBehind.is_done() and objAhead.is_done():
		return objBehind.fltTotal - objAhead.fltTotal
	var fltAt: float = minf(common(), objBehind.time())
	var fltFar: float = progress_at(objBehind, fltAt)
	var fltThen: float = objAhead.reached(fltFar)
	return maxf(fltAt - fltThen, 0.0) if fltFar > RaceEvent.FLT_NOTE and not is_nan(fltThen) else NAN


## Everybody who is still in it is over the line.
func is_over() -> bool:
	return is_inf(common()) and not everybody().any(func(objOne: RaceEvent.Rider) -> bool: return not objOne.is_done() and not is_out(objOne))


## For the next grid.
func keep_places() -> void:
	dicPlaces.clear()
	var arrOrder: Array[RaceEvent.Rider] = order()
	for intAt: int in arrOrder.size():
		dicPlaces[number(arrOrder[intAt])] = intAt + 1
