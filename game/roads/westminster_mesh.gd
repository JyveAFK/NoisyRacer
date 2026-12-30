class_name WestminsterMesh
extends FamousMesh
## Builds the Houses of Parliament, with the clock tower of Big Ben and the Victoria Tower, and Westminster Abbey with
## its chapter house and Saint Margaret's Church beside it. Outlines and heights are from the map data, rounded; the towers'
## are the well-known ones: 96 m, 98.5 m and, over the middle, 91 m.
##
## Drop it in: you don't; LandmarkView uses it, and with it every landmark of the classes that it extends.

const COL_HONEY: Color = Color(0.76, 0.66, 0.49)
const COL_HONEY_LIGHT: Color = Color(0.83, 0.74, 0.57)
const COL_IRON_ROOF: Color = Color(0.31, 0.34, 0.34)
const COL_ABBEY: Color = Color(0.77, 0.74, 0.67)
const COL_ABBEY_LIGHT: Color = Color(0.84, 0.82, 0.76)
const COL_DIAL: Color = Color(0.93, 0.93, 0.86)

## The storeys of Parliament's long walls.
const ARR_LONG: Array[Vector4] = [Vector4(0.8, 5.6, Style.PANELS, 4.7), Vector4(6.2, 13.0, Style.PANELS, 4.7), Vector4(13.6, 19.6, Style.PANELS, 4.7)]
## The middles of its two great towers, and half as wide as they are (m).
const VC2_CLOCK_TOWER: Vector2 = Vector2(143.4, -15.1)
const FLT_CLOCK_TOWER: float = 6.1
const VC2_VICTORIA_TOWER: Vector2 = Vector2(-125.4, -36.7)
const FLT_VICTORIA_TOWER: float = 10.2


func landmark(strKind: String, vc3At: Vector3, fltTurn: float) -> Array:
	var trnAt: Transform3D = Transform3D(Basis(Vector3.UP, fltTurn), Vector3.ZERO)
	vc3Middle = vc3At
	match ARR_KINDS.find(strKind):
		Sort.WESTMINSTER_PALACE:
			_parliament(trnAt)
		Sort.WESTMINSTER_ABBEY:
			_abbey(trnAt)
		_:
			return super.landmark(strKind, vc3At, fltTurn)
	_colTint = Color.BLACK
	return _arrays()


# ---------------------------------------------------------------- the Houses of Parliament

## Along x from the Victoria Tower (-) to the clock tower (+); +z looks at the river.
func _parliament(trnAt: Transform3D) -> void:
	# What lies between the yards, low and out of sight, then the long ranges.
	for recYards: Rect2 in [Rect2(-108.0, -36.0, 148.0, 66.0), Rect2(40.0, -15.0, 60.0, 45.0)]:
		_walls(trnAt, _corners(recYards), -FLT_FOOTING, 10.0, COL_HONEY, [], COL_IRON_ROOF)
	_range(trnAt, Rect2(-107.4, 29.0, 208.4, 10.4), 20.2, 24.4, true)
	_range(trnAt, Rect2(-34.3, 28.6, 62.5, 11.2), 24.0, 28.6, true)
	_range(trnAt, Rect2(-115.4, -46.0, 76.4, 9.4), 20.2, 24.4, true)
	_range(trnAt, Rect2(-39.4, -46.0, 28.4, 9.4), 20.2, 24.4, true)
	_range(trnAt, Rect2(-120.1, -15.0, 76.0, 15.6), 19.0, 24.4, true)
	_range(trnAt, Rect2(39.3, -15.6, 47.3, 16.8), 22.0, 28.0, true)
	_range(trnAt, Rect2(84.6, -20.0, 52.0, 14.8), 20.2, 24.4, true)
	_range(trnAt, Rect2(121.4, -14.8, 8.6, 53.8), 20.2, 24.4, false)
	_range(trnAt, Rect2(-135.3, -26.8, 8.2, 65.8), 20.2, 24.4, false)
	_range(trnAt, Rect2(77.2, -42.8, 7.0, 23.0), 20.2, 24.4, false)
	_range(trnAt, Rect2(-7.7, 14.0, 10.4, 22.8), 23.0, 27.6, false)
	_range(trnAt, Rect2(-120.0, -26.8, 13.0, 12.0), 16.0, 20.0, true)
	_range(trnAt, Rect2(-46.0, 0.0, 12.0, 30.0), 16.0, 20.0, false)
	_range(trnAt, Rect2(30.0, 0.0, 9.0, 30.0), 18.0, 24.0, false)
	for recEnd: Rect2 in [Rect2(109.8, 40.6, 12.0, 9.2), Rect2(-127.4, 41.0, 11.8, 9.0)]:
		_range(trnAt, recEnd, 22.0, 26.0, true)
	# The four towers at the river's two ends, two more in between, and one over the peers' way in.
	for vc3Tower: Vector3 in [Vector3(105.7, 45.0, 33.0), Vector3(126.0, 45.0, 33.0), Vector3(-111.5, 45.0, 33.0), Vector3(-131.7, 45.0, 33.0), Vector3(32.4, 34.6, 36.0), Vector3(-38.5, 34.6, 36.0), Vector3(-62.0, -45.6, 30.0)]:
		_square_tower(trnAt, Vector2(vc3Tower.x, vc3Tower.y), 4.6, vc3Tower.z - 5.6, vc3Tower.z)
	# The terrace on the river.
	_solid(trnAt, Vector3(-107.0, -FLT_FOOTING - 3.0, 39.0), Vector3(101.0, 0.5, 50.6), Stuff.RENDER, COL_HONEY.darkened(0.12))
	_solid(trnAt, Vector3(-107.0, 0.5, 50.1), Vector3(101.0, 1.5, 50.6), Stuff.RENDER, COL_HONEY)
	_westminster_hall(trnAt)
	_central_tower(trnAt)
	_clock_tower(trnAt)
	_victoria_tower(trnAt)


