class_name ShaderWarmup
extends Node
## Gets the web's and phones' renderer (Compatibility) ready behind the loading screen. It makes a shader's
## program the first time a material is drawn, and another for each mix of what touches it: the headlight, the
## patch under the bike (BikeShadow), both or neither. Each one is a hitch, a bad one in a browser. So every
## material is drawn once here with each mix, one a frame, on something tiny in front of the camera. After
## BubbleCity's CityWarmup. The computer's own renderer sorts this out by itself (is_needed()).
##
## Drop it in: Main makes one, calls start() for the title's view and again for a ride, and LoadingScreen waits for
## it. What was drawn once is not drawn again, also after the island is loaded again. The camera only sees this node's
## own layer meanwhile, so that the island does not get its programs made all in one frame.
## New materials need nothing here as long as they are on something in the scene by then, shown or hidden, or in
## _want_later().

## The render layer it draws on, and nothing else uses. (BikeShadow.INT_LAYER is the one after it.)
const INT_LAYER: int = 1 << 18
## A mix is this far from the next, its light and patch reach this far, and all are this far ahead of the camera (m).
const FLT_APART: float = 3.0
const FLT_REACH: float = 1.0
const FLT_AHEAD: float = 8.0

## A mix is a sum of these.
const INT_HEADLIGHT: int = 1
const INT_PATCH: int = 2
const INT_MIXES: int = 4
const ARR_MIX_NAMES: Array[String] = ["", " in the headlight", " under the bike", " under the bike in the headlight"]
## How many of the slowest materials are printed.
const INT_SLOWEST: int = 5

## What was drawn since the game started. The shaders are held on to, or their programs would go with the scene.
static var _dicSeen: Dictionary[String, Resource] = {}

var _camSeen: Camera3D = null
var _intMask: int = 0
var _nodSun: DirectionalLight3D = null
var _nodStage: Node3D = null # The lights and patches.
var _arrTodo: Array[GeometryInstance3D] = []
var _nodShown: GeometryInstance3D = null
var _intAll: int = 0
var _intStarted: int = 0
var _intDrawing: int = 0
## [how long drawing it took (ms), what it is].
var _arrTook: Array[Array] = []
var _mshBox: BoxMesh = BoxMesh.new()


static func is_needed() -> bool:
	return NoiseTerrain.is_compatibility_renderer() and DisplayServer.get_name() != "headless"


func _init() -> void:
	name = "ShaderWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mshBox.size = Vector3.ONE * 0.1


func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_before_draw)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_before_draw)
	RenderingServer.frame_post_draw.disconnect(_after_draw)
	stop()


func is_running() -> bool:
	return _camSeen != null


## 0 to 1.
func progress() -> float:
	return 1.0 if _intAll == 0 else 1.0 - float(_arrTodo.size()) / float(_intAll)


## Draws what is in the scene now and was not drawn before, in front of the camera in use.
## bolRide: with what a ride brings too, the patch under the bike and, with bolLamp, the headlight.
func start(nodMain: Main, bolRide: bool, bolLamp: bool) -> void:
	stop()
	var camNow: Camera3D = get_viewport().get_camera_3d()
	if camNow == null or not is_needed():
		return
	var arrMixes: Array[int] = [0]
	if bolRide:
		arrMixes.append(INT_PATCH)
		if bolLamp:
			arrMixes.append_array([INT_HEADLIGHT, INT_HEADLIGHT | INT_PATCH])
	_gather(nodMain, arrMixes)
	_intAll = _arrTodo.size()
	if _arrTodo.is_empty():
		return
	_intStarted = Time.get_ticks_usec()
	_arrTook.clear()
	_camSeen = camNow
	_intMask = camNow.cull_mask
	camNow.cull_mask = INT_LAYER
	_nodSun = nodMain.nodSun # A camera only lights with what it sees, and the Sun is in every mix.
	_nodSun.layers |= INT_LAYER
	_nodStage = _make_stage(arrMixes)
	camNow.add_child(_nodStage)


## Lets the camera see the island again. Also when it is cut short.
func stop() -> void:
	if is_instance_valid(_camSeen):
		_camSeen.cull_mask = _intMask
	if is_instance_valid(_nodSun):
		_nodSun.layers &= ~INT_LAYER
	if is_instance_valid(_nodStage):
		_nodStage.queue_free() # With what is on it.
	for nodLeft: GeometryInstance3D in _arrTodo:
		_dicSeen.erase(str(nodLeft.get_meta("key")))
		nodLeft.free()
	_arrTodo.clear()
	if _camSeen != null:
		_note_times()
	_camSeen = null
	_nodSun = null
	_nodStage = null
	_nodShown = null


