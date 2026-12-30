class_name Campaign
extends RefCounted
## A year of racing on one island: which events there are, what each was worth, which bikes and rewards that has opened, and the event
## that is being ridden now. Static, so that it goes on when the scene is loaded again; the player's progress is in user://campaign.cfg.
## So far there is the spring. The numbers it goes by are in campaign_rules.tres (CampaignRules).
##
## An event: CampaignMenu calls begin(), which puts the event's land, route, bike and so on into GameSettings in place of the player's own
## (RideChoice); Main rides it like any other time trial or race, calls record() at the finish or count_left() if it was given
## up, and leave() on the way back to the title screen, which brings the player's own choices back.
##
## Drop it in: nothing to add. is_open() says whether a vehicle may be ridden outside the campaign.

enum Medal { NONE, BRONZE, SILVER, GOLD }

const ARR_MEDAL_NAMES: Array[String] = ["None", "Bronze", "Silver", "Gold"]
## The bikes, in the order they open.
const ARR_BIKES: Array[MotorbikeController.Class] = [
	MotorbikeController.Class.SPORTBIKE,
	MotorbikeController.Class.SUPERSPORT,
	MotorbikeController.Class.SUPERSTOCK,
	MotorbikeController.Class.SUPERBIKE,
]
## Closed until they are earned. The other vehicles stay open until there is a way to earn them.
const ARR_EARNED: Array[MotorbikeController.Class] = [
	MotorbikeController.Class.SUPERSPORT,
	MotorbikeController.Class.SUPERSTOCK,
	MotorbikeController.Class.SUPERBIKE,
	MotorbikeController.Class.SIDECAR,
]
const STR_FINAL: String = "final"
const STR_RULES: String = "res://game/campaign/campaign_rules.tres"

## A check may use another file, to leave the player's own alone.
static var strFile: String = "user://campaign.cfg"

static var intYear: int = 1
static var intSeason: Seasons.Season = Seasons.Season.SPRING
## Earned: the helmet for winning any race.
static var bolWhiteHelmet: bool = false
## Rides since every event of the season counts, while the average is still too low for the final.
static var intExtraRides: int = 0

## The event that is ridden now, or null; and how much riding help it is ridden with.
static var objNow: Event = null
static var fltHelp: float = 0.0
## What the last ride came to, for the results.
static var objLast: Outcome = null

static var _dicResults: Dictionary[String, Result] = {}
static var _arrOwned: Array[int] = []
static var _bolRead: bool = false
static var _resRules: CampaignRules = null


## One event of the season.
class Event:
	## What its result is kept by.
	var strKey: String = ""
	## MotorbikeController.Class. In the final it is the player's choice.
	var intClass: int = 0
	var enmKind: RaceEvent.Kind = RaceEvent.Kind.TRIAL
	var bolFinal: bool = false

	func title() -> String:
		return "%s final" % Seasons.ARR_NAMES[Campaign.intSeason] if bolFinal else RaceEvent.ARR_KIND_NAMES[enmKind]


## The best the player has done in an event.
class Result:
	var enmMedal: Medal = Medal.NONE
	## Rides that ended without the event counting.
	var intTries: int = 0
	## Of the ride that gave the medal: the route (a number in route_names()), the way round, and the time or the place. -1 and 0: none yet.
	var intRoute: int = -1
	var bolBack: bool = false
	var fltTime: float = 0.0
	var intPlace: int = 0

	func counts() -> bool:
		return int(enmMedal) >= Campaign.rules().intMedalNeeded


## What one ride came to.
class Outcome:
	var enmMedal: Medal = Medal.NONE
	## Better than the event had before.
	var bolBetter: bool = false
	## What it opened or won, or what to know for the next try, a line each.
	var arrNews: Array[String] = []


static func rules() -> CampaignRules:
	if _resRules == null:
		_resRules = load(STR_RULES) as CampaignRules
	return _resRules


# ---------------------------------------------------------------- the season

## The land this year is ridden on, by its seed: an island, or a lake in the years that the rules say.
static func island() -> int:
	return LandStyle.seed_for(clampi(rules().dicLakeYears.get(intYear, 0), 0, LandStyle.Style.size() - 1) as LandStyle.Style, intYear)


## The names of all routes there; the campaign knows them by their numbers in this.
static func route_names() -> Array[String]:
	return MapInfo.names_of(island())


