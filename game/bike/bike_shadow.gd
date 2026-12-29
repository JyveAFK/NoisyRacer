class_name BikeShadow
extends Decal
## A soft dark patch under a MotorbikeController instead of its real shadow, which breaks up when the
## Sun's shadows are short or coarse. It is projected straight down, so it follows slopes, kerbs and
## banks by itself. It moves out under a leaning bike, gets wider and fainter in a jump, and in a crash
## the rider has one too.
##
## Drop it in: a Decal with nodBike set. The bike and rider are then drawn on INT_LAYER, so that it does
## not darken them, and throw no real shadow.

## Drawing layer of the bike and rider: everything but this gets the patch.
const INT_LAYER: int = 20
## How far down and up from the ground it reaches (m).
const FLT_DEEP: float = 1.2
## Of vc2Size, for a skater and for a trolley.
const VC2_SKATER: Vector2 = Vector2(0.75, 0.5)
const VC2_TROLLEY: Vector2 = Vector2(0.7, 0.62)

@export var nodBike: MotorbikeController
## Width and length on the road with the bike upright (m).
@export var vc2Size: Vector2 = Vector2(1.9, 3.3)
## 0 is none, 1 is black in the middle.
@export_range(0.0, 1.0) var fltStrength: float = 0.95
## It moves out to the side by the sine of the lean times this (m).
@export var fltLeanOut: float = 0.55
## This high up it is twice as wide and nearly gone (m).
@export var fltFadeHeight: float = 3.0

## The rider's own, only in a crash.
var _nodRider: Decal = null


func _ready() -> void:
	texture_albedo = make_patch()
	modulate = Color.BLACK
	cull_mask = 0xFFFFF & ~(1 << (INT_LAYER - 1))
	upper_fade = 0.2
	lower_fade = 0.2
	normal_fade = 0.2
	_nodRider = Decal.new()
	_nodRider.texture_albedo = texture_albedo
	_nodRider.modulate = modulate
	_nodRider.cull_mask = cull_mask
	_nodRider.upper_fade = upper_fade
	_nodRider.lower_fade = lower_fade
	_nodRider.normal_fade = normal_fade
	_nodRider.top_level = true
	_nodRider.visible = false
	add_child(_nodRider)
	top_level = true
	process_priority = nodBike.process_priority + 1 # After the bike has moved.
	if not nodBike.is_node_ready():
		await nodBike.ready
	nodBike.class_changed.connect(_claim_model)
	_claim_model()


## The bike and rider, or the sidecar, there now.
func _claim_model() -> void:
	for nodPart: Node in nodBike.nodModel.find_children("*", "GeometryInstance3D", true, false):
		(nodPart as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(nodPart as GeometryInstance3D).layers = 1 << (INT_LAYER - 1)


func _process(_fltDelta: float) -> void:
	visible = nodBike.is_visible_in_tree()
	if not visible:
		return
	var vc3At: Vector3 = nodBike.global_position
	var vc3Right: Vector3 = nodBike.forward().cross(Vector3.UP)
	# On a bank the wheels are above the ground the controller knows, but still on something.
	var fltUp: float = 0.0 if nodBike.bolGrounded else maxf(vc3At.y - nodBike.ground_at(vc3At), 0.0)
	var fltOver: float = sin(nodBike.fltShownLean) if not nodBike.bolCrashed else 0.0
	var vc2Wide: Vector2 = Vector2(vc2Size.x * (1.0 + 0.5 * absf(fltOver)) + nodBike.fltWider * 2.0, vc2Size.y + nodBike.fltLonger)
	if nodBike.bolSkates:
		vc2Wide *= VC2_SKATER
	elif nodBike.enmClass == MotorbikeController.Class.TROLLEY:
		vc2Wide *= VC2_TROLLEY
	if nodBike.bolCrashed: # It lies any way round.
		vc2Wide = Vector2.ONE * (vc2Size.x + vc2Size.y) * 0.5
	_lay(self, vc3At + vc3Right * fltOver * fltLeanOut + Vector3.DOWN * fltUp, fltUp, vc2Wide)
	global_basis = Basis(Vector3.UP, nodBike.fltHeading)
	_nodRider.visible = nodBike.bolCrashed and not nodBike.bolSpins and not nodBike.bolSkates
	if _nodRider.visible:
		var vc3Rider: Vector3 = nodBike.nodModel.nodRider.global_transform * Vector3(0.0, 0.85, 0.1) # The middle of the body.
		var fltGround: float = nodBike.ground_at(vc3Rider)
		_lay(_nodRider, Vector3(vc3Rider.x, fltGround, vc3Rider.z), maxf(vc3Rider.y - fltGround - 0.3, 0.0), Vector2(1.9, 1.9))


## Puts one at this place on the ground, for something fltUp metres above it.
func _lay(nodPatch: Decal, vc3Ground: Vector3, fltUp: float, vc2Wide: Vector2) -> void:
	var fltFar: float = clampf(fltUp / fltFadeHeight, 0.0, 1.0)
	nodPatch.size = Vector3(vc2Wide.x * (1.0 + fltFar), FLT_DEEP * 2.0, vc2Wide.y * (1.0 + fltFar * 0.6))
	nodPatch.albedo_mix = fltStrength * lerpf(1.0, 0.12, fltFar)
	nodPatch.global_position = vc3Ground


## An oval that is darkest along the middle, where the tyres are, and gone at its edge.
static func make_patch() -> ImageTexture:
	var intWide: int = 64
	var imgPatch: Image = Image.create_empty(intWide, intWide, true, Image.FORMAT_RGBA8)
	for intY: int in intWide:
		for intX: int in intWide:
			var vc2At: Vector2 = (Vector2(intX, intY) + Vector2(0.5, 0.5)) / float(intWide) * 2.0 - Vector2.ONE
			var fltSoft: float = 1.0 - smoothstep(0.2, 1.0, vc2At.length())
			var fltCore: float = 1.0 - smoothstep(0.3, 0.9, Vector2(vc2At.x * 2.4, vc2At.y).length())
			imgPatch.set_pixel(intX, intY, Color(1.0, 1.0, 1.0, clampf(fltSoft * 0.85 + fltCore * 0.4, 0.0, 1.0)))
	imgPatch.generate_mipmaps()
	return ImageTexture.create_from_image(imgPatch)
