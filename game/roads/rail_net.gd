class_name RailNet
extends RefCounted
## The railway of a real place, from its map file (PlaceMap.dicRails): where the tracks lie, how high, and where they
## cross the roads. They lie on the ground all along, so a road either crosses them on the level or goes over on a
## bridge of its own. No trains: the crossings are always open.
##
## Drop it in: you don't; RoadNet makes one if the map file has a railway. It calls cross() before anything is put
## beside the roads, so that hedges, walls and paths leave room (RoadLine.vc2Rails), and RailView calls settle() once
## the ground is known. After that it only answers, on any thread.

## Metres between two points of a track.
const FLT_STEP: float = 2.5
## Points are looked up by squares this big (m).
const FLT_SQUARE: float = 16.0
## From the middle of a track to the end of its sleepers, and to the foot of its ballast (m); and of a little railway.
const FLT_SLEEPER: float = 1.3
const FLT_FOOT: float = 2.1
const FLT_NARROW: float = 0.55
## Beside the tarmac, a pavement's width is as level as the road for the tracks (m).
const FLT_LEVEL: float = 2.1
## Nothing stands beside a road where a track passes within this many metres of the tarmac, and so far either way (m).
const FLT_BESIDE: float = 4.0
const FLT_CLEAR: float = 2.9
## Tracks no further apart than this along a road are one crossing (m).
const FLT_TOGETHER: float = 13.0
## The top of the ballast, and of the rails on it, over the ground (m).
const FLT_BALLAST: float = 0.22
const FLT_RAIL: float = 0.17
## How steeply a track goes down into a dip in the ground, and out of the way of a road (metres down for each along).
const FLT_DIP: float = 0.05
const FLT_TO_ROAD: float = 0.3


## One track. Its points are FLT_STEP apart, nearly.
class Track:
	extends RefCounted
	var vc2Points: PackedVector2Array = PackedVector2Array()
	var bolNarrow: bool = false
	## The height of the road where it crosses one, or NAN.
	var fltRoads: PackedFloat32Array = PackedFloat32Array()
	## The ground, and the foot of the rails; from settle() on.
	var fltGround: PackedFloat32Array = PackedFloat32Array()
	var fltBeds: PackedFloat32Array = PackedFloat32Array()

	## To the right of it here.
	func right(intPoint: int) -> Vector2:
		var vc2Way: Vector2 = vc2Points[mini(intPoint + 1, vc2Points.size() - 1)] - vc2Points[maxi(intPoint - 1, 0)]
		return Vector2(-vc2Way.y, vc2Way.x).normalized()


## Where a road crosses tracks: between these places along it (m) there are rails in the tarmac.
class Crossing:
	extends RefCounted
	var intRoad: int = 0
	var fltFrom: float = 0.0
	var fltTo: float = 0.0
	## Only a garden railway.
	var bolNarrow: bool = true


var arrTracks: Array[Track] = []
var arrCrossings: Array[Crossing] = []
## Where a track ends: {"at": Vector2, "way": Vector2 on past its end}.
var arrBuffers: Array[Dictionary] = []
## {"name": the station's, "ref": its number, "outline": PackedVector2Array}
var arrPlatforms: Array[Dictionary] = []
## Roofs over tracks: {"at": Vector2, "size": Vector2 (along its front, and across), "turn": radians, "high": to its eaves}
var arrSheds: Array[Dictionary] = []
## Square -> [track, point, track, point...].
var _dicSquares: Dictionary[Vector2i, PackedInt32Array] = {}


