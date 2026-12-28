class_name FlyCamera
extends Camera3D
## A free camera for looking round the island. It never goes under the ground or the sea.
##
## Drop it in: add it to the scene and point nodTerrain at the NoiseTerrain node.
##
## Keys: hold the right mouse button (or press Tab) to look, WASD to fly, E / Q up and down, Shift
## fast, mouse wheel to change speed. 1 to 9 jump to the viewpoints in IslandSettings.viewpoints().

signal view_changed(strName: String)

@export var nodTerrain: NoiseTerrain
@export var fltSpeed: float = 60.0                  # m/s
@export var fltFastTimes: float = 8.0               # with Shift
@export var fltClearance: float = 2.0               # least height above the ground or sea (m)

var _bolLooking: bool = false


func _ready() -> void:
	# The Compatibility renderer has a less precise depth buffer: distant land flickers without this.
	if NoiseTerrain.is_compatibility_renderer():
		near = maxf(near, 3.0)
		far = minf(far, 40000.0)


func _unhandled_input(evInput: InputEvent) -> void:
	if evInput is InputEventMouseButton:
		var evButton: InputEventMouseButton = evInput as InputEventMouseButton
		if evButton.button_index == MOUSE_BUTTON_RIGHT:
			_set_looking(evButton.pressed)
		elif evButton.pressed and evButton.button_index == MOUSE_BUTTON_WHEEL_UP:
			fltSpeed = minf(fltSpeed * 1.25, 2000.0)
		elif evButton.pressed and evButton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fltSpeed = maxf(fltSpeed / 1.25, 1.0)
	elif evInput is InputEventMouseMotion and _bolLooking:
		var evMotion: InputEventMouseMotion = evInput as InputEventMouseMotion
		rotation.y -= evMotion.relative.x * 0.0025
		rotation.x = clampf(rotation.x - evMotion.relative.y * 0.0025, -1.5, 1.5)
	elif evInput is InputEventKey:
		var evKey: InputEventKey = evInput as InputEventKey
		if not evKey.pressed or evKey.echo:
			return
		if evKey.physical_keycode == KEY_TAB:
			_set_looking(not _bolLooking)
		elif evKey.physical_keycode >= KEY_1 and evKey.physical_keycode <= KEY_9:
			go_to_view(evKey.physical_keycode - KEY_1)


## Off while another camera has the view.
func set_active(bolOn: bool) -> void:
	_set_looking(false)
	set_process(bolOn)
	set_process_unhandled_input(bolOn)
	if bolOn:
		make_current()


func _set_looking(bolOn: bool) -> void:
	_bolLooking = bolOn
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if bolOn else Input.MOUSE_MODE_VISIBLE


## Jumps to one of the island's viewpoints (0 is the first). Once the terrain is prepared.
func go_to_view(intView: int) -> void:
	var arrViews: Array[Dictionary] = (nodTerrain.settings as IslandSettings).viewpoints()
	if intView < 0 or intView >= arrViews.size():
		return
	var dicView: Dictionary = arrViews[intView]
	var vc2At: Vector2 = dicView.at
	var vc2To: Vector2 = dicView.to
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	var fltGround: float = _ground(vc2At)
	global_position = Vector3(vc2At.x - vc2Origin.x, fltGround + float(dicView.up), vc2At.y - vc2Origin.y)
	var vc2Look: Vector2 = vc2To - vc2At
	rotation = Vector3(-deg_to_rad(float(dicView.down)), atan2(-vc2Look.x, -vc2Look.y), 0.0)
	view_changed.emit(str(dicView.name))


## The ground or the water here, whichever is higher.
func _ground(vc2At: Vector2) -> float:
	var resIsland: IslandSettings = nodTerrain.settings as IslandSettings
	return maxf(resIsland.height(vc2At.x, vc2At.y), resIsland.water_level(vc2At.x, vc2At.y))


func _process(fltDelta: float) -> void:
	if nodTerrain == null or nodTerrain.get_cell_count() == 0:
		return
	var vc3Move: Vector3 = Vector3(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var fltRate: float = fltSpeed * (fltFastTimes if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	global_position += global_basis * vc3Move.normalized() * fltRate * fltDelta
	var fltGround: float = _ground(Vector2(global_position.x, global_position.z) + nodTerrain.get_origin())
	global_position.y = maxf(global_position.y, fltGround + fltClearance)
