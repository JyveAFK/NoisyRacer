class_name Main
extends Node3D
## The main scene: once the island is known, starts the camera at the first viewpoint, before any
## ground is built, so the ground there is built first; then draws the roads and closes the ones the
## chosen route does not use. Then the title screen, over a slow camera; it also pauses the game, and
## uses the player's options (GameSettings) on the scene.
##
## Drop it in: the root of game/main.tscn. The sun, sky, cameras, roads and terrain are nodes of their
## own there, to adjust in the editor; this only connects them.
##
## Keys once past the title screen: Esc (Start on a gamepad, the button of TouchControls, or going back on
## Android) pauses, and so does Tab on the bike or riding along. B gets on the bike at the start of the route (or takes over where the ride along is) and off
## again, R rides along the route and stops again, N picks the next route. F changes how much help you get:
## none, easy, or the bike by itself (auto). In a time trial or a race (RaceEvent) B, R and N do nothing. On a free ride (bolFree) B gets on at the road nearest to the camera, N
## goes to the next start and R does nothing. M goes from the whole route on the map to the road ahead, to no map.

## In the worst weather: how much of the sky is cloud, and how many times thicker the haze is.
const FLT_BAD_CLOUDS: float = 0.8
const FLT_BAD_FOG: float = 9.0
## Joining a friend on a free ride: while the ground is made, the start moves along with them this often (s).
const FLT_FOLLOW: float = 1.0

## Another route, or on a free ride another start (with bolOpen in it, and 0).
signal route_changed(objRoute: RoadRoute, intClosed: int)

@export var nodTerrain: NoiseTerrain
@export var nodCamera: FlyCamera
@export var nodRide: RideCamera
@export var nodBike: RoadBike
@export var nodGhost: GhostRider
@export var nodFriend: FriendGhost
@export var nodShare: GhostShare
@export var nodLive: LiveRide
@export var nodStats: RideStats
@export var nodRace: RaceEvent
@export var nodRoads: RoadView
@export var nodSides: RoadSideView
@export var nodTowns: TownView
@export var nodStart: StartArea
@export var nodPits: PitView
@export var nodBarriers: RaceBarriers
@export var nodFree: FreeRide
@export var nodSun: DirectionalLight3D
@export var nodSky: WorldEnvironment
@export var nodClouds: NoiseTerrainSky
@export var nodWeather: Weather
@export var nodTitle: TitleCamera
@export var nodLoading: LoadingScreen
@export var nodHud: CanvasLayer
@export var nodMap: RouteMap
@export var nodDials: BikeDials
@export var nodMenus: CanvasLayer
## Off: straight to the fly camera, with the scene as it is saved and none of the player's settings.
## The tools do this, so they give the same result on any computer.
@export var bolShowTitle: bool = true

## The web build: lighter settings to start with. AUTO: by itself in a browser. ON: on a computer too, to try it there; it then
## keeps its settings in a file of its own. OFF: a browser gets the same as a computer. Players can still change the options, and
## what they pick is kept. Colours are as on a computer everywhere (colour.gdshaderinc), so that needs no switch.
enum WebBuild { AUTO, ON, OFF }
@export_group("Web build")
@export var enmWebBuild: WebBuild = WebBuild.AUTO
## On a phone's browser this, the detail, sharpness and smooth edges are as low as in the app.
@export_enum("Low", "Medium", "Normal") var intWebClouds: int = 0
## How far one sees: one of GameSettings.ARR_DETAIL_NAMES.
@export_enum("Low", "Normal", "High", "Phone") var intWebDetail: int = 0
## Sharpness: the share of the screen's own pixels (render scale).
@export_range(0.3, 1.0, 0.05) var fltWebSharp: float = 0.8
@export var bolWebSmoothEdges: bool = false
## Changes clouds, sharpness and smooth edges during the ride (AutoQuality): less when frames are slow, more when there is
## room. They are then only where it starts. Off: they stay as set here.
@export var bolWebAutoQuality: bool = true
## The frame rate it tries to hold. A lower frame limit in the options counts instead.
@export_range(20, 120, 1, "suffix:fps") var intWebTargetFps: int = 60
## It never goes below this sharpness.
@export_range(0.3, 1.0, 0.05) var fltWebLowestSharp: float = 0.5
@export_group("")

## A map file of a real place to load instead of the island (PlaceMap). With the title screen it is the
## player's choice; a tool can set it before adding this to the tree.
var strPlacePath: String = ""
## Why that file could not be used, if it could not.
var strPlaceFault: String = ""
## The season the island is dressed for. With the title screen it is the player's choice; a tool can set it before
## adding this to the tree.
var enmSeason: Seasons.Season = Seasons.Season.SUMMER
## Every road is open, and there is no route: FreeRide. With the title screen it is the player's choice; a tool can
## set it before adding this to the tree.
var bolFree: bool = false
## The chosen route's number in RoadNet.arrRoutes; on a free ride, the start's in RoadNet.starts().
var intRoute: int = 0
## It is ridden backwards, if it can be: ask chosen_route() for the route itself. With the title screen it is the player's
## choice; a tool can set it before choose_route().
var bolBack: bool = false
## Past the title screen.
var bolPlaying: bool = false

