class_name CityLook
extends RefCounted
## The look of a big city, for map files that ask for it: a Japanese one by the water ("look": "tokyo"), or a town by the
## Mediterranean ("riviera"), with plaster in warm colours, awnings over its shops and tiled roofs, or the middle of a
## British one ("london"), with plain fronts of stone, stucco and brick, and the roads, signs and markings of every other
## British map. It says what their buildings and signs look like, and which of the three is on. CityMesh builds
## the towers, CityWorks the expressways and the big bridge; the roads' own classes ask bolOn for the Japanese white
## lines, stop writing, mast arms and so on.
##
## Drop it in: RoadNet.fetch() calls use() before anything is built. All words are everyday ones or made up: no real
## brands. They are in city_signs.png, which tools/make_city_signs.py draws.

## Is the land being shown the Japanese city, the Mediterranean town, the British city, or any of them?
static var bolOn: bool = false
static var bolRiviera: bool = false
static var bolBritish: bool = false
static var bolCity: bool = false
## Where the crossing is that people walk over from corner to corner too (x, z), if there is one.
static var vc2Scramble: Vector2 = Vector2.INF

const STR_LOOK: String = "tokyo"
const STR_RIVIERA: String = "riviera"
const STR_BRITISH: String = "london"
const STR_SIGNS: String = "res://game/roads/city_signs.png"

## How a sign is shown. The whole part of UV.x says it: see "SIGN" in road_side.gdshader.
enum Sign { PANEL, NEON, PALE, ROAD, SCREEN }

## Upright signs in the picture, the last of which is the writing on the roads, and lying ones, of which the last twelve
## are for the road signs.
const INT_UPRIGHT: int = 31
const INT_LYING: int = 20
const INT_STOP: int = 31
const DIC_PLACES: Dictionary[String, int] = {"Daiba": 24, "Ariake": 25, "Toyosu": 26, "Harumi": 27, "Shinonome": 28, "Seaside Park": 29, "Market": 30, "Omotesando": 20, "Harajuku": 21, "Ebisu": 22, "Daikanyama": 23, "Shibuya": 31}

## Wide pavements, with a rail near the kerb (m from the tarmac's edge).
const FLT_PATH: float = 3.2
const FLT_RAIL: float = 1.0
## Where the lamps of the British city stand (m from the tarmac's edge).
const FLT_LAMPS: float = 0.6
## Trees of the map stay this far from the middle of a road (m).
const FLT_TREES: float = 5.6
## A zebra crossing before traffic lights: how long its bars are, how wide each and the gap to the next, and from its middle
## back to the stop line (m).
const FLT_ZEBRA: float = 4.0
const FLT_ZEBRA_BAR: float = 0.45
const FLT_ZEBRA_STOP: float = 3.6
## How wide the ways from corner to corner of the famous crossing are (m), and how near to it buildings have a great screen.
const FLT_SCRAMBLE: float = 5.0
const FLT_SCREENS: float = 110.0
const VC2_SCREEN: Vector2 = Vector2(24.0, 14.0) # The biggest one.
## Speed limit signs are this far apart (m), and say this (km/h).
const FLT_LIMITS: float = 600.0
const STR_LIMIT: String = "50"
const COL_ROAD_BLUE: Color = Color(0.03, 0.2, 0.62)

## How high a storey is taken to be (m); road_side.gdshader has it too.
const FLT_STOREY: float = 3.6
## Walls this near the middle of a road have shops and signs (m).
const FLT_SHOWN: float = 34.0
## Buildings from this height on have red lights for aircraft (m).
const FLT_LIT: float = 60.0

