class_name RoadKindMesh
extends RoadPlaceMesh
## Builds the buildings that one should know at a glance: pubs, churches, petrol stations, schools, supermarkets, hotels,
## railway stations, libraries, fire and police stations and hospitals (RealHouses.Kind). Walls and roofs with the
## houses, doors, signs and names with their trimmings. All are placeholders, made to fit the size they are given.
##
## Drop it in: you don't; RoadSideView, TownView and RealTownView use it for all houses. A new kind: a name at the end of
## RealHouses.Kind (and of KINDS in NoisyMapMaker's houses.py), its colours in dress(), and a part of _shell() and of
## _trimmings() here or in RoadCivicMesh, which has the bigger ones and is what the views really use. RoadPlaces says
## where they stand on the island, and a map file where in a real place.

const COL_CREAM: Color = Color(0.93, 0.9, 0.81)
const COL_BRICK: Color = Color(0.6, 0.32, 0.23)
const COL_BRICK_PALE: Color = Color(0.72, 0.55, 0.42)
const COL_GLASS: Color = Color(0.13, 0.18, 0.22)
const COL_CONCRETE: Color = Color(0.62, 0.62, 0.6)
const COL_FLAT_ROOF: Color = Color(0.33, 0.33, 0.35)
const COL_BLUE: Color = Color(0.05, 0.17, 0.45)
const COL_WORDS: Color = Color(0.97, 0.96, 0.92)
const COL_GOLD: Color = Color(0.93, 0.76, 0.32)
## Fronts of pubs, and the bands with the name round petrol stations and over supermarkets. No brand's own.
const ARR_PUBS: Array[Color] = [Color(0.08, 0.2, 0.14), Color(0.09, 0.1, 0.12), Color(0.36, 0.07, 0.08), Color(0.08, 0.14, 0.3)]
const ARR_BANDS: Array[Color] = [Color(0.05, 0.36, 0.2), Color(0.68, 0.09, 0.08), Color(0.07, 0.22, 0.52), Color(0.85, 0.45, 0.06)]

## From the ground to under the roof over the pumps, and how thick that is (m).
const FLT_CANOPY_THICK: float = 1.0
## Tarmac round that roof, and in front of supermarkets and fire stations, where it is not known how far off the road is (m).
const FLT_PAVED: float = 2.0
## A church smaller than this has a little bell on its gable instead of a tower (square metres).
const FLT_TOWER_LEAST: float = 150.0


# ---------------------------------------------------------------- colours and sizes

static func is_special(intKind: RealHouses.Kind) -> bool:
	return intKind >= RealHouses.Kind.PUB or intKind == RealHouses.Kind.CHURCH


