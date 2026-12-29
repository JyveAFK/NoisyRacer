class_name TrackSides
extends RefCounted
## Banks the bends of a racetrack (RoadLine.bolTrack) that its map wants banked, and says what stands beside it: run-off areas of gravel outside its sharper bends, kerbs painted black
## and white where riders cut in and run wide, and a steel barrier along both sides, behind the run-off and the pit lane.
## Where another part of the track is close by, there is less of it, or one barrier for both.
##
## Drop it in: you don't; RoadNet calls bank(), RoadWidths.lay_gravel() run_off(), and RoadSides the others, at every start. RoadSideMesh
## draws them. The kerbs are ridden like tarmac (RoadLine.kerb()).

const FLT_LOOK: float = 4.0
## A banked bend: one tighter than this radius, no further than this from where the map says. How high its outer edge is
## above the inner one, but never steeper than this (metres up for each across). It comes and goes over so many metres,
## for the most part before and after the bend itself, and there is none this near to where two roads join.
const FLT_BANKED: float = 170.0
const FLT_BANKED_NEAR: float = 90.0
const FLT_BANK_HIGH: float = 2.3
const FLT_BANK_STEEP: float = 0.25
const FLT_BANK_EASE: float = 56.0
const FLT_BANK_BEFORE: float = 44.0
const FLT_BANK_CLEAR: float = 8.0
## Two bends the same way with no more than this between them are banked as one (m).
const FLT_BANK_GAP: float = 32.0
## Run-off outside bends of a smaller radius than this, at least so long; how wide it is outside the sharpest of them and
## the widest (radius, m), and over how many metres it comes and goes.
const FLT_RUN_OFF: float = 220.0
const FLT_LONG: float = 26.0
const VC2_RUN_OFF_WIDE: Vector2 = Vector2(8.5, 4.5)
const VC2_RUN_OFF_BENDS: Vector2 = Vector2(80.0, 220.0)
const FLT_RUN_OFF_EASE: float = 24.0
const FLT_RUN_OFF_PAST: float = 24.0
## Kerbs at bends of a smaller radius than this: how wide they are and how high, how far past a bend the outer one goes on,
## and how far they keep from where two roads join.
const FLT_KERBS: float = 260.0
const FLT_KERB_WIDE: float = 1.0
const FLT_KERB_HIGH: float = 0.03
const FLT_KERB_PAST: float = 28.0
const FLT_KERB_CLEAR: float = 32.0
## The barrier: how far behind the tarmac, the run-off or the pit lane, and how high. Another part of the track has to be
## this far from it; nearer than FLT_SHARED, one of the two parts goes without. Nothing shorter than FLT_SHORTEST.
const FLT_BARRIER: float = 2.6
const FLT_STREET_BARRIER: float = 1.2 # The same in the streets of a town.
const FLT_BARRIER_WIDE: float = 0.2
const FLT_BARRIER_HIGH: float = 0.85
const FLT_BEYOND: float = 1.2
const FLT_SHARED: float = 3.6
const FLT_SHORTEST: float = 24.0
const FLT_OVER_JOIN: float = 6.0
## Along the same road, only what is further on than this counts as another part (m).
const FLT_OTHER_PART: float = 60.0


## The bends of a road tighter than this radius and at least so long: {"from", "to" (m), "way" (1 to the right), "radius"
## where it is sharpest}.
static func bends(objRoad: RoadLine, fltRadius: float, fltLong: float) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	var fltStart: float = -1.0
	var fltWay: float = 0.0
	var fltSharpest: float = 0.0
	var fltAt: float = 0.0
	while fltAt <= objRoad.length() + FLT_LOOK:
		var fltBend: float = RoadSides._bend(objRoad, fltAt) if fltAt <= objRoad.length() else 0.0
		var bolBends: bool = absf(fltBend) > 1.0 / fltRadius
		if fltStart >= 0.0 and (not bolBends or signf(fltBend) != fltWay):
			if fltAt - fltStart >= fltLong:
				arrOut.append({"from": fltStart, "to": fltAt, "way": fltWay, "radius": 1.0 / fltSharpest})
			fltStart = -1.0
		if bolBends and fltStart < 0.0:
			fltStart = fltAt
			fltWay = signf(fltBend)
			fltSharpest = 0.0
		fltSharpest = maxf(fltSharpest, absf(fltBend))
		fltAt += FLT_LOOK
	return arrOut


