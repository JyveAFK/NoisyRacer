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


func length() -> float:
	return fltStep * float(vc3Points.size() - 1)


## The middle of the road this far along it (m), in world positions.
func at(fltAlong: float) -> Vector3:
	var fltPoint: float = clampf(fltAlong / fltStep, 0.0, float(vc3Points.size() - 1))
	var intPoint: int = mini(floori(fltPoint), vc3Points.size() - 2)
	return vc3Points[intPoint].lerp(vc3Points[intPoint + 1], fltPoint - float(intPoint))
