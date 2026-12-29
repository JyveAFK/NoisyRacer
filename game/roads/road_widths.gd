class_name RoadWidths
extends RefCounted
## Where a road is wider than usual, or narrower: the strip down its middle for turning lanes and small roundabouts
## (RoadLine.fltExtra), and the gravel beside it, outside bends, at gateways, by the mouths of lanes and
## at the view over the bay (RoadLine.fltGravelLeft and Right). Everything beside the road is measured
## from there, so walls and hedges step back by themselves.
##
## Drop it in: you don't; RoadNet calls widen() and RoadSides calls lay_gravel() at every start.
##
## A place on the strip is metres past the middle of the turning, as ridden by those who turn right
## there: the lane comes before it, the island after it.

## Half the width of a small lane in a real place (RoadLine.bolLane; NoisyMapMaker's streets.py has the same).
const FLT_LANE_HALF: float = 2.5
## A dual carriageway (NoisyMapMaker's duals.py has the same): how wide each of its sides is, two lanes, and half
## the width of the narrowest grass with a kerb round it between them (m).
const FLT_SIDE: float = 7.5
const FLT_LEAST_RESERVE: float = 0.75
## Shorter than this there is none (m).
const FLT_SHORTEST_RESERVE: float = 5.0
## The low steel barrier on that grass: a rail along each side, this far in from the kerb, or back to back where the
## grass is narrow. How high it is, how far from where it stops the grass goes on, over how many metres it comes up out
## of the ground there, and the least that is as high as it gets (m).
const FLT_RAIL_IN: float = 1.1
const FLT_RAIL_LEAST: float = 0.1
const FLT_RAIL_HIGH: float = 0.78
const FLT_RAIL_CLEAR: float = 2.5
const FLT_RAIL_EASE: float = 6.0
const FLT_RAIL_SHORTEST: float = 6.0
## The end of a road that stops is this much wider on each side, to turn round in, over so many metres, and widens
## over so many more before; if the road is long enough, and no other road nearer to its end than the last (m).
const FLT_END_WIDER: float = 2.5
const FLT_END_LONG: float = 7.0
const FLT_END_EASE: float = 9.0
const FLT_END_ROOM: float = 15.0
## On the way into a large roundabout: how wide each lane is, over how many metres beyond the roundabout's corners the
## road is wider for them, at least and at most, for which share of that it is as wide as it gets, and how much of it
## stays as it is before the next junction (m).
const FLT_WAY_LANE: float = 3.5
const FLT_WAY_LEAST: float = 24.0
const FLT_WAY_LONG: float = 80.0
const FLT_WAY_FULL: float = 0.45
const FLT_WAY_CLEAR: float = 8.0
## Half the width of the strip: a lane of 3.2 m fits in it.
const FLT_STRIP: float = 1.6
## With a turning lane: where the strip begins, is whole, is painted as a lane, and then has the island;
## then where it narrows and ends.
const FLT_BEGINS: float = -100.0
const FLT_WHOLE: float = -62.0
const FLT_LANE: float = -46.0
const FLT_LANE_END: float = -15.5
const VC2_ISLAND: Vector2 = Vector2(18.0, 24.0)
const FLT_NARROWS: float = 30.0
const FLT_ENDS: float = 66.0
## By a small roundabout, either way from its middle: the island, and where it narrows and ends.
const VC2_ROUND_ISLAND: Vector2 = Vector2(10.5, 14.5)
const FLT_ROUND_NARROWS: float = 26.0
const FLT_ROUND_ENDS: float = 64.0

## Gravel outside a bend: bends of this radius (m), at least so long, and this share of them.
const VC2_BENDS: Vector2 = Vector2(45.0, 200.0)
const FLT_BEND_LONG: float = 44.0
const FLT_BENDS: float = 0.5
const VC2_BEND_WIDE: Vector2 = Vector2(2.0, 3.4)
## The stretches that have any.
const ARR_COUNTRY: Array[int] = [RoadSides.Kind.HEDGES, RoadSides.Kind.FARMLAND, RoadSides.Kind.BANKS, RoadSides.Kind.COAST]
## This share of gateways, and how wide it is there (m).
const FLT_GATES: float = 0.45
const FLT_GATE_WIDE: float = 1.9
## This share of the lanes' mouths in the country.
const FLT_MOUTHS: float = 0.55
const FLT_MOUTH_WIDE: float = 1.7
## At the view over the bay: its size (m).
const VC2_VIEW: Vector2 = Vector2(60.0, 4.6)
const INT_VIEW_ROAD: int = 1
## Narrower than this there is none (m).
const FLT_LEAST: float = 0.25