## A long range of carved walls: posts with points between its bays, a parapet, and an iron roof with its ridge along x or z.
func _range(trnAt: Transform3D, recFoot: Rect2, fltEaves: float, fltRidge: float, bolAlongX: bool) -> void:
	var arrStoreys: Array[Vector4] = []
	for vc4Storey: Vector4 in ARR_LONG:
		if vc4Storey.y < fltEaves:
			arrStoreys.append(vc4Storey)
	if fltEaves > 23.0: # One storey more in the middle of the river front.
		arrStoreys.append(Vector4(20.0, 23.4, Style.PANELS, 4.7))
	var vc2Outline: PackedVector2Array = _corners(recFoot)
	_walls(trnAt, vc2Outline, -FLT_FOOTING, fltEaves, COL_HONEY, arrStoreys, COL_IRON_ROOF)
	_band(trnAt, vc2Outline, fltEaves - 0.3, fltEaves + 0.9, 0.25, COL_HONEY_LIGHT)
	_gable(trnAt, recFoot.grow(-0.5), fltEaves + 0.4, fltRidge, bolAlongX, COL_IRON_ROOF, COL_HONEY)
	for intSide: int in 2: # Its two long sides.
		var fltLong: float = recFoot.size.x if bolAlongX else recFoot.size.y
		var fltDeep: float = (recFoot.size.y if bolAlongX else recFoot.size.x) * 0.5
		var trnSide: Transform3D = _facing(trnAt.translated_local(Vector3(recFoot.get_center().x, 0.0, recFoot.get_center().y)), PI * float(intSide) + (0.0 if bolAlongX else PI * 0.5))
		var intBays: int = maxi(roundi(fltLong / 4.7), 1)
		for intPost: int in intBays + 1:
			_pinnacle(trnSide, Vector2((float(intPost) / float(intBays) - 0.5) * fltLong, fltDeep + 0.25), 0.42, -FLT_FOOTING, fltEaves + 1.2, fltEaves + 3.6, COL_HONEY_LIGHT)


## A square tower with a turret at each corner and a steep iron roof.
func _square_tower(trnAt: Transform3D, vc2At: Vector2, fltHalf: float, fltEaves: float, fltTop: float) -> void:
	var trnTower: Transform3D = trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y))
	var recFoot: Rect2 = Rect2(-fltHalf, -fltHalf, fltHalf * 2.0, fltHalf * 2.0)
	var arrStoreys: Array[Vector4] = ARR_LONG.duplicate()
	arrStoreys.append(Vector4(20.4, fltEaves - 1.0, Style.PANELS, 4.7))
	_walls(trnTower, _corners(recFoot), -FLT_FOOTING - 3.0, fltEaves, COL_HONEY, arrStoreys, COL_IRON_ROOF)
	_band(trnTower, _corners(recFoot), fltEaves - 0.3, fltEaves + 1.0, 0.3, COL_HONEY_LIGHT)
	_hipped(trnTower, recFoot.grow(-0.6), fltEaves + 0.4, fltTop, fltHalf * 0.62, COL_IRON_ROOF)
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		_turned(trnTower.translated_local(Vector3(vc2Corner.x * fltHalf, 0.0, vc2Corner.y * fltHalf)), PackedVector2Array([Vector2(0.85, -FLT_FOOTING - 3.0), Vector2(0.8, fltEaves + 2.0), Vector2(1.0, fltEaves + 2.2), Vector2(0.75, fltEaves + 2.6), Vector2(0.08, fltEaves + 5.0)]), 8, Stuff.RENDER, COL_HONEY_LIGHT)