## What Start or "Look round" on the title card asked for before the scene had to be loaded again; done once it is. Kept when the
## scene goes.
enum After { TITLE, RIDE, LOOK }
static var enmAfter: After = After.TITLE
## The title screen opens on the campaign's card: an event of it was ridden just before.
var _bolToCampaign: bool = false

## The title or pause menu on screen, if there is one.
var _ctlMenu: Control = null
## What to do once the loading screen goes.
var _cbReady: Callable = Callable()
## Above 0 while the start moves along with a friend: until the next time (s).
var _fltFollow: float = 0.0
## The tree setting this island was loaded with.
var _intTrees: int = 0
## And the map file, or "" for the island.
var _strPlace: String = ""
## When that file was last changed: a newer one of the same name has to be loaded.
var _intPlaceTime: int = 0
var _fltShadows: float = 0.0
var _fltCast: float = 0.0
var _fltSunShade: float = 0.0
var _fltNear: float = 0.0
var _fltFar: float = 0.0
## The clouds and the haze of a fair day, as they are in the scene.
var _fltFairClouds: float = 0.0
var _fltFairFog: float = 0.0
## Frames until the roads copy the light from the ground, and whether the street lamps are lit in it (use_time()).
var _intShareIn: int = 0
var _fltLamps: float = 0.0
## Web and phones only: gets the shaders made behind the loading screen.
var _nodWarmup: ShaderWarmup = null
var _nodTimings: LoadTimings = LoadTimings.new()


## Before the terrain starts: the island and the settings that shape it.
func _enter_tree() -> void:
	LoadTimings.begin("Loading")
	_fltFairClouds = nodClouds.cloud_coverage
	_fltFairFog = nodSky.environment.fog_density
	if not bolShowTitle:
		_use_season()
		_use_place()
		return
	GameSettings.setup(web_start())
	Campaign.mind_locks()
	enmSeason = GameSettings.season()
	_use_season()
	nodTerrain.settings = nodTerrain.settings.duplicate() as NoiseTerrainSettings
	_strPlace = GameSettings.strPlace
	if _strPlace.is_empty():
		nodTerrain.settings = IslandBuilder.for_seed(nodTerrain.settings as IslandSettings, GameSettings.intSeed)
	else:
		nodTerrain.settings.seed = GameSettings.intSeed
	bolFree = GameSettings.bolFree
	strPlacePath = PlaceMap.STR_FOLDER.path_join(_strPlace) if not _strPlace.is_empty() else ""
	_use_place()
	if is_nan(GameSettings.fltTide) or LiveRide.strRide.is_empty():
		GameSettings.fltTide = PlaceSettings.any_tide()
	use_tide(GameSettings.fltTide)
	_intTrees = GameSettings.intTrees
	var dicTerrain: Dictionary = GameSettings.ARR_TREE_TERRAIN[_intTrees]
	for strSetting: String in dicTerrain:
		nodTerrain.set(strSetting, dicTerrain[strSetting])
	if _intTrees == GameSettings.INT_TREES_PHONE:
		nodTerrain.water_material = ShaderMaterial.new()
		nodTerrain.water_material.shader = load("res://game/shaders/sea_light.gdshader") as Shader


## What the web build starts with, for GameSettings.setup(). Empty: this is not the web build.
func web_start() -> Dictionary[String, Variant]:
	if enmWebBuild == WebBuild.OFF or (enmWebBuild == WebBuild.AUTO and not GameSettings.in_browser()):
		return {}
	return {"clouds": intWebClouds, "detail": intWebDetail, "sharp": fltWebSharp, "smooth": bolWebSmoothEdges,
		"auto": bolWebAutoQuality, "target_fps": intWebTargetFps, "lowest_sharp": fltWebLowestSharp}


func _use_season() -> void:
	Seasons.dress(enmSeason, nodTerrain, nodSides.matSides, nodRoads.matRoad)
	nodWeather.enmSeason = enmSeason


## The land of a real place, if one is chosen. If its file is no good: the island as usual.
func _use_place() -> void:
	if not strPlacePath.is_empty():
		_intPlaceTime = FileAccess.get_modified_time(strPlacePath)
		var objPlace: PlaceMap = PlaceMap.open(strPlacePath, bolFree)
		strPlaceFault = objPlace.strFault
		if strPlaceFault.is_empty():
			nodTerrain.settings = PlaceSettings.make(nodTerrain.settings as IslandSettings, objPlace)
		else:
			push_warning("Main: %s could not be used: %s" % [strPlacePath, strPlaceFault])
	var matGround: ShaderMaterial = nodTerrain.terrain_material as ShaderMaterial # (Kept when the scene is loaded again.)
	nodSides.matSides.set_shader_parameter("sea_level", nodTerrain.settings.sea_level)
	matGround.set_shader_parameter("beach_top", (nodTerrain.settings as IslandSettings).fltBeachTop)
	matGround.set_shader_parameter("sand_place", Vector4.ZERO) # None, but for the beaches of a real place.
	matGround.set_shader_parameter("paved_place", Vector4.ZERO)
	if nodTerrain.settings is PlaceSettings:
		(nodTerrain.settings as PlaceSettings).show_sand(matGround)


