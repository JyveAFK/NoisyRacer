class_name MapsMenu
extends PanelContainer
## The card behind "Change map": on the left the maps on this computer (islands made from a seed, and map files of real places) and,
## once the player asked for them, those a server has besides; on the right the picked one with its routes, and what can be done with it: use
## it, put it in the game or bring it up to date, keep its file, or remove it. Nothing is loaded here, and leaving without "Use this map"
## changes nothing. MapInfo knows what the maps are like, MapStore talks to the server, IslandList has the islands.
##
## Drop it in: the title menu makes one, sets nodServer, calls open() and listens for `closed`, `used` and `build_pressed`.

signal closed
## This map is wanted: the file of a real place, or "" for the island with this seed. intRoute is the route that was picked, or -1.
signal used(strFile: String, intSeed: int, intRoute: int)
signal build_pressed

const STR_CREDIT: String = "%s, Open Database License. All credits are under About." % AboutMenu.STR_DATA
const STR_MADE: String = "Made by the game, so there is no file to download: the seed number is all it takes."
const VC2_CARD: Vector2 = Vector2(1504.0, 840.0)

## One line of the list. An island has a seed, the others a file.
class Entry:
	var intSeed: int = 0
	var strFile: String = ""
	## What MapInfo knows; never empty.
	var dicInfo: Dictionary = {}
	## That is all of it. Otherwise it is still being looked up.
	var bolKnown: bool = false
	## The server's own entry (MapStore.arrMaps), or empty; and the state of the one here against it.
	var dicServer: Dictionary = {}
	var enmState: MapStore.State = MapStore.State.HAVE

	## Another version is to be had.
	func is_old() -> bool:
		return enmState == MapStore.State.UPDATE or enmState == MapStore.State.OTHER

	func is_new() -> bool:
		return enmState == MapStore.State.NEW

	func same_as(strOther: String, intOther: int) -> bool:
		return strFile == strOther and (not strFile.is_empty() or intSeed == intOther)


var nodServer: NoisyServer

var _objStore: MapStore
var _objPicker: MapPicker = null # In a browser only.
var _arrMaps: Array[Entry] = []
var _arrButtons: Array[Button] = []
var _objPicked: Entry = null
var _boxList: VBoxContainer
var _nodDetails: MapDetails
var _lblState: Label
var _lblCredit: Label
var _btnFind: Button
var _btnBuild: Button
var _btnAdd: Button
var _btnMain: Button
var _btnUse: Button
var _btnSave: Button
var _btnRemove: Button
var _btnClose: Button
## Goes up each time the card opens or closes, so that a late answer changes nothing.
var _intOpened: int = 0
## Remove was pressed once.
var _bolSure: bool = false
var _bolFilling: bool = false


func _ready() -> void:
	_objStore = MapStore.new(nodServer)
	var boxCard: VBoxContainer = Ui.fill_card(self, VC2_CARD.x)
	custom_minimum_size = VC2_CARD
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	_btnClose = Ui.button("Close", close)
	boxCard.add_child(heading("Maps", _btnClose))

	var boxLeft: VBoxContainer = VBoxContainer.new()
	boxLeft.custom_minimum_size = Vector2(470.0, 0.0)
	boxLeft.add_theme_constant_override("separation", 10)
	var scrList: ScrollContainer = ScrollContainer.new()
	scrList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scrList.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrList.follow_focus = true
	boxLeft.add_child(scrList)
	_boxList = VBoxContainer.new()
	_boxList.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boxList.add_theme_constant_override("separation", 8)
	scrList.add_child(_boxList)
	_lblState = Ui.words("", 17, Ui.COL_NEWS)
	boxLeft.add_child(_lblState)
	_btnFind = Ui.button("Find new or updated maps", find, 52.0)
	boxLeft.add_child(_btnFind)
	_btnBuild = Ui.button("Build a map", func() -> void: build_pressed.emit())
	_btnAdd = Ui.button("Add a map file", _add)
	_btnAdd.visible = GameSettings.in_browser() or not GameSettings.is_handheld()
	_btnAdd.tooltip_text = "Choose the map file of a real place (.nrmap). It stays in this browser and is not sent anywhere" if GameSettings.in_browser() \
			else "Opens the folder with the map files of real places (.nrmap): put one there and it shows up here"
	boxLeft.add_child(Ui.side_by_side([_btnBuild, _btnAdd]))

	var boxRight: VBoxContainer = VBoxContainer.new()
	boxRight.add_theme_constant_override("separation", 14)
	_nodDetails = MapDetails.new()
	boxRight.add_child(_nodDetails)
	_lblCredit = Ui.words("", 16, Ui.COL_FAINT)
	boxRight.add_child(_lblCredit)
	_btnMain = Ui.main_button("", _on_main)
	_btnUse = Ui.button("Use the one I have", _use, 56.0)
	_btnSave = Ui.button("", _save, 56.0)
	_btnRemove = Ui.button("", _remove, 56.0)
	for btnOne: Button in [_btnMain, _btnUse, _btnSave, _btnRemove] as Array[Button]:
		btnOne.size_flags_horizontal = Control.SIZE_FILL
	var ctlGap: Control = Ui.gap()
	ctlGap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxRight.add_child(Ui.side_by_side([_btnMain, _btnUse, _btnSave, ctlGap, _btnRemove]))
	var pnlRight: PanelContainer = Ui.block(boxRight, 22.0)
	pnlRight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var boxBoth: HBoxContainer = Ui.side_by_side([boxLeft, pnlRight])
	boxBoth.add_theme_constant_override("separation", 28)
	boxBoth.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boxCard.add_child(boxBoth)
	if GameSettings.in_browser():
		_objPicker = MapPicker.new()
		_objPicker.picked.connect(add_file)
		_objPicker.failed.connect(func(strWhy: String) -> void: _lblState.text = strWhy + ".")
		tree_exiting.connect(_objPicker.close)


