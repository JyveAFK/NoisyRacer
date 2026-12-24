class_name ViewHud
extends Label
## The read-out while looking round the island: version, frame rate, place, height and the keys.
##
## Drop it in: a Label with nodTerrain and nodCamera set. H hides it.

const FLT_MPH: float = 2.236936

@export var nodTerrain: NoiseTerrain
@export var nodCamera: FlyCamera

var _strView: String = ""


func _ready() -> void:
	nodCamera.view_changed.connect(func(strName: String) -> void: _strView = strName)


func _unhandled_key_input(evInput: InputEvent) -> void:
	var evKey: InputEventKey = evInput as InputEventKey
	if evKey != null and evKey.pressed and not evKey.echo and evKey.physical_keycode == KEY_H:
		visible = not visible


func _process(_fltDelta: float) -> void:
	if not visible:
		return
	var vc3At: Vector3 = nodTerrain.to_world(nodCamera.global_position)
	var strBuilding: String = "   building %d" % nodTerrain.get_pending_count() if nodTerrain.is_loading() else ""
	text = "NoisyRacer, build %s   seed %d   %d fps%s\n%s\nx %.0f  z %.0f   height %.0f m   flying at %.0f mph\n1 to 5 viewpoints   Right mouse or Tab look   WASD QE fly   Shift fast   Wheel speed   H hide" % [
		ProjectSettings.get_setting("application/config/version"), nodTerrain.settings.seed, Engine.get_frames_per_second(), strBuilding,
		_strView, vc3At.x, vc3At.z, vc3At.y, nodCamera.fltSpeed * FLT_MPH]