## How high the sea is (m from the middle), at a place that has a tide. Changes at once.
func use_tide(fltTide: float) -> void:
	GameSettings.fltTide = fltTide
	if nodTerrain.settings is PlaceSettings and (nodTerrain.settings as PlaceSettings).has_tide():
		nodTerrain.settings.tide = fltTide


func _ready() -> void:
	# The terrain may already have begun: its _ready() ran before this one.
	nodTerrain.stage_started.connect(_on_stage)
	nodCamera.set_active(true)
	nodLoading.finished.connect(_on_loaded)
	nodWeather.sky_changed.connect(use_time)
	nodRace.finished.connect(_on_finished)
	add_child(_nodTimings)
	if not bolShowTitle:
		return
	if ShaderWarmup.is_needed():
		_nodWarmup = ShaderWarmup.new()
		add_child(_nodWarmup)
		nodLoading.nodWarmup = _nodWarmup
	_fltShadows = nodSun.directional_shadow_max_distance
	_fltCast = nodTerrain.tree_cast_strength
	_fltSunShade = nodTerrain.tree_sun_shade_strength
	BikeSetup.put_on(nodBike, GameSettings.intBike as MotorbikeController.Class)
	_fltNear = nodBike.fltChaseNear
	_fltFar = nodBike.fltChaseFar
	GameSettings.fltZoomMiles = nodMap.fltZoomMiles
	nodSky.environment = nodSky.environment.duplicate(true) as Environment
	nodHud.visible = false
	nodShare.setup()
	nodLive.setup()
	if AutoQuality.is_offered():
		var nodAuto: AutoQuality = AutoQuality.new()
		nodAuto.cbRiding = func() -> bool: return bolPlaying and _ctlMenu == null and not nodLoading.is_covering()
		nodAuto.changed.connect(use_quality)
		add_child(nodAuto)
	use_options()
	use_time()


func _on_stage(intStep: int, _intTotal: int, _strTitle: String) -> void:
	if intStep > 1:
		LoadTimings.step_done("Land and roads" if intStep == 2 else "Trees")
	if intStep == 3: # The island is prepared; the ground comes next.
		nodRoads.show_roads(get_net())
		nodSides.show_sides(get_net())
		nodSides.share_look(0.0)
		nodTowns.show_towns(get_net())
		if bolShowTitle:
			if can_ride():
				nodStats.prepare(get_net())
				nodRace.objRecords.prepare(get_net(), (nodTerrain.settings as IslandSettings).file_key())
			choose_wanted()
			_know_map()
			if not _go_straight_on() and not _go_on():
				_to_title()
				_warm_up(false)
			LoadTimings.step_done("Roads and towns put in the scene")
			if get_place() == null:
				IslandMap.tidy(nodTerrain.settings.seed)
		else:
			nodCamera.go_to_view(0)
			choose_route(0)


func get_net() -> RoadNet:
	return (nodTerrain.settings as IslandSettings).objRoads


## The real place this land is, or null on an island made from a seed.
func get_place() -> PlaceMap:
	var resPlace: PlaceSettings = nodTerrain.settings as PlaceSettings
	return resPlace.objPlace if resPlace != null else null


## A map file without a route has nothing to ride: only the fly camera.
func has_routes() -> bool:
	return get_net() != null and not get_net().arrRoutes.is_empty()


## There are roads: routes to race, or on a free ride any of them.
func can_ride() -> bool:
	return has_routes() if not bolFree else get_net() != null and not get_net().arrRoads.is_empty()


## What there is to choose from: the routes, or on a free ride the places to start.
func route_names() -> Array[String]:
	var arrNames: Array[String] = []
	if can_ride() and bolFree:
		for dicStart: Dictionary in get_net().starts():
			arrNames.append(str(dicStart.name))
	elif can_ride():
		for objRoute: RoadRoute in get_net().arrRoutes:
			arrNames.append(objRoute.strName)
	return arrNames


## The route last picked for this land: on the island by number, in a real place by name (or its first).
func wanted_route() -> int:
	if get_place() == null and not nodTerrain.settings is LakeSettings:
		return GameSettings.intRoute
	return maxi(route_names().find(GameSettings.strPlaceRoute), 0)


