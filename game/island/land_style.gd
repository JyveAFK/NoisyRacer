class_name LandStyle
extends RefCounted
## What kind of land a seed makes: a British island, a round lake with an island in it, or a long lake in a valley. The style is part
## of the seed, a whole number, so that everything filed by seed (saved maps, names, lap times, ghosts, friends riding live)
## keeps them apart by itself: seed 12 is an island, 1,000,012 the round lake number 12 and 2,000,012 the long one.
## The player only ever sees the number and the style.
##
## Drop it in: call the static functions. IslandBuilder.settings_for() gives the land itself.

enum Style { ISLAND, ROUND_LAKE, LONG_LAKE }
const ARR_NAMES: Array[String] = ["British island", "Round lake", "Long lake"]
## For the button that picks it.
const ARR_ABOUT: Array[String] = ["Moorland, a mountain and a bay town", "Shore roads, hills and an island to ride to", "A deep valley with two ways across"]
## Never change this: every lake would be another one.
const INT_EACH: int = 1000000
## The highest number the player can pick, in any style, and the highest seed there is.
const INT_MOST_NUMBER: int = INT_EACH - 1
const INT_MOST_SEED: int = INT_EACH * 3 - 1


static func style_of(intSeed: int) -> Style:
	return clampi(floori(float(intSeed) / float(INT_EACH)), 0, Style.size() - 1) as Style


## The number the player picked.
static func number_of(intSeed: int) -> int:
	return intSeed - int(style_of(intSeed)) * INT_EACH


static func seed_for(enmStyle: Style, intNumber: int) -> int:
	return int(enmStyle) * INT_EACH + clampi(intNumber, 1, INT_MOST_NUMBER)


## Is it a seed at all? (There is no number 0 in any style.)
static func is_seed(intSeed: int) -> bool:
	return intSeed > 0 and intSeed <= INT_MOST_SEED and number_of(intSeed) > 0


static func is_lake(intSeed: int) -> bool:
	return style_of(intSeed) != Style.ISLAND


static func name_of(intSeed: int) -> String:
	return ARR_NAMES[style_of(intSeed)]


## Such as "seed 12, Round lake".
static func text_of(intSeed: int) -> String:
	return "seed %d, %s" % [number_of(intSeed), name_of(intSeed)]
