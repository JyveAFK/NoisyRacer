class_name BoatMesh
extends LandmarkMesh
## Builds the boats that lie in the harbour of a map file (PlaceMap.arrBoats): one motor yacht and one sailing boat, both a
## metre long, which LandmarkView shows at every berth as long as each is there. Nobody can reach them.
##
## Drop it in: you don't; LandmarkView uses it. +z is the bow, and the water is at 0.

const COL_HULL: Color = Color(0.93, 0.93, 0.92)
const COL_BAND: Color = Color(0.1, 0.16, 0.28)
const COL_DECK: Color = Color(0.68, 0.53, 0.36)
const COL_GLASS: Color = Color(0.2, 0.26, 0.31)
const COL_MAST: Color = Color(0.78, 0.79, 0.8)
## One no longer than this can have a mast (m), and so many out of four do.
const FLT_SAILS: float = 18.0
const INT_SAILS: int = 2
## From stern to bow: how far along, how far out the deck and the water line are, and how high the deck is. Shares of its length.
const ARR_HULL: Array[Vector4] = [Vector4(-0.5, 0.1, 0.085, 0.07), Vector4(-0.2, 0.115, 0.1, 0.07), Vector4(0.15, 0.1, 0.075, 0.08), Vector4(0.36, 0.055, 0.03, 0.095), Vector4(0.5, 0.004, 0.0, 0.11)]
const FLT_BELOW: float = 0.04


func motor() -> Array:
	_hull()
	_colTint = COL_HULL
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.07, -0.08), Vector3(0.085, 0.06, 0.25), Vector3(0.075, 0.0, 0.19), Stuff.RENDER)
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.13, -0.1), Vector3(0.062, 0.045, 0.14), Vector3(0.055, 0.0, 0.1), Stuff.RENDER)
	_colTint = COL_GLASS
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.092, -0.08), Vector3(0.0835, 0.022, 0.237), Vector3(0.081, 0.0, 0.215), Stuff.RENDER)
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.144, -0.1), Vector3(0.0625, 0.016, 0.131), Vector3(0.0605, 0.0, 0.118), Stuff.RENDER)
	_colTint = COL_MAST
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.17, -0.14), Vector3(0.004, 0.06, 0.004), Vector3(0.002, 0.0, 0.002), Stuff.RENDER)
	return _arrays()


func sailing() -> Array:
	_hull()
	_colTint = COL_HULL
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.07, 0.0), Vector3(0.05, 0.035, 0.19), Vector3(0.042, 0.0, 0.16), Stuff.RENDER)
	_colTint = COL_MAST
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.07, 0.08), Vector3(0.006, 1.15, 0.006), Vector3(0.003, 0.0, 0.003), Stuff.RENDER)
	_colTint = COL_BAND # The sail, rolled up on its boom.
	_block(Transform3D.IDENTITY, Vector3(0.0, 0.17, -0.12), Vector3(0.012, 0.03, 0.19), Vector3(0.006, 0.0, 0.19), Stuff.RENDER)
	return _arrays()


## Its sides with a dark band along them, its stern and its deck.
func _hull() -> void:
	vc3Middle = Vector3.ZERO
	for intPart: int in ARR_HULL.size() - 1:
		var vc4A: Vector4 = ARR_HULL[intPart]
		var vc4B: Vector4 = ARR_HULL[intPart + 1]
		for fltSide: float in [-1.0, 1.0]:
			var vc3Out: Vector3 = Vector3(fltSide, 0.0, 0.0)
			for vc3Part: Vector3 in [Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.75, 0.0), Vector3(0.75, 1.0, 1.0)]:
				_colTint = COL_HULL if vc3Part.z == 0.0 else COL_BAND
				_quad(_at_side(vc4A, fltSide, vc3Part.x), _at_side(vc4B, fltSide, vc3Part.x), _at_side(vc4B, fltSide, vc3Part.y), _at_side(vc4A, fltSide, vc3Part.y), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, vc3Out)
		_colTint = COL_DECK
		_quad(_at_side(vc4A, -1.0, 1.0), _at_side(vc4A, 1.0, 1.0), _at_side(vc4B, 1.0, 1.0), _at_side(vc4B, -1.0, 1.0), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	_colTint = COL_HULL
	_quad(_at_side(ARR_HULL[0], -1.0, -1.0), _at_side(ARR_HULL[0], 1.0, -1.0), _at_side(ARR_HULL[0], 1.0, 1.0), _at_side(ARR_HULL[0], -1.0, 1.0), Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, Vector3.FORWARD)


## A place on one side of the hull: fltUp is 0 at the water, 1 at the deck and -1 below the water.
static func _at_side(vc4Frame: Vector4, fltSide: float, fltUp: float) -> Vector3:
	var fltOut: float = lerpf(vc4Frame.z, vc4Frame.y, maxf(fltUp, 0.0))
	return Vector3(fltOut * fltSide, vc4Frame.w * fltUp if fltUp >= 0.0 else -FLT_BELOW, vc4Frame.x)


## Where the boats of one kind are, from vc3From: rows for a MultiMesh.
static func places(arrBoats: Array[Vector4], bolSails: bool, vc3From: Vector3, fltSea: float) -> Array[Transform3D]:
	var arrOut: Array[Transform3D] = []
	for vc4Boat: Vector4 in arrBoats:
		var intOwn: int = hash(Vector2i(roundi(vc4Boat.x * 10.0), roundi(vc4Boat.y * 10.0))) & 3
		if (vc4Boat.w <= FLT_SAILS and intOwn < INT_SAILS) == bolSails:
			arrOut.append(Transform3D(Basis(Vector3.UP, vc4Boat.z).scaled(Vector3.ONE * vc4Boat.w), Vector3(vc4Boat.x, fltSea, vc4Boat.y) - vc3From))
	return arrOut
