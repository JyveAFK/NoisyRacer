class_name RoadLine
extends RefCounted
## One public road between two junctions: its middle line, a point every FLT_STEP metres (nearly: the
## step is stretched so the last point is exactly on the junction). Plain data, made by RoadPlanner.
##
## Drop it in: you don't; ask RoadNet.arrRoads for them. A place on a road is a distance along it and
## metres across it (right of the middle is positive), which is what riders and lanes will use.

const FLT_STEP: float = 4.0

enum Piece { STRAIGHT, CHICANE, JUMP, HAIRPIN }

var strName: String = ""
## The junctions at its two ends: numbers in RoadNet.arrNodes.
var intFrom: int = 0
var intTo: int = 0
## Metres between two points.
var fltStep: float = FLT_STEP
var vc3Points: PackedVector3Array = PackedVector3Array()
## Set pieces: {"kind": Piece, "at": metres along, "size": metres long or radius}.
var arrPieces: Array[Dictionary] = []
## The whole road this is a length of: a road is cut wherever a side road meets it. Its number in
## RoadPlanner.plan(), and how far along that whole road this length begins (m).
var intWhole: int = 0
var fltBefore: float = 0.0
## A small lane among the streets of a real place: narrower, without lines, paths or lamps.
var bolLane: bool = false
## A racetrack: only lines along its edges, and beside it what TrackSides gives it; and how wide it is, from edge to
## edge (m). From the map file; 0 is as wide as any road.
var bolTrack: bool = false
var fltWide: float = 0.0
## Such a racetrack through the streets of a town: its barriers stand right beside it, with houses close behind them.
var bolStreet: bool = false
## In a real place, how big a road it is: 0 is a main road, 6 a street people live on, 7 a lane. -1 is not known.
var intRank: int = -1
## The same at its start and at its end, where a road of a race route may have become another; and whether one really has
## to give way or stop there. From the map file, for RoadJunction to tell which road has priority.
var intRanks: PackedInt32Array = PackedInt32Array([-1, -1])
var bolGives: Array[bool] = [false, false]
## It ends by itself at its last point, where its lines go across (not where it is shut); and how wide the pavement
## is that closes it there, or 0 for none (m). RoadSides fills them in.
var bolDeadEnd: bool = false
var fltEndPath: float = 0.0
## In a real place: the RoadSides.Kind for every RoadSides.FLT_LOOK metres of the whole road, or -1 where the
## land decides. Empty on an island.
var intLooks: PackedInt32Array = PackedInt32Array()
## At every point, how much further out the tarmac's edges are than RoadNet.FLT_HALF_WIDTH, and how wide the
## gravel beside it is on the left and on the right (m). RoadWidths fills them in; empty is none.
var fltExtra: PackedFloat32Array = PackedFloat32Array()
var fltGravelLeft: PackedFloat32Array = PackedFloat32Array()
var fltGravelRight: PackedFloat32Array = PackedFloat32Array()
## And how wide the paving of a bay to stop in is there (m). PitBay fills them in; empty is none.
var fltPitLeft: PackedFloat32Array = PackedFloat32Array()
var fltPitRight: PackedFloat32Array = PackedFloat32Array()
## A racetrack's painted kerbs, which are ridden: how wide they are there, outside the tarmac (m). TrackSides fills them in.
var fltKerbLeft: PackedFloat32Array = PackedFloat32Array()
var fltKerbRight: PackedFloat32Array = PackedFloat32Array()
## A banked bend: at every point how much it falls to its right for each metre across (below 0 to its left). Its middle line
## already has the height it gives there; see rise(). And where those bends are, from and to (m). TrackSides.bank() fills
## them in; empty is level across.
var fltBank: PackedFloat32Array = PackedFloat32Array()
var vc2Banks: PackedVector2Array = PackedVector2Array()
## A dual carriageway: at every point half the width of the grass between its two sides (m), below
## RoadWidths.FLT_LEAST_RESERVE where they come together. From the map file, or from IslandRoads; empty is an ordinary road.
var fltApart: PackedFloat32Array = PackedFloat32Array()
## Where that grass is, with a kerb round it: from and to (m along the road), and whether it has a round end there (1 at
## the start, 2 at the end) or goes on into the junction. RoadWidths.lay_reserves() fills them in.
var vc2Reserves: PackedVector2Array = PackedVector2Array()
var intNoses: PackedInt32Array = PackedInt32Array()
## For each of them, where the steel barrier on it stops (1 at the start, 2 at the end) and does not go on past the
## junction there. See barrier().
var intStops: PackedInt32Array = PackedInt32Array()
## In a real place: where it is on a bridge, from and to (m along the road). The land below is left as it is there. From
## the map file; empty is none.
var vc2Bridges: PackedVector2Array = PackedVector2Array()
## The same for where it is in a tunnel: the land is cut away there, and TunnelMesh puts a roof with grass on it over that.
var vc2Tunnels: PackedVector2Array = PackedVector2Array()
## In a real place: where a railway crosses it or runs right beside it, on its left and on its right, from and to (m along
## the road). Nothing stands beside the road there. RailNet fills them in.
var vc2Rails: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
## Its lanes where it starts or ends at a large roundabout, as far as the map file knows them: x go in there, y come
## out (0 is not known), and the arrows in those that go in ("LA|R", from the left), or "". See lanes().
var vc2iLanes: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
var strArrows: PackedStringArray = PackedStringArray(["", ""])
## There it is wider for them: from the roundabout's corners as wide as it gets for x metres, and an ordinary road again
## after y. RoadWidths fills them in; zero is not.
var vc2Ways: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
## Where the strip begins and ends at the junctions' tarmac (m along the road), and which way is right there: across
## the way out of the junction, which is not quite across this road when it bends that near. Zero is as the road goes.
## See set_mouth().
var fltMouths: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var vc3Mouths: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
## From this rank on a street is small: people live on it.
const INT_SMALL_RANK: int = 5
## From a junction's edge to where across is only the road's own again (m).
const FLT_SWING: float = 6.0


