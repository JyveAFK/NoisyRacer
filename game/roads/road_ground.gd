class_name RoadGround
extends RefCounted
## How the roads change the land: level under the tarmac and the verges, cut into banks above and
## built up on slopes below (but not on a bridge), and nothing at all more than FLT_REACH from a road. Beside a tunnel
## it goes steeply up again, for TunnelMesh to cover.
##
## Drop it in: you don't; RoadNet makes it and IslandSettings.height() asks it. The terrain builds
## its cells on several threads, and threads sharing one object queue up, so each gets its own
## thread_view() (the big arrays stay shared).
##
## The land is kept as short pieces of road in whole numbers (1/256 m), listed by the FLT_BUCKET
## square they could matter to.

const FLT_BUCKET: float = 64.0
const FLT_UNIT: float = 1.0 / 256.0
## Level this far either side of the middle (m): the finest ground squares are 2.7 m, and must
## never poke through the road's edge.
const FLT_FLAT: float = 7.5
## The same for a small lane, where hedges and caravans stand close.
const FLT_LANE_FLAT: float = 5.5
## And by a racetrack, for the barrier to stand on level ground.
const FLT_TRACK_FLAT: float = 10.0
## By one through the streets of a town there is less room.
const FLT_STREET_FLAT: float = 7.25
## Level round the middle of a junction (m).
const FLT_JUNCTION: float = 24.0
## And round a turning off a road that goes straight on: this share of how far out its corners begin.
const FLT_TURNING: float = 0.62
## Beyond this far from the middle of a road the land is its own again (m).
const FLT_REACH: float = 48.0
## The ground stays this far under the tarmac (m).
const FLT_UNDER: float = 0.12
## On a bridge the land is its own, as long as it is this far below the tarmac (m).
const FLT_BELOW: float = 1.6
## The banks at its two ends come forward below it for so far (m), then go down this steeply.
const FLT_UNDER_BRIDGE: float = 2.5
const FLT_BRIDGE_BANK: float = 1.1
## Beside water a road holds the ground up for so many metres past where it is level.
const FLT_HELD: float = 2.5
## Beside a tunnel the banks are so many times as steep.
const FLT_STEEP: float = 8.0
## Numbers kept for each piece: x, height, z of both ends, how far it is level, and on a bridge how far each end of it
## is from the bridge's nearest end (elsewhere -1, and -2 in a tunnel). For a banked bend also how much higher than the
## middle the right edge of the tarmac is at both ends, and how far out that edge is; elsewhere 0. A square's list has the
## pieces on bridges first.
const INT_EACH: int = 12
## In a banked bend the ground begins to climb this far in from the lower edge of the tarmac (m), so that it stays below it.
const FLT_BANK_IN: float = 1.6
const INT_TUNNEL: int = -300 # (Between -1 and -2, in units of FLT_UNIT.)

var _intWide: int = ceili(IslandMap.FLT_HALF_X * 2.0 / FLT_BUCKET)
var _intLong: int = ceili(IslandMap.FLT_HALF_Z * 2.0 / FLT_BUCKET)
## For every square: where its list starts in _intLists (the first number there is how many), or 0.
var _intSquares: PackedInt32Array = PackedInt32Array()
var _intLists: PackedInt32Array = PackedInt32Array()
var _intPieces: PackedInt32Array = PackedInt32Array()
## In the streets of a hilly town two parts of a circuit may run close together at quite different heights: the land then
## slopes from the one to the other. (Elsewhere it is halfway between, with a step at each.)
var _bolSlopes: bool = false


