class_name BargeMesh
extends RoadCivicMesh
## Builds a pub that floats: in a real place, one that stands in a dock is drawn as an old cargo barge with a bar on its
## deck, after The Barge in Grimsby's Riverhead. Black hull, pale green cabin, its name over the bow, red railings, and a
## gangway to the quay. Made to fit the size the map has for it.
##
## Drop it in: you don't; RealTownView uses it for all houses, and asks launch() which of them float. Everything about
## the ship is in a frame of its own: its middle on the water, +z to the bow, the quay on the -x side.

const COL_HULL: Color = Color(0.055, 0.055, 0.06)
const COL_STRAKE: Color = Color(0.13, 0.13, 0.135)
const COL_DECK: Color = Color(0.24, 0.21, 0.18)
const COL_CABIN: Color = Color(0.62, 0.8, 0.62)
const COL_CABIN_FRAME: Color = Color(0.9, 0.87, 0.62)
const COL_CABIN_ROOF: Color = Color(0.2, 0.22, 0.22)
const COL_SIGN: Color = Color(0.07, 0.08, 0.09)
const COL_RAILING: Color = Color(0.78, 0.06, 0.05)

## Only what is so many times as long as it is wide can be a barge.
const FLT_LONG_LEAST: float = 2.5
## From stern to bow: how far along (0 to 1), how wide at the deck and at the water (1 is all of it), and how high the
## deck is there (m).
const ARR_FRAMES: Array[Vector4] = [
	Vector4(0.0, 0.45, 0.2, 1.75), Vector4(0.03, 0.75, 0.55, 1.65), Vector4(0.08, 0.95, 0.85, 1.55), Vector4(0.15, 1.0, 0.95, 1.45),
	Vector4(0.8, 1.0, 0.95, 1.45), Vector4(0.88, 0.96, 0.85, 1.55), Vector4(0.94, 0.8, 0.6, 1.7), Vector4(0.98, 0.5, 0.28, 1.85), Vector4(1.0, 0.1, 0.05, 1.95)]
## The hull goes on so far below the water (m).
const FLT_UNDER: float = 0.7
## The cabin: from and to so far along, the deck left free on each side of it, and how high it is (m).
const VC2_CABIN: Vector2 = Vector2(0.1, 0.8)
const FLT_SIDE_DECK: float = 0.55
const FLT_CABIN: float = 2.5
const FLT_RAILING: float = 0.95
## The gangway: how far along the ship, how wide, how far it goes on over the quay, and the widest gap it crosses (m).
const FLT_GANGWAY_AT: float = 0.86
const FLT_GANGWAY: float = 1.3
const FLT_ON_QUAY: float = 0.7
const FLT_GAP_MOST: float = 8.0


## Makes a barge of this house if it is a pub with all of it in the water, longer than wide. Its walls and trimmings then
## come from here. objWater is for this thread alone.
static func launch(objHouse: RoadPlaces.House, objWater: PlaceWater) -> void:
	if objHouse.intKind != RealHouses.Kind.PUB or not objHouse.bolMain:
		return
	var trnShip: Transform3D = objHouse.trnAt
	var vc3Size: Vector3 = objHouse.vc3Size
	if vc3Size.x > vc3Size.z:
		trnShip.basis = trnShip.basis * Basis(Vector3.UP, PI * 0.5)
		vc3Size = Vector3(vc3Size.z, vc3Size.y, vc3Size.x)
	if vc3Size.z < vc3Size.x * FLT_LONG_LEAST:
		return
	for vc2Corner: Vector2 in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		if _water_at(objWater, trnShip, vc2Corner.x * vc3Size.x, vc2Corner.y * vc3Size.z).x < 0.0:
			return
	# The quay is on its right hand, as the bow looks.
	if _water_at(objWater, trnShip, vc3Size.x * 0.5, 0.0).x < _water_at(objWater, trnShip, vc3Size.x * -0.5, 0.0).x:
		trnShip.basis = trnShip.basis * Basis(Vector3.UP, PI)
	trnShip.origin.y = _water_at(objWater, trnShip, 0.0, 0.0).y
	var vc4Quay: Vector4 = _water_at(objWater, trnShip, vc3Size.x * -0.5, (FLT_GANGWAY_AT - 0.5) * vc3Size.z)
	objHouse.bolAfloat = true
	objHouse.vc2Quay = Vector2(vc4Quay.x, vc4Quay.z - vc4Quay.y) if vc4Quay.w > 0.0 and vc4Quay.x < FLT_GAP_MOST else Vector2(-1.0, 0.0)
	objHouse.trnAt = trnShip
	objHouse.vc3Size = Vector3(vc3Size.x, deck(0.5) + FLT_CABIN, vc3Size.z)
	objHouse.fltRoof = 0.0
	objHouse.intStoreys = 0
	objHouse.colWall = COL_CABIN # (Also of the plain block it is from far off.)


