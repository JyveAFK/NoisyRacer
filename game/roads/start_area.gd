class_name StartArea
extends Node3D
## The start and finish of the chosen route: a scene stood across the road at its first metre.
##
## Drop it in: a Node3D with nodTerrain and scnLine set. game/roads/start_line.tscn is a placeholder to
## swap for your own: its origin is the middle of the road on the line, and riders set off along its -z.
## The road there is straight and level for 20 m ahead, but behind the line it bends round a junction, so
## anything tall belongs ahead of it (tools/junction_check.gd looks). What the bike should hit needs a
## body on layer 3. Call stand_at() with the route (Main does). A Label3D called Start shows the countdown of an event
## (show_count()), and one called Finish faces who comes back round.

@export var nodTerrain: NoiseTerrain
@export var scnLine: PackedScene

## Anything further right than this (m) is beyond the gantry.
const FLT_RIGHT: float = 6.0

var _nodLine: Node3D = null
var _strStart: String = ""


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		if _nodLine != null:
			_nodLine.position -= vc3Offset)


## The countdown on the gantry, or "" for what is there otherwise.
func show_count(strSays: String) -> void:
	var lblStart: Label3D = _nodLine.get_node_or_null("Start") as Label3D if _nodLine != null else null
	if lblStart == null:
		return
	if _strStart.is_empty():
		_strStart = lblStart.text
	lblStart.text = strSays if not strSays.is_empty() else _strStart


## On a dual carriageway (bolDual) it only spans the side one rides on, and what stands on its right past that is left out.
func stand_at(objRoute: RoadRoute, bolDual: bool = false) -> void:
	if _nodLine == null:
		_nodLine = scnLine.instantiate() as Node3D
		add_child(_nodLine)
	var vc3At: Vector3 = objRoute.at(0.0)
	var vc3Way: Vector3 = objRoute.at(3.0) - vc3At
	for nodPart: Node in _nodLine.find_children("*", "Node3D", true, false):
		if (nodPart as Node3D).position.x > FLT_RIGHT and nodPart.get_parent() in [_nodLine, _nodLine.get_node_or_null("Solid")]:
			(nodPart as Node3D).visible = not bolDual
			if nodPart is CollisionShape3D:
				(nodPart as CollisionShape3D).set_deferred("disabled", bolDual)
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	_nodLine.transform = Transform3D(Basis.looking_at(Vector3(vc3Way.x, 0.0, vc3Way.z)), vc3At - Vector3(vc2Origin.x, 0.0, vc2Origin.y))
