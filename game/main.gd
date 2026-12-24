class_name Main
extends Node3D
## The main scene: once the island is known, starts the camera at the first viewpoint, before any
## ground is built, so the ground there is built first; then draws the roads and closes the ones the
## chosen route does not use.
##
## Drop it in: the root of game/main.tscn. The sun, sky, cameras, roads and terrain are nodes of their
## own there, to adjust in the editor; this only connects them.
##
## Keys: R rides along the route and stops again, N picks the next route.

signal route_changed(objRoute: RoadRoute, intClosed: int)

@export var nodTerrain: NoiseTerrain
@export var nodCamera: FlyCamera
@export var nodRide: RideCamera
@export var nodRoads: RoadView
@export var nodBarriers: RaceBarriers

## The chosen route's number in RoadNet.arrRoutes.
var intRoute: int = 0


func _ready() -> void:
	# The terrain may already have begun: its _ready() ran before this one.
	nodTerrain.stage_started.connect(_on_stage)


func _on_stage(intStep: int, _intTotal: int, _strTitle: String) -> void:
	if intStep == 3: # The island is prepared; the ground comes next.
		nodCamera.go_to_view(0)
		nodRoads.show_roads(get_net())
		choose_route(0)


func get_net() -> RoadNet:
	return (nodTerrain.settings as IslandSettings).objRoads


func choose_route(intWanted: int) -> void:
	var objNet: RoadNet = get_net()
	intRoute = posmod(intWanted, objNet.arrRoutes.size())
	var objRoute: RoadRoute = objNet.arrRoutes[intRoute]
	route_changed.emit(objRoute, nodBarriers.close_for(objNet, objRoute))
	if nodRide.objRoute != null:
		nodRide.start(objRoute)


func ride(bolOn: bool) -> void:
	if bolOn:
		nodCamera.set_active(false)
		nodRide.start(get_net().arrRoutes[intRoute])
	else:
		nodCamera.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, nodRide.global_rotation.y, 0.0)), nodRide.global_position + Vector3(0.0, 3.0, 0.0))
		nodRide.stop()
		nodCamera.set_active(true)


func _unhandled_key_input(evInput: InputEvent) -> void:
	var evKey: InputEventKey = evInput as InputEventKey
	if evKey == null or not evKey.pressed or evKey.echo or get_net() == null or nodTerrain.get_cell_count() == 0:
		return
	if evKey.physical_keycode == KEY_R:
		ride(nodRide.objRoute == null)
	elif evKey.physical_keycode == KEY_N:
		choose_route(intRoute + 1)