func setup(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary]) -> void:
	_intSquares.resize(_intWide * _intLong)
	_intLists.append(0)
	_bolSlopes = arrRoads.any(func(objRoad: RoadLine) -> bool: return objRoad.bolStreet)
	var dicSquares: Dictionary = {}
	for objRoad: RoadLine in arrRoads: # (First: see INT_EACH.)
		for vc2Bridge: Vector2 in objRoad.vc2Bridges:
			var intPieces: int = ceili((vc2Bridge.y - vc2Bridge.x) / objRoad.fltStep)
			for intPiece: int in intPieces:
				var vc2Along: Vector2 = Vector2(lerpf(vc2Bridge.x, vc2Bridge.y, float(intPiece) / float(intPieces)), lerpf(vc2Bridge.x, vc2Bridge.y, float(intPiece + 1) / float(intPieces)))
				var vc2Deep: Vector2 = (vc2Along - Vector2.ONE * vc2Bridge.x).min(Vector2.ONE * vc2Bridge.y - vc2Along).max(Vector2.ZERO)
				_add(objRoad.at(vc2Along.x), objRoad.at(vc2Along.y), FLT_FLAT + maxf(objRoad.half(vc2Along.x) - RoadNet.FLT_HALF_WIDTH, 0.0), dicSquares, vc2Deep)
	for objRoad: RoadLine in arrRoads:
		var intLast: int = objRoad.vc3Points.size() - 1
		var fltPlain: float = FLT_LANE_FLAT if objRoad.bolLane else (FLT_FLAT if not objRoad.bolTrack else FLT_STREET_FLAT if objRoad.bolStreet else FLT_TRACK_FLAT)
		var intNext: int = 0
		while intNext < intLast:
			var intPoint: int = intNext
			var bolBanked: bool = not objRoad.fltBank.is_empty() and RoadLine.is_in(objRoad.vc2Banks, float(intPoint) * objRoad.fltStep, objRoad.fltStep * 2.0)
			var intTo: int = mini(intPoint + (1 if bolBanked else 2), intLast) # (Shorter ones there: they follow the bend closely.)
			intNext = intTo
			var fltMiddle: float = float(intPoint + 1) * objRoad.fltStep
			if RoadLine.is_in(objRoad.vc2Bridges, float(intPoint) * objRoad.fltStep + 0.1, 0.0) and RoadLine.is_in(objRoad.vc2Bridges, float(intTo) * objRoad.fltStep - 0.1, 0.0):
				continue
			var fltFlat: float = fltPlain
			var fltBay: float = 0.0
			for intHere: int in range(intPoint, intTo + 1): # Room for wider tarmac and gravel.
				var fltAt: float = float(intHere) * objRoad.fltStep
				fltFlat = maxf(fltFlat, fltPlain - RoadNet.FLT_HALF_WIDTH + objRoad.half(fltAt) + maxf(objRoad.gravel(-1.0, fltAt), objRoad.gravel(1.0, fltAt)))
				fltBay = maxf(fltBay, maxf(objRoad.pit(-1.0, fltAt), objRoad.pit(1.0, fltAt)))
			# (Room for a bay only on its own side: what is level moves over by half of it.)
			_add(objRoad.vc3Points[intPoint] + _to_bay(objRoad, intPoint), objRoad.vc3Points[intTo] + _to_bay(objRoad, intTo), fltFlat + fltBay * 0.5, dicSquares, -Vector2.ONE * (2.0 if objRoad.in_tunnel(fltMiddle) else 1.0),
					Vector3(-objRoad.fltBank[intPoint], -objRoad.fltBank[intTo], 1.0) * objRoad.half(float(intPoint) * objRoad.fltStep) if bolBanked else Vector3.ZERO)
	for dicNode: Dictionary in arrNodes:
		if not dicNode.has("end"):
			var fltDisc: float = float(dicNode.turn) * FLT_TURNING if dicNode.has("turn") else FLT_JUNCTION
			_add(dicNode.at, dicNode.at, RoadJunction.size_of(dicNode) + 6.5 if RoadJunction.is_large(dicNode) else fltDisc, dicSquares)
	for objRoad: RoadLine in arrRoads: # The wide ways into a large roundabout.
		for bolStart: bool in [true, false]:
			var dicNode: Dictionary = arrNodes[objRoad.intFrom if bolStart else objRoad.intTo]
			if RoadJunction.is_large(dicNode):
				_add(dicNode.at, objRoad.at(RoadNet.turn_of(dicNode) if bolStart else objRoad.length() - RoadNet.turn_of(dicNode)), maxf(RoadJunction.flare_for(objRoad.lanes(bolStart).x), RoadJunction.flare_for(objRoad.lanes(bolStart).y)) + 4.0, dicSquares)
	for intSquare: int in dicSquares:
		var intList: PackedInt32Array = dicSquares[intSquare]
		_intSquares[intSquare] = _intLists.size()
		_intLists.append(intList.size())
		_intLists.append_array(intList)


## Half the width of a bay beside this point of a road, towards it.
static func _to_bay(objRoad: RoadLine, intPoint: int) -> Vector3:
	var fltAlong: float = float(intPoint) * objRoad.fltStep
	var fltRight: float = objRoad.pit(1.0, fltAlong) - objRoad.pit(-1.0, fltAlong)
	if fltRight == 0.0:
		return Vector3.ZERO
	var vc2Right: Vector2 = RoadSides._right(objRoad, fltAlong)
	return Vector3(vc2Right.x, 0.0, vc2Right.y) * fltRight * 0.5