## Gives a house the look of its kind. Its size, kind, dice and name are set before.
static func dress(objHouse: RoadPlaces.House) -> void:
	var intDice: int = objHouse.intDice
	objHouse.bolBay = false
	objHouse.bolPorch = false
	objHouse.intWindows = maxi(roundi(objHouse.vc3Size.x / 3.0), 1)
	objHouse.intStoreys = maxi(roundi(objHouse.vc3Size.y / 3.3), 1)
	if objHouse.intKind in [RealHouses.Kind.SUPERMARKET, RealHouses.Kind.FIRE]:
		objHouse.fltPaved = FLT_PAVED
	match objHouse.intKind:
		RealHouses.Kind.PUB:
			objHouse.colWall = [COL_CREAM, RoadPlaces.COL_WHITE, COL_BRICK][(intDice >> 2) % 3]
			objHouse.colRoof = RoadPlaces.ARR_ROOFS[(intDice >> 5) % RoadPlaces.ARR_ROOFS.size()]
			objHouse.intStoreys = maxi(roundi(objHouse.vc3Size.y / 2.8), 1)
		RealHouses.Kind.CHURCH, RealHouses.Kind.BRICK_CHURCH:
			objHouse.intStoreys = 0
			objHouse.colWall = RoadPlaces.COL_STONE if objHouse.intKind == RealHouses.Kind.CHURCH else COL_BRICK
			objHouse.colRoof = RoadPlaces.COL_SLATE
			if objHouse.vc3Size.z > objHouse.vc3Size.x: # The ridge goes along a church, whichever way it stands.
				var fltRise: float = objHouse.fltRoof
				objHouse.trnAt.basis = objHouse.trnAt.basis * Basis(Vector3.UP, PI * 0.5)
				objHouse.vc3Size = Vector3(objHouse.vc3Size.z, objHouse.vc3Size.y, objHouse.vc3Size.x)
				objHouse.fltRoof = maxf(minf(fltRise, objHouse.vc3Size.z * 0.7), 1.0)
		RealHouses.Kind.PETROL, RealHouses.Kind.SUPERMARKET:
			objHouse.intStoreys = 0
			objHouse.colWall = Color(0.86, 0.86, 0.84)
			objHouse.colRoof = COL_FLAT_ROOF
		RealHouses.Kind.CANOPY:
			objHouse.intStoreys = 0
			objHouse.fltPaved = FLT_PAVED
			objHouse.colWall = Color(0.9, 0.9, 0.89)
		RealHouses.Kind.SCHOOL:
			objHouse.colWall = [COL_BRICK, COL_BRICK_PALE][(intDice >> 2) & 1]
			objHouse.colRoof = Color(0.38, 0.36, 0.36)
		RealHouses.Kind.HOTEL:
			objHouse.colWall = [COL_CREAM, RoadPlaces.COL_WHITE, Color(0.8, 0.83, 0.84)][(intDice >> 2) % 3]
			objHouse.colRoof = RoadPlaces.COL_SLATE
		RealHouses.Kind.STATION:
			objHouse.colWall = COL_BRICK_PALE
			objHouse.colRoof = RoadPlaces.COL_SLATE
		RealHouses.Kind.LIBRARY:
			objHouse.colWall = Color(0.76, 0.7, 0.58)
			objHouse.colRoof = RoadPlaces.COL_SLATE
		RealHouses.Kind.FIRE, RealHouses.Kind.POLICE:
			objHouse.colWall = COL_BRICK
			objHouse.colRoof = COL_FLAT_ROOF
		RealHouses.Kind.HOSPITAL:
			objHouse.colWall = Color(0.86, 0.87, 0.86)
			objHouse.colRoof = COL_FLAT_ROOF
		RealHouses.Kind.COLLEGE:
			objHouse.colWall = [COL_BRICK_PALE, Color(0.8, 0.8, 0.77)][(intDice >> 2) & 1]
			objHouse.colRoof = COL_FLAT_ROOF
		RealHouses.Kind.TOWNHALL:
			objHouse.colWall = COL_BRICK
			objHouse.colRoof = Color(0.36, 0.42, 0.37)
			objHouse.intStoreys = clampi(objHouse.intStoreys, 2, 3)
		RealHouses.Kind.TOWNHALL_CLASSIC:
			objHouse.colWall = Color(0.76, 0.7, 0.58)
			objHouse.colRoof = RoadPlaces.COL_SLATE
			objHouse.intStoreys = 0 if objHouse.bolMain else 2
		RealHouses.Kind.THEATRE:
			objHouse.colWall = COL_BRICK_PALE
			objHouse.colRoof = Color(0.66, 0.68, 0.7)
			objHouse.intStoreys = 0
		RealHouses.Kind.CINEMA:
			objHouse.colWall = Color(0.24, 0.26, 0.34)
			objHouse.colRoof = COL_FLAT_ROOF
			objHouse.intStoreys = 0
		RealHouses.Kind.LEISURE:
			objHouse.colWall = Color(0.6, 0.69, 0.76)
			objHouse.colRoof = Color(0.5, 0.56, 0.62)
			objHouse.intStoreys = 0
		RealHouses.Kind.MUSEUM, RealHouses.Kind.COURT:
			objHouse.colWall = COL_BRICK
			objHouse.colRoof = COL_FLAT_ROOF
		RealHouses.Kind.MARKET, RealHouses.Kind.CREMATORIUM:
			objHouse.colWall = COL_BRICK_PALE
			objHouse.colRoof = COL_FLAT_ROOF
			objHouse.intStoreys = 0
		RealHouses.Kind.CARPARK:
			objHouse.fltPaved = FLT_PAVED
		RealHouses.Kind.ICERINK:
			objHouse.colWall = Color(0.86, 0.87, 0.85)
			objHouse.colRoof = Color(0.7, 0.71, 0.7)
			objHouse.intStoreys = 0
		RealHouses.Kind.COTTAGE:
			objHouse.colWall = RoadPlaces.COL_WHITE
			objHouse.colRoof = RoadPlaces.COL_SLATE
			objHouse.intStoreys = 0
		RealHouses.Kind.GABLEHOUSE:
			objHouse.colWall = RoadPlaces.COL_WHITE
			objHouse.colRoof = RoadPlaces.COL_SLATE
			objHouse.intStoreys = 0
			# Its ridge goes from front to back: RoadCivicMesh._to_street() turns what is on its front back again.
			objHouse.trnAt.basis = objHouse.trnAt.basis * Basis(Vector3.UP, PI * 0.5)
			objHouse.vc3Size = Vector3(objHouse.vc3Size.z, objHouse.vc3Size.y, objHouse.vc3Size.x)
		RealHouses.Kind.FASTFOOD:
			objHouse.colWall = Color(0.42, 0.36, 0.3)
			objHouse.colRoof = COL_FLAT_ROOF
			objHouse.intStoreys = 0


## The band's colour: that of a petrol station's shop and the roof over its pumps are the same, as they have one name.
static func _band(objHouse: RoadPlaces.House) -> Color:
	return ARR_BANDS[(hash(objHouse.strName) & 0xffff) % ARR_BANDS.size()]


