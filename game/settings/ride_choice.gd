class_name RideChoice
extends RefCounted
## What to ride, all of it together: the land, route, kind of event, bike, light, season and weather. The campaign puts its own in
## place of the player's with this, and the player's back afterwards; GameSettings goes on saving the player's meanwhile.
##
## Drop it in: now() copies what GameSettings has, use() puts it there.

var intSeed: int
var strPlace: String
var intRoute: int
var strPlaceRoute: String
var bolBack: bool
var bolFree: bool
var intBike: int
var intEvent: int
var intLaps: int
var fltRivals: float
var bolStops: bool
var intTime: int
var intSeason: int
var intWeather: int


static func now() -> RideChoice:
	var objNew: RideChoice = RideChoice.new()
	objNew.intSeed = GameSettings.intSeed
	objNew.strPlace = GameSettings.strPlace
	objNew.intRoute = GameSettings.intRoute
	objNew.strPlaceRoute = GameSettings.strPlaceRoute
	objNew.bolBack = GameSettings.bolBack
	objNew.bolFree = GameSettings.bolFree
	objNew.intBike = GameSettings.intBike
	objNew.intEvent = GameSettings.intEvent
	objNew.intLaps = GameSettings.intLaps
	objNew.fltRivals = GameSettings.fltRivals
	objNew.bolStops = GameSettings.bolStops
	objNew.intTime = GameSettings.intTime
	objNew.intSeason = GameSettings.intSeason
	objNew.intWeather = GameSettings.intWeather
	return objNew


func use() -> void:
	GameSettings.intSeed = intSeed
	GameSettings.strPlace = strPlace
	GameSettings.intRoute = intRoute
	GameSettings.strPlaceRoute = strPlaceRoute
	GameSettings.bolBack = bolBack
	GameSettings.bolFree = bolFree
	GameSettings.intBike = intBike
	GameSettings.intEvent = intEvent
	GameSettings.intLaps = intLaps
	GameSettings.fltRivals = fltRivals
	GameSettings.bolStops = bolStops
	GameSettings.intTime = intTime
	GameSettings.intSeason = intSeason
	GameSettings.intWeather = intWeather
