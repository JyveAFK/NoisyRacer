class_name IslandMap
extends RefCounted
## The whole island as a grid of ground heights, one every FLT_STEP metres. Working it out takes a
## while, so it is kept in user://maps and loaded from there the next time.
##
## Drop it in: you don't; IslandSettings.prepare() calls fetch() and keeps what it returns.
##
## A height is stored as a whole number: FLT_LOWEST plus that many times FLT_UNIT, in metres.
## The saved file holds a mark, IslandSettings.map_key(), a checksum and the heights, compressed.
## With any other key (another seed, other settings, a newer INT_VERSION), or if it is damaged, the
## file is ignored and written again.

signal progress(fltDone: float)

const STR_FOLDER: String = "user://maps"
const INT_MARK: int = 0x4E524D31 # "NRM1"
const FLT_STEP: float = 12.0
const INT_KEEP: int = 6
const FLT_HALF_X: float = 14400.0
const FLT_HALF_Z: float = 26640.0
const INT_WIDE: int = 2401 # Points across (x), both edges included.
const INT_LONG: int = 4441 # Points along (z).
const FLT_LOWEST: float = -100.0
const FLT_UNIT: float = 1.0 / 64.0
const INT_ROWS_PER_JOB: int = 32

var bolWasSaved: bool = false

var _mtxLock: Mutex = Mutex.new()
var _dicBands: Dictionary = {} # Job number -> PackedInt32Array, its rows.


## What the grid looks like, as part of the key.
static func layout() -> Array:
	return [FLT_STEP, FLT_HALF_X, FLT_HALF_Z, INT_WIDE, INT_LONG, FLT_LOWEST, FLT_UNIT]


static func path_for(intSeed: int) -> String:
	return STR_FOLDER.path_join("island_%d.map" % intSeed)


## Keeps the saved islands of the INT_KEEP seeds made last, about 10 MB each, and deletes older ones: they
## are made again if that seed is ever chosen. Never this seed's, one the player gave a name
## (IslandList), nor any other file.
static func tidy(intSeed: int, strFolder: String = STR_FOLDER) -> void:
	var dicUsed: Dictionary = {} # Seed -> when its newest file was saved.
	for strFile: String in DirAccess.get_files_at(strFolder):
		var strSeed: String = strFile.trim_prefix("island_").trim_prefix("roads_").trim_suffix(".map")
		if strSeed.is_valid_int() and strFile in ["island_%s.map" % strSeed, "roads_%s.map" % strSeed] and int(strSeed) != intSeed and not IslandList.is_named(int(strSeed)):
			dicUsed[strSeed] = maxi(int(dicUsed.get(strSeed, 0)), FileAccess.get_modified_time(strFolder.path_join(strFile)))
	var arrSeeds: Array = dicUsed.keys()
	arrSeeds.sort_custom(func(strA: String, strB: String) -> bool: return int(dicUsed[strA]) > int(dicUsed[strB]))
	for strSeed: String in arrSeeds.slice(INT_KEEP - 1):
		for strKind: String in ["island", "roads"]:
			var strPath: String = strFolder.path_join("%s_%s.map" % [strKind, strSeed])
			if FileAccess.file_exists(strPath):
				DirAccess.remove_absolute(strPath)


## Whether a saved map fits these settings, without reading all of it.
static func is_saved(resSettings: IslandSettings) -> bool:
	var objFile: FileAccess = FileAccess.open(path_for(resSettings.seed), FileAccess.READ) if FileAccess.file_exists(path_for(resSettings.seed)) else null
	return objFile != null and objFile.get_length() >= 24 and objFile.get_32() == INT_MARK and objFile.get_64() == resSettings.map_key()


## The map for these settings: the saved one if it fits, else a new one, saved if bolSave is on.
func fetch(resSettings: IslandSettings, bolSave: bool) -> PackedInt32Array:
	var intKey: int = resSettings.map_key()
	var strPath: String = path_for(resSettings.seed)
	var intStart: int = Time.get_ticks_msec()
	if bolSave:
		var intSaved: PackedInt32Array = _load(strPath, intKey)
		if not intSaved.is_empty():
			bolWasSaved = true
			print("[IslandMap] loaded %s in %d ms" % [strPath, Time.get_ticks_msec() - intStart])
			progress.emit(1.0)
			return intSaved
	var intHeights: PackedInt32Array = await _make(resSettings)
	print("[IslandMap] made the island for seed %d in %d ms" % [resSettings.seed, Time.get_ticks_msec() - intStart])
	if bolSave:
		_save(strPath, intKey, intHeights)
	return intHeights


