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