## The route to race on: the one with the number intRoute, or that backwards.
func chosen_route() -> RoadRoute:
	var objRoute: RoadRoute = get_net().arrRoutes[intRoute]
	return objRoute.objBack if bolBack and objRoute.objBack != null else objRoute


## Is that the way round now? Not on a free ride, nor where the route can only be ridden one way.
func is_back() -> bool:
	return has_routes() and not bolFree and chosen_route().bolBack


## The route and the way round that were last picked on the title card.
func choose_wanted() -> void:
	bolBack = GameSettings.bolBack
	choose_route(wanted_route())


func choose_route(intWanted: int) -> void:
	var objNet: RoadNet = get_net()
	nodStart.visible = has_routes() and not bolFree
	if not can_ride():
		return
	objNet.objPace = nodBike.pace()
	if bolFree:
		_choose_start(intWanted)
		return
	nodFree.stop()
	intRoute = posmod(intWanted, objNet.arrRoutes.size())
	var objRoute: RoadRoute = chosen_route()
	objRoute.use_pace(objNet.objPace)
	if bolShowTitle:
		objRoute.prepare_slower()
	nodBarriers.bolDetours = get_place() != null
	route_changed.emit(objRoute, nodBarriers.close_for(objNet, objRoute))
	nodStart.stand_at(objRoute, get_net().is_dual_at(objRoute.at(0.0)))
	nodGhost.prepare(objRoute)
	if bolShowTitle: # (The tools send and load nothing.)
		nodShare.prepare(objRoute)
	if nodRide.objRoute != null:
		nodRide.start(objRoute)
	if nodBike.objRoute != null:
		nodBike.start(objRoute)


## Another class of bike, or the sidecar, or the same one tuned differently: the route's speeds, lap time and ghosts are then its own.
func choose_bike(enmClass: MotorbikeController.Class) -> void:
	BikeSetup.put_on(nodBike, enmClass)
	if can_ride():
		choose_route(intRoute)


## A free ride: from this one of RoadNet.starts(), with every road open (but the stubs in a big city's map: RoadNet.is_shut()).
func _choose_start(intWanted: int) -> void:
	var arrStarts: Array[Dictionary] = get_net().starts()
	intRoute = posmod(intWanted, arrStarts.size())
	nodBarriers.open_all()
	nodBarriers.close_ends(get_net())
	var intShut: int = nodBarriers.close_stubs(get_net())
	nodRide.stop()
	route_changed.emit(nodFree.start_at(get_net(), arrStarts[intRoute]), intShut)
	if nodBike.objRoute != null:
		nodBike.start(nodFree.objRoute, nodFree.fltStart)


## Riding freely or round the route from now on. In a real place the roads for that may have to be loaded first
## (needs_loading()); then this does nothing yet.
func set_free(bolOn: bool) -> void:
	if needs_loading():
		return
	bolFree = bolOn
	choose_wanted()


func ride(bolOn: bool) -> void:
	if bolOn:
		nodBike.stop()
		nodCamera.set_active(false)
		nodRide.start(chosen_route())
	else:
		_fly_from(nodRide)
		nodRide.stop()


## Gets on the bike: where the ride along is, or at the start, or with bolHere on a free ride at the road nearest to the
## camera, facing the way it looks.
func ride_bike(bolOn: bool, bolHere: bool = false) -> void:
	if not bolOn:
		_fly_from(nodBike.nodCamera)
		nodBike.stop()
		return
	var vc3Seen: Vector3 = nodTerrain.to_world(nodCamera.global_position)
	var vc3Looks: Vector3 = -nodCamera.global_basis.z
	nodCamera.set_active(false)
	if bolFree:
		if bolHere:
			nodFree.start_near(get_net(), Vector2(vc3Seen.x, vc3Seen.z), Vector2(vc3Looks.x, vc3Looks.z))
		else:
			nodFree.start_at(get_net(), get_net().starts()[intRoute])
		nodBike.start(nodFree.objRoute, nodFree.fltStart, 0.0, nodLive.start_line() if not bolHere else 0.0)
	elif nodRide.objRoute != null:
		nodBike.start(nodRide.objRoute, nodRide.fltAlong, nodRide.fltSpeed)
		nodRide.stop()
	else:
		nodBike.start(chosen_route(), 0.0, 0.0, nodLive.start_line())


## On the bike just behind the friend who rides freely now (LiveRide.to_ride_with()), and as fast as they go. False if there is none.
func ride_behind_friend() -> bool:
	var nodAhead: LiveRider = nodLive.to_ride_with()
	if nodAhead == null:
		return false
	var vc3Way: Vector3 = -nodAhead.bike().global_basis.z
	nodCamera.set_active(false)
	nodFree.start_behind(get_net(), nodAhead.place(), Vector2(vc3Way.x, vc3Way.z), nodLive.gap())
	# Not faster than the road allows there: they may have braked for a bend already.
	var fltFast: float = nodAhead.vc3Going.length() if nodAhead.intDoing == 0 else 0.0
	nodBike.start(nodFree.objRoute, nodFree.fltStart, minf(fltFast, nodFree.objRoute.speed_at(nodFree.fltStart) * 0.9), nodLive.start_line())
	return true