## One of a table in the rules, for this season.
static func _of_season(arrTable: Array, varElse: Variant) -> Variant:
	return arrTable[mini(intSeason, arrTable.size() - 1)] if not arrTable.is_empty() else varElse


## The events of a bike, by its place in ARR_BIKES.
static func events_of(intBike: int) -> Array[Event]:
	var arrOut: Array[Event] = []
	for intOne: int in int(_of_season(rules().arrEventsPerBike, 1)):
		var objNew: Event = Event.new()
		objNew.intClass = ARR_BIKES[intBike]
		objNew.enmKind = RaceEvent.Kind.TRIAL if intOne % 2 == 0 else RaceEvent.Kind.RACE
		objNew.strKey = "%s_%s_%d" % [Seasons.ARR_NAMES[intSeason].to_lower(), _name_of(objNew.intClass), intOne]
		arrOut.append(objNew)
	return arrOut


static func events() -> Array[Event]:
	var arrOut: Array[Event] = []
	for intBike: int in ARR_BIKES.size():
		arrOut.append_array(events_of(intBike))
	return arrOut


## The season's last race, on this one of the bikes.
static func final_on(intClass: int) -> Event:
	var objNew: Event = Event.new()
	objNew.bolFinal = true
	objNew.enmKind = RaceEvent.Kind.RACE
	objNew.intClass = intClass
	objNew.strKey = "%s_%s" % [Seasons.ARR_NAMES[intSeason].to_lower(), STR_FINAL]
	return objNew


## What the player has done in it so far; never null.
static func result(objEvent: Event) -> Result:
	_read()
	return _dicResults.get(objEvent.strKey, Result.new()) as Result


## Is this bike there for the campaign, by its place in ARR_BIKES?
static func has_bike(intBike: int) -> bool:
	_read()
	return intBike == 0 or _arrOwned.has(ARR_BIKES[intBike])


## How many events of the bike count.
static func counted(intBike: int) -> int:
	var intCount: int = 0
	for objOne: Event in events_of(intBike):
		intCount += 1 if result(objOne).counts() else 0
	return intCount


static func all_count() -> bool:
	return events().all(func(objOne: Event) -> bool: return result(objOne).counts())


## Over all events of the season; one that has no medal is 0.
static func average() -> float:
	var arrAll: Array[Event] = events()
	var intSum: int = 0
	for objOne: Event in arrAll:
		intSum += int(result(objOne).enmMedal)
	return float(intSum) / float(maxi(arrAll.size(), 1))


## The average that opens the final now.
static func needed() -> float:
	_read()
	return maxf(rules().fltAverage - rules().fltDrop * float(maxi(intExtraRides - rules().intRidesBeforeDrop, 0)), 0.0)


## Every event counts, and the average is high enough.
static func final_open() -> bool:
	return is_season_done() or (all_count() and average() > needed() - 0.001)


## The final was finished, in whatever place.
static func is_season_done() -> bool:
	return result(final_on(ARR_BIKES[0])).intPlace > 0


## The routes to choose from for this event (numbers in route_names()). Each event of a bike is on a route of its own.
static func routes_for(objEvent: Event) -> Array[int]:
	if objEvent.bolFinal:
		return [rules().intLakeFinalRoute if LandStyle.is_lake(island()) else rules().intFinalRoute]
	var arrOut: Array[int] = (rules().arrLakeSpringRoutes if LandStyle.is_lake(island()) else rules().arrSpringRoutes).duplicate()
	for objOther: Event in events_of(ARR_BIKES.find(objEvent.intClass)):
		if objOther.strKey != objEvent.strKey and result(objOther).counts():
			arrOut.erase(result(objOther).intRoute)
	return arrOut


static func laps_of(objEvent: Event) -> int:
	return rules().intFinalLaps if objEvent.bolFinal else rules().intLaps


static func rivals() -> float:
	return float(_of_season(rules().arrRivals, 0.2))


# ---------------------------------------------------------------- medals

## The times (s) for gold, silver and bronze, for so many laps that RoadRoute says take fltLap each.
static func medal_times(fltLap: float, intLaps: int, bolWet: bool) -> PackedFloat32Array:
	var fltGold: float = fltLap * float(intLaps) * float(_of_season(rules().arrGoldTimes, 1.0)) * (rules().fltWetTime if bolWet else 1.0)
	return PackedFloat32Array([fltGold, fltGold * rules().fltSilverTime, fltGold * rules().fltBronzeTime])


