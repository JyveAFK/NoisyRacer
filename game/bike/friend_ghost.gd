class_name FriendGhost
extends GhostBike
## A friend's lap to race against: a ghost in another colour than the player's own, with the friend's name and
## time above it. The lap is one that GhostShare fetched, and is ridden whatever class or weather the player has. As with
## the player's own ghost, a difference in riding help makes it slower or faster; the name then says so.
##
## Drop it in: a Node3D with nodTerrain and nodBike set, and bolOn. Give it a lap with race().

const COL_FRIEND: Color = Color(1.0, 0.58, 0.78)
## The name is this far above the road, and gone further away than this (m).
const FLT_NAME_HIGH: float = 2.5
const FLT_NAME_FAR: float = 400.0

## {"name": whose, "code": their share code, "slot": one of GhostRider.lap_names(), "time": seconds,
## "help": the most riding help it had, if that is known, "notes": PackedFloat32Array}, or empty.
var dicLap: Dictionary = {}

var _lblName: Label3D = null


func _ready() -> void:
	colGhost = COL_FRIEND


## Races this lap of this route from now on, or none if it is empty.
func race(objFor: RoadRoute, dicWanted: Dictionary) -> void:
	objRoute = objFor
	dicLap = dicWanted


func _to_race() -> PackedFloat32Array:
	return dicLap.notes if not dicLap.is_empty() else PackedFloat32Array()


func _help_raced() -> float:
	return GhostRider.known_help(str(dicLap.get("slot", "")), dicLap.get("help"))


func _class_raced() -> MotorbikeController.Class:
	return RoadBike.class_of(str(dicLap.get("slot", "")))


func _show() -> void:
	super()
	if not visible:
		return
	if _lblName == null:
		_lblName = make_name(COL_FRIEND.lightened(0.25))
		add_child(_lblName)
	var intSlower: int = roundi((1.0 - pace()) * 100.0)
	_lblName.text = "%s  %s%s" % [who(dicLap), RideStats.time_text(float(dicLap.time)), "" if intSlower == 0 else "\n%d%% %s" % [absi(intSlower), "slower" if intSlower > 0 else "faster"]]
	_lblName.global_position = _nodModel.global_position + Vector3(0.0, FLT_NAME_HIGH, 0.0)
	var camNow: Camera3D = get_viewport().get_camera_3d()
	if camNow != null:
		var fltFar: float = camNow.global_position.distance_to(_lblName.global_position)
		_lblName.visible = fltFar < FLT_NAME_FAR
		_lblName.modulate.a = 0.9 * smoothstep(2.0, 6.0, fltFar) # Not in the way close by.
		_lblName.outline_modulate.a = _lblName.modulate.a


## Whose lap it is: the name, or the share code of somebody without one.
static func who(dicOf: Dictionary) -> String:
	return str(dicOf.code) if str(dicOf.name).is_empty() else str(dicOf.name)


## A name to hang above a bike, in this colour, as easy to read far off as near.
static func make_name(colText: Color) -> Label3D:
	var lblNew: Label3D = Label3D.new()
	lblNew.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lblNew.fixed_size = true
	lblNew.pixel_size = 0.0006
	lblNew.font_size = 56
	lblNew.outline_size = 18
	lblNew.modulate = colText
	lblNew.outline_modulate = Color.BLACK
	lblNew.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return lblNew
