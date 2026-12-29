class_name MapDetails
extends VBoxContainer
## The right half of the maps card and of the build card: a map's picture with what it says about itself, and its routes to press, to see
## each on the picture. Pressing it again shows the whole land.
##
## Drop it in: call show_map() with what MapInfo knows of a map and the lines of text beside the picture. intRoute is what is picked.

signal route_picked(intRoute: int)

const VC2_PICTURE: Vector2 = Vector2(460.0, 330.0)

## The picked route, or -1.
var intRoute: int = -1

var _dicInfo: Dictionary = {}
var _picLand: MapPicture
var _lblTitle: Label
var _boxWords: VBoxContainer
var _lblRoutes: Label
var _grdRoutes: GridContainer
var _arrRoutes: Array[Button] = []


func _init() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picLand = MapPicture.new()
	_picLand.custom_minimum_size = VC2_PICTURE
	_picLand.bolNear = true
	_boxWords = VBoxContainer.new()
	_boxWords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boxWords.add_theme_constant_override("separation", 9)
	var boxTop: HBoxContainer = Ui.side_by_side([_picLand, _boxWords])
	boxTop.add_theme_constant_override("separation", 24)
	add_child(boxTop)
	_lblRoutes = Ui.words("", 17, Ui.COL_FAINT)
	add_child(_lblRoutes)
	var scrRoutes: ScrollContainer = ScrollContainer.new()
	scrRoutes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scrRoutes.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrRoutes.follow_focus = true
	add_child(scrRoutes)
	_grdRoutes = GridContainer.new()
	_grdRoutes.columns = 2
	_grdRoutes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grdRoutes.add_theme_constant_override("h_separation", 10)
	_grdRoutes.add_theme_constant_override("v_separation", 6)
	scrRoutes.add_child(_grdRoutes)


## arrWords: a line of text, or [text, colour]. Empty ones are left out.
func show_map(dicInfo: Dictionary, arrWords: Array, intPicked: int = -1) -> void:
	_dicInfo = dicInfo
	for ctlOld: Node in _boxWords.get_children() + _grdRoutes.get_children():
		ctlOld.get_parent().remove_child(ctlOld)
		ctlOld.queue_free()
	_arrRoutes.clear()
	_lblTitle = Ui.words(str(dicInfo.title), 29)
	_boxWords.add_child(_lblTitle)
	for varWords: Variant in arrWords:
		var strWords: String = str(varWords[0]) if varWords is Array else str(varWords)
		if not strWords.is_empty():
			_boxWords.add_child(Ui.words(strWords, 18, varWords[1] if varWords is Array else Color.WHITE))
	var arrInfo: Array[Dictionary] = dicInfo.routes
	_lblRoutes.text = "Routes: pick one to see it on the map" if not arrInfo.is_empty() else "No routes: only to fly over"
	for intOne: int in arrInfo.size():
		var btnRoute: Button = Ui.button("", _pick.bind(intOne), 40.0)
		btnRoute.toggle_mode = true
		btnRoute.add_theme_font_size_override("font_size", 17)
		btnRoute.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btnRoute.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btnRoute.text = route_text(arrInfo[intOne])
		btnRoute.tooltip_text = btnRoute.text
		for strState: String in ["font_pressed_color", "font_hover_pressed_color"]:
			btnRoute.add_theme_color_override(strState, Ui.COL_EDGE)
		_grdRoutes.add_child(btnRoute)
		_arrRoutes.append(btnRoute)
	intRoute = intPicked if intPicked < arrInfo.size() else -1
	_show_picked()


static func route_text(dicRoute: Dictionary) -> String:
	return "%s, %.1f miles" % [dicRoute.name, dicRoute.miles] if float(dicRoute.miles) > 0.0 else str(dicRoute.name)


func _pick(intOne: int) -> void:
	intRoute = intOne if intOne != intRoute else -1
	_show_picked()
	route_picked.emit(intRoute)


func _show_picked() -> void:
	for intOne: int in _arrRoutes.size():
		_arrRoutes[intOne].set_pressed_no_signal(intOne == intRoute)
	_picLand.show_map(_dicInfo, intRoute)