## Tilts the bends nearest to these places (x, z) towards their inside: the inner edge stays as high as it was, and the
## outer one goes up.
static func bank(arrRoads: Array[RoadLine], vc2Places: PackedVector2Array) -> void:
	for vc2Place: Vector2 in vc2Places:
		var objBest: RoadLine = null
		var dicBest: Dictionary = {}
		var fltBest: float = FLT_BANKED_NEAR
		for objRoad: RoadLine in arrRoads:
			if not objRoad.bolTrack:
				continue
			for dicBend: Dictionary in _together(bends(objRoad, FLT_BANKED, FLT_LONG)):
				var fltAt: float = dicBend.from
				while fltAt <= float(dicBend.to):
					var vc3At: Vector3 = objRoad.at(fltAt)
					var fltFar: float = Vector2(vc3At.x, vc3At.z).distance_to(vc2Place)
					if fltFar < fltBest:
						fltBest = fltFar
						objBest = objRoad
						dicBest = dicBend
					fltAt += FLT_LOOK
		if objBest == null:
			push_warning("[TrackSides] there is no bend to bank at %s" % vc2Place)
		else:
			_tilt(objBest, dicBest)


## Bends the same way with next to nothing between them, as one.
static func _together(arrBends: Array[Dictionary]) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	for dicBend: Dictionary in arrBends:
		if not arrOut.is_empty() and arrOut[-1].way == dicBend.way and float(dicBend.from) - float(arrOut[-1].to) < FLT_BANK_GAP:
			arrOut[-1].to = dicBend.to
		else:
			arrOut.append(dicBend)
	return arrOut


static func _tilt(objRoad: RoadLine, dicBend: Dictionary) -> void:
	var vc2Whole: Vector2 = Vector2(maxf(float(dicBend.from) - FLT_BANK_BEFORE, FLT_BANK_CLEAR), minf(float(dicBend.to) + FLT_BANK_BEFORE, objRoad.length() - FLT_BANK_CLEAR))
	for vc2Other: Vector2 in objRoad.vc2Banks:
		if vc2Whole.x < vc2Other.y and vc2Whole.y > vc2Other.x: # It is banked already, or there is no room between them.
			return
	if objRoad.fltBank.is_empty():
		objRoad.fltBank.resize(objRoad.vc3Points.size())
	objRoad.vc2Banks.append(vc2Whole)
	var fltHalf: float = objRoad.fltWide * 0.5 if objRoad.fltWide > 0.0 else RoadNet.FLT_HALF_WIDTH
	var fltMost: float = minf(FLT_BANK_HIGH / (fltHalf * 2.0), FLT_BANK_STEEP)
	var fltEase: float = minf(FLT_BANK_EASE, (vc2Whole.y - vc2Whole.x) * 0.5)
	for intPoint: int in range(ceili(vc2Whole.x / objRoad.fltStep), floori(vc2Whole.y / objRoad.fltStep) + 1):
		var fltAt: float = float(intPoint) * objRoad.fltStep
		var fltTilt: float = fltMost * smoothstep(0.0, fltEase, minf(fltAt - vc2Whole.x, vc2Whole.y - fltAt))
		objRoad.fltBank[intPoint] = fltTilt * float(dicBend.way)
		objRoad.vc3Points[intPoint].y += fltTilt * fltHalf


## How far behind the tarmac, the run-off or the pit lane the barrier stands (m).
static func barrier_out(objRoad: RoadLine) -> float:
	return FLT_STREET_BARRIER if objRoad.bolStreet else FLT_BARRIER