## Half the strip's width at a turning, this far past its middle (m).
static func strip(dicNode: Dictionary, fltPast: float) -> float:
	if dicNode.has("lane"):
		if fltPast < 0.0:
			return FLT_STRIP * smoothstep(FLT_BEGINS, FLT_WHOLE, fltPast)
		return FLT_STRIP * (1.0 - smoothstep(FLT_NARROWS, FLT_ENDS, fltPast))
	if dicNode.has("round") and dicNode.has("trunk"):
		return FLT_STRIP * (1.0 - smoothstep(FLT_ROUND_NARROWS, FLT_ROUND_ENDS, absf(fltPast)))
	return 0.0


static func widen(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary]) -> void:
	for objRoad: RoadLine in arrRoads:
		for fltAll: PackedFloat32Array in [objRoad.fltExtra, objRoad.fltGravelLeft, objRoad.fltGravelRight]:
			fltAll.clear()
		objRoad.fltExtra.resize(objRoad.vc3Points.size())
		if objRoad.bolLane:
			objRoad.fltExtra.fill(FLT_LANE_HALF - RoadNet.FLT_HALF_WIDTH)
		elif objRoad.fltWide > 0.0:
			objRoad.fltExtra.fill(objRoad.fltWide * 0.5 - RoadNet.FLT_HALF_WIDTH)
		for intPoint: int in objRoad.fltApart.size():
			objRoad.fltExtra[intPoint] = side_middle(objRoad.fltApart[intPoint])
		objRoad.fltGravelLeft.resize(objRoad.vc3Points.size())
		objRoad.fltGravelRight.resize(objRoad.vc3Points.size())
	for intNode: int in arrNodes.size():
		var dicNode: Dictionary = arrNodes[intNode]
		if not dicNode.has("trunk") or not (dicNode.has("lane") or dicNode.has("round")):
			continue
		var fltNode: float = place_of(arrRoads, arrNodes, intNode)
		for intRoad: int in RoadNet.lengths_of(arrRoads, int(dicNode.trunk)):
			var objRoad: RoadLine = arrRoads[intRoad]
			for intPoint: int in objRoad.vc3Points.size():
				var fltPast: float = (objRoad.fltBefore + float(intPoint) * objRoad.fltStep - fltNode) * float(dicNode.side)
				objRoad.fltExtra[intPoint] = maxf(objRoad.fltExtra[intPoint], strip(dicNode, fltPast))
	for objRoad: RoadLine in arrRoads:
		for bolStart: bool in [true, false]:
			_widen_way(objRoad, bolStart, arrNodes)
	_widen_ends(arrRoads, arrNodes)


## More lanes on the way into a large roundabout and out of it, if there is room before the next junction. (A dual
## carriageway has them already, and small lanes stay as they are.)
static func _widen_way(objRoad: RoadLine, bolStart: bool, arrNodes: Array[Dictionary]) -> void:
	objRoad.vc2Ways[0 if bolStart else 1] = Vector2.ZERO
	var dicNode: Dictionary = arrNodes[objRoad.intFrom if bolStart else objRoad.intTo]
	var dicOther: Dictionary = arrNodes[objRoad.intTo if bolStart else objRoad.intFrom]
	var fltMore: float = way_more(objRoad.lanes(bolStart))
	if not RoadJunction.is_large(dicNode) or objRoad.bolLane or not objRoad.fltApart.is_empty() or fltMore <= 0.0:
		return
	var fltRoom: float = objRoad.length() - RoadNet.turn_of(dicNode) - RoadNet.turn_of(dicOther) - FLT_WAY_CLEAR
	if RoadJunction.is_large(dicOther):
		fltRoom *= 0.5
	elif dicOther.has("end"):
		fltRoom -= FLT_END_LONG + FLT_END_EASE
	var fltLong: float = minf(fltRoom, FLT_WAY_LONG)
	if fltLong < FLT_WAY_LEAST:
		return
	var fltTurn: float = RoadNet.turn_of(dicNode)
	var intTo: int = ceili((fltTurn + fltLong) / objRoad.fltStep)
	for intPoint: int in intTo + 1: # Not where it is wider for something else.
		if objRoad.fltExtra[intPoint if bolStart else objRoad.fltExtra.size() - 1 - intPoint] > 0.01:
			return
	for intPoint: int in intTo + 1:
		objRoad.fltExtra[intPoint if bolStart else objRoad.fltExtra.size() - 1 - intPoint] = fltMore * way_share(Vector2(fltLong * FLT_WAY_FULL, fltLong), float(intPoint) * objRoad.fltStep - fltTurn)
	objRoad.vc2Ways[0 if bolStart else 1] = Vector2(fltLong * FLT_WAY_FULL, fltLong)