## The great hall of 1097, a plain long roof over low walls, its big window at one end, and Saint Stephen's porch with the
## public's way in at the other.
func _westminster_hall(trnAt: Transform3D) -> void:
	var trnHall: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, deg_to_rad(-3.0)), Vector3(43.4, 0.0, -59.1)) # (It is older than the rest, and not in line with it.)
	var recHall: Rect2 = Rect2(-36.4, -12.2, 72.8, 24.4)
	_walls(trnHall, _corners(recHall), -FLT_FOOTING, 13.6, COL_HONEY.darkened(0.06), [Vector4(7.6, 12.8, Style.GOTHIC, 6.0)])
	_gable(trnHall, recHall.grow_individual(-1.0, 0.5, -1.0, 0.5), 13.4, 28.4, true, COL_IRON_ROOF.darkened(0.1), COL_HONEY)
	for intPost: int in 7: # Its buttresses on the street, with a low range between them.
		var fltX: float = -36.4 + 12.13 * float(intPost)
		_pinnacle(trnHall, Vector2(fltX, -15.6), 0.8, -FLT_FOOTING, 13.0, 16.4, COL_HONEY_LIGHT)
		_beam(trnHall, Vector3(fltX, 11.0, -15.6), Vector3(fltX, 13.4, -12.0), 0.7, COL_HONEY)
	_walls(trnHall, _corners(Rect2(-36.4, -16.0, 72.8, 4.0)), -FLT_FOOTING, 8.6, COL_HONEY, [Vector4(1.2, 7.4, Style.PANELS, 4.0)], COL_IRON_ROOF)
	# The north end, on New Palace Yard: two square towers with the great window and the door between them.
	var trnNorth: Transform3D = _facing(trnHall, PI * 0.5)
	for fltSide: float in [-1.0, 1.0]:
		_walls(trnNorth, _corners(Rect2(8.6 * fltSide - 3.2, 35.0, 6.4, 6.0)), -FLT_FOOTING, 21.0, COL_HONEY, [Vector4(1.0, 6.0, Style.BLIND, 3.2), Vector4(7.0, 13.0, Style.GOTHIC, 3.2), Vector4(14.0, 20.0, Style.GOTHIC, 3.2)])
		_band(trnNorth, _corners(Rect2(8.6 * fltSide - 3.2, 35.0, 6.4, 6.0)), 21.0, 22.2, 0.3, COL_HONEY_LIGHT)
	_pointed(trnNorth, 3.9, 21.0, 36.3, 36.6, COL_HONEY_LIGHT)
	_tall_window(trnNorth, 0.0, 3.4, 8.0, 20.4, 36.7, COL_HONEY)
	_pointed(trnNorth, 2.2, 6.2, 36.5, 36.9, COL_DOOR)
	# The porch and the hall behind it that goes on to the middle.
	var recPorch: Rect2 = Rect2(-7.8, -78.6, 14.4, 30.0)
	_walls(trnAt, _corners(recPorch), -FLT_FOOTING, 20.0, COL_HONEY, [Vector4(0.8, 6.4, Style.PANELS, 4.8), Vector4(7.6, 19.0, Style.GOTHIC, 7.0)], COL_IRON_ROOF)
	_band(trnAt, _corners(recPorch), 20.0, 21.2, 0.3, COL_HONEY_LIGHT)
	_gable(trnAt, recPorch.grow(-0.4), 20.4, 27.6, false, COL_IRON_ROOF, COL_HONEY)
	var trnWest: Transform3D = _facing(trnAt, PI)
	_tall_window(trnWest, 0.6, 4.2, 8.2, 22.6, 78.8, COL_HONEY_LIGHT)
	_pointed(trnWest.translated_local(Vector3(0.6, 0.0, 0.0)), 2.3, 6.6, 78.6, 78.95, COL_DOOR)
	for vc2Corner: Vector2 in [Vector2(-7.8, -78.6), Vector2(6.6, -78.6), Vector2(-7.8, -48.8), Vector2(6.6, -48.8)]:
		_turned(trnAt.translated_local(Vector3(vc2Corner.x, 0.0, vc2Corner.y)), PackedVector2Array([Vector2(1.5, -FLT_FOOTING), Vector2(1.35, 24.0), Vector2(1.6, 24.4), Vector2(1.2, 25.0), Vector2(0.1, 29.6)]), 8, Stuff.RENDER, COL_HONEY_LIGHT)
	_range(trnAt, Rect2(-8.4, -50.0, 12.0, 30.0), 20.2, 27.6, false)
	_range(trnAt, Rect2(46.4, -42.8, 31.0, 9.6), 14.4, 18.0, true)


## A great pointed window of the shader's, in a wall in front (+z): from its foot to its point.
func _tall_window(trnAt: Transform3D, fltAt: float, fltHalf: float, fltFrom: float, fltTo: float, fltWall: float, colStone: Color) -> void:
	var fltBay: float = fltHalf / 0.64 # (The window is so much of its bay.)
	var fltHigh: float = (fltTo - fltFrom) / 0.9
	_painted(trnAt, Rect2(fltAt - fltBay, fltFrom - fltHigh * 0.06, fltBay * 2.0, fltHigh), fltWall, Style.GOTHIC, colStone)


## The spire over the lobby in the middle, with eight sides.
func _central_tower(trnAt: Transform3D) -> void:
	var vc2At: Vector2 = Vector2(-3.0, -7.5)
	_walls(trnAt, _eight(vc2At, 11.4), -FLT_FOOTING, 26.0, COL_HONEY, [Vector4(17.0, 25.0, Style.GOTHIC, 4.0)], COL_IRON_ROOF)
	_walls(trnAt, _eight(vc2At, 8.6), 26.0, 44.0, COL_HONEY, [Vector4(28.0, 42.0, Style.GOTHIC, 5.5)], COL_IRON_ROOF)
	_band(trnAt, _eight(vc2At, 8.6), 44.0, 45.2, 0.3, COL_HONEY_LIGHT)
	_walls(trnAt, _eight(vc2At, 5.4), 45.0, 58.0, COL_HONEY, [Vector4(46.6, 57.0, Style.GOTHIC, 3.8)], COL_IRON_ROOF)
	_turned(trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y)), PackedVector2Array([Vector2(5.7, 58.0), Vector2(4.4, 60.0), Vector2(0.35, 88.0), Vector2(0.7, 88.6), Vector2(0.08, 91.0)]), 8, Stuff.RENDER, COL_HONEY.darkened(0.08))
	for intCorner: int in 8:
		var vc2Way: Vector2 = Vector2.RIGHT.rotated(TAU * (float(intCorner) + 0.5) / 8.0)
		_pinnacle(trnAt, vc2At + vc2Way * 11.2, 0.6, 10.0, 28.6, 33.6, COL_HONEY_LIGHT)
		_pinnacle(trnAt, vc2At + vc2Way * 8.5, 0.55, 26.0, 47.0, 52.6, COL_HONEY_LIGHT)
		_pinnacle(trnAt, vc2At + vc2Way * 5.4, 0.35, 45.0, 60.0, 64.6, COL_HONEY_LIGHT)
	for vc3Shaft: Vector3 in [Vector3(-20.0, -7.4, 38.0), Vector3(48.0, -7.0, 42.0), Vector3(-81.0, -7.0, 38.0)]: # Air shafts that look like little spires.
		_walls(trnAt, _eight(Vector2(vc3Shaft.x, vc3Shaft.y), 2.3), 20.0, vc3Shaft.z - 7.0, COL_HONEY, [Vector4(vc3Shaft.z - 13.6, vc3Shaft.z - 7.6, Style.GOTHIC, 1.7)])
		_turned(trnAt.translated_local(Vector3(vc3Shaft.x, 0.0, vc3Shaft.y)), PackedVector2Array([Vector2(2.6, vc3Shaft.z - 7.0), Vector2(2.0, vc3Shaft.z - 6.0), Vector2(0.1, vc3Shaft.z)]), 8, Stuff.RENDER, COL_IRON_ROOF)


