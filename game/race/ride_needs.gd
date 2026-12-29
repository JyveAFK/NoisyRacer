class_name RideNeeds
extends RefCounted
## What a rider has to look after in an event with stops: fuel, tyres and the toilet. All of them go by the distance ridden,
## as shares of the event, so that they come out the same on a short route and a long one. Out of fuel the engine only
## just turns over (FLT_CRAWL), worn tyres hold less, and a rider who needs the toilet gets a little unsteady.
##
## Drop it in: RaceEvent gives each rider one (RoadBike.objNeeds), with its numbers from the Race node. RoadBike calls ride()
## as it goes, and serve() while it stands in the bay (PitBay) with a job wanted. PitHud shows it.

enum Tyre { ROAD, WET }
enum Job { FUEL, ROAD_TYRES, WET_TYRES, TOILET }

const ARR_TYRE_NAMES: Array[String] = ["Road tyres", "Wet tyres"]
## Without fuel it goes no faster than this (m/s): 30 mph.
const FLT_CRAWL: float = 13.4
## What a tank lasts on top of the laps it is for (laps), and how much it uses with the throttle shut (x) and open (y), against
## the usual. The first is enough that nobody gets through on one tank.
const FLT_SPARE: float = 0.25
const VC2_BURN: Vector2 = Vector2(0.88, 1.08)
## How fast tyres wear with none of their grip used (x) and all of it (y), against the usual.
const VC2_WEAR: Vector2 = Vector2(0.7, 1.3)
## A wet tyre holds this much more or less than a road tyre: on a dry road (x), and on a soaked one (y), which leaves road
## tyres FLT_SOAKED of their grip. On a dry road it also wears this many times as fast.
const VC2_WET: Vector2 = Vector2(0.9, 1.2)
const FLT_SOAKED: float = 0.75
const FLT_WET_WEAR: float = 2.5
## From this much need the rider gets unsteady: how much of full lean that is at the worst.
const FLT_PRESSING: float = 0.6
const FLT_SWAY: float = 0.07
## Shares of the toilet stop: until here on the way there, and from here on the way back.
const VC2_AWAY: Vector2 = Vector2(0.35, 0.65)

## Seconds for each Job; the first is for a whole tank.
var fltTimes: PackedFloat32Array = PackedFloat32Array([8.0, 6.0, 6.0, 5.0])
## The grip worn out tyres have left, the share of the event that a set lasts, and the share at which the toilet is pressing.
var fltWornGrip: float = 0.85
var fltTyresLast: float = 1.25
var fltPressingAt: float = 0.55

## All of these go from 0 to 1.
var fltFuel: float = 1.0
var fltWear: float = 0.0
var fltToilet: float = 0.0
var enmTyre: Tyre = Tyre.ROAD
## How far each Job has got; for the fuel see fltFuel.
var fltDone: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## The one being done now, or -1.
var intDoing: int = -1
## For the results: how often it stopped, and how long it stood there (s).
var intStops: int = 0
var fltStood: float = 0.0

var _fltLap: float = 1000.0
## How much of a lap past the line the stop is, where that is enough to matter (a racetrack's pit lane).
var fltPart: float = 0.0

var _intLaps: int = 3
var _bolStopped: bool = false                  # this visit has been counted
var _fltClock: float = 0.0


## For an event of so many laps this long (m), on a road that leaves tyres this share of their grip.
func setup(fltLap: float, intLaps: int, fltSurface: float, fltPitPart: float = 0.0) -> void:
	_fltLap = maxf(fltLap, 1.0)
	_intLaps = intLaps
	fltPart = fltPitPart
	enmTyre = suits(fltSurface)


## The laps a full tank lasts: half of them and a little over, but always enough to choose between two laps at least for the
## only stop, as the bay is only passed once a lap. Where a racetrack has its pit lane part
## of a lap past the line, or before it (below 0), a tank lasts that much longer.
static func tank_laps(intLaps: int, fltPitPart: float = 0.0) -> float:
	return float(floori(float(intLaps) * 0.5)) + 1.0 + FLT_SPARE + absf(fltPitPart)


func tank() -> float:
	return tank_laps(_intLaps, fltPart)


## How many more laps the fuel lasts at the usual pace.
func laps_left() -> float:
	return fltFuel * tank()


## The tyres to be on when the road leaves this share of the grip.
static func suits(fltSurface: float) -> Tyre:
	return Tyre.WET if _wet_hold(fltSurface) > 1.0 else Tyre.ROAD


static func _wet_hold(fltSurface: float) -> float:
	return clampf(remap(fltSurface, 1.0, FLT_SOAKED, VC2_WET.x, VC2_WET.y), VC2_WET.x, VC2_WET.y)