## To the land, route, season, weather and light of a friend who rides live (LiveRide.read_about()), loading it if need be, and back
## to the title card, or with bolRide straight on to ride: behind them if they are on a free ride. Gives back "" or why it can't be done.
func join_friend(dicAbout: Dictionary, bolRide: bool = false) -> String:
	var bolCampaign: bool = Campaign.is_on()
	Campaign.leave()
	var strWrong: String = LiveRide.take(dicAbout)
	if not strWrong.is_empty():
		return strWrong
	if needs_loading():
		LiveRide.bolStraightOn = bolRide
		get_tree().paused = false # (A map can have come while the pause card was up.)
		get_tree().reload_current_scene()
		return ""
	if bolCampaign: # (Back on the player's own bike.)
		BikeSetup.put_on(nodBike, GameSettings.intBike as MotorbikeController.Class)
	set_free(GameSettings.bolFree)
	use_options()
	use_time()
	LiveRide.bolStraightOn = bolRide
	if not _go_straight_on():
		_open_title()
	return ""


## Past the title card to a friend, if that was asked for and they can be seen riding, or to the grid of their race, or the start of their route.
func _go_straight_on() -> bool:
	if not LiveRide.bolStraightOn or (nodLive.to_ride_with() == null and not nodLive.has_race() and not nodLive.rides_route()):
		return false
	start_ride()
	return true


func _fly_from(nodSeen: Camera3D) -> void:
	nodCamera.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, nodSeen.global_rotation.y, 0.0)), nodSeen.global_position + Vector3(0.0, 3.0, 0.0))
	nodCamera.set_active(true)


func _unhandled_key_input(evInput: InputEvent) -> void:
	var evKey: InputEventKey = evInput as InputEventKey
	if bolShowTitle and (not bolPlaying or nodLoading.is_covering()):
		return
	if evKey == null or not evKey.pressed or evKey.echo or not can_ride() or nodTerrain.get_cell_count() == 0:
		return
	if evKey.physical_keycode == KEY_R and not bolFree and not nodRace.is_on():
		ride(nodRide.objRoute == null)
	elif evKey.physical_keycode == KEY_B and not nodRace.is_on():
		ride_bike(nodBike.objRoute == null, true)
	elif evKey.physical_keycode == KEY_N and not nodRace.is_on():
		choose_route(intRoute + 1)
	elif evKey.physical_keycode == KEY_F and nodBike.objRoute != null and nodRace.enmState != RaceEvent.State.FINISHED:
		nodBike.fltHelp = RoadBike.next_help(nodBike.fltHelp) if not Campaign.is_on() else Campaign.next_help()
		if bolShowTitle:
			GameSettings.fltHelp = nodBike.fltHelp
			GameSettings.save_settings()
	elif evKey.physical_keycode == KEY_M:
		GameSettings.intMap = posmod(GameSettings.intMap + 1, RouteMap.View.size())
		nodMap.show_view(GameSettings.intMap as RouteMap.View)
		if bolShowTitle:
			GameSettings.save_settings()


# ---------------------------------------------------------------- the title screen and the pause menu

## Back to the slow camera; the menu comes once the ground there is ready.
func _to_title() -> void:
	if nodLive.nodRoom != null:
		nodLive.stop_fetching()
	_nodTimings.stop()
	bolPlaying = false
	nodHud.visible = false
	nodRace.stop()
	nodPits.show_for(null)
	nodBike.stop()
	nodRide.stop()
	nodCamera.set_active(false)
	nodTitle.start()
	_cbReady = _open_title


func _open_title() -> void:
	if _go_straight_on(): # (They were not heard of yet when the roads were there.)
		return
	LiveRide.bolStraightOn = false
	Campaign.mind_locks()
	if nodBike.enmClass != GameSettings.intBike:
		_use_choices()
	var ctlTitle: TitleMenu = TitleMenu.new()
	ctlTitle.nodMain = self
	ctlTitle.bolCampaign = _bolToCampaign
	_bolToCampaign = false
	ctlTitle.campaign_pressed.connect(func() -> void:
		_use_choices()
		leave_title(After.RIDE))
	ctlTitle.ride_pressed.connect(leave_title.bind(After.RIDE))
	ctlTitle.look_pressed.connect(leave_title.bind(After.LOOK))
	ctlTitle.time_changed.connect(use_time)
	ctlTitle.route_changed.connect(func() -> void: choose_wanted())
	ctlTitle.bike_changed.connect(func() -> void:
		nodBike.fltHelp = GameSettings.fltHelp
		choose_bike(GameSettings.intBike as MotorbikeController.Class))
	ctlTitle.bike_painted.connect(func() -> void: BikeSetup.put_on(nodBike, nodBike.enmClass))
	ctlTitle.free_changed.connect(func() -> void: set_free(GameSettings.bolFree))
	ctlTitle.options_changed.connect(use_options)
	_show_menu(ctlTitle)