static func _water_at(objWater: PlaceWater, trnShip: Transform3D, fltX: float, fltZ: float) -> Vector4:
	var vc3At: Vector3 = trnShip * Vector3(fltX, 0.0, fltZ)
	return objWater.find(vc3At.x, vc3At.z)


## How high the deck is over the water, so far along from stern to bow (0 to 1).
static func deck(fltAlong: float) -> float:
	return _frame_at(fltAlong).w


static func _frame_at(fltAlong: float) -> Vector4:
	for intFrame: int in range(1, ARR_FRAMES.size()):
		if fltAlong <= ARR_FRAMES[intFrame].x:
			return ARR_FRAMES[intFrame - 1].lerp(ARR_FRAMES[intFrame], inverse_lerp(ARR_FRAMES[intFrame - 1].x, ARR_FRAMES[intFrame].x, fltAlong))
	return ARR_FRAMES[-1]


## The deck's edge: fltSide is -1 on the side of the quay, 1 on the other.
static func _edge(vc3Size: Vector3, fltAlong: float, fltSide: float) -> Vector3:
	var vc4Frame: Vector4 = _frame_at(fltAlong)
	return Vector3(vc3Size.x * 0.5 * vc4Frame.y * fltSide, vc4Frame.w, (fltAlong - 0.5) * vc3Size.z)


# ---------------------------------------------------------------- hull and cabin

