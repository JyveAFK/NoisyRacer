class_name RoadFaults
extends RefCounted
## Finds what must not be in planned roads: two that run into each other away from a junction, a road that meets itself, a corner
## that is too tight, a slope that is too steep. It takes about a tenth of a second for a whole island. RoadPlanner.plan_well()
## plans the roads of a seed again with other dice if there is any, before side roads and everything beside them are made.
##
## Drop it in: call the static functions. of() gives a line for each fault.

## Two roads stay this far apart, and more where one is higher, up to the second; nearer than the third to a place where both
## begin they need not (m). And no corner is tighter than the last.
const FLT_APART: float = 26.0
const FLT_APART_MOST: float = 60.0
const FLT_APART_FROM: float = 75.0
const FLT_NO_TIGHTER: float = 15.0
## Steeper than this (rise per metre) is a fault. (RoadPlanner aims for less.)
const FLT_TOO_STEEP: float = 0.21
## A corner is a fault only if it is tighter than this (m).
const FLT_TOO_TIGHT: float = 14.0
## How bad a fault is: the least is a steep link, as the land between two roads leaves it no other way. A road that can't be ridden
## is far worse than any steep one.
const INT_POOR: int = 10
const INT_BROKEN: int = 1000
const STR_STEEP: String = "climbs"
const STR_STEEP_LINK: String = "link climbs"


## What is wrong with these roads, a line each. They must be whole, not cut into lengths yet, and without lanes and streets: those
## join them half way, and are laid clear of everything else.
static func of(arrRoads: Array[RoadLine]) -> Array[String]:
	var arrOut: Array[String] = []
	for intRoad: int in arrRoads.size():
		var objRoad: RoadLine = arrRoads[intRoad]
		for intOther: int in intRoad:
			if meets(objRoad, arrRoads[intOther]):
				arrOut.append("%s runs into %s" % [objRoad.strName, arrRoads[intOther].strName])
		if meets_itself(objRoad):
			arrOut.append("%s runs into itself" % objRoad.strName)
		if tightest(objRoad) < FLT_TOO_TIGHT:
			arrOut.append("%s has a corner of %.0f m" % [objRoad.strName, tightest(objRoad)])
		if RoadPlanner.steepest(objRoad) > FLT_TOO_STEEP:
			arrOut.append("%s %s %.0f%%" % [objRoad.strName, STR_STEEP, RoadPlanner.steepest(objRoad) * 100.0])
	return arrOut


## How bad they are together: 0 is none.
static func weight(arrFaults: Array[String]) -> int:
	var intSum: int = 0
	for strFault: String in arrFaults:
		if strFault.contains(STR_STEEP_LINK):
			intSum += 1
		else:
			intSum += INT_POOR if strFault.contains(STR_STEEP) else INT_BROKEN
	return intSum


static func tightest(objRoad: RoadLine) -> float:
	var fltMost: float = 0.00001
	for intPoint: int in range(2, objRoad.vc3Points.size() - 2):
		fltMost = maxf(fltMost, absf(RoadPlanner.bend(objRoad.vc3Points[intPoint - 2], objRoad.vc3Points[intPoint], objRoad.vc3Points[intPoint + 2])))
	return 1.0 / fltMost


## Do two roads come too near each other, away from a place where both begin? The more so, the higher one is above the other.
static func meets(objA: RoadLine, objB: RoadLine) -> bool:
	var recA: Rect2 = _around(objA).grow(FLT_APART_MOST)
	if not recA.intersects(_around(objB)):
		return false
	var dicHere: Dictionary[Vector2i, PackedInt32Array] = {}
	for bolFind: bool in [false, true]:
		var objRoad: RoadLine = objB if bolFind else objA
		var intEnds: int = floori(FLT_APART_FROM / objRoad.fltStep)
		for intPoint: int in range(0, objRoad.vc3Points.size(), 2):
			var vc3At: Vector3 = objRoad.vc3Points[intPoint]
			if not recA.has_point(Vector2(vc3At.x, vc3At.z)):
				continue
			var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / FLT_APART_MOST), floori(vc3At.z / FLT_APART_MOST))
			if not bolFind:
				var intHere: PackedInt32Array = dicHere.get(vc2iSquare, PackedInt32Array())
				intHere.append(intPoint)
				dicHere[vc2iSquare] = intHere
				continue
			var bolEnd: bool = intPoint < intEnds or intPoint >= objRoad.vc3Points.size() - intEnds
			for intDown: int in range(-1, 2):
				for intOver: int in range(-1, 2):
					for intOther: int in dicHere.get(vc2iSquare + Vector2i(intOver, intDown), PackedInt32Array()):
						if bolEnd and (intOther < intEnds or intOther >= objA.vc3Points.size() - intEnds):
							continue
						var vc3Off: Vector3 = objA.vc3Points[intOther] - vc3At
						if Vector2(vc3Off.x, vc3Off.z).length() < minf(FLT_APART + absf(vc3Off.y) * 3.0, FLT_APART_MOST):
							return true
	return false


static func _around(objRoad: RoadLine) -> Rect2:
	var recAll: Rect2 = Rect2(objRoad.vc3Points[0].x, objRoad.vc3Points[0].z, 0.0, 0.0)
	for vc3At: Vector3 in objRoad.vc3Points:
		recAll = recAll.expand(Vector2(vc3At.x, vc3At.z))
	return recAll


## Does it come back to within a few metres of itself anywhere?
static func meets_itself(objRoad: RoadLine) -> bool:
	const FLT_SQUARE: float = 30.0
	var dicHere: Dictionary[Vector2i, PackedInt32Array] = {}
	var intApart: int = ceili(100.0 / objRoad.fltStep)
	for intPoint: int in range(0, objRoad.vc3Points.size(), 2):
		var vc3At: Vector3 = objRoad.vc3Points[intPoint]
		var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / FLT_SQUARE), floori(vc3At.z / FLT_SQUARE))
		for intDown: int in range(-1, 2):
			for intOver: int in range(-1, 2):
				for intOther: int in dicHere.get(vc2iSquare + Vector2i(intOver, intDown), PackedInt32Array()):
					var vc3Other: Vector3 = objRoad.vc3Points[intOther]
					if intPoint - intOther > intApart and Vector2(vc3At.x - vc3Other.x, vc3At.z - vc3Other.z).length() < FLT_SQUARE:
						return true
		var intHere: PackedInt32Array = dicHere.get(vc2iSquare, PackedInt32Array())
		intHere.append(intPoint)
		dicHere[vc2iSquare] = intHere
	return false