## How much further out the edges are where a road has so many lanes in and out (m).
static func way_more(vc2iLanes: Vector2i) -> float:
	return maxf(float(vc2iLanes.x + vc2iLanes.y) * FLT_WAY_LANE * 0.5 - RoadNet.FLT_HALF_WIDTH, 0.0)


## How far it has widened, 1 to 0, so far (m) out of the roundabout's corners; vc2Way is one of RoadLine.vc2Ways.
static func way_share(vc2Way: Vector2, fltPast: float) -> float:
	return 1.0 - smoothstep(vc2Way.x, vc2Way.y, fltPast) if vc2Way.y > 0.0 else 0.0


## Room to turn round where a road just ends. Not on a small lane, nor where the map stops.
static func _widen_ends(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary]) -> void:
	var dicSquares: Dictionary[Vector2i, PackedInt32Array] = {}
	var intEnds: PackedInt32Array = PackedInt32Array()
	for intRoad: int in arrRoads.size():
		var objRoad: RoadLine = arrRoads[intRoad]
		var dicEnd: Dictionary = arrNodes[objRoad.intTo]
		if not dicEnd.has("end") or dicEnd.has("closed") or objRoad.bolLane:
			continue
		if objRoad.length() < RoadNet.turn_of(arrNodes[objRoad.intFrom]) + FLT_END_LONG + FLT_END_EASE + 4.0:
			continue
		intEnds.append(intRoad)
		var vc3End: Vector3 = objRoad.vc3Points[-1]
		var vc2iMiddle: Vector2i = Vector2i(floori(vc3End.x / FLT_END_ROOM), floori(vc3End.z / FLT_END_ROOM))
		for intU: int in range(-1, 2):
			for intV: int in range(-1, 2):
				var vc2iHere: Vector2i = vc2iMiddle + Vector2i(intU, intV)
				if not dicSquares.has(vc2iHere):
					dicSquares[vc2iHere] = PackedInt32Array()
				dicSquares[vc2iHere].append(intRoad)
	var dicTight: Dictionary[int, bool] = {}
	for intRoad: int in arrRoads.size():
		for vc3Point: Vector3 in arrRoads[intRoad].vc3Points:
			for intOther: int in dicSquares.get(Vector2i(floori(vc3Point.x / FLT_END_ROOM), floori(vc3Point.z / FLT_END_ROOM)), PackedInt32Array()):
				var vc3End: Vector3 = arrRoads[intOther].vc3Points[-1]
				if intOther != intRoad and Vector2(vc3Point.x - vc3End.x, vc3Point.z - vc3End.z).length() < FLT_END_ROOM:
					dicTight[intOther] = true
	for intRoad: int in intEnds:
		var objRoad: RoadLine = arrRoads[intRoad]
		for intPoint: int in objRoad.vc3Points.size() if not dicTight.has(intRoad) else 0:
			var fltLeft: float = objRoad.length() - float(intPoint) * objRoad.fltStep
			objRoad.fltExtra[intPoint] += FLT_END_WIDER * (1.0 - smoothstep(FLT_END_LONG, FLT_END_LONG + FLT_END_EASE, fltLeft))