## The top line of a card this big: its title, and the way out on the right.
static func heading(strTitle: String, btnOut: Button) -> HBoxContainer:
	var lblTitle: Label = Ui.text(strTitle, 36)
	lblTitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btnOut.size_flags_horizontal = Control.SIZE_FILL
	return Ui.side_by_side([lblTitle, btnOut])


## Shows the card with this map picked. What the server said before still counts.
func open(strFile: String, intSeed: int, intRoute: int = -1) -> void:
	_intOpened += 1
	visible = true
	_lblState.text = ""
	_list(strFile, intSeed, intRoute)
	_focus_picked.call_deferred()


## Leaves the card, and stops a download that is still going.
func close() -> void:
	leave()
	closed.emit()


func leave() -> void:
	_intOpened += 1
	_objStore.stop()
	visible = false


## Back from the folder, with a new file in it perhaps.
func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_APPLICATION_FOCUS_IN and visible and _objPicked != null and not _objStore.is_busy():
		_list(_objPicked.strFile, _objPicked.intSeed, _nodDetails.intRoute)


func _focus_picked() -> void:
	for intMap: int in _arrMaps.size():
		if _arrMaps[intMap] == _objPicked:
			_arrButtons[intMap].grab_focus()


# ---------------------------------------------------------------- the list

func _list(strFile: String, intSeed: int, intRoute: int = -1) -> void:
	_arrMaps.clear()
	for intOne: int in IslandList.seeds():
		var objIsland: Entry = Entry.new()
		objIsland.intSeed = intOne
		_look_up(objIsland)
		_arrMaps.append(objIsland)
	for strOne: String in PlaceMap.files():
		var objPlace: Entry = Entry.new()
		objPlace.strFile = strOne
		_look_up(objPlace)
		_arrMaps.append(objPlace)
	for dicMap: Dictionary in _objStore.arrMaps:
		var objHere: Entry = _find(str(dicMap.file), 0)
		if objHere == null:
			objHere = Entry.new()
			objHere.strFile = dicMap.file
			objHere.dicInfo = dicMap
			objHere.bolKnown = true
			_arrMaps.append(objHere)
		objHere.dicServer = dicMap
		objHere.enmState = MapStore.state_of(dicMap)
	for ctlOld: Node in _boxList.get_children():
		_boxList.remove_child(ctlOld)
		ctlOld.queue_free()
	_arrButtons.clear()
	_boxList.add_child(Ui.words("On this phone" if GameSettings.is_handheld() else "On this computer", 17, Ui.COL_FAINT))
	var bolNew: bool = false
	for objMap: Entry in _arrMaps:
		if objMap.is_new() and not bolNew:
			bolNew = true
			_boxList.add_child(Ui.words("New on the server", 17, Ui.COL_FAINT))
		var btnMap: Button = map_button(objMap.dicInfo, _small(objMap), _tag(objMap), _pick.bind(objMap))
		btnMap.disabled = _objStore.is_busy()
		_boxList.add_child(btnMap)
		_arrButtons.append(btnMap)
	var objWanted: Entry = _find(strFile, intSeed)
	_pick(objWanted if objWanted != null else _arrMaps[0], intRoute if objWanted != null else -1)
	_fill()


