class_name HelmetFinish
extends RefCounted
## The helmets that can only be won, put on whatever rider or driver a MotorbikeModel shows: pearl white with a winner's stripe
## for winning a race. The player's own characters keep the head they came with.
##
## Drop it in: BikeSetup.put_on() and BikeSetupCard call wear() each time after the model has its colours.

enum Kind { NONE, WHITE }

## What the helmet is painted for those who only see its colour, such as friends.
const COL_WHITE: Color = Color(0.97, 0.97, 0.98)
const COL_STRIPE: Color = Color(0.8, 0.07, 0.09)
const COL_EDGES: Color = Color(0.06, 0.08, 0.16)
const STR_BAND: String = "WinnersStripe"
## The stripe over the top, and the thin lines beside it: how wide each is, and how far it stands out, as shares of the helmet's half width.
const FLT_STRIPE: float = 0.3
const FLT_EDGE: float = 0.44
const FLT_OUT: float = 1.012


## enmKind.NONE takes one off again.
static func wear(nodModel: MotorbikeModel, enmKind: Kind) -> void:
	if nodModel == null or nodModel.nodRider == null:
		return
	var nodHead: MeshInstance3D = nodModel.nodRider.find_child("Head", true, false) as MeshInstance3D
	if nodHead == null or nodHead.mesh == null:
		return
	var nodOld: Node = nodHead.get_node_or_null(STR_BAND)
	if nodOld != null:
		nodHead.remove_child(nodOld)
		nodOld.queue_free()
		nodHead.material_override = nodHead.get_meta(STR_BAND) as Material
	if enmKind == Kind.NONE:
		return
	nodHead.set_meta(STR_BAND, nodHead.material_override)
	nodHead.material_override = _pearl(COL_WHITE)
	var nodBands: Node3D = Node3D.new()
	nodBands.name = STR_BAND
	nodBands.scale = nodHead.mesh.get_aabb().size * 0.5 # (A skater's is not round.)
	_band(nodBands, FLT_EDGE, FLT_OUT, COL_EDGES)
	_band(nodBands, FLT_STRIPE, FLT_OUT + 0.012, COL_STRIPE)
	nodHead.add_child(nodBands)


## A slice of a ball, over the top from front to back, on a helmet of 1 m from its middle to its outside.
static func _band(nodInto: Node3D, fltWide: float, fltOut: float, colLook: Color) -> void:
	const INT_ROUND: int = 32
	var stBand: SurfaceTool = SurfaceTool.new()
	stBand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fltHalf: float = fltWide * 0.5
	for intRow: int in INT_ROUND + 1:
		var fltTurn: float = TAU * float(intRow) / float(INT_ROUND)
		for fltAside: float in [-fltHalf, 0.0, fltHalf]:
			var fltFar: float = sqrt(1.0 - fltAside * fltAside)
			var vc3Out: Vector3 = Vector3(fltAside, cos(fltTurn) * fltFar, sin(fltTurn) * fltFar)
			stBand.set_normal(vc3Out)
			stBand.add_vertex(vc3Out * fltOut)
	for intRow: int in INT_ROUND:
		for intSide: int in 2:
			var intAt: int = intRow * 3 + intSide
			for intCorner: int in [intAt, intAt + 3, intAt + 1, intAt + 1, intAt + 3, intAt + 4]:
				stBand.add_index(intCorner)
	var nodBand: MeshInstance3D = MeshInstance3D.new()
	nodBand.mesh = stBand.commit()
	var matBand: StandardMaterial3D = _pearl(colLook)
	matBand.cull_mode = BaseMaterial3D.CULL_DISABLED
	nodBand.material_override = matBand
	nodInto.add_child(nodBand)


## Deep and shiny under a clear coat, with a glow along its edges.
static func _pearl(colLook: Color) -> StandardMaterial3D:
	var matPearl: StandardMaterial3D = StandardMaterial3D.new()
	matPearl.albedo_color = colLook
	matPearl.metallic = 0.25
	matPearl.roughness = 0.22
	matPearl.clearcoat_enabled = true
	matPearl.clearcoat_roughness = 0.05
	matPearl.rim_enabled = true
	matPearl.rim = 0.7
	matPearl.rim_tint = 0.15
	return matPearl