func length() -> float:
	return fltStep * float(vc3Points.size() - 1)


## The middle of the road this far along it (m), in world positions.
func at(fltAlong: float) -> Vector3:
	var fltPoint: float = clampf(fltAlong / fltStep, 0.0, float(vc3Points.size() - 1))
	var intPoint: int = mini(floori(fltPoint), vc3Points.size() - 2)
	return vc3Points[intPoint].lerp(vc3Points[intPoint + 1], fltPoint - float(intPoint))


## The same, curved smoothly between the points, for the wheels of a bike.
func smooth(fltAlong: float) -> Vector3:
	var fltPoint: float = clampf(fltAlong / fltStep, 0.0, float(vc3Points.size() - 1))
	var intLast: int = vc3Points.size() - 1
	var intPoint: int = mini(floori(fltPoint), intLast - 1)
	return vc3Points[intPoint].cubic_interpolate(vc3Points[intPoint + 1], vc3Points[maxi(intPoint - 1, 0)], vc3Points[mini(intPoint + 2, intLast)], fltPoint - float(intPoint))


## vc2Out points out of the junction, whose tarmac ends fltTurn metres from this end of the road.
func set_mouth(bolStart: bool, fltTurn: float, vc2Out: Vector2) -> void:
	var intEnd: int = 0 if bolStart else 1
	var vc2On: Vector2 = vc2Out if bolStart else -vc2Out
	fltMouths[intEnd] = fltTurn if bolStart else length() - fltTurn
	vc3Mouths[intEnd] = Vector3(-vc2On.y, 0.0, vc2On.x)


## Which way is right here, given what it would be without junctions: turned near them so that the edges of the
## tarmac and of the paths meet theirs.
func swing(vc3Right: Vector3, fltAlong: float) -> Vector3:
	var intEnd: int = 0 if absf(fltAlong - fltMouths[0]) < absf(fltAlong - fltMouths[1]) else 1
	var fltShare: float = 1.0 - absf(fltAlong - fltMouths[intEnd]) / FLT_SWING
	if fltShare <= 0.0 or vc3Mouths[intEnd] == Vector3.ZERO:
		return vc3Right
	return vc3Right.lerp(vc3Mouths[intEnd], fltShare).normalized()


