class_name AboutMenu
extends PanelContainer
## The About card: the game and its version, whose data the maps of real places hold (with each place's position, so
## that its source can be found again), and the licences of Godot and what it is made with.
##
## Drop it in: the title menu makes one, calls open() and listens for `closed`. Credit something new, such as a bike
## model or a sound, by adding a line to ARR_OWN.

signal closed

const COL_FAINT: Color = Color(0.72, 0.8, 0.76)
const INT_TEXT: int = 18
const STR_OSM: String = "https://www.openstreetmap.org/copyright"
const STR_ODBL: String = "https://opendatacommons.org/licenses/odbl/1-0/"
const STR_DATA: String = "Map data © OpenStreetMap contributors"
const STR_LICENCE: String = "Available under the Open Database License"
## What the game itself is made of.
const ARR_OWN: Array[String] = [
	"Made by Jyve.",
	"The island, its roads and the names on them are invented. The bikes, karts, cars, trolleys, houses, trees and everything else to see are the game's own, drawn in code.",
	"The sounds are the game's own too, worked out from nothing: no recordings yet.",
	"The Japanese writing on the signs of Tokyo's streets was drawn with Noto Sans JP, © Adobe, SIL Open Font License 1.1 (openfontlicense.org).",
	"The names over the shops of a British city were drawn with Libre Baskerville, © 2012 The Libre Baskerville Project Authors, SIL Open Font License 1.1 (openfontlicense.org).",
	"The random numbers in the terrain's ground textures and tree colours follow \"Hash Functions for GPU Rendering\" by Mark Jarzynski and Marc Olano, Journal of Computer Graphics Techniques 9(3), 2020 (jcgt.org/published/0009/03/02).",
	"The fine pattern that trees fade with is interleaved gradient noise, from Jorge Jimenez's talk \"Next Generation Post Processing in Call of Duty: Advanced Warfare\", 2014 (iryoku.com).",
]

var _boxText: VBoxContainer
var _scrText: ScrollContainer
var _btnBack: Button
var _btnParts: Button


func _ready() -> void:
	var boxCard: VBoxContainer = Ui.fill_card(self, 860.0)
	boxCard.add_child(Ui.title("About", 34))
	_scrText = ScrollContainer.new()
	_scrText.custom_minimum_size = Vector2(0.0, 560.0)
	_scrText.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scrText.follow_focus = true
	_scrText.focus_mode = Control.FOCUS_ALL # So that the arrow keys and a gamepad scroll it.
	boxCard.add_child(_scrText)
	_boxText = VBoxContainer.new()
	_boxText.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boxText.add_theme_constant_override("separation", 9)
	_scrText.add_child(_boxText)
	_btnBack = Ui.button("Back", func() -> void: closed.emit(), 50.0)
	boxCard.add_child(_btnBack)


## Shows the card, with the map files there are now.
func open() -> void:
	for ctlOld: Node in _boxText.get_children():
		_boxText.remove_child(ctlOld)
		ctlOld.queue_free()
	_fill()
	visible = true
	_scrText.scroll_vertical = 0
	_btnBack.grab_focus.call_deferred()


## The keys that scroll, as the text itself can't be picked.
func _input(evInput: InputEvent) -> void:
	if not is_visible_in_tree() or not (_scrText.has_focus() or _btnBack.has_focus()):
		return
	var intWay: int = int(evInput.is_action_pressed("ui_page_down", true)) - int(evInput.is_action_pressed("ui_page_up", true))
	var fltStep: float = 480.0
	if intWay == 0 and _scrText.has_focus():
		intWay = int(evInput.is_action_pressed("ui_down", true)) - int(evInput.is_action_pressed("ui_up", true))
		fltStep = 60.0
		# At either end the key goes on to the next button, as usual.
		var fltMost: float = _boxText.size.y - _scrText.size.y
		if (intWay > 0 and float(_scrText.scroll_vertical) >= fltMost) or (intWay < 0 and _scrText.scroll_vertical <= 0):
			return
	if intWay != 0:
		get_viewport().set_input_as_handled()
		_scrText.scroll_vertical += roundi(fltStep * float(intWay))