## From the middle of a dual carriageway to the middle of each of its sides, where so much is between them (half its
## width, m). Below FLT_LEAST_RESERVE the sides come together, to an ordinary road at 0.
static func side_middle(fltApart: float) -> float:
	if fltApart < FLT_LEAST_RESERVE:
		return (FLT_SIDE * 0.5 + FLT_LEAST_RESERVE) * fltApart / FLT_LEAST_RESERVE
	return fltApart + FLT_SIDE * 0.5


## The other way round: how much is between the sides when their middles are this far from the middle of the road (m).
static func apart_for(fltMiddle: float) -> float:
	var fltKerbed: float = FLT_SIDE * 0.5 + FLT_LEAST_RESERVE
	return fltMiddle - FLT_SIDE * 0.5 if fltMiddle > fltKerbed else FLT_LEAST_RESERVE * fltMiddle / fltKerbed


## How far from the middle of such grass the rails of its barrier are, where it is twice so wide (m).
static func rail(fltHalf: float) -> float:
	return maxf(fltHalf - FLT_RAIL_IN, FLT_RAIL_LEAST)


## Finds where the grass in the middle of a dual carriageway is. At its two ends the junctions say whether it goes on
## into them: then it has no round end there. And whether it goes on past them, as its barrier then does too.
static func lay_reserves(objRoad: RoadLine, bolOnFrom: bool, bolOnTo: bool, bolPastFrom: bool, bolPastTo: bool) -> void:
	objRoad.vc2Reserves.clear()
	objRoad.intNoses.clear()
	objRoad.intStops.clear()
	var intLast: int = objRoad.fltApart.size() - 1
	var fltFrom: float = -1.0
	for intPoint: int in intLast + 1:
		var bolHere: bool = objRoad.fltApart[intPoint] >= FLT_LEAST_RESERVE - 0.001
		if bolHere and fltFrom < 0.0:
			fltFrom = float(intPoint) * objRoad.fltStep
		if fltFrom >= 0.0 and (not bolHere or intPoint == intLast):
			var vc2Part: Vector2 = Vector2(maxf(fltFrom, objRoad.fltMouths[0]), minf(float(intPoint if bolHere else intPoint - 1) * objRoad.fltStep, objRoad.fltMouths[1] if objRoad.fltMouths[1] > 0.0 else INF))
			fltFrom = -1.0
			if vc2Part.y - vc2Part.x < FLT_SHORTEST_RESERVE:
				continue
			var intEnds: int = 0
			if not bolOnFrom or vc2Part.x > objRoad.fltMouths[0] + 0.01:
				intEnds += 1
			if not bolOnTo or vc2Part.y < objRoad.fltMouths[1] - 0.01:
				intEnds += 2
			objRoad.vc2Reserves.append(vc2Part)
			objRoad.intNoses.append(intEnds)
			if not bolPastFrom:
				intEnds |= 1
			if not bolPastTo:
				intEnds |= 2
			objRoad.intStops.append(intEnds)


## How far along its whole road a turning is (m).
static func place_of(arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], intNode: int) -> float:
	for objRoad: RoadLine in arrRoads:
		if objRoad.intWhole == int(arrNodes[intNode].trunk) and objRoad.intFrom == intNode:
			return objRoad.fltBefore
	return 0.0


# ---------------------------------------------------------------- gravel

