# NoisyRacer

Motorbike road racing, against the clock or three rivals, on an invented island, made from a seed. Made for Godot 4.8 (Forward+ on computers, Compatibility on phones and the web).

**So far:** the island in four seasons and all weathers, its public roads and what stands beside them, towns, villages and farms, five classes of motorbike to ride on them, a racing sidecar among them (alone, with help, or watching it ride), a ghost to race, time trials and races, with pit stops if you like, against three computer riders, and the title and options screens. No stops for fuel or tyres yet.

Open the project and press Play. The first start works out the island and its roads and saves them in `user://maps` (about 10 MB); later starts load them, and a line at the bottom of the loading screen says so. It also saves pictures of the distant trees in `user://noise_terrain_cache` (about 6 MB), which are made again by themselves if a tree changes.

## Title screen, options and pause

- **Map:** the island, or a real place from a map file you made with [NoisyMapMaker](https://github.com/JyveAFK/NoisyMapMaker). **Folder** opens `user://places`, where map files go; one put there shows in the list the next time the title screen comes up. A real place has its real heights, and if its file has routes, their real roads to ride: pick one under **Route**. The other roads are closed off, with yellow signs that point on along the route. Its buildings stand where the real ones do, if the file has them (make the map file again if it is from before that). The fields and the woods are still invented. Without a route you can only fly over it. Its main credits are on the title card, and all of them under **About**. These maps are for personal use only, not for redistribution, and none comes with the game.
- **Island seed:** every seed is another island with its own roads. Change it (or press Random) and the main button makes that island, in about 20 seconds the first time. Seed 1 is the one to test with. The last few islands are kept in `user://maps`, about 10 MB each.
- **Practice, time trial, race or free ride:** the first three are on the closed roads of a route.
  - **Practice:** laps without end, each one timed.
  - **Time trial:** alone, 1 to 6 laps, against your best total. **3, 2, 1, Go**, and the clock runs through crashes. Three times a lap and at the line it shows how far you are ahead of your best or behind it, and so does the line along the top. Ghosts ride along if they are on.
  - **Race of 4:** you and three computer riders on the same kind of bike, off together, you from the back of the grid. The first over the line after the last lap wins. Along the top are your place, the lap, and the gaps to the riders ahead and behind; the map has them as dots. **Rivals** sets how good they are: at 0 they are slow and careful, at 0.5 about as quick as auto, at 1 close to the limit. The three are a little apart. They get bends wrong now and then, ride slower in the wet and on cold tyres, and never wait for you or catch up by magic. Each has a line of its own: one keeps to the racing line, one swings wide in bends and leaves the inside open, one hugs the inside. Get a wheel alongside and they leave you room. The good ones (above 0.5) may cover the inside of a bend once when you are close behind, but don't weave. **Close behind another rider there is less air to push**: tuck in on a straight, gain up to about 9 mph, then swing out and past before it is gone. It slows you less as well, so brake a little earlier. The rivals do the same to you. Touching one costs a little speed, running into one hard is a crash. No ghosts.

  In both, cutting out more than 250 m puts you back where you left the route. After the flag the bike rides on by itself behind the results: your total, each lap, crashes and the score. The score is worked out as for a lap (below), from the average speed of the whole event and the most riding help used in it. With auto used at any point there is no result. The best times, and how your races ended, are kept in `user://events`, apart for each route, bike, number of laps and a dry or wet road. Pause to start again; leaving a race early counts as not finished.
  - **Pit stops:** a switch beside the laps, off at first, for time trials and races of 3 laps or more. There is a pit bay on the left just past the start and finish of every route, on real maps too. A tank of fuel lasts a little over half the distance, so everyone stops at least once, the computer riders too, and not all on the same lap; riding hard uses more, and with an empty tank the bike only crawls along at 30 mph. Tyres slowly lose grip, and you can change to road or wet ones. The need for the toilet builds up, and ignored it makes the steering a little unsteady. Ride into the bay, stop anywhere in it, and hold a key for each job: 8 seconds for a whole tank (less if there is some left), 6 for tyres and 5 for the toilet. The bars at the bottom show how you are doing, and a line above them says when the bay is worth a stop. With riding help you keep the bike in the bay by hand; on auto it does it all. Events with stops have best times of their own.
- **Free ride:** no barriers, diversion signs, start line or lap time: ride anywhere there is a road, from the start of any route. In a real place it has every street and small lane, not only the roads of the routes, so changing over loads the map again; the map file must have been made with NoisyMapMaker since it could do that (an older one still works, with the roads of its routes). The map shows every road, with the one ahead bright and its name above. With riding help the bike stays on the road of the same name, or else on the bigger one; to turn off, brake for the side road and hold the lean towards it over the last 60 m (on auto the lean is enough, from further off). Again for the next one on that side. On auto it finds its own way, and turns round where a road ends. A map can stop at an outline: roads that leave it stay shut there by barriers and a DIVERSION sign. Distance and crashes count, laps do not.
- **Bike:** the class you ride, in races and on free rides, remembered for next time.
  - **Sportbike:** about 155 mph, the lightest and quickest to turn.
  - **Supersport:** about 176 mph, and tips into corners quicker than the faster two.
  - **Superstock:** about 198 mph, a little slower everywhere than the superbike.
  - **Superbike:** the fastest, about 205 mph.
  - **Sidecar:** about 155 mph on three wheels, with the chair on the left. It steers instead of leaning, its tail slides out under power, and it is wider and needs more room to turn round. The passenger moves by themselves: out over the chair in left turns, across behind the driver in right ones. It holds best once they are there, and less in lefts than in rights, so turn in smoothly. It has its own racing line, which auto and the riding help use.

  To change the order they are listed in, move them round in `ARR_BIKE_ORDER` at the top of `game/settings/game_settings.gd`; nothing saved changes with it. Each class has its own lap times and ghosts. Laps from before there were classes are the superbike's.
- **Route and time of day:** picked before you ride. **Current machine time** lights the island for the hour on your computer's clock, and keeps it for the whole ride. In summer the sun rises about 5:15 and sets about 20:40; in winter about 8:25 and 16:00. After dark there is a moon, and the bike has its headlight on, which swings into the bends. **Look round the island** goes to the fly camera instead.
- **Season and weather:** by the date, or any season you pick; another season has to be loaded first. In winter the mountains are white and snow lies on the fields and verges, never on the road, which is wet. Autumn has gold trees and drifting leaves, spring fresh green and blossom. **Changing weather** brings spells of rain (snow in winter and high up), **Always dry** and **Always wet** keep it one way. **Rain and snow** in the options sets how much of it is drawn, which changes nothing about the road.
- **Riding help:** a slider, also in the options. At **None** you ride by yourself. From there it leans into the bends and brakes for them more and more, while you hold the throttle and steer on top. It eases your throttle only for a bend that is coming, never on a straight, so there you have the bike's full speed. At 0.3 it does a little, so you still run wide if you do nothing, and at **Easy** (0.5) nearly all of it. Past Easy it adds more and more throttle of its own once you have set off, and at **Auto** (1) it rides the lap by itself. Lean to move across the road; let go and the bike keeps the line you left it on, the more firmly the more help there is. F jumps between none, easy and auto on the way. A new game starts at 0.3. The help you use comes off the lap's score, see below.
- **Ghost:** a see-through rider that rides your own best lap again. Off at first; switch it on in the options. Every lap is recorded either way, so after one clean lap there is a ghost to race. The laps with the best score from the start and from a flying start are kept in `user://ghosts` for each route. The ghost evens out the riding help: it rides slower or faster than you did then, by as much as you have less or more help now. So after a lap with 0.3 help, set it to 0.2 and the ghost is 10% slower. More help during the lap speeds it up from there on. A lap with a crash is not kept, nor one ridden by auto.
- **Friends:** race the ghosts of friends, through a server that one of you runs ([NoisyServer](https://github.com/JyveAFK/NoisyServer), whose README says how to set it up). Type its address and press **Connect**. **Share my best laps** is off at first, and nothing of yours is sent before you switch it on; then your best laps of the route you have picked are sent, and new ones as you ride them. Give friends **your share code**. To race one of theirs, type their code and pick a lap: it rides as a pink ghost with their name and time above it, whatever the option for your own ghost says, until you pick another or press **Race without them**. It evens out the riding help in the same way, and says how much slower or faster than their real time it rides. Laps on a wet road, with riding help or on another class than the superbike say so, and you can race them on any bike. Only laps of the same map, route and roads are offered, so you both need the same version of the game, and for a real place the same map file. A picked lap is kept, so it also works without the server. **Take my laps off the server** removes them all and stops sharing. All of this is in `user://share`; `share.cfg` there has your secret key, so don't give that file away.
- **Sound:** each class has an engine of its own, which follows the revs, the throttle and the gear changes, and pops when you shut the throttle at high revs. You hear rivals where they are, higher as they come and lower once they are past. The wind grows with speed and drops behind another rider; tyres sound different on tarmac, a wet road, gravel and grass, and are heard before they let go. All sounds are made up by a script for now. To use recordings of real engines, bikes or cars, see **An engine's sound** in [CODEMAP.md](CODEMAP.md).
- **Dials:** revs, with the red zone, the gear and how much riding help is on, and the speed in mph. Beside them a small tyre fills up and turns from blue to green as the tyres warm, and says when the road is damp or wet. Off, small, normal or large in the options.
- **Route map:** the whole route with north up, or zoomed: the road ahead, with the way you face up, your route bright and every other road faint. It shows a mile ahead; choose from half a mile to two in the options, or change `Flt Zoom Miles` on `HUD/RouteMap` in `game/main.tscn`, which the options multiply. M goes from one to the other, to off.
- **Options:** riding help, the dials, the route map, chase camera distance, the touch controls, volume (all of it, engines, wind, and road and rain), tyres that need warming up, detail, shadows, far tree shadows, rain and snow, tree distance, smooth edges, sharpness, frame limit, the ghost, the debug read-out and fullscreen. All are used at once except the tree distance, which needs the island loaded again.
- **Lap time:** above the route map while you ride, so it hides with the map. It starts at the start line, and starts again each time you have been all the way round to it. Rolling back over the line and forward again is not a lap. Dashes mean this lap has no time: you got on part of the way round, or cut across.
- **Your numbers:** on the pause card, for this island (seed): the distance ridden and the crashes, and for every route the laps, the best score, the quickest time and the average score of the last 5, with the 5 best laps of the route you are on. A lap with a crash counts. Nothing that auto rides does. Kept in `user://stats`, a small text file for each island; delete it to start from zero.
- **Score:** 10 points for each mph of the lap's average speed, less the riding help: a lap at 100 mph is 1000 points without help, 700 with 0.3 and 100 with 0.9. The most help you used while riding that lap counts, whatever it is at the line. Laps are ranked by score, with their real time and help beside it. Laps from before there were scores: those ridden alone have got theirs; for those with help nobody noted how much, so they only have a time ("some help").
- **Wet laps:** a lap with any of it on a wet road is kept apart from the dry ones, both in your numbers (pick the bike, and dry or wet, at the top) and for the ghost. The ghost you race is the one for the road as it is at the start.
- **About:** the version, who made what, the credits of the real maps you have with where each one is, and the licences of Godot and everything in it.
- **Esc** (Start on a gamepad), or **Tab** while riding, pauses. Tab again carries on. The settings are saved in `user://settings.cfg`. Fullscreen does nothing while the game runs inside the editor.

## Keys

| Key | |
| --- | --- |
| B | (Not in a time trial or a race.) Get on the bike at the start of the route (on a free ride, on the road nearest to where you are looking from), and off again. While riding along (R), take over from there |
| W S, A D (or the arrows) | On the bike: throttle and brakes, lean left and right |
| C | On the bike: chase view or rider's view |
| F | On the bike: riding help none, easy, auto |
| 1, 2, 3, 4 | Stopped in the pit bay, hold for: fuel, road tyres, wet tyres, toilet. On a gamepad the cross (up, left, right, down), on a touch screen the buttons themselves |
| M | The route map: whole, zoomed, off |
| R | Ride along the chosen route at racing speed, and stop again. Not on a free ride |
| N | Next route, or on a free ride the next start |
| Mouse wheel | Pace while riding, speed while flying |
| 1 to 9 | While flying, viewpoints: from the mountain, over the bay, town fields, along the hills, the central valley, the northern plain, the mountain road from above, a closed junction, the whole island |
| Tab | On the bike or riding along: pause, with your numbers |
| Right mouse or Tab | While flying: look |
| W A S D, E, Q, Shift | Fly, up, down, fast |
| F3 | Show the debug read-out (version, frame rate, speed, place, keys), and hide it again. Hidden every time the game starts, also if it was on when you quit |

A gamepad works too: triggers, left stick, and Y for the view.

## Touch controls

On a phone or tablet, also in its browser, the controls are on the screen. Hold the left or right half to lean: a little near the middle, fully towards the edge, and slide to change it. Brake is the down arrow in the bottom left corner, accelerate the up arrow in the bottom right. Pause and the rider's view are at the top, and the route map and the dials move up out of the way. **Touch controls** in the options shows them always or never; with **Always** the mouse works as one finger, to try them on a computer. Flying round the island still needs keys and a mouse. Going back (button or swipe) pauses on Android.

In a computer's browser the game starts with lighter settings than on the desktop, which the options can change. The web and phones have no real sun shadows, as their renderer makes sunlit things far too bright with them. Loading takes longer there, because everything is drawn once first to avoid freezes while riding. For the exact times, open the browser's developer tools (F12), pick Console and type `Timing` in its filter box.

## On a phone

A phone or tablet uses the Compatibility renderer and starts with everything at its fastest: the shortest view, no shadows, the fewest trees, a plain sea, half sharpness and at most 60 frames a second. If yours has speed to spare, turn things up in the options; Sharpness makes the biggest difference to the look. The first start takes longer than on a computer, as the island is worked out on the phone. The Android preset in `export_presets.cfg` makes an app for 64-bit phones with Android 7 or later; signing keys are not in the project.

## In a browser

- **Making it:** export with the **Web** preset (it has Thread Support on, which the game needs), then `python tools/serve_web.py FOLDER` shows it at `http://localhost:8060/` on your own computer. It can't be opened as a file, and a site that hosts it has to send the two cross-origin isolation headers (itch.io has a switch for that, SharedArrayBuffer support).
- **Web Build**, a group on the `Main` node in `game/main.tscn`: **Auto** switches it on by itself in a browser, **On** does so on a computer too, to try it (add `--rendering-method gl_compatibility` for the browser's renderer; its settings are then in `user://settings_web.cfg`, apart from your own), and **Off** never. It starts with low clouds and detail, 80% sharpness and no smooth edges, all of which you can set there. A phone's browser starts as low as the app does. Players can change everything in the options, and what they pick is kept.
- **Automatic quality** then changes sharpness, clouds and smooth edges during the ride to hold 60 frames a second (`Int Web Target Fps`, or the frame limit in the options if that is lower). A few seconds of slow frames and it draws less, down to 50% sharpness (`Flt Web Lowest Sharp`). After a while of good ones it tries more, a step at a time, and takes back what turns out too slow. If drawing less does not help, it goes back. What a player picks stays as it is; switching it off and on again in the options hands everything back to it. F3 shows what it is at, and lines with `[Timing]` in the browser's console (F12) say when it changed something and why.
- There is no **Quit** or **Folder** button there, so real places can't be added yet. The island, settings and lap times are kept in the browser, until you clear its data for the site.

## The bike

Leaning turns it, and it turns less the faster it goes, so brake before the corner. Tyres share their grip between turning and braking, and grass has less than half the grip of tarmac. A soaked road leaves three quarters of the grip. The tyres start cold, with a little less grip, and are warm after about a minute of riding; rain and standing still cool them. **Tyres need warming up** in the options turns that off. The riding help allows for both. Crests taken fast enough are jumps. Brushing a barrier costs speed; hitting it hard, losing grip, landing too hard or reaching the sea is a crash, and you are back on the road after 3 seconds. Trees are not solid yet. Hedges, walls, fences and railings beside the road act like barriers. Grass banks can be ridden along: they slow the bike and steer it back, and only a hard hit throws you off. Under 5 mph it turns very tightly and keeps rolling as long as you steer hard, even on the brakes: straighten up to stop. Slowing down into such a turn the rider stands on the pegs. Clipping one marker post costs a little speed; hitting it squarely, or two within a second, is a crash.

Its settings (top speed, power, brakes, lean, cameras) are on the `Bike` node in `game/main.tscn`. The lean you see grows with speed: `Flt Slow Lean`, `Flt Slow Speed` and `Flt Full Lean Speed` set how. What each class changes from that is `DIC_CLASSES` in `game/bike/motorbike_controller.gd`. The bikes and riders are placeholders: put your own in `arrBikes` (one for each class) and `scnRider` on `Bike/Model`, and the sidecar's in `scnBike`, `scnRider` and `scnPassenger` on `Bike/SidecarModel`.

## The island

About 17 by 49 km and 590 square km, close to the Isle of Man's size, but invented: no real map data comes with the game. The seed decides the coast, a wide bay with gentle land for a town, the main mountain (about 600 m) behind the bay, hills parted by a central valley, a flat northern plain, glens, woods, beaches and cliffs. The title screen starts with seed 1.

To make it all again, delete the files in `user://maps`, or change any setting that shapes the island.

## The roads

Twelve public roads meeting at eight places, four link roads between them, and about 65 side roads: country lanes that end at a house, streets in the towns and villages, and one short housing estate by the bay. About 180 km in all. The high moor has no side roads.

Two of the eight places have a large roundabout with a solid middle, two villages a small painted one, and there is a pair of small ones side by side on the way out of the bay town. Go round to the left; the bollards on the islands are solid. Some turnings in towns and villages, and the one into the estate, have a lane in the middle of the road for turning right, with stripes before and after it. Here and there is gravel beside the road: outside bends, at field gates, by the mouths of lanes, and a place to stop at the view over the bay. It slows the bike and has less grip, but is no crash by itself.

A route is a list of roads; every other one it passes is closed with barriers. Lap times are estimates from the corners, braking and hills.

What stands beside the road changes along the way: town, village, tree tunnel, hedged lane, open farmland, grass banks, open moor and coast. The land decides, and any stretch can be set by hand in `ARR_BY_HAND` in `game/roads/road_sides.gd`. `tools/side_check.gd -- --list` prints where each one is.

Towns have terraced houses along the road and more streets behind them, villages have cottages, and there are farms on the lowland and a few huts and cairns on the moor. Windows light up after dark. A name board and a 30 sign stand where each town and village begins, arrow boards on the tight corners, and a name board before each named corner; the debug read-out (F3) shows the name too. Names and places come from the seed. Houses, signs and poles are solid. All of it is placeholder: colours, sizes and words are at the top of `game/roads/road_places.gd`, and the start and finish is a scene of its own, `game/roads/start_line.tscn`.

In the tree tunnels, tall and small trees lean over the road with shrubs beneath them. How many, how tall and how far they lean is in `game/roads/road_side_trees.gd`. The woods mix the same four kinds of tree: see `Tree Mix` on `NoiseTerrain` in `game/main.tscn`.

| Route | Miles | About |
| --- | --- | --- |
| Test lap: bay, coast, up the link road and down the mountain | 11.9 | 6 min |
| Full course: over the mountain, the plain, the west coast and the valley | 42.3 | 20 min |
| Full course and southern hills | 55.9 | 27 min |
| Northern plain lap | 20.3 | 10 min |
| Warm-up lap: down the south side, Hollow lane and the bay | 8.3 | 4 min |
| Barley lane lap: the northern plain and back along the coast | 16.9 | 8 min |
| South valley lap: from the south town over to the valley road | 14.4 | 7 min |
| West hills lap: from the west town over the hills | 12.1 | 6 min |

The last four use the link roads. On an island with no room for one of them, its lap is the test lap instead.

Terrain, sea, clouds and trees are from [NoisyTerrain](https://github.com/JyveAFK/NoisyTerrain). Where things are in the code: [CODEMAP.md](CODEMAP.md).