## The Elizabeth Tower, 96 m, with Big Ben in it: carved walls, a clock on each side, the belfry, and two steep roofs with a
## lantern between them.
func _clock_tower(trnAt: Transform3D) -> void:
	var trnTower: Transform3D = trnAt.translated_local(Vector3(VC2_CLOCK_TOWER.x, 0.0, VC2_CLOCK_TOWER.y))
	var fltHalf: float = FLT_CLOCK_TOWER
	var recFoot: Rect2 = Rect2(-fltHalf, -fltHalf, fltHalf * 2.0, fltHalf * 2.0)
	var arrStoreys: Array[Vector4] = [Vector4(1.0, 6.4, Style.BLIND, 4.0)]
	for intStorey: int in 5:
		arrStoreys.append(Vector4(7.4 + 8.0 * float(intStorey), 14.6 + 8.0 * float(intStorey), Style.GOTHIC, 1.45))
	_solid(trnTower, Vector3(-fltHalf - 0.7, -FLT_FOOTING, -fltHalf - 0.7), Vector3(fltHalf + 0.7, 1.4, fltHalf + 0.7), Stuff.RENDER, COL_HONEY)
	_walls(trnTower, _corners(recFoot), 1.0, 48.2, COL_HONEY, arrStoreys)
	for intBand: int in 6:
		_band(trnTower, _corners(recFoot), 6.6 + 8.0 * float(intBand), 7.2 + 8.0 * float(intBand), 0.2, COL_HONEY_LIGHT)
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		_solid(trnTower, Vector3(vc2Corner.x * (fltHalf - 0.1) - 0.8, -FLT_FOOTING, vc2Corner.y * (fltHalf - 0.1) - 0.8), Vector3(vc2Corner.x * (fltHalf - 0.1) + 0.8, 48.6, vc2Corner.y * (fltHalf - 0.1) + 0.8), Stuff.RENDER, COL_HONEY_LIGHT)
		_pinnacle(trnTower, vc2Corner * (fltHalf + 0.35), 0.55, 48.0, 63.0, 67.4, COL_HONEY_LIGHT)
	# The storey of the clock stands out over the shaft.
	var recClock: Rect2 = recFoot.grow(0.55)
	_walls(trnTower, _corners(recFoot.grow(0.3)), 48.2, 49.6, COL_HONEY_LIGHT)
	_walls(trnTower, _corners(recClock), 49.6, 60.4, COL_HONEY)
	_band(trnTower, _corners(recClock), 49.4, 50.2, 0.3, COL_HONEY_LIGHT)
	_band(trnTower, _corners(recClock), 60.0, 61.0, 0.45, COL_HONEY_LIGHT)
	for intSide: int in 4:
		var trnSide: Transform3D = _facing(trnTower, PI * 0.5 * float(intSide))
		var fltWall: float = fltHalf + 0.55
		_solid(trnSide, Vector3(-4.6, 50.6, fltWall - 0.2), Vector3(4.6, 59.8, fltWall + 0.1), Stuff.RENDER, COL_GILT.darkened(0.25))
		_solid(trnSide, Vector3(-4.35, 50.85, fltWall - 0.2), Vector3(4.35, 59.55, fltWall + 0.14), Stuff.RENDER, COL_HONEY_LIGHT)
		_dial(trnSide.translated_local(Vector3(0.0, 55.2, fltWall + 0.12)), 3.5, COL_DIAL, true)
		# Little gables with gilded points in the roof, and in the one above the lantern.
		_gable(trnSide, Rect2(-1.4, 2.6, 2.8, 3.0), 68.4, 71.6, false, COL_IRON_ROOF, COL_GILT.darkened(0.2))
	# The belfry, the lower roof, the lantern with its gallery, and the spire.
	_walls(trnTower, _corners(recFoot.grow(-0.2)), 61.0, 66.0, COL_HONEY, [Vector4(61.2, 65.6, Style.ARCHES, 1.7)])
	_band(trnTower, _corners(recFoot.grow(-0.2)), 66.0, 66.6, 0.35, COL_GILT.darkened(0.15))
	_hipped(trnTower, recFoot, 66.6, 77.0, 3.3, COL_IRON_ROOF)
	_walls(trnTower, _corners(Rect2(-2.7, -2.7, 5.4, 5.4)), 77.0, 81.4, COL_IRON_ROOF, [Vector4(77.6, 81.0, Style.ARCHES, 1.1)])
	_band(trnTower, _corners(Rect2(-2.7, -2.7, 5.4, 5.4)), 76.8, 77.4, 0.5, COL_GILT.darkened(0.1))
	_band(trnTower, _corners(Rect2(-2.7, -2.7, 5.4, 5.4)), 81.4, 82.0, 0.45, COL_GILT.darkened(0.1))
	_hipped(trnTower, Rect2(-3.0, -3.0, 6.0, 6.0), 82.0, 93.4, 2.9, COL_IRON_ROOF)
	_turned(trnTower, PackedVector2Array([Vector2(0.15, 93.0), Vector2(0.5, 93.8), Vector2(0.12, 94.4), Vector2(0.05, 96.4)]), 6, Stuff.RENDER, COL_GILT)