static func lay_gravel(resIsland: IslandSettings, arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], objSides: RoadSides) -> void:
	for intRoad: int in arrRoads.size():
		var objRoad: RoadLine = arrRoads[intRoad]
		var intSeed: int = hash([resIsland.seed, objRoad.intWhole, roundi(objRoad.fltBefore), "gravel"])
		_outside_bends(objRoad, intRoad, objSides, intSeed)
		if objRoad.bolTrack:
			TrackSides.run_off(arrRoads, intRoad, objSides)
		for fltSide: float in [-1.0, 1.0]:
			for intGate: int in ceili(objRoad.length() / RoadSideMesh.FLT_GATE_EVERY):
				var fltGate: float = RoadSideMesh.gate_place(intGate, fltSide)
				if objSides.kind_at(intRoad, fltGate) in [RoadSides.Kind.HEDGES, RoadSides.Kind.FARMLAND] and _dice(intSeed, intGate * 2 + int(fltSide)) < FLT_GATES:
					_lay(objRoad, fltSide, fltGate - 5.0, fltGate + 5.0, 9.0, FLT_GATE_WIDE)
		# Clear of the junctions, which have kerbs.
		for bolStart: bool in [true, false]:
			var dicNode: Dictionary = arrNodes[objRoad.intFrom if bolStart else objRoad.intTo]
			var fltTurn: float = RoadNet.turn_of(dicNode)
			var fltEnd: float = 0.0 if bolStart else objRoad.length()
			var fltWay: float = 1.0 if bolStart else -1.0
			for fltSide: float in [-1.0, 1.0]:
				var fltClear: float = RoadNet.clear_of(dicNode, objRoad, fltSide, RoadSides.FLT_JUNCTION) + 6.0
				_taper(objRoad, fltSide, fltEnd, maxf(fltClear, 0.0))
			if dicNode.has("trunk") and not dicNode.has("round") and not dicNode.has("lane") and int(dicNode.trunk) == objRoad.intWhole and ARR_COUNTRY.has(objSides.kind_at(intRoad, fltEnd + fltWay * (fltTurn + 2.0))) and ARR_COUNTRY.has(objSides.kind_at(intRoad, clampf(fltEnd + fltWay * (fltTurn + 24.0), 0.0, objRoad.length()))):
				if _dice(hash([resIsland.seed, dicNode.at]), 7 if bolStart else 8) < FLT_MOUTHS:
					var fltA: float = fltEnd + fltWay * (fltTurn + 9.0)
					var fltB: float = fltEnd + fltWay * (fltTurn + 13.0)
					_lay(objRoad, float(dicNode.side), minf(fltA, fltB), maxf(fltA, fltB), 8.0, FLT_MOUTH_WIDE)
		for vc2Bridge: Vector2 in objRoad.walled(): # Nor on a bridge or in a tunnel: its walls stand by the tarmac.
			for fltEach: PackedFloat32Array in [objRoad.fltGravelLeft, objRoad.fltGravelRight]:
				for intPoint: int in fltEach.size():
					var fltAt: float = float(intPoint) * objRoad.fltStep
					var fltFar: float = maxf(vc2Bridge.x - fltAt, fltAt - vc2Bridge.y) - RoadSides.FLT_PARAPET_MORE - objRoad.fltStep
					fltEach[intPoint] = minf(fltEach[intPoint], maxf(fltFar / 8.0, 0.0))
		if not objRoad.bolTrack:
			_only_in_the_country(objRoad, intRoad, objSides)
		if objRoad.intWhole == INT_VIEW_ROAD:
			_at_the_view(objRoad, resIsland)


## Those bends where a rider might run wide, on the outside and a little past the end.
static func _outside_bends(objRoad: RoadLine, intRoad: int, objSides: RoadSides, intSeed: int) -> void:
	var fltStart: float = -1.0
	var fltWay: float = 0.0
	var fltAt: float = 0.0
	while fltAt <= objRoad.length() + 8.0:
		var fltBend: float = RoadSides._bend(objRoad, fltAt) if fltAt <= objRoad.length() else 0.0
		var bolBends: bool = absf(fltBend) > 1.0 / VC2_BENDS.y and absf(fltBend) < 1.0 / VC2_BENDS.x
		if fltStart >= 0.0 and (not bolBends or signf(fltBend) != fltWay):
			var intBend: int = roundi(fltStart / 8.0)
			var intKind: RoadSides.Kind = objSides.kind_at(intRoad, (fltStart + fltAt) * 0.5)
			if fltAt - fltStart >= FLT_BEND_LONG and _dice(intSeed, intBend + 1000) < FLT_BENDS and ARR_COUNTRY.has(intKind):
				_lay(objRoad, -fltWay, lerpf(fltStart, fltAt, 0.35), fltAt + 12.0, 20.0, lerpf(VC2_BEND_WIDE.x, VC2_BEND_WIDE.y, _dice(intSeed, intBend + 5000)))
			fltStart = -1.0
		if bolBends and fltStart < 0.0:
			fltStart = fltAt
			fltWay = signf(fltBend)
		fltAt += 8.0