## A church's tower: its middle's place along the ridge, half its width, and its height (m); zeros without one.
static func tower(objHouse: RoadPlaces.House) -> Vector3:
	var vc3Size: Vector3 = objHouse.vc3Size
	if not is_church(objHouse.intKind) or not objHouse.bolMain or vc3Size.x * vc3Size.z < FLT_TOWER_LEAST:
		return Vector3.ZERO
	var fltHalf: float = clampf(vc3Size.z * 0.27, 1.8, 3.6)
	# At its western end, as nearly everywhere.
	var fltEnd: float = -1.0 if objHouse.trnAt.basis.x.x > 0.0 else 1.0
	return Vector3((vc3Size.x * 0.5 - fltHalf) * fltEnd, fltHalf, vc3Size.y + objHouse.fltRoof + fltHalf * 1.7 + 1.5)


## Does it have a pointed roof on its tower?
static func _has_spire(objHouse: RoadPlaces.House) -> bool:
	return objHouse.intKind == RealHouses.Kind.BRICK_CHURCH or (objHouse.intDice >> 3) % 3 == 0


static func is_church(intKind: RealHouses.Kind) -> bool:
	return intKind == RealHouses.Kind.CHURCH or intKind == RealHouses.Kind.BRICK_CHURCH


## The tower as a house of its own, for the plain blocks far off; null without one.
static func far_tower(objHouse: RoadPlaces.House) -> RoadPlaces.House:
	var vc3Tower: Vector3 = tower(objHouse)
	if vc3Tower == Vector3.ZERO:
		return null
	var objTower: RoadPlaces.House = RoadPlaces.House.new()
	objTower.trnAt = objHouse.trnAt.translated_local(Vector3(vc3Tower.x, 0.0, 0.0))
	objTower.vc3Size = Vector3(vc3Tower.y * 2.0, vc3Tower.z, vc3Tower.y * 2.0)
	objTower.fltRoof = 0.0
	objTower.colWall = objHouse.colWall
	return objTower


# ---------------------------------------------------------------- walls and roofs

func _shell(objHouse: RoadPlaces.House) -> void:
	if not is_special(objHouse.intKind):
		super._shell(objHouse)
		return
	if objHouse.intKind == RealHouses.Kind.CANOPY:
		_canopy(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	if objHouse.fltRoof > 0.0:
		_plain(objHouse)
	else:
		_flat_roofed(objHouse, trnAt)
	if objHouse.intKind != RealHouses.Kind.CANOPY and objHouse.fltPaved > 0.0 and objHouse.bolMain: # Where the cars and the engines go.
		_block(trnAt, Vector3(0.0, -0.95, vc3Half.z + objHouse.fltPaved * 0.5), Vector3(objHouse.vc3Size.x, 2.0, objHouse.fltPaved), Stuff.PATH, Color.BLACK)
	match objHouse.intKind:
		RealHouses.Kind.CHURCH, RealHouses.Kind.BRICK_CHURCH:
			_church_tower(objHouse, trnAt)
		RealHouses.Kind.PETROL, RealHouses.Kind.SUPERMARKET:
			if objHouse.bolMain: # Glass all along the front, under a band of colour.
				var fltGlass: float = minf(fltHigh * 0.55, 3.2)
				_block(trnAt, Vector3(0.0, fltGlass * 0.5 + 0.1, vc3Half.z), Vector3(objHouse.vc3Size.x * 0.86, fltGlass, 0.14), Stuff.RENDER, COL_GLASS)
				_block(trnAt, Vector3(0.0, fltHigh - 0.45, vc3Half.z), Vector3(objHouse.vc3Size.x + 0.2, 1.1, 0.4), Stuff.RENDER, _band(objHouse))
		RealHouses.Kind.FIRE:
			if objHouse.bolMain:
				_engine_doors(objHouse, trnAt)
				# The tower where the hoses hang to dry.
				var fltUp: float = fltHigh + 5.0
				_block(trnAt, Vector3(vc3Half.x - 1.6, fltUp * 0.5, -vc3Half.z + 1.6), Vector3(3.0, fltUp, 3.0), Stuff.BRICK, COL_BRICK)


## Walls and a roof with a ridge, as any house has.
func _plain(objHouse: RoadPlaces.House) -> void:
	super._shell(objHouse)


## Four walls with windows all round, or plain ones, and a flat roof with a low wall round it.
func _flat_roofed(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	var fltFoot: float = -RoadPlaces.FLT_FOOT
	var fltTop: float = fltHigh + 0.35
	var fltStorey: float = fltHigh / float(maxi(objHouse.intStoreys, 1))
	for intSide: int in 4:
		var trnSide: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(intSide)), Vector3.ZERO)
		var fltHalf: float = vc3Half.x if (intSide & 1) == 0 else vc3Half.z
		var fltOut: float = vc3Half.z if (intSide & 1) == 0 else vc3Half.x
		var fltFirst: float = float((objHouse.intDice & 0xff) * 16 + intSide * 4)
		_colTint = objHouse.colWall
		if objHouse.intStoreys > 0:
			_quad(trnSide * Vector3(-fltHalf, fltFoot, fltOut), trnSide * Vector3(fltHalf, fltFoot, fltOut), trnSide * Vector3(fltHalf, fltHigh, fltOut), trnSide * Vector3(-fltHalf, fltHigh, fltOut),
					Vector2(fltFirst, fltFoot / fltStorey), Vector2(fltFirst + float(maxi(roundi(fltHalf / 1.5), 1)), float(objHouse.intStoreys)), Stuff.FACADE, false, Vector3.ZERO, trnSide.basis.z)
		else:
			_quad(trnSide * Vector3(-fltHalf, fltFoot, fltOut), trnSide * Vector3(fltHalf, fltFoot, fltOut), trnSide * Vector3(fltHalf, fltHigh, fltOut), trnSide * Vector3(-fltHalf, fltHigh, fltOut),
					Vector2(0.0, fltFoot), Vector2(fltHalf * 2.0, fltHigh), Stuff.RENDER, false, Vector3.ZERO, trnSide.basis.z)
		_quad(trnSide * Vector3(-fltHalf, fltHigh, fltOut), trnSide * Vector3(fltHalf, fltHigh, fltOut), trnSide * Vector3(fltHalf, fltTop, fltOut), trnSide * Vector3(-fltHalf, fltTop, fltOut),
				Vector2(0.0, fltHigh), Vector2(fltHalf * 2.0, fltTop), Stuff.RENDER, false, Vector3.ZERO, trnSide.basis.z)
	_colTint = objHouse.colRoof
	_quad(trnAt * Vector3(-vc3Half.x, fltTop, vc3Half.z), trnAt * Vector3(vc3Half.x, fltTop, vc3Half.z), trnAt * Vector3(vc3Half.x, fltTop, -vc3Half.z), trnAt * Vector3(-vc3Half.x, fltTop, -vc3Half.z),
			Vector2.ZERO, Vector2(objHouse.vc3Size.x, objHouse.vc3Size.z), Stuff.RENDER, false, Vector3.ZERO, Vector3.UP)