func _find(strFile: String, intSeed: int) -> Entry:
	for objMap: Entry in _arrMaps:
		if objMap.same_as(strFile, intSeed):
			return objMap
	return null


static func _look_up(objMap: Entry) -> void:
	var bolIsland: bool = objMap.strFile.is_empty()
	objMap.dicInfo = MapInfo.of_island(objMap.intSeed) if bolIsland else MapInfo.of_place(objMap.strFile)
	objMap.bolKnown = not objMap.dicInfo.is_empty()
	if not objMap.bolKnown:
		objMap.dicInfo = MapInfo.bare_island(objMap.intSeed) if bolIsland else MapInfo.bare_place(objMap.strFile)


static func _small(objMap: Entry) -> String:
	if objMap.strFile.is_empty():
		return "%s, %s" % [MapInfo.count_text(objMap.dicInfo), LandStyle.text_of(objMap.intSeed).trim_suffix(", " + LandStyle.ARR_NAMES[0])]
	return "%s, real place" % MapInfo.count_text(objMap.dicInfo) if objMap.bolKnown else "Real place"


func _tag(objMap: Entry) -> String:
	if objMap.is_new():
		return "New"
	if objMap.is_old():
		return "Update"
	return "In use" if _in_use(objMap) else ""


static func _in_use(objMap: Entry) -> bool:
	return objMap.same_as(GameSettings.strPlace, GameSettings.intSeed)