## Reads what the map file says (NoisyMapMaker's FORMAT.md). What makes no sense is left out.
func setup(dicRails: Dictionary) -> void:
	for varLine: Variant in _list(dicRails, "lines"):
		var vc2Line: PackedVector2Array = _points((varLine as Dictionary).get("line") if varLine is Dictionary else null)
		if vc2Line.size() < 2:
			continue
		var objTrack: Track = Track.new()
		objTrack.bolNarrow = (varLine as Dictionary).get("narrow") == true
		objTrack.vc2Points = _evenly(vc2Line)
		if objTrack.vc2Points.size() < 2:
			continue
		objTrack.fltRoads.resize(objTrack.vc2Points.size())
		objTrack.fltRoads.fill(NAN)
		for intPoint: int in objTrack.vc2Points.size():
			var vc2iSquare: Vector2i = _square(objTrack.vc2Points[intPoint])
			var intHere: PackedInt32Array = _dicSquares.get(vc2iSquare, PackedInt32Array())
			intHere.append_array([arrTracks.size(), intPoint])
			_dicSquares[vc2iSquare] = intHere
		arrTracks.append(objTrack)
	for varOne: Variant in _list(dicRails, "buffers"):
		if varOne is Dictionary:
			var fltWay: float = deg_to_rad(PlaceMap._number(varOne, "way"))
			arrBuffers.append({"at": Vector2(PlaceMap._number(varOne, "x"), PlaceMap._number(varOne, "z")), "way": Vector2(sin(fltWay), cos(fltWay))})
	for varOne: Variant in _list(dicRails, "platforms"):
		var vc2Outline: PackedVector2Array = _points((varOne as Dictionary).get("outline") if varOne is Dictionary else null)
		if vc2Outline.size() >= 3 and not Geometry2D.triangulate_polygon(vc2Outline).is_empty():
			arrPlatforms.append({"name": str((varOne as Dictionary).get("name", "")), "ref": str((varOne as Dictionary).get("ref", "")), "outline": vc2Outline})
	for varOne: Variant in _list(dicRails, "sheds"):
		if varOne is Dictionary and PlaceMap._number(varOne, "wide") > 1.0 and PlaceMap._number(varOne, "deep") > 1.0:
			arrSheds.append({"at": Vector2(PlaceMap._number(varOne, "x"), PlaceMap._number(varOne, "z")), "size": Vector2(PlaceMap._number(varOne, "wide"), PlaceMap._number(varOne, "deep")),
					"turn": deg_to_rad(PlaceMap._number(varOne, "turn")), "high": maxf(PlaceMap._number(varOne, "high"), 4.5)})


static func _list(dicFrom: Dictionary, strKey: String) -> Array:
	return dicFrom[strKey] if dicFrom.get(strKey) is Array else []


## [x, z, x, z...] as points; none if there is anything else in it.
static func _points(varFrom: Variant) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	if not varFrom is Array:
		return vc2Out
	var arrFrom: Array = varFrom
	for varNumber: Variant in arrFrom:
		if not (varNumber is float or varNumber is int) or not is_finite(float(varNumber)):
			return vc2Out
	for intPoint: int in range(0, arrFrom.size() - 1, 2):
		vc2Out.append(Vector2(float(arrFrom[intPoint]), float(arrFrom[intPoint + 1])))
	return vc2Out


static func _evenly(vc2Line: PackedVector2Array) -> PackedVector2Array:
	var fltLong: float = 0.0
	for intPoint: int in vc2Line.size() - 1:
		fltLong += vc2Line[intPoint].distance_to(vc2Line[intPoint + 1])
	var vc2Out: PackedVector2Array = PackedVector2Array()
	if fltLong < 1.0:
		return vc2Out
	var fltEach: float = fltLong / float(maxi(roundi(fltLong / FLT_STEP), 1))
	var fltNext: float = 0.0
	var fltPast: float = 0.0
	for intPoint: int in vc2Line.size() - 1:
		var fltPart: float = vc2Line[intPoint].distance_to(vc2Line[intPoint + 1])
		while fltNext <= fltPast + fltPart and fltPart > 0.0 and fltNext < fltLong - fltEach * 0.5:
			vc2Out.append(vc2Line[intPoint].lerp(vc2Line[intPoint + 1], (fltNext - fltPast) / fltPart))
			fltNext += fltEach
		fltPast += fltPart
	vc2Out.append(vc2Line[-1])
	return vc2Out


static func _square(vc2At: Vector2) -> Vector2i:
	return Vector2i((vc2At / FLT_SQUARE).floor())


