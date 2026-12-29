class_name BuildMenu
extends PanelContainer
## The card behind "Build a map": a style and a seed number make an island (IslandBuilder), whose picture, size and routes show here before
## the player gives it a name and keeps it. One that is not kept leaves nothing behind.
##
## Drop it in: the title menu makes one, calls open() and listens for `closed`, which has the seed that was kept, or 0.

signal closed(intSeed: int)

const STR_EMPTY: String = "Pick a seed and build it. The map, its size and its routes show here before you keep it."

var _spnSeed: SpinBox
var _btnMake: Button
var _btnBack: Button
var _btnRandom: Button
var _btnSave: Button
var _edtName: LineEdit
var _lblWait: Label
var _boxBuilt: VBoxContainer
var _nodDetails: MapDetails
## The island that shows, or 0.
var _intBuilt: int = 0
## It was not in the player's list before, so it goes again if it is not kept.
var _bolNew: bool = false
var _objBuilder: IslandBuilder = null


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, MapsMenu.VC2_CARD.x)
	custom_minimum_size = MapsMenu.VC2_CARD
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	_btnBack = Ui.button("Back to maps", close)
	boxCard.add_child(MapsMenu.heading("Build a map", _btnBack))

	var boxLeft: VBoxContainer = VBoxContainer.new()
	boxLeft.custom_minimum_size = Vector2(470.0, 0.0)
	boxLeft.add_theme_constant_override("separation", 12)
	boxLeft.add_child(Ui.words("Style", 17, Ui.COL_FAINT))
	var dicStyle: Dictionary = MapInfo.of_island(GameSettings.INT_FIRST_SEED)
	if dicStyle.is_empty():
		dicStyle = MapInfo.bare_island(GameSettings.INT_FIRST_SEED)
	dicStyle.title = "British island"
	var btnIsland: Button = MapsMenu.map_button(dicStyle, "Moorland, a mountain and a bay town", "", Callable())
	btnIsland.set_pressed_no_signal(true)
	btnIsland.toggled.connect(func(_bolOn: bool) -> void: btnIsland.set_pressed_no_signal(true)) # (The only one there is.)
	boxLeft.add_child(btnIsland)
	var btnCity: Button = MapsMenu.map_button(MapInfo.read("", "Tokyo city"), "Not made yet: real maps only so far", "", Callable())
	btnCity.disabled = true
	btnCity.modulate.a = 0.6
	boxLeft.add_child(btnCity)
	boxLeft.add_child(Ui.words("Seed number, %d to %d" % [GameSettings.INT_FIRST_SEED, GameSettings.INT_MOST_SEED], 17, Ui.COL_FAINT))
	_spnSeed = SpinBox.new()
	_spnSeed.min_value = GameSettings.INT_FIRST_SEED
	_spnSeed.max_value = GameSettings.INT_MOST_SEED
	_spnSeed.update_on_text_changed = true
	_spnSeed.custom_minimum_size = Vector2(0.0, 52.0)
	_spnSeed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spnSeed.value_changed.connect(func(_fltValue: float) -> void: _show_state())
	_btnRandom = Ui.button("Random", func() -> void: _spnSeed.value = randi_range(GameSettings.INT_FIRST_SEED + 1, GameSettings.INT_MOST_SEED), 52.0)
	_btnRandom.size_flags_horizontal = Control.SIZE_FILL
	boxLeft.add_child(Ui.side_by_side([_spnSeed, _btnRandom]))
	boxLeft.add_child(Ui.words("The same number and style always make the same map, so a friend only needs the number.", 17, Ui.COL_FAINT))
	_btnMake = Ui.main_button("Build it", _make)
	boxLeft.add_child(_btnMake)
	boxLeft.add_child(Ui.gap())

	_lblWait = Ui.words(STR_EMPTY, 21, Ui.COL_FAINT)
	_lblWait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lblWait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lblWait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_boxBuilt = VBoxContainer.new()
	_boxBuilt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_boxBuilt.add_theme_constant_override("separation", 14)
	_nodDetails = MapDetails.new()
	_boxBuilt.add_child(_nodDetails)
	_edtName = LineEdit.new()
	_edtName.max_length = IslandList.INT_LONGEST_NAME
	_edtName.custom_minimum_size = Vector2(0.0, 52.0)
	_edtName.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edtName.text_submitted.connect(func(_strText: String) -> void: _save())
	_btnSave = Ui.main_button("Save the map", _save, 52.0)
	_btnSave.size_flags_horizontal = Control.SIZE_FILL
	_boxBuilt.add_child(Ui.side_by_side([Ui.text("Name"), _edtName, _btnSave]))
	var boxRight: VBoxContainer = VBoxContainer.new()
	boxRight.add_child(_lblWait)
	boxRight.add_child(_boxBuilt)
	var pnlRight: PanelContainer = Ui.block(boxRight, 22.0)
	pnlRight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var boxBoth: HBoxContainer = Ui.side_by_side([boxLeft, pnlRight])
	boxBoth.add_theme_constant_override("separation", 28)
	boxBoth.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boxCard.add_child(boxBoth)
	set_process(false)


