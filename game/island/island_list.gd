class_name IslandList
extends RefCounted
## The islands to choose from: those the player gave a name, and those that are still saved from an earlier ride. An island is
## only its seed number, so nothing is lost if its files are deleted: it is made again when it is chosen.
##
## Drop it in: call the static functions. BuildMenu names one, MapsMenu lists them, and IslandMap.tidy() leaves the named ones alone.

const INT_LONGEST_NAME: int = 40

## Seed -> name. (A check may use another file.)
static var strFile: String = "user://islands.cfg"


static func _names() -> ConfigFile:
	var cfgNames: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(strFile):
		cfgNames.load(strFile)
	return cfgNames


static func is_named(intSeed: int) -> bool:
	return _names().has_section_key("names", str(intSeed))


static func title_of(intSeed: int) -> String:
	var varName: Variant = _names().get_value("names", str(intSeed), "")
	# ("Island 5" is what one without a name was saved as before they had names of their own.)
	return varName if varName is String and not (varName as String).is_empty() and varName != "Island %d" % intSeed else IslandNames.of(intSeed)


## Gives an island a name, so that it stays in the list. An empty one gives it the one from its seed.
static func keep(intSeed: int, strName: String) -> void:
	var strClean: String = strName.strip_escapes().strip_edges().left(INT_LONGEST_NAME)
	var cfgNames: ConfigFile = _names()
	cfgNames.set_value("names", str(intSeed), strClean if not strClean.is_empty() else IslandNames.of(intSeed))
	cfgNames.save(strFile)
	PlaceMap.keep(true)


## All there are, by number. The first and the one in the settings are always there.
static func seeds() -> Array[int]:
	var arrSeeds: Array[int] = [GameSettings.INT_FIRST_SEED]
	var arrFound: Array[String] = []
	var cfgNames: ConfigFile = _names()
	if cfgNames.has_section("names"):
		arrFound.append_array(cfgNames.get_section_keys("names"))
	if DirAccess.dir_exists_absolute(IslandMap.STR_FOLDER):
		for strMap: String in DirAccess.get_files_at(IslandMap.STR_FOLDER):
			if strMap.begins_with("island_") and strMap.ends_with(".map"):
				arrFound.append(strMap.trim_prefix("island_").trim_suffix(".map"))
	arrFound.append(str(GameSettings.intSeed))
	if IslandBuilder.at_work() != null and IslandBuilder.at_work().bolDrop: # (On its way out.)
		arrFound.erase(str(IslandBuilder.at_work().intSeed))
	for strSeed: String in arrFound:
		if strSeed.is_valid_int() and int(strSeed) >= GameSettings.INT_FIRST_SEED and int(strSeed) <= GameSettings.INT_MOST_SEED and int(strSeed) not in arrSeeds:
			arrSeeds.append(int(strSeed))
	arrSeeds.sort()
	return arrSeeds


## Its name, its files and what was known of it. Lap times and ghosts stay: they count again if it is made again.
static func remove(intSeed: int) -> void:
	var cfgNames: ConfigFile = _names()
	if cfgNames.has_section_key("names", str(intSeed)):
		cfgNames.erase_section_key("names", str(intSeed))
		cfgNames.save(strFile)
	for strPath: String in [IslandMap.path_for(intSeed), RoadNet.path_for(intSeed)]:
		if FileAccess.file_exists(strPath):
			DirAccess.remove_absolute(strPath)
	MapInfo.forget_island(intSeed)
	PlaceMap.keep()