func _fill() -> void:
	_head("%s, version %s" % [ProjectSettings.get_setting("application/config/name"), ProjectSettings.get_setting("application/config/version")])
	for strLine: String in ARR_OWN:
		_line(strLine)

	_head("Maps of real places")
	_line(STR_DATA)
	_line("%s (openstreetmap.org/copyright)" % STR_LICENCE)
	_link("openstreetmap.org/copyright", STR_OSM)
	_link("opendatacommons.org/licenses/odbl/1-0", STR_ODBL)
	_line("A map file is a database made from OpenStreetMap's and those named below. You may have it, use it, change it and pass it on, under the same licence and with its credits. To save one: Change map on the title screen, then %s. Its roads and buildings were changed to fit the game, and none of those named made or approved it." % ("Download the file" if GameSettings.is_handheld() or GameSettings.in_browser() else "Download the file, or Show the file"))
	var arrFiles: Array[String] = PlaceMap.files()
	for strFile: String in arrFiles:
		_show_place(PlaceMap.about(PlaceMap.STR_FOLDER.path_join(strFile)))
	if arrFiles.is_empty():
		_line("No map of a real place is here yet. None comes with the game; Change map on the title screen finds those of the server.", COL_FAINT)

	_head("Godot Engine")
	_line("Made with Godot Engine %s, godotengine.org, under this licence:" % Engine.get_version_info().string)
	_line(Engine.get_license_text().strip_edges(), COL_FAINT, 15)
	_btnParts = Ui.button("Show what Godot is made with, and its licences", _show_parts)
	_btnParts.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_boxText.add_child(_btnParts)


## What a map file says about itself (PlaceMap.about()).
func _show_place(dicAbout: Dictionary) -> void:
	if dicAbout.is_empty():
		return
	_line("Based on %s" % str(dicAbout.get("based_on", dicAbout.get("name", "a real place"))), Ui.COL_EDGE, 21)
	var arrLines: Array[String] = place_lines(dicAbout)
	for strLine: String in arrLines:
		_line(strLine, COL_FAINT, 16)


## The small print of a map file: where its middle is, how old its data is, and who else it is from.
static func place_lines(dicAbout: Dictionary) -> Array[String]:
	var arrLines: Array[String] = []
	if (dicAbout.get("lat") is float or dicAbout.get("lat") is int) and (dicAbout.get("lon") is float or dicAbout.get("lon") is int):
		var fltNorth: float = float(dicAbout.lat)
		var fltEast: float = float(dicAbout.lon)
		var strSize: String = ""
		var varStep: Variant = dicAbout.get("step")
		if (varStep is float or varStep is int) and dicAbout.get("wide") is float and dicAbout.get("long") is float:
			strSize = ", %.1f by %.1f km" % [(float(dicAbout.wide) - 1.0) * float(varStep) / 1000.0, (float(dicAbout.long) - 1.0) * float(varStep) / 1000.0]
		arrLines.append("Middle of the map: %.5f° %s, %.5f° %s%s" % [absf(fltNorth), "north" if fltNorth >= 0.0 else "south", absf(fltEast), "east" if fltEast >= 0.0 else "west", strSize])
	if dicAbout.has("release"):
		arrLines.append("Map data of %s" % str(dicAbout.release) + (", read on %s" % str(dicAbout.read) if dicAbout.has("read") else ""))
	if dicAbout.get("credits") is Array:
		for varLine: Variant in dicAbout.credits:
			if not (str(varLine).begins_with("Map data ©") or str(varLine).begins_with("Available under the Open Database")): # (Those are above.)
				arrLines.append(str(varLine))
	if not str(dicAbout.get("warning", "")).is_empty():
		arrLines.append(str(dicAbout.warning))
	return arrLines


## Godot's own list of the software in it. Long, so only when asked for.
func _show_parts() -> void:
	_btnParts.visible = false
	_scrText.grab_focus()
	for dicPart: Dictionary in Engine.get_copyright_info():
		var arrText: Array[String] = []
		for dicPiece: Dictionary in dicPart.parts:
			arrText.append("© %s. Licence: %s" % ["\n© ".join(dicPiece.copyright as Array), dicPiece.license])
		_line(str(dicPart.name), Color.WHITE, 16)
		_line("\n".join(arrText), COL_FAINT, 13)
	var dicLicences: Dictionary = Engine.get_license_info()
	for strLicence: String in dicLicences:
		_line(strLicence, Color.WHITE, 16)
		_line(str(dicLicences[strLicence]).strip_edges(), COL_FAINT, 13)


func _head(strText: String) -> void:
	if _boxText.get_child_count() > 0:
		_boxText.add_child(HSeparator.new())
	_boxText.add_child(Ui.text(strText, 25))


func _line(strText: String, colText: Color = Color.WHITE, intSize: int = INT_TEXT) -> void:
	var lblLine: Label = Ui.text(strText, intSize)
	lblLine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lblLine.add_theme_color_override("font_color", colText)
	_boxText.add_child(lblLine)


func _link(strText: String, strAddress: String) -> void:
	var lnkNew: LinkButton = LinkButton.new()
	lnkNew.text = strText
	lnkNew.uri = strAddress
	lnkNew.add_theme_font_size_override("font_size", INT_TEXT)
	lnkNew.add_theme_color_override("font_color", Ui.COL_EDGE)
	lnkNew.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lnkNew.focus_mode = Control.FOCUS_ALL
	_boxText.add_child(lnkNew)
