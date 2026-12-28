class_name RunningRider
extends Node3D
## A small figure in a rider's suit and helmet, running: for the dash to the toilet in the pits. Shapes made in code, to swap
## for your own.
##
## Drop it in: a Node3D with its origin on the ground, facing -Z. PitView makes one for each rider and calls run_to() every
## frame.

## Steps a metre.
const FLT_STRIDE: float = 0.62

var _arrLegs: Array[Node3D] = []
var _arrArms: Array[Node3D] = []
var _nodBody: Node3D
var _matSuit: StandardMaterial3D = StandardMaterial3D.new()
var _matHelmet: StandardMaterial3D = StandardMaterial3D.new()
var _fltRan: float = 0.0


func _init() -> void:
	_matSuit.roughness = 0.6
	_matHelmet.roughness = 0.35
	_nodBody = Node3D.new()
	add_child(_nodBody)
	_part(_nodBody, Vector3(0.0, 1.17, 0.0), Vector3(0.4, 0.58, 0.24), _matSuit)
	var mshHead: SphereMesh = SphereMesh.new()
	mshHead.radius = 0.16
	mshHead.height = 0.34
	mshHead.radial_segments = 16
	mshHead.rings = 8
	_mesh(_nodBody, Vector3(0.0, 1.64, -0.02), mshHead, _matHelmet)
	for fltSide: float in [-1.0, 1.0]:
		_arrLegs.append(_limb(Vector3(0.1 * fltSide, 0.9, 0.0), 0.88, 0.15))
		_arrArms.append(_limb(Vector3(0.25 * fltSide, 1.42, 0.0), 0.6, 0.11))


func _limb(vc3At: Vector3, fltLong: float, fltThick: float) -> Node3D:
	var nodJoint: Node3D = Node3D.new()
	nodJoint.position = vc3At
	_nodBody.add_child(nodJoint)
	_part(nodJoint, Vector3(0.0, -fltLong * 0.5, 0.0), Vector3(fltThick, fltLong, fltThick), _matSuit)
	return nodJoint


func _part(nodInto: Node3D, vc3At: Vector3, vc3Size: Vector3, matOf: StandardMaterial3D) -> void:
	var mshBox: BoxMesh = BoxMesh.new()
	mshBox.size = vc3Size
	_mesh(nodInto, vc3At, mshBox, matOf)


func _mesh(nodInto: Node3D, vc3At: Vector3, mshOf: PrimitiveMesh, matOf: StandardMaterial3D) -> void:
	var nodMesh: MeshInstance3D = MeshInstance3D.new()
	mshOf.material = matOf
	nodMesh.mesh = mshOf
	nodMesh.position = vc3At
	nodInto.add_child(nodMesh)


func wear(colSuit: Color, colHelmet: Color) -> void:
	_matSuit.albedo_color = colSuit
	_matHelmet.albedo_color = colHelmet


## This far (m) along the way from one place to another, in global positions, or on the way back.
func run_to(vc3From: Vector3, vc3To: Vector3, fltFar: float, bolBack: bool) -> void:
	var vc3Way: Vector3 = (vc3To - vc3From) * Vector3(1.0, 0.0, 1.0)
	if vc3Way.length_squared() < 0.01:
		return
	_fltRan = fltFar
	var fltSwing: float = sin(_fltRan * PI * FLT_STRIDE * 2.0)
	for intSide: int in 2:
		_arrLegs[intSide].rotation.x = fltSwing * (0.9 if intSide == 0 else -0.9)
		_arrArms[intSide].rotation.x = fltSwing * (-0.9 if intSide == 0 else 0.9)
	_nodBody.position.y = absf(fltSwing) * 0.07
	_nodBody.rotation.x = -0.18 # Leaning into it.
	global_position = vc3From.lerp(vc3To, clampf(fltFar / vc3From.distance_to(vc3To), 0.0, 1.0))
	global_basis = Basis.looking_at(-vc3Way if bolBack else vc3Way)