func _process(_fltDelta: float) -> void:
	if not is_running():
		return
	if _nodShown != null:
		_nodShown.queue_free()
		_nodShown = null
	if _arrTodo.is_empty() or not is_instance_valid(_camSeen) or not _camSeen.current:
		stop()
		return
	_nodShown = _arrTodo.pop_front()
	_nodStage.add_child(_nodShown)


func _before_draw() -> void:
	_intDrawing = Time.get_ticks_usec()


func _after_draw() -> void:
	if _nodShown != null:
		_arrTook.append([float(Time.get_ticks_usec() - _intDrawing) / 1000.0, str(_nodShown.get_meta("what"))])


func _note_times() -> void:
	LoadTimings.note("Materials ready: %d drawn once, took %.2f s" % [_arrTook.size(), LoadTimings.seconds_since(_intStarted)])
	_arrTook.sort_custom(func(arrA: Array, arrB: Array) -> bool: return float(arrA[0]) > float(arrB[0]))
	for arrOne: Array in _arrTook.slice(0, INT_SLOWEST):
		LoadTimings.note("  slow material: %s: %.0f ms" % [arrOne[1], float(arrOne[0])])


# ---------------------------------------------------------------- what to draw

static func _spot(intMix: int) -> Vector3:
	return Vector3((float(intMix) - float(INT_MIXES - 1) * 0.5) * FLT_APART, 0.0, -FLT_AHEAD)


static func _make_stage(arrMixes: Array[int]) -> Node3D:
	var nodNew: Node3D = Node3D.new()
	nodNew.name = "WarmupStage"
	for intMix: int in arrMixes:
		if intMix & INT_HEADLIGHT:
			var nodBeam: SpotLight3D = SpotLight3D.new()
			nodBeam.spot_range = FLT_REACH
			nodBeam.shadow_enabled = false
			nodBeam.layers = INT_LAYER
			nodBeam.position = _spot(intMix) + Vector3(0.0, 0.0, FLT_REACH * 0.5)
			nodNew.add_child(nodBeam)
		if intMix & INT_PATCH:
			var nodPatch: Decal = Decal.new()
			nodPatch.texture_albedo = BikeShadow.make_patch()
			nodPatch.size = Vector3.ONE * FLT_REACH
			nodPatch.layers = INT_LAYER
			nodPatch.cull_mask = INT_LAYER
			nodPatch.position = _spot(intMix)
			nodNew.add_child(nodPatch)
	return nodNew


func _gather(nodMain: Main, arrMixes: Array[int]) -> void:
	_want_later(nodMain, arrMixes)
	for nodFound: Node in nodMain.find_children("*", "GeometryInstance3D", true, false):
		var nodEach: GeometryInstance3D = nodFound as GeometryInstance3D
		if nodEach is Label3D:
			_want_words(nodEach as Label3D, arrMixes)
		elif nodEach is MeshInstance3D:
			_want_mesh(nodEach, (nodEach as MeshInstance3D).mesh, false, arrMixes)
		elif nodEach is MultiMeshInstance3D and (nodEach as MultiMeshInstance3D).multimesh != null:
			_want_mesh(nodEach, (nodEach as MultiMeshInstance3D).multimesh.mesh, true, arrMixes)


## What may only come into the scene during the ride.
func _want_later(nodMain: Main, arrMixes: Array[int]) -> void:
	_want(nodMain.nodTerrain.terrain_material, false, arrMixes)
	_want(nodMain.nodTerrain.get_field_material(), false, arrMixes)
	for matTree: ShaderMaterial in nodMain.nodTerrain._tree_materials: # (The addon has no function for these.)
		_want(matTree, true, arrMixes)
	_want(nodMain.nodRoads.matRoad, false, arrMixes)
	_want(nodMain.nodRoads.matMarks, false, arrMixes)
	for bolMany: bool in [false, true]:
		_want(nodMain.nodSides.matSides, bolMany, arrMixes)
	_want(nodMain.nodSides.matLights, false, arrMixes)
	var mshPost: ArrayMesh = nodMain.nodSides.post_mesh()
	for intPart: int in mshPost.get_surface_count():
		_want(mshPost.surface_get_material(intPart), true, arrMixes)
	var matFalling: ShaderMaterial = ShaderMaterial.new()
	matFalling.shader = load("res://game/shaders/falling.gdshader") as Shader
	_want(matFalling, true, arrMixes)
	var lblWords: Label3D = RoadSideView.make_words({"text": "A", "colour": Color.WHITE, "at": Transform3D.IDENTITY, "wide": 0.1, "high": 0.1})
	_want_words(lblWords, arrMixes)
	lblWords.free()