## Is this place on a bridge or in a tunnel, between walls right beside the tarmac, or within this many metres of one?
func on_bridge(fltAlong: float, fltMore: float = 0.0) -> bool:
	return is_in(vc2Bridges, fltAlong, fltMore) or in_tunnel(fltAlong, fltMore)


func in_tunnel(fltAlong: float, fltMore: float = 0.0) -> bool:
	return is_in(vc2Tunnels, fltAlong, fltMore)


static func is_in(vc2Parts: PackedVector2Array, fltAlong: float, fltMore: float) -> bool:
	for vc2Part: Vector2 in vc2Parts:
		if fltAlong > vc2Part.x - fltMore and fltAlong < vc2Part.y + fltMore:
			return true
	return false


## Its bridges and tunnels.
func walled() -> PackedVector2Array:
	return vc2Bridges + vc2Tunnels


## Where the parapets of one of its bridges stand on this side, from and to (m): a little past its ends, but not on a
## railway that crosses there.
func parapet(vc2Bridge: Vector2, fltSide: float) -> Vector2:
	var vc2Out: Vector2 = Vector2(maxf(vc2Bridge.x - RoadSides.FLT_PARAPET_MORE, 0.0), minf(vc2Bridge.y + RoadSides.FLT_PARAPET_MORE, length()))
	for vc2Part: Vector2 in vc2Rails[1 if fltSide > 0.0 else 0]:
		if vc2Part.x < vc2Bridge.x and vc2Part.y > vc2Out.x:
			vc2Out.x = minf(vc2Part.y, vc2Bridge.x)
		if vc2Part.y > vc2Bridge.y and vc2Part.x < vc2Out.y:
			vc2Out.y = maxf(vc2Part.x, vc2Bridge.y)
	return vc2Out


## Is there a railway on this side (-1 left, 1 right) here, or within this many metres along the road?
func on_rails(fltSide: float, fltAlong: float, fltMore: float = 0.0) -> bool:
	for vc2Part: Vector2 in vc2Rails[1 if fltSide > 0.0 else 0]:
		if fltAlong > vc2Part.x - fltMore and fltAlong < vc2Part.y + fltMore:
			return true
	return false


## Half the width of the kerbed grass in the middle here, 0 where there is none (m).
func reserve(fltAlong: float) -> float:
	for intPart: int in vc2Reserves.size():
		var vc2Part: Vector2 = vc2Reserves[intPart]
		if fltAlong < vc2Part.x or fltAlong > vc2Part.y:
			continue
		var fltHere: float = _between(fltApart, fltAlong)
		var fltFar: float = INF
		if intNoses[intPart] & 1:
			fltFar = fltAlong - vc2Part.x
		if intNoses[intPart] & 2:
			fltFar = minf(fltFar, vc2Part.y - fltAlong)
		if fltFar < fltHere: # A round end.
			var fltIn: float = 1.0 - fltFar / fltHere
			return fltHere * sqrt(maxf(1.0 - fltIn * fltIn, 0.0))
		return fltHere
	return 0.0


## The steel barrier on that grass: how far from the middle its two rails are (x, m), and how much of its height it has
## here (y, 0 to 1), as it comes up out of the ground where it begins. 0 is none.
func barrier(fltAlong: float) -> Vector2:
	for intPart: int in vc2Reserves.size():
		var vc2Part: Vector2 = vc2Reserves[intPart]
		if fltAlong < vc2Part.x or fltAlong > vc2Part.y:
			continue
		var fltShare: float = 1.0
		var fltLong: float = vc2Part.y - vc2Part.x
		if intStops[intPart] & 1:
			fltShare = (fltAlong - vc2Part.x - RoadWidths.FLT_RAIL_CLEAR) / RoadWidths.FLT_RAIL_EASE
			fltLong -= RoadWidths.FLT_RAIL_CLEAR + RoadWidths.FLT_RAIL_EASE
		if intStops[intPart] & 2:
			fltShare = minf(fltShare, (vc2Part.y - fltAlong - RoadWidths.FLT_RAIL_CLEAR) / RoadWidths.FLT_RAIL_EASE)
			fltLong -= RoadWidths.FLT_RAIL_CLEAR + RoadWidths.FLT_RAIL_EASE
		if fltShare <= 0.0 or (intStops[intPart] != 0 and fltLong < RoadWidths.FLT_RAIL_SHORTEST):
			return Vector2.ZERO
		return Vector2(RoadWidths.rail(_between(fltApart, fltAlong)), minf(fltShare, 1.0))
	return Vector2.ZERO