static func medal_for_time(fltTotal: float, fltTimes: PackedFloat32Array) -> Medal:
	for intOne: int in fltTimes.size():
		if fltTotal <= fltTimes[intOne]:
			return (int(Medal.GOLD) - intOne) as Medal
	return Medal.NONE


static func medal_for_place(intPlace: int) -> Medal:
	return (int(Medal.GOLD) + 1 - intPlace) as Medal if intPlace >= 1 and intPlace <= int(Medal.GOLD) else Medal.NONE


# ---------------------------------------------------------------- riding help

## The most riding help on this bike this season, before anything extra.
static func usual_help(intClass: int) -> float:
	var arrMost: Array[float] = rules().arrMostHelp
	var intBike: int = clampi(ARR_BIKES.find(intClass), 0, maxi(arrMost.size() - 1, 0))
	return maxf((arrMost[intBike] if not arrMost.is_empty() else 0.5) - rules().fltLessEachSeason * float(intSeason), 0.0)


## How much more there may be in this event, after a few tries that did not count.
static func extra_help(objEvent: Event) -> float:
	if objEvent.bolFinal or result(objEvent).counts(): # (Any place in the final will do.)
		return 0.0
	return clampf(float(result(objEvent).intTries - rules().intTriesBeforeExtra + 1) * rules().fltExtraStep, 0.0, rules().fltExtraMost)


## Never auto: what the bike rides by itself is no result.
static func most_help(objEvent: Event) -> float:
	return minf(usual_help(objEvent.intClass) + extra_help(objEvent), RoadBike.FLT_AUTO - 0.05)


## The riding help was changed during an event: no more than there may be. Gives back what the bike keeps for later rides.
static func take_help(fltWanted: float) -> float:
	fltHelp = clampf(fltWanted, 0.0, most_help(objNow))
	return minf(fltHelp, usual_help(objNow.intClass))


## The next setting for the F key: none, or all there may be.
static func next_help() -> float:
	return 0.0 if fltHelp > 0.001 else most_help(objNow)


# ---------------------------------------------------------------- riding an event

static func is_on() -> bool:
	return objNow != null


## Puts everything about this event into GameSettings; Main then rides it. The player's own choices come back with leave().
static func begin(objEvent: Event, intRoute: int, bolBack: bool) -> void:
	leave()
	GameSettings.objOwn = RideChoice.now()
	var objRide: RideChoice = RideChoice.now()
	objRide.strPlace = ""
	objRide.intSeed = island()
	objRide.intRoute = intRoute
	objRide.strPlaceRoute = route_names()[intRoute] # (What Main goes by round a lake.)
	objRide.bolBack = bolBack
	objRide.bolFree = false
	objRide.intBike = objEvent.intClass
	objRide.intEvent = objEvent.enmKind
	objRide.intLaps = laps_of(objEvent)
	objRide.fltRivals = rivals()
	objRide.bolStops = false
	objRide.intTime = rules().intFinalTime if objEvent.bolFinal else rules().intTrialTime if objEvent.enmKind == RaceEvent.Kind.TRIAL else rules().intRaceTime
	objRide.intSeason = int(intSeason) + 1
	objRide.intWeather = Weather.Mode.CHANGING
	objRide.use()
	objLast = null
	objNow = objEvent
	try_again()


## Before every ride of the event. Whoever has the help at its usual most, or above, gets all there may be this time.
static func try_again() -> void:
	var fltOwn: float = GameSettings.dicHelp[objNow.intClass as MotorbikeController.Class]
	fltHelp = most_help(objNow) if fltOwn > usual_help(objNow.intClass) - 0.001 else fltOwn


## The player's own choices are back in GameSettings.
static func leave() -> void:
	objNow = null
	if GameSettings.objOwn != null:
		GameSettings.objOwn.use()
		GameSettings.objOwn = null