func _want_mesh(nodFrom: GeometryInstance3D, mshFrom: Mesh, bolMany: bool, arrMixes: Array[int]) -> void:
	if nodFrom.material_override != null:
		_want(nodFrom.material_override, bolMany, arrMixes)
		return
	if mshFrom == null:
		return
	for intPart: int in mshFrom.get_surface_count():
		var matUsed: Material = mshFrom.surface_get_material(intPart)
		if nodFrom is MeshInstance3D:
			matUsed = (nodFrom as MeshInstance3D).get_active_material(intPart)
		_want(matUsed, bolMany, arrMixes)


## bolMany: as drawn by a MultiMesh, which takes programs of its own.
func _want(matIn: Material, bolMany: bool, arrMixes: Array[int]) -> void:
	if matIn == null:
		return
	var strLook: String = _key(matIn) + (" many" if bolMany else "")
	for intMix: int in arrMixes:
		var strKey: String = _mixed(strLook, intMix)
		if _dicSeen.has(strKey):
			continue
		_dicSeen[strKey] = matIn
		if matIn is ShaderMaterial:
			_dicSeen[strKey] = (matIn as ShaderMaterial).shader
		var nodNew: GeometryInstance3D
		if bolMany:
			var mmsOne: MultiMesh = MultiMesh.new()
			mmsOne.transform_format = MultiMesh.TRANSFORM_3D
			mmsOne.use_colors = true
			mmsOne.use_custom_data = true
			mmsOne.mesh = _mshBox
			mmsOne.instance_count = 1
			mmsOne.set_instance_transform(0, Transform3D.IDENTITY)
			mmsOne.set_instance_color(0, Color.WHITE)
			nodNew = MultiMeshInstance3D.new()
			(nodNew as MultiMeshInstance3D).multimesh = mmsOne
		else:
			nodNew = MeshInstance3D.new()
			(nodNew as MeshInstance3D).mesh = _mshBox
		nodNew.material_override = matIn
		_add(nodNew, intMix, strKey, _title(matIn) + (", many at once" if bolMany else ""))


func _want_words(lblFrom: Label3D, arrMixes: Array[int]) -> void:
	var strLook: String = "words %s" % [[lblFrom.shaded, lblFrom.double_sided, lblFrom.no_depth_test, lblFrom.fixed_size, lblFrom.billboard,
		lblFrom.alpha_cut, lblFrom.texture_filter, lblFrom.outline_size > 0]]
	for intMix: int in arrMixes:
		var strKey: String = _mixed(strLook, intMix)
		if _dicSeen.has(strKey):
			continue
		var lblNew: Label3D = lblFrom.duplicate(0) as Label3D # (0: without its script or signals.)
		lblNew.text = "A"
		lblNew.transform = Transform3D.IDENTITY
		lblNew.visible = true
		lblNew.visibility_range_end = 0.0
		_dicSeen[strKey] = null
		_add(lblNew, intMix, strKey, "words")


func _add(nodNew: GeometryInstance3D, intMix: int, strKey: String, strWhat: String) -> void:
	nodNew.set_meta("key", strKey)
	nodNew.set_meta("what", strWhat + ARR_MIX_NAMES[intMix])
	nodNew.layers = INT_LAYER
	nodNew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodNew.position = _spot(intMix)
	_arrTodo.append(nodNew)


## Drawing at less than full sharpness ends in another step, so the programs differ.
func _mixed(strLook: String, intMix: int) -> String:
	return "%s %d %s" % [strLook, intMix, get_viewport().scaling_3d_scale < 1.0]


## The same for materials that share a shader. A BaseMaterial3D's shader comes from its switches and choices and from
## which textures it has; its colours and numbers do not matter.
static func _key(matIn: Material) -> String:
	if matIn is ShaderMaterial:
		var shdUsed: Shader = (matIn as ShaderMaterial).shader
		return str(shdUsed.get_rid().get_id()) if shdUsed != null else ""
	var pckKey: PackedStringArray = PackedStringArray([matIn.get_class()])
	for dicProperty: Dictionary in matIn.get_property_list():
		if not int(dicProperty.usage) & PROPERTY_USAGE_STORAGE:
			continue
		var varValue: Variant = matIn.get(str(dicProperty.name))
		if varValue is bool or varValue is int:
			pckKey.append(str(varValue))
		elif int(dicProperty.type) == TYPE_OBJECT:
			pckKey.append(str(varValue != null))
	return " ".join(pckKey)


## What a material is called in the timings.
static func _title(matIn: Material) -> String:
	if matIn is ShaderMaterial and (matIn as ShaderMaterial).shader != null and not (matIn as ShaderMaterial).shader.resource_path.is_empty():
		return (matIn as ShaderMaterial).shader.resource_path.get_file()
	return matIn.get_class()