func _make(resSettings: IslandSettings) -> PackedInt32Array:
	var intJobs: int = ceili(float(INT_LONG) / float(INT_ROWS_PER_JOB))
	_dicBands.clear()
	var intGroup: int = WorkerThreadPool.add_group_task(_make_band.bind(resSettings), intJobs, -1, false, "Island map")
	var ndeTree: SceneTree = Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_group_task_completed(intGroup):
		progress.emit(float(WorkerThreadPool.get_group_processed_element_count(intGroup)) / float(intJobs))
		await ndeTree.process_frame
	WorkerThreadPool.wait_for_group_task_completion(intGroup)
	progress.emit(1.0)
	var intHeights: PackedInt32Array = PackedInt32Array()
	for intJob: int in intJobs:
		intHeights.append_array(_dicBands[intJob])
	_dicBands.clear()
	return intHeights


## Runs on a worker thread: some rows of the map.
func _make_band(intJob: int, resSettings: IslandSettings) -> void:
	var resOwn: IslandSettings = resSettings.thread_copy() as IslandSettings # Threads sharing one are slow.
	var intFrom: int = intJob * INT_ROWS_PER_JOB
	var intTo: int = mini(intFrom + INT_ROWS_PER_JOB, INT_LONG)
	var intRows: PackedInt32Array = PackedInt32Array()
	intRows.resize((intTo - intFrom) * INT_WIDE)
	var intAt: int = 0
	for intV: int in range(intFrom, intTo):
		var fltZ: float = float(intV) * FLT_STEP - FLT_HALF_Z
		for intU: int in INT_WIDE:
			var fltH: float = resOwn.shape_height(float(intU) * FLT_STEP - FLT_HALF_X, fltZ)
			intRows[intAt] = maxi(roundi((fltH - FLT_LOWEST) / FLT_UNIT), 0)
			intAt += 1
	_mtxLock.lock()
	_dicBands[intJob] = intRows
	_mtxLock.unlock()


## The saved heights, or an empty array when there are none for this key.
static func _load(strPath: String, intKey: int) -> PackedInt32Array:
	var intNone: PackedInt32Array = PackedInt32Array()
	if not FileAccess.file_exists(strPath):
		return intNone
	var objFile: FileAccess = FileAccess.open(strPath, FileAccess.READ)
	if objFile == null or objFile.get_length() < 24:
		return intNone
	if objFile.get_32() != INT_MARK or objFile.get_64() != intKey:
		print("[IslandMap] %s is for other settings or an older version: making it again" % strPath)
		return intNone
	var intCheck: int = objFile.get_64()
	var bytPacked: PackedByteArray = objFile.get_buffer(objFile.get_length() - objFile.get_position())
	var intSize: int = INT_WIDE * INT_LONG * 4
	if hash(bytPacked) != intCheck:
		push_warning("[IslandMap] %s is damaged: making it again" % strPath)
		return intNone
	var bytHeights: PackedByteArray = bytPacked.decompress(intSize, FileAccess.COMPRESSION_ZSTD)
	return bytHeights.to_int32_array() if bytHeights.size() == intSize else intNone


## Written beside the old file and then swapped in, so a crash half way never leaves half a map.
static func _save(strPath: String, intKey: int, intHeights: PackedInt32Array) -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var strNew: String = strPath + ".new"
	var objFile: FileAccess = FileAccess.open(strNew, FileAccess.WRITE)
	if objFile == null:
		push_warning("[IslandMap] can't save the map (%s)" % error_string(FileAccess.get_open_error()))
		return
	var bytPacked: PackedByteArray = intHeights.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)
	objFile.store_32(INT_MARK)
	objFile.store_64(intKey)
	objFile.store_64(hash(bytPacked))
	objFile.store_buffer(bytPacked)
	var errWrite: Error = objFile.get_error()
	objFile.close()
	if errWrite != OK or DirAccess.rename_absolute(strNew, strPath) != OK:
		push_warning("[IslandMap] can't save the map to %s" % strPath)
		DirAccess.remove_absolute(strNew)
		return
	print("[IslandMap] saved %s (%.1f MB)" % [strPath, float(bytPacked.size()) / 1048576.0])
