class_name RoadJunction
extends RefCounted
## The shape of one junction: where its tarmac ends, how each corner is rounded, which two roads are the
## main one and which give way. The tarmac, kerbs, painted lines, barriers and the bike all ask this, so
## they agree. Every road's own strip stops fltTurn metres out; inside that is all here.
##
## Drop it in: you don't; RoadNet makes one for each of its nodes (RoadNet.arrJunctions).

enum Surface { NONE, TARMAC, PATH }

## Pavement behind the kerb in a town and in a village, and the kerb alone elsewhere (m).
const FLT_PATH_TOWN: float = 2.0
const FLT_PATH_VILLAGE: float = 1.6
const FLT_KERB: float = 0.26
## The bike is lifted onto the pavement over this far, so a kerb is a bump and not a ramp to fly off, and
## down again to the grass behind it over the second (m).
const FLT_UP: float = 0.8
const FLT_DOWN: float = 2.0
## An edge that turns more than this (degrees) is a long curve, and gets a painted kerb where people live.
const FLT_PAINTED: float = 30.0

var intNode: int = 0
var vc3At: Vector3 = Vector3.ZERO
## How far from its middle the corners begin (m).
var fltTurn: float = RoadRoute.FLT_TURN
## The ends of roads here, in order round it: {"road", "start"} as RoadNet.roads_at() gives them.
var arrEnds: Array[Dictionary] = []
## For each end, the middle of its road where the strip stops.
var vc3Ways: PackedVector3Array = PackedVector3Array()
## The two ends that line up best: the main road. The others give way to it.
var intMainA: int = 0
var intMainB: int = 0
## Is it in a town or village, and how wide its pavement is.
var bolBuiltUp: bool = false
var fltPath: float = FLT_KERB

var _vc2Tarmac: PackedVector2Array = PackedVector2Array()
var _vc2Path: PackedVector2Array = PackedVector2Array()
var _vc2Slope: PackedVector2Array = PackedVector2Array()


func setup(objNet: RoadNet, intAt: int) -> void:
	intNode = intAt
	vc3At = objNet.arrNodes[intAt].at
	fltTurn = RoadNet.turn_of(objNet.arrNodes[intAt])
	arrEnds = objNet.roads_at(intAt)
	arrEnds.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return _angle(objNet.out_of(dicA, fltTurn)) < _angle(objNet.out_of(dicB, fltTurn)))
	for dicEnd: Dictionary in arrEnds:
		vc3Ways.append(objNet.out_of(dicEnd, fltTurn))
	var fltBest: float = -1.0
	for intA: int in vc3Ways.size():
		for intB: int in range(intA + 1, vc3Ways.size()):
			var fltBetween: float = absf(angle_difference(_angle(vc3Ways[intA]), _angle(vc3Ways[intB])))
			if next(intA) == intB or next(intB) == intA: # Of two as good, the one with every side road on one side.
				fltBetween += 0.1
			if fltBetween > fltBest:
				fltBest = fltBetween
				intMainA = intA
				intMainB = intB
	var objRoad: RoadLine = objNet.arrRoads[int(arrEnds[0].road)]
	var intKind: RoadSides.Kind = objNet.objSides.kind_at(int(arrEnds[0].road), 0.0 if bool(arrEnds[0].start) else objRoad.length())
	bolBuiltUp = RoadSides.is_built_up(intKind)
	if bolBuiltUp:
		fltPath = FLT_PATH_TOWN if intKind == RoadSides.Kind.TOWN else FLT_PATH_VILLAGE
	_vc2Tarmac = outline(0.0)
	_vc2Path = outline(fltPath)
	_vc2Slope = outline(fltPath + FLT_DOWN)


func _angle(vc3Way: Vector3) -> float:
	return atan2(vc3Way.z - vc3At.z, vc3Way.x - vc3At.x)


## Which way out of the junction this end goes, seen from above.
func way_out(intEnd: int) -> Vector2:
	return Vector2(vc3Ways[intEnd].x - vc3At.x, vc3Ways[intEnd].z - vc3At.z).normalized()


## How far round it is from one end to another, in the order they are listed (radians, 0 to TAU).
func between(intA: int, intB: int) -> float:
	return fposmod(_angle(vc3Ways[intB]) - _angle(vc3Ways[intA]), TAU)