## The square tower over the sovereign's way in, 98.5 m, with a turret of eight sides at each corner and the flag.
func _victoria_tower(trnAt: Transform3D) -> void:
	var trnTower: Transform3D = trnAt.translated_local(Vector3(VC2_VICTORIA_TOWER.x, 0.0, VC2_VICTORIA_TOWER.y))
	var fltHalf: float = FLT_VICTORIA_TOWER
	var recFoot: Rect2 = Rect2(-fltHalf, -fltHalf, fltHalf * 2.0, fltHalf * 2.0)
	var arrStoreys: Array[Vector4] = [Vector4(17.0, 27.0, Style.PANELS, 5.6), Vector4(29.0, 39.0, Style.PANELS, 5.6), Vector4(41.0, 50.0, Style.PANELS, 5.6), Vector4(52.0, 74.0, Style.GOTHIC, 5.6), Vector4(76.0, 81.0, Style.BLIND, 5.6)]
	_walls(trnTower, _corners(recFoot), -FLT_FOOTING, 84.0, COL_HONEY, arrStoreys, COL_IRON_ROOF)
	for fltUp: float in [15.6, 27.8, 39.8, 50.8, 74.8, 82.0]:
		_band(trnTower, _corners(recFoot), fltUp, fltUp + 0.8, 0.3, COL_HONEY_LIGHT)
	for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var trnTurret: Transform3D = trnTower.translated_local(Vector3(vc2Corner.x * (fltHalf + 0.2), 0.0, vc2Corner.y * (fltHalf + 0.2)))
		_walls(trnTurret, _eight(Vector2.ZERO, 2.1), -FLT_FOOTING, 92.0, COL_HONEY_LIGHT, [Vector4(84.6, 91.0, Style.GOTHIC, 1.6)])
		_turned(trnTurret, PackedVector2Array([Vector2(2.5, 92.0), Vector2(2.4, 92.8), Vector2(1.6, 93.4), Vector2(0.9, 96.4), Vector2(0.08, 98.5)]), 8, Stuff.RENDER, COL_HONEY_LIGHT)
	for intSide: int in 4: # The great arches at its foot, and a point in the middle of each parapet.
		var trnSide: Transform3D = _facing(trnTower, PI * 0.5 * float(intSide))
		_pointed(trnSide, 5.6, 15.0, fltHalf, fltHalf + 0.2, COL_HONEY_LIGHT)
		_pointed(trnSide, 4.4, 13.4, fltHalf, fltHalf + 0.3, COL_DOOR)
		for fltX: float in [-5.0, 0.0, 5.0]:
			_pinnacle(trnSide, Vector2(fltX, fltHalf), 0.5, 80.0, 86.4, 89.0, COL_HONEY_LIGHT)
	_hipped(trnTower, recFoot.grow(-1.6), 84.0, 88.0, 6.0, COL_IRON_ROOF)
	_flagpole(trnTower, Vector2.ZERO, 87.0, 112.0)


# ---------------------------------------------------------------- the Abbey

## Its two west towers are at -x, the altar at +x; -z looks at Parliament Square.
func _abbey(trnAt: Transform3D) -> void:
	# The aisles, the choir's ring of chapels, and over them the high walls and the roof.
	var arrLow: Array[Vector4] = [Vector4(1.6, 9.6, Style.GOTHIC, 5.8), Vector4(11.0, 16.6, Style.GOTHIC, 5.8)]
	var arrHigh: Array[Vector4] = [Vector4(22.6, 31.6, Style.GOTHIC, 5.8)]
	_walls(trnAt, _corners(Rect2(-66.4, -13.4, 78.0, 26.2)), -FLT_FOOTING, 18.0, COL_ABBEY, arrLow, COL_LEAD_ROOF)
	_band(trnAt, _corners(Rect2(-66.4, -13.4, 78.0, 26.2)), 17.6, 18.8, 0.2, COL_ABBEY_LIGHT)
	for fltSide: float in [-1.0, 1.0]:
		_walls(trnAt, _corners(Rect2(-9.1, -31.9 if fltSide < 0.0 else 6.4, 27.8, 25.5)), -FLT_FOOTING, 18.0, COL_ABBEY, arrLow, COL_LEAD_ROOF)
	var vc2Ring: PackedVector2Array = PackedVector2Array([Vector2(11.0, -17.0), Vector2(25.6, -18.6), Vector2(34.6, -18.6), Vector2(41.0, -15.4), Vector2(46.4, -9.0), Vector2(46.4, 9.0), Vector2(41.0, 15.4), Vector2(34.6, 19.0), Vector2(25.6, 19.0), Vector2(11.0, 17.0)])
	_walls(trnAt, vc2Ring, -FLT_FOOTING, 14.4, COL_ABBEY, arrLow.slice(0, 1), COL_LEAD_ROOF)
	_band(trnAt, vc2Ring, 14.0, 15.2, 0.2, COL_ABBEY_LIGHT)
	_walls(trnAt, _corners(Rect2(-74.8, -6.9, 103.0, 13.3)), 14.0, 33.0, COL_ABBEY, arrHigh, COL_LEAD_ROOF)
	_walls(trnAt, _corners(Rect2(-2.0, -30.0, 13.2, 59.8)), 14.0, 33.0, COL_ABBEY, arrHigh, COL_LEAD_ROOF)
	var vc2East: PackedVector2Array = PackedVector2Array([Vector2(28.0, -6.9), Vector2(33.4, -4.6), Vector2(36.4, 0.0), Vector2(33.4, 4.6), Vector2(28.0, 6.4)])
	_walls(trnAt, vc2East, 14.0, 33.0, COL_ABBEY, arrHigh, COL_LEAD_ROOF)
	_gable(trnAt, Rect2(-74.8, -7.2, 103.0, 13.9), 33.0, 42.6, true, COL_LEAD_ROOF, COL_ABBEY)
	_gable(trnAt, Rect2(-2.3, -30.0, 13.8, 59.8), 33.0, 42.6, false, COL_LEAD_ROOF, COL_ABBEY)
	_colTint = COL_LEAD_ROOF
	for intSide: int in 4: # The roof comes round over the altar.
		var vc2A: Vector2 = vc2East[intSide]
		var vc2B: Vector2 = vc2East[intSide + 1]
		var vc3Top: Vector3 = trnAt * Vector3(28.0, 42.6, -0.25)
		_quad(trnAt * Vector3(vc2A.x, 33.0, vc2A.y), trnAt * Vector3(vc2B.x, 33.0, vc2B.y), vc3Top, vc3Top, Vector2.ZERO, Vector2(6.0, 10.0), Stuff.RENDER, false, Vector3.ZERO, trnAt.basis * Vector3(1.0, 1.0, (vc2A.y + vc2B.y) * 0.2))
	_walls(trnAt, _corners(Rect2(-2.0, -6.9, 13.2, 13.3)), 33.0, 44.6, COL_ABBEY, [Vector4(38.0, 43.4, Style.GOTHIC, 3.2)], COL_LEAD_ROOF)
	_hipped(trnAt, Rect2(-2.0, -6.9, 13.2, 13.3), 44.6, 48.6, 6.0, COL_LEAD_ROOF)
	# Flying buttresses, along the nave, the transepts and round the choir.
	for intBay: int in 9:
		for fltSide: float in [-1.0, 1.0]:
			_buttress(_facing(trnAt.translated_local(Vector3(-60.5 + 5.83 * float(intBay), 0.0, 0.0)), 0.0 if fltSide > 0.0 else PI), 15.6, 6.4)
	for fltAlong: float in [-24.2, -18.3, -12.9, 12.2, 17.6, 23.6]:
		_buttress(_facing(trnAt.translated_local(Vector3(4.6, 0.0, fltAlong)), PI * 0.5), 15.4, 6.6)
		_buttress(_facing(trnAt.translated_local(Vector3(4.6, 0.0, fltAlong)), -PI * 0.5), 15.4, 6.6)
	for fltTurn: float in [0.35, 0.95, 1.57, 2.19, 2.79]:
		_buttress(_facing(trnAt.translated_local(Vector3(26.0, 0.0, 0.0)), fltTurn), 17.6, 7.6)
	_transept_front(_facing(trnAt.translated_local(Vector3(4.6, 0.0, 0.0)), PI), 31.9)
	_transept_front(trnAt.translated_local(Vector3(4.6, 0.0, 0.0)), 31.0)
	_west_front(trnAt)
	_lady_chapel(trnAt)
	_chapter_house(trnAt)
	_saint_margaret(trnAt)