## The player is over the line for the last time.
static func record(nodRace: RaceEvent) -> void:
	var objOut: Outcome = Outcome.new()
	objLast = objOut
	if not nodRace.has_result():
		return
	var intPlace: int = nodRace.place_of(nodRace.objPlayer) if nodRace.enmKind == RaceEvent.Kind.RACE else 0
	var enmMedal: Medal = medal_for_place(intPlace)
	if nodRace.enmKind == RaceEvent.Kind.TRIAL:
		enmMedal = medal_for_time(nodRace.objPlayer.fltTotal, medal_times(nodRace.objRoute.fltLapTime, nodRace.intLaps, nodRace.objPlayer.bolWet))
	settle(objOut, enmMedal, intPlace, nodRace.objPlayer.fltTotal, nodRace.objPlayer.fltHelp)


## What a finished ride of this event is worth, with this much riding help, and all that follows from it.
static func settle(objOut: Outcome, enmRidden: Medal, intPlace: int, fltTotal: float, fltUsed: float) -> void:
	_read()
	var bolMore: bool = fltUsed > usual_help(objNow.intClass) + 0.001
	var bolMost: bool = extra_help(objNow) > rules().fltExtraMost - 0.001
	objOut.enmMedal = mini(enmRidden, Medal.BRONZE) as Medal if bolMore else enmRidden
	if bolMost and objOut.enmMedal == Medal.NONE:
		objOut.enmMedal = Medal.BRONZE
		objOut.arrNews.append("After that many tries, finishing earns a bronze")
	var bolAllDid: bool = all_count()
	var bolFinalWas: bool = final_open()
	var objHad: Result = result(objNow)
	var bolCounted: bool = objHad.counts()
	if intPlace == 1 and not bolWhiteHelmet:
		bolWhiteHelmet = true
		objOut.arrNews.append("The winner's helmet is yours: pearl white, behind the gear beside your vehicle")
	objOut.bolBetter = objOut.enmMedal > objHad.enmMedal
	if objOut.bolBetter or (objNow.bolFinal and objHad.intPlace == 0):
		objHad.enmMedal = maxi(objOut.enmMedal, objHad.enmMedal) as Medal
		objHad.intRoute = GameSettings.intRoute
		objHad.bolBack = GameSettings.bolBack
		objHad.fltTime = fltTotal
		objHad.intPlace = intPlace
	_dicResults[objNow.strKey] = objHad
	if objNow.bolFinal:
		if own(MotorbikeController.Class.SIDECAR):
			objOut.arrNews.append("%s is done, and the sidecar is yours to ride anywhere outside the campaign" % Seasons.ARR_NAMES[intSeason])
	elif not objHad.counts():
		_count_try(objHad)
		objOut.arrNews.append(_about_next_try())
	else:
		var intBike: int = ARR_BIKES.find(objNow.intClass)
		if not bolCounted and intBike + 1 < ARR_BIKES.size() and counted(intBike) >= rules().intEventsToOpen and own(ARR_BIKES[intBike + 1]):
			objOut.arrNews.append("The %s is open, here and outside the campaign" % MotorbikeController.ARR_CLASS_NAMES[ARR_BIKES[intBike + 1]].to_lower())
	if bolAllDid and not bolFinalWas:
		intExtraRides += 1
	if not objNow.bolFinal and final_open() and not bolFinalWas:
		objOut.arrNews.append("The %s final is open" % Seasons.ARR_NAMES[intSeason].to_lower())
	save()


## The player gave up a ride that had begun: that is a try too.
static func count_left() -> void:
	var objHad: Result = result(objNow)
	if objNow.bolFinal or objHad.counts():
		return
	_dicResults[objNow.strKey] = objHad
	_count_try(objHad)
	save()


static func _count_try(objHad: Result) -> void:
	objHad.intTries += 1


static func _about_next_try() -> String:
	var fltExtra: float = extra_help(objNow)
	if fltExtra <= 0.0:
		var intLeft: int = rules().intTriesBeforeExtra - result(objNow).intTries
		return "No medal this time. After %d more tr%s there is more riding help" % [intLeft, "y" if intLeft == 1 else "ies"]
	return "No medal this time. Next time there is riding help up to %.2f, for a bronze at best" % most_help(objNow)


# ---------------------------------------------------------------- vehicles

## May this vehicle be ridden outside the campaign?
static func is_open(intClass: int) -> bool:
	_read()
	return GameSettings.bolUnlockAll or not ARR_EARNED.has(intClass) or _arrOwned.has(intClass)


static func has_white_helmet() -> bool:
	_read()
	return bolWhiteHelmet


