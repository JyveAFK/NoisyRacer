class_name IslandRoads
extends RefCounted
## What the island's roads have that a real place gets from its map file: dual carriageways and traffic lights. (The bus
## stops are in RoadPlaces.) Worked out from the roads at every start, not saved, so the roads of a seed stay as they are.
##
## Drop it in: you don't; RoadNet calls add() on an island, before it makes the routes.
## A route that rides one of these dual carriageways goes left of the grass, which makes it another road for its lap
## times and ghosts (RoadRoute.bolDual). Change the numbers here and those start again.

## The roads that get one, by their numbers in RoadPlanner.plan(): the west coast road and the south-west road.
const ARR_DUALS: Array[int] = [4, 10]
## How long one is, with its two ends where the sides part and come together, and how long those are (m). Among all the
## places for one the longest wins.
const VC2_LONG: Vector2 = Vector2(800.0, 2000.0)
const FLT_EASE: float = 180.0
## Half the width of the grass in the middle (m).
const FLT_GRASS: float = 1.5
## Where one can be: no bend tighter than this (radius, m), no climb steeper (rise per metre), land no further above or
## below the road than this at so many metres to either side, and not this high in the hills (m).
const FLT_BEND: float = 250.0
const FLT_CLIMB: float = 0.06
const VC2_LAND: Vector2 = Vector2(5.0, 14.0)
const FLT_HIGHEST: float = 200.0
## How far it keeps from jumps and chicanes, from the ends of link roads, and from where a town or village begins (m).
const FLT_FROM_PIECE: float = 170.0
const FLT_FROM_LINK: float = 120.0
const FLT_FROM_TOWN: float = 100.0
## Bends are measured over this many points, either way.
const INT_LOOK: int = 8


static func add(resIsland: IslandSettings, arrRoads: Array[RoadLine], arrNodes: Array[Dictionary]) -> void:
	for intWhole: int in ARR_DUALS:
		var vc2Part: Vector2 = _find_part(resIsland, arrRoads, arrNodes, intWhole)
		if vc2Part.y <= vc2Part.x:
			push_warning("[IslandRoads] no room for a dual carriageway on road %d" % intWhole)
			continue
		for intRoad: int in RoadNet.lengths_of(arrRoads, intWhole):
			_split(arrRoads[intRoad], vc2Part)
	# Where whole roads cross in a town. The others there are roundabouts.
	for intNode: int in arrNodes.size():
		var dicNode: Dictionary = arrNodes[intNode]
		if dicNode.has("trunk") or dicNode.has("end") or dicNode.has("round") or not str(dicNode.name).contains("town"):
			continue
		var intMeet: int = 0
		for objRoad: RoadLine in arrRoads:
			intMeet += (1 if objRoad.intFrom == intNode else 0) + (1 if objRoad.intTo == intNode else 0)
		if intMeet > 2:
			dicNode["lights"] = true


