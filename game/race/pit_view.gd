class_name PitView
extends Node3D
## What stands in the bay beside the start (PitBay) in an event with stops: a box for each rider with fuel and tyres, the
## toilet, and a board where it begins. While a rider is off to the toilet it shows them running there and back.
##
## Drop it in: a Node3D with nodTerrain, nodRace and the three scenes set, all placeholders to swap for your own. Each has its
## origin on the paving, riders face -z and the road is on +x. A Label3D called Number in the box gets its number, and of the
## nodes Free and Engaged in the cabin one shows. What the bike should hit needs a body on layer 3. Main calls show_for().

@export var nodTerrain: NoiseTerrain
@export var nodRace: RaceEvent
@export var scnBox: PackedScene
@export var scnCabin: PackedScene
@export var scnSign: PackedScene

## The board: this far into the bay, and this far past its paving there (m).
const VC2_SIGN: Vector2 = Vector2(5.0, 0.95)
## Where riders get off, and stand before the door (m, from the middle of the bike to its left, and from the cabin's to the road).
const FLT_OFF: float = 0.6
const FLT_DOOR: float = 0.95

var _objBay: PitBay = null
var _nodCabin: Node3D = null
var _arrRunners: Array[RunningRider] = []


func _ready() -> void:
	nodTerrain.origin_shifted.connect(func(vc3Offset: Vector3) -> void:
		for nodPart: Node in get_children():
			(nodPart as Node3D).position -= vc3Offset)


## Puts everything up beside this route's bay, or with null takes it away.
func show_for(objRoute: RoadRoute) -> void:
	_objBay = objRoute.objPit if objRoute != null else null
	for nodOld: Node in get_children():
		remove_child(nodOld)
		nodOld.queue_free()
	_arrRunners.clear()
	_nodCabin = null
	if _objBay == null:
		return
	for intBox: int in _objBay.arrBoxes.size():
		var nodBox: Node3D = _stand(scnBox, _objBay.place(_objBay.arrBoxes[intBox], _objBay.fltBoxOut))
		var lblNumber: Label3D = nodBox.get_node_or_null("Number") as Label3D
		if lblNumber != null:
			lblNumber.text = str(_objBay.arrBoxes.size() - intBox)
	_nodCabin = _stand(scnCabin, _objBay.place(_objBay.vc2Cabin.x, _objBay.vc2Cabin.y))
	var trnSign: Transform3D = _objBay.place(VC2_SIGN.x, _objBay.wide(VC2_SIGN.x) + VC2_SIGN.y)
	_stand(scnSign, Transform3D(_level(trnSign.basis), trnSign.origin))
	for objOne: RaceEvent.Rider in nodRace.arrRiders:
		var nodRunner: RunningRider = RunningRider.new()
		var arrWorn: Array[Color] = objOne.nodRides.nodModel.colours()
		nodRunner.wear(arrWorn[3], arrWorn[2])
		nodRunner.play(objOne.nodRides.nodModel.scnRider)
		nodRunner.visible = false
		add_child(nodRunner)
		_arrRunners.append(nodRunner)


func _stand(scnPart: PackedScene, trnAt: Transform3D) -> Node3D:
	var nodPart: Node3D = scnPart.instantiate() as Node3D
	var vc2Origin: Vector2 = nodTerrain.get_origin()
	nodPart.transform = Transform3D(trnAt.basis, trnAt.origin - Vector3(vc2Origin.x, 0.0, vc2Origin.y))
	add_child(nodPart)
	return nodPart


static func _level(bscSloping: Basis) -> Basis:
	return Basis.looking_at(Vector3(-bscSloping.z.x, 0.0, -bscSloping.z.z))


func _process(_fltDelta: float) -> void:
	if _objBay == null:
		return
	var bolEngaged: bool = false
	for intRider: int in mini(_arrRunners.size(), nodRace.arrRiders.size()):
		bolEngaged = _show_run(nodRace.arrRiders[intRider].nodRides, _arrRunners[intRider]) or bolEngaged
	for arrPart: Array in [["Free", not bolEngaged], ["Engaged", bolEngaged]]:
		var nodPart: Node3D = _nodCabin.get_node_or_null(str(arrPart[0])) as Node3D
		if nodPart != null:
			nodPart.visible = bool(arrPart[1])


## A rider on foot; RoadBike takes the one on the bike away meanwhile. True while they are in there.
func _show_run(nodBike: RoadBike, nodRunner: RunningRider) -> bool:
	var bolAway: bool = nodBike.objNeeds != null and nodBike.objNeeds.is_away()
	if not bolAway:
		nodRunner.visible = false
		return false
	var fltThere: float = nodBike.objNeeds.away()
	nodRunner.visible = fltThere < 0.999
	var vc3From: Vector3 = nodBike.global_position - nodBike.global_basis.x * (FLT_OFF + nodBike.fltWider)
	var vc3To: Vector3 = _nodCabin.global_transform * Vector3(FLT_DOOR, 0.0, 0.0)
	nodRunner.run_to(vc3From, vc3To, fltThere * vc3From.distance_to(vc3To), nodBike.objNeeds.share(RideNeeds.Job.TOILET) > 0.5 or nodBike.objNeeds.intDoing != RideNeeds.Job.TOILET)
	return not nodRunner.visible
