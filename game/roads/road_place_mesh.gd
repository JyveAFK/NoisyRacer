class_name RoadPlaceMesh
extends RoadSideMesh
## Builds the shapes of the RoadPlaces: whole houses for TownView (walls and a roof, with the windows
## drawn by the shader), and for a piece of roadside everything small: chimneys, doors, bay windows,
## porches, flowers, signs, bus stops, arrow boards, telegraph poles with their wires, bunting and cairns.
## Same material and mesh as the rest of the roadside, so none of it is a draw of its own.
##
## Drop it in: you don't; RoadSideView and TownView use it on worker threads. All of it is placeholder.

const COL_FRAME: Color = Color(0.93, 0.93, 0.9)
const COL_BLACK: Color = Color(0.05, 0.05, 0.055)
const COL_BOARD: Color = Color(0.92, 0.92, 0.89)
const COL_RED: Color = Color(0.72, 0.05, 0.04)
const COL_WARNING: Color = Color(0.98, 0.8, 0.05)
const COL_LAMP_RED: Color = Color(0.3, 0.03, 0.03)
const COL_LAMP_AMBER: Color = Color(0.42, 0.24, 0.03)
const COL_POLE: Color = Color(0.55, 0.56, 0.57)
const COL_BUS: Color = Color(0.05, 0.3, 0.42)
const COL_SHELTER: Color = Color(0.13, 0.15, 0.17)
const COL_PHONE_BOX: Color = Color(0.62, 0.02, 0.025)
const COL_FLAG_BALL: Color = Color(0.85, 0.62, 0.15)
const VC2_FLAG: Vector2 = Vector2(3.4, 1.7)
const COL_PHONE_LIGHT: Color = Color(1.0, 0.86, 0.6)
const COL_PANE: Color = Color(0.6, 0.7, 0.73)
const ARR_DOORS: Array[Color] = [Color(0.5, 0.09, 0.08), Color(0.1, 0.24, 0.4), Color(0.1, 0.3, 0.18), Color(0.12, 0.12, 0.13), Color(0.85, 0.65, 0.18), Color(0.35, 0.2, 0.12)]
const ARR_FLOWERS: Array[Color] = [Color(0.85, 0.12, 0.2), Color(0.95, 0.5, 0.65), Color(0.95, 0.75, 0.12), Color(0.55, 0.3, 0.75), Color(0.95, 0.93, 0.88), Color(0.95, 0.4, 0.12)]
const ARR_FLAGS: Array[Color] = [Color(0.8, 0.08, 0.07), Color(0.95, 0.93, 0.88), Color(0.1, 0.25, 0.6), Color(0.95, 0.75, 0.1)]

## Words to show: {"text", "at": Transform3D in the mesh, "wide": most metres, "high": metres, "colour"}.
var arrWords: Array[Dictionary] = []
## What to build, set before build(): the places that touch this piece of road.
var arrPlaces: Array[RoadPlaces.Place] = []


func _extras(fltFrom: float, fltTo: float) -> void:
	for objPlace: RoadPlaces.Place in arrPlaces:
		if objPlace.fltAlong < fltFrom or objPlace.fltAlong >= fltTo: # The piece its middle is on has it.
			continue
		match objPlace.intSort:
			RoadPlaces.Sort.HOUSE:
				_trimmings(objPlace.objHouse)
			RoadPlaces.Sort.CAIRN:
				_cairn(objPlace)
			RoadPlaces.Sort.POLE:
				_pole(objPlace)
			RoadPlaces.Sort.LIMIT, RoadPlaces.Sort.LIMIT_END:
				_limit(objPlace)
			RoadPlaces.Sort.NAME:
				_name_board(objPlace)
			RoadPlaces.Sort.ARROWS:
				_arrows(objPlace)
			RoadPlaces.Sort.BUNTING:
				_bunting(objPlace)
			RoadPlaces.Sort.STREET:
				_street_name(objPlace)
			RoadPlaces.Sort.CAR:
				_car(objPlace)
			RoadPlaces.Sort.ROUNDABOUT:
				_roundabout_sign(objPlace)
			RoadPlaces.Sort.STOP:
				_bus_stop(objPlace)
			RoadPlaces.Sort.SHELTER:
				_shelter(objPlace)
			RoadPlaces.Sort.CROSSING:
				_crossing(objPlace)
			RoadPlaces.Sort.BOARDS:
				_boards(objPlace)
			RoadPlaces.Sort.DIRECTION:
				_direction(objPlace)
			RoadPlaces.Sort.PHONE_BOX:
				_phone_box(objPlace)
			RoadPlaces.Sort.FLAG:
				_flag(objPlace)
	_colTint = Color.BLACK


# ---------------------------------------------------------------- houses

## The mesh's arrays for the walls and roofs of these houses; vc3Middle is set to vc3At.
func shells(arrHouses: Array[RoadPlaces.House], vc3At: Vector3) -> Array:
	vc3Middle = vc3At
	for objHouse: RoadPlaces.House in arrHouses:
		_shell(objHouse)
	return _arrays()


## The same for what is only seen near by.
func trimmings(arrHouses: Array[RoadPlaces.House], vc3At: Vector3) -> Array:
	vc3Middle = vc3At
	for objHouse: RoadPlaces.House in arrHouses:
		_trimmings(objHouse)
	return _arrays()


func _in_mesh(trnWorld: Transform3D) -> Transform3D:
	return Transform3D(trnWorld.basis, trnWorld.origin - vc3Middle)


