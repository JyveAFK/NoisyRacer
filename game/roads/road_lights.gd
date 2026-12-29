class_name RoadLights
extends RefCounted
## The traffic lights of one junction: which roads are green together and for how long, how far out one stops on each
## road, and where the poles stand. Only to look at: nobody has to stop, and they are on in races too.
##
## Drop it in: you don't; RoadJunction makes one (objLights) for a node with "lights" (from a map file, or IslandRoads). RoadPaint paints the stop lines,
## RoadIslandMesh builds the poles, and shaders/traffic_lights.gdshader lights the lamps by RoadSideView's clock.

## What a road is shown, in the UK's order.
enum Lamps { RED, RED_AMBER, GREEN, AMBER }

## How long each lasts (s): green for the main road and for the others, and all red before the next road's turn. (Whole seconds.)
const FLT_RED_AMBER: float = 2.0
const FLT_GREEN_MAIN: float = 14.0
const FLT_GREEN_SIDE: float = 9.0
const FLT_AMBER: float = 3.0
const FLT_ALL_RED: float = 2.0
## Two roads that come this near to being opposite each other (degrees) are green together.
const FLT_OPPOSITE: float = 35.0
## The stop line: this far back from where the other roads' tarmac begins, at least this far inside the junction's edge
## (m), how much wider than its road the tarmac may be there, and how thick it is.
const FLT_BACK: float = 2.4
const FLT_INSIDE: float = 0.5
const FLT_WIDER: float = 2.5
const FLT_STOP_LINE: float = 0.3
## The poles: how far behind the kerb, past the stop line, how near a bike's middle can come and how high (m).
const FLT_BEHIND_KERB: float = 0.45
const FLT_PAST_LINE: float = 0.8
const FLT_ROOM: float = 0.45
const FLT_HIGH: float = 3.45
## In a big city the lamps lie side by side on an arm over the road: how long that is, and how high (m).
const FLT_ARM: float = 3.4
const FLT_ARM_HIGH: float = 5.5


## A pole with one head of three lamps.
class Pole:
	var vc3At: Vector3 = Vector3.ZERO
	## Level, towards the riders who look at it.
	var vc3Facing: Vector3 = Vector3.BACK
	## The end of the junction those riders come from.
	var intEnd: int = 0
	## In a big city: how far its lamps are from the pole, to the right as one looks at it.
	var fltArm: float = 0.0


## For each end of the junction: which turn it has, and how far from the junction's middle its stop line is (m).
var intTurns: PackedInt32Array = PackedInt32Array()
var fltStops: PackedFloat32Array = PackedFloat32Array()
## In a big city, how far from the junction's middle the middle of the zebra crossing is, or -1 without room for one.
var fltZebras: PackedFloat32Array = PackedFloat32Array()
## From the middle of the road to the kerb on the left there (m).
var fltKerbs: PackedFloat32Array = PackedFloat32Array()
var arrPoles: Array[Pole] = []
## When each turn's red and amber begins, how long its green is, and how long it takes until all begins again (s).
var fltBegins: PackedFloat32Array = PackedFloat32Array()
var fltGreens: PackedFloat32Array = PackedFloat32Array()
var fltRound: float = 0.0


## After the junction knows its shape.
func setup(objJunction: RoadJunction) -> void:
	_share_turns(objJunction)
	for intEnd: int in objJunction.arrEnds.size():
		fltZebras.append(-1.0)
		if CityLook.bolOn and objJunction.fltHalves[intEnd] > RoadNet.FLT_HALF_WIDTH - 0.5:
			var fltZebra: float = _stop_at(objJunction, intEnd) + CityLook.FLT_ZEBRA * 0.5 - 0.8
			if fltZebra + CityLook.FLT_ZEBRA_STOP <= objJunction.mouth(intEnd) - FLT_INSIDE:
				fltZebras[intEnd] = fltZebra
		fltStops.append(_stop_at(objJunction, intEnd) if fltZebras[intEnd] < 0.0 else fltZebras[intEnd] + CityLook.FLT_ZEBRA_STOP)
		fltKerbs.append(_kerb_at(objJunction, intEnd, fltStops[intEnd]))
	for intEnd: int in objJunction.arrEnds.size():
		_put_poles(objJunction, intEnd)


