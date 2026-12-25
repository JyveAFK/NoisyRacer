class_name RoadRoute
extends RefCounted
## A way round the public roads: a list of whole roads, each ridden forwards or backwards, joined at
## the junctions with a proper corner. This is what a race is run on; every road not in it is closed.
##
## Drop it in: get one from RoadNet.arrRoutes. at() and side() give the line by distance; a lap
## starts again at the beginning.

const FLT_STEP: float = 4.0
## How far from a junction the route leaves one road and has joined the next (m).
const FLT_TURN: float = 26.0

## How far to either side of this line helpers may ride (m), and what they keep from the tarmac's edge and from
## islands.
const FLT_MOST: float = 2.4
const FLT_FROM_EDGE: float = 1.35
const FLT_FROM_ISLAND: float = 0.8

var strName: String = ""
## Numbers in RoadNet.arrRoads, and whether each is ridden from its first junction to its second.
var intRoads: PackedInt32Array = PackedInt32Array()
var bolForward: Array[bool] = []
var vc3Points: PackedVector3Array = PackedVector3Array()
## Racing speed at every point (m/s), from the corners, the braking for them and the hills.
var fltSpeeds: PackedFloat32Array = PackedFloat32Array()
## At every point, how far left (below 0) and right of the line there is room to ride (m). Both are left of it
## where an island stands in the middle of the road.
var fltLeft: PackedFloat32Array = PackedFloat32Array()
var fltRight: PackedFloat32Array = PackedFloat32Array()
## Seconds for a flying lap at those speeds.
var fltLapTime: float = 0.0


func length() -> float:
	return FLT_STEP * float(vc3Points.size())


## The middle of the route this far round it (m), curved smoothly between the points, in world positions.
func at(fltAlong: float) -> Vector3:
	var fltPoint: float = fposmod(fltAlong, length()) / FLT_STEP
	var intSize: int = vc3Points.size()
	var intPoint: int = mini(floori(fltPoint), intSize - 1)
	return vc3Points[intPoint].cubic_interpolate(vc3Points[(intPoint + 1) % intSize], vc3Points[(intPoint - 1 + intSize) % intSize], vc3Points[(intPoint + 2) % intSize], fltPoint - float(intPoint))


## The nearest to fltLine metres right of the line that there is room for here (m).
func aside(fltAlong: float, fltLine: float) -> float:
	if fltLeft.is_empty():
		return fltLine
	var intPoint: int = mini(floori(fposmod(fltAlong, length()) / FLT_STEP), fltLeft.size() - 1)
	var intNext: int = (intPoint + 1) % fltLeft.size()
	var fltPart: float = fposmod(fltAlong, FLT_STEP) / FLT_STEP
	var fltMost: float = lerpf(fltRight[intPoint], fltRight[intNext], fltPart)
	return clampf(fltLine, minf(lerpf(fltLeft[intPoint], fltLeft[intNext], fltPart), fltMost), fltMost)


## The place fltLine metres right of the line here, or as near as there is room for, in world positions.
func beside(fltAlong: float, fltLine: float = 0.0) -> Vector3:
	var vc3At: Vector3 = at(fltAlong)
	var fltAside: float = aside(fltAlong, fltLine)
	if fltAside == 0.0:
		return vc3At
	var vc3Way: Vector3 = at(fltAlong + FLT_STEP) - at(fltAlong - FLT_STEP)
	return vc3At + Vector3(-vc3Way.z, 0.0, vc3Way.x).normalized() * fltAside


func speed_at(fltAlong: float) -> float:
	var intPoint: int = mini(floori(fposmod(fltAlong, length()) / FLT_STEP), vc3Points.size() - 1)
	return lerpf(fltSpeeds[intPoint], fltSpeeds[(intPoint + 1) % fltSpeeds.size()], fposmod(fltAlong, FLT_STEP) / FLT_STEP)


## How sharply it bends here, seen from above: 1 / radius, positive to the right.
func bend_at(fltAlong: float) -> float:
	return RoadPlanner.bend(at(fltAlong - 10.0), at(fltAlong), at(fltAlong + 10.0))


func uses(intRoad: int) -> bool:
	return intRoads.has(intRoad)