## From and to, metres along the whole road, or zero.
static func _find_part(resIsland: IslandSettings, arrRoads: Array[RoadLine], arrNodes: Array[Dictionary], intWhole: int) -> Vector2:
	var objWhole: RoadLine = RoadNet.whole(arrRoads, intWhole)
	var vc2Never: PackedVector2Array = PackedVector2Array() # Metres along it: from and to.
	for intRoad: int in RoadNet.lengths_of(arrRoads, intWhole):
		var objRoad: RoadLine = arrRoads[intRoad]
		for dicPiece: Dictionary in objRoad.arrPieces:
			vc2Never.append(Vector2.ONE * (objRoad.fltBefore + float(dicPiece.at)) + Vector2(-FLT_FROM_PIECE, FLT_FROM_PIECE))
		var dicTo: Dictionary = arrNodes[objRoad.intTo]
		var fltTo: float = objRoad.fltBefore + objRoad.length()
		if dicTo.has("lane") or dicTo.has("round"): # The middle of the road is taken there.
			vc2Never.append(Vector2(fltTo + RoadWidths.FLT_BEGINS, fltTo - RoadWidths.FLT_BEGINS))
		elif dicTo.has("trunk") and float(dicTo.turn) >= RoadRoute.FLT_TURN:
			vc2Never.append(Vector2(fltTo - FLT_FROM_LINK, fltTo + FLT_FROM_LINK))
	var vc2Best: Vector2 = Vector2.ZERO
	var fltFrom: float = -1.0
	for intPoint: int in objWhole.vc3Points.size():
		var fltAlong: float = float(intPoint) * objWhole.fltStep
		var bolGood: bool = _is_good(resIsland, objWhole, arrNodes, intPoint)
		for vc2Here: Vector2 in vc2Never:
			bolGood = bolGood and (fltAlong < vc2Here.x or fltAlong > vc2Here.y)
		if not bolGood:
			fltFrom = -1.0
			continue
		if fltFrom < 0.0:
			fltFrom = fltAlong
		# (Both roads end at the west town: of a longer place the end nearest to it is taken.)
		var fltLong: float = minf(fltAlong - fltFrom, VC2_LONG.y)
		if fltLong >= maxf(VC2_LONG.x, vc2Best.y - vc2Best.x):
			vc2Best = Vector2(fltAlong - fltLong, fltAlong)
	return vc2Best


static func _is_good(resIsland: IslandSettings, objRoad: RoadLine, arrNodes: Array[Dictionary], intPoint: int) -> bool:
	if intPoint < INT_LOOK or intPoint >= objRoad.vc3Points.size() - INT_LOOK:
		return false
	var vc3At: Vector3 = objRoad.vc3Points[intPoint]
	var vc3Back: Vector3 = objRoad.vc3Points[intPoint - INT_LOOK]
	var vc3On: Vector3 = objRoad.vc3Points[intPoint + INT_LOOK]
	if vc3At.y > FLT_HIGHEST or absf(RoadPlanner.bend(vc3Back, vc3At, vc3On)) > 1.0 / FLT_BEND:
		return false
	if absf(vc3On.y - vc3Back.y) > FLT_CLIMB * objRoad.fltStep * float(INT_LOOK * 2):
		return false
	var vc3Right: Vector3 = Vector3(vc3Back.z - vc3On.z, 0.0, vc3On.x - vc3Back.x).normalized()
	for fltSide: float in [-1.0, 1.0]:
		var vc3Land: Vector3 = vc3At + vc3Right * fltSide * VC2_LAND.y
		if absf(resIsland.natural_height(vc3Land.x, vc3Land.z) - vc3At.y) > VC2_LAND.x:
			return false
	for dicNode: Dictionary in arrNodes:
		if dicNode.has("trunk") or dicNode.has("end"): # Only a turning.
			continue
		var fltTown: float = RoadSides.FLT_VILLAGE if str(dicNode.name).contains("village") else RoadSides.FLT_TOWN
		if Vector2(vc3At.x - (dicNode.at as Vector3).x, vc3At.z - (dicNode.at as Vector3).z).length() < fltTown + FLT_FROM_TOWN:
			return false
	return true


## Parts the two sides of this length of a road along vc2Part, metres along the whole road.
static func _split(objRoad: RoadLine, vc2Part: Vector2) -> void:
	if objRoad.fltBefore >= vc2Part.y or objRoad.fltBefore + objRoad.length() <= vc2Part.x:
		return
	objRoad.fltApart.resize(objRoad.vc3Points.size())
	for intPoint: int in objRoad.vc3Points.size():
		var fltAlong: float = objRoad.fltBefore + float(intPoint) * objRoad.fltStep
		var fltShare: float = smoothstep(0.0, FLT_EASE, minf(fltAlong - vc2Part.x, vc2Part.y - fltAlong))
		# What moves evenly is the middle of each side, where one rides, not the grass.
		objRoad.fltApart[intPoint] = RoadWidths.apart_for(RoadWidths.side_middle(FLT_GRASS) * fltShare)
