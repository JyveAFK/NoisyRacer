class_name RaceBarriers
extends Node3D
## Closes the public roads for race day: wherever the route passes a junction, every road it does
## not take gets a row of barriers across it.
##
## Drop it in: a Node3D with nodTerrain and scnClosed set, one length of barrier to put side by side
## (game/roads/road_closed.tscn is a placeholder: its middle on the ground, facing along +z, FLT_LENGTH
## wide, with a solid body on layer 3 for the bike to hit. A child called Sign shows on every third one).
## Call close_for() with the route.
##
## They stand along the edge of the route itself, across the whole mouth of every closed road.

## From the edge of the route's tarmac, so its line and the give way lines are clear of them (m).
const FLT_OUT: float = 1.6
## Past the kerb at both ends, onto the pavement (m).
const FLT_MORE: float = 1.0
## Each length of barrier (m).
const FLT_LENGTH: float = 2.6
## They are drawn up to here (m).
const FLT_SEEN: float = 900.0
## And the words on their signs up to here (m).
const FLT_READ: float = 250.0

@export var nodTerrain: NoiseTerrain
@export var scnClosed: PackedScene


func _ready() -> void:
	nodTerrain.origin_shifted.connect(_on_origin_shifted)


## Puts the barriers out for this route, and takes the last ones in. Returns how many roads closed.
func close_for(objNet: RoadNet, objRoute: RoadRoute) -> int:
	for nodOld: Node in get_children():
		nodOld.queue_free()
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	for objJunction: RoadJunction in objNet.arrJunctions:
		for vc3Line: PackedVector3Array in lines(objJunction, objRoute):
			var fltLong: float = RoadPaint.length(vc3Line)
			var intCount: int = ceili(fltLong / FLT_LENGTH)
			for intOne: int in intCount:
				var fltAt: float = (float(intOne) + 0.5) * fltLong / float(intCount)
				var vc3Along: Vector3 = RoadPaint.along(vc3Line, fltAt + 0.5) - RoadPaint.along(vc3Line, fltAt - 0.5)
				var nodClosed: Node3D = scnClosed.instantiate() as Node3D
				nodClosed.position = RoadPaint.along(vc3Line, fltAt) - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
				nodClosed.rotation.y = atan2(-vc3Along.z, vc3Along.x) # Facing left of the line, to the route.
				var nodSign: Node3D = nodClosed.get_node_or_null("Sign") as Node3D
				if nodSign != null:
					nodSign.visible = intOne % 3 == 1
				for nodPart: Node in nodClosed.find_children("*", "GeometryInstance3D", true, false):
					(nodPart as GeometryInstance3D).visibility_range_end = FLT_READ if nodPart is Label3D else FLT_SEEN
				add_child(nodClosed)
	return closed_ends(objNet, objRoute).size()


## Where barriers stand at a junction: lines from kerb to kerb, with the route on their left.
static func lines(objJunction: RoadJunction, objRoute: RoadRoute) -> Array[PackedVector3Array]:
	var arrLines: Array[PackedVector3Array] = []
	var intUsed: PackedInt32Array = PackedInt32Array()
	for intEnd: int in objJunction.arrEnds.size():
		if objRoute.uses(int(objJunction.arrEnds[intEnd].road)):
			intUsed.append(intEnd)
	if intUsed.size() != 2:
		return arrLines
	var vc2Mouths: PackedVector2Array = objJunction.outline(FLT_MORE)
	if objJunction.intRound == RoadJunction.Round.LARGE: # Along the circle, across each way out.
		for intEnd: int in objJunction.arrEnds.size():
			if intUsed.has(intEnd):
				continue
			var vc3Across: PackedVector3Array = PackedVector3Array()
			for intStep: int in range(-60, 61):
				var vc2Way: Vector2 = objJunction.way_out(intEnd).rotated(deg_to_rad(float(intStep) * 0.75)) * (objJunction.fltSize + FLT_OUT)
				var vc3Here: Vector3 = objJunction.vc3At + Vector3(vc2Way.x, 0.0, vc2Way.y)
				if RoadJunction.is_in(Vector2(vc3Here.x, vc3Here.z), vc2Mouths):
					vc3Across.append(vc3Here)
			arrLines.append(vc3Across)
		return arrLines
	for intSide: int in 2:
		var vc3Now: PackedVector3Array = PackedVector3Array()
		for vc3At: Vector3 in objJunction.edge(intUsed[intSide], intUsed[1 - intSide], FLT_OUT, 120):
			if RoadJunction.is_in(Vector2(vc3At.x, vc3At.z), vc2Mouths):
				vc3Now.append(vc3At)
			else:
				if RoadPaint.length(vc3Now) > 3.0:
					arrLines.append(vc3Now)
				vc3Now = PackedVector3Array()
		if RoadPaint.length(vc3Now) > 3.0:
			arrLines.append(vc3Now)
	return arrLines


## The ends of roads (as RoadNet.roads_at() gives them) that this route goes past but not along.
static func closed_ends(objNet: RoadNet, objRoute: RoadRoute) -> Array[Dictionary]:
	var arrClosed: Array[Dictionary] = []
	for intNode: int in objNet.arrNodes.size():
		var arrEnds: Array[Dictionary] = objNet.roads_at(intNode)
		if not arrEnds.any(func(dicEnd: Dictionary) -> bool: return objRoute.uses(int(dicEnd.road))):
			continue
		for dicEnd: Dictionary in arrEnds:
			if not objRoute.uses(int(dicEnd.road)):
				arrClosed.append(dicEnd)
	return arrClosed


func _on_origin_shifted(vc3Offset: Vector3) -> void:
	for nodClosed: Node in get_children():
		(nodClosed as Node3D).position -= vc3Offset