func _shell(objHouse: RoadPlaces.House) -> void:
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	var fltFoot: float = -RoadPlaces.FLT_FOOT
	_colTint = objHouse.colWall
	var intWalls: Stuff = Stuff.FACADE if objHouse.intStoreys > 0 else Stuff.RENDER
	if objHouse.colWall == RoadPlaces.COL_STONE and objHouse.intStoreys == 0:
		intWalls = Stuff.STONE
	for fltFace: float in [1.0, -1.0]: # Front and back. Each house has its own numbers for its windows.
		var fltFirst: float = float((objHouse.intDice & 0xff) * 16 + (0 if fltFace > 0.0 else 8))
		var fltStorey: float = fltHigh / float(maxi(objHouse.intStoreys, 1))
		var vc2From: Vector2 = Vector2(fltFirst, fltFoot / fltStorey)
		var vc2To: Vector2 = Vector2(fltFirst + float(objHouse.intWindows), float(objHouse.intStoreys))
		if intWalls != Stuff.FACADE:
			vc2From = Vector2(0.0, fltFoot)
			vc2To = Vector2(objHouse.vc3Size.x, fltHigh)
		_quad(trnAt * Vector3(-vc3Half.x * fltFace, fltFoot, vc3Half.z * fltFace), trnAt * Vector3(vc3Half.x * fltFace, fltFoot, vc3Half.z * fltFace),
				trnAt * Vector3(vc3Half.x * fltFace, fltHigh, vc3Half.z * fltFace), trnAt * Vector3(-vc3Half.x * fltFace, fltHigh, vc3Half.z * fltFace),
				vc2From, vc2To, intWalls, false, Vector3.ZERO, trnAt.basis.z * fltFace)
	var fltTop: float = fltHigh + objHouse.fltRoof
	var intGable: Stuff = Stuff.STONE if objHouse.colWall == RoadPlaces.COL_STONE else Stuff.RENDER
	for fltEnd: float in [1.0, -1.0]:
		var vc3Out: Vector3 = trnAt.basis.x * fltEnd
		_quad(trnAt * Vector3(vc3Half.x * fltEnd, fltFoot, -vc3Half.z), trnAt * Vector3(vc3Half.x * fltEnd, fltFoot, vc3Half.z),
				trnAt * Vector3(vc3Half.x * fltEnd, fltHigh, vc3Half.z), trnAt * Vector3(vc3Half.x * fltEnd, fltHigh, -vc3Half.z),
				Vector2(0.0, fltFoot), Vector2(objHouse.vc3Size.z, fltHigh), intGable, false, Vector3.ZERO, vc3Out)
		var vc3A: Vector3 = trnAt * Vector3(vc3Half.x * fltEnd, fltHigh, -vc3Half.z)
		var vc3B: Vector3 = trnAt * Vector3(vc3Half.x * fltEnd, fltHigh, vc3Half.z)
		var vc3C: Vector3 = trnAt * Vector3(vc3Half.x * fltEnd, fltTop, 0.0)
		# (Drawn as a quad with two corners on the ridge.)
		_quad(vc3A, vc3B, vc3C, vc3C, Vector2(0.0, fltHigh), Vector2(objHouse.vc3Size.z, fltTop), intGable, false, Vector3.ZERO, vc3Out)
	_colTint = objHouse.colRoof
	var fltOver: float = 0.3
	var fltDrop: float = fltOver * objHouse.fltRoof / vc3Half.z
	var fltSlope: float = Vector2(vc3Half.z + fltOver, objHouse.fltRoof + fltDrop).length()
	for fltFace: float in [1.0, -1.0]:
		var fltEnd: float = vc3Half.x + 0.12
		_quad(trnAt * Vector3(-fltEnd, fltHigh - fltDrop, (vc3Half.z + fltOver) * fltFace), trnAt * Vector3(fltEnd, fltHigh - fltDrop, (vc3Half.z + fltOver) * fltFace),
				trnAt * Vector3(fltEnd, fltTop + 0.02, 0.0), trnAt * Vector3(-fltEnd, fltTop + 0.02, 0.0),
				Vector2(0.0, 0.0), Vector2(objHouse.vc3Size.x, fltSlope), Stuff.ROOF, false, Vector3.ZERO, trnAt.basis.z * fltFace + Vector3.UP)


## What is only worth drawing near by: chimneys, the door, a bay window or porch, and flowers.
func _trimmings(objHouse: RoadPlaces.House) -> void:
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltTop: float = objHouse.vc3Size.y + objHouse.fltRoof
	var intDice: int = objHouse.intDice
	if objHouse.intStoreys == 0: # A barn: just its doors.
		_block(trnAt, Vector3(0.0, 1.45, vc3Half.z), Vector3(3.0, 2.9, 0.12), Stuff.WOOD, Color.BLACK)
		return
	_block(trnAt, Vector3((vc3Half.x - 0.45) * (1.0 if (intDice & 1) == 0 else -1.0), fltTop + 0.1, 0.0), Vector3(0.8, 1.7, 0.6), Stuff.RENDER, Color(0.5, 0.3, 0.23))
	# The door stands between two windows, or at the end of a narrow house.
	var fltCell: float = objHouse.vc3Size.x / float(objHouse.intWindows)
	var fltDoor: float = 0.0
	if (objHouse.intWindows & 1) == 1: # An odd number has a window in the middle: go beside it.
		fltDoor = fltCell * 0.5
	elif objHouse.intWindows == 2:
		fltDoor = fltCell * 0.98 - 0.55
	_block(trnAt, Vector3(fltDoor, 1.05, vc3Half.z), Vector3(1.15, 2.2, 0.1), Stuff.RENDER, COL_FRAME)
	_block(trnAt, Vector3(fltDoor, 1.0, vc3Half.z + 0.02), Vector3(0.9, 2.0, 0.12), Stuff.RENDER, ARR_DOORS[intDice % ARR_DOORS.size()])
	_block(trnAt, Vector3(fltDoor, -0.45, vc3Half.z + 0.5), Vector3(1.4, 1.0, 1.0), Stuff.KERB, Color.BLACK)
	if objHouse.bolBay:
		_bay(objHouse, trnAt, -fltCell * 0.5 if objHouse.intWindows == 2 else -fltCell)
	if objHouse.bolPorch:
		_block(trnAt, Vector3(fltDoor, 2.42, vc3Half.z + 0.55), Vector3(2.0, 0.14, 1.2), Stuff.ROOF, objHouse.colRoof)
		for fltEnd: float in [-0.85, 0.85]:
			_block(trnAt, Vector3(fltDoor + fltEnd, 1.15, vc3Half.z + 1.0), Vector3(0.1, 2.4, 0.1), Stuff.RENDER, COL_FRAME)
	var colFlower: Color = ARR_FLOWERS[(intDice >> 4) % ARR_FLOWERS.size()]
	if (intDice >> 8) % 3 != 0: # Window boxes upstairs.
		for intWindow: int in objHouse.intWindows:
			var fltUp: float = objHouse.vc3Size.y / float(objHouse.intStoreys) * (float(objHouse.intStoreys) - 1.0 + 0.3)
			var fltAt: float = (float(intWindow) + 0.5) * fltCell - vc3Half.x
			_block(trnAt, Vector3(fltAt, fltUp - 0.12, vc3Half.z + 0.12), Vector3(1.1, 0.16, 0.22), Stuff.WOOD, Color.BLACK)
			_flowers(trnAt, Vector3(fltAt - 0.55, fltUp - 0.08, vc3Half.z + 0.14), Vector3(fltAt + 0.55, fltUp - 0.08, vc3Half.z + 0.14), 0.4, colFlower)
	# A bed along the front, either side of the door.
	for vc2Bed: Vector2 in [Vector2(-vc3Half.x + 0.3, fltDoor - 0.9), Vector2(fltDoor + 0.9, vc3Half.x - 0.3)]:
		if vc2Bed.y - vc2Bed.x > 0.8:
			for fltOut: float in [0.95, 1.4]:
				_flowers(trnAt, Vector3(vc2Bed.x, -0.2, vc3Half.z + fltOut), Vector3(vc2Bed.y, -0.2, vc3Half.z + fltOut), 0.9, ARR_FLOWERS[((intDice >> 4) + int(fltOut)) % ARR_FLOWERS.size()])


