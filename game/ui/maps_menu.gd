class_name MapsMenu
extends PanelContainer
## The card with the maps on the server: the list on the left; on the right the picked one with its routes drawn on it, what it
## says about itself, and buttons to put it in the game or to save its file. MapStore does the work.
##
## Drop it in: the title menu makes one, sets nodServer, calls open() and listens for `closed` and `installed`.

signal closed
## This map file is in the game now, or was already and is wanted.
signal installed(strFile: String)

const COL_FAINT: Color = Color(0.72, 0.8, 0.76)
const ARR_STATES: Array[String] = ["new", "in the game", "update", "you have another"]
const ARR_BUTTONS: Array[String] = ["Install in the game", "Use this map", "Update it in the game", "Replace mine with this"]

var nodServer: NoisyServer

var _objStore: MapStore
var _lblState: Label
var _boxList: VBoxContainer
var _boxMap: VBoxContainer
var _ctlPicture: Control
var _lblTitle: Label
var _lblAbout: Label
var _optRoutes: OptionButton
var _btnInstall: Button
var _btnSave: Button
var _btnBack: Button
var _arrButtons: Array[Button] = []
var _intPicked: int = -1
## Goes up each time the card opens or closes, so that a late answer changes nothing.
var _intOpened: int = 0


## What the button that opens this card says: short in a browser, where two more stand beside it.
static func button_text() -> String:
	return "Get" if GameSettings.in_browser() else "Get maps"


func _ready() -> void:
	_objStore = MapStore.new(nodServer)
	var boxCard: VBoxContainer = Ui.fill_card(self, 1180.0)
	boxCard.add_child(Ui.title("Maps on the server", 34))
	var scrList: ScrollContainer = ScrollContainer.new()
	scrList.custom_minimum_size = Vector2(400.0, 590.0)
	scrList.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrList.follow_focus = true
	_boxList = VBoxContainer.new()
	_boxList.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrList.add_child(_boxList)
	_boxMap = VBoxContainer.new()
	_boxMap.add_theme_constant_override("separation", 10)
	_boxMap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var boxBoth: HBoxContainer = Ui.side_by_side([scrList, _boxMap])
	boxBoth.add_theme_constant_override("separation", 32)
	boxCard.add_child(boxBoth)

	_lblTitle = Ui.text("", 26)
	_boxMap.add_child(_lblTitle)
	_ctlPicture = Control.new()
	_ctlPicture.custom_minimum_size = Vector2(0.0, 290.0)
	_ctlPicture.clip_contents = true
	_ctlPicture.draw.connect(_draw_picture)
	_boxMap.add_child(_ctlPicture)
	_optRoutes = Ui.choice([], -1, func(_intPick: int) -> void: _ctlPicture.queue_redraw())
	_optRoutes.fit_to_longest_item = false
	_optRoutes.clip_text = true
	_boxMap.add_child(_optRoutes)
	_lblAbout = Ui.text("", 17)
	_lblAbout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lblAbout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_boxMap.add_child(_lblAbout)
	_btnInstall = Ui.button("", _install)
	_btnSave = Ui.button("Save the map file", _save)
	_btnSave.tooltip_text = "Your browser saves the map file on this computer, for you to keep, change or pass on"
	_boxMap.add_child(Ui.side_by_side([_btnInstall, _btnSave]))

	_lblState = Ui.text("", 17)
	_lblState.modulate = COL_FAINT
	_lblState.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boxCard.add_child(_lblState)
	_btnBack = Ui.button("Back", close, 50.0)
	boxCard.add_child(_btnBack)


## Shows the card and asks the server what it has.
func open() -> void:
	_intOpened += 1
	var intOpened: int = _intOpened
	_objStore.arrMaps.clear()
	_list()
	visible = true
	_btnBack.grab_focus.call_deferred()
	if nodServer.strUrl.is_empty():
		_lblState.text = "No server is set. Type the address of one under Friends."
		return
	_lblState.text = "Asking the server..."
	var strWrong: String = await _objStore.look()
	if intOpened != _intOpened:
		return
	_list()
	_lblState.text = strWrong
	if strWrong.is_empty() and _objStore.arrMaps.is_empty():
		_lblState.text = "This server has no maps."
	if not _arrButtons.is_empty():
		_arrButtons[0].grab_focus()


## Leaves the card, and stops a download that is still going.
func close() -> void:
	_intOpened += 1
	_objStore.stop()
	visible = false
	closed.emit()


func _list() -> void:
	for btnOld: Button in _arrButtons:
		_boxList.remove_child(btnOld)
		btnOld.queue_free()
	_arrButtons.clear()
	for intMap: int in _objStore.arrMaps.size():
		var btnMap: Button = Ui.button("", _pick.bind(intMap))
		btnMap.toggle_mode = true
		btnMap.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btnMap.clip_text = true
		btnMap.add_theme_color_override("font_pressed_color", Ui.COL_EDGE)
		btnMap.add_theme_color_override("font_hover_pressed_color", Ui.COL_EDGE)
		_boxList.add_child(btnMap)
		_arrButtons.append(btnMap)
	_pick(0 if not _arrButtons.is_empty() else -1)