## What the tyres make of their grip, against new road tyres.
func hold(fltSurface: float) -> float:
	return lerpf(1.0, fltWornGrip, fltWear) * (_wet_hold(fltSurface) if enmTyre == Tyre.WET else 1.0)


func is_empty() -> bool:
	return fltFuel <= 0.0


## How far this pushes the bars from where the rider wants them, as a share of full lean.
func sway() -> float:
	var fltHow: float = FLT_SWAY * smoothstep(FLT_PRESSING, 1.0, fltToilet)
	return fltHow * (sin(_fltClock * 1.7) + 0.5 * sin(_fltClock * 2.9 + 1.0)) if fltHow > 0.0 else 0.0


## Another so many metres, with the throttle this far open and this share of the tyres' grip in use.
func ride(fltMetres: float, fltThrottle: float, fltGripUsed: float, fltSurface: float, fltDelta: float) -> void:
	_fltClock += fltDelta
	var fltAll: float = fltMetres / (_fltLap * float(_intLaps))
	fltFuel = maxf(fltFuel - fltMetres / (_fltLap * tank()) * lerpf(VC2_BURN.x, VC2_BURN.y, fltThrottle), 0.0)
	var fltWears: float = lerpf(VC2_WEAR.x, VC2_WEAR.y, clampf(fltGripUsed, 0.0, 1.0))
	if enmTyre == Tyre.WET:
		fltWears *= lerpf(FLT_WET_WEAR, 1.0, clampf(remap(fltSurface, 1.0, FLT_SOAKED, 0.0, 1.0), 0.0, 1.0))
	fltWear = minf(fltWear + fltAll / fltTyresLast * fltWears, 1.0)
	fltToilet = minf(fltToilet + fltAll * FLT_PRESSING / fltPressingAt, 1.0)


# ---------------------------------------------------------------- in the bay

## Is there anything to do for this Job?
func can_do(intJob: int) -> bool:
	match intJob:
		Job.FUEL:
			return fltFuel < 1.0
		Job.ROAD_TYRES:
			return enmTyre != Tyre.ROAD or fltWear > 0.01
		Job.WET_TYRES:
			return enmTyre != Tyre.WET or fltWear > 0.01
		Job.TOILET:
			return fltToilet > 0.02
	return false


## How far a Job has got, 0 to 1.
func share(intJob: int) -> float:
	return fltFuel if intJob == Job.FUEL else fltDone[intJob]


## Standing in the bay for this long, with this Job held on to, or -1 for none. True when that finished it. Letting go keeps
## what is done of the tyres; a rider who has not got to the toilet yet turns round.
func serve(intJob: int, fltDelta: float) -> bool:
	fltStood += fltDelta
	if is_away(): # One thing at a time.
		var bolOn: bool = intJob == Job.TOILET or fltDone[Job.TOILET] >= 0.5
		intJob = Job.TOILET
		if not bolOn:
			intDoing = -1
			fltDone[Job.TOILET] = maxf(fltDone[Job.TOILET] - fltDelta / fltTimes[Job.TOILET], 0.0)
			return false
	if intJob < 0 or not can_do(intJob):
		intDoing = -1
		return false
	intDoing = intJob
	if not _bolStopped:
		_bolStopped = true
		intStops += 1
	if intJob == Job.FUEL:
		fltFuel = minf(fltFuel + fltDelta / fltTimes[Job.FUEL], 1.0)
		return fltFuel >= 1.0
	fltDone[intJob] += fltDelta / fltTimes[intJob]
	if fltDone[intJob] < 1.0:
		return false
	fltDone[intJob] = 0.0
	intDoing = -1
	if intJob == Job.TOILET:
		fltToilet = 0.0
	else:
		enmTyre = Tyre.ROAD if intJob == Job.ROAD_TYRES else Tyre.WET
		fltWear = 0.0
		fltDone[Job.ROAD_TYRES] = 0.0
		fltDone[Job.WET_TYRES] = 0.0
	return true


## The rider is off the bike: it stays where it is.
func is_away() -> bool:
	return fltDone[Job.TOILET] > 0.0


## How far towards the toilet the rider is: 0 on the bike, 1 there.
func away() -> float:
	var fltNow: float = fltDone[Job.TOILET]
	return minf(fltNow / VC2_AWAY.x, 1.0) if fltNow < 0.5 else minf((1.0 - fltNow) / (1.0 - VC2_AWAY.y), 1.0)


## Out of the bay, or after a crash: what was begun is lost.
func leave() -> void:
	intDoing = -1
	_bolStopped = false
	for intJob: int in fltDone.size():
		fltDone[intJob] = 0.0