func _shell(objHouse: RoadPlaces.House) -> void:
	if not objHouse.bolAfloat:
		super._shell(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Size: Vector3 = objHouse.vc3Size
	for intFrame: int in ARR_FRAMES.size() - 1:
		var vc4A: Vector4 = ARR_FRAMES[intFrame]
		var vc4B: Vector4 = ARR_FRAMES[intFrame + 1]
		for fltSide: float in [-1.0, 1.0]:
			var vc3Out: Vector3 = trnAt.basis * Vector3(fltSide, 0.0, 0.6 * signf(vc4A.y - vc4B.y))
			var vc3TopA: Vector3 = _edge(vc3Size, vc4A.x, fltSide)
			var vc3TopB: Vector3 = _edge(vc3Size, vc4B.x, fltSide)
			var vc3LowA: Vector3 = Vector3(vc3Size.x * 0.5 * vc4A.z * fltSide, -FLT_UNDER, vc3TopA.z)
			var vc3LowB: Vector3 = Vector3(vc3Size.x * 0.5 * vc4B.z * fltSide, -FLT_UNDER, vc3TopB.z)
			_colTint = COL_HULL
			_quad(trnAt * vc3LowA, trnAt * vc3LowB, trnAt * vc3TopB, trnAt * vc3TopA, Vector2.ZERO, Vector2(vc3LowA.distance_to(vc3LowB), vc3TopA.y + FLT_UNDER), Stuff.RENDER, false, Vector3.ZERO, vc3Out)
		_colTint = COL_DECK
		_quad(trnAt * _edge(vc3Size, vc4A.x, -1.0), trnAt * _edge(vc3Size, vc4A.x, 1.0), trnAt * _edge(vc3Size, vc4B.x, 1.0), trnAt * _edge(vc3Size, vc4B.x, -1.0),
				Vector2.ZERO, Vector2(vc3Size.x, vc3Size.z * (vc4B.x - vc4A.x)), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)
	# Flat across the stern and the tip of the bow.
	for intEnd: int in 2:
		var vc4End: Vector4 = ARR_FRAMES[0 if intEnd == 0 else -1]
		var vc3Half: Vector3 = Vector3(vc3Size.x * 0.5, 0.0, 0.0)
		var vc3End: Vector3 = Vector3(0.0, 0.0, (vc4End.x - 0.5) * vc3Size.z)
		_colTint = COL_HULL
		_quad(trnAt * (vc3End - vc3Half * vc4End.z + Vector3.DOWN * FLT_UNDER), trnAt * (vc3End + vc3Half * vc4End.z + Vector3.DOWN * FLT_UNDER), trnAt * (vc3End + vc3Half * vc4End.y + Vector3.UP * vc4End.w), trnAt * (vc3End - vc3Half * vc4End.y + Vector3.UP * vc4End.w),
				Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z * (-1.0 if intEnd == 0 else 1.0))
	var recCabin: Rect2 = _cabin(vc3Size)
	var fltDeck: float = deck(0.5)
	_block(trnAt, Vector3(0.0, fltDeck + FLT_CABIN * 0.5, recCabin.get_center().y), Vector3(recCabin.size.x, FLT_CABIN, recCabin.size.y), Stuff.RENDER, COL_CABIN)
	_block(trnAt, Vector3(0.0, fltDeck + FLT_CABIN + 0.07, recCabin.get_center().y), Vector3(recCabin.size.x + 0.3, 0.14, recCabin.size.y + 0.3), Stuff.RENDER, COL_CABIN_ROOF)


static func _cabin(vc3Size: Vector3) -> Rect2:
	var fltHalf: float = vc3Size.x * 0.5 - FLT_SIDE_DECK
	return Rect2(-fltHalf, (VC2_CABIN.x - 0.5) * vc3Size.z, fltHalf * 2.0, (VC2_CABIN.y - VC2_CABIN.x) * vc3Size.z)


# ---------------------------------------------------------------- what is only seen near by

func _trimmings(objHouse: RoadPlaces.House) -> void:
	if not objHouse.bolAfloat:
		super._trimmings(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Size: Vector3 = objHouse.vc3Size
	# The post at the tip of the bow, and a band of thicker planks along the hull.
	var vc3Bow: Vector3 = _edge(vc3Size, 1.0, 0.0)
	_bar(trnAt, vc3Bow + Vector3(0.0, 0.3, 0.02), Vector3(0.0, -FLT_UNDER, vc3Bow.z - 0.1), 0.34, COL_HULL)
	for fltSide: float in [-1.0, 1.0]:
		for intFrame: int in ARR_FRAMES.size() - 1:
			_bar(trnAt, _edge(vc3Size, ARR_FRAMES[intFrame].x, fltSide) + Vector3.DOWN * 0.08, _edge(vc3Size, ARR_FRAMES[intFrame + 1].x, fltSide) + Vector3.DOWN * 0.08, 0.16, COL_STRAKE)
	_cabin_front(objHouse, trnAt)
	_cabin_sides(trnAt, vc3Size)
	var fltGap: float = FLT_GANGWAY / vc3Size.z * 0.5 if objHouse.vc2Quay.x >= 0.0 else 0.0
	_railing_round(trnAt, vc3Size, 1.0, VC2_CABIN.y, 1.0, COL_RAILING)
	_railing_round(trnAt, vc3Size, -1.0, VC2_CABIN.y, FLT_GANGWAY_AT - fltGap, COL_RAILING)
	_railing_round(trnAt, vc3Size, -1.0, FLT_GANGWAY_AT + fltGap, 1.0, COL_RAILING)
	for fltSide: float in [-1.0, 1.0]:
		_railing_round(trnAt, vc3Size, fltSide, 0.0, VC2_CABIN.y, COL_POLE)
	if objHouse.vc2Quay.x >= 0.0:
		_gangway(trnAt, vc3Size, objHouse.vc2Quay)


## Frames, a door between two posters, and the name on a board with a curved top.
func _cabin_front(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var recCabin: Rect2 = _cabin(objHouse.vc3Size)
	var trnFront: Transform3D = trnAt.translated_local(Vector3(0.0, deck(0.5), recCabin.end.y))
	var fltHalf: float = recCabin.size.x * 0.5
	for fltAt: float in [-1.0, -0.34, 0.34, 1.0]:
		_block(trnFront, Vector3((fltHalf - 0.06) * fltAt, FLT_CABIN * 0.5, 0.03), Vector3(0.12, FLT_CABIN, 0.1), Stuff.RENDER, COL_CABIN_FRAME)
	_block(trnFront, Vector3(0.0, 1.05, 0.02), Vector3(fltHalf * 0.56, 2.0, 0.08), Stuff.RENDER, COL_CABIN_FRAME.darkened(0.12))
	for fltAt: float in [-0.67, 0.67]:
		_block(trnFront, Vector3(fltHalf * fltAt, 1.3, 0.03), Vector3(fltHalf * 0.42, 0.95, 0.06), Stuff.RENDER, COL_SIGN)
		_block(trnFront, Vector3(fltHalf * fltAt, 1.38, 0.07), Vector3(fltHalf * 0.3, 0.45, 0.02), Stuff.RENDER, Color(0.75, 0.55, 0.3))
	var intParts: int = 8
	for intPart: int in intParts:
		var fltAt: float = (float(intPart) + 0.5) / float(intParts) * 2.0 - 1.0
		var fltTop: float = 0.62 + 0.3 * (1.0 - fltAt * fltAt)
		_block(trnFront, Vector3(fltAt * (fltHalf + 0.1), FLT_CABIN - 0.35 + fltTop * 0.5, 0.16), Vector3((fltHalf + 0.1) * 2.0 / float(intParts), fltTop, 0.14), Stuff.RENDER, COL_BOARD)
		_block(trnFront, Vector3(fltAt * (fltHalf + 0.05), FLT_CABIN - 0.35 + fltTop * 0.5, 0.18), Vector3((fltHalf + 0.05) * 2.0 / float(intParts), fltTop - 0.1, 0.14), Stuff.RENDER, COL_SIGN)
	_words(_name(objHouse, "The Barge").trim_suffix(" Inn").to_upper(), trnFront, Vector3(0.0, FLT_CABIN + 0.03, 0.27), fltHalf * 1.75, 0.5, COL_WORDS)


## Windows between posts, on both sides.
func _cabin_sides(trnAt: Transform3D, vc3Size: Vector3) -> void:
	var recCabin: Rect2 = _cabin(vc3Size)
	var intBays: int = maxi(roundi(recCabin.size.y / 2.4), 2)
	var fltBay: float = recCabin.size.y / float(intBays)
	var fltDeck: float = deck(0.5)
	for fltSide: float in [-1.0, 1.0]:
		var fltX: float = recCabin.end.x * fltSide
		for intPost: int in intBays + 1:
			_block(trnAt, Vector3(fltX, fltDeck + FLT_CABIN * 0.5, recCabin.position.y + fltBay * float(intPost)), Vector3(0.08, FLT_CABIN, 0.12), Stuff.RENDER, COL_CABIN_FRAME)
		for intBay: int in intBays:
			if intBay % 4 == 3: # Closed boards.
				continue
			var fltZ: float = recCabin.position.y + fltBay * (float(intBay) + 0.5)
			_block(trnAt, Vector3(fltX, fltDeck + 1.5, fltZ), Vector3(0.08, 1.0, fltBay * 0.62), Stuff.RENDER, COL_CABIN_FRAME)
			_block(trnAt, Vector3(fltX, fltDeck + 1.5, fltZ), Vector3(0.12, 0.86, fltBay * 0.62 - 0.14), Stuff.RENDER, COL_GLASS)


## Two rails on posts along the deck's edge, from and to so far along the ship.
func _railing_round(trnAt: Transform3D, vc3Size: Vector3, fltSide: float, fltFrom: float, fltTo: float, colRail: Color) -> void:
	var fltAlongs: PackedFloat32Array = PackedFloat32Array([fltFrom, fltTo])
	for vc4Frame: Vector4 in ARR_FRAMES:
		if vc4Frame.x > fltFrom + 0.01 and vc4Frame.x < fltTo - 0.01:
			fltAlongs.append(vc4Frame.x)
	fltAlongs.sort()
	for intPart: int in fltAlongs.size() - 1:
		var vc3A: Vector3 = _edge(vc3Size, fltAlongs[intPart], fltSide)
		var vc3B: Vector3 = _edge(vc3Size, fltAlongs[intPart + 1], fltSide)
		_railing_between(trnAt, vc3A, vc3B, colRail)


func _railing_between(trnAt: Transform3D, vc3A: Vector3, vc3B: Vector3, colRail: Color) -> void:
	for fltUp: float in [FLT_RAILING * 0.5, FLT_RAILING]:
		_bar(trnAt, vc3A + Vector3.UP * fltUp, vc3B + Vector3.UP * fltUp, 0.06, colRail)
	var intPosts: int = maxi(ceili(vc3A.distance_to(vc3B) / 1.8), 1)
	for intPost: int in intPosts + 1:
		var vc3Foot: Vector3 = vc3A.lerp(vc3B, float(intPost) / float(intPosts))
		_bar(trnAt, vc3Foot, vc3Foot + Vector3.UP * FLT_RAILING, 0.06, colRail)


## From the deck to the quay, with red railings and a gate like a rising sun. vc2Quay is how far off the quay is, and
## how high over the water.
func _gangway(trnAt: Transform3D, vc3Size: Vector3, vc2Quay: Vector2) -> void:
	var fltZ: float = (FLT_GANGWAY_AT - 0.5) * vc3Size.z
	var vc3Ship: Vector3 = Vector3(vc3Size.x * -0.5 + 0.15, deck(FLT_GANGWAY_AT) + 0.06, fltZ)
	var vc3Quay: Vector3 = Vector3(vc3Size.x * -0.5 - vc2Quay.x - FLT_ON_QUAY, vc2Quay.y + 0.1, fltZ)
	var vc3Half: Vector3 = Vector3(0.0, 0.0, FLT_GANGWAY * 0.5)
	var vc3Down: Vector3 = Vector3(0.0, -0.12, 0.0)
	_colTint = COL_DECK
	for fltFace: float in [1.0, -1.0]: # Its top and its underside.
		var vc3Off: Vector3 = Vector3.ZERO if fltFace > 0.0 else vc3Down
		_quad(trnAt * (vc3Ship - vc3Half + vc3Off), trnAt * (vc3Ship + vc3Half + vc3Off), trnAt * (vc3Quay + vc3Half + vc3Off), trnAt * (vc3Quay - vc3Half + vc3Off),
				Vector2.ZERO, Vector2(FLT_GANGWAY, vc3Ship.distance_to(vc3Quay)), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP * fltFace)
	for fltSide: float in [-1.0, 1.0]:
		_bar(trnAt, vc3Ship + vc3Half * fltSide + vc3Down * 0.5, vc3Quay + vc3Half * fltSide + vc3Down * 0.5, 0.14, COL_RAILING)
		_railing_between(trnAt, vc3Ship + vc3Half * fltSide, vc3Quay + vc3Half * fltSide, COL_RAILING)
	# The gate stands on the quay's end: posts, an arch, and rays from its middle.
	var fltRadius: float = FLT_GANGWAY * 0.5
	var vc3Sun: Vector3 = vc3Quay + Vector3.UP * 2.1
	for fltSide: float in [-1.0, 1.0]:
		_bar(trnAt, vc3Quay + vc3Half * fltSide, vc3Sun + vc3Half * fltSide, 0.09, COL_RAILING)
	_bar(trnAt, vc3Sun - vc3Half, vc3Sun + vc3Half, 0.07, COL_RAILING)
	var intRays: int = 8
	for intRay: int in intRays:
		var vc3A: Vector3 = vc3Sun + Vector3(0.0, sin(PI * float(intRay) / float(intRays)), cos(PI * float(intRay) / float(intRays))) * fltRadius
		var vc3B: Vector3 = vc3Sun + Vector3(0.0, sin(PI * float(intRay + 1) / float(intRays)), cos(PI * float(intRay + 1) / float(intRays))) * fltRadius
		_bar(trnAt, vc3A, vc3B, 0.07, COL_RAILING)
		_bar(trnAt, vc3Sun, vc3B, 0.04, COL_RAILING)


## A square bar between two points of the ship.
func _bar(trnAt: Transform3D, vc3From: Vector3, vc3To: Vector3, fltThick: float, colTint: Color) -> void:
	var vc3Way: Vector3 = (vc3To - vc3From).normalized()
	var bssBar: Basis = Basis.looking_at(vc3Way, Vector3.UP if absf(vc3Way.y) < 0.9 else Vector3.RIGHT)
	_colTint = colTint
	for intFace: int in 4:
		var vc3Out: Vector3 = bssBar * Vector3.RIGHT.rotated(Vector3.BACK, PI * 0.5 * float(intFace)) * fltThick * 0.5
		var vc3Side: Vector3 = vc3Out.cross(vc3Way)
		_quad(trnAt * (vc3From + vc3Out - vc3Side), trnAt * (vc3From + vc3Out + vc3Side), trnAt * (vc3To + vc3Out + vc3Side), trnAt * (vc3To + vc3Out - vc3Side),
				Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis * vc3Out)