func _church_tower(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var intStuff: Stuff = Stuff.STONE if objHouse.intKind == RealHouses.Kind.CHURCH else Stuff.BRICK
	var vc3Tower: Vector3 = tower(objHouse)
	if vc3Tower == Vector3.ZERO:
		if objHouse.bolMain: # A little arch for a bell on the gable.
			var fltTop: float = objHouse.vc3Size.y + objHouse.fltRoof
			_block(trnAt, Vector3(-vc3Half.x + 0.3, fltTop + 0.5, 0.0), Vector3(0.5, 1.6, 1.3), intStuff, objHouse.colWall)
			_block(trnAt, Vector3(-vc3Half.x + 0.3, fltTop + 0.75, 0.0), Vector3(0.56, 0.7, 0.6), Stuff.RENDER, COL_BLACK)
		return
	var trnTower: Transform3D = trnAt.translated_local(Vector3(vc3Tower.x, 0.0, 0.0))
	var fltHalf: float = vc3Tower.y + 0.12 # (Just proud of the nave's walls.)
	_block(trnTower, Vector3(0.0, (vc3Tower.z - RoadPlaces.FLT_FOOT) * 0.5, 0.0), Vector3(fltHalf * 2.0, vc3Tower.z + RoadPlaces.FLT_FOOT, fltHalf * 2.0), intStuff, objHouse.colWall)
	_block(trnTower, Vector3(0.0, vc3Tower.z - 0.9, 0.0), Vector3(fltHalf * 2.0 + 0.3, 0.25, fltHalf * 2.0 + 0.3), intStuff, objHouse.colWall)
	for intSide: int in 4: # The openings for the bells.
		var trnSide: Transform3D = trnTower * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(intSide)), Vector3.ZERO)
		_pointed(trnSide, Vector2(0.0, vc3Tower.z - 4.2), Vector2(fltHalf * 0.55, 2.6), fltHalf)
	if _has_spire(objHouse):
		_colTint = RoadPlaces.COL_SLATE
		var fltTip: float = vc3Tower.z + fltHalf * 4.2
		for intSide: int in 4:
			var trnSide: Transform3D = trnTower * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(intSide)), Vector3.ZERO)
			var vc3Tip: Vector3 = trnSide * Vector3(0.0, fltTip, 0.0)
			_quad(trnSide * Vector3(-fltHalf, vc3Tower.z, fltHalf), trnSide * Vector3(fltHalf, vc3Tower.z, fltHalf), vc3Tip, vc3Tip, Vector2.ZERO, Vector2(fltHalf * 2.0, fltHalf * 4.3), Stuff.ROOF, false, Vector3.ZERO, trnSide.basis.z)
		return
	for intSide: int in 4: # Battlements.
		var trnSide: Transform3D = trnTower * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(intSide)), Vector3.ZERO)
		for fltAcross: float in [-0.86, -0.29, 0.29, 0.86]:
			_block(trnSide, Vector3(fltAcross * fltHalf, vc3Tower.z + 0.4, fltHalf - 0.2), Vector3(fltHalf * 0.28, 0.8, 0.4), intStuff, objHouse.colWall)