## What riders from this end see after so many seconds.
func shown(intEnd: int, fltClock: float) -> Lamps:
	var fltIn: float = fposmod(fltClock - fltBegins[intTurns[intEnd]], fltRound)
	var fltGreen: float = fltGreens[intTurns[intEnd]]
	if fltIn < FLT_RED_AMBER:
		return Lamps.RED_AMBER if not CityLook.bolOn else Lamps.GREEN
	if fltIn < FLT_RED_AMBER + fltGreen:
		return Lamps.GREEN
	return Lamps.AMBER if fltIn < FLT_RED_AMBER + fltGreen + FLT_AMBER else Lamps.RED


## The main road first, then roads opposite each other together, and any other by itself.
func _share_turns(objJunction: RoadJunction) -> void:
	var intEnds: int = objJunction.arrEnds.size()
	intTurns.resize(intEnds)
	intTurns.fill(-1)
	intTurns[objJunction.intMainA] = 0
	intTurns[objJunction.intMainB] = 0
	var intCount: int = 1
	for intEnd: int in intEnds:
		if intTurns[intEnd] >= 0:
			continue
		var intBest: int = -1
		var fltBest: float = deg_to_rad(FLT_OPPOSITE)
		for intOther: int in range(intEnd + 1, intEnds):
			var fltOff: float = absf(objJunction.between(intEnd, intOther) - PI)
			if intTurns[intOther] < 0 and fltOff < fltBest:
				intBest = intOther
				fltBest = fltOff
		intTurns[intEnd] = intCount
		if intBest >= 0:
			intTurns[intBest] = intCount
		intCount += 1
	var fltAt: float = float(objJunction.intNode * 7 % 30) # (So that they do not all change at once.)
	for intTurn: int in intCount:
		fltBegins.append(fltAt)
		fltGreens.append(FLT_GREEN_MAIN if intTurn == 0 else FLT_GREEN_SIDE)
		var fltLong: float = FLT_RED_AMBER + fltGreens[intTurn] + FLT_AMBER + FLT_ALL_RED
		fltAt += fltLong
		fltRound += fltLong


## Back from every other road that cuts across this one.
static func _stop_at(objJunction: RoadJunction, intEnd: int) -> float:
	var fltFar: float = 0.0
	for intOther: int in objJunction.arrEnds.size():
		var fltBetween: float = objJunction.between(intEnd, intOther)
		if intOther != intEnd and absf(sin(fltBetween)) > 0.35:
			fltFar = maxf(fltFar, (objJunction.fltHalves[intOther] + objJunction.fltHalves[intEnd] * maxf(cos(fltBetween), 0.0)) / absf(sin(fltBetween)))
	var fltMost: float = objJunction.mouth(intEnd) - FLT_INSIDE
	var fltStop: float = fltFar + FLT_BACK
	while fltStop < fltMost and _kerb_at(objJunction, intEnd, fltStop) > objJunction.fltHalves[intEnd] + FLT_WIDER:
		fltStop += 0.5
	return minf(fltStop, fltMost)


## From the middle of a road to the kerb on the left of those who come in, this far from the junction's middle (m).
static func _kerb_at(objJunction: RoadJunction, intEnd: int, fltAway: float) -> float:
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	var vc2At: Vector2 = Vector2(objJunction.vc3At.x, objJunction.vc3At.z) + vc2Out * fltAway
	var vc2Left: Vector2 = Vector2(-vc2Out.y, vc2Out.x)
	var fltKerb: float = objJunction.fltHalves[intEnd] - 0.2
	while fltKerb < objJunction.fltHalves[intEnd] + FLT_WIDER + 0.5 and objJunction.surface(vc2At.x + vc2Left.x * (fltKerb + 0.1), vc2At.y + vc2Left.y * (fltKerb + 0.1)) == RoadJunction.Surface.TARMAC:
		fltKerb += 0.1
	return fltKerb