func _add(vc3A: Vector3, vc3B: Vector3, fltFlat: float, dicSquares: Dictionary, vc2Deep: Vector2 = -Vector2.ONE, vc3Bank: Vector3 = Vector3.ZERO) -> void:
	var intPiece: int = _intPieces.size()
	for fltOne: float in [vc3A.x, vc3A.y, vc3A.z, vc3B.x, vc3B.y, vc3B.z, fltFlat]:
		_intPieces.append(roundi(fltOne / FLT_UNIT))
	_intPieces.append_array([roundi(vc2Deep.x / FLT_UNIT), roundi(vc2Deep.y / FLT_UNIT), roundi(vc3Bank.x / FLT_UNIT), roundi(vc3Bank.y / FLT_UNIT), roundi(vc3Bank.z / FLT_UNIT)])
	var fltReach: float = FLT_REACH + fltFlat - FLT_FLAT
	var intU0: int = floori((minf(vc3A.x, vc3B.x) - fltReach + IslandMap.FLT_HALF_X) / FLT_BUCKET)
	var intU1: int = floori((maxf(vc3A.x, vc3B.x) + fltReach + IslandMap.FLT_HALF_X) / FLT_BUCKET)
	var intV0: int = floori((minf(vc3A.z, vc3B.z) - fltReach + IslandMap.FLT_HALF_Z) / FLT_BUCKET)
	var intV1: int = floori((maxf(vc3A.z, vc3B.z) + fltReach + IslandMap.FLT_HALF_Z) / FLT_BUCKET)
	for intV: int in range(maxi(intV0, 0), mini(intV1, _intLong - 1) + 1):
		for intU: int in range(maxi(intU0, 0), mini(intU1, _intWide - 1) + 1):
			var intSquare: int = intV * _intWide + intU
			if not dicSquares.has(intSquare):
				dicSquares[intSquare] = PackedInt32Array()
			var intList: PackedInt32Array = dicSquares[intSquare]
			intList.append(intPiece)
			dicSquares[intSquare] = intList


## One for a single thread to use.
func thread_view() -> RoadGround:
	var objView: RoadGround = RoadGround.new()
	objView._intSquares = _intSquares
	objView._intLists = _intLists
	objView._intPieces = _intPieces
	objView._bolSlopes = _bolSlopes
	return objView


## Where the list for this spot starts, or 0 when no road is near.
func _list_at(fltX: float, fltZ: float) -> int:
	var intU: int = floori((fltX + IslandMap.FLT_HALF_X) / FLT_BUCKET)
	var intV: int = floori((fltZ + IslandMap.FLT_HALF_Z) / FLT_BUCKET)
	if intU < 0 or intV < 0 or intU >= _intWide or intV >= _intLong:
		return 0
	return _intSquares[intV * _intWide + intU]