## It is the player's from now on. False if it was already.
static func own(intClass: int) -> bool:
	_read()
	if _arrOwned.has(intClass):
		return false
	_arrOwned.append(intClass)
	return true


## If the vehicle the player last chose is closed: the first bike in its place.
static func mind_locks() -> void:
	if not is_on() and not is_open(GameSettings.intBike):
		GameSettings.intBike = ARR_BIKES[0]


# ---------------------------------------------------------------- the file

static func _name_of(intClass: int) -> String:
	return MotorbikeController.ARR_CLASS_NAMES[intClass].to_lower().replace(" ", "_")


static func save() -> void:
	var cfgFile: ConfigFile = ConfigFile.new()
	cfgFile.set_value("campaign", "year", intYear)
	cfgFile.set_value("campaign", "season", int(intSeason))
	cfgFile.set_value("campaign", "extra_rides", intExtraRides)
	cfgFile.set_value("campaign", "white_helmet", bolWhiteHelmet)
	var arrNames: Array[String] = []
	for intClass: int in _arrOwned:
		arrNames.append(_name_of(intClass))
	cfgFile.set_value("campaign", "vehicles", arrNames)
	for strKey: String in _dicResults:
		var objOne: Result = _dicResults[strKey]
		cfgFile.set_value(strKey, "medal", int(objOne.enmMedal))
		cfgFile.set_value(strKey, "tries", objOne.intTries)
		cfgFile.set_value(strKey, "route", objOne.intRoute)
		cfgFile.set_value(strKey, "backwards", objOne.bolBack)
		cfgFile.set_value(strKey, "time", objOne.fltTime)
		cfgFile.set_value(strKey, "place", objOne.intPlace)
	var intError: Error = cfgFile.save(strFile)
	if intError != OK:
		push_warning("Campaign: could not save %s (%s)" % [strFile, error_string(intError)])


static func _read() -> void:
	if not _bolRead:
		read()


## Everything as it was saved, or a new campaign. Anything that makes no sense is left out.
static func read() -> void:
	_bolRead = true
	intYear = 1
	intSeason = Seasons.Season.SPRING
	intExtraRides = 0
	bolWhiteHelmet = false
	_dicResults.clear()
	_arrOwned.clear()
	var cfgFile: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(strFile) or cfgFile.load(strFile) != OK:
		return
	intExtraRides = _whole(cfgFile, "campaign", "extra_rides", 0, 1000)
	bolWhiteHelmet = is_same(cfgFile.get_value("campaign", "white_helmet", false), true)
	var varNames: Variant = cfgFile.get_value("campaign", "vehicles", [])
	for intClass: int in ARR_EARNED:
		if varNames is Array and (varNames as Array).has(_name_of(intClass)):
			_arrOwned.append(intClass)
	for objEvent: Event in events() + ([final_on(ARR_BIKES[0])] as Array[Event]):
		if not cfgFile.has_section(objEvent.strKey):
			continue
		var objOne: Result = Result.new()
		objOne.enmMedal = _whole(cfgFile, objEvent.strKey, "medal", 0, Medal.GOLD) as Medal
		objOne.intTries = _whole(cfgFile, objEvent.strKey, "tries", 0, 1000)
		objOne.intRoute = _whole(cfgFile, objEvent.strKey, "route", -1, route_names().size() - 1)
		objOne.bolBack = is_same(cfgFile.get_value(objEvent.strKey, "backwards", false), true)
		objOne.intPlace = _whole(cfgFile, objEvent.strKey, "place", 0, 100)
		var varTime: Variant = cfgFile.get_value(objEvent.strKey, "time", 0.0)
		objOne.fltTime = float(varTime) if varTime is float and is_finite(varTime) and varTime > 0.0 else 0.0
		_dicResults[objEvent.strKey] = objOne
	for intBike: int in range(1, ARR_BIKES.size()): # (Should the rules have become easier since.)
		if counted(intBike - 1) >= rules().intEventsToOpen and not _arrOwned.has(ARR_BIKES[intBike]):
			_arrOwned.append(ARR_BIKES[intBike])


static func _whole(cfgFile: ConfigFile, strPart: String, strName: String, intUsual: int, intMost: int) -> int:
	var varValue: Variant = cfgFile.get_value(strPart, strName, intUsual)
	return int(varValue) if varValue is int and int(varValue) >= 0 and int(varValue) <= intMost else intUsual