## The edge of a road that turns here from one end to another, on the side the ends are listed towards,
## moved fltOut metres away from its tarmac (or onto it, below 0).
func edge(intA: int, intB: int, fltOut: float, intSteps: int = 24) -> PackedVector3Array:
	var fltFar: float = RoadNet.FLT_HALF_WIDTH + fltOut
	var fltRound: float = between(intA, intB)
	if goes_straight(intA, intB):
		var vc3Line: PackedVector3Array = PackedVector3Array()
		var vc2A: Vector2 = way_out(intA).orthogonal() * -fltFar
		var vc2B: Vector2 = way_out(intB).orthogonal() * fltFar
		for intStep: int in intSteps + 1:
			var fltPart: float = float(intStep) / float(intSteps)
			vc3Line.append((vc3Ways[intA] + Vector3(vc2A.x, 0.0, vc2A.y)).lerp(vc3Ways[intB] + Vector3(vc2B.x, 0.0, vc2B.y), fltPart))
		return vc3Line
	return RoadNet.corner(vc3At, vc3Ways[intA], vc3Ways[intB], fltFar if fltRound < PI else -fltFar, intSteps)


## The next end round from this one: the corner between them is edge(intEnd, next(intEnd), ...).
func next(intEnd: int) -> int:
	return (intEnd + 1) % arrEnds.size()


## All the edges one after the other: the whole junction, this much bigger than its tarmac.
func outline(fltOut: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	for intEnd: int in arrEnds.size():
		for vc3Point: Vector3 in edge(intEnd, next(intEnd), fltOut):
			vc2Out.append(Vector2(vc3Point.x, vc3Point.z))
	return vc2Out


## Does the main road keep straight past this end, so that it has to give way?
func gives_way(intEnd: int) -> bool:
	return arrEnds.size() > 2 and intEnd != intMainA and intEnd != intMainB


## Is the way from one end to another as good as straight on?
func goes_straight(intA: int, intB: int) -> bool:
	return absf(between(intA, intB) - PI) < deg_to_rad(3.1) # (A little more than RoadNet.corner() needs.)


## A painted kerb between this end and the next?
func is_painted(intEnd: int) -> bool:
	return bolBuiltUp and absf(between(intEnd, next(intEnd)) - PI) > deg_to_rad(FLT_PAINTED)


func surface(fltX: float, fltZ: float) -> Surface:
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	if is_in(vc2At, _vc2Tarmac):
		return Surface.TARMAC
	return Surface.PATH if is_in(vc2At, _vc2Path) else Surface.NONE


## Is this point inside that outline? (Not Geometry2D.is_point_in_polygon(): so far from the island's middle it is
## wrong for a point now and then, and on the tarmac each of those would be a bump under the bike.)
static func is_in(vc2At: Vector2, vc2Outline: PackedVector2Array) -> bool:
	var bolIn: bool = false
	var vc2A: Vector2 = vc2Outline[vc2Outline.size() - 1] - vc2At
	for vc2Point: Vector2 in vc2Outline:
		var vc2B: Vector2 = vc2Point - vc2At
		if (vc2A.y > 0.0) != (vc2B.y > 0.0) and vc2A.x - vc2A.y * (vc2B.x - vc2A.x) / (vc2B.y - vc2A.y) > 0.0:
			bolIn = not bolIn
		vc2A = vc2B
	return bolIn


## Is this on the junction, its pavement or the slope down from it?
func is_over(fltX: float, fltZ: float) -> bool:
	return is_in(Vector2(fltX, fltZ), _vc2Slope)


## The height the bike rides at there, where fltLand is the ground's own.
func height(fltX: float, fltZ: float, fltLand: float) -> float:
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	if is_in(vc2At, _vc2Tarmac):
		return vc3At.y
	var fltOff: float = INF
	for intPoint: int in _vc2Tarmac.size():
		fltOff = minf(fltOff, Geometry2D.get_closest_point_to_segment(vc2At, _vc2Tarmac[intPoint], _vc2Tarmac[(intPoint + 1) % _vc2Tarmac.size()]).distance_squared_to(vc2At))
	fltOff = sqrt(fltOff)
	var fltUp: float = RoadSides.FLT_PATH_HIGH * clampf(fltOff / FLT_UP, 0.0, 1.0) if bolBuiltUp else 0.0
	return lerpf(vc3At.y + fltUp, fltLand, clampf((fltOff - fltPath) / FLT_DOWN, 0.0, 1.0))


## The end this road has here, or -1.
func end_of(intRoad: int) -> int:
	for intEnd: int in arrEnds.size():
		if int(arrEnds[intEnd].road) == intRoad:
			return intEnd
	return -1