## A button with a map's picture, its name, a smaller line and perhaps a word on the right.
static func map_button(dicInfo: Dictionary, strSmall: String, strTag: String, cbPressed: Callable) -> Button:
	var btnMap: Button = Ui.button("", cbPressed, 84.0)
	btnMap.toggle_mode = true
	var sbxPicked: StyleBoxFlat = StyleBoxFlat.new()
	sbxPicked.bg_color = Color(0.17, 0.29, 0.24)
	sbxPicked.border_color = Ui.COL_EDGE
	sbxPicked.set_border_width_all(2)
	sbxPicked.set_corner_radius_all(8)
	for strState: String in ["pressed", "hover_pressed"]:
		btnMap.add_theme_stylebox_override(strState, sbxPicked)
	var picMap: MapPicture = MapPicture.new()
	picMap.custom_minimum_size = Vector2(90.0, 68.0)
	picMap.show_map(dicInfo, -2)
	var lblName: Label = Ui.text(str(dicInfo.title), 21)
	var lblSmall: Label = Ui.text(strSmall, 16)
	lblSmall.add_theme_color_override("font_color", Ui.COL_FAINT)
	var boxWords: VBoxContainer = VBoxContainer.new()
	boxWords.alignment = BoxContainer.ALIGNMENT_CENTER
	boxWords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxWords.add_theme_constant_override("separation", 0)
	for lblOne: Label in [lblName, lblSmall] as Array[Label]:
		lblOne.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		boxWords.add_child(lblOne)
	var lblTag: Label = Ui.text(strTag, 16)
	lblTag.add_theme_color_override("font_color", Ui.COL_EDGE)
	var boxAll: HBoxContainer = Ui.side_by_side([picMap, boxWords, lblTag])
	btnMap.add_child(boxAll)
	boxAll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	for ctlInside: Node in [boxAll, boxWords, lblName, lblSmall, lblTag] as Array[Node]:
		(ctlInside as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	btnMap.tooltip_text = str(dicInfo.title)
	return btnMap


## Looks into the files nothing is known of yet, one after the other, and shows what it finds.
func _fill() -> void:
	if _bolFilling:
		return
	_bolFilling = true
	var intMap: int = 0
	while visible and intMap < _arrMaps.size():
		var objMap: Entry = _arrMaps[intMap]
		intMap += 1
		if objMap.bolKnown:
			continue
		if not objMap.strFile.is_empty():
			await MapInfo.make_place(objMap.strFile)
		elif IslandBuilder.can_look(objMap.intSeed):
			await IslandBuilder.start(objMap.intSeed).finish()
		else:
			continue # (An island nobody has made yet, or one being made on the other card.)
		_look_up(objMap)
		var intAt: int = _arrMaps.find(objMap) # (The list may be another one by now.)
		if not visible or intAt < 0:
			intMap = 0
			continue
		var btnNew: Button = map_button(objMap.dicInfo, _small(objMap), _tag(objMap), _pick.bind(objMap))
		btnNew.disabled = _objStore.is_busy()
		var bolFocus: bool = _arrButtons[intAt].has_focus()
		_arrButtons[intAt].add_sibling(btnNew)
		_arrButtons[intAt].queue_free()
		_arrButtons[intAt] = btnNew
		if bolFocus:
			btnNew.grab_focus()
		if objMap == _objPicked:
			_pick(objMap, _nodDetails.intRoute)
	_bolFilling = false


# ---------------------------------------------------------------- the picked one

func _pick(objMap: Entry, intRoute: int = -1) -> void:
	_objPicked = objMap
	_bolSure = false
	for intMap: int in _arrMaps.size():
		_arrButtons[intMap].set_pressed_no_signal(_arrMaps[intMap] == objMap)
	var bolIsland: bool = objMap.strFile.is_empty()
	# (What the server says of a newer one is more to the point than what is known of the old one.)
	var dicInfo: Dictionary = objMap.dicServer if objMap.is_old() else objMap.dicInfo
	var strSize: String = MapInfo.size_text(dicInfo)
	var intBytes: int = int(objMap.dicServer.bytes) if objMap.is_old() or objMap.is_new() else 0 if bolIsland else FileAccess.get_size(PlaceMap.STR_FOLDER.path_join(objMap.strFile))
	if intBytes > 0:
		strSize += "%sfile %s" % ["" if strSize.is_empty() else ", ", _bytes_text(intBytes)]
	var strWait: String = ""
	if not objMap.bolKnown:
		strWait = "Not made yet: the game makes it when you first ride there. That takes about 20 seconds, on a phone longer." if bolIsland and not IslandBuilder.is_made(objMap.intSeed) else "Looking into it..."
	var strBased: String = "Built here from %s" % LandStyle.text_of(objMap.intSeed) if bolIsland else "Based on %s" % dicInfo.based_on if not str(dicInfo.based_on).is_empty() else ""
	_nodDetails.show_map(dicInfo, [
		str(dicInfo.about), strWait, [strSize, Ui.COL_FAINT], [MapInfo.routes_text(dicInfo) + ("" if bolIsland or not dicInfo.free else ", and every street in a free ride"), Ui.COL_FAINT],
		[strBased, Ui.COL_FAINT], ["New: %s" % dicInfo.news if (objMap.is_old() or objMap.is_new()) and not str(dicInfo.news).is_empty() else "", Ui.COL_NEWS]], intRoute)
	_lblCredit.text = STR_MADE if bolIsland else STR_CREDIT
	_show_buttons()


static func _bytes_text(intBytes: int) -> String:
	return "%.1f MB" % (float(intBytes) / 1048576.0)


func _show_buttons() -> void:
	var bolBusy: bool = _objStore.is_busy()
	for btnMap: Button in _arrButtons:
		btnMap.disabled = bolBusy
	for btnOther: Button in [_btnFind, _btnBuild, _btnAdd, _btnUse, _btnSave, _btnRemove] as Array[Button]:
		btnOther.disabled = bolBusy
	var bolServer: bool = _objPicked.is_old() or _objPicked.is_new()
	if bolBusy:
		_btnMain.text = "Stop"
	elif bolServer:
		_btnMain.text = "%s, %s" % ["Install to game" if _objPicked.is_new() else "Update" if _objPicked.enmState == MapStore.State.UPDATE else "Replace mine with this", _bytes_text(int(_objPicked.dicServer.bytes))]
	else:
		_btnMain.text = "Keep using this map" if _in_use(_objPicked) else "Use this map"
	_btnUse.visible = _objPicked.is_old()
	# In the game's own folder on a phone nobody can get at a file: only the server's can be had there.
	var bolLink: bool = not _objPicked.dicServer.is_empty()
	_btnSave.visible = not _objPicked.strFile.is_empty() and (bolLink or GameSettings.in_browser() or not GameSettings.is_handheld())
	_btnSave.text = "Download the file" if bolLink or GameSettings.in_browser() else "Show the file"
	_btnSave.tooltip_text = "The map file, for you to keep, change or pass on" if _btnSave.text == "Download the file" else "Opens its folder: the map file is yours to keep, change or pass on"
	_btnRemove.visible = not _objPicked.is_new() and not _in_use(_objPicked) and not (_objPicked.strFile.is_empty() and _objPicked.intSeed == GameSettings.INT_FIRST_SEED)
	_btnRemove.text = "Really remove it?" if _bolSure else "Remove"


func _on_main() -> void:
	if _objStore.is_busy():
		_objStore.stop()
	elif _objPicked.is_new() or _objPicked.is_old():
		_install()
	else:
		_use()


func _use() -> void:
	leave()
	used.emit(_objPicked.strFile, _objPicked.intSeed, _nodDetails.intRoute)


## Puts the picked map in the game; while that is going, the same button stops it.
func _install() -> void:
	var objMap: Entry = _objPicked
	var intOpened: int = _intOpened
	_lblState.text = "Fetching %s..." % objMap.dicServer.title
	# (It is only busy from the call on, and the list is locked while it is.)
	_show_buttons.call_deferred()
	var strWrong: String = await _objStore.install(objMap.dicServer, func(fltShare: float) -> void:
		if intOpened == _intOpened:
			_lblState.text = "Fetching %s: %d%%" % [objMap.dicServer.title, roundi(fltShare * 100.0)])
	if intOpened != _intOpened:
		return
	_lblState.text = strWrong if not strWrong.is_empty() else "%s is on this %s now." % [objMap.dicServer.title, "phone" if GameSettings.is_handheld() else "computer"]
	_list(objMap.strFile, 0, _nodDetails.intRoute)
	_btnMain.grab_focus()


## The file for the player themselves, to keep, change or pass on. This is also what the licence of the map data asks for (see AboutMenu).
func _save() -> void:
	if not _objPicked.dicServer.is_empty():
		var strWrong: String = _objStore.save_copy(_objPicked.dicServer)
		_lblState.text = strWrong if not strWrong.is_empty() else "Your browser saves the file."
		return
	var strPath: String = PlaceMap.STR_FOLDER.path_join(_objPicked.strFile)
	if GameSettings.in_browser():
		JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(strPath), _objPicked.strFile)
		_lblState.text = "Your browser saves the file."
	else:
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(strPath))


