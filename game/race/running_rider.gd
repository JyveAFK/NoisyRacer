class_name RunningRider
extends Node3D
## A small figure in a rider's suit and helmet, running: for the dash to the toilet in the pits. Shapes made in code, or the
## player's own character (play()).
##
## Drop it in: a Node3D with its origin on the ground, facing -Z. PitView makes one for each rider and calls run_to() every
## frame.

## Steps a metre.
const FLT_STRIDE: float = 0.62
## A character's one foot through two steps: when, then how high the ankle is and how far back (m). On the ground until FLT_LIFTED, where it
## goes back as fast as the runner goes forward.
const ARR_STEP: Array[Vector3] = [
	Vector3(0.0, 0.1, -0.3), Vector3(0.36, 0.13, 0.28), Vector3(0.55, 0.42, 0.42), Vector3(0.75, 0.36, -0.05), Vector3(0.9, 0.2, -0.36),
]
const FLT_LIFTED: float = 0.36
const FLT_HIPS: float = 0.86                    # above the ground (m)

var _arrLegs: Array[Node3D] = []
var _arrArms: Array[Node3D] = []
var _nodBody: Node3D
var _matSuit: StandardMaterial3D = StandardMaterial3D.new()
var _matHelmet: StandardMaterial3D = StandardMaterial3D.new()
var _fltRan: float = 0.0
var _objOwn: SkinnedRider = null
var _dicParts: Dictionary = {}                  # what the character follows, as MotorbikeModel's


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


## Has this character run in place of the figure, if it has a skeleton that can.
func play(scnOwn: PackedScene) -> void:
	if scnOwn == null or _objOwn != null:
		return
	var nodOwn: Node3D = scnOwn.instantiate() as Node3D
	_objOwn = SkinnedRider.make(nodOwn, true, 0.6)
	if _objOwn == null:
		nodOwn.free()
		return
	for nodShape: Node in _nodBody.get_children():
		(nodShape as Node3D).visible = false
	_nodBody.add_child(nodOwn)
	_dicParts["Head"] = Node3D.new()
	for strSide: String in ["Left", "Right"]:
		for strPart: String in ["Arm", "Forearm", "Thigh", "Shin", "Boot"]:
			_dicParts[strPart + strSide] = Node3D.new()
	for strPart: String in _dicParts: # Nothing to see: they only say where things are.
		_nodBody.add_child(_dicParts[strPart] as Node3D)
	_run_own()


## The character's arms and legs, by how far it ran. (The body leans and bobs with _nodBody.)
func _run_own() -> void:
	var fltTwist: float = sin(_fltRan * FLT_STRIDE * TAU) * 0.18
	for intSide: int in 2:
		var strSide: String = "Left" if intSide == 0 else "Right"
		var fltOut: float = -1.0 if intSide == 0 else 1.0
		var fltShare: float = fposmod(_fltRan * FLT_STRIDE + 0.5 * float(intSide), 1.0)
		var vc2Foot: Vector2 = _step(fltShare)
		var vc3Hip: Vector3 = Vector3(0.09 * fltOut, FLT_HIPS, 0.0)
		var vc3Ankle: Vector3 = Vector3(0.07 * fltOut, vc2Foot.x, vc2Foot.y)
		var vc3Knee: Vector3 = SkinnedRider.joint(vc3Hip, vc3Ankle, 0.45, 0.44, Vector3(0.05 * fltOut, 0.3, -1.0))
		_lay("Thigh" + strSide, vc3Hip, vc3Knee)
		_lay("Shin" + strSide, vc3Knee, vc3Ankle)
		var fltToes: float = clampf((vc2Foot.x - 0.1) * 3.5, 0.0, 1.1) if fltShare > 0.2 and fltShare < 0.85 else -0.15 # Down behind, up in front.
		_lay("Boot" + strSide, vc3Ankle, vc3Ankle + Vector3(0.0, -sin(fltToes), -cos(fltToes)) * 0.18)
		# The arm goes with the other leg, its elbow bent.
		var fltSwing: float = -cos((fltShare - 0.05) * TAU)
		var vc3Shoulder: Vector3 = Vector3(0.18 * fltOut, FLT_HIPS + 0.48, 0.18 * fltTwist * fltOut)
		var vc3Elbow: Vector3 = vc3Shoulder + Vector3(0.07 * fltOut, -0.25, 0.08 - 0.17 * fltSwing)
		var vc3Hand: Vector3 = vc3Elbow + Vector3(-0.09 * fltOut, 0.05 + 0.12 * fltSwing, -0.23)
		_lay("Arm" + strSide, vc3Shoulder, vc3Elbow)
		_lay("Forearm" + strSide, vc3Elbow, vc3Hand)
	(_dicParts["Head"] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0.0, FLT_HIPS + 0.75, -0.05))
	_objOwn.follow(_dicParts, "")


static func _step(fltShare: float) -> Vector2:
	for intPart: int in ARR_STEP.size():
		var vc3From: Vector3 = ARR_STEP[intPart]
		var vc3To: Vector3 = ARR_STEP[(intPart + 1) % ARR_STEP.size()]
		var fltTo: float = vc3To.x if vc3To.x > vc3From.x else 1.0
		if fltShare < fltTo:
			var fltIn: float = (fltShare - vc3From.x) / (fltTo - vc3From.x)
			return Vector2(vc3From.y, vc3From.z).lerp(Vector2(vc3To.y, vc3To.z), fltIn if fltShare < FLT_LIFTED else smoothstep(0.0, 1.0, fltIn))
	return Vector2(ARR_STEP[0].y, ARR_STEP[0].z)


## A part from here to there, 1 m long before it is stretched, as SkinnedRider reads them.
func _lay(strPart: String, vc3From: Vector3, vc3To: Vector3) -> void:
	var vc3Along: Vector3 = vc3To - vc3From
	var vc3Side: Vector3 = vc3Along.cross(Vector3.BACK if absf(vc3Along.normalized().z) < 0.9 else Vector3.UP).normalized()
	(_dicParts[strPart] as Node3D).transform = Transform3D(Basis(vc3Side, vc3Along, vc3Side.cross(vc3Along.normalized())), (vc3From + vc3To) * 0.5)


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
	if _objOwn != null:
		_nodBody.position.y = 0.04 * absf(fltSwing)
		_run_own()
	global_position = vc3From.lerp(vc3To, clampf(fltFar / vc3From.distance_to(vc3To), 0.0, 1.0))
	global_basis = Basis.looking_at(-vc3Way if bolBack else vc3Way)