## The points of tracks in the squares that reach within FLT_SQUARE of here: [track, point, ...].
func _points_by(vc2At: Vector2) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array()
	var vc2iHere: Vector2i = _square(vc2At)
	for intU: int in range(-1, 2):
		for intV: int in range(-1, 2):
			var vc2iSquare: Vector2i = vc2iHere + Vector2i(intU, intV)
			if _dicSquares.has(vc2iSquare):
				intOut.append_array(_dicSquares[vc2iSquare])
	return intOut


## Metres to the nearest track, at most FLT_SQUARE.
func distance(fltX: float, fltZ: float) -> float:
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	var fltNear: float = FLT_SQUARE
	var intNear: PackedInt32Array = _points_by(vc2At)
	for intItem: int in range(0, intNear.size(), 2):
		fltNear = minf(fltNear, arrTracks[intNear[intItem]].vc2Points[intNear[intItem + 1]].distance_to(vc2At))
	return fltNear


## The foot of the rails of the nearest track here, or NAN if none is within FLT_SQUARE.
func bed(vc2At: Vector2) -> float:
	var fltNear: float = FLT_SQUARE
	var fltBed: float = NAN
	var intNear: PackedInt32Array = _points_by(vc2At)
	for intItem: int in range(0, intNear.size(), 2):
		var objTrack: Track = arrTracks[intNear[intItem]]
		var fltFar: float = objTrack.vc2Points[intNear[intItem + 1]].distance_to(vc2At)
		if fltFar < fltNear:
			fltNear = fltFar
			fltBed = objTrack.fltBeds[intNear[intItem + 1]]
	return fltBed


# ---------------------------------------------------------------- the roads

## Finds where tracks cross the roads: arrCrossings, what each road has to leave free beside it, and the points of the
## tracks that are in a road. Call it once the roads have their widths.
func cross(arrRoads: Array[RoadLine]) -> void:
	arrCrossings.clear()
	for intRoad: int in arrRoads.size():
		var objRoad: RoadLine = arrRoads[intRoad]
		objRoad.vc2Rails = [PackedVector2Array(), PackedVector2Array()]
		# Metres along the road of every point of a track on the tarmac, and beside it on the left and on the right.
		var fltOn: PackedFloat32Array = PackedFloat32Array()
		var fltFull: PackedFloat32Array = PackedFloat32Array()
		var arrBeside: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
		for intPoint: int in objRoad.vc3Points.size() - 1:
			var vc2A: Vector2 = Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z)
			var vc2Way: Vector2 = Vector2(objRoad.vc3Points[intPoint + 1].x, objRoad.vc3Points[intPoint + 1].z) - vc2A
			var fltLong: float = vc2Way.length()
			if fltLong < 0.01:
				continue
			vc2Way /= fltLong
			var intNear: PackedInt32Array = _points_by(vc2A + vc2Way * fltLong * 0.5)
			for intItem: int in range(0, intNear.size(), 2):
				var objTrack: Track = arrTracks[intNear[intItem]]
				var intHere: int = intNear[intItem + 1]
				# (Also a third and two thirds on to its next point: these are closer together than a track is wide.)
				for intThird: int in 3 if intHere < objTrack.vc2Points.size() - 1 else 1:
					var vc2Off: Vector2 = objTrack.vc2Points[intHere].lerp(objTrack.vc2Points[mini(intHere + 1, objTrack.vc2Points.size() - 1)], float(intThird) / 3.0) - vc2A
					var fltOver: float = vc2Off.dot(vc2Way)
					if fltOver < -0.05 or fltOver > fltLong + 0.05:
						continue
					var fltAlong: float = (float(intPoint) + clampf(fltOver / fltLong, 0.0, 1.0)) * objRoad.fltStep
					if objRoad.on_bridge(fltAlong):
						continue
					var fltAcross: float = vc2Way.cross(vc2Off) # Right is positive.
					var fltEdge: float = objRoad.edge(signf(fltAcross) if fltAcross != 0.0 else 1.0, fltAlong)
					if absf(fltAcross) > fltEdge + FLT_BESIDE:
						continue
					if absf(fltAcross) < fltEdge:
						fltOn.append(fltAlong)
						if not objTrack.bolNarrow:
							fltFull.append(fltAlong)
					else:
						arrBeside[1 if fltAcross > 0.0 else 0].append(fltAlong)
					if intThird == 0 and absf(fltAcross) < fltEdge + FLT_LEVEL:
						objTrack.fltRoads[intHere] = objRoad.at(fltAlong).y
		var vc2On: PackedVector2Array = _together(fltOn, FLT_TOGETHER)
		for vc2Part: Vector2 in vc2On:
			var objCrossing: Crossing = Crossing.new()
			objCrossing.intRoad = intRoad
			objCrossing.fltFrom = vc2Part.x
			objCrossing.fltTo = vc2Part.y
			for fltAlong: float in fltFull:
				if fltAlong >= vc2Part.x and fltAlong <= vc2Part.y:
					objCrossing.bolNarrow = false
			arrCrossings.append(objCrossing)
		for intSide: int in 2:
			if arrBeside[intSide].is_empty():
				continue
			for vc2Part: Vector2 in _together(arrBeside[intSide], FLT_TOGETHER):
				objRoad.vc2Rails[intSide].append(vc2Part + Vector2(-FLT_CLEAR, FLT_CLEAR))


