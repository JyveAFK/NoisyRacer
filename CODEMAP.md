# NoisyRacer code map

Where things are. What it is and the keys: [README.md](README.md). Every script starts with a `##` header saying what it is and how to drop it in.
**Keep this file current:** a PR that adds, moves, renames or repurposes a script updates it.

## How it fits together

- `game/main.tscn` is the start scene. The sun, WorldEnvironment, sky, camera and terrain are nodes in it, to adjust in the editor.
- `NoiseTerrain` (the addon) draws the ground, sea and trees round the camera. It asks `IslandSettings` for every height.
- `IslandSettings` makes the island from `seed`: `prepare()` places the bay, mountain and hills, then gets the map of heights from `IslandMap`, which loads it from `user://maps` or makes and saves it. `natural_height()` reads that map.
- A real place takes the island's place when its map file is chosen on the title card (`GameSettings.strPlace`): `Main._use_place()` swaps in `PlaceSettings`. Its roads and routes come from the file, through `PlacePlanner`; everything after that is as on the island, except that `RoadLine.intLooks` says what stands beside a road and no names are invented. A file without a route has an empty `RoadNet`, so anything that needs a route asks `Main.has_routes()` first. Lap times and ghosts are filed by `IslandSettings.file_key()`.
- `RoadNet` then plans the public roads on that land (`RoadPlanner`) or loads them, also in `user://maps`. `height()` is the land with the roads cut in (`RoadGround`), so everything standing on the ground follows them.
- A place on a road is a distance along it and metres across. A `RoadRoute` is a list of them joined at junctions; `Main` holds the chosen one, `RaceBarriers` closes the rest.
- The world has a floating origin: world positions are the island's, scene positions are the nodes'. `NoiseTerrain.to_world()` and `get_origin()` convert.

