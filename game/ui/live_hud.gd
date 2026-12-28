class_name LiveHud
extends VBoxContainer
## Who rides along live (LiveRide), in the upper left corner: each friend in the colour of their bike, with how far away they
## are, or where else they are. Under that who has just come or gone, and what is wrong while there is no connection.
##
## Drop it in: a VBoxContainer under a CanvasLayer, with nodMain set. It stays clear of the debug read-out and of the dials.

const FLT_CORNER: float = 14.0
const INT_TEXT: int = 20
## News stays this long (s).
const FLT_NEWS: float = 5.0
## The distances are worked out again this often (s).
const FLT_EVERY: float = 0.25
const FLT_YARD: float = 0.9144

@export var nodMain: Main

var _dicLines: Dictionary[int, Label] = {}
var _lblNews: Label
var _fltNews: float = 0.0
var _fltWait: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	_lblNews = _line(Color.WHITE)
	nodMain.nodLive.told.connect(func(strWhat: String) -> void:
		_lblNews.text = strWhat
		_fltNews = FLT_NEWS)
	nodMain.nodLive.changed.connect(func() -> void: _fltWait = 0.0)
	visible = false


func _line(colText: Color) -> Label:
	var lblNew: Label = Ui.text("", INT_TEXT)
	lblNew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lblNew.add_theme_color_override("font_color", colText)
	lblNew.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	lblNew.add_theme_constant_override("outline_size", 7)
	add_child(lblNew)
	return lblNew


func _process(fltDelta: float) -> void:
	var nodLive: LiveRide = nodMain.nodLive
	visible = nodLive.is_on() or _fltNews > 0.0
	_fltNews -= fltDelta
	_fltWait -= fltDelta
	if not visible or _fltWait > 0.0:
		return
	_fltWait = FLT_EVERY
	for intNumber: int in _dicLines.keys():
		if not nodLive.dicRiders.has(intNumber):
			_dicLines[intNumber].queue_free()
			_dicLines.erase(intNumber)
	for intNumber: int in nodLive.dicRiders:
		var nodRider: LiveRider = nodLive.dicRiders[intNumber]
		if not _dicLines.has(intNumber):
			_dicLines[intNumber] = _line(nodRider.colRider.lightened(0.35))
			move_child(_lblNews, -1)
		_dicLines[intNumber].text = "%s  %s" % [nodRider.strWho, _where(nodRider)]
	if nodLive.is_on() and nodLive.nodRoom.enmState == LiveRoom.State.WAITING:
		_lblNews.text = nodLive.nodRoom.strTrouble if not nodLive.nodRoom.strTrouble.is_empty() else "Connecting to your friends..."
	elif _fltNews <= 0.0:
		_lblNews.text = "Waiting for friends to join" if nodLive.is_on() and nodLive.dicRiders.is_empty() else ""
	position = Vector2(FLT_CORNER, _top())


## Below what else is in that corner.
func _top() -> float:
	var fltTop: float = FLT_CORNER
	for ctlOther: Control in [nodMain.nodHud.get_node("ViewHud") as Control, nodMain.nodDials as Control]:
		if ctlOther.is_visible_in_tree() and ctlOther.position.y < get_viewport_rect().size.y * 0.3:
			fltTop = maxf(fltTop, ctlOther.position.y + ctlOther.size.y + 8.0)
	return fltTop


func _where(nodRider: LiveRider) -> String:
	if nodRider.dicAbout.is_empty() or int(nodRider.dicAbout.v) != LiveRide.INT_VERSION:
		return "has another version of the game"
	if not nodRider.bolHere:
		return "is on %s" % nodRider.dicAbout.title
	if not nodRider.visible:
		return "is not riding yet" if not bool(nodRider.dicAbout.riding) else "is out of touch"
	var nodYou: Node3D = nodMain.nodBike
	if nodMain.nodBike.objRoute == null:
		nodYou = get_viewport().get_camera_3d()
	if nodYou == null:
		return ""
	var vc3To: Vector3 = nodRider._nodModel.global_position - nodYou.global_position
	var fltFar: float = vc3To.length()
	if fltFar < 5.0:
		return "beside you"
	return "%s %s" % [distance(fltFar), "ahead" if vc3To.dot(-nodYou.global_basis.z) > 0.0 else "behind"]


static func distance(fltMetres: float) -> String:
	return "%d yards" % (roundi(fltMetres / FLT_YARD / 10.0) * 10) if fltMetres < ViewHud.FLT_MILE * 0.25 else "%.1f miles" % (fltMetres / ViewHud.FLT_MILE)