## Three sides of glass with a little roof, downstairs.
func _bay(objHouse: RoadPlaces.House, trnAt: Transform3D, fltAt: float) -> void:
	var fltFront: float = objHouse.vc3Size.z * 0.5
	var vc2Out: PackedVector2Array = PackedVector2Array([Vector2(-1.25, 0.0), Vector2(-0.8, 0.75), Vector2(0.8, 0.75), Vector2(1.25, 0.0)])
	var fltHigh: float = 2.6
	for intFace: int in 3:
		var vc2A: Vector2 = vc2Out[intFace]
		var vc2B: Vector2 = vc2Out[intFace + 1]
		var vc3Out: Vector3 = trnAt.basis * Vector3(float(intFace - 1), 0.0, 0.6)
		var vc3A: Vector3 = trnAt * Vector3(fltAt + vc2A.x, -0.8, fltFront + vc2A.y)
		var vc3B: Vector3 = trnAt * Vector3(fltAt + vc2B.x, -0.8, fltFront + vc2B.y)
		var vc3Up: Vector3 = Vector3(0.0, fltHigh + 0.8, 0.0)
		_colTint = objHouse.colWall
		var fltFirst: float = float((objHouse.intDice & 0xff) * 16 + 4 + intFace)
		_quad(vc3A, vc3B, vc3B + vc3Up, vc3A + vc3Up, Vector2(fltFirst, -0.8 / fltHigh), Vector2(fltFirst + 1.0, 1.0), Stuff.FACADE, false, Vector3.ZERO, vc3Out)
		_colTint = objHouse.colRoof
		var vc3Top: Vector3 = trnAt * Vector3(fltAt + clampf(vc2A.x, -0.8, 0.8), fltHigh + 0.55, fltFront)
		var vc3Next: Vector3 = trnAt * Vector3(fltAt + clampf(vc2B.x, -0.8, 0.8), fltHigh + 0.55, fltFront)
		_quad(vc3A + vc3Up, vc3B + vc3Up, vc3Next, vc3Top, Vector2.ZERO, Vector2(1.6, 0.9), Stuff.ROOF, false, Vector3.ZERO, vc3Out + Vector3.UP)


## A ribbon of flowers standing on end, seen from both sides.
func _flowers(trnAt: Transform3D, vc3From: Vector3, vc3To: Vector3, fltHigh: float, colFlower: Color) -> void:
	_colTint = colFlower
	var vc3Up: Vector3 = Vector3(0.0, fltHigh, 0.0)
	var fltFirst: float = absf(roundf(trnAt.origin.x * 3.0))
	for bolBack: bool in [false, true]:
		_quad(trnAt * vc3From, trnAt * vc3To, trnAt * vc3To + vc3Up, trnAt * vc3From + vc3Up, Vector2(fltFirst, 0.0), Vector2(fltFirst + vc3From.distance_to(vc3To), 1.0), Stuff.FLOWERS, bolBack, Vector3.UP)


## A box in a frame of its own: its middle and its size.
func _block(trnAt: Transform3D, vc3At: Vector3, vc3Size: Vector3, intStuff: Stuff, colTint: Color) -> void:
	_colTint = colTint
	var vc3Half: Vector3 = vc3Size * 0.5
	for intAxis: int in 3:
		var vc3Along: Vector3 = Vector3.ZERO
		var vc3Up: Vector3 = Vector3.ZERO
		vc3Along[0 if intAxis == 2 else (intAxis + 2) % 3] = 1.0
		vc3Up[1 if intAxis != 1 else 2] = 1.0
		for fltFace: float in [1.0, -1.0]:
			if intAxis == 1 and fltFace < 0.0 and vc3At.y < 1.5: # Nobody sees under it.
				continue
			var vc3Out: Vector3 = Vector3.ZERO
			vc3Out[intAxis] = fltFace
			var vc3Mid: Vector3 = vc3At + vc3Out * vc3Half
			var vc3U: Vector3 = vc3Along * vc3Half
			var vc3V: Vector3 = vc3Up * vc3Half
			_quad(trnAt * (vc3Mid - vc3U - vc3V), trnAt * (vc3Mid + vc3U - vc3V), trnAt * (vc3Mid + vc3U + vc3V), trnAt * (vc3Mid - vc3U + vc3V),
					Vector2.ZERO, Vector2(vc3U.length(), vc3V.length()) * 2.0, intStuff, false, Vector3.ZERO, trnAt.basis * vc3Out)