## One on the left at the stop line, and one across the junction, ahead to the right.
func _put_poles(objJunction: RoadJunction, intEnd: int) -> void:
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	var vc2Left: Vector2 = Vector2(-vc2Out.y, vc2Out.x)
	var vc2Middle: Vector2 = Vector2(objJunction.vc3At.x, objJunction.vc3At.z)
	var vc2Line: Vector2 = vc2Middle + vc2Out * (fltStops[intEnd] - FLT_PAST_LINE)
	_put(objJunction, intEnd, vc2Line + vc2Left * (objJunction.fltHalves[intEnd] - 0.5), vc2Left, 5.0, vc2Line)
	for fltTurn: float in [-0.55, -0.8, -0.3, 0.35, 0.7] if not CityLook.bolOn else [0.55, 0.8, 0.35, -0.35, -0.7]:
		if _put(objJunction, intEnd, vc2Middle, (-vc2Out).rotated(-fltTurn), objJunction.fltTurn + 3.0, vc2Line):
			return


## Stands one at the first place off the tarmac, this way from here. False if there is none.
func _put(objJunction: RoadJunction, intEnd: int, vc2From: Vector2, vc2Way: Vector2, fltMost: float, vc2Riders: Vector2) -> bool:
	var fltAway: float = 0.0
	while objJunction.surface(vc2From.x + vc2Way.x * fltAway, vc2From.y + vc2Way.y * fltAway) == RoadJunction.Surface.TARMAC:
		fltAway += 0.2
		if fltAway > fltMost:
			return false
	var vc2At: Vector2 = vc2From + vc2Way * fltAway
	while not _is_clear(objJunction, vc2At): # Square to the kerb it is less far than this way.
		fltAway += 0.1
		if fltAway > fltMost:
			return false
		vc2At = vc2From + vc2Way * fltAway
	var objPole: Pole = Pole.new()
	objPole.vc3At = Vector3(vc2At.x, objJunction.vc3At.y + (RoadSides.FLT_PATH_HIGH if objJunction.bolPaved else 0.0), vc2At.y)
	var vc2Out: Vector2 = objJunction.way_out(intEnd)
	var vc2Facing: Vector2 = (vc2Riders + vc2Out * 25.0 - vc2At).normalized()
	objPole.vc3Facing = Vector3(vc2Facing.x, 0.0, vc2Facing.y)
	objPole.intEnd = intEnd
	if CityLook.bolOn: # Towards the middle of the road.
		objPole.fltArm = -FLT_ARM * signf((vc2At - Vector2(objJunction.vc3At.x, objJunction.vc3At.z)).dot(Vector2(vc2Out.y, -vc2Out.x)))
	arrPoles.append(objPole)
	return true


## Is there no tarmac this near, neither the junction's nor that of the roads that go on from it, and no other pole?
func _is_clear(objJunction: RoadJunction, vc2At: Vector2) -> bool:
	for intSide: int in 8:
		var vc2Near: Vector2 = vc2At + Vector2.from_angle(float(intSide) * TAU / 8.0) * FLT_BEHIND_KERB
		if objJunction.surface(vc2Near.x, vc2Near.y) == RoadJunction.Surface.TARMAC:
			return false
	var vc2Off: Vector2 = vc2At - Vector2(objJunction.vc3At.x, objJunction.vc3At.z)
	for intEnd: int in objJunction.arrEnds.size():
		var vc2Out: Vector2 = objJunction.way_out(intEnd)
		if vc2Off.dot(vc2Out) > objJunction.mouth(intEnd) - 0.5 and absf(vc2Off.cross(vc2Out)) < objJunction.fltHalves[intEnd] + FLT_BEHIND_KERB:
			return false
	for objPole: Pole in arrPoles:
		if Vector2(objPole.vc3At.x, objPole.vc3At.z).distance_to(vc2At) < 1.0:
			return false
	return true


## What a bike going from one place to another runs into: as RoadJunction.hit().
func hit(vc3From: Vector3, vc3To: Vector3, fltUp: float) -> Vector2:
	if fltUp > FLT_HIGH:
		return Vector2.ZERO
	var vc2A: Vector2 = Vector2(vc3From.x, vc3From.z)
	for objPole: Pole in arrPoles:
		var vc2Pole: Vector2 = Vector2(objPole.vc3At.x, objPole.vc3At.z)
		if Geometry2D.get_closest_point_to_segment(vc2Pole, vc2A, Vector2(vc3To.x, vc3To.z)).distance_to(vc2Pole) < FLT_ROOM:
			return (vc2A - vc2Pole).normalized()
	return Vector2.ZERO