## A pier fltOut from the middle with a point on it, and two slanting arms that hold up the high wall at fltWall.
func _buttress(trnAt: Transform3D, fltOut: float, fltWall: float) -> void:
	_colTint = COL_ABBEY
	_block(trnAt, Vector3(0.0, -FLT_FOOTING, fltOut - 0.6), Vector3(0.7, FLT_FOOTING + 24.6, 1.7), Vector3(0.6, 0.0, 1.0), Stuff.RENDER)
	_pinnacle(trnAt, Vector2(0.0, fltOut - 0.4), 0.6, 24.6, 26.6, 30.6, COL_ABBEY_LIGHT)
	_beam(trnAt, Vector3(0.0, 23.6, fltOut - 0.8), Vector3(0.0, 31.0, fltWall), 0.75, COL_ABBEY_LIGHT)
	_beam(trnAt, Vector3(0.0, 18.0, fltOut - 0.8), Vector3(0.0, 24.6, fltWall), 0.7, COL_ABBEY_LIGHT)


## The end of a transept: three deep doors, a rose window under its gable, and a turret with a point on each side.
func _transept_front(trnAt: Transform3D, fltWall: float) -> void:
	_walls(trnAt, _corners(Rect2(-6.8, fltWall - 3.0, 13.6, 3.6)), -FLT_FOOTING, 33.0, COL_ABBEY)
	_gable(trnAt, Rect2(-6.8, fltWall - 3.0, 13.6, 3.6), 33.0, 43.2, false, COL_LEAD_ROOF, COL_ABBEY_LIGHT)
	var fltFront: float = fltWall + 0.6
	for vc3Door: Vector3 in [Vector3(0.0, 2.7, 9.6), Vector3(-9.2, 1.9, 7.0), Vector3(9.2, 1.9, 7.0)]: # Its middle, half its width and its height.
		var trnDoor: Transform3D = trnAt.translated_local(Vector3(vc3Door.x, 0.0, 0.0))
		_solid(trnDoor, Vector3(-vc3Door.y - 1.1, -FLT_FOOTING, fltWall - 1.0), Vector3(vc3Door.y + 1.1, vc3Door.z + 0.4, fltFront + 1.4), Stuff.RENDER, COL_ABBEY)
		_gable(trnDoor, Rect2(-vc3Door.y - 1.1, fltWall - 1.0, vc3Door.y * 2.0 + 2.2, 3.0), vc3Door.z + 0.4, vc3Door.z + 4.2, false, COL_LEAD_ROOF, COL_ABBEY_LIGHT)
		_pointed(trnDoor, vc3Door.y + 0.5, vc3Door.z, fltFront + 1.4, fltFront + 1.5, COL_ABBEY_LIGHT)
		_pointed(trnDoor, vc3Door.y - 0.4, vc3Door.z - 1.0, fltFront + 1.4, fltFront + 1.6, COL_DOOR)
	_rose(trnAt.translated_local(Vector3(0.0, 25.4, fltFront)), 5.0)
	for intLight: int in 4:
		_tall_window(trnAt, -4.5 + 3.0 * float(intLight), 1.3, 14.0, 19.6, fltFront + 0.1, COL_ABBEY)
	for fltSide: float in [-1.0, 1.0]:
		_turned(trnAt.translated_local(Vector3(8.0 * fltSide, 0.0, fltWall - 0.8)), PackedVector2Array([Vector2(1.9, -FLT_FOOTING), Vector2(1.6, 35.4), Vector2(1.9, 35.8), Vector2(1.4, 36.4), Vector2(0.1, 43.4)]), 8, Stuff.RENDER, COL_ABBEY_LIGHT)