## Gravel outside the bends, narrower where another part of the track is close. None in the streets of a town.
static func run_off(arrRoads: Array[RoadLine], intRoad: int, objSides: RoadSides) -> void:
	var objRoad: RoadLine = arrRoads[intRoad]
	if objRoad.bolStreet:
		return
	for dicBend: Dictionary in bends(objRoad, FLT_RUN_OFF, FLT_LONG):
		var fltSide: float = -float(dicBend.way)
		var fltFrom: float = lerpf(float(dicBend.from), float(dicBend.to), 0.2)
		var fltTo: float = float(dicBend.to) + FLT_RUN_OFF_PAST
		var fltWide: float = clampf(remap(float(dicBend.radius), VC2_RUN_OFF_BENDS.x, VC2_RUN_OFF_BENDS.y, VC2_RUN_OFF_WIDE.x, VC2_RUN_OFF_WIDE.y), VC2_RUN_OFF_WIDE.y, VC2_RUN_OFF_WIDE.x)
		for fltShare: float in [1.0, 0.65, 0.4]:
			if _has_room(arrRoads, intRoad, objSides, fltSide, fltFrom - FLT_RUN_OFF_EASE, fltTo + FLT_RUN_OFF_EASE, fltWide * fltShare):
				RoadWidths._lay(objRoad, fltSide, fltFrom, fltTo, FLT_RUN_OFF_EASE, fltWide * fltShare)
				break


## Is there room for something so wide beside the tarmac, and the barrier behind it, all the way between two distances?
static func _has_room(arrRoads: Array[RoadLine], intRoad: int, objSides: RoadSides, fltSide: float, fltFrom: float, fltTo: float, fltWide: float) -> bool:
	var objRoad: RoadLine = arrRoads[intRoad]
	var fltAt: float = maxf(fltFrom, 0.0)
	while fltAt <= minf(fltTo, objRoad.length()):
		if _gap(arrRoads, intRoad, objSides, fltSide, fltAt, objRoad.half(fltAt) + fltWide + barrier_out(objRoad)).x < FLT_SHARED:
			return false
		fltAt += FLT_LOOK * 2.0
	return true


## The kerbs: inside each bend, and outside where riders run wide on the way out of it.
static func kerbs(objRoad: RoadLine) -> void:
	for bolRight: bool in [false, true]:
		var fltEach: PackedFloat32Array = PackedFloat32Array()
		fltEach.resize(objRoad.vc3Points.size())
		for dicBend: Dictionary in bends(objRoad, FLT_KERBS, FLT_LONG):
			var bolInside: bool = (float(dicBend.way) > 0.0) == bolRight
			var fltFrom: float = lerpf(float(dicBend.from), float(dicBend.to), 0.12 if bolInside else 0.65)
			var fltTo: float = lerpf(float(dicBend.from), float(dicBend.to), 0.9) if bolInside else float(dicBend.to) + FLT_KERB_PAST
			for intPoint: int in range(maxi(ceili(maxf(fltFrom, FLT_KERB_CLEAR) / objRoad.fltStep), 0), mini(floori(minf(fltTo, objRoad.length() - FLT_KERB_CLEAR) / objRoad.fltStep) + 1, fltEach.size())):
				var fltAt: float = float(intPoint) * objRoad.fltStep
				if not objRoad.on_bridge(fltAt, RoadSides.FLT_PARAPET_MORE) and objRoad.pit(1.0 if bolRight else -1.0, fltAt) <= 0.0:
					fltEach[intPoint] = FLT_KERB_WIDE
		if bolRight:
			objRoad.fltKerbRight = fltEach
		else:
			objRoad.fltKerbLeft = fltEach


