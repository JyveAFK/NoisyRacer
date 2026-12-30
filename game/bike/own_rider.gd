class_name OwnRider
extends Node3D
## Your own character from the Models dock (the ModelOverride addon) as the player's rider, on every vehicle at once: one file,
## user_models/scenes/ride/rider.glb, or any other picked for "ride/rider" in the dock, with a material of yours over it if you pick
## one there. user_models/ never goes to GitHub, and without anything in it all riders are the placeholders.
##
## Drop it in: nothing to do. RoadBike and BikeSetupCard call dress() before a model is built, and PitView uses scene(). A scene that is
## set in scnRider or scnPassenger of one vehicle's model in main.tscn goes before the dock's there. How a character is bent: SkinnedRider.
##
## The node itself is only what goes into scnRider: it gets the model from the addon whenever it is made.

const STR_RIDER: String = "ride/rider"
const STR_PASSENGER: String = "ride/passenger"  # the sidecar's; without one the rider sits there too

@export var strId: String = "":
	set(strNew):
		strId = strNew
		for nodOld: Node in get_children():
			nodOld.free()
		var nodOwn: Node3D = ModelOverride.instantiate_override(strId) if not strId.is_empty() else null
		if nodOwn != null:
			add_child(nodOwn)


## Your model for this id as a scene, or null if there is none.
static func scene(strWhich: String) -> PackedScene:
	if not ModelOverride.has_override(strWhich):
		return null
	var nodOwn: OwnRider = OwnRider.new()
	nodOwn.name = "OwnRider"
	nodOwn.strId = strWhich
	var scnOut: PackedScene = null
	if nodOwn.get_child_count() > 0: # (Else it didn't load, and the addon has said so.)
		scnOut = PackedScene.new()
		scnOut.pack(nodOwn) # Without the model, which has no owner: only the id.
	nodOwn.free()
	return scnOut


## Puts your characters on this model where it has none of its own yet. Before it is built.
static func dress(nodModel: MotorbikeModel) -> void:
	if nodModel.scnRider == null:
		nodModel.scnRider = scene(STR_RIDER)
	if nodModel is SidecarModel:
		var nodSidecar: SidecarModel = nodModel as SidecarModel
		if nodSidecar.scnPassenger == null:
			nodSidecar.scnPassenger = scene(STR_PASSENGER)
		if nodSidecar.scnPassenger == null:
			nodSidecar.scnPassenger = nodSidecar.scnRider