## A round window: a dark wheel with spokes of stone.
func _rose(trnAt: Transform3D, fltWide: float) -> void:
	for vc3Ring: Vector3 in [Vector3(1.1, 0.1, 0.0), Vector3(1.0, 0.16, 1.0), Vector3(0.3, 0.24, 0.0), Vector3(0.2, 0.3, 1.0)]: # How wide, how far out, and whether it is glass.
		_colTint = COL_DOOR.lightened(0.08) if vc3Ring.z > 0.5 else COL_ABBEY_LIGHT
		for intPart: int in 16:
			var vc2A: Vector2 = Vector2.UP.rotated(TAU * float(intPart) / 16.0) * fltWide * vc3Ring.x
			var vc2B: Vector2 = Vector2.UP.rotated(TAU * float(intPart + 1) / 16.0) * fltWide * vc3Ring.x
			var vc3Hub: Vector3 = trnAt * Vector3(0.0, 0.0, vc3Ring.y)
			_quad(vc3Hub, trnAt * Vector3(vc2A.x, vc2A.y, vc3Ring.y), trnAt * Vector3(vc2B.x, vc2B.y, vc3Ring.y), vc3Hub, Vector2.ZERO, Vector2.ONE, Stuff.RENDER, false, Vector3.ZERO, trnAt.basis.z)
	for intSpoke: int in 16:
		_solid(trnAt * Transform3D(Basis(Vector3.BACK, TAU * float(intSpoke) / 16.0), Vector3.ZERO), Vector3(-0.1, fltWide * 0.28, 0.0), Vector3(0.1, fltWide, 0.24), Stuff.RENDER, COL_ABBEY_LIGHT)


## The two towers of 1745, 68 m, with the great west window and the door between them.
func _west_front(trnAt: Transform3D) -> void:
	var trnWest: Transform3D = _facing(trnAt, -PI * 0.5) # (+z of this one looks west, and +x north to south.)
	for fltSide: float in [-1.0, 1.0]:
		var vc2At: Vector2 = Vector2(-71.6, -10.5 if fltSide < 0.0 else 9.8)
		var trnTower: Transform3D = trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y))
		var recFoot: Rect2 = Rect2(-4.4, -4.4, 8.8, 8.8)
		_walls(trnTower, _corners(recFoot), -FLT_FOOTING, 61.0, COL_ABBEY_LIGHT, [Vector4(1.6, 10.0, Style.BLIND, 7.0), Vector4(11.6, 19.6, Style.GOTHIC, 7.0), Vector4(21.6, 32.0, Style.GOTHIC, 7.0), Vector4(34.4, 40.0, Style.BLIND, 7.0), Vector4(43.0, 58.6, Style.GOTHIC, 7.0)])
		for fltUp: float in [10.4, 20.2, 33.0, 41.0, 60.2]:
			_band(trnTower, _corners(recFoot), fltUp, fltUp + 0.7, 0.5, COL_ABBEY_LIGHT)
		_band(trnTower, _corners(recFoot), 60.9, 62.4, 0.2, COL_ABBEY_LIGHT)
		for vc2Corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
			_solid(trnTower, Vector3(vc2Corner.x * 4.6 - 0.9, -FLT_FOOTING, vc2Corner.y * 4.6 - 0.9), Vector3(vc2Corner.x * 4.6 + 0.9, 61.0, vc2Corner.y * 4.6 + 0.9), Stuff.RENDER, COL_ABBEY_LIGHT)
			_pinnacle(trnTower, vc2Corner * 4.6, 0.85, 61.0, 63.6, 68.6, COL_ABBEY_LIGHT)
	_walls(trnAt, _corners(Rect2(-76.6, -5.8, 4.0, 10.9)), -FLT_FOOTING, 34.4, COL_ABBEY_LIGHT)
	_gable(trnAt, Rect2(-76.6, -5.8, 4.0, 10.9), 34.4, 42.4, true, COL_LEAD_ROOF, COL_ABBEY_LIGHT)
	_tall_window(trnWest, -0.35, 4.6, 13.6, 33.0, 76.7, COL_ABBEY)
	_solid(trnWest, Vector3(-5.4, -FLT_FOOTING, 75.0), Vector3(4.7, 11.8, 79.6), Stuff.RENDER, COL_ABBEY)
	_pointed(trnWest.translated_local(Vector3(-0.35, 0.0, 0.0)), 3.4, 10.4, 79.6, 79.7, COL_ABBEY_LIGHT)
	_pointed(trnWest.translated_local(Vector3(-0.35, 0.0, 0.0)), 2.3, 8.2, 79.6, 79.8, COL_DOOR)


