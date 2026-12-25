extends SceneTree
## Checks that no ground covers the road while the island streams in and out along a route.
## Every piece of ground and its trees keep some settings of their own in one buffer (Project Settings,
## rendering/limits/global_shader_variables/buffer_size). When that is full, the pieces that get no room
## read somebody else's: their edges bend to a neighbour that is not there, up over the tarmac. So this
## flies along the routes at the highest detail and counts how much of the buffer is used.
## godot --headless --path . -s tools/ground_check.gd [-- --routes=0,1 --speed=150 --cells=11]

## Places in the buffer for each thing drawn with settings of its own (fixed in Godot).
const INT_EACH: int = 16
## Counted this often (m).
const FLT_EVERY: float = 100.0

var _intBad: int = 0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[ground_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	var intRoutes: PackedInt32Array = PackedInt32Array(range(RoadNet.ARR_ROUTES.size()))
	var fltSpeed: float = 150.0
	var intCells: int = GameSettings.ARR_DETAIL_CELLS.max()
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--routes="):
			intRoutes.clear()
			for strRoute: String in strArg.trim_prefix("--routes=").split(",", false):
				intRoutes.append(int(strRoute))
		elif strArg.begins_with("--speed="):
			fltSpeed = float(strArg.trim_prefix("--speed="))
		elif strArg.begins_with("--cells="):
			intCells = int(strArg.trim_prefix("--cells="))
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	var nodTerrain: NoiseTerrain = nodMain.get_node("NoiseTerrain") as NoiseTerrain
	nodTerrain.view_cells = intCells
	root.add_child(nodMain)
	while nodTerrain.get_cell_count() == 0:
		await process_frame
	var intRoom: int = floori(float(ProjectSettings.get_setting("rendering/limits/global_shader_variables/buffer_size")) / float(INT_EACH))
	for intRoute: int in intRoutes:
		var objRoute: RoadRoute = nodMain.get_net().arrRoutes[intRoute]
		nodMain.choose_route(intRoute)
		nodMain.ride(true)
		nodMain.nodRide.set_process(false)
		var intMost: int = 0
		var fltAt: float = 0.0
		var fltCount: float = 0.0
		var intLast: int = Time.get_ticks_usec()
		while fltAt < objRoute.length():
			var vc2Origin: Vector2 = nodTerrain.get_origin()
			nodMain.nodRide.global_position = objRoute.at(fltAt) + Vector3(-vc2Origin.x, 1.5, -vc2Origin.y)
			await process_frame
			var intNow: int = Time.get_ticks_usec()
			fltAt += fltSpeed * minf(float(intNow - intLast) / 1000000.0, 0.1)
			intLast = intNow
			if fltAt >= fltCount:
				fltCount += FLT_EVERY
				intMost = maxi(intMost, root.find_children("*", "MultiMeshInstance3D", true, false).size() + nodTerrain.get_cell_count() + nodTerrain.get_cached_count())
		_expect(intMost > 0 and intMost * 2 < intRoom, "%s: at most %d of the %d places used" % [objRoute.strName, intMost, intRoom])
	print("[ground_check] %s" % ("all good" if _intBad == 0 else "%d failed" % _intBad))
	quit(1 if _intBad > 0 else 0)