## Where there is a kerb on one side: from and to.
static func kerb_parts(objRoad: RoadLine, fltSide: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	var fltEach: PackedFloat32Array = objRoad.fltKerbRight if fltSide > 0.0 else objRoad.fltKerbLeft
	var intStart: int = -1
	for intPoint: int in fltEach.size() + 1:
		var bolHere: bool = intPoint < fltEach.size() and fltEach[intPoint] > 0.0
		if bolHere and intStart < 0:
			intStart = intPoint
		elif not bolHere and intStart >= 0:
			vc2Out.append(Vector2(float(maxi(intStart - 1, 0)), float(mini(intPoint, fltEach.size() - 1))) * objRoad.fltStep)
			intStart = -1
	return vc2Out


## Where the barrier stands on one side: from and to. Where two roads join it goes on past the end, over the join.
static func barrier_parts(arrRoads: Array[RoadLine], intRoad: int, objSides: RoadSides, fltSide: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	var objRoad: RoadLine = arrRoads[intRoad]
	var fltStart: float = -1.0
	var fltAt: float = 0.0
	var fltEnd: float = objRoad.length()
	while fltAt <= fltEnd + FLT_LOOK:
		var bolHere: bool = false
		if fltAt <= fltEnd:
			var vc2Gap: Vector2 = _gap(arrRoads, intRoad, objSides, fltSide, fltAt, objRoad.edge(fltSide, fltAt) + barrier_out(objRoad) + FLT_BARRIER_WIDE)
			bolHere = vc2Gap.x > (FLT_BEYOND if vc2Gap.y > 0.0 else FLT_SHARED)
		if bolHere and fltStart < 0.0:
			fltStart = fltAt
		elif not bolHere and fltStart >= 0.0:
			if fltAt - FLT_LOOK - fltStart >= FLT_SHORTEST:
				vc2Out.append(Vector2(fltStart if fltStart > 0.0 else -FLT_OVER_JOIN, fltAt - FLT_LOOK if fltAt <= fltEnd else fltEnd + FLT_OVER_JOIN))
			fltStart = -1.0
		fltAt += FLT_LOOK
	return vc2Out


## How far it is from one place to another along the track, on the same road or over the join of two (m).
static func _along_between(objRoad: RoadLine, fltAlong: float, objOther: RoadLine, fltThere: float) -> float:
	if objRoad == objOther:
		return absf(fltThere - fltAlong)
	var fltLeast: float = INF
	for bolStart: bool in [true, false]:
		for bolOtherStart: bool in [true, false]:
			if (objRoad.intFrom if bolStart else objRoad.intTo) == (objOther.intFrom if bolOtherStart else objOther.intTo):
				fltLeast = minf(fltLeast, (fltAlong if bolStart else objRoad.length() - fltAlong) + (fltThere if bolOtherStart else objOther.length() - fltThere))
	return fltLeast


## How far a place this far from the middle of a road is from the tarmac of the nearest other part of the track (x, m; at
## most a big number), and whether this part comes before that one (y).
static func _gap(arrRoads: Array[RoadLine], intRoad: int, objSides: RoadSides, fltSide: float, fltAlong: float, fltOut: float) -> Vector2:
	var objRoad: RoadLine = arrRoads[intRoad]
	var vc3Middle: Vector3 = objRoad.at(fltAlong)
	var vc2At: Vector2 = Vector2(vc3Middle.x, vc3Middle.z) + RoadSides._right(objRoad, fltAlong) * fltSide * fltOut
	var vc2Best: Vector2 = Vector2(1000.0, 1.0)
	for fltX: float in [-1.0, 1.0]: # The squares within half of one, which is further than anything here is wide.
		for fltZ: float in [-1.0, 1.0]:
			var intHere: PackedInt32Array = objSides.points_in(RoadSides._square(vc2At.x + fltX * RoadSides.FLT_SQUARE * 0.5, vc2At.y + fltZ * RoadSides.FLT_SQUARE * 0.5))
			for intItem: int in range(0, intHere.size(), 2):
				var intOther: int = intHere[intItem]
				var objOther: RoadLine = arrRoads[intOther]
				var fltThere: float = float(intHere[intItem + 1]) * objOther.fltStep
				if _along_between(objRoad, fltAlong, objOther, fltThere) < FLT_OTHER_PART:
					continue
				for intPoint: int in range(maxi(intHere[intItem + 1] - 2, 0), mini(intHere[intItem + 1] + 2, objOther.vc3Points.size() - 1)):
					var vc3A: Vector3 = objOther.vc3Points[intPoint]
					var vc3B: Vector3 = objOther.vc3Points[intPoint + 1]
					var fltFar: float = Geometry2D.get_closest_point_to_segment(vc2At, Vector2(vc3A.x, vc3A.z), Vector2(vc3B.x, vc3B.z)).distance_to(vc2At) - objOther.half(fltThere)
					if fltFar < vc2Best.x:
						vc2Best = Vector2(fltFar, 1.0 if intRoad < intOther or (intRoad == intOther and fltAlong < fltThere) else 0.0)
	return vc2Best