## A tall dark window with a pointed top on the wall fltOut in front (+z). vc2At is the middle of its foot.
func _pointed(trnAt: Transform3D, vc2At: Vector2, vc2Size: Vector2, fltOut: float) -> void:
	var fltHalf: float = vc2Size.x * 0.5
	var fltSpring: float = vc2At.y + vc2Size.y - fltHalf * 1.4
	for intLayer: int in 2: # A pale frame, and the glass in it.
		var fltMore: float = 0.16 if intLayer == 0 else 0.0
		var fltZ: float = fltOut + 0.03 + 0.03 * float(intLayer)
		_colTint = Color(0.74, 0.71, 0.64) if intLayer == 0 else COL_GLASS
		var vc3Tip: Vector3 = trnAt * Vector3(vc2At.x, vc2At.y + vc2Size.y + fltMore, fltZ)
		var vc3Left: Vector3 = trnAt * Vector3(vc2At.x - fltHalf - fltMore, fltSpring, fltZ)
		var vc3Right: Vector3 = trnAt * Vector3(vc2At.x + fltHalf + fltMore, fltSpring, fltZ)
		_quad(trnAt * Vector3(vc2At.x - fltHalf - fltMore, vc2At.y - fltMore, fltZ), trnAt * Vector3(vc2At.x + fltHalf + fltMore, vc2At.y - fltMore, fltZ), vc3Right, vc3Left, Vector2.ZERO, vc2Size, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)
		_quad(vc3Left, vc3Right, vc3Tip, vc3Tip, Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)


## The roof over the pumps on its posts, the pumps, and the tarmac they stand on.
func _canopy(objHouse: RoadPlaces.House) -> void:
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Size: Vector3 = objHouse.vc3Size
	var fltUnder: float = vc3Size.y
	_block(trnAt, Vector3(0.0, -0.87, 0.0), Vector3(vc3Size.x + objHouse.fltPaved * 2.0, 2.0, vc3Size.z + objHouse.fltPaved * 2.0), Stuff.PATH, Color.BLACK)
	_block(trnAt, Vector3(0.0, fltUnder + FLT_CANOPY_THICK * 0.5, 0.0), Vector3(vc3Size.x, FLT_CANOPY_THICK, vc3Size.z), Stuff.RENDER, objHouse.colWall)
	for fltFace: float in [1.0, -1.0]: # The band round it.
		_block(trnAt, Vector3(0.0, fltUnder + FLT_CANOPY_THICK * 0.5, vc3Size.z * 0.5 * fltFace), Vector3(vc3Size.x + 0.12, FLT_CANOPY_THICK * 0.78, 0.1), Stuff.RENDER, _band(objHouse))
		_block(trnAt, Vector3(vc3Size.x * 0.5 * fltFace, fltUnder + FLT_CANOPY_THICK * 0.5, 0.0), Vector3(0.1, FLT_CANOPY_THICK * 0.78, vc3Size.z + 0.12), Stuff.RENDER, _band(objHouse))
	# Rows of pumps along it, a post at both ends of each island.
	var intRows: int = clampi(roundi(vc3Size.z / 7.5), 1, 4)
	var fltIsland: float = maxf(vc3Size.x - 4.0, 3.0)
	for intRow: int in intRows:
		var fltZ: float = ((float(intRow) + 0.5) / float(intRows) - 0.5) * vc3Size.z
		_block(trnAt, Vector3(0.0, 0.16, fltZ), Vector3(fltIsland, 0.24, 1.2), Stuff.KERB, Color.BLACK)
		_block(trnAt, Vector3(0.0, fltUnder - 0.04, fltZ), Vector3(fltIsland * 0.8, 0.06, 0.35), Stuff.LAMP, Color.BLACK)
		for fltEnd: float in [-0.5, 0.5]:
			_block(trnAt, Vector3((fltIsland - 0.5) * fltEnd, fltUnder * 0.5, fltZ), Vector3(0.32, fltUnder, 0.32), Stuff.RENDER, objHouse.colWall)
		var intPumps: int = clampi(roundi(fltIsland / 5.0), 1, 4)
		for intPump: int in intPumps:
			var fltX: float = ((float(intPump) + 0.5) / float(intPumps) - 0.5) * (fltIsland - 1.5)
			_block(trnAt, Vector3(fltX, 1.05, fltZ), Vector3(1.0, 1.75, 0.55), Stuff.RENDER, _band(objHouse))
			_block(trnAt, Vector3(fltX, 1.35, fltZ), Vector3(0.75, 0.6, 0.6), Stuff.RENDER, COL_BLACK)