func _remove() -> void:
	if not _bolSure:
		_bolSure = true
		_show_buttons()
		return
	var strWhat: String = str(_objPicked.dicInfo.title)
	if _objPicked.strFile.is_empty():
		IslandList.remove(_objPicked.intSeed)
		if GameSettings.intSeed == _objPicked.intSeed: # (Picked before the real place that is in use.)
			GameSettings.intSeed = GameSettings.INT_FIRST_SEED
			GameSettings.save_settings()
	else:
		PlaceMap.remove(_objPicked.strFile)
		MapInfo.forget(_objPicked.strFile)
	_list(GameSettings.strPlace, GameSettings.intSeed)
	_lblState.text = "%s is removed." % strWhat
	_focus_picked()


# ---------------------------------------------------------------- more maps

## Asks the server what it has.
func find() -> void:
	if nodServer.strUrl.is_empty():
		_lblState.text = "No server is set. Type the address of one under Friends."
		return
	var intOpened: int = _intOpened
	_lblState.text = "Asking the server..."
	_btnFind.disabled = true
	var strWrong: String = await _objStore.look()
	_btnFind.disabled = false
	if intOpened != _intOpened:
		return
	if not strWrong.is_empty():
		_lblState.text = "%s Your own maps still work." % (strWrong if strWrong.ends_with(".") else strWrong + ".")
		return
	_list(_objPicked.strFile, _objPicked.intSeed, _nodDetails.intRoute)
	var intNew: int = 0
	for objMap: Entry in _arrMaps:
		intNew += 1 if objMap.is_new() or objMap.is_old() else 0
	_lblState.text = "This server has no maps." if _objStore.arrMaps.is_empty() else "You have the newest of every map." if intNew == 0 else "1 map is new or updated." if intNew == 1 else "%d maps are new or updated." % intNew


func _add() -> void:
	if _objPicker != null:
		_objPicker.choose()
		return
	DirAccess.make_dir_recursive_absolute(PlaceMap.STR_FOLDER)
	OS.shell_open(ProjectSettings.globalize_path(PlaceMap.STR_FOLDER))
	_lblState.text = "Put the map file (.nrmap) in the folder that opens. It shows up here when you come back."


## A map file from the browser: keeps it and picks it.
func add_file(strFrom: String, bytFile: PackedByteArray) -> void:
	var strFile: String = PlaceMap.add(strFrom, bytFile)
	if strFile.is_empty():
		_lblState.text = "%s is not a map file, or there is no room for it in the browser." % strFrom
		return
	_list(strFile, 0)
	_lblState.text = "%s is in this browser now." % str(_objPicked.dicInfo.title)
	_btnMain.grab_focus()
