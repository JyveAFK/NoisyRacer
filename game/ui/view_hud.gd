class_name ViewHud
extends Label
## The debug read-out while looking round the island: version, frame rate, place, height, the chosen route
## and the keys. While riding: speed, distance and time round the lap, and the name of the corner ahead.
##
## Drop it in: a Label with nodMain set. F3 shows and hides it; it is hidden at every start.

const FLT_MPH: float = 2.236936
const FLT_MILE: float = 1609.344
## A corner's name shows from this far before its middle until this far after (m).
const FLT_AHEAD: float = 320.0
const FLT_PAST: float = 50.0

@export var nodMain: Main

var _strView: String = ""
var _strRoute: String = ""
## The named corners of the route: {"name", "at": metres round it}.
var _arrCorners: Array[Dictionary] = []


func _ready() -> void:
	nodMain.nodCamera.view_changed.connect(func(strName: String) -> void: _strView = strName)
	nodMain.route_changed.connect(_on_route_changed)


func _on_route_changed(objRoute: RoadRoute, intClosed: int) -> void:
	if objRoute.bolOpen:
		_strRoute = "Free ride: every road is open" if intClosed == 0 else "Free ride: every road of the routes is open"
		_arrCorners = []
		return
	_strRoute = "Route: %s, %.1f miles, about %s a lap, %d roads closed" % [objRoute.strName, objRoute.length() / FLT_MILE, clock(objRoute.fltLapTime), intClosed]
	_arrCorners = nodMain.get_net().objPlaces.corners_on(objRoute)


static func clock(fltSeconds: float) -> String:
	return "%d:%02d" % [floori(fltSeconds / 60.0), floori(fmod(fltSeconds, 60.0))]


func _unhandled_key_input(evInput: InputEvent) -> void:
	var evKey: InputEventKey = evInput as InputEventKey
	if nodMain.bolShowTitle and not nodMain.bolPlaying:
		return
	if evKey != null and evKey.pressed and not evKey.echo and evKey.physical_keycode == KEY_F3:
		visible = not visible
		GameSettings.bolReadout = visible


func _process(_fltDelta: float) -> void:
	if not visible:
		return
	var nodTerrain: NoiseTerrain = nodMain.nodTerrain
	var strBuilding: String = "   building %d" % nodTerrain.get_pending_count() if nodTerrain.is_loading() else ""
	var strLand: String = LandStyle.text_of(nodTerrain.settings.seed) if nodMain.get_place() == null else nodMain.get_place().strName
	var strTop: String = "NoisyRacer, build %s   %s   %d fps%s\n%s" % [
		ProjectSettings.get_setting("application/config/version"), strLand, Engine.get_frames_per_second(), strBuilding, _strRoute]
	if AutoQuality.is_offered():
		strTop += "\nAutomatic quality %s: %s" % ["on" if GameSettings.bolAuto else "off", AutoQuality.words()]
	var nodBike: RoadBike = nodMain.nodBike
	if nodBike.objRoute != null and nodBike.objRoute.bolOpen:
		text = "%s\ntyres %.0f%% warm   road %.0f%% wet\n%.0f mph   gear %d   %s%s\nW S throttle, brakes   A D lean, held while braking for a junction with riding help: turn off there   C rider's view   B get off   N next start   F help   M map   F3 hide   Tab or Esc pause" % [
			strTop, (nodBike.fltTyreHeat if nodBike.bolTyreWarmth else 1.0) * 100.0, nodMain.nodWeather.fltRoadWet * 100.0, absf(nodBike.fltSpeed) * FLT_MPH, nodBike.intGear, nodMain.nodFree.road_name(), _state(nodBike) + _gap()]
		return
	if nodBike.objRoute != null:
		text = "%s\ntyres %.0f%% warm   road %.0f%% wet\n%.0f mph   gear %d   mile %.1f of %.1f   %s   jumps %d%s\nW S throttle, brakes   A D lean   C rider's view   B get off   N next route   F help   M map   F3 hide   Tab or Esc pause" % [
			strTop, (nodBike.fltTyreHeat if nodBike.bolTyreWarmth else 1.0) * 100.0, nodMain.nodWeather.fltRoadWet * 100.0, absf(nodBike.fltSpeed) * FLT_MPH, nodBike.intGear, nodBike.fltAlong / FLT_MILE, nodBike.objRoute.length() / FLT_MILE, clock(nodBike.fltClock), nodBike.intJumps,
			_state(nodBike) + corner_at(nodBike.fltAlong, nodBike.objRoute.length()) + _gap()]
		return
	var nodRide: RideCamera = nodMain.nodRide
	if nodRide.objRoute != null:
		text = "%s\n%.0f mph   mile %.1f of %.1f   %s   jumps %d%s\nB take over on the bike   R stop riding   N next route   Wheel pace (%d%%)   F3 hide" % [
			strTop, nodRide.fltSpeed * FLT_MPH, nodRide.fltAlong / FLT_MILE, nodRide.objRoute.length() / FLT_MILE, clock(nodRide.fltClock), nodRide.intJumps,
			("   in the air" if nodRide.fltAir > 0.15 else "") + corner_at(nodRide.fltAlong, nodRide.objRoute.length()), roundi(nodRide.fltPace * 100.0)]
		return
	var vc3At: Vector3 = nodTerrain.to_world(nodMain.nodCamera.global_position)
	text = "%s\n%s\nx %.0f  z %.0f   height %.0f m   flying at %.0f mph\n%s   1 to 9 viewpoints   Right mouse or Tab look   WASD QE fly   Shift fast   Wheel speed   F3 hide" % [
		strTop, _strView, vc3At.x, vc3At.z, vc3At.y, nodMain.nodCamera.fltSpeed * FLT_MPH, "B ride the bike from here   N next start" if nodMain.bolFree else "B ride the bike   R ride along the route   N next route"]


## The named corner that is coming up or being ridden, if there is one.
func corner_at(fltAlong: float, fltLap: float) -> String:
	for dicCorner: Dictionary in _arrCorners:
		if wrapf(float(dicCorner.at) - fltAlong, -fltLap * 0.5, fltLap * 0.5) > -FLT_PAST and wrapf(float(dicCorner.at) - fltAlong, -fltLap * 0.5, fltLap * 0.5) < FLT_AHEAD:
			return "   " + str(dicCorner.name)
	return ""


## How far in front the ghost is, or who is riding.
func _gap() -> String:
	var strHelp: String = "   help: %s" % GameSettings.help_name(nodMain.nodBike.fltHelp).to_lower() if nodMain.nodBike.is_helped() else ""
	var fltGap: float = nodMain.nodGhost.gap()
	if is_inf(fltGap):
		return strHelp
	return strHelp + "   ghost %.1f s %s" % [absf(fltGap), "in front" if fltGap >= 0.0 else "behind"]


func _state(nodBike: RoadBike) -> String:
	if nodBike.bolCrashed:
		return "   crashed"
	if not nodBike.bolGrounded:
		return "   in the air"
	if nodBike.fltBank > 0.0:
		return "   on the bank"
	return "   on the grass" if nodBike.fltGrip < 0.7 else ""
