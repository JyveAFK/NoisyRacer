class_name IslandBuilder
extends RefCounted
## Makes the land and roads of an island without loading it, for a look at it first: a menu then has its picture and routes
## (MapInfo), and riding on it later starts from the saved files. Takes about as long as loading that island for the first time,
## but on other threads, so the menu goes on; one that is saved already takes a moment.
##
## Drop it in: IslandBuilder.start(seed), then ask is_done() or progress() every frame, or `await objBuilder.finish()`. Only one works at a time;
## it goes on until it is done even if nobody waits for it.

static var _objNow: IslandBuilder = null

var intSeed: int = 0
## What is known of it at the end; empty until then.
var dicInfo: Dictionary = {}
## Set it if the island is not wanted after all: its files go as soon as they are there.
var bolDrop: bool = false

var _fltLand: float = 0.0
var _bolDone: bool = false


## The builder of this island, or null while another one is still being made.
static func start(intWanted: int) -> IslandBuilder:
	if _objNow != null:
		if _objNow.intSeed == intWanted:
			_objNow.bolDrop = false
			return _objNow
		return null
	_objNow = IslandBuilder.new() # (Kept here, so that it lives as long as its threads work.)
	_objNow.intSeed = intWanted
	_objNow._work()
	return _objNow


## The one at work, or null.
static func at_work() -> IslandBuilder:
	return _objNow


func is_done() -> bool:
	return _bolDone


## 0 to 1. The land is most of it.
func progress() -> float:
	return 1.0 if _bolDone else _fltLand * 0.8


func finish() -> Dictionary:
	while not _bolDone:
		await (Engine.get_main_loop() as SceneTree).process_frame
	return dicInfo


func _work() -> void:
	var resIsland: IslandSettings = settings_for(intSeed)
	resIsland.bolLookOnly = true
	resIsland.map_progress.connect(func(fltDone: float) -> void: _fltLand = fltDone)
	await resIsland.prepare()
	dicInfo = await MapInfo.make_island(resIsland)
	if bolDrop:
		IslandList.remove(intSeed)
	else:
		PlaceMap.keep(true)
	_bolDone = true
	_objNow = null


## A copy of the island in the project, with this seed.
static func settings_for(intWanted: int) -> IslandSettings:
	var resIsland: IslandSettings = (load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings
	return for_seed(resIsland, intWanted)


## The land this seed makes (LandStyle), with the settings of the island given, which is changed if it stays an island.
static func for_seed(resIsland: IslandSettings, intWanted: int) -> IslandSettings:
	if LandStyle.is_lake(intWanted):
		return LakeSettings.make(resIsland, intWanted)
	resIsland.seed = intWanted
	return resIsland


## Whether its land is saved, so that it is there in a moment.
static func is_made(intWanted: int) -> bool:
	return IslandMap.is_saved(settings_for(intWanted))


## Whether start() would give a builder that is done in a moment.
static func can_look(intWanted: int) -> bool:
	return (_objNow == null or _objNow.intSeed == intWanted) and is_made(intWanted)