## Everything in GameSettings about what to ride changed at once: the bike, its help, the route, the weather and the light follow, as far as
## that goes without loading.
func _use_choices() -> void:
	BikeSetup.put_on(nodBike, GameSettings.intBike as MotorbikeController.Class)
	use_options()
	use_time()
	if needs_loading():
		return
	bolFree = GameSettings.bolFree
	choose_wanted()


## From the title card on the bike, or to the fly camera. Loads what that needs first; then it goes on by itself.
func leave_title(enmWhat: After) -> void:
	if needs_loading():
		enmAfter = enmWhat
		get_tree().reload_current_scene()
		return
	if bolFree != GameSettings.bolFree: # (Picked while something else had to be loaded, which was then taken back.)
		set_free(GameSettings.bolFree)
	if enmWhat == After.RIDE and can_ride():
		if intRoute != posmod(wanted_route(), route_names().size()) or bolBack != GameSettings.bolBack:
			choose_wanted()
		start_ride()
	else:
		look_round()


## Goes on with what the title card asked for before this was loaded. If the map was no good, the card comes back and says so.
func _go_on() -> bool:
	var enmWhat: After = enmAfter
	enmAfter = After.TITLE
	if enmWhat == After.TITLE or not strPlaceFault.is_empty():
		return false
	leave_title(enmWhat)
	return true


## Has the menus know what this map is like (MapInfo), if they don't yet.
func _know_map() -> void:
	if not strPlaceFault.is_empty():
		return
	if get_place() != null:
		if not MapInfo.of_place(_strPlace).is_empty():
			return
		await MapInfo.make_place(_strPlace)
	else:
		if not MapInfo.of_island(nodTerrain.settings.seed).is_empty():
			return
		await MapInfo.make_island(nodTerrain.settings as IslandSettings)
	if _ctlMenu is TitleMenu:
		(_ctlMenu as TitleMenu).refresh()


## On the bike at the start of the chosen route, once the ground there is ready: for a time trial or a race, if that was
## picked, and otherwise to ride as long as one likes. A free ride with a friend who is riding already starts just behind them, unless
## bolFromStart.
func start_ride(bolFromStart: bool = false) -> void:
	LiveRide.bolStraightOn = false
	_count_left()
	_start_playing()
	nodRide.stop()
	nodRace.stop()
	if Campaign.is_on():
		Campaign.try_again()
		nodBike.fltHelp = GameSettings.fltHelp
	var bolBehind: bool = not bolFromStart and ride_behind_friend()
	if not bolBehind:
		ride_bike(true)
	if not bolFree:
		nodRace.prepare(GameSettings.intEvent as RaceEvent.Kind, GameSettings.intLaps, GameSettings.fltRivals, GameSettings.bolStops, nodLive.new_race() if nodLive.is_on() and not Campaign.is_on() else null)
	nodPits.show_for(nodRace.objRoute if nodRace.bolStops else null)
	_use_ghosts()
	nodBike.set_process(false)
	_fltFollow = FLT_FOLLOW if bolBehind else 0.0
	_cbReady = func() -> void:
		if bolBehind:
			ride_behind_friend() # Where they are by now.
		_fltFollow = 0.0
		nodBike.set_process(true)
		nodRace.go()
		_nodTimings.watch()
	nodLoading.cover(bolBehind)
	_warm_up(true)


## Behind the loading screen, on the way to a friend who rides on: the bike waits where they are now, so that the ground is made there.
func _follow_friend(fltDelta: float) -> void:
	_fltFollow -= fltDelta
	if _fltFollow > 0.0:
		return
	_fltFollow = FLT_FOLLOW
	if ride_behind_friend():
		nodBike.set_process(false)


## Has everything that was not drawn yet drawn once behind the loading screen, on the web and phones.
func _warm_up(bolRide: bool) -> void:
	if _nodWarmup != null:
		_nodWarmup.start(self, bolRide, nodBike.nodModel.bolHeadlight)


## No ghosts among rivals.
func _use_ghosts() -> void:
	nodGhost.bolOn = GameSettings.bolGhost and not nodRace.is_race()
	nodFriend.bolOn = not nodRace.is_race()


## Over the line for the last time: the flag first, and then the results, if nobody left in between.
func _on_finished() -> void:
	if not bolShowTitle:
		return
	if Campaign.is_on(): # (Now, as the player may leave before the results.)
		Campaign.record(nodRace)
	var intEvent: int = nodRace.intEvent
	await get_tree().create_timer(RaceHud.FLT_FLAG_TIME, false).timeout
	if intEvent != nodRace.intEvent or nodRace.enmState != RaceEvent.State.FINISHED:
		return
	var ctlResults: ResultsCard = ResultsCard.new()
	ctlResults.nodRace = nodRace
	ctlResults.again_pressed.connect(start_ride)
	ctlResults.title_pressed.connect(_leave_for_title)
	_show_menu(ctlResults)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## An event of the campaign that is given up on the way counts as a try.