## Red doors for as many fire engines as there is room for.
func _engine_doors(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var fltFront: float = objHouse.vc3Size.z * 0.5
	var intDoors: int = clampi(floori((objHouse.vc3Size.x - 1.0) / 4.8), 1, 5)
	var fltHigh: float = minf(4.0, objHouse.vc3Size.y - 1.5)
	for intDoor: int in intDoors:
		var fltX: float = (float(intDoor) - float(intDoors - 1) * 0.5) * 4.7
		_block(trnAt, Vector3(fltX, fltHigh * 0.5, fltFront), Vector3(4.3, fltHigh + 0.3, 0.16), Stuff.RENDER, COL_FRAME)
		_block(trnAt, Vector3(fltX, fltHigh * 0.5, fltFront), Vector3(3.8, fltHigh, 0.24), Stuff.RENDER, COL_RED)
		_block(trnAt, Vector3(fltX, fltHigh * 0.66, fltFront), Vector3(3.2, 0.6, 0.3), Stuff.RENDER, COL_GLASS)


# ---------------------------------------------------------------- doors, signs and names

func _trimmings(objHouse: RoadPlaces.House) -> void:
	if not is_special(objHouse.intKind):
		super._trimmings(objHouse)
		return
	var trnAt: Transform3D = _in_mesh(objHouse.trnAt)
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	if objHouse.intKind == RealHouses.Kind.CHURCH:
		_church_front(objHouse, trnAt)
		return
	if objHouse.intKind == RealHouses.Kind.CANOPY:
		for fltFace: float in [1.0, -1.0]:
			var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, 0.0 if fltFace > 0.0 else PI), Vector3.ZERO)
			_words(_name(objHouse, "Fuel"), trnFace, Vector3(0.0, fltHigh + FLT_CANOPY_THICK * 0.5, vc3Half.z + 0.08), objHouse.vc3Size.x * 0.7, 0.6, COL_WORDS)
		# The tall sign at a corner of the forecourt, read from both ways along the road.
		var trnSign: Transform3D = trnAt.translated_local(Vector3(vc3Half.x + 1.2, 0.0, vc3Half.z + 1.0))
		_block(trnSign, Vector3(0.0, 2.3, 0.0), Vector3(0.3, 5.0, 1.5), Stuff.RENDER, COL_BOARD)
		_block(trnSign, Vector3(0.0, 4.2, 0.0), Vector3(0.36, 1.1, 1.56), Stuff.RENDER, _band(objHouse))
		for fltFace: float in [-1.0, 1.0]:
			_words(_name(objHouse, "Fuel"), trnSign * Transform3D(Basis(Vector3.UP, PI * 0.5 * fltFace), Vector3.ZERO), Vector3(0.0, 4.2, 0.2), 1.4, 0.5, COL_WORDS)
		return
	if not objHouse.bolMain:
		return
	match objHouse.intKind:
		RealHouses.Kind.PUB:
			_pub_front(objHouse, trnAt)
		RealHouses.Kind.PETROL, RealHouses.Kind.SUPERMARKET:
			_shop_front(objHouse, trnAt)
		RealHouses.Kind.FIRE:
			_name_over(objHouse, trnAt, "Fire Station", fltHigh - 0.6, COL_RED)
		RealHouses.Kind.POLICE:
			_door(trnAt, vc3Half.z, 2.2, COL_BLUE)
			_name_over(objHouse, trnAt, "Police", 3.35, COL_BLUE)
			_block(trnAt, Vector3(1.9, 2.5, vc3Half.z + 0.25), Vector3(0.35, 0.5, 0.35), Stuff.RENDER, Color(0.1, 0.3, 0.9)) # The blue lamp.
		RealHouses.Kind.HOSPITAL:
			_awning(trnAt, vc3Half.z, 7.0, 3.6, Color(0.8, 0.82, 0.83))
			_door(trnAt, vc3Half.z, 3.2, COL_GLASS)
			_name_over(objHouse, trnAt, "Hospital", 4.6, COL_BLUE)
		RealHouses.Kind.HOTEL:
			_awning(trnAt, vc3Half.z, 4.0, 2.2, ARR_PUBS[(objHouse.intDice >> 6) % ARR_PUBS.size()])
			_door(trnAt, vc3Half.z, 2.0, COL_GLASS)
			_name_over(objHouse, trnAt, "Hotel", 3.75, ARR_PUBS[(objHouse.intDice >> 6) % ARR_PUBS.size()])
		RealHouses.Kind.STATION:
			_awning(trnAt, vc3Half.z, objHouse.vc3Size.x * 0.8, 3.0, Color(0.7, 0.72, 0.72))
			_door(trnAt, vc3Half.z, 2.6, COL_BLUE)
			_name_over(objHouse, trnAt, "Station", 3.8, COL_BLUE)
			_disc(trnAt, Vector3(0.0, fltHigh - 0.1, vc3Half.z + 0.36), 0.55, COL_BOARD) # A clock.
			_block(trnAt, Vector3(0.0, fltHigh + 0.1, vc3Half.z + 0.38), Vector3(0.06, 0.4, 0.03), Stuff.RENDER, COL_BLACK)
			_block(trnAt, Vector3(0.13, fltHigh - 0.1, vc3Half.z + 0.38), Vector3(0.28, 0.06, 0.03), Stuff.RENDER, COL_BLACK)
		RealHouses.Kind.LIBRARY:
			for intColumn: int in 4: # A porch on columns.
				_block(trnAt, Vector3((float(intColumn) - 1.5) * 1.5, 1.6, vc3Half.z + 1.2), Vector3(0.32, 3.2, 0.32), Stuff.RENDER, COL_BOARD)
			_block(trnAt, Vector3(0.0, 3.5, vc3Half.z + 0.75), Vector3(5.6, 0.6, 1.7), Stuff.RENDER, COL_BOARD)
			_door(trnAt, vc3Half.z, 1.8, Color(0.3, 0.17, 0.1))
			_words(_name(objHouse, "Library"), trnAt, Vector3(0.0, 3.5, vc3Half.z + 1.62), 5.2, 0.36, COL_BLACK)
		RealHouses.Kind.SCHOOL:
			_awning(trnAt, vc3Half.z, 3.6, 2.0, COL_BLUE)
			_door(trnAt, vc3Half.z, 2.2, COL_BLUE)
			_name_over(objHouse, trnAt, "School", 3.7, COL_BLUE)