## The ground here once the roads are cut in: fltLand is what it would be without them. Each piece
## of road says how far above and below itself the land may be at this distance.
func shape(fltX: float, fltZ: float, fltLand: float) -> float:
	var intList: int = _list_at(fltX, fltZ)
	if intList == 0:
		return fltLand
	var fltLeast: float = -INF
	var fltMost: float = INF
	var fltOutLeast: float = 0.0 # How far off the roads are that say so.
	var fltOutMost: float = 0.0
	var fltNear: float = INF
	var fltNearBed: float = 0.0
	var fltDeep: float = 0.0 # How far in from its ends this is, below or beside a bridge.
	var fltBridge: float = INF
	var fltBridgeBed: float = 0.0
	var bolOnBridge: bool = false
	for intItem: int in range(intList + 1, intList + 1 + _intLists[intList]):
		var intAt: int = _intLists[intItem]
		var fltAx: float = float(_intPieces[intAt]) * FLT_UNIT
		var fltAz: float = float(_intPieces[intAt + 2]) * FLT_UNIT
		var fltBx: float = float(_intPieces[intAt + 3]) * FLT_UNIT - fltAx
		var fltBz: float = float(_intPieces[intAt + 5]) * FLT_UNIT - fltAz
		var fltT: float = clampf(((fltX - fltAx) * fltBx + (fltZ - fltAz) * fltBz) / maxf(fltBx * fltBx + fltBz * fltBz, 0.0001), 0.0, 1.0)
		var fltOffX: float = fltAx + fltBx * fltT - fltX
		var fltOffZ: float = fltAz + fltBz * fltT - fltZ
		var fltFar: float = sqrt(fltOffX * fltOffX + fltOffZ * fltOffZ)
		var fltOut: float = fltFar - float(_intPieces[intAt + 6]) * FLT_UNIT
		if fltOut > FLT_REACH - FLT_FLAT:
			continue
		var fltBed: float = lerpf(float(_intPieces[intAt + 1]), float(_intPieces[intAt + 4]), fltT) * FLT_UNIT - FLT_UNDER
		if _intPieces[intAt + 11] > 0:
			fltBed += _bank_bed(intAt, fltT, (fltBx * -fltOffZ + fltBz * fltOffX) / maxf(sqrt(fltBx * fltBx + fltBz * fltBz), 0.0001))
		if _intPieces[intAt + 7] >= 0: # A bridge: the land only may not stand in its way.
			fltMost = minf(fltMost, fltBed - FLT_BELOW + 0.6 * maxf(fltOut, 0.0))
			if fltFar < fltBridge:
				fltBridge = fltFar
				fltBridgeBed = fltBed
				fltDeep = lerpf(float(_intPieces[intAt + 7]), float(_intPieces[intAt + 8]), fltT) * FLT_UNIT
				bolOnBridge = fltOut <= 0.0
			continue
		if fltDeep > FLT_UNDER_BRIDGE and fltBed > fltBridgeBed - 3.0: # The bank at its end.
			fltBed = maxf(fltBed - (fltDeep - FLT_UNDER_BRIDGE) * FLT_BRIDGE_BANK, minf(fltBed, fltLand))
		if fltDeep > 0.0 and bolOnBridge and fltBed > fltBridgeBed - 3.0: # A bridge that starts downhill, in a cutting.
			fltBed = minf(fltBed, fltBridgeBed)
		if fltOut <= 0.0: # On the level part: the nearest piece alone decides.
			if fltFar < fltNear:
				fltNear = fltFar
				fltNearBed = fltBed
			continue
		# A gentle foot, then a bank, then as steep as it needs to be.
		if _intPieces[intAt + 7] < INT_TUNNEL:
			fltOut *= FLT_STEEP
		var fltFree: float = 0.6 * fltOut * fltOut / (fltOut + 4.0) + fltOut * fltOut * fltOut * 0.0008
		if fltBed - fltFree > fltLeast:
			fltLeast = fltBed - fltFree
			fltOutLeast = fltOut
		if fltBed + fltFree < fltMost:
			fltMost = fltBed + fltFree
			fltOutMost = fltOut
	if fltNear < INF:
		return fltNearBed
	if fltLeast > fltMost and _bolSlopes:
		return lerpf(fltMost, fltLeast, fltOutMost / maxf(fltOutMost + fltOutLeast, 0.01))
	if fltLeast > fltMost: # Two roads disagree: share the difference.
		return (fltLeast + fltMost) * 0.5
	return clampf(fltLand, fltLeast, fltMost)


## How much higher than under the middle of the road the ground is here in a banked bend, fltAcross metres to the right of it.
func _bank_bed(intAt: int, fltT: float, fltAcross: float) -> float:
	var fltRight: float = lerpf(float(_intPieces[intAt + 9]), float(_intPieces[intAt + 10]), fltT) * FLT_UNIT
	var fltHalf: float = float(_intPieces[intAt + 11]) * FLT_UNIT
	var fltIn: float = fltHalf + fltAcross * signf(fltRight) # From the lower edge.
	return absf(fltRight) * (clampf((fltIn - FLT_BANK_IN) / (fltHalf * 2.0 - FLT_BANK_IN), 0.0, 1.0) * 2.0 - 1.0)


## 1 where a road holds the ground up, easing to 0 beside it. Not below or beside a bridge.
func held(fltX: float, fltZ: float) -> float:
	var intList: int = _list_at(fltX, fltZ)
	var fltNear: float = FLT_HELD
	for intItem: int in range(intList + 1, intList + 1 + _intLists[intList]):
		var intAt: int = _intLists[intItem]
		if _intPieces[intAt + 7] >= 0:
			continue
		var fltAx: float = float(_intPieces[intAt]) * FLT_UNIT
		var fltAz: float = float(_intPieces[intAt + 2]) * FLT_UNIT
		var fltBx: float = float(_intPieces[intAt + 3]) * FLT_UNIT - fltAx
		var fltBz: float = float(_intPieces[intAt + 5]) * FLT_UNIT - fltAz
		var fltT: float = clampf(((fltX - fltAx) * fltBx + (fltZ - fltAz) * fltBz) / maxf(fltBx * fltBx + fltBz * fltBz, 0.0001), 0.0, 1.0)
		var fltOffX: float = fltAx + fltBx * fltT - fltX
		var fltOffZ: float = fltAz + fltBz * fltT - fltZ
		fltNear = minf(fltNear, sqrt(fltOffX * fltOffX + fltOffZ * fltOffZ) - float(_intPieces[intAt + 6]) * FLT_UNIT)
	return 1.0 - maxf(fltNear, 0.0) / FLT_HELD