func _pick(intMap: int) -> void:
	_intPicked = intMap
	_boxMap.modulate.a = 1.0 if intMap >= 0 else 0.0
	_btnInstall.disabled = intMap < 0
	_btnSave.disabled = intMap < 0
	if intMap >= 0:
		var dicMap: Dictionary = _objStore.arrMaps[intMap]
		_optRoutes.clear()
		_optRoutes.add_item("All routes" if not (dicMap.routes as Array).is_empty() else "No routes: only to fly over")
		for dicRoute: Dictionary in dicMap.routes:
			_optRoutes.add_item("%s, %.1f miles" % [dicRoute.name, dicRoute.miles])
		_lblTitle.text = dicMap.title
		_lblAbout.text = _words(dicMap)
	_show_states()


static func _words(dicMap: Dictionary) -> String:
	var arrFacts: Array[String] = []
	if float(dicMap.wide) > 0.0 and float(dicMap.long) > 0.0:
		arrFacts.append("%.1f by %.1f km" % [float(dicMap.wide) / 1000.0, float(dicMap.long) / 1000.0])
	arrFacts.append("%.1f MB" % (float(dicMap.bytes) / 1048576.0))
	if not str(dicMap.made).is_empty():
		arrFacts.append("made %s" % dicMap.made)
	var arrLines: Array[String] = []
	if not str(dicMap.about).is_empty():
		arrLines.append(dicMap.about)
	if not str(dicMap.news).is_empty():
		arrLines.append("New: %s" % dicMap.news)
	if not str(dicMap.based_on).is_empty():
		arrLines.append("Based on %s" % dicMap.based_on)
	arrLines.append(", ".join(arrFacts))
	arrLines.append("%s. %s. All credits are in the file, and under About once it is in the game." % [AboutMenu.STR_DATA, AboutMenu.STR_LICENCE])
	return "\n".join(arrLines)


func _show_states() -> void:
	for intMap: int in _arrButtons.size():
		var dicMap: Dictionary = _objStore.arrMaps[intMap]
		_arrButtons[intMap].text = "%s  (%s)" % [dicMap.title, ARR_STATES[MapStore.state_of(dicMap)]]
		_arrButtons[intMap].set_pressed_no_signal(intMap == _intPicked)
		_arrButtons[intMap].disabled = _objStore.is_busy()
	if _intPicked >= 0 and not _objStore.is_busy():
		_btnInstall.text = ARR_BUTTONS[MapStore.state_of(_objStore.arrMaps[_intPicked])]
	_ctlPicture.queue_redraw()


## Puts the picked map in the game; while that is going, the same button stops it.
func _install() -> void:
	if _objStore.is_busy():
		_objStore.stop()
		return
	var dicMap: Dictionary = _objStore.arrMaps[_intPicked]
	if MapStore.state_of(dicMap) == MapStore.State.HAVE:
		installed.emit(str(dicMap.file))
		close()
		return
	var intOpened: int = _intOpened
	_btnInstall.text = "Stop"
	_lblState.text = "Fetching %s..." % dicMap.title
	# (It is only busy from the call on, and the list is locked while it is.)
	_show_states.call_deferred()
	var strWrong: String = await _objStore.install(dicMap, func(fltShare: float) -> void:
		if intOpened == _intOpened:
			_lblState.text = "Fetching %s: %d%%" % [dicMap.title, roundi(fltShare * 100.0)])
	if intOpened != _intOpened:
		return
	_show_states()
	if not strWrong.is_empty():
		_lblState.text = strWrong
		return
	installed.emit(str(dicMap.file))
	_lblState.text = "%s is in the game and picked. Go back to load it." % dicMap.title


func _save() -> void:
	var strWrong: String = _objStore.save_copy(_objStore.arrMaps[_intPicked])
	_lblState.text = strWrong if not strWrong.is_empty() else "Your browser saves the file."


## The land with the routes on it, the picked one bright.
func _draw_picture() -> void:
	if _intPicked < 0:
		return
	var dicMap: Dictionary = _objStore.arrMaps[_intPicked]
	var vc2Land: Vector2 = Vector2(float(dicMap.wide), float(dicMap.long))
	if vc2Land.x <= 0.0 or vc2Land.y <= 0.0:
		return
	var fltScale: float = minf(_ctlPicture.size.x / vc2Land.x, _ctlPicture.size.y / vc2Land.y)
	var vc2Middle: Vector2 = _ctlPicture.size * 0.5
	var recLand: Rect2 = Rect2(vc2Middle - vc2Land * fltScale * 0.5, vc2Land * fltScale)
	if dicMap.picture != null:
		_ctlPicture.draw_texture_rect(dicMap.picture as Texture2D, recLand, false)
	else:
		_ctlPicture.draw_rect(recLand, Color(0.3, 0.42, 0.34))
	var arrRoutes: Array[Dictionary] = dicMap.routes
	for bolBright: bool in [false, true]:
		for intRoute: int in arrRoutes.size():
			var vc2Line: PackedVector2Array = PackedVector2Array()
			if (_optRoutes.selected in [0, intRoute + 1]) != bolBright:
				continue
			for vc2At: Vector2 in arrRoutes[intRoute].line:
				vc2Line.append(vc2Middle + vc2At * fltScale)
			if vc2Line.size() >= 2:
				_ctlPicture.draw_polyline(vc2Line, Color(0.1, 0.14, 0.12) if bolBright else Color(0.1, 0.14, 0.12, 0.25), 5.0 if bolBright else 2.0, true)
				if bolBright:
					_ctlPicture.draw_polyline(vc2Line, Ui.COL_EDGE, 2.5, true)