static func _name(objHouse: RoadPlaces.House, strElse: String) -> String:
	return strElse if objHouse.strName.is_empty() else objHouse.strName


## A board with the name over the door, or what the building is if it has none.
func _name_over(objHouse: RoadPlaces.House, trnAt: Transform3D, strElse: String, fltUp: float, colBoard: Color) -> void:
	var strText: String = _name(objHouse, strElse)
	var fltWide: float = clampf(float(strText.length()) * 0.42 + 0.8, 3.0, maxf(objHouse.vc3Size.x * 0.85, 3.0))
	var fltFront: float = objHouse.vc3Size.z * 0.5
	_block(trnAt, Vector3(0.0, fltUp, fltFront + 0.06), Vector3(fltWide, 0.85, 0.16), Stuff.RENDER, colBoard)
	_words(strText, trnAt, Vector3(0.0, fltUp, fltFront + 0.17), fltWide * 0.92, 0.5, COL_WORDS)


func _door(trnAt: Transform3D, fltFront: float, fltWide: float, colDoor: Color) -> void:
	_block(trnAt, Vector3(0.0, 1.15, fltFront), Vector3(fltWide + 0.3, 2.5, 0.12), Stuff.RENDER, COL_FRAME)
	_block(trnAt, Vector3(0.0, 1.08, fltFront), Vector3(fltWide, 2.3, 0.2), Stuff.RENDER, colDoor)
	_block(trnAt, Vector3(0.0, 1.08, fltFront), Vector3(0.08, 2.3, 0.24), Stuff.RENDER, COL_FRAME)
	_block(trnAt, Vector3(0.0, -0.45, fltFront + 0.6), Vector3(fltWide + 0.8, 1.0, 1.2), Stuff.KERB, Color.BLACK)


## A flat roof over the door, on two posts.
func _awning(trnAt: Transform3D, fltFront: float, fltWide: float, fltOut: float, colAwning: Color) -> void:
	_block(trnAt, Vector3(0.0, 2.85, fltFront + fltOut * 0.5), Vector3(fltWide, 0.22, fltOut), Stuff.RENDER, colAwning)
	for fltEnd: float in [-0.5, 0.5]:
		_block(trnAt, Vector3((fltWide - 0.3) * fltEnd, 1.3, fltFront + fltOut - 0.2), Vector3(0.14, 3.0, 0.14), Stuff.RENDER, COL_POLE)