## The pieces of road within this many metres of a place, for distance_to(): from, to (x, z) and how much further out
## than usual the road is level. Quicker than asking distance() again and again about the same few metres.
func close_to(fltX: float, fltZ: float, fltMetres: float) -> PackedFloat32Array:
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	var intMore: int = maxi(ceili((fltMetres - FLT_REACH) / FLT_BUCKET), 0) # Each square's list reaches this far already.
	for intV: int in range(-intMore, intMore + 1):
		for intU: int in range(-intMore, intMore + 1):
			var intList: int = _list_at(fltX + float(intU) * FLT_BUCKET, fltZ + float(intV) * FLT_BUCKET)
			for intItem: int in range(intList + 1, intList + 1 + _intLists[intList]):
				var intAt: int = _intLists[intItem]
				var fltAx: float = float(_intPieces[intAt]) * FLT_UNIT
				var fltAz: float = float(_intPieces[intAt + 2]) * FLT_UNIT
				var fltBx: float = float(_intPieces[intAt + 3]) * FLT_UNIT
				var fltBz: float = float(_intPieces[intAt + 5]) * FLT_UNIT
				var fltWide: float = fltMetres + float(_intPieces[intAt + 6]) * FLT_UNIT - FLT_FLAT
				if minf(fltAx, fltBx) - fltX < fltWide and fltX - maxf(fltAx, fltBx) < fltWide and minf(fltAz, fltBz) - fltZ < fltWide and fltZ - maxf(fltAz, fltBz) < fltWide:
					fltOut.append_array([fltAx, fltAz, fltBx, fltBz, float(_intPieces[intAt + 6]) * FLT_UNIT - FLT_FLAT])
	return fltOut


## As distance(), to the pieces from close_to() alone.
static func distance_to(fltPieces: PackedFloat32Array, fltX: float, fltZ: float) -> float:
	var fltNear: float = FLT_REACH
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	for intItem: int in range(0, fltPieces.size(), 5):
		var vc2On: Vector2 = Geometry2D.get_closest_point_to_segment(vc2At, Vector2(fltPieces[intItem], fltPieces[intItem + 1]), Vector2(fltPieces[intItem + 2], fltPieces[intItem + 3]))
		fltNear = minf(fltNear, vc2On.distance_to(vc2At) - fltPieces[intItem + 4])
	return maxf(fltNear, 0.0)


## Metres to the middle of the nearest road (or to a junction's edge), at most FLT_REACH.
func distance(fltX: float, fltZ: float) -> float:
	var intList: int = _list_at(fltX, fltZ)
	if intList == 0:
		return FLT_REACH
	var fltNear: float = FLT_REACH
	for intItem: int in range(intList + 1, intList + 1 + _intLists[intList]):
		var intAt: int = _intLists[intItem]
		var fltAx: float = float(_intPieces[intAt]) * FLT_UNIT
		var fltAz: float = float(_intPieces[intAt + 2]) * FLT_UNIT
		var fltBx: float = float(_intPieces[intAt + 3]) * FLT_UNIT - fltAx
		var fltBz: float = float(_intPieces[intAt + 5]) * FLT_UNIT - fltAz
		var fltT: float = clampf(((fltX - fltAx) * fltBx + (fltZ - fltAz) * fltBz) / maxf(fltBx * fltBx + fltBz * fltBz, 0.0001), 0.0, 1.0)
		var fltOffX: float = fltAx + fltBx * fltT - fltX
		var fltOffZ: float = fltAz + fltBz * fltT - fltZ
		fltNear = minf(fltNear, sqrt(fltOffX * fltOffX + fltOffZ * fltOffZ) - float(_intPieces[intAt + 6]) * FLT_UNIT + FLT_FLAT)
	return maxf(fltNear, 0.0)