const ARR_TOWERS: Array[Color] = [Color(0.72, 0.74, 0.76), Color(0.5, 0.54, 0.58), Color(0.82, 0.8, 0.75), Color(0.36, 0.4, 0.45), Color(0.62, 0.55, 0.47), Color(0.78, 0.82, 0.85), Color(0.44, 0.38, 0.35), Color(0.68, 0.68, 0.66)]
const ARR_FLATS: Array[Color] = [Color(0.86, 0.84, 0.79), Color(0.78, 0.72, 0.64), Color(0.7, 0.7, 0.7), Color(0.9, 0.89, 0.87), Color(0.66, 0.55, 0.46), Color(0.8, 0.8, 0.78)]
const ARR_HALLS: Array[Color] = [Color(0.76, 0.78, 0.8), Color(0.62, 0.67, 0.72), Color(0.84, 0.83, 0.8), Color(0.55, 0.6, 0.62)]
const ARR_NEON: Array[Color] = [Color(1.0, 0.22, 0.45), Color(0.2, 0.85, 1.0), Color(1.0, 0.75, 0.15), Color(0.35, 1.0, 0.5), Color(0.85, 0.4, 1.0), Color(1.0, 0.4, 0.12), Color(0.95, 0.95, 1.0)]
const ARR_PANELS: Array[Color] = [Color(0.8, 0.1, 0.12), Color(0.08, 0.25, 0.62), Color(0.05, 0.45, 0.28), Color(0.92, 0.55, 0.05), Color(0.5, 0.1, 0.42), Color(0.1, 0.1, 0.12), Color(0.02, 0.5, 0.62)]
## The same by the Mediterranean: cream, ochre, salmon, white, and red tiles. A house and a block of flats have the same walls.
const ARR_PLASTER: Array[Color] = [Color(0.93, 0.87, 0.72), Color(0.9, 0.74, 0.5), Color(0.9, 0.66, 0.53), Color(0.94, 0.92, 0.87), Color(0.95, 0.88, 0.62), Color(0.86, 0.78, 0.68), Color(0.93, 0.79, 0.7), Color(0.88, 0.84, 0.76)]
const ARR_TILES: Array[Color] = [Color(0.68, 0.33, 0.2), Color(0.62, 0.3, 0.19), Color(0.72, 0.4, 0.26), Color(0.6, 0.35, 0.24)]
const ARR_AWNINGS: Array[Color] = [Color(0.7, 0.12, 0.12), Color(0.1, 0.3, 0.2), Color(0.88, 0.85, 0.76), Color(0.1, 0.2, 0.42), Color(0.85, 0.55, 0.12)]
## The same in the British city: Portland stone, stucco, sandstone, and red, brown and yellow brick. A "tower" in
## the map file that is higher than FLT_BRITISH_HIGH (m) is of glass, as in the other city.
const ARR_BRITISH: Array[Color] = [Color(0.8, 0.78, 0.72), Color(0.86, 0.83, 0.75), Color(0.74, 0.71, 0.64), Color(0.58, 0.33, 0.26), Color(0.66, 0.56, 0.42), Color(0.78, 0.76, 0.71), Color(0.5, 0.36, 0.29), Color(0.72, 0.65, 0.54)]
const FLT_BRITISH_HIGH: float = 34.0
## One window of theirs for about so many metres; road_side.gdshader has it too.
const FLT_SASH: float = 2.8
## What a flat roof looks like: gravel and tar, or pale tiles.
const COL_FLAT_TOP: Color = Color(0.42, 0.43, 0.43)
const COL_TERRACE: Color = Color(0.62, 0.52, 0.43)
## A lamp that blinks for aircraft: the shader knows it by this very colour.
const COL_AIRCRAFT: Color = Color(1.0, 0.0, 0.0)


static func use(resLand: IslandSettings) -> void:
	var strLook: String = (resLand as PlaceSettings).objPlace.strLook if resLand is PlaceSettings else ""
	bolOn = strLook == STR_LOOK
	bolRiviera = strLook == STR_RIVIERA
	bolBritish = strLook == STR_BRITISH
	bolCity = bolOn or bolRiviera or bolBritish
	vc2Scramble = Vector2.INF


static func flat_top() -> Color:
	return COL_TERRACE if bolRiviera else COL_FLAT_TOP


## Where a sign's writing is in the picture: from its lower left corner, as UV wants it, and how big (its height is less than 0).
static func upright(intCell: int) -> Rect2:
	@warning_ignore("integer_division") # 16 in a row: rounding down is meant.
	return Rect2(float(intCell % 16) / 16.0, float(intCell / 16 + 1) * 0.25, 1.0 / 16.0, -0.25)


static func lying(intCell: int) -> Rect2:
	@warning_ignore("integer_division") # 4 in a row: rounding down is meant.
	return Rect2(float(intCell % 4) * 0.25, 0.5 + float(intCell / 4 + 1) / 16.0, 0.25, -1.0 / 16.0)


## Is this place at the famous crossing, where the great screens are?
static func has_screens(vc3At: Vector3) -> bool:
	return vc2Scramble.is_finite() and vc2Scramble.distance_to(Vector2(vc3At.x, vc3At.z)) < FLT_SCREENS


## The colours of a tower, block of flats or hall. Each has a shade of its own, which its windows go by too.
static func wall(intKind: RealHouses.Kind, intDice: int) -> Color:
	var arrFrom: Array[Color] = ARR_TOWERS
	if intKind == RealHouses.Kind.APARTMENTS:
		arrFrom = ARR_FLATS
	elif intKind == RealHouses.Kind.HALL:
		arrFrom = ARR_HALLS
	if bolRiviera:
		arrFrom = ARR_PLASTER
	elif bolBritish and intKind != RealHouses.Kind.TOWER:
		arrFrom = ARR_BRITISH
	var colWall: Color = arrFrom[intDice % arrFrom.size()]
	return Color8(colWall.r8 - ((intDice >> 3) & 15), colWall.g8 - ((intDice >> 7) & 15), colWall.b8 - ((intDice >> 11) & 15))