## Half of what is between the two sides here, whether there is a kerb round it or not (m).
func apart(fltAlong: float) -> float:
	return _between(fltApart, fltAlong)


## How far left of the middle of the road one rides here (m): in the middle of one's own side of a dual carriageway.
func own_side(fltAlong: float) -> float:
	return RoadWidths.side_middle(_between(fltApart, fltAlong))


## How many lanes go into a large roundabout at this end (x) and how many come out (y). Where the map does not say, a
## road has two in and one out, a small street one each.
func lanes(bolStart: bool) -> Vector2i:
	var vc2iKnown: Vector2i = vc2iLanes[0 if bolStart else 1]
	var bolDual: bool = apart(0.0 if bolStart else length()) >= RoadWidths.FLT_LEAST_RESERVE - 0.001
	var vc2iOut: Vector2i = Vector2i(1, 1) if bolLane or intRank >= INT_SMALL_RANK else Vector2i(2, 1)
	if vc2iKnown.x > 0:
		vc2iOut.x = vc2iKnown.x
	if vc2iKnown.y > 0:
		vc2iOut.y = vc2iKnown.y
	return vc2iOut.max(Vector2i(2, 2)) if bolDual else vc2iOut


## From the middle to the edge of the tarmac here (m).
func half(fltAlong: float) -> float:
	return RoadNet.FLT_HALF_WIDTH + _between(fltExtra, fltAlong)


## How wide the gravel beside the tarmac is here, on the left (-1) or the right (1) (m).
func gravel(fltSide: float, fltAlong: float) -> float:
	return _between(fltGravelRight if fltSide > 0.0 else fltGravelLeft, fltAlong)


## How wide the paving of a bay beside the tarmac is here, on the left (-1) or the right (1) (m).
func pit(fltSide: float, fltAlong: float) -> float:
	return _between(fltPitRight if fltSide > 0.0 else fltPitLeft, fltAlong)


## How wide the kerb is that a racetrack has here, on the left (-1) or the right (1), beside or on its run-off (m).
func kerb(fltSide: float, fltAlong: float) -> float:
	return _between(fltKerbRight if fltSide > 0.0 else fltKerbLeft, fltAlong)


## How much it falls to its right for each metre across here (below 0 to its left).
func bank(fltAlong: float) -> float:
	return _between(fltBank, fltAlong)


## How much higher than its middle it is this far to the right of that (m), if it is banked. Beside the tarmac it is
## level again, as high as the edge.
func rise(fltAcross: float, fltAlong: float) -> float:
	if fltBank.is_empty():
		return 0.0
	var fltHalf: float = half(fltAlong)
	return -bank(fltAlong) * clampf(fltAcross, -fltHalf, fltHalf)


## From the middle to where what stands beside the road is measured from: past the tarmac, and the gravel or a bay (m).
func edge(fltSide: float, fltAlong: float) -> float:
	return half(fltAlong) + gravel(fltSide, fltAlong) + pit(fltSide, fltAlong)


func _between(fltEach: PackedFloat32Array, fltAlong: float) -> float:
	if fltEach.is_empty():
		return 0.0
	var fltPoint: float = clampf(fltAlong / fltStep, 0.0, float(fltEach.size() - 1))
	var intPoint: int = mini(floori(fltPoint), fltEach.size() - 2)
	return lerpf(fltEach[intPoint], fltEach[intPoint + 1], fltPoint - float(intPoint))