## The ground floor's front painted, with the name along it in gold, lamps, baskets of flowers, and a sign that hangs out.
func _pub_front(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var fltFront: float = objHouse.vc3Size.z * 0.5
	var fltHalf: float = objHouse.vc3Size.x * 0.5
	var colPaint: Color = ARR_PUBS[(objHouse.intDice >> 6) % ARR_PUBS.size()]
	var fltUp: float = minf(objHouse.vc3Size.y - 0.35, 2.95)
	_block(trnAt, Vector3(0.0, fltUp, fltFront + 0.05), Vector3(fltHalf * 2.0, 0.7, 0.2), Stuff.RENDER, colPaint)
	_block(trnAt, Vector3(0.0, 0.3, fltFront + 0.02), Vector3(fltHalf * 2.0, 0.75, 0.12), Stuff.RENDER, colPaint)
	for fltEnd: float in [-1.0, 1.0]:
		_block(trnAt, Vector3((fltHalf - 0.2) * fltEnd, fltUp * 0.5, fltFront + 0.03), Vector3(0.4, fltUp, 0.16), Stuff.RENDER, colPaint)
		_block(trnAt, Vector3((fltHalf - 0.5) * fltEnd, objHouse.vc3Size.y + objHouse.fltRoof * 0.8 + 0.3, 0.0), Vector3(0.9, objHouse.fltRoof * 0.4 + 1.9, 0.7), Stuff.RENDER, Color(0.5, 0.3, 0.23))
		_block(trnAt, Vector3(1.35 * fltEnd, 2.3, fltFront + 0.22), Vector3(0.22, 0.36, 0.22), Stuff.LAMP, Color.BLACK)
	_door(trnAt, fltFront, 1.5, colPaint)
	_words(_name(objHouse, "Inn"), trnAt, Vector3(0.0, fltUp, fltFront + 0.17), minf(fltHalf * 1.7, 9.0), 0.44, COL_GOLD)
	var colFlower: Color = ARR_FLOWERS[(objHouse.intDice >> 4) % ARR_FLOWERS.size()]
	for fltAt: float in [-0.62, -0.36, 0.36, 0.62]:
		_flowers(trnAt, Vector3(fltHalf * fltAt - 0.4, 1.85, fltFront + 0.35), Vector3(fltHalf * fltAt + 0.4, 1.85, fltFront + 0.35), 0.55, colFlower)
	# The sign, on an arm at one end: read from both ways along the road.
	var fltHang: float = -fltHalf + 0.7
	var fltArm: float = minf(objHouse.vc3Size.y - 0.3, 4.9)
	_block(trnAt, Vector3(fltHang, fltArm, fltFront + 0.8), Vector3(0.1, 0.1, 1.6), Stuff.RENDER, COL_BLACK)
	_block(trnAt, Vector3(fltHang, fltArm - 0.75, fltFront + 0.95), Vector3(0.09, 1.3, 1.1), Stuff.RENDER, COL_GOLD)
	_block(trnAt, Vector3(fltHang, fltArm - 0.75, fltFront + 0.95), Vector3(0.12, 1.18, 0.98), Stuff.RENDER, colPaint)
	for fltFace: float in [-1.0, 1.0]:
		var trnSign: Transform3D = trnAt.translated_local(Vector3(fltHang, fltArm - 0.75, fltFront + 0.95)) * Transform3D(Basis(Vector3.UP, PI * 0.5 * fltFace), Vector3.ZERO)
		_words(_name(objHouse, "Inn"), trnSign, Vector3(0.0, 0.0, 0.08), 0.92, 0.3, COL_GOLD)


## The name on the band, mullions in the glass, and the door.
func _shop_front(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var fltFront: float = objHouse.vc3Size.z * 0.5
	var fltHigh: float = objHouse.vc3Size.y
	var bolPetrol: bool = objHouse.intKind == RealHouses.Kind.PETROL
	var fltGlass: float = minf(fltHigh * 0.55, 3.2)
	var intPanes: int = clampi(roundi(objHouse.vc3Size.x * 0.86 / 2.4), 2, 24)
	for intPane: int in intPanes + 1:
		_block(trnAt, Vector3((float(intPane) / float(intPanes) - 0.5) * objHouse.vc3Size.x * 0.86, fltGlass * 0.5 + 0.1, fltFront + 0.08), Vector3(0.1, fltGlass, 0.08), Stuff.RENDER, COL_FRAME)
	_words(_name(objHouse, "Fuel" if bolPetrol else "Supermarket"), trnAt, Vector3(0.0, fltHigh - 0.45, fltFront + 0.24), minf(objHouse.vc3Size.x * 0.8, 14.0), 0.75, COL_WORDS)
	_door(trnAt, fltFront + 0.02, 1.8 if bolPetrol else 3.4, COL_GLASS)


func _church_front(objHouse: RoadPlaces.House, trnAt: Transform3D) -> void:
	var vc3Half: Vector3 = objHouse.vc3Size * 0.5
	var vc3Tower: Vector3 = tower(objHouse)
	var intWindows: int = clampi(floori(objHouse.vc3Size.x / 3.6), 1, 9)
	var vc2Window: Vector2 = Vector2(1.1, clampf(objHouse.vc3Size.y * 0.62, 1.4, 5.0))
	for intFace: int in 2:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI * float(intFace)), Vector3.ZERO)
		for intWindow: int in intWindows:
			var fltX: float = ((float(intWindow) + 0.5) / float(intWindows) - 0.5) * objHouse.vc3Size.x
			_pointed(trnFace, Vector2(fltX, objHouse.vc3Size.y * 0.22), vc2Window, vc3Half.z)
	# The big window at the end without the tower, and the door at the other.
	var fltDoorEnd: float = -1.0 if vc3Tower.x <= 0.0 else 1.0
	var trnEast: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, -PI * 0.5 * fltDoorEnd), Vector3.ZERO)
	_pointed(trnEast, Vector2(0.0, objHouse.vc3Size.y * 0.25), Vector2(minf(vc3Half.z * 0.8, 3.0), objHouse.vc3Size.y * 0.85), vc3Half.x)
	var trnWest: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI * 0.5 * fltDoorEnd), Vector3.ZERO)
	var fltOut: float = vc3Half.x + (0.13 if vc3Tower != Vector3.ZERO else 0.0)
	_pointed(trnWest, Vector2(0.0, 0.0), Vector2(1.7, 3.0), fltOut)
	if not objHouse.bolMain:
		return
	# A board with the name, by the wall that looks at the road (the one nearest to it is not known: both long ones).
	for intFace: int in 2:
		var trnFace: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, PI * float(intFace)), Vector3.ZERO)
		for fltLeg: float in [-0.9, 0.9]:
			_block(trnFace, Vector3(vc3Half.x * 0.4 + fltLeg, 0.8, vc3Half.z + 1.1), Vector3(0.1, 2.6, 0.1), Stuff.WOOD, Color.BLACK)
		_block(trnFace, Vector3(vc3Half.x * 0.4, 1.55, vc3Half.z + 1.12), Vector3(2.4, 0.9, 0.08), Stuff.RENDER, COL_BLUE)
		_words(_name(objHouse, "Church"), trnFace, Vector3(vc3Half.x * 0.4, 1.55, vc3Half.z + 1.18), 2.2, 0.36, COL_WORDS)