## From and to of every group of these numbers with no gap wider than this.
static func _together(fltAll: PackedFloat32Array, fltGap: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	fltAll.sort()
	for fltOne: float in fltAll:
		if vc2Out.is_empty() or fltOne - vc2Out[-1].y > fltGap:
			vc2Out.append(Vector2(fltOne, fltOne))
		else:
			vc2Out[-1] = Vector2(vc2Out[-1].x, fltOne)
	return vc2Out


# ---------------------------------------------------------------- how high

## Lays the tracks on the ground: over small dips, and level with the roads they cross.
func settle(resIsland: IslandSettings) -> void:
	for objTrack: Track in arrTracks:
		var intCount: int = objTrack.vc2Points.size()
		objTrack.fltGround.resize(intCount)
		objTrack.fltBeds.resize(intCount)
		var fltHalf: float = FLT_NARROW if objTrack.bolNarrow else FLT_SLEEPER
		var fltMost: PackedFloat32Array = PackedFloat32Array()
		fltMost.resize(intCount)
		for intPoint: int in intCount:
			var vc2At: Vector2 = objTrack.vc2Points[intPoint]
			var vc2Side: Vector2 = objTrack.right(intPoint) * fltHalf
			var fltHere: float = maxf(resIsland.height(vc2At.x, vc2At.y), maxf(resIsland.height(vc2At.x + vc2Side.x, vc2At.y + vc2Side.y), resIsland.height(vc2At.x - vc2Side.x, vc2At.y - vc2Side.y)))
			objTrack.fltGround[intPoint] = fltHere
			objTrack.fltBeds[intPoint] = fltHere + FLT_BALLAST
			fltMost[intPoint] = INF
		# First over the dips, then down again to the roads, each from both ends.
		for intWay: int in [1, -1]:
			for intPoint: int in range(1, intCount) if intWay > 0 else range(intCount - 2, -1, -1):
				if is_nan(objTrack.fltRoads[intPoint - intWay]):
					objTrack.fltBeds[intPoint] = maxf(objTrack.fltBeds[intPoint], objTrack.fltBeds[intPoint - intWay] - FLT_DIP * FLT_STEP)
		for intWay: int in [1, -1]:
			for intPoint: int in range(1, intCount) if intWay > 0 else range(intCount - 2, -1, -1):
				var fltRoad: float = objTrack.fltRoads[intPoint - intWay]
				fltMost[intPoint] = minf(fltMost[intPoint], (fltMost[intPoint - intWay] if is_nan(fltRoad) else fltRoad) + FLT_TO_ROAD * FLT_STEP)
		for intPoint: int in intCount:
			var fltRoad: float = objTrack.fltRoads[intPoint]
			# In a road the rails are sunk into it: only their tops are to be seen.
			objTrack.fltBeds[intPoint] = maxf(minf(objTrack.fltBeds[intPoint], fltMost[intPoint]), objTrack.fltGround[intPoint] + FLT_BALLAST * 0.6) if is_nan(fltRoad) else fltRoad + 0.03 - FLT_RAIL