# ---------------------------------------------------------------- beside the road

## A frame on the ground beside the road, with +z towards the riders who read it and +x to their right.
func _frame(objPlace: RoadPlaces.Place, fltTurnDeg: float = 0.0) -> Transform3D:
	var vc3Way: Vector3 = RoadPlaces.way(_objRoad, objPlace.fltAlong) * float(objPlace.intFacing)
	var bssAt: Basis = Basis(Vector3.UP.cross(-vc3Way), Vector3.UP, -vc3Way)
	return Transform3D(bssAt * Basis(Vector3.UP, deg_to_rad(fltTurnDeg)), _place(objPlace.fltSide, objPlace.fltAlong, objPlace.fltOut + objPlace.vc3Size.z * 0.5, objPlace.fltUp))


func _words(strText: String, trnAt: Transform3D, vc3At: Vector3, fltWide: float, fltHigh: float, colText: Color) -> void:
	arrWords.append({"text": strText, "at": trnAt.translated_local(vc3At), "wide": fltWide, "high": fltHigh, "colour": colText})


func _cairn(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	var fltUp: float = -0.6
	for intLayer: int in 5:
		var fltWide: float = 2.0 - 0.36 * float(intLayer)
		_block(Transform3D(trnAt.basis * Basis(Vector3.UP, float(intLayer) * 0.7), trnAt.origin), Vector3(0.0, fltUp + 0.33, 0.0), Vector3(fltWide, 0.66, fltWide), Stuff.ROCK, Color.BLACK)
		fltUp += 0.58


func _pole(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	_block(trnAt, Vector3(0.0, 3.7, 0.0), Vector3(0.24, 8.6, 0.24), Stuff.WOOD, Color.BLACK)
	_block(trnAt, Vector3(0.0, 7.6, 0.0), Vector3(1.5, 0.12, 0.12), Stuff.WOOD, Color.BLACK)
	if objPlace.intPoints == 0:
		return
	# The wires go straight to the arm of the next pole, whatever the road does in between.
	for fltAcross: float in [-0.65, 0.65]:
		var fltOut: float = objPlace.fltOut + objPlace.vc3Size.z * 0.5 + fltAcross * objPlace.fltSide
		var vc3First: Vector3 = _place(objPlace.fltSide, objPlace.fltAlong, fltOut, RoadPlaces.FLT_WIRES)
		var vc3Last: Vector3 = _place(objPlace.fltSide, objPlace.fltAlong + RoadPlaces.FLT_POLES, fltOut, RoadPlaces.FLT_WIRES)
		var vc3From: Vector3 = Vector3.ZERO
		for intStep: int in 6:
			var vc3To: Vector3 = RoadPlaces.wire(vc3First, vc3Last, float(intStep) / 5.0)
			if intStep > 0:
				_colTint = COL_BLACK
				var vc3Thick: Vector3 = Vector3(0.0, 0.03, 0.0)
				for bolBack: bool in [false, true]:
					_quad(vc3From, vc3To, vc3To + vc3Thick, vc3From + vc3Thick, Vector2.ZERO, Vector2.ONE, Stuff.RENDER, bolBack, Vector3.UP)
			vc3From = vc3To


## The big blue board of a city: CityMesh has it.
func _direction(_objPlace: RoadPlaces.Place) -> void:
	pass


## A round board on a post: a red ring with the number, or white with a black bar where the limit ends.
func _limit(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	_block(trnAt, Vector3(0.0, 1.3, -0.05), Vector3(0.08, 3.4, 0.08), Stuff.RENDER, COL_POLE)
	var bolEnd: bool = objPlace.intSort == RoadPlaces.Sort.LIMIT_END
	_disc(trnAt, Vector3(0.0, 2.6, 0.0), 0.46, COL_BOARD if bolEnd else COL_RED)
	if bolEnd:
		var trnBar: Transform3D = trnAt.translated_local(Vector3(0.0, 2.6, 0.015)) * Transform3D(Basis(Vector3.BACK, deg_to_rad(45.0)), Vector3.ZERO)
		_block(trnBar, Vector3.ZERO, Vector3(0.88, 0.12, 0.01), Stuff.RENDER, COL_BLACK)
	else:
		_disc(trnAt, Vector3(0.0, 2.6, 0.012), 0.35, COL_BOARD)
		_words(objPlace.strText, trnAt, Vector3(0.0, 2.6, 0.03), 0.56, 0.4, COL_BLACK if not CityLook.bolOn else CityLook.COL_ROAD_BLUE)


func _disc(trnAt: Transform3D, vc3At: Vector3, fltRadius: float, colTint: Color) -> void:
	for bolBack: bool in [false, true]:
		_colTint = COL_POLE if bolBack else colTint # Bare metal behind.
		for intTurn: int in range(0, 14, 2):
			var vc3Corners: Array[Vector3] = [trnAt * vc3At]
			for intStep: int in 3:
				var fltTurn: float = TAU * float(intTurn + intStep) / 14.0
				vc3Corners.append(trnAt * (vc3At + Vector3(cos(fltTurn), sin(fltTurn), 0.0) * fltRadius))
			_quad(vc3Corners[0], vc3Corners[1], vc3Corners[2], vc3Corners[3], Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z * (-1.0 if bolBack else 1.0))


## A low board on two legs with a name on it.
func _name_board(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace, 0.0).translated_local(Vector3(-0.9, 0.0, 0.0))
	for fltLeg: float in [-0.75, 0.75]:
		_block(trnAt, Vector3(fltLeg, 0.95, -0.06), Vector3(0.08, 2.6, 0.08), Stuff.RENDER, COL_POLE)
	_block(trnAt, Vector3(0.0, 2.3, 0.0), Vector3(2.2, 0.62, 0.05), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 2.3, 0.01), Vector3(2.12, 0.54, 0.05), Stuff.RENDER, COL_BOARD)
	_words(objPlace.strText, trnAt, Vector3(0.0, 2.3, 0.05), 1.95, 0.34, COL_BLACK)


## A low white board on two short legs, turned to the main road.
func _street_name(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	for fltLeg: float in [-0.5, 0.5]:
		_block(trnAt, Vector3(fltLeg, 0.3, -0.04), Vector3(0.07, 1.0, 0.07), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 0.72, 0.0), Vector3(1.4, 0.34, 0.04), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 0.72, 0.01), Vector3(1.34, 0.28, 0.04), Stuff.RENDER, COL_BOARD)
	_words(objPlace.strText, trnAt, Vector3(0.0, 0.72, 0.04), 1.22, 0.2, COL_BLACK)


## A parked car, facing the road it stands beside.
func _car(objPlace: RoadPlaces.Place) -> void:
	var trnRoad: Transform3D = _frame(objPlace)
	var trnAt: Transform3D = Transform3D(trnRoad.basis * Basis(Vector3.UP, PI * 0.5), trnRoad.origin)
	var colCar: Color = RoadPlaces.ARR_CARS[objPlace.intPoints]
	_block(trnAt, Vector3(0.0, 0.62, 0.0), Vector3(1.75, 0.62, 4.2), Stuff.RENDER, colCar)
	_block(trnAt, Vector3(0.0, 1.13, -0.15), Vector3(1.5, 0.44, 2.2), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(0.0, 1.38, -0.15), Vector3(1.42, 0.08, 1.9), Stuff.RENDER, colCar)
	for fltEnd: float in [-1.3, 1.3]:
		_block(trnAt, Vector3(0.0, 0.3, fltEnd), Vector3(1.8, 0.62, 0.64), Stuff.RENDER, COL_BLACK)


## Black and white arrows, turned towards the riders coming into the corner.
func _arrows(objPlace: RoadPlaces.Place) -> void:
	# (Riders come from the inside of the bend: their boards are turned that way.)
	var trnAt: Transform3D = _frame(objPlace, 32.0 * float(objPlace.intPoints))
	for fltLeg: float in [-0.6, 0.6]:
		_block(trnAt, Vector3(fltLeg, -0.3 - objPlace.fltUp * 0.5, -0.05), Vector3(0.09, objPlace.fltUp + 1.2, 0.09), Stuff.RENDER, COL_POLE)
	_block(trnAt, Vector3(0.0, 0.3, 0.0), Vector3(1.7, 0.66, 0.05), Stuff.RENDER, COL_BLACK)
	var fltEnd: float = 1.5 * float(objPlace.intPoints)
	_quad(trnAt * Vector3(-0.8, 0.02, 0.032), trnAt * Vector3(0.8, 0.02, 0.032), trnAt * Vector3(0.8, 0.58, 0.032), trnAt * Vector3(-0.8, 0.58, 0.032),
			Vector2(-fltEnd, 0.0), Vector2(fltEnd, 1.0), Stuff.ARROWS, false, Vector3.ZERO, trnAt.basis.z)


## A pole with a sign that shows a bus, and under it the stop's name. No bus company's own colours.
func _bus_stop(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	_block(trnAt, Vector3(-0.15, -0.42, 0.0), Vector3(0.8, 1.02, 1.6), Stuff.PATH, Color.BLACK) # Something to stand on where there is no path.
	_block(trnAt, Vector3(-0.16, 1.35, 0.0), Vector3(0.09, 3.1, 0.09), Stuff.RENDER, COL_POLE)
	_block(trnAt, Vector3(0.1, 2.56, 0.0), Vector3(0.48, 0.66, 0.05), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(0.1, 2.1, 0.0), Vector3(0.48, 0.2, 0.05), Stuff.RENDER, COL_BUS)
	_block(trnAt, Vector3(-0.16, 1.35, 0.04), Vector3(0.3, 0.45, 0.05), Stuff.RENDER, COL_BOARD) # The times.
	for bolBack: bool in [false, true]:
		var trnFace: Transform3D = trnAt.translated_local(Vector3(0.1, 0.0, 0.0)) * Transform3D(Basis(Vector3.UP, PI if bolBack else 0.0), Vector3.ZERO)
		_block(trnFace, Vector3(0.0, 2.66, 0.03), Vector3(0.3, 0.32, 0.03), Stuff.RENDER, COL_BUS)
		_block(trnFace, Vector3(0.0, 2.72, 0.04), Vector3(0.24, 0.13, 0.03), Stuff.RENDER, COL_BOARD)
		for fltWheel: float in [-0.1, 0.1]:
			_block(trnFace, Vector3(fltWheel, 2.48, 0.03), Vector3(0.07, 0.07, 0.03), Stuff.RENDER, COL_BLACK)
		_words("Bus Stop", trnFace, Vector3(0.0, 2.34, 0.035), 0.42, 0.11, COL_BLACK)
		if not objPlace.strText.is_empty():
			_words(objPlace.strText, trnFace, Vector3(0.0, 2.1, 0.035), 0.44, 0.12, COL_BOARD)


## A shelter open to the road: glass between dark posts, a flat roof and a bench. (The road is on the right of its riders.)
func _shelter(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	var vc3Size: Vector3 = objPlace.vc3Size # Along the road, up, and across it.
	var fltBack: float = -vc3Size.z * 0.5 + 0.05
	var fltEnd: float = vc3Size.x * 0.5 - 0.05
	_block(trnAt, Vector3(-0.1, -0.42, 0.0), Vector3(vc3Size.z + 0.9, 1.02, vc3Size.x + 0.8), Stuff.PATH, Color.BLACK)
	_block(trnAt, Vector3(0.05, vc3Size.y, 0.0), Vector3(vc3Size.z + 0.2, 0.12, vc3Size.x + 0.2), Stuff.RENDER, COL_SHELTER)
	for fltPost: float in [-1.0, -0.33, 0.33, 1.0]:
		_block(trnAt, Vector3(fltBack, vc3Size.y * 0.5, fltEnd * fltPost), Vector3(0.09, vc3Size.y, 0.09), Stuff.RENDER, COL_SHELTER)
	for fltPost: float in [-1.0, 1.0]:
		_block(trnAt, Vector3(-fltBack, vc3Size.y * 0.5, fltEnd * fltPost), Vector3(0.09, vc3Size.y, 0.09), Stuff.RENDER, COL_SHELTER)
		_block(trnAt, Vector3(-0.12, 1.25, fltEnd * fltPost), Vector3(vc3Size.z * 0.72, 1.7, 0.03), Stuff.RENDER, COL_PANE)
	_block(trnAt, Vector3(fltBack, 1.25, 0.0), Vector3(0.03, 1.7, vc3Size.x - 0.15), Stuff.RENDER, COL_PANE)
	for fltRail: float in [0.38, 2.12]:
		_block(trnAt, Vector3(fltBack, fltRail, 0.0), Vector3(0.07, 0.08, vc3Size.x), Stuff.RENDER, COL_SHELTER)
	_block(trnAt, Vector3(fltBack + 0.3, 0.55, 0.0), Vector3(0.32, 0.07, vc3Size.x * 0.62), Stuff.RENDER, COL_BUS)
	for fltLeg: float in [-0.26, 0.26]:
		_block(trnAt, Vector3(fltBack + 0.3, 0.3, vc3Size.x * fltLeg), Vector3(0.08, 0.5, 0.08), Stuff.RENDER, COL_SHELTER)


## A red telephone box: glass between red bars on three sides, a plain back, a sign on each side under a roof that gets
## narrower in steps, and a lamp inside. Nobody's crest or name on it.
func _phone_box(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	var fltWide: float = objPlace.vc3Size.x
	var fltHigh: float = objPlace.vc3Size.y
	var fltHalf: float = fltWide * 0.5 - 0.06 # To the middle of a corner post.
	var fltSign: float = fltHigh - 0.4 # The middle of the signs.
	var fltGlass: float = fltSign - 0.14 # Where the glass ends, from 0.5 m up.
	_block(trnAt, Vector3(0.0, -0.1, 0.0), Vector3(fltWide, 0.5, fltWide), Stuff.RENDER, COL_BLACK) # Its foot goes into the path.
	_block(trnAt, Vector3(0.0, 0.33, 0.0), Vector3(fltWide - 0.04, 0.36, fltWide - 0.04), Stuff.RENDER, COL_PHONE_BOX)
	_block(trnAt, Vector3(0.0, (fltGlass + 0.5) * 0.5, 0.0), Vector3(fltWide - 0.16, fltGlass - 0.5, fltWide - 0.16), Stuff.RENDER, COL_PANE)
	_block(trnAt, Vector3(0.0, fltSign, 0.0), Vector3(fltWide, 0.3, fltWide), Stuff.RENDER, COL_PHONE_BOX)
	_block(trnAt, Vector3(0.0, fltHigh - 0.19, 0.0), Vector3(fltWide - 0.1, 0.12, fltWide - 0.1), Stuff.RENDER, COL_PHONE_BOX)
	_block(trnAt, Vector3(0.0, fltHigh - 0.065, 0.0), Vector3(fltWide - 0.3, 0.13, fltWide - 0.3), Stuff.RENDER, COL_PHONE_BOX)
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		_block(trnAt, Vector3(fltHalf * vc2Corner.x, (fltGlass + 0.5) * 0.5, fltHalf * vc2Corner.y), Vector3(0.12, fltGlass - 0.5, 0.12), Stuff.RENDER, COL_PHONE_BOX)
	var fltBack: float = PI * 0.5 * objPlace.fltSide # The way out from the road, turned from +z.
	for intFace: int in 4:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, fltBack + PI * 0.5 * float(intFace)), Vector3.ZERO)
		_block(trnFace, Vector3(0.0, fltSign, fltWide * 0.5), Vector3(fltWide - 0.26, 0.15, 0.02), Stuff.RENDER, COL_BOARD)
		_words("TELEPHONE", trnFace, Vector3(0.0, fltSign, fltWide * 0.5 + 0.015), fltWide - 0.32, 0.1, COL_BLACK)
		if intFace == 0:
			_block(trnFace, Vector3(0.0, (fltGlass + 0.5) * 0.5, fltHalf), Vector3(fltWide - 0.2, fltGlass - 0.5, 0.05), Stuff.RENDER, COL_PHONE_BOX)
			continue
		_block(trnFace, Vector3(0.0, fltGlass - 0.09, fltHalf - 0.03), Vector3(fltWide - 0.24, 0.09, 0.1), Stuff.GLOW, COL_PHONE_LIGHT)
		for fltBar: float in [-0.24, 0.24]:
			_block(trnFace, Vector3(fltBar, (fltGlass + 0.5) * 0.5, fltHalf), Vector3(0.03, fltGlass - 0.5, 0.05), Stuff.RENDER, COL_PHONE_BOX)
		for intBar: int in range(1, 8):
			_block(trnFace, Vector3(0.0, lerpf(0.5, fltGlass, float(intBar) / 8.0), fltHalf), Vector3(fltWide - 0.2, 0.03, 0.05), Stuff.RENDER, COL_PHONE_BOX)


## The lights of a level crossing on a black board, dark, as no train ever comes, and beside them the barrier, raised.
## In front of it is the stop line.
func _crossing(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	_block(trnAt, Vector3(0.12, 1.25, 0.0), Vector3(0.12, 3.1, 0.12), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(0.12, 2.45, 0.09), Vector3(0.95, 0.62, 0.05), Stuff.RENDER, COL_BLACK)
	for arrLamp: Array in [[-0.17, 2.58, COL_LAMP_RED], [0.41, 2.58, COL_LAMP_RED], [0.12, 2.3, COL_LAMP_AMBER]]:
		_disc(trnAt, Vector3(float(arrLamp[0]), float(arrLamp[1]), 0.125), 0.13, arrLamp[2] as Color)
	# (A thin white and red edge round the board.)
	for fltEnd: float in [-1.0, 1.0]:
		_block(trnAt, Vector3(0.12 + 0.5 * fltEnd, 2.45, 0.085), Vector3(0.06, 0.72, 0.05), Stuff.RENDER, COL_RED)
		_block(trnAt, Vector3(0.12, 2.45 + 0.335 * fltEnd, 0.085), Vector3(0.94, 0.05, 0.05), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(-0.05, 0.5, -0.45), Vector3(0.5, 1.15, 0.45), Stuff.RENDER, COL_POLE)
	var trnArm: Transform3D = trnAt.translated_local(Vector3(0.0, 1.0, -0.45)) * Transform3D(Basis(Vector3.BACK, deg_to_rad(-6.0)), Vector3.ZERO)
	_block(trnArm, Vector3(0.0, -0.35, 0.0), Vector3(0.24, 0.5, 0.2), Stuff.RENDER, COL_BLACK)
	for intBand: int in 7:
		_block(trnArm, Vector3(0.0, 0.32 + 0.64 * float(intBand), 0.0), Vector3(0.12, 0.64, 0.06), Stuff.RENDER, COL_RED if intBand % 2 == 0 else COL_BOARD)
	var fltLine: float = objPlace.fltAlong - 1.1 * float(objPlace.intFacing)
	var fltIn: float = -_objRoad.edge(objPlace.fltSide, fltLine) + _objRoad.reserve(fltLine) + 0.12
	_colTint = COL_BOARD
	_quad(_place(objPlace.fltSide, fltLine - 0.15, -0.12, 0.012), _place(objPlace.fltSide, fltLine + 0.15, -0.12, 0.012), _place(objPlace.fltSide, fltLine + 0.15, fltIn, 0.012), _place(objPlace.fltSide, fltLine - 0.15, fltIn, 0.012),
			Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)


## Where a railway crosses the pavement: as level as the road.
func _boards(objPlace: RoadPlaces.Place) -> void:
	_colTint = Color.BLACK
	var fltCuts: PackedFloat32Array = _cuts(objPlace.vc2Span.x, objPlace.vc2Span.y, _objRoad.fltStep)
	for intCut: int in fltCuts.size() - 1:
		var fltA: float = fltCuts[intCut]
		var fltB: float = fltCuts[intCut + 1]
		_quad(_place(objPlace.fltSide, fltA, -0.05, -0.005), _place(objPlace.fltSide, fltB, -0.05, -0.005), _place(objPlace.fltSide, fltB, RailNet.FLT_LEVEL, 0.005), _place(objPlace.fltSide, fltA, RailNet.FLT_LEVEL, 0.005),
				Vector2(fltA, 0.0), Vector2(fltB, RailNet.FLT_LEVEL), Stuff.PATH, false, Vector3.ZERO, Vector3.UP)
		_quad(_place(objPlace.fltSide, fltA, RailNet.FLT_LEVEL, 0.005), _place(objPlace.fltSide, fltB, RailNet.FLT_LEVEL, 0.005), _place(objPlace.fltSide, fltB, RailNet.FLT_LEVEL + 0.1, -0.3), _place(objPlace.fltSide, fltA, RailNet.FLT_LEVEL + 0.1, -0.3),
				Vector2(fltA, 0.0), Vector2(fltB, 0.3), Stuff.PATH, false, Vector3.ZERO, Vector3.UP)


## A yellow board on two posts: the red triangle with three arrows going round, and under it to reduce speed now.
func _roundabout_sign(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	var vc3Board: Vector3 = RoadPlaces.VC3_ROUNDABOUT # Its width, its height, and its foot above the road.
	var fltFoot: float = -0.4 - objPlace.fltUp
	for fltLeg: float in [-0.4, 0.4]:
		_block(trnAt, Vector3(fltLeg, (vc3Board.z + 1.9 + fltFoot) * 0.5, -0.08), Vector3(0.09, vc3Board.z + 1.9 - fltFoot, 0.09), Stuff.RENDER, COL_POLE)
	var fltMid: float = vc3Board.z + vc3Board.y * 0.5
	_block(trnAt, Vector3(0.0, fltMid, -0.02), Vector3(vc3Board.x, vc3Board.y, 0.03), Stuff.RENDER, COL_POLE) # (Bare metal behind.)
	_block(trnAt, Vector3(0.0, fltMid, 0.0), Vector3(vc3Board.x, vc3Board.y, 0.03), Stuff.RENDER, COL_WARNING)
	var fltPlate: float = vc3Board.z + 0.42
	_block(trnAt, Vector3(0.0, fltPlate, 0.015), Vector3(1.24, 0.7, 0.02), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(0.0, fltPlate, 0.02), Vector3(1.2, 0.66, 0.02), Stuff.RENDER, COL_RED)
	for intLine: int in 3:
		_words(["REDUCE", "SPEED", "NOW"][intLine], trnAt, Vector3(0.0, fltPlate + 0.2 * float(1 - intLine), 0.045), 1.05, 0.15, COL_BOARD)
	var vc3Centre: Vector3 = Vector3(0.0, vc3Board.z + 1.24, 0.0) # The triangle's, a third of the way up it.
	_flat_triangle(trnAt, vc3Centre + Vector3(0.0, 0.0, 0.022), 0.7, COL_RED)
	_flat_triangle(trnAt, vc3Centre + Vector3(0.0, 0.0, 0.028), 0.47, COL_BOARD)
	_colTint = COL_BLACK
	for intArrow: int in 3: # They go round to the left of the middle, as one rides: clockwise.
		var fltFrom: float = PI * 0.5 + 0.25 - TAU * float(intArrow) / 3.0
		for intStep: int in 4:
			var fltA: float = fltFrom - 0.32 * float(intStep)
			_flat(trnAt, vc3Centre, [Vector2.from_angle(fltA) * 0.1, Vector2.from_angle(fltA) * 0.165, Vector2.from_angle(fltA - 0.32) * 0.165, Vector2.from_angle(fltA - 0.32) * 0.1])
		var fltTip: float = fltFrom - 1.28
		_flat(trnAt, vc3Centre, [Vector2.from_angle(fltTip) * 0.065, Vector2.from_angle(fltTip) * 0.2, Vector2.from_angle(fltTip - 0.55) * 0.14, Vector2.from_angle(fltTip - 0.55) * 0.13])


## A triangle that stands on its base, with cut corners, so far from its middle to a corner, on the front of a board.
func _flat_triangle(trnAt: Transform3D, vc3Centre: Vector3, fltFar: float, colTint: Color) -> void:
	_colTint = colTint
	var vc2Corners: PackedVector2Array = PackedVector2Array()
	for intCorner: int in 3:
		for fltCut: float in [0.07, -0.07]:
			vc2Corners.append(Vector2.from_angle(PI * 0.5 - TAU * float(intCorner) / 3.0 + fltCut) * fltFar * 0.95)
	var vc3Out: Vector3 = trnAt.basis.z
	for intCorner: int in [1, 3]:
		var arrAt: Array[Vector3] = []
		for vc2At: Vector2 in [vc2Corners[0], vc2Corners[intCorner], vc2Corners[intCorner + 1], vc2Corners[intCorner + 2]] as Array[Vector2]:
			arrAt.append(trnAt * (vc3Centre + Vector3(vc2At.x, vc2At.y, 0.0)))
		_quad(arrAt[0], arrAt[1], arrAt[2], arrAt[3], Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, vc3Out)


## Four corners painted on that board, round a place on it.
func _flat(trnAt: Transform3D, vc3Centre: Vector3, vc2Corners: Array[Vector2]) -> void:
	var arrAt: Array[Vector3] = []
	for vc2At: Vector2 in vc2Corners:
		arrAt.append(trnAt * (vc3Centre + Vector3(vc2At.x, vc2At.y, 0.034)))
	_quad(arrAt[0], arrAt[1], arrAt[2], arrAt[3], Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)


## A Union Flag on a white pole with a gold ball, out over the road and a little along it. The shader paints it and has it
## wave: UV.x is 0 at the pole.
func _flag(objPlace: RoadPlaces.Place) -> void:
	var trnAt: Transform3D = _frame(objPlace)
	var fltHigh: float = objPlace.vc3Size.y
	_block(trnAt, Vector3(0.0, 0.2, 0.0), Vector3(0.36, 0.5, 0.36), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(0.0, fltHigh * 0.5, 0.0), Vector3(0.11, fltHigh, 0.11), Stuff.RENDER, COL_BOARD)
	_block(trnAt, Vector3(0.0, fltHigh + 0.1, 0.0), Vector3(0.24, 0.24, 0.24), Stuff.RENDER, COL_FLAG_BALL)
	var vc3Way: Vector3 = (_place(objPlace.fltSide, objPlace.fltAlong + 1.0, objPlace.fltOut - 1.6, 0.0) - _place(objPlace.fltSide, objPlace.fltAlong, objPlace.fltOut, 0.0)) * Vector3(1.0, 0.0, 1.0)
	vc3Way = vc3Way.normalized()
	var vc3Foot: Vector3 = trnAt * Vector3(0.0, fltHigh - 0.1 - VC2_FLAG.y, 0.0) + vc3Way * 0.05
	var vc3Up: Vector3 = Vector3(0.0, VC2_FLAG.y, 0.0)
	_colTint = Color.BLACK
	for intPart: int in 6:
		var fltFrom: float = float(intPart) / 6.0
		var fltTo: float = float(intPart + 1) / 6.0
		var vc3A: Vector3 = vc3Foot + vc3Way * VC2_FLAG.x * fltFrom
		var vc3B: Vector3 = vc3Foot + vc3Way * VC2_FLAG.x * fltTo
		for bolBack: bool in [false, true]: # (Its last bit of UV.x stays below the next whole number.)
			_quad(vc3A, vc3B, vc3B + vc3Up, vc3A + vc3Up, Vector2(float(CityLook.Sign.FLAG) + fltFrom * 0.99, 0.0), Vector2(float(CityLook.Sign.FLAG) + fltTo * 0.99, 1.0), Stuff.SIGN, bolBack)


## Little flags on a line over the road.
func _bunting(objPlace: RoadPlaces.Place) -> void:
	var fltEdge: float = _objRoad.edge(1.0, objPlace.fltAlong)
	var fltHalf: float = fltEdge + objPlace.fltOut
	for fltSide: float in [-1.0, 1.0]:
		_block(Transform3D(Basis.IDENTITY, _place(fltSide, objPlace.fltAlong, objPlace.fltOut, 0.0)), Vector3(0.0, 3.2, 0.0), Vector3(0.09, 7.0, 0.09), Stuff.RENDER, COL_POLE)
	var intFlags: int = 14
	for intFlag: int in intFlags:
		var vc3Corners: Array[Vector3] = []
		for intEnd: int in 2:
			var fltShare: float = (float(intFlag) + 0.12 + 0.76 * float(intEnd)) / float(intFlags) * 2.0 - 1.0
			vc3Corners.append(_place(1.0, objPlace.fltAlong, fltShare * fltHalf - fltEdge, 5.95 + 0.7 * fltShare * fltShare))
		var vc3Tip: Vector3 = (vc3Corners[0] + vc3Corners[1]) * 0.5 - Vector3(0.0, 0.5, 0.0)
		_colTint = ARR_FLAGS[intFlag % ARR_FLAGS.size()]
		for bolBack: bool in [false, true]:
			_quad(vc3Corners[0], vc3Corners[1], vc3Tip, vc3Tip, Vector2.ZERO, Vector2.ONE, Stuff.RENDER, bolBack, Vector3.ZERO)