func open() -> void:
	_intBuilt = 0
	visible = true
	_spnSeed.set_value_no_signal(randi_range(GameSettings.INT_FIRST_SEED + 1, GameSettings.INT_MOST_SEED))
	_lblWait.text = STR_EMPTY
	_show_state()
	_btnMake.grab_focus.call_deferred()


## Back to the maps, without the island if it was not kept.
func close() -> void:
	_drop()
	_leave(0)


func _leave(intSeed: int) -> void:
	set_process(false)
	_objBuilder = null
	_intBuilt = 0
	visible = false
	closed.emit(intSeed)


## Not kept: what was built, or is still being built, goes again.
func _drop() -> void:
	if not _bolNew:
		return
	if _objBuilder != null:
		_objBuilder.bolDrop = true
	elif _intBuilt > 0:
		IslandList.remove(_intBuilt)
	_bolNew = false


func _show_state() -> void:
	var intSeed: int = int(_spnSeed.value)
	var bolBusy: bool = _objBuilder != null
	_btnMake.disabled = bolBusy or intSeed == _intBuilt
	_btnMake.text = "Building..." if bolBusy else "Built" if intSeed == _intBuilt else "Build it"
	_btnRandom.disabled = bolBusy
	_spnSeed.editable = not bolBusy
	_boxBuilt.visible = _intBuilt > 0
	_lblWait.visible = _intBuilt == 0


func _make() -> void:
	_drop()
	var intSeed: int = int(_spnSeed.value)
	var bolNew: bool = intSeed not in IslandList.seeds()
	_intBuilt = 0
	_objBuilder = IslandBuilder.start(intSeed)
	if _objBuilder == null: # The last one, given up, is still going.
		_lblWait.text = "Still finishing the last map. Try again in a few seconds."
		_show_state()
		return
	_bolNew = bolNew
	_lblWait.text = "Building island %d..." % intSeed
	_show_state()
	_btnBack.grab_focus()
	set_process(true)


func _process(_fltDelta: float) -> void:
	if _objBuilder == null:
		set_process(false)
		return
	if not _objBuilder.is_done():
		_lblWait.text = "Building island %d: %d%%\nAbout 20 seconds on a computer, on a phone longer." % [_objBuilder.intSeed, floori(_objBuilder.progress() * 100.0)] if _objBuilder.progress() < 0.8 \
				else "Building island %d: planning the roads..." % _objBuilder.intSeed
		return
	_intBuilt = _objBuilder.intSeed
	var dicInfo: Dictionary = _objBuilder.dicInfo
	_objBuilder = null
	set_process(false)
	if dicInfo.is_empty(): # No room to keep anything.
		_intBuilt = 0
		_lblWait.text = "That did not work: the map could not be saved."
		_show_state()
		return
	_nodDetails.show_map(dicInfo, [str(dicInfo.about), [MapInfo.size_text(dicInfo), Ui.COL_FAINT], [MapInfo.routes_text(dicInfo), Ui.COL_FAINT], ["Seed %d, British island" % _intBuilt, Ui.COL_FAINT]])
	_edtName.text = str(dicInfo.title)
	_show_state()
	_edtName.grab_focus()
	_edtName.select_all()


func _save() -> void:
	if _intBuilt == 0:
		return
	IslandList.keep(_intBuilt, _edtName.text)
	_bolNew = false
	_leave(_intBuilt)
