class_name RaceBarriers
extends Node3D
## Closes the public roads for race day: wherever the route passes a junction, every road it does
## not take gets a row of barriers across it.
##
## Drop it in: a Node3D with nodTerrain and scnClosed set, the scene to stand across a closed road
## (game/roads/road_closed.tscn is a placeholder: its middle on the ground, facing along +z, about 8 m
## wide, with a solid body on layer 3 for the bike to hit). Call close_for() with the route.

## How far out of the junction they stand (m).
const FLT_OUT: float = 36.0

@export var nodTerrain: NoiseTerrain
@export var scnClosed: PackedScene


func _ready() -> void:
	nodTerrain.origin_shifted.connect(_on_origin_shifted)


## Puts the barriers out for this route, and takes the last ones in. Returns how many roads closed.
func close_for(objNet: RoadNet, objRoute: RoadRoute) -> int:
	for nodOld: Node in get_children():
		nodOld.queue_free()
	var arrClosed: Array[Dictionary] = closed_ends(objNet, objRoute)
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	for dicEnd: Dictionary in arrClosed:
		var vc3At: Vector3 = objNet.out_of(dicEnd, FLT_OUT)
		var vc3Towards: Vector3 = objNet.out_of(dicEnd, FLT_OUT - 4.0) - vc3At
		var nodClosed: Node3D = scnClosed.instantiate() as Node3D
		nodClosed.position = vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
		nodClosed.rotation.y = atan2(vc3Towards.x, vc3Towards.z)
		add_child(nodClosed)
	return arrClosed.size()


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