## Henry VII's chapel at the east end, 1519: walls nearly all of glass, turrets with domes round it, and arms over the aisles.
func _lady_chapel(trnAt: Transform3D) -> void:
	var vc2Low: PackedVector2Array = PackedVector2Array([Vector2(44.0, -11.6), Vector2(70.0, -11.4), Vector2(77.4, -7.4), Vector2(79.6, 0.0), Vector2(77.4, 7.0), Vector2(70.0, 11.0), Vector2(44.0, 11.6)])
	var vc2High: PackedVector2Array = PackedVector2Array([Vector2(44.0, -6.6), Vector2(69.0, -6.6), Vector2(74.0, -3.6), Vector2(75.6, 0.0), Vector2(74.0, 3.4), Vector2(69.0, 6.2), Vector2(44.0, 6.2)])
	_walls(trnAt, vc2Low, -FLT_FOOTING, 12.4, COL_ABBEY_LIGHT, [Vector4(1.4, 11.4, Style.PANELS, 3.8)], COL_LEAD_ROOF)
	_band(trnAt, vc2Low, 12.0, 13.4, 0.2, COL_ABBEY_LIGHT)
	_walls(trnAt, vc2High, 12.0, 24.6, COL_ABBEY_LIGHT, [Vector4(14.4, 23.6, Style.PANELS, 3.8)], COL_LEAD_ROOF)
	_band(trnAt, vc2High, 24.4, 25.8, 0.2, COL_ABBEY_LIGHT)
	_gable(trnAt, Rect2(44.0, -5.6, 25.0, 11.0), 24.8, 27.6, true, COL_LEAD_ROOF, COL_ABBEY)
	var vc2Turrets: PackedVector2Array = PackedVector2Array([Vector2(77.6, -7.8), Vector2(80.0, 0.0), Vector2(77.6, 7.4), Vector2(70.4, -11.8), Vector2(70.4, 11.4)])
	for intTurret: int in 5:
		vc2Turrets.append(Vector2(46.6 + 5.8 * float(intTurret), -12.0))
		vc2Turrets.append(Vector2(46.6 + 5.8 * float(intTurret), 11.9))
	for vc2At: Vector2 in vc2Turrets:
		_turned(trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y)), PackedVector2Array([Vector2(1.15, -FLT_FOOTING), Vector2(1.0, 16.6), Vector2(1.2, 16.9), Vector2(1.15, 18.0), Vector2(0.6, 19.2), Vector2(0.06, 20.6)]), 8, Stuff.RENDER, COL_ABBEY_LIGHT)
		var vc2In: Vector2 = Vector2(minf(vc2At.x, 72.0), clampf(vc2At.y, -6.2, 5.9))
		_beam(trnAt, Vector3(vc2At.x, 15.0, vc2At.y), Vector3(vc2In.x, 21.6, vc2In.y), 0.45, COL_ABBEY_LIGHT)


## The eight-sided house where the monks met, 1250, with its steep roof and arms round it.
func _chapter_house(trnAt: Transform3D) -> void:
	var vc2At: Vector2 = Vector2(26.0, 40.2)
	_walls(trnAt, _eight(vc2At, 10.6), -FLT_FOOTING, 19.4, COL_ABBEY, [Vector4(5.6, 17.8, Style.GOTHIC, 7.6)], COL_LEAD_ROOF)
	_band(trnAt, _eight(vc2At, 10.6), 19.2, 20.4, 0.25, COL_ABBEY_LIGHT)
	_turned(trnAt.translated_local(Vector3(vc2At.x, 0.0, vc2At.y)), PackedVector2Array([Vector2(10.0, 20.0), Vector2(0.2, 36.6)]), 8, Stuff.RENDER, COL_LEAD_ROOF)
	for intCorner: int in 8:
		var vc2Way: Vector2 = Vector2.RIGHT.rotated(TAU * (float(intCorner) + 0.5) / 8.0)
		_pinnacle(trnAt, vc2At + vc2Way * 10.8, 0.7, -FLT_FOOTING, 21.6, 25.0, COL_ABBEY_LIGHT)


## The church beside it, with a square tower.
func _saint_margaret(trnAt: Transform3D) -> void:
	var trnChurch: Transform3D = trnAt * Transform3D(Basis(Vector3.UP, deg_to_rad(5.4)), Vector3(42.4, 0.0, -57.5)) # (Not quite in line with the Abbey.)
	var colStone: Color = COL_ABBEY_LIGHT
	_walls(trnChurch, _corners(Rect2(-21.0, -10.6, 42.0, 21.2)), -FLT_FOOTING, 9.6, colStone, [Vector4(1.6, 8.4, Style.PANELS, 4.6)], COL_LEAD_ROOF)
	_band(trnChurch, _corners(Rect2(-21.0, -10.6, 42.0, 21.2)), 9.6, 10.6, 0.2, colStone)
	_walls(trnChurch, _corners(Rect2(-21.0, -4.6, 43.6, 9.2)), 9.0, 15.0, colStone, [Vector4(11.0, 14.4, Style.PANELS, 4.6)], COL_LEAD_ROOF)
	_band(trnChurch, _corners(Rect2(-21.0, -4.6, 43.6, 9.2)), 15.0, 16.0, 0.2, colStone)
	var recTower: Rect2 = Rect2(-24.8, -15.4, 8.2, 8.2)
	_walls(trnChurch, _corners(recTower), -FLT_FOOTING, 26.6, colStone, [Vector4(2.0, 9.0, Style.BLIND, 6.0), Vector4(10.0, 16.0, Style.GOTHIC, 6.0), Vector4(18.0, 25.4, Style.GOTHIC, 6.0)])
	_band(trnChurch, _corners(recTower), 26.4, 27.8, 0.25, colStone)
	for vc2Corner: Vector2 in _corners(recTower):
		_pinnacle(trnChurch, vc2Corner, 0.7, -FLT_FOOTING, 28.6, 32.4, colStone)
	_dial(_facing(trnChurch.translated_local(Vector3(-20.7, 0.0, 0.0)), PI).translated_local(Vector3(0.0, 17.0, 15.5)), 1.1, Color(0.12, 0.2, 0.42), false)