## None where people live or trees crowd in, tapering off before.
static func _only_in_the_country(objRoad: RoadLine, intRoad: int, objSides: RoadSides) -> void:
	for fltEach: PackedFloat32Array in [objRoad.fltGravelLeft, objRoad.fltGravelRight]:
		for intPoint: int in fltEach.size():
			if fltEach[intPoint] <= 0.0:
				continue
			for intOff: int in range(-3, 4):
				if not ARR_COUNTRY.has(objSides.kind_at(intRoad, clampf(float(intPoint + intOff) * objRoad.fltStep, 0.0, objRoad.length()))):
					fltEach[intPoint] = minf(fltEach[intPoint], FLT_GATE_WIDE * maxf(float(absi(intOff) - 1), 0.0) / 3.0)


## A place to stop, on the side of the bay.
static func _at_the_view(objRoad: RoadLine, resIsland: IslandSettings) -> void:
	var fltBest: float = 120.0
	var intBest: int = -1
	for intPoint: int in objRoad.vc3Points.size():
		var fltFar: float = Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z).distance_to(resIsland.vc2View)
		if fltFar < fltBest:
			fltBest = fltFar
			intBest = intPoint
	if intBest < 0:
		return
	var fltAt: float = float(intBest) * objRoad.fltStep
	var vc2To: Vector2 = resIsland.vc2Bay - Vector2(objRoad.vc3Points[intBest].x, objRoad.vc3Points[intBest].z)
	_lay(objRoad, signf(RoadSides._right(objRoad, fltAt).dot(vc2To)), fltAt - VC2_VIEW.x * 0.5, fltAt + VC2_VIEW.x * 0.5, 22.0, VC2_VIEW.y)


## Gravel on one side from one distance to another, coming and going over fltEase metres at both ends.
static func _lay(objRoad: RoadLine, fltSide: float, fltFrom: float, fltTo: float, fltEase: float, fltWide: float) -> void:
	var fltEach: PackedFloat32Array = objRoad.fltGravelRight if fltSide > 0.0 else objRoad.fltGravelLeft
	for intPoint: int in range(maxi(floori((fltFrom - fltEase) / objRoad.fltStep), 0), mini(ceili((fltTo + fltEase) / objRoad.fltStep) + 1, fltEach.size())):
		var fltAt: float = float(intPoint) * objRoad.fltStep
		var fltHere: float = fltWide * smoothstep(0.0, 1.0, 1.0 - maxf(maxf(fltFrom - fltAt, fltAt - fltTo), 0.0) / fltEase)
		fltEach[intPoint] = maxf(fltEach[intPoint], fltHere)


## None within fltClear of one end of a road, and room to grow after that.
static func _taper(objRoad: RoadLine, fltSide: float, fltEnd: float, fltClear: float) -> void:
	if fltClear <= 0.0:
		return
	var fltEach: PackedFloat32Array = objRoad.fltGravelRight if fltSide > 0.0 else objRoad.fltGravelLeft
	for intPoint: int in fltEach.size():
		var fltAway: float = absf(float(intPoint) * objRoad.fltStep - fltEnd)
		if fltAway < fltClear + 16.0:
			fltEach[intPoint] *= smoothstep(fltClear, fltClear + 16.0, fltAway)


## The stretches of gravel on one side of a road: from and to.
static func gravel_parts(objRoad: RoadLine, fltSide: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	var fltEach: PackedFloat32Array = objRoad.fltGravelRight if fltSide > 0.0 else objRoad.fltGravelLeft
	var intStart: int = -1
	for intPoint: int in fltEach.size() + 1:
		var bolHere: bool = intPoint < fltEach.size() and fltEach[intPoint] > FLT_LEAST
		if bolHere and intStart < 0:
			intStart = intPoint
		elif not bolHere and intStart >= 0:
			vc2Out.append(Vector2(float(intStart), float(intPoint - 1)) * objRoad.fltStep)
			intStart = -1
	return vc2Out


static func _dice(intSeed: int, intWhich: int) -> float:
	return float(hash([intSeed, intWhich]) & 0xffff) / 65536.0