func _count_left() -> void:
	if Campaign.is_on() and nodRace.enmState == RaceEvent.State.RUNNING and nodRace.objPlayer.progress() > RaceEvent.FLT_NOTE:
		Campaign.count_left()


func _leave_for_title() -> void:
	_count_left()
	_show_menu(null)
	_to_title()
	if Campaign.is_on():
		Campaign.leave()
		_bolToCampaign = true
		_use_choices()
	nodLoading.cover()


func look_round() -> void:
	_start_playing()
	nodCamera.set_active(true)
	nodCamera.go_to_view(0)
	nodLoading.cover()
	_warm_up(false)


func _start_playing() -> void:
	LoadTimings.begin("Leaving the title")
	_show_menu(null)
	nodTitle.stop()
	bolPlaying = true
	use_time() # The clock may have moved on; from here the light stays as it is.
	nodHud.visible = true


func pause() -> void:
	var ctlPause: PauseMenu = PauseMenu.new()
	ctlPause.bolRiding = nodBike.objRoute != null
	ctlPause.bolFree = bolFree
	ctlPause.bolGoesOn = nodRace.is_live()
	ctlPause.strEvent = RaceEvent.ARR_KIND_NAMES[nodRace.enmKind].to_lower() if nodRace.is_on() else ""
	if can_ride(): # Without, the card has no numbers.
		ctlPause.nodStats = nodStats
		ctlPause.strLand = (nodTerrain.settings as IslandSettings).title()
		ctlPause.strRoute = chosen_route().strName if not bolFree else ""
		ctlPause.intBike = nodBike.enmClass
		ctlPause.bolWet = nodWeather.grip() < RoadBike.FLT_WET_LAP
		nodStats.save()
	ctlPause.resume_pressed.connect(_show_menu.bind(null))
	ctlPause.restart_pressed.connect(start_ride.bind(nodBike.objRoute != null))
	ctlPause.title_pressed.connect(_leave_for_title)
	ctlPause.options_changed.connect(use_options)
	_show_menu(ctlPause)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if nodRace.is_live(): # The others don't wait: it only rolls on without a hand on it.
		nodBike.bolInputEnabled = false
	else:
		get_tree().paused = true


## Puts this menu up in place of the one there, or none.
func _show_menu(ctlNew: Control) -> void:
	get_tree().paused = false
	if _ctlMenu != null:
		_ctlMenu.queue_free()
	_ctlMenu = ctlNew
	if ctlNew == null and nodRace.is_live() and nodRace.enmState != RaceEvent.State.FINISHED:
		nodBike.bolInputEnabled = true
	if ctlNew != null:
		nodMenus.add_child(ctlNew)


func _on_loaded() -> void:
	var cbNext: Callable = _cbReady
	_cbReady = Callable()
	if cbNext.is_valid():
		cbNext.call()


func can_pause() -> bool:
	return bolShowTitle and bolPlaying and _ctlMenu == null and not nodLoading.is_covering() and nodRace.enmState != RaceEvent.State.FINISHED


static func is_pause(evInput: InputEvent) -> bool:
	var evKey: InputEventKey = evInput as InputEventKey
	var evButton: InputEventJoypadButton = evInput as InputEventJoypadButton
	return (evKey != null and evKey.pressed and not evKey.echo and evKey.physical_keycode == KEY_ESCAPE) \
			or (evButton != null and evButton.pressed and evButton.button_index == JOY_BUTTON_START)


## Tab, but not Alt+Tab. The fly camera has its own use for it.
static func is_stats(evInput: InputEvent) -> bool:
	var evKey: InputEventKey = evInput as InputEventKey
	return evKey != null and evKey.pressed and not evKey.echo and evKey.physical_keycode == KEY_TAB \
			and not (evKey.alt_pressed or evKey.ctrl_pressed or evKey.meta_pressed)


func _unhandled_input(evInput: InputEvent) -> void:
	var bolOnRoute: bool = nodBike.objRoute != null or nodRide.objRoute != null
	if can_pause() and (is_pause(evInput) or (bolOnRoute and is_stats(evInput))):
		get_viewport().set_input_as_handled()
		pause()


## Android's back button or swipe: pauses, leaves a menu like Esc, and leaves the game from the title card.
func _notification(intWhat: int) -> void:
	if intWhat != NOTIFICATION_WM_GO_BACK_REQUEST or not bolShowTitle:
		return
	if can_pause():
		pause()
	elif _ctlMenu is TitleMenu and not (_ctlMenu as TitleMenu).in_card():
		get_tree().quit()
	elif _ctlMenu != null:
		for bolPressed: bool in [true, false]:
			var evBack: InputEventAction = InputEventAction.new()
			evBack.action = "ui_cancel"
			evBack.pressed = bolPressed
			Input.parse_input_event(evBack)