- A free ride (`Main.bolFree`, the player's choice in `GameSettings.bolFree`) has no route, barriers or clock. `FreeRide` keeps making the way ahead as a `RoadRoute` with two ends (`bolOpen`), on a worker thread (`RoadNet.open_route()`), and hands it to the bike (`RoadBike.follow()`); the bike then goes by the road it is on, not by that line, for the ground and the edges. Ask `Main.can_ride()` whether there is anything to ride, and `has_routes()` only for racing.
- In a real place a free ride loads another set of roads, if its map file has it: every street and small lane (`RoadNet.bolStreets`, `RoadLine.bolLane`), thousands of them and no routes. So going from one to the other loads the scene again (`Main.needs_loading()`). Their tarmac, lines and kerbs are only there near the camera (`StreetView`), and laying them out is done on worker threads.

- `RoadBike` tells the shared `MotorbikeController` about the island: the tarmac's height comes from the route's smooth line, the rest from `height()`. There is no ground collision, and only the barriers are in the physics world (layer 3). Hedges, walls, railings and posts are solid because `RoadSides` says where they are (`cbWall`); grass banks are ridden up and along (`cbBank`, `RoadSides.climb()`).
- What stands beside a road comes from `RoadSides`: every road is split into stretches of one `Kind`, picked from the land or set in `ARR_BY_HAND`, and `_furnish()` gives each kind its parts. It is worked out at every start, not saved.

- A road is cut into lengths wherever a side road or link leaves it, and each length is a `RoadLine` of its own. The first keeps the road's number (0 to 11 for the twelve main roads); `intWhole` and `fltBefore` say which road any length belongs to and how far along it begins. Use `RoadNet.whole()`, `lengths_of()` and `clear_of()` rather than counting from a `RoadLine`'s own ends, which may be the middle of a road. Side roads end at a node with `end`, which has no `RoadJunction`.

- What is built comes from `RoadPlaces`, after the roadsides: houses, farms, signs, poles, bunting, and which corners have names. Also worked out at every start. Walls and roofs of all houses are always drawn (`TownView`), and the small things only near the camera, in the roadside's own meshes (`RoadPlaceMesh`). Houses and signs are solid through `RoadSides.hit()`. There are no people beside the roads, on purpose.

- Where roads meet, everything comes from one `RoadJunction` for each node: tarmac, kerbs, pavement, painted lines, barriers and what the bike rides on. Each road's own strip stops `RoadJunction.fltTurn` metres out (less for a side road than for a real crossing: `RoadNet.turn_of()`). It is worked out at every start, not saved.

- A road can be wider than usual and have gravel beside it: `RoadWidths` fills both in for every point of a `RoadLine` at every start. Measure from the tarmac's edge with `RoadLine.half()` and from what stands beside it with `RoadLine.edge()`, never with `RoadNet.FLT_HALF_WIDTH` alone.
- A dual carriageway is one `RoadLine`, its middle in the grass between the two sides: `fltApart` is half that width at every point (`apart` in the map file, or `IslandRoads`), and the kerbed grass is where `RoadLine.reserve()` is above 0. Each side is `RoadWidths.FLT_SIDE` wide, and one rides `RoadLine.own_side()` left of the middle: a route's line does that by itself. At a junction the grass is in `RoadJunction.arrReserves`, and goes on past it where the node's `gap` is false; `can_turn()` then says which ways are left. Anything new that stands in or crosses the middle of a road has to think of it.
- Where a road of a real place is on a bridge is `RoadLine.vc2Bridges` (`bridges` in the map file, which has the road as high as that already). The land below stays its own (`RoadGround`), so the ground's height there is metres under the road, and the only things beside it are the parapets (`RoadSides.Part.PARAPET`). One road at any spot still holds: nothing goes through below, other roads stop short of it. Anything new that stands beside a road should ask `on_bridge()`.
- The railway of a real place (`rails` in the map file) lies on the ground all along: `RoadNet.objRails` finds where roads cross it, and `RoadLine.vc2Rails` is where nothing may stand beside them (`on_rails()`). Where a road is on a bridge the track goes on below. There are no trains.
- A side road's node has `side`: 1 or -1 for the side of the main road it is on, 0 for a crossroads (only in real places).
- A junction becomes a roundabout or gets a turning lane by what its node in `RoadNet.arrNodes` has: `"round": "large"` or `"small"`, `"lane": true`. A large one takes any number of roads at any angle, and its own `"size"` (16 m or more to the outer edge) with `"turn"` set to `RoadJunction.turn_for(size)`. What it needs: the roads straight and level for that `turn` (60 m for the usual size, 26 for a small one), all of the usual width there, and next to each other at no less than `RoadJunction.closest_ways(size)` (57 degrees for 21 m, 41 for 32 m); a small one about 42 degrees. A turning lane needs about 100 m of road before the turning and 66 after it.
- How many lanes go in and out of a large roundabout is `RoadLine.lanes()`: from the map file, or two in and one out. The road widens for them before it (`RoadWidths`), each side gets as wide as `RoadJunction.flare_for()` says, and `RoadJunction.arrows()` are the arrows in them.
- Riders pass islands on the left, and go clockwise round a large roundabout. A route's line does that by itself there (`RoadJunction.way_round()`); `RoadRoute.aside()` says how far to either side of it there is room, which the riding help and the cameras use.

- `Main` runs the start: loading screen, title screen over `TitleCamera`, then the bike or the fly camera, and the pause menu. Another seed, season or tree distance loads the whole scene again. With `bolShowTitle` off (the tools) there is no title screen and the player's settings are not used.
- `GameSettings` (static) holds the player's choices. Shadows and the chase camera are multiples of what `main.tscn` has, so tune the normal values there. On a phone or tablet it starts with `use_phone_settings()`: everything that costs speed at its fastest; in a computer's browser with `use_browser_settings()`. Project settings ending in `.mobile` (the Compatibility renderer) are only for phones too, so computers keep Forward+.

- `Seasons` dresses the island before the terrain starts (`Main._use_season()`): colours, trees, fields, and where snow lies. Summer is how everything is made, so it changes nothing. `Weather` then decides how bad the sky is and how wet the road, and tells the bike (`fltSurface`, the share of grip left) and the scene (`sky_changed`, for `Main.use_time()`). Every shader reads the same three global values, `snow_lie`, `road_wet` and `raining` (project settings, under Shader Globals), through `shaders/season.gdshaderinc`. Snow never lies on a road. With `bolShowTitle` off it is a dry summer, unless the tool sets something else.

- The web and phones use the Compatibility renderer, which differs in three ways. It takes colours as they look on a screen: a shader has to put `source_light()` round every `source_color` it reads and `scene_colour()` round what goes into `ALBEDO` and `EMISSION` (the addon's `colour.gdshaderinc`), or it comes out too dark. A sun with shadows makes everything in it far too bright, so there are none (`GameSettings.can_shadow()`). And it makes shaders when they are first drawn, which freezes the picture: `ShaderWarmup` has each drawn once behind the loading screen. A new material that only comes into the scene during a ride goes in its `_want_later()`, and a new kind of lamp in its mixes. Try it on a computer with `--rendering-method gl_compatibility`.

## Files

| File | What it does |
| --- | --- |
| `game/main.gd` | Connects the scene once the island is known: roads, the chosen route (N), the bike (B) and riding along (R); goes between the title screen, playing and the pause menu; uses the options. |
| `game/settings/game_settings.gd` (`GameSettings`) | The player's choices and their tables (hours to choose, detail, shadows...), saved in `user://settings.cfg`; the audio buses. |
| `game/settings/day_light.gd` (`DayLight`) | How the island is lit at any hour: sun, moon, haze, sky, and when the headlight is needed; shorter days and lower sun in other seasons, and a grey sky. |
| `game/season/seasons.gd` (`Seasons`) | The four seasons in one table: snow line, colours, leaves, what falls, length of the day; and putting them on the terrain and roadside. |
| `game/season/weather.gd` (`Weather`) | Rain, snow, leaves and petals round the camera (`shaders/falling.gdshader`), how grey it is, how wet the road is and what grip that leaves. |
| `game/shaders/season.gdshaderinc` | Snow on the ground and water on the road, shared by the ground, road and roadside shaders. |
| `game/title/title_camera.gd` (`TitleCamera`) | The slow view behind the title screen. |
| `game/bike/road_bike.gd` (`RoadBike`) | The bike on the island: tarmac, grass and sea, place on the route, getting back on, what counts as a lap (`_count_lap()`), corners coming up for the camera. Also what a bike class can do on a road (`pace()`) and what its laps are filed under (`ARR_FILED`, `class_of()`). |
| `game/bike/free_ride.gd` (`FreeRide`) | Riding without a route: the way ahead, which road to take at a junction (the same name, then the bigger one), turning off by braking with a held lean, turning round, and the nearest road to start from. |
| `game/bike/motorbike_controller.gd`, `motorbike_model.gd`, `sidecar_model.gd` | How the bike rides, its classes (`DIC_CLASSES`) and its cameras; the bike and rider you see; and the sidecar with its driver and passenger. Copies from JyveAFK/VehicleControllers: fix them there and copy them back. |
| `game/bike/bike_shadow.gd` (`BikeShadow`) | The soft dark patch under the bike and rider, in place of a real shadow. |
| `game/bike/road_rider.gd` (`RoadRider`) | The automatic rider: steering, throttle and brakes that follow a route. Used by the riding help (`RoadBike.fltHelp`, 0 to 1) and the checks. |
| `game/bike/ghost_bike.gd` (`GhostBike`) | A see-through bike that rides recorded notes again by the player's clock, and says how far in front it is. Its speed evens out the riding help (`pace()`). The two below extend it. |
| `game/bike/ghost_rider.gd` (`GhostRider`) | The player's own ghost: records every lap they ride, keeps those with the best score in `user://ghosts`, and picks the one to race. |
| `game/bike/friend_ghost.gd` (`FriendGhost`) | A friend's ghost, in another colour, with a name and time above it. |
| `game/share/ghost_share.gd` (`GhostShare`) | Sends the best laps to a server and fetches friends' laps; which map, route and roads a lap belongs to, and whether what comes in is a lap at all. Keeps `user://share`. |
| `game/share/noisy_server.gd` (`NoisyServer`) | Talks to the server. A copy from JyveAFK/NoisyServer (`godot/`): fix it there and copy it back. |
| `game/bike/ride_stats.gd` (`RideStats`) | The player's numbers for this island: laps, times and scores of each route for each bike class, distance, crashes; saved in `user://stats`. The score is `score()`. |
| `game/island/island_settings.gd` (`IslandSettings`) | The island's shape (`shape_height()`), where woods grow, the viewpoints, and the key that says which saved map fits. |
| `game/island/island_map.gd` (`IslandMap`) | The grid of heights: made on worker threads, saved, loaded and checked. |
| `game/island/place_map.gd` (`PlaceMap`) | Reads the map file of a real place (`.nrmap` in `user://places`, made with JyveAFK/NoisyMapMaker, whose FORMAT.md says what is in it: land, roads, buildings, bus stops, railway, beaches), and says what is wrong with a bad one. |
| `game/island/place_settings.gd` (`PlaceSettings`) | The land of such a place in place of the island: an `IslandSettings` with the file's heights, roads, buildings and viewpoints, how far the sea is, where there is sand and where it is built up (no invented woods or fields there). |
| `game/island/island.tres` | The island in use. The title screen sets its seed; the one saved here is for the tools. |
| `game/roads/road_net.gd` (`RoadNet`) | All roads, junctions and routes (`ARR_ROUTES`), their lap times, and the saved file. |
| `game/roads/place_planner.gd` (`PlacePlanner`) | The roads of a real place from its map file, in the form `RoadPlanner` gives them, or every street of it, and what is wrong with a bad one. |
| `game/roads/road_planner.gd` (`RoadPlanner`) | Where the roads go: the places, the way over the land, bends, chicanes, heights, jumps; then the links (`ARR_LINKS`), which junctions are roundabouts, the pair of small ones, the housing estate and the side roads, and cutting the roads where they join. |
| `game/roads/island_roads.gd` (`IslandRoads`) | What the island's roads have that a real place gets from its map file: the two dual carriageways and the traffic lights. Worked out at every start, after the saved file. |
| `game/roads/road_line.gd` (`RoadLine`), `road_route.gd` (`RoadRoute`) | Data: one length of road (also where its edges swing round to meet a junction's, and whether it is a dead end), and one route with its racing speeds and racing line, worked out for the chosen bike class (`use_pace()`, `RoadRoute.Pace`). |
| `game/roads/road_ground.gd` (`RoadGround`) | Levels the land under the roads, with cuttings and banks. Asked by every terrain thread. |
| `game/roads/road_view.gd` (`RoadView`) | Draws the tarmac with its lines (`shaders/road.gdshader`), and the junctions with theirs (`shaders/road_marks.gdshader`). |
| `game/roads/street_view.gd` (`StreetView`) | The tarmac, lines and kerbs of all the streets of a real place, built by square on worker threads near the camera and freed well behind it. Uses `RoadView`'s shapes. |
| `game/roads/road_junction.gd` (`RoadJunction`) | The shape of a junction: rounded corners, main road and side roads, pavement, roundabouts and their islands, how high the bike rides there and what it hits. |
| `game/roads/road_widths.gd` (`RoadWidths`) | Where a road is wider (turning lanes, the ways into roundabouts, dual carriageways, the grass in them and its barrier, dead ends to turn round in), and where there is gravel beside it: outside bends, gateways, mouths of lanes, the view over the bay. |
| `game/roads/road_paint.gd` (`RoadPaint`) | Which lines are painted, after the UK's rules: the middle line by how far a rider can see, give way or stop lines at junctions, stripes and arrows of turning lanes, roundabouts with the lanes and arrows on the way in; dual carriageways have solid white edges, in towns too. |
| `game/roads/road_island_mesh.gd` (`RoadIslandMesh`) | Builds what stands in the middle of a junction: kerbed islands with bollards, and a large roundabout's middle, walls, lamps and arrow boards; and traffic lights. Extends `RoadPlaceMesh`. |
| `game/roads/road_lights.gd` (`RoadLights`) | The traffic lights of a junction (a node with `"lights"`): which roads are green together and for how long, the stop lines and the poles. Only to look at. The lamps are lit by `shaders/traffic_lights.gdshader`, from one clock in `RoadSideView`. |
| `game/roads/road_sides.gd` (`RoadSides`) | What stands beside each road and where: the kinds of stretch, their parts, and what the bike hits. |
| `game/roads/road_side_trees.gd` (`RoadSideTrees`) | Where the trees along the road stand and how they lean: tree tunnels, single trees by hedged lanes and farmland. `RoadSideView` draws them with `NoiseTerrain.plant_trees()`. `Sort` follows the order of `tree_mix` in `main.tscn`. |
| `game/roads/road_side_mesh.gd` (`RoadSideMesh`) | Builds the shapes of the roadside on worker threads: paths (also across the end of a dead end), junction corners, banks, hedges, walls, rocks and gorse, railings, fences, gates, lamps, the barrier of a dual carriageway. `Stuff` lists the materials in `road_side.gdshader`. |
| `game/roads/road_side_view.gd` (`RoadSideView`) | Shows the roadside near the camera (`shaders/road_side.gdshader`), and the marker posts with those knocked over. |
| `game/roads/road_places.gd` (`RoadPlaces`) | What is built and where: houses beside the roads, in the streets behind, on the estate (with parked cars) and at the end of lanes, farms, moor huts, cairns, signs (also the yellow boards before large roundabouts), arrow boards, poles, bunting, named corners, the bus stops (`_add_stops()` for a real place, `_add_island_stops()` for the island), the level crossings of a real place; and what of it the bike hits. No houses in a real place that has its own (`objReal`). |
| `game/roads/road_place_mesh.gd` (`RoadPlaceMesh`) | Builds their shapes: whole houses for `TownView`, and doors, chimneys, bays, flowers, signs, bus stops and shelters, the lights and barriers of level crossings, and wires for `RoadSideView`. Extends `RoadSideMesh`. |
| `game/roads/road_kind_mesh.gd` (`RoadKindMesh`) | The buildings one should know at a glance, on the island and in real places: pubs, churches, petrol stations with the roof over their pumps, schools, supermarkets, hotels, railway stations, libraries, fire and police stations, hospitals. Extends `RoadPlaceMesh`. |
| `game/roads/road_civic_mesh.gd` (`RoadCivicMesh`) | The bigger ones: town halls, colleges, theatres, cinemas, leisure centres, ice rinks, museums, markets, courts, crematoria, brick churches, the old white cottages and gable house that stand right against the path, and fast food places with their car parks (`bays()` and `cars()` say what is parked where). Extends `RoadKindMesh`, and all views use it for every house. |
| `game/roads/town_places.gd` (`TownPlaces`) | Which of those each town and village of the island has, their sizes and invented names. `RoadPlaces` finds the room for them before any house. |
| `game/roads/town_view.gd` (`TownView`) | Shows every house on the island at any distance. In a real place it hands over to `RealTownView`. |
| `game/roads/real_houses.gd` (`RealHouses`) | The buildings of a real place, kept as the map file's list of numbers: moves them clear of the roads, or up to the path where the map file says they belong there, finds those in a square or near a spot, what the bike hits, what each looks like, and which have a name to show (`places` in the map file). |
| `game/roads/real_town_view.gd` (`RealTownView`) | Shows those near the camera, built by square on worker threads before they can be seen and freed well behind it: whole houses up to about 500 m, plain blocks up to a few kilometres. |
| `game/roads/rail_net.gd` (`RailNet`) | The railway of a real place: where its tracks, platforms and station roofs are, how high the tracks lie, and where the roads cross them. |
| `game/roads/rail_view.gd` (`RailView`), `rail_mesh.gd` (`RailMesh`) | Shows it near the camera, built by square on worker threads and freed behind it: tracks, buffers, platforms with their name boards, lamps, benches and roofs; sleepers only close by. |
| `game/roads/landmark_view.gd` (`LandmarkView`), `landmark_mesh.gd` (`LandmarkMesh`), `landmark_models.gd` (`LandmarkModels`) | What a real place is known by from far off: the bridges of its roads (parapets, slab, piers) and models of famous buildings (`landmarks` in the map file), such as the Grimsby Dock Tower; `LandmarkModels` has those that more than one place has: windmill, water towers, sea fort, football ground, telephone exchange. `DIC_SOLID` says what of each is solid. Built at the start; `TownView` adds the view. `RealHouses.hit()` makes the buildings solid. |
| `game/roads/start_area.gd` (`StartArea`), `start_line.tscn` | Stands the start and finish across the first metre of the route (a map file says where that is, `RoadPlanner.dicStarts`); the scene is a placeholder to swap. |
| `game/roads/race_barriers.gd` (`RaceBarriers`), `road_closed.tscn`, `detour_sign.tscn` | Closes side roads with a row of barriers along the route's edge, and in a real place puts a yellow sign behind them that points on along the route. On a free ride it only shuts the roads that leave the map (`close_ends()`, where a node of the streets has `closed`: `RoadNet.shut_at()`). The scenes are one length of barrier and one sign, placeholders to swap. |
| `game/shaders/island_terrain.gdshader` | Ground colours: fields (laid out by the addon's `fields.gdshaderinc`), moor, gorse, rock, beach, a real place's sand (`sand_map`), road verges, shade under trees, and their long shadows where the Sun's real ones end. Its `vertex()` is a copy of the addon's `terrain.gdshader`. |
| `game/shaders/sea_light.gdshader` | A plain sea for phones, instead of the addon's, which has to read depth. Used with the tree setting for phones. |
| `game/camera/fly_camera.gd` (`FlyCamera`) | Free flight and the viewpoint keys. |
| `game/camera/ride_camera.gd` (`RideCamera`) | Rides a route at racing speed by itself. |
| `game/ui/title_menu.gd`, `options_menu.gd`, `pause_menu.gd`, `ui.gd` | The title, options and pause cards, and their shared look. |
| `game/ui/about_menu.gd` (`AboutMenu`) | The About card: version, credits of the map data (from each map file), Godot's licence and those of what it is made with. |
| `game/ui/share_menu.gd` (`ShareMenu`) | The Friends card on the title screen: the server, sharing, the share code, and picking a friend's lap. |
| `game/ui/stats_panel.gd` (`StatsPanel`) | The right half of the pause card: the player's numbers from `RideStats`, for one bike class and a dry or a wet road. |
| `game/ui/loading_screen.gd`, `view_hud.gd` | Covers the start and every jump to another place until the ground is ready, and says when saved files were loaded; the debug read-out (F3), with the name of the corner ahead. |
| `game/ui/shader_warmup.gd` (`ShaderWarmup`) | Web and phones: draws every material once behind the loading screen, with each mix of headlight and bike shadow, so that no shader is made during the ride. |
| `game/ui/load_timings.gd` (`LoadTimings`) | Prints how long each step of loading takes, and on the web and phones the long frames of the ride: lines with `[Timing]`, in a browser's console. |
| `game/ui/route_map.gd` (`RouteMap`) | The small map in the corner, with the bike and the ghosts: the whole route, or zoomed on the road ahead with every other road faint. The lap time above it. |
| `game/ui/map_roads.gd` (`MapRoads`) | Every road as thin lines for that map: meshes made once, on a worker thread, then only moved and turned. |
| `game/ui/bike_dials.gd` (`BikeDials`) | The rev counter, with gear and riding help, the speedometer, and the tyre that says how warm the tyres are and if the road is wet, drawn in code. |
| `game/ui/touch_controls.gd` (`TouchControls`) | On-screen lean, accelerate, brake, pause and view for phones and tablets. Works the same `bike_...` actions as the keys. |
| `addons/noise_terrain/` | Streamed terrain, trees and clouds, copied unchanged from JyveAFK/NoisyTerrain (its code map is there). |

## Tools (`godot --headless --path . -s tools/<name>.gd`; options at the top of each)

- `check_scripts.gd`: every script, shader and scene loads.
- `island_check.gd`: the island's shape for any seeds, the view from the mountain, the saved map. Can draw a map.
- `place_map_check.gd`: map files of real places, good and bad, and picking one on the title card, to fly over or to ride. `junction_check.gd`, `bike_check.gd`, `help_check.gd` and `screenshot.gd` take `--place=FILE` to look at a real one, and `junction_check.gd` also `--streets` for the traffic lights of all its streets.
- `road_check.gd`: the roads and routes for any seeds, a ride round each, the saved file. Can draw a map.
- `bike_check.gd`: an automatic rider takes the bike round a route at any frame rate, then crashes on purpose.
- `side_check.gd`: the roadsides, and what happens when the bike meets them. `--list` prints the stretches along every route.
- `place_check.gd`: houses, signs, power wires, named corners, and the pubs, churches and so on of the towns, for any seeds. `--list` prints the corners along every route and where those stand.
- `junction_check.gd`: junctions, bridges, barriers, the start area, the painted lines, roundabouts, turning lanes, traffic lights, priority and gravel, for any seeds; and roundabouts of many other shapes and sizes.
- `ground_check.gd`: flies along every route and counts the pieces of ground and trees, which must fit in `global_shader_variables/buffer_size` (`project.godot`). When it is full, ground comes up over the road.
- `class_check.gd`: the bike classes one against another: speed, grip, tipping in, the sidecar's two sides and turning round, the racing lines, and that laps, ghosts and numbers of each are kept apart. `bike_check.gd`, `help_check.gd` and `free_check.gd` take `--class=0` to `4` to ride one; for the sidecar use `bike_check.gd -- --only=lap`.
- `help_check.gd`: every amount of riding help, easy and auto round a route, the line they are left on, the ghost, what counts as a lap, the player's numbers and both maps. `--part=` does one of them.
- `free_check.gd`: the free ride, in a small town of its own and on the island: the title card, turning off, dead ends, crashes, and that lap times stay. `--file=` rides every start of a real map file by itself.
- `share_check.gd`: sharing laps and a friend's ghost. With `--server=` it goes through all of it with a running NoisyServer, and leaves nothing on it.
- `menu_check.gd`: goes through every screen as a player would, and loads another seed.
- `screenshot.gd`: pictures from the viewpoints, along a route or on a free ride, in any season, weather and time of day (needs a display, so without `--headless`).

## Where to start for common jobs

- **Shape of the island:** the settings in `island.tres`, then `shape_height()` in `island_settings.gd`. Changed the code? Raise `INT_VERSION`, or the old saved map is used. Check with `island_check.gd`.
- **Where the roads go:** `RoadPlanner.plan()` lists them and `_place_nodes()` the places. Changed what it gives? Raise `RoadNet.INT_VERSION`. Check with `road_check.gd`.
- **What stands beside a stretch of road:** `ARR_BY_HAND` in `road_sides.gd` for one place, `_look()` for the rules, `_furnish()` for what a kind has. Check with `side_check.gd`.
- **Houses, farms, signs, corner names:** `_build()` in `road_places.gd` for what each kind of stretch gets, the colours and words at its top, `road_place_mesh.gd` for how it looks. Check with `place_check.gd`.
- **Railway:** `rail_net.gd` for how the tracks lie and what they keep free, `rail_mesh.gd` for how they and the stations look; level crossings are `add_crossings()` in `road_places.gd` and `_crossing()` and `_boards()` in `road_place_mesh.gd`. Check with `place_map_check.gd`.
- **Bus stops:** in a real place the map file says where (`stops`), and `_add_stops()` in `road_places.gd` puts them beside the road; on the island `_add_island_stops()` finds room for a pair in every town and village. `_bus_stop()` and `_shelter()` in `road_place_mesh.gd` draw them. Check with `place_map_check.gd` and `place_check.gd`.
- **Pubs, churches, petrol stations and so on:** `town_places.gd` for which towns have what, and the names; `road_kind_mesh.gd` and `road_civic_mesh.gd` for how they look, and the header of the first for how to add a kind. In a real place they come from the map file. Check with `place_check.gd`.
- **Shadows of far trees:** `tree_cast_strength`, `tree_cast_longest` and `tree_sun_shade_strength` on the NoiseTerrain in `main.tscn`; the choice is `intFar` in `game_settings.gd`.
- **The start and finish:** `start_line.tscn`, or your own scene in `scnLine` on `StartArea`.
- **Painted lines and kerbs:** the numbers at the top of `road_paint.gd` (how far one must see for which middle line); which bends have black and white kerbs is `FLT_CURVE` in `road_sides.gd`. Check with `junction_check.gd`.
- **Link roads, side roads, the estate:** `ARR_LINKS` in `road_planner.gd` for a road between two others; `_add_lanes()` and `_add_estate()` with the numbers at the top of the file for how many side roads, how long and how steep. Raise `RoadNet.INT_VERSION`. Check with `road_check.gd` on several seeds: not every island has room for every link.
- **Which road has priority at a junction:** `_find_main()` in `road_junction.gd`; how big the roads are and who really gives way comes from a real place's map file. Check with `junction_check.gd`.
- **Dual carriageways:** which roads of the island have one, how long and where it fits are the numbers at the top of `island_roads.gd`; changing them starts the lap times of the routes on them again. The lines are `VC2_LANE_DASH` and `FLT_EDGE_DUAL` in `road_paint.gd` with the same in `road.gdshader`; the barrier's place and height are `FLT_RAIL_...` in `road_widths.gd`, its shape `ARR_RAIL` in `road_side_mesh.gd`; how far before a roundabout the boards stand is `VC2_ROUNDABOUT` in `road_places.gd`. Check with `junction_check.gd`, and with `--place=`.
- **Traffic lights:** the times and sizes at the top of `road_lights.gd`. Where they are comes from a real place's map file, or from `IslandRoads`: the crossroads of the island's towns. Check with `junction_check.gd`.
- **Roundabouts:** `ARR_ROUND_AT` and `VC2_PAIR_AT` in `road_planner.gd` for where they are (then raise `RoadNet.INT_VERSION`), the sizes at the top of `road_junction.gd`. Check with `junction_check.gd`.
- **Turning lanes and gravel:** the numbers at the top of `road_widths.gd`; how much gravel slows the bike is `FLT_GRAVEL` and `FLT_GRAVEL_DRAG` in `road_bike.gd`.
- **A new route:** a line in `RoadNet.ARR_ROUTES`: road numbers, link names, or part of a road as `[road, from, to]`. Those of a real place come from its map file; the one picked is kept by name (`GameSettings.strPlaceRoute`).
- **How a free ride chooses the way:** the numbers at the top of `free_ride.gd`: what the same name, a dead end, a lane, a smaller road or one ridden lately counts for, and how near a side road must be and how hard one must brake for a lean to choose it. Check with `free_check.gd`.
- **How far off streets are drawn:** `FLT_FAR` and `FLT_NEAR` in `street_view.gd`; what stands beside them, `FLT_STREETS` in `road_side_view.gd`.
- **Strings of flags:** `Strings of flags` in `island.tres`: how near the start and finish they hang, how far apart, and how long a straight elsewhere in a town needs to be for one.
- **Another seed:** the title screen.
- **An option:** its value and table in `game_settings.gd`, a row in `options_menu.gd`, and `Main.use_options()`. Check with `menu_check.gd`.
- **What a phone starts with:** `use_phone_settings()` in `game_settings.gd`; what its trees and ground are is the last line of `ARR_TREE_TERRAIN`.
- **The Android app:** the Android preset in `export_presets.cfg` (keys and passwords are never in it).
- **The touch controls:** sizes and how far out is a full lean at the top of `touch_controls.gd`, where the buttons are in `buttons()`; when they show in `GameSettings.touch_shown()`. Check with `menu_check.gd`.
- **How the bike feels:** the `Bike` node in `main.tscn`. Check with `bike_check.gd`.
- **What a bike class changes:** `DIC_CLASSES` in `motorbike_controller.gd` (in VehicleControllers, then copied back); the superbike is what the `Bike` node says. Check with `class_check.gd`, and ride laps with `bike_check.gd -- --class=N --only=lap`.
- **How far the headlight swings into bends:** `Lamp Swing` on the bike's `Model` node.
- **How much the riding help does:** `Riding help` on the `Bike` node; how it adds up is `_help()` in `road_bike.gd`. Check with `help_check.gd`.
- **How far the zoomed map shows:** `Flt Zoom Miles` on `HUD/RouteMap`; the options multiply it (`ARR_ZOOM_TIMES`).
- **How a lap scores:** `FLT_POINTS` and `score()` in `ride_stats.gd`, from the most help used in it (`RoadBike.fltLapHelp`). Files keep times and help, not scores, so old laps follow a change. Check with `help_check.gd -- --part=laps`.
- **Another number on the pause card:** count it in `ride_stats.gd` (a var, and a line in `save()` and `prepare()`), show it in `totals()` in `stats_panel.gd`. Check with `help_check.gd -- --part=laps`.
- **Sharing laps:** changed what a lap's notes hold? Raise `GhostRider.INT_VERSION`: laps of other versions then have a board of their own on the server (`GhostShare.board()`), as they do for another `RoadNet.INT_VERSION`. Check with `share_check.gd`.
- **What a season looks like, how much it snows or rains:** `ARR_SEASONS` in `seasons.gd`. **How slippery a wet road is, and how soon it soaks and dries:** the `Weather` node in `main.tscn`.
- **Tyres warming up:** `Tyre Warmth` on the `Bike` node: the grip of cold tyres, how long they take, how fast they cool.
- **A credit on the About page:** a line in `ARR_OWN` in `about_menu.gd`. Map files bring their own.
- **The dials:** size, scales and the red zone on `HUD/BikeDials`; the options multiply the size (`ARR_DIAL_TIMES`).
- **Ground colours:** the shader's settings on the NoiseTerrain's material in `main.tscn`.
- **Field borders, hedgerows, stone walls:** `fields` on the NoiseTerrain node in `main.tscn` (widths, colours, how many). Where they may stand: `field_cover()` in `island_settings.gd`.
- **Woods:** `fltWoodCover` and `tree_line` in `island.tres`; the tree itself is on the NoiseTerrain node.