# ---------------------------------------------------------------- the player's settings

## True when the chosen map, seed, season or tree distance is not what this island was loaded with, or a real place
## was loaded with only the roads of its routes and now all are wanted, or the other way round, or its file is a new one.
func needs_loading() -> bool:
	if not _strPlace.is_empty() and _strPlace == GameSettings.strPlace and FileAccess.file_exists(strPlacePath) and FileAccess.get_modified_time(strPlacePath) != _intPlaceTime:
		return true
	if get_place() != null and _strPlace == GameSettings.strPlace and GameSettings.bolFree != get_net().bolStreets and get_place().bolHasStreets:
		return true
	return _strPlace != GameSettings.strPlace or (_strPlace.is_empty() and nodTerrain.settings.seed != GameSettings.intSeed) or _intTrees != GameSettings.intTrees or enmSeason != GameSettings.season()


## The chosen map is the one that is loaded, whatever else has to be loaded for it.
func is_same_land() -> bool:
	return _strPlace == GameSettings.strPlace and (nodTerrain.settings.seed == GameSettings.intSeed if _strPlace.is_empty() else FileAccess.get_modified_time(strPlacePath) == _intPlaceTime)


func use_options() -> void:
	nodTerrain.view_cells = GameSettings.ARR_DETAIL_CELLS[GameSettings.intDetail]
	nodSides.fltNear = GameSettings.ARR_DETAIL_SIDES[GameSettings.intDetail]
	var fltTimes: float = GameSettings.ARR_SHADOW_TIMES[GameSettings.intShadows] if GameSettings.can_shadow() else 0.0
	nodSun.shadow_enabled = fltTimes > 0.0
	if fltTimes > 0.0:
		nodSun.directional_shadow_max_distance = _fltShadows * fltTimes
	nodTerrain.tree_cast_strength = _fltCast if GameSettings.intFar in [1, 3] else 0.0
	nodTerrain.tree_sun_shade_strength = _fltSunShade if GameSettings.intFar >= 2 else 0.0
	nodBike.fltChaseNear = _fltNear * GameSettings.ARR_CAMERA_TIMES[GameSettings.intCamera]
	nodBike.fltChaseFar = _fltFar * GameSettings.ARR_CAMERA_TIMES[GameSettings.intCamera]
	use_quality()
	nodWeather.intMode = GameSettings.intWeather as Weather.Mode
	nodWeather.fltDrawn = GameSettings.ARR_FALLING[GameSettings.intFalling]
	nodBike.bolTyreWarmth = GameSettings.bolWarmth
	nodBike.fltHelp = GameSettings.fltHelp
	_use_ghosts()
	nodMap.fltZoomTimes = GameSettings.ARR_ZOOM_TIMES[GameSettings.intZoom]
	nodMap.show_view(GameSettings.intMap as RouteMap.View)
	nodMap.keep_high(GameSettings.touch_shown())
	nodDials.fltTimes = GameSettings.ARR_DIAL_TIMES[GameSettings.intDials]
	nodDials.keep_high(GameSettings.touch_shown())
	(nodHud.get_node("ViewHud") as ViewHud).visible = GameSettings.bolReadout


## What AutoQuality also changes during the ride.
func use_quality() -> void:
	nodClouds.cloud_steps = GameSettings.ARR_CLOUDS[GameSettings.intClouds]
	get_viewport().msaa_3d = GameSettings.ARR_SMOOTH[GameSettings.intSmooth]
	get_viewport().scaling_3d_scale = GameSettings.fltSharp


## The light for the chosen time of day under the sky of this weather, and the headlight if it is dark.
func use_time() -> void:
	var fltBad: float = nodWeather.fltBad
	nodClouds.cloud_coverage = lerpf(_fltFairClouds, FLT_BAD_CLOUDS, fltBad)
	nodSky.environment.fog_density = _fltFairFog * lerpf(1.0, FLT_BAD_FOG, fltBad)
	var dicLook: Dictionary = GameSettings.apply_time(nodSun, nodSky.environment, enmSeason, fltBad)
	nodBike.nodModel.bolHeadlight = float(dicLook.lamp) > 0.5
	_fltLamps = float(dicLook.lamp)
	_intShareIn = 2


## The ground hears of the sun's new place on the next frame, and the roads copy it from there.
func _process(fltDelta: float) -> void:
	if _fltFollow > 0.0:
		_follow_friend(fltDelta)
	if _intShareIn <= 0:
		return
	_intShareIn -= 1
	if _intShareIn == 0 and nodTerrain.terrain_material != null:
		nodRoads.share_look()
		nodSides.share_look(_fltLamps)
		nodTowns.share_look()
