class_name MotorbikeController
extends Node3D
## An arcade road-racing motorbike: throttle, brakes, a visible lean that does the turning, jumps
## over crests, wheelies, brushes with walls and crashes, seen from behind or from the rider's eyes.
## It is worked out from the ground's height, not with a physics body, so it is steady at 200 mph and
## works on ground without collision. It holds no lap times or other game rules; it reports what
## happens through signals.
##
## Drop it in:
##   1. Make a MotorbikeController node on the ground, facing -Z. Copy motorbike_model.gd, sidecar_model.gd,
##      kart_model.gd, grand_prix_model.gd, stock_car_model.gd, trolley_model.gd, trolley_wheel.gd, skater_model.gd and skate_legs.gd too: they make the bike and rider you see (placeholders, or your own models in their slots).
##   2. Ground with collision: set intGroundMask. Ground without (heightmaps, streamed worlds): set
##      cbGroundHeight to a func(x, z) -> float, in the same space as this node's global_position.
##   3. Optional: cbGrip, a func(x, z) -> float, 1 on tarmac and about 0.45 on grass. cbWall, a
##      func(from: Vector3, to: Vector3) -> Vector3, for walls that are not in the physics world: the
##      way out of the one in between, or zero. Other walls need
##      collision on intWallMask. cbBank, a func(from: Vector3, to: Vector3) -> Vector3, for banks the
##      wheels ride up instead: x and z point back down it, as long as the share of it climbed
##      (0 to 1); y is how high the wheels then are (m). Zero away from one. cbRespawn, a func(vc3Crashed) -> Transform3D, says where to get
##      back on after a crash (left empty: on the spot). cbCorner, a func() -> float, 0 on a long
##      straight to 1 as a corner nears, moves the chase camera in ahead of time (left empty: it
##      follows the lean).
##   4. Leave bolPlayerControlled on for the player: it reads the keys below (added to the InputMap
##      if missing) and makes its own camera. AI rides it through bolUseOverride and the overrides.
##   5. It moves every drawn frame, not on the physics tick: if the project uses physics
##      interpolation, turn it off for this node. A world with a floating origin calls shift().
##
## Keys (the default actions; on a gamepad: triggers, left stick, Y and the back button):
##   W / S       throttle / brakes (held at a standstill: walk it backwards)
##   A / D       lean left / right
##   C           chase view / rider's view
##
## How it rides: leaning is what turns it, and it turns less the faster it goes, so a corner taken
## too fast runs wide. Slowly, the handlebars do most of that: the lean you see grows with speed.
## A tap of a key leans it a little, holding it leans it all the way. Tyres share their grip
## between turning and braking, so brake before leaning. Slower than fltStandSpeed it turns
## very tightly, and keeps rolling while it is steered hard, even on the brakes: straighten up to stop.
## Tyres hold less on a wet road (set fltSurface as it gets wet) and, with bolTyreWarmth on, while they are cold:
## riding hard warms them, gentle riding and water cool them. hold() is what is left of their grip.
## In a banked bend (set fltCamber to how the road tilts under it) the road holds it as well, so it can lean further
## and go round faster.
## Slowing down into such a turn the rider stands on the pegs; pulling away, the rider stays seated. A grass bank slows it and steers it back, unless hit hard.
## It leaves the ground wherever the road drops away faster than gravity pulls it down.
##
## Classes: enmClass, or set_class() at any time, makes it a superbike (the numbers below as you set them), a
## superstock, supersport or sportbike, a racing sidecar, a go-kart, a roller skater, a shopping trolley with an engine, a Grand Prix car or a stock car; DIC_CLASSES has what each changes.
##
## Tuning and colours of the player's own: fill in dicTune and arrPaint, then call set_class(). own_number() still gives
## the numbers without the tuning, for others on the same bike.
##
## The sidecar (bolSidecar) has three wheels, with the chair on the left. It steers and does
## not lean: fltLean is then only how hard it turns. A passenger moves across by themselves to hold it down, out over the
## chair in left turns and behind the driver in right ones, and until they are there it can't turn as hard. It turns a
## little less hard to the left, slides its tail out under power, slides wide where a bike would fall, and is wider
## (fltWider), for walls and for the edge of the road.
##
## The go-kart steers and slides wide as the sidecar does (bolSteers), without a passenger. It has more grip than any bike can
## lean for, so its steering asks for sideways pull, not for lean (fltPullRate); fltLean is then only the lean that would
## turn a bike as hard. A crash is a spin with the driver still in the seat (bolSpins).
##
## The roller skater (bolSkates) leans as a bike does, but has legs for an engine (objLegs, SkateLegs): holding the throttle pushes, which
## tires them; letting go they tuck in and coast, which rests them; the brake drags a skate. Pushing when already too fast, or leaning
## on the last of the grip, makes them wobble, and in the end fall.
##
## The shopping trolley steers as the go-kart does, but it is tall and narrow: turned harder than fltTipPull it goes up on two wheels
## (fltTip), and over if that goes on, long before its tyres let go. Ease off or steer the other way to put it down. One of its
## front wheels has a mind of its own (objWheel, TrolleyWheel) and pulls it aside. steer_for() stays below what tips it.
##
## The two cars steer, slide and spin as the go-kart does, but are much longer (fltLonger). The Grand Prix car's wings press it onto the
## road, the faster the harder (fltDownforce): tyre_grip() is what its tyres hold at the speed it has now, so it can brake and turn far
## harder at speed than slowly, and it stays down over crests that throw a bike into the air. The stock car is heavy, has little of that,
## and takes a harder knock before it spins (fltSturdy, for the game to use).

signal took_off
signal landed(fltFallSpeed: float)
signal wall_brushed(fltHitSpeed: float)
signal crashed(strWhy: String)
signal recovered
signal view_changed(bolRiderView: bool)
## Another class: nodModel may now be another node, with other parts.
signal class_changed

enum Class { SUPERBIKE, SUPERSTOCK, SUPERSPORT, SPORTBIKE, SIDECAR, KART, SKATER, TROLLEY, GRAND_PRIX, STOCK_CAR }
const ARR_CLASS_NAMES: Array[String] = ["Superbike", "Superstock", "Supersport", "Sportbike", "Sidecar", "Go-kart", "Roller skates", "Shopping trolley", "Grand Prix car", "Stock car"]
## What each class has different from the numbers set on the node, which are the superbike's.
const DIC_CLASSES: Dictionary = {
	Class.SUPERBIKE: {},
	Class.SUPERSTOCK: { # Much the same bike, on road tyres and with less done to it.
		"fltTopSpeed": 88.5, "fltPower": 560.0, "fltLaunch": 9.2, "fltBraking": 15.2, "fltTyreGrip": 15.4,
		"fltSteerResponse": 3.3, "fltLeanRateDeg": 118.0, "fltFastLeanRateDeg": 70.0,
	},
	Class.SUPERSPORT: { # Less power, but lighter: quicker into a corner.
		"fltTopSpeed": 78.5, "fltPower": 430.0, "fltLaunch": 9.0, "fltBraking": 16.0, "fltTyreGrip": 16.2,
		"fltSteerResponse": 4.2, "fltLeanRateDeg": 140.0, "fltFastLeanRateDeg": 92.0,
	},
	Class.SPORTBIKE: { # Two cylinders, and the nimblest of them.
		"fltTopSpeed": 69.5, "fltPower": 325.0, "fltLaunch": 8.0, "fltBraking": 15.6, "fltTyreGrip": 15.8,
		"fltSteerResponse": 4.8, "fltLeanRateDeg": 155.0, "fltFastLeanRateDeg": 108.0,
	},
	Class.SIDECAR: {
		"bolSteers": true, "bolSidecar": true, "fltTopSpeed": 69.5, "fltPower": 330.0, "fltLaunch": 7.0, "fltBraking": 13.0, "fltCoasting": 1.6,
		"fltTyreGrip": 14.0, "fltSteerResponse": 4.0, "fltLeanRateDeg": 105.0, "fltFastLeanRateDeg": 78.0, "fltTightestTurn": 7.0, "fltStandingTurn": 3.0,
		"fltWheelbase": 1.7, "fltWider": 0.5, "fltBrushLoss": 0.45,
	},
	Class.KART: { # A long circuit kart: 125 cc, about 45 hp and six gears. Little power, a lot of grip.
		"bolSteers": true, "bolSpins": true, "fltPullRate": 75.0, "fltTopSpeed": 53.6, "fltPower": 180.0, "fltLaunch": 8.0, "fltBraking": 16.0,
		"fltCoasting": 1.8, "fltTyreGrip": 20.0, "fltMaxLeanDeg": 68.0, "fltSteerResponse": 6.0, "fltTightestTurn": 4.5, "fltStandingTurn": 2.5,
		"fltWheelbase": 1.05, "fltWider": 0.35, "fltSlideDeg": 13.0, "fltSlideDrag": 1.2, "fltBrushSpeed": 9.0, "fltBrushLoss": 0.4,
		"fltChaseHeight": 1.75, "fltChaseLookHeight": 0.55,
	},
	Class.SKATER: { # fltPower is a sprint with fresh legs; the rest of what the legs do is under "Roller skates" below.
		"bolSkates": true, "fltTopSpeed": 25.0, "fltPower": 9.5, "fltLaunch": 3.2, "fltBraking": 5.0, "fltCoasting": 0.0, "fltTyreGrip": 8.5,
		"fltMaxLeanDeg": 44.0, "fltLeanRateDeg": 130.0, "fltFastLeanRateDeg": 85.0, "fltSteerResponse": 4.5, "fltSlowLean": 0.5, "fltSlowSpeed": 2.0,
		"fltFullLeanSpeed": 8.0, "fltTightestTurn": 2.5, "fltStandingTurn": 1.0, "fltWheelbase": 0.5, "fltGrassDrag": 3.0, "fltHardLanding": 9.0,
		"fltRestartSpeed": 4.0, "fltChaseNear": 3.0, "fltChaseFar": 4.4, "fltChaseHeight": 1.95, "fltChaseLookHeight": 0.85, "fltFastFov": 82.0,
	},
	Class.TROLLEY: { # Tall, narrow, and never meant for this: what it holds in a bend is fltTipPull, not its tyres.
		"bolSteers": true, "fltPullRate": 32.0, "fltTopSpeed": 31.3, "fltPower": 100.0, "fltLaunch": 5.5, "fltBraking": 7.5,
		"fltCoasting": 1.6, "fltTyreGrip": 11.0, "fltMaxLeanDeg": 55.0, "fltSteerResponse": 4.5, "fltTightestTurn": 3.5, "fltStandingTurn": 1.5,
		"fltWheelbase": 0.92, "fltWider": 0.1, "fltSlideDeg": 5.0, "fltGrassDrag": 6.5, "fltBrushSpeed": 5.0, "fltBrushLoss": 0.45, "fltHardLanding": 10.0,
		"fltRestartSpeed": 8.0, "fltTipPull": 7.5, "fltStrayPull": 0.9, "fltSnatchPull": 2.4,
		"fltChaseNear": 3.2, "fltChaseFar": 4.8, "fltChaseHeight": 2.15, "fltChaseLookHeight": 0.95, "fltFastFov": 84.0,
	},
	Class.GRAND_PRIX: { # An open racing car with big wings: about 1000 hp in 900 kg. About 1.8 g in a slow bend, 4 g in a fast one.
		"bolSteers": true, "bolSpins": true, "fltPullRate": 80.0, "fltTopSpeed": 96.0, "fltPower": 830.0, "fltLaunch": 13.0, "fltBraking": 44.0,
		"fltCoasting": 3.0, "fltTyreGrip": 18.0, "fltDownforce": 0.0034, "fltMaxLeanDeg": 79.0, "fltSteerResponse": 3.6, "fltTightestTurn": 7.5, "fltStandingTurn": 5.0,
		"fltWheelbase": 3.4, "fltWider": 0.65, "fltLonger": 3.4, "fltSlideDeg": 6.0, "fltSlideDrag": 1.0, "fltScrub": 9.0, "fltGrassDrag": 7.0,
		"fltBrushSpeed": 6.5, "fltBrushLoss": 0.5, "fltChaseNear": 5.6, "fltChaseFar": 8.6, "fltChaseHeight": 2.05, "fltChaseLookHeight": 0.7, "fltFastFov": 92.0,
	},
	Class.STOCK_CAR: { # A big V8 in the front of 1600 kg of steel: about 670 hp, and brakes and tyres that have a lot to do.
		"bolSteers": true, "bolSpins": true, "fltPullRate": 34.0, "fltTopSpeed": 87.0, "fltPower": 320.0, "fltLaunch": 7.2, "fltBraking": 12.5,
		"fltCoasting": 1.8, "fltTyreGrip": 13.0, "fltDownforce": 0.0004, "fltMaxLeanDeg": 62.0, "fltSteerResponse": 3.6, "fltTightestTurn": 8.0, "fltStandingTurn": 5.5,
		"fltWheelbase": 2.79, "fltWider": 0.65, "fltLonger": 2.9, "fltSturdy": 1.5, "fltSlideDeg": 12.0, "fltSlideDrag": 1.4, "fltScrub": 6.0,
		"fltBrushSpeed": 10.0, "fltBrushLoss": 0.3, "fltChaseNear": 5.6, "fltChaseFar": 8.8, "fltChaseHeight": 2.4, "fltChaseLookHeight": 0.95,
	},
}

const DIC_DEFAULT_KEYS: Dictionary = {
	"bike_throttle": [KEY_W, KEY_UP],
	"bike_brake": [KEY_S, KEY_DOWN],
	"bike_left": [KEY_A, KEY_LEFT],
	"bike_right": [KEY_D, KEY_RIGHT],
	"bike_view": [KEY_C],
}
## Gamepad axes: action -> [axis, direction].
const DIC_DEFAULT_STICKS: Dictionary = {
	"bike_throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"bike_brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"bike_left": [JOY_AXIS_LEFT_X, -1.0],
	"bike_right": [JOY_AXIS_LEFT_X, 1.0],
}
const DIC_DEFAULT_PAD_BUTTONS: Dictionary = {
	"bike_view": JOY_BUTTON_Y,
}
const FLT_DEADZONE: float = 0.12
const FLT_GRAVITY: float = 9.8
## Pressed down this hard for each m/s2 that wings add to the grip (fltDownforce).
const FLT_PRESSED: float = 0.6
## The longest step worked out in one go (s); longer frames are cut up.
const FLT_STEP: float = 1.0 / 120.0
## Closer to the ground than this still counts as on it (m): the suspension's reach.
const FLT_TOUCHING: float = 0.07
## The front starts to lift where a crest takes this share of the weight off the wheels, before they leave the
## road; and once it does, this quickly (per second).
const FLT_LIGHT: float = 0.6
const FLT_LIFT_RATE: float = 10.0
## Higher off the ground than this the chase camera stays back no further (m).
const FLT_JUMP_SEEN: float = 3.0
## The ray for ground with collision starts this far above the wheels (m): the highest step up.
const FLT_STEP_UP: float = 0.6
## Speeds at the top of each gear, as a share of the top speed (for the read-out and the sound).
const ARR_GEARS: Array[float] = [0.36, 0.5, 0.63, 0.76, 0.88, 1.02]

## Which bike it is: see DIC_CLASSES. While it runs, change it with set_class().
@export var enmClass: Class = Class.SUPERBIKE

@export_group("Engine and brakes")
@export var fltTopSpeed: float = 91.5           # m/s on the flat (91.5 is about 205 mph)
@export var fltLaunch: float = 9.5              # m/s², the most it can pull before the front lifts too far
@export var fltPower: float = 620.0             # watts per kg, bike and rider together
@export var fltBraking: float = 16.0            # m/s², never more than the tyres hold (fltTyreGrip)
@export var fltCoasting: float = 1.2            # m/s², engine braking with the throttle shut

@export_group("Handling")
@export var fltMaxLeanDeg: float = 56.0
@export var fltLeanRateDeg: float = 125.0       # deg/s, how fast it tips in at low speed
@export var fltFastLeanRateDeg: float = 75.0    # and at top speed
@export var fltSteerResponse: float = 3.5       # how quickly a key press builds up
@export var fltSteerRelease: float = 8.0        # and dies away when let go or reversed
## The share of the lean that shows at fltSlowSpeed and below; it grows to all of it at
## fltFullLeanSpeed. It only changes the look: the bike turns just as well.
@export_range(0.0, 1.0) var fltSlowLean: float = 0.2
@export var fltSlowSpeed: float = 7.0           # m/s (7 is about 16 mph)
@export var fltFullLeanSpeed: float = 42.0      # m/s (42 is about 94 mph)
@export var fltTightestTurn: float = 5.0        # radius at low speed (m)
@export var fltStandSpeed: float = 2.24         # slower than this it turns tighter, stood on the pegs (2.24 is 5 mph)
@export var fltStandingTurn: float = 2.0        # radius then (m)
@export var fltCrawl: float = 1.8               # it does not slow below this in a hard turn (m/s; 1.8 is 4 mph)
## Sideways pull the tyres can hold on tarmac (m/s²).
@export var fltTyreGrip: float = 16.0
@export var fltWheelbase: float = 1.42
## Wings: so much more grip for each (m/s)² of speed (m/s²), as they press it onto the road. 0.0034 is 17 more at 70 m/s.
@export var fltDownforce: float = 0.0

@export_group("More than two wheels")
## It steers instead of leaning, and slides wide where a bike would fall.
@export var bolSteers: bool = false
## How fast the steering builds up sideways pull (m/s² each second). 0: it goes by lean, as a bike does.
@export var fltPullRate: float = 0.0
## A crash is a spin, with the driver still in the seat.
@export var bolSpins: bool = false
@export var fltWider: float = 0.0               # how much further than a bike it reaches to each side (m)
@export var fltLonger: float = 0.0              # and how much longer it is, half of it at each end (m)
@export var fltSturdy: float = 1.0              # how many times harder than a bike it may bump into others before it crashes
@export var fltSlideDeg: float = 11.0           # how far the tail comes out at the most
@export var fltSlideDrag: float = 1.6           # m/s² that costs
@export var fltScrub: float = 7.0               # m/s² lost while it slides wide

@export_group("Sidecar")
## With a chair on the left and a passenger: the sidecar class switches it on, and bolSteers with it.
@export var bolSidecar: bool = false
@export var fltPassengerTime: float = 0.35      # for the passenger to get from the middle to one side (s)
@export_range(0.5, 1.0) var fltNoPassenger: float = 0.78 # how hard it can turn before they are there, as a share
@export_range(0.5, 1.0) var fltChairTurn: float = 0.93 # and to the left, with the chair on the inside

@export_group("Roller skates")
## Legs instead of an engine: the skater class switches it on. Pushing flat out is fltPower, as long as the legs are fresh.
@export var bolSkates: bool = false
@export var fltTiredPower: float = 4.4          # watts per kg left when the legs are empty
@export var fltPushSpeed: float = 13.5          # m/s that legs can push up to, and wobble beyond (13.5 is 30 mph)
@export var fltRolling: float = 0.07            # what the wheels take on a smooth road (m/s2)
@export var fltTireTime: float = 45.0           # of pushing flat out until they are empty (s). 0: they never tire
@export var fltRestTime: float = 28.0           # to get them back, tucked in (s)
@export var fltWobbleTime: float = 2.6          # from the first wobble to a fall, if one goes on (s). 0: never

@export_group("Shopping trolley")
## Turned harder than this (m/s2 sideways) it goes up on two wheels: the trolley class sets it. 0: it never does.
@export var fltTipPull: float = 0.0
@export var fltTipTime: float = 0.35            # how slowly it goes over (s): full lock tips it in about 2.5 times this
@export var fltTipDeg: float = 26.0             # how far over it is when there is no way back
## One front wheel pulls it to either side, up to this hard (m/s2), and now and then snatches this much harder. 0: it runs true.
@export var fltStrayPull: float = 0.0
@export var fltSnatchPull: float = 0.0

@export_group("Tyre warmth")
## Off: the tyres always hold as if they were warm.
@export var bolTyreWarmth: bool = false
@export_range(0.5, 1.0) var fltColdGrip: float = 0.85   # share of their grip that cold tyres have
@export var fltWarmTime: float = 17.0           # to warm them up while using all of their grip (s): about a minute of hard riding
@export var fltCoolTime: float = 260.0          # to lose most of it while rolling gently on a dry road (s)
@export var fltWaterCools: float = 10.0         # how much faster on a wet road, for each part of the grip that takes

@export_group("Off the road")
@export var fltGrassDrag: float = 4.5           # m/s² lost where cbGrip gives 0.5 or less
@export var fltSlideTime: float = 0.25          # leaning past the grip this long is a crash (s)

@export_group("Walls and crashes")
@export_flags_3d_physics var intWallMask: int = 4
@export var fltBrushSpeed: float = 6.0          # hitting a wall faster than this, straight on, is a crash (m/s)
@export var fltBrushLoss: float = 0.35          # share of the hit speed lost along the wall
## A bank (cbBank) hit faster than this, straight on, is a crash (m/s); slower, it is ridden.
@export var fltBankCrash: float = 16.0
@export var fltBankDrag: float = 6.0            # m/s² lost high up a bank
@export var fltBankPush: float = 6.0            # m/s² it steers the bike back with there
@export var fltHardLanding: float = 13.0        # m/s
@export var fltCrashTime: float = 3.0           # until back on the bike (s)
@export var fltRestartSpeed: float = 12.0       # rolling again at this speed, where cbRespawn says (m/s)

@export_group("Ground")
@export_flags_3d_physics var intGroundMask: int = 1

@export_group("Player")
@export var bolPlayerControlled: bool = true
@export var bolInputEnabled: bool = true
@export var bolMakeCamera: bool = true

@export_group("Cameras")
@export var bolRiderView: bool = false
@export var fltChaseNear: float = 3.4           # behind the bike in and before corners (m)
@export var fltChaseFar: float = 7.0            # on a long straight
@export var fltChaseHeight: float = 2.2       # above the road; a little more on straights, less in corners
@export var fltChaseLookAhead: float = 6.0      # it looks at a spot this far in front of the bike (m)
@export var fltChaseLookHeight: float = 0.9     # and this high above the road
@export var fltFov: float = 68.0
@export var fltFastFov: float = 88.0            # at top speed
@export_range(0.0, 1.0) var fltChaseLean: float = 0.25  # share of the lean each view tilts with
@export_range(0.0, 1.0) var fltRiderLean: float = 0.55
## The share of a jump's height that the chase camera stays below it, so that you see the bike go up. 0: it goes
## up with the bike, and only the road drops away.
@export_range(0.0, 1.0) var fltJumpShows: float = 0.5

# --- your ground -----------------------------------------------------------
var cbGroundHeight: Callable
var cbGrip: Callable
var cbRespawn: Callable
var cbWall: Callable
var cbBank: Callable
var cbCorner: Callable

# --- state -----------------------------------------------------------------
## What tuning does to the numbers of any class: the name of a number -> how many times as much. Call set_class() after a change.
var dicTune: Dictionary[String, float] = {}
## The colours to show in place of the class's: see MotorbikeModel.arrPaint. Call set_class() after a change.
var arrPaint: Array[Color] = []
var nodModel: MotorbikeModel                    # what you see now: of a bike, a SidecarModel, a KartModel, a SkaterModel, a TrolleyModel, a GrandPrixModel or a StockCarModel
var nodCamera: Camera3D
var fltThrottle: float = 0.0                    # 0 .. 1
var fltBrake: float = 0.0                       # 0 .. 1
var fltSteer: float = 0.0                       # -1 left .. 1 right
var fltSpeed: float = 0.0                       # m/s forwards (negative: walking it back)
var fltHeading: float = 0.0                     # radians about Y
var fltLean: float = 0.0                        # radians, positive to the right: what turns it
var fltShownLean: float = 0.0                   # and what you see of it (fltSlowLean)
var fltRise: float = 0.0                        # m/s upwards
var fltAir: float = 0.0                         # metres off the ground
var fltAirTime: float = 0.0                     # of this jump, or of the last one (s)
var fltGrip: float = 1.0                        # what cbGrip gave last
var fltSurface: float = 1.0                     # share of the grip the weather leaves: 1 on a dry road. Set it from outside
var fltCamber: float = 0.0                      # radians the road falls to the bike's right: a banked bend helps it round. Set it from outside
var fltTyreHeat: float = 0.0                    # 0 cold .. 1 ready (bolTyreWarmth)
var fltBank: float = 0.0                        # how far up a bank, 0 .. 1 (cbBank)
var fltWheelie: float = 0.0                     # radians the front is up
var fltSlope: float = 0.0                       # radians the road climbs
var fltRevs: float = 0.0                        # 0 .. 1, for a rev counter or the engine's sound
var intGear: int = 1
var bolGrounded: bool = true
var bolStanding: bool = false                   # stood on the pegs, in a slow turn
var fltPassenger: float = 0.0                   # sidecar: where the passenger is, -1 over the chair .. 1 behind the driver
var fltSlide: float = 0.0                       # bolSteers: how far the tail is out, radians, positive in a right turn
var objLegs: SkateLegs = SkateLegs.new()        # bolSkates: how tired they are, and what they do now
var fltTip: float = 0.0                         # fltTipPull: up on two wheels, -1 gone over to the left .. 1 to the right
var objWheel: TrolleyWheel = TrolleyWheel.new() # fltStrayPull: the wheel with a mind of its own
var bolCrashed: bool = false
var fltCrashClock: float = 0.0
# overrides (AI and tests)
var bolUseOverride: bool = false
var fltThrottleOverride: float = 0.0
var fltBrakeOverride: float = 0.0
var fltSteerOverride: float = 0.0

var _nodBikeModel: MotorbikeModel = null
var _nodSidecarModel: SidecarModel = null
var _nodKartModel: KartModel = null
var _nodSkaterModel: SkaterModel = null
var _nodTrolleyModel: TrolleyModel = null
var _nodGrandPrixModel: GrandPrixModel = null
var _nodStockCarModel: StockCarModel = null
var _dicOwn: Dictionary = {}                    # the numbers as set on the node: the superbike's
var _vc3Bank: Vector3 = Vector3.ZERO            # what cbBank gave last
var _bolRolledIn: bool = false                  # has been faster than fltStandSpeed since it last stopped
var _fltContact: float = 0.0
var _fltSliding: float = 0.0
var _fltDip: float = 0.0
var _fltLight: float = 0.0                      # weight a crest takes off the wheels, 0 .. 1; only for the pose
var _fltGroundRise: float = 0.0                 # m/s the ground under it went up in the last step
var _fltPull: float = 0.0                       # m/s² along the road, smoothed, for the pose
var _fltCloseness: float = 0.0
var _fltCamHeading: float = 0.0
var _fltCamLean: float = 0.0
var _fltCamY: float = 0.0
var _fltCamBelow: float = 0.0                   # how far the chase camera stays below a jump (m)
var _vc3Slide: Vector3 = Vector3.ZERO           # the crash: the bike's velocity
var _vc3Rider: Vector3 = Vector3.ZERO           # where the rider is, and how fast
var _vc3RiderSpeed: Vector3 = Vector3.ZERO


func _ready() -> void:
	fltHeading = _heading_of(global_transform)
	for nodChild: Node in get_children():
		if nodChild is SidecarModel:
			_nodSidecarModel = nodChild
			_nodSidecarModel.visible = false
		elif nodChild is GrandPrixModel: # (Before the kart: both cars are KartModels too.)
			_nodGrandPrixModel = nodChild
			_nodGrandPrixModel.visible = false
		elif nodChild is StockCarModel:
			_nodStockCarModel = nodChild
			_nodStockCarModel.visible = false
		elif nodChild is KartModel:
			_nodKartModel = nodChild
			_nodKartModel.visible = false
		elif nodChild is SkaterModel:
			_nodSkaterModel = nodChild
			_nodSkaterModel.visible = false
		elif nodChild is TrolleyModel:
			_nodTrolleyModel = nodChild
			_nodTrolleyModel.visible = false
		elif nodChild is MotorbikeModel:
			_nodBikeModel = nodChild
			_nodBikeModel.visible = false
	set_class(enmClass)
	if bolPlayerControlled:
		ensure_actions()
		if bolMakeCamera:
			nodCamera = Camera3D.new()
			nodCamera.name = "BikeCamera"
			nodCamera.top_level = true
			nodCamera.near = 0.1
			nodCamera.far = 80000.0
			add_child(nodCamera)
			nodCamera.make_current()
	place(global_transform)


static func ensure_actions() -> void:
	for strAction: String in DIC_DEFAULT_KEYS:
		if InputMap.has_action(strAction):
			continue
		InputMap.add_action(strAction, FLT_DEADZONE)
		for intKey: Key in DIC_DEFAULT_KEYS[strAction]:
			var evKey: InputEventKey = InputEventKey.new()
			evKey.physical_keycode = intKey
			InputMap.action_add_event(strAction, evKey)
		if DIC_DEFAULT_STICKS.has(strAction):
			var evStick: InputEventJoypadMotion = InputEventJoypadMotion.new()
			evStick.axis = DIC_DEFAULT_STICKS[strAction][0]
			evStick.axis_value = DIC_DEFAULT_STICKS[strAction][1]
			InputMap.action_add_event(strAction, evStick)
		if DIC_DEFAULT_PAD_BUTTONS.has(strAction):
			var evButton: InputEventJoypadButton = InputEventJoypadButton.new()
			evButton.button_index = DIC_DEFAULT_PAD_BUTTONS[strAction]
			InputMap.action_add_event(strAction, evButton)


## Makes it a bike of another class, a sidecar, a go-kart, a skater, a trolley or a car. Best while it stands still.
func set_class(enmNew: Class) -> void:
	for enmOne: Class in DIC_CLASSES:
		for strNumber: String in DIC_CLASSES[enmOne]:
			if not _dicOwn.has(strNumber):
				_dicOwn[strNumber] = get(strNumber)
	for strNumber: String in dicTune:
		if not _dicOwn.has(strNumber):
			_dicOwn[strNumber] = get(strNumber)
	for strNumber: String in _dicOwn:
		var varNumber: Variant = (DIC_CLASSES[enmNew] as Dictionary).get(strNumber, _dicOwn[strNumber])
		set(strNumber, float(varNumber) * dicTune[strNumber] if dicTune.has(strNumber) else varNumber)
	enmClass = enmNew
	fltPassenger = 0.0
	fltSlide = 0.0
	fltTip = 0.0
	objWheel.reset()
	objLegs.reset(true)
	_show_model()
	class_changed.emit()


## One of the numbers as it was set on the node, whatever the class and the tuning changed it to: the superbike's.
func own_number(strNumber: String) -> float:
	return float(_dicOwn.get(strNumber, get(strNumber)))


func _show_model() -> void:
	var nodWas: MotorbikeModel = nodModel
	if enmClass == Class.SIDECAR:
		if _nodSidecarModel == null:
			_nodSidecarModel = SidecarModel.new()
			_nodSidecarModel.name = "SidecarModel"
			add_child(_nodSidecarModel)
		nodModel = _nodSidecarModel
	elif enmClass == Class.KART:
		if _nodKartModel == null:
			_nodKartModel = KartModel.new()
			_nodKartModel.name = "KartModel"
			add_child(_nodKartModel)
		nodModel = _nodKartModel
	elif enmClass == Class.SKATER:
		if _nodSkaterModel == null:
			_nodSkaterModel = SkaterModel.new()
			_nodSkaterModel.name = "SkaterModel"
			add_child(_nodSkaterModel)
		nodModel = _nodSkaterModel
	elif enmClass == Class.TROLLEY:
		if _nodTrolleyModel == null:
			_nodTrolleyModel = TrolleyModel.new()
			_nodTrolleyModel.name = "TrolleyModel"
			add_child(_nodTrolleyModel)
		nodModel = _nodTrolleyModel
	elif enmClass == Class.GRAND_PRIX:
		if _nodGrandPrixModel == null:
			_nodGrandPrixModel = GrandPrixModel.new()
			_nodGrandPrixModel.name = "GrandPrixModel"
			add_child(_nodGrandPrixModel)
		nodModel = _nodGrandPrixModel
	elif enmClass == Class.STOCK_CAR:
		if _nodStockCarModel == null:
			_nodStockCarModel = StockCarModel.new()
			_nodStockCarModel.name = "StockCarModel"
			add_child(_nodStockCarModel)
		nodModel = _nodStockCarModel
	else:
		if _nodBikeModel == null:
			_nodBikeModel = MotorbikeModel.new()
			_nodBikeModel.name = "Model"
			add_child(_nodBikeModel)
		nodModel = _nodBikeModel
	nodModel.arrPaint = arrPaint
	nodModel.show_class(enmClass)
	if nodWas != null and nodWas != nodModel:
		nodModel.bolHeadlight = nodWas.bolHeadlight
		nodWas.visible = false
	nodModel.visible = true


## The lean to give a model: one that steers shows how hard it turns, by how it slides and where a passenger is.
func model_lean() -> float:
	return fltLean if bolSteers else fltShownLean


## Puts the bike on the ground there, upright, at this speed. Only the heading of trnTo is used.
func place(trnTo: Transform3D, fltAtSpeed: float = 0.0) -> void:
	fltHeading = _heading_of(trnTo)
	fltSpeed = fltAtSpeed
	fltLean = 0.0
	fltSteer = 0.0
	fltRise = 0.0
	fltAir = 0.0
	fltWheelie = 0.0
	bolGrounded = true
	bolCrashed = false
	bolStanding = false
	fltPassenger = 0.0
	fltSlide = 0.0
	fltTip = 0.0
	objWheel.reset()
	objLegs.reset()
	_bolRolledIn = false
	fltBank = 0.0
	_vc3Bank = Vector3.ZERO
	_fltSliding = 0.0
	_fltDip = 0.0
	_fltPull = 0.0
	_fltLight = 0.0
	_fltGroundRise = 0.0
	_fltCamBelow = 0.0
	global_position = trnTo.origin
	_fltContact = _contact(global_position)
	if is_finite(_fltContact):
		global_position.y = _fltContact
	_fltCamHeading = fltHeading
	_fltCamLean = 0.0
	_fltCamY = global_position.y
	_pose(0.0)
	_place_camera(0.0)


## For a world with a floating origin: everything has just moved by -vc3Offset.
func shift(vc3Offset: Vector3) -> void:
	global_position -= vc3Offset
	_vc3Rider -= vc3Offset
	_fltContact -= vc3Offset.y
	_fltCamY -= vc3Offset.y
	if nodCamera != null:
		nodCamera.global_position -= vc3Offset


func forward() -> Vector3:
	return Vector3(-sin(fltHeading), 0.0, -cos(fltHeading))


## The share of their full grip that the tyres have now, wet road and cold tyres together. What is under
## the wheels (cbGrip) comes on top.
func hold() -> float:
	return fltSurface * (lerpf(fltColdGrip, 1.0, fltTyreHeat) if bolTyreWarmth and not bolSkates else 1.0)


## Sideways pull that warm tyres hold on dry tarmac at the speed it has now (m/s2): more the faster it goes, with wings.
func tyre_grip() -> float:
	return fltTyreGrip + fltDownforce * fltSpeed * fltSpeed


## What keeps it on the road (m/s2): its weight, and what the wings add.
func pressing() -> float:
	return FLT_GRAVITY + fltDownforce * FLT_PRESSED * fltSpeed * fltSpeed


## The furthest it can lean on tarmac now without letting go (radians). A sidecar differs from side to side: below 0
## asks for the left, above 0 for the right.
func most_lean(fltSide: float = 0.0) -> float:
	return minf(_lean_limit(fltSide), atan(maxf(tyre_grip() * hold() * 0.95 * side_hold(fltSide) / FLT_GRAVITY + _bank_help(fltSide), 0.05)))


## How far to turn the bars (-1 to 1) for this lean, with fltFirm of what is still missing on top. It may ask for more than there is,
## but not for more than keeps a trolley on its wheels.
func steer_for(fltWanted: float, fltFirm: float = 0.0) -> float:
	if fltPullRate <= 0.0:
		return fltWanted / most_lean(fltWanted) + (fltWanted - fltLean) * fltFirm
	if fltTipPull > 0.0:
		var fltUp: float = maxf(-fltTip * signf(fltWanted), 0.0) # Once some wheels are up, less, to put them down again.
		fltWanted = signf(fltWanted) * minf(absf(fltWanted), atan(maxf(fltTipPull * (0.95 - 0.6 * fltUp) / FLT_GRAVITY + _bank_help(fltWanted), 0.0)))
	return (tan(fltWanted) + (tan(fltWanted) - tan(fltLean)) * fltFirm) / tan(most_lean(fltWanted))


## The furthest it can lean to this side before it touches the road.
func _lean_limit(fltSide: float) -> float:
	return minf(deg_to_rad(fltMaxLeanDeg) + fltCamber * signf(fltSide), deg_to_rad(80.0))


## What a tilted road adds to its grip to this side, as a share of gravity; below 0 it takes some away.
func _bank_help(fltSide: float) -> float:
	return tan(fltCamber) * signf(fltSide)


## How hard its tyres have to hold it sideways now (m/s2): on a tilted road it does part of that itself.
func side_pull() -> float:
	return FLT_GRAVITY * absf(tan(fltLean) - tan(fltCamber))


## How far over it is, of the furthest it goes, 0 to 1.
func lean_share() -> float:
	return clampf(absf(fltLean) / _lean_limit(fltLean), 0.0, 1.0)


## Sidecar: the share of its grip it can turn with to this side now, as the passenger has got across to it.
func side_hold(fltSide: float) -> float:
	if not bolSidecar or fltSide == 0.0:
		return 1.0
	return lerpf(fltNoPassenger, 1.0, clampf(fltPassenger * signf(fltSide), 0.0, 1.0)) * (fltChairTurn if fltSide < 0.0 else 1.0)


## The corner it is turning now, or would at this lean: 1 / radius, positive to the right.
func bend() -> float:
	return _turn_rate() / maxf(absf(fltSpeed), 0.1)


func _unhandled_input(evInput: InputEvent) -> void:
	if bolPlayerControlled and bolInputEnabled and evInput.is_action_pressed("bike_view"):
		bolRiderView = not bolRiderView
		view_changed.emit(bolRiderView)


func _process(fltDelta: float) -> void:
	_read_controls(fltDelta)
	step(minf(fltDelta, 0.1))
	_pose(fltDelta)
	_place_camera(minf(fltDelta, 0.1))


## Moves on by this many seconds. Called every frame; tests can call it themselves.
func step(fltDelta: float) -> void:
	var intSteps: int = ceili(fltDelta / FLT_STEP)
	for intStep: int in intSteps:
		if bolCrashed:
			_tumble(fltDelta / float(intSteps))
		else:
			_ride(fltDelta / float(intSteps))


func _read_controls(fltDelta: float) -> void:
	var fltWanted: float = 0.0
	if bolUseOverride:
		fltThrottle = clampf(fltThrottleOverride, 0.0, 1.0)
		fltBrake = clampf(fltBrakeOverride, 0.0, 1.0)
		fltWanted = clampf(fltSteerOverride, -1.0, 1.0)
	elif bolPlayerControlled and bolInputEnabled:
		fltThrottle = Input.get_action_strength("bike_throttle")
		fltBrake = Input.get_action_strength("bike_brake")
		fltWanted = Input.get_axis("bike_left", "bike_right")
	else:
		fltThrottle = 0.0
		fltBrake = 0.0
	var bolMore: bool = fltWanted * fltSteer >= 0.0 and absf(fltWanted) > absf(fltSteer)
	fltSteer = lerpf(fltSteer, fltWanted, _ease(fltSteerResponse if bolMore else fltSteerRelease, fltDelta))


# ---------------------------------------------------------------- riding

func _ride(fltDelta: float) -> void:
	if cbGrip.is_valid():
		fltGrip = _feel_grip()
	if bolSidecar: # On the way as soon as the bars turn.
		fltPassenger = move_toward(fltPassenger, clampf(fltSteer * 2.0, -1.0, 1.0), fltDelta / maxf(fltPassengerTime, 0.01))
	_lean(fltDelta)
	if fltTipPull > 0.0:
		_tip(fltDelta)
		if bolCrashed:
			return
	if bolSkates:
		_skate(fltDelta)
		if bolCrashed:
			return
	elif bolGrounded:
		_drive(fltDelta)
	if bolTyreWarmth and not bolSkates:
		_warm_tyres(fltDelta)
	_stand()
	fltHeading = wrapf(fltHeading - _turn_rate() * fltDelta, -PI, PI)
	if bolCrashed or _move(fltDelta):
		return
	_follow_ground(fltDelta)


## A sidecar's wheels may be on two kinds of ground.
func _feel_grip() -> float:
	if fltWider <= 0.0:
		return float(cbGrip.call(global_position.x, global_position.z))
	var vc3Side: Vector3 = forward().cross(Vector3.UP) * fltWider
	return (float(cbGrip.call(global_position.x - vc3Side.x, global_position.z - vc3Side.z)) + float(cbGrip.call(global_position.x + vc3Side.x, global_position.z + vc3Side.z))) * 0.5


## Tips towards the lean being asked for. The rider never asks for more than the ground will hold,
## but coming onto grass already leaned over is another matter.
func _lean(fltDelta: float) -> void:
	var fltFast: float = clampf(absf(fltSpeed) / fltTopSpeed, 0.0, 1.0)
	var fltMost: float = minf(_lean_limit(fltSteer), atan(fltSpeed * fltSpeed / (_tightest() * FLT_GRAVITY)))
	fltMost = minf(fltMost, atan(maxf(tyre_grip() * hold() * fltGrip * 0.95 * side_hold(fltSteer) / FLT_GRAVITY + _bank_help(fltSteer), 0.05)))
	var fltRate: float = deg_to_rad(lerpf(fltLeanRateDeg, fltFastLeanRateDeg, fltFast)) * (1.0 if bolGrounded else 0.35)
	var fltWanted: float = fltSteer * fltMost if fltPullRate <= 0.0 else atan(fltSteer * tan(fltMost))
	if bolSkates and objLegs.fltWobble > 0.0: # Not quite where they want to go.
		fltWanted += sin(objLegs.fltClock * 7.0) * 0.16 * objLegs.fltWobble * objLegs.fltWobble
	if fltBank > 0.0 and fltWanted * _vc3Bank.dot(forward().cross(Vector3.UP)) < 0.0: # No room to lean into the bank.
		fltWanted *= lerpf(1.0, 0.3, fltBank)
	# (A bank holds the tyres up, where flat grass would let them go.)
	var bolSliding: bool = bolGrounded and fltBank <= 0.0 and fltSpeed > 8.0 and side_pull() > tyre_grip() * hold() * fltGrip * 1.12
	if bolSliding and not bolSteers: # A sliding bike is slow to pick up.
		fltRate *= 0.35
	# Eased as it gets there, so it settles instead of stopping dead.
	if fltPullRate <= 0.0:
		fltLean = move_toward(fltLean, fltWanted, minf(fltRate, absf(fltWanted - fltLean) * 9.0) * fltDelta)
	else: # The same with the pull: near the most, a little more lean would be a lot more of it.
		var fltPull: float = FLT_GRAVITY * tan(fltLean)
		var fltPullWanted: float = FLT_GRAVITY * tan(fltWanted)
		if fltStrayPull > 0.0:
			objWheel.fltStray = fltStrayPull
			objWheel.fltSnatch = fltSnatchPull
			fltPullWanted += objWheel.step(fltDelta, fltSpeed, bolGrounded)
		fltRate = fltPullRate * (1.0 if bolGrounded else 0.35)
		fltLean = atan(move_toward(fltPull, fltPullWanted, minf(fltRate, absf(fltPullWanted - fltPull) * 12.0) * fltDelta) / FLT_GRAVITY)
	if not bolGrounded:
		return
	if bolSteers: # With three wheels or more it slides wide, and does not fall.
		if bolSliding:
			fltSpeed = move_toward(fltSpeed, 0.0, fltScrub * fltDelta)
		return
	_fltSliding = _fltSliding + fltDelta if bolSliding else maxf(_fltSliding - fltDelta * 2.0, 0.0)
	if _fltSliding > fltSlideTime:
		crash("lost grip")


## Up on two wheels when it is turned too hard, down again when that stops, and the further over it is the less it takes.
func _tip(fltDelta: float) -> void:
	if not bolGrounded:
		return
	var fltPull: float = FLT_GRAVITY * (tan(fltLean) - tan(fltCamber)) # To the right; it tips the other way.
	var fltOver: float = absf(fltPull) / fltTipPull - 1.0
	var fltSide: float = -signf(fltPull)
	if fltTip != 0.0 and fltSide != signf(fltTip): # Pulled back down.
		fltTip = move_toward(fltTip, 0.0, (absf(fltPull) / fltTipPull + 1.0) / maxf(fltTipTime, 0.01) * fltDelta)
		return
	var fltShare: float = maxf(absf(fltTip) + (fltOver + 0.3 * absf(fltTip)) / maxf(fltTipTime, 0.01) * fltDelta, 0.0)
	fltTip = fltShare * fltSide
	if fltShare >= 1.0:
		fltTip = fltSide
		crash("tipped over")


## Leaning, braking and pulling away heat them, the more grip they use; rolling along cools them again, and
## water a lot faster.
func _warm_tyres(fltDelta: float) -> void:
	var fltUsed: float = 0.0
	if bolGrounded and fltSpeed > 1.0:
		fltUsed = clampf(Vector2(side_pull(), _fltPull).length() / tyre_grip(), 0.0, 1.0)
	var fltCools: float = fltTyreHeat / fltCoolTime * (0.3 + absf(fltSpeed) / fltTopSpeed) * (1.0 + fltWaterCools * (1.0 - fltSurface))
	fltTyreHeat = clampf(fltTyreHeat + (fltUsed / fltWarmTime - fltCools) * fltDelta, 0.0, 1.0)


## Up on the pegs when slowing down into a turn; not when pulling away from a stop.
func _stand() -> void:
	if fltSpeed > fltStandSpeed:
		_bolRolledIn = true
	elif fltSpeed < 0.4:
		_bolRolledIn = false
	if bolSteers or bolSkates:
		bolStanding = false
	elif bolStanding:
		bolStanding = bolGrounded and _bolRolledIn and fltSpeed < fltStandSpeed * 1.15 and absf(fltSteer) > 0.15
	else:
		bolStanding = bolGrounded and _bolRolledIn and fltSpeed < fltStandSpeed and absf(fltSteer) > 0.3 and fltThrottle < 0.1


## The tightest turn at this speed (radius, m): much tighter at walking pace.
func _tightest() -> float:
	return lerpf(fltStandingTurn, fltTightestTurn, smoothstep(fltStandSpeed, fltStandSpeed * 2.0, absf(fltSpeed)))


func _turn_rate() -> float:
	if not bolGrounded or absf(fltSpeed) < 0.2:
		return 0.0
	return FLT_GRAVITY * tan(fltLean) / fltSpeed


func _drive(fltDelta: float) -> void:
	var fltBefore: float = fltSpeed
	var fltGoing: float = absf(fltSpeed)
	# Air drag is whatever balances the engine at top speed.
	var fltPush: float = -fltPower / pow(fltTopSpeed, 3.0) * fltSpeed * fltGoing
	fltPush += fltThrottle * minf(fltLaunch * lerpf(0.4, 1.0, fltGrip * hold()), fltPower / maxf(fltGoing, 1.0))
	fltPush -= FLT_GRAVITY * sin(fltSlope)
	var fltHold: float = fltCoasting * (1.0 - fltThrottle) + fltGrassDrag * clampf((1.0 - fltGrip) * 2.0, 0.0, 1.0) * clampf(fltGoing / 10.0, 0.0, 1.0)
	if bolSteers:
		fltHold += fltSlideDrag * absf(fltSlide) / maxf(deg_to_rad(fltSlideDeg), 0.01)
	# What turning leaves over for the brakes.
	var fltTurning: float = clampf(side_pull() / maxf(tyre_grip() * hold() * fltGrip, 0.1), 0.0, 0.97)
	if fltBrake > 0.0 and fltThrottle < 0.05 and fltSpeed < 0.6:
		fltSpeed = move_toward(fltSpeed, -1.8 * fltBrake, 3.0 * fltDelta) # Feet down, walking it back.
		_fltPull = 0.0
		return
	fltHold += fltBrake * minf(fltBraking, tyre_grip() * hold() * fltGrip) * sqrt(1.0 - fltTurning * fltTurning)
	fltSpeed += fltPush * fltDelta
	fltSpeed = move_toward(fltSpeed, 0.0, fltHold * fltDelta)
	if fltBefore > 0.0 and absf(fltSteer) > 0.4: # Kept rolling round a slow turn.
		fltSpeed = maxf(fltSpeed, minf(fltBefore, fltCrawl))
	_fltPull = lerpf(_fltPull, (fltSpeed - fltBefore) / fltDelta, _ease(8.0, fltDelta))


## The same on roller skates: legs, wind, rolling and the hill. Also in the air, where only the wind is left.
func _skate(fltDelta: float) -> void:
	var fltBefore: float = fltSpeed
	var fltHolds: float = maxf(fltTyreGrip * hold() * fltGrip, 0.1)
	var fltTurning: float = clampf(side_pull() / fltHolds, 0.0, 1.2)
	objLegs.fltPower = fltPower
	objLegs.fltLaunch = fltLaunch
	objLegs.fltTiredPower = fltTiredPower
	objLegs.fltPushSpeed = fltPushSpeed
	objLegs.fltRolling = fltRolling
	objLegs.fltTireTime = fltTireTime
	objLegs.fltRestTime = fltRestTime
	objLegs.fltWobbleTime = fltWobbleTime
	var fltPush: float = objLegs.step(fltDelta, fltSpeed, fltThrottle, fltBrake, fltTurning, fltGrip * hold(), bolGrounded)
	if objLegs.bolFell:
		crash("lost their balance")
		return
	if not bolGrounded:
		fltSpeed += fltPush * fltDelta
		return
	if fltBrake > 0.0 and fltThrottle < 0.05 and fltSpeed < 0.6:
		fltSpeed = move_toward(fltSpeed, -1.2 * fltBrake, 2.0 * fltDelta) # Small steps back.
		_fltPull = 0.0
		return
	if fltThrottle < 0.05 and absf(fltSpeed) < 0.4 and fltSlope > -0.02: # Heels together: standing, also on a climb.
		fltSpeed = move_toward(fltSpeed, 0.0, 2.0 * fltDelta)
		_fltPull = 0.0
		return
	fltSpeed += (fltPush - FLT_GRAVITY * sin(fltSlope)) * fltDelta
	var fltHold: float = fltGrassDrag * clampf((1.0 - fltGrip) * 2.0, 0.0, 1.0) * clampf(absf(fltSpeed) / 8.0, 0.0, 1.0)
	fltHold += objLegs.fltDrag * minf(fltBraking, fltHolds) * sqrt(maxf(1.0 - fltTurning * fltTurning, 0.05))
	fltSpeed = move_toward(fltSpeed, 0.0, fltHold * fltDelta)
	if fltBefore > 0.0 and absf(fltSteer) > 0.4: # Kept rolling round a slow turn.
		fltSpeed = maxf(fltSpeed, minf(fltBefore, fltCrawl))
	_fltPull = lerpf(_fltPull, (fltSpeed - fltBefore) / fltDelta, _ease(8.0, fltDelta))


## What the wind takes: this times the speed squared (m/s2).
func air_drag() -> float:
	return objLegs.air_drag() if bolSkates else fltPower / pow(fltTopSpeed, 3.0)


## Forwards, unless there is a wall. True if that was a crash.
func _move(fltDelta: float) -> bool:
	var vc3From: Vector3 = global_position
	_vc3Bank = _feel_bank(vc3From, vc3From + forward() * fltSpeed * fltDelta)
	fltBank = minf(Vector2(_vc3Bank.x, _vc3Bank.z).length(), 1.0)
	if fltBank > 0.0 and _ride_bank(fltDelta):
		return true
	var vc3Go: Vector3 = forward() * fltSpeed * fltDelta + Vector3(_vc3Bank.x, 0.0, _vc3Bank.z) * 0.4 * fltDelta
	if intWallMask != 0 and is_inside_tree() and fltSpeed > 0.5:
		var vc3Middle: Vector3 = Vector3.UP * 0.55
		var fltReach: float = 0.95 + fltLonger * 0.5
		var prmRay: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(vc3From + vc3Middle, vc3From + vc3Middle + vc3Go + forward() * fltReach, intWallMask)
		var dicHit: Dictionary = {}
		var arrOver: Array[float] = [0.0] # Across the front: a sidecar's corners may meet the end of a wall.
		if fltWider > 0.0:
			arrOver = [0.0, -fltWider, fltWider]
		for fltOver: float in arrOver:
			var vc3Over: Vector3 = forward().cross(Vector3.UP) * fltOver
			prmRay.from = vc3From + vc3Middle + vc3Over
			prmRay.to = vc3From + vc3Middle + vc3Go + forward() * fltReach + vc3Over
			dicHit = get_world_3d().direct_space_state.intersect_ray(prmRay)
			if not dicHit.is_empty():
				break
		if dicHit.is_empty(): # Brushing along one: feel to both sides too.
			for fltSide: float in [-0.5 - fltWider, 0.5 + fltWider]:
				var vc3Side: Vector3 = vc3From + vc3Middle + vc3Go
				prmRay.from = vc3Side
				prmRay.to = vc3Side + forward().cross(Vector3.UP) * fltSide
				dicHit = get_world_3d().direct_space_state.intersect_ray(prmRay)
				if not dicHit.is_empty():
					break
		if dicHit.is_empty() and cbWall.is_valid():
			for fltOver: float in arrOver:
				var vc3Over: Vector3 = forward().cross(Vector3.UP) * fltOver
				var vc3Wall: Vector3 = cbWall.call(vc3From + vc3Over, vc3From + vc3Go + vc3Over)
				if vc3Wall != Vector3.ZERO:
					dicHit = {"normal": vc3Wall}
					break
		if not dicHit.is_empty():
			var vc3Out: Vector3 = dicHit.normal
			vc3Out.y = 0.0
			vc3Out = vc3Out.normalized()
			var fltHit: float = -forward().dot(vc3Out) * fltSpeed
			if fltHit > fltBrushSpeed:
				crash("hit a wall")
				return true
			if fltHit > 0.0: # Along the wall instead, and a little slower.
				var vc3Along: Vector3 = (forward() - vc3Out * forward().dot(vc3Out)).normalized()
				if vc3Along != Vector3.ZERO:
					fltHeading = atan2(-(vc3Along.x + vc3Out.x * 0.03), -(vc3Along.z + vc3Out.z * 0.03))
				fltSpeed = maxf(fltSpeed - fltHit * fltBrushLoss - 6.0 * fltDelta, 0.0)
				fltLean *= 0.9
				vc3Go = forward() * fltSpeed * fltDelta
				wall_brushed.emit(fltHit)
			vc3Go += vc3Out * 0.4 * fltDelta
	global_position = vc3From + vc3Go
	return false


## The bank under the wheels; a sidecar's, under whichever side is further up one.
func _feel_bank(vc3From: Vector3, vc3To: Vector3) -> Vector3:
	if not cbBank.is_valid():
		return Vector3.ZERO
	if fltWider <= 0.0:
		return cbBank.call(vc3From, vc3To)
	var vc3Most: Vector3 = Vector3.ZERO
	for fltOver: float in [-fltWider, fltWider]:
		var vc3Over: Vector3 = forward().cross(Vector3.UP) * fltOver
		var vc3Bank: Vector3 = cbBank.call(vc3From + vc3Over, vc3To + vc3Over)
		if Vector2(vc3Bank.x, vc3Bank.z).length_squared() > Vector2(vc3Most.x, vc3Most.z).length_squared():
			vc3Most = vc3Bank
	vc3Most.y *= 0.5 # Only one side of it is up there.
	return vc3Most


## Up the side of a bank: the higher the wheels, the less they can go on climbing, and the more it
## drags at them and steers them back down. True if it was hit too hard for that.
func _ride_bank(fltDelta: float) -> bool:
	var vc3Out: Vector3 = Vector3(_vc3Bank.x, 0.0, _vc3Bank.z).normalized()
	var fltInto: float = -forward().dot(vc3Out) * fltSpeed
	if fltInto > fltBankCrash:
		crash("hit a bank")
		return true
	var fltMost: float = fltBankCrash * (1.0 - fltBank)
	if absf(fltSpeed) < 3.0: # Walking pace: it only stops it climbing.
		if fltInto > fltMost:
			fltSpeed *= fltMost / fltInto
		return false
	var fltAlong: float = sqrt(maxf(fltSpeed * fltSpeed - fltInto * fltInto, 0.0))
	var fltNow: float = minf(fltInto, fltMost)
	if fltNow > -2.0: # Not so much that it is thrown across the road.
		fltNow -= fltBankPush * fltBank * fltDelta
	if fltAlong > 1.0:
		var vc3Along: Vector3 = (forward() - vc3Out * forward().dot(vc3Out)).normalized()
		var vc3Way: Vector3 = vc3Along * fltAlong - vc3Out * fltNow
		fltHeading = atan2(-vc3Way.x, -vc3Way.z)
	fltSpeed = sqrt(fltAlong * fltAlong + fltNow * fltNow) - maxf(fltInto - fltMost, 0.0) * fltBrushLoss
	fltSpeed = maxf(fltSpeed - fltBankDrag * fltBank * clampf(fltSpeed / 10.0, 0.0, 1.0) * fltDelta, 0.0)
	return false


## The wheels are pushed up by the road, and only gravity brings them down again.
func _follow_ground(fltDelta: float) -> void:
	var fltGround: float = _contact(global_position)
	var fltGroundRise: float = clampf((fltGround - _fltContact) / fltDelta, -absf(fltSpeed), absf(fltSpeed) * 0.35) # (A kerb is a hop, not a launch.)
	_fltContact = fltGround
	_fltLight = lerpf(_fltLight, clampf((_fltGroundRise - fltGroundRise) / (fltDelta * pressing()), 0.0, 1.0), _ease(20.0, fltDelta))
	_fltGroundRise = fltGroundRise
	fltRise -= (pressing() if bolGrounded else FLT_GRAVITY) * fltDelta
	global_position.y += fltRise * fltDelta
	fltAir = global_position.y - fltGround
	if fltAir <= 0.0:
		var fltFall: float = fltGroundRise - fltRise
		global_position.y = fltGround
		fltAir = 0.0
		# (Smoothed, or every small bump would throw it.)
		fltRise = lerpf(fltRise, fltGroundRise, _ease(40.0, fltDelta)) if bolGrounded else fltGroundRise
		if not bolGrounded:
			bolGrounded = true
			_fltDip = clampf(fltFall * 0.02, 0.0, 0.16)
			if fltFall > fltHardLanding:
				crash("landed too hard")
				return
			fltSpeed = maxf(fltSpeed - fltFall * 0.25, 0.0)
			landed.emit(fltFall)
	elif bolGrounded and fltAir > FLT_TOUCHING:
		bolGrounded = false
		fltAirTime = 0.0
		took_off.emit()
	if not bolGrounded:
		fltAirTime += fltDelta


## The height the wheels stand at, and (in fltSlope) how steeply the road climbs between them.
func _contact(vc3At: Vector3) -> float:
	var vc3Half: Vector3 = forward() * fltWheelbase * 0.5
	var fltFront: float = ground_at(vc3At + vc3Half)
	var fltBack: float = ground_at(vc3At - vc3Half)
	if absf(fltFront - fltBack) < fltWheelbase:
		if bolGrounded:
			fltSlope = lerpf(fltSlope, atan2(fltFront - fltBack, fltWheelbase), 0.12)
		return (fltFront + fltBack) * 0.5
	return maxf(fltFront, fltBack) # Off an edge: the wheel still on something holds it up.


func ground_at(vc3At: Vector3) -> float:
	if cbGroundHeight.is_valid():
		return float(cbGroundHeight.call(vc3At.x, vc3At.z))
	if not is_inside_tree():
		return 0.0
	var prmRay: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(vc3At + Vector3.UP * FLT_STEP_UP, vc3At + Vector3.DOWN * 400.0, intGroundMask)
	var dicHit: Dictionary = get_world_3d().direct_space_state.intersect_ray(prmRay)
	return (dicHit.position as Vector3).y if not dicHit.is_empty() else vc3At.y - 400.0


# ---------------------------------------------------------------- crashing

## Off it comes. Also for the game to call, for things this script can't see (another rider, say).
func crash(strWhy: String) -> void:
	if bolCrashed:
		return
	bolCrashed = true
	fltCrashClock = 0.0
	_vc3Slide = forward() * fltSpeed * 0.8 + Vector3.UP * maxf(fltRise, 0.0)
	if strWhy == "hit a wall":
		_vc3Slide = -forward() * fltSpeed * 0.12
	_vc3Rider = global_position + Vector3.UP * 1.0
	_vc3RiderSpeed = _vc3Slide * 0.9 + Vector3.UP * clampf(fltSpeed * 0.08, 1.5, 4.5) + forward().cross(Vector3.UP) * signf(fltLean + 0.001 if fltTip == 0.0 else fltTip) * 1.5
	fltThrottle = 0.0
	fltBrake = 0.0
	crashed.emit(strWhy)


func _tumble(fltDelta: float) -> void:
	fltCrashClock += fltDelta
	# The bike slides on its side.
	_vc3Slide.y -= FLT_GRAVITY * fltDelta
	global_position += _vc3Slide * fltDelta
	var fltGround: float = _contact(global_position)
	if global_position.y <= fltGround:
		global_position.y = fltGround
		_vc3Slide.y = 0.0
		_vc3Slide = _vc3Slide.move_toward(Vector3.ZERO, 14.0 * fltDelta)
	fltSpeed = Vector2(_vc3Slide.x, _vc3Slide.z).length()
	# The rider rolls and bounces along behind.
	_vc3RiderSpeed.y -= FLT_GRAVITY * fltDelta
	_vc3Rider += _vc3RiderSpeed * fltDelta
	var fltUnder: float = ground_at(_vc3Rider) + 0.25
	if _vc3Rider.y < fltUnder:
		_vc3Rider.y = fltUnder
		_vc3RiderSpeed.y = absf(_vc3RiderSpeed.y) * 0.3
		var vc3Flat: Vector3 = Vector3(_vc3RiderSpeed.x, 0.0, _vc3RiderSpeed.z).move_toward(Vector3.ZERO, 16.0 * fltDelta)
		_vc3RiderSpeed = Vector3(vc3Flat.x, _vc3RiderSpeed.y, vc3Flat.z)
	if fltCrashClock >= fltCrashTime:
		if cbRespawn.is_valid():
			place(cbRespawn.call(global_position), fltRestartSpeed)
		else: # From a standstill: it may be facing the wall it hit.
			place(Transform3D(Basis(Vector3.UP, fltHeading), global_position))
		recovered.emit()


# ---------------------------------------------------------------- what you see

func _pose(fltDelta: float) -> void:
	global_basis = Basis(Vector3.UP, fltHeading)
	# (Only what you see goes up a bank, so that a bank can't throw it into the air.)
	nodModel.position.y = lerpf(nodModel.position.y, _vc3Bank.y if not bolCrashed else 0.0, _ease(14.0, fltDelta))
	fltShownLean = fltLean * lerpf(fltSlowLean, 1.0, smoothstep(fltSlowSpeed, fltFullLeanSpeed, absf(fltSpeed)))
	if bolSteers: # It only rolls a little, outwards, and its tail slides out with the throttle.
		fltShownLean = fltLean * -0.045 + fltCamber + deg_to_rad(fltTipDeg) * fltTip
		var fltOut: float = fltLean / deg_to_rad(fltMaxLeanDeg) * fltThrottle * smoothstep(8.0, 22.0, fltSpeed) if bolGrounded and not bolCrashed else 0.0
		fltSlide = lerpf(fltSlide, deg_to_rad(fltSlideDeg) * fltOut, _ease(5.0, fltDelta))
	var fltShare: float = clampf(absf(fltSpeed) / fltTopSpeed, 0.0, 1.0)
	intGear = 1
	while intGear < ARR_GEARS.size() and fltShare > ARR_GEARS[intGear - 1]:
		intGear += 1
	fltRevs = clampf(fltShare / ARR_GEARS[intGear - 1], 0.12, 1.0)
	if bolCrashed:
		nodModel.pose_crash(fltCrashClock, _vc3Slide.length(), _vc3Rider, _vc3RiderSpeed, fltShownLean)
		return
	# The front lifts under hard acceleration and over a crest, and dives under the brakes.
	var fltLift: float = 0.0
	if bolSkates:
		fltLift = 0.0
	elif bolGrounded and not bolSteers:
		fltLift = deg_to_rad(16.0) * smoothstep(6.0, 9.5, _fltPull) * (1.0 - lean_share())
	elif not bolGrounded:
		fltLift = clampf(deg_to_rad(4.0) + fltThrottle * deg_to_rad(7.0) - fltAirTime * 0.05, -0.1, 0.25)
	if bolGrounded and not bolSkates: # As in a jump already, before the wheels leave the road, or it looks late. Not at walking pace, off a kerb.
		var fltJump: float = deg_to_rad(4.0) + fltThrottle * deg_to_rad(7.0)
		fltLift = maxf(fltLift, fltJump * smoothstep(FLT_LIGHT, 1.0, _fltLight) * smoothstep(8.0, 25.0, fltSpeed))
	fltWheelie = lerpf(fltWheelie, fltLift, _ease(3.5 if bolGrounded and _fltLight < FLT_LIGHT else FLT_LIFT_RATE, fltDelta))
	_fltDip = lerpf(_fltDip, 0.0, _ease(7.0, fltDelta))
	nodModel.pose({
		"lean": model_lean(), "slope": fltSlope, "wheelie": fltWheelie, "dip": _fltDip,
		"dive": clampf(-_fltPull / fltBraking, 0.0, 1.0), "steer": fltSteer,
		"tuck": objLegs.fltTuck if bolSkates else smoothstep(0.35, 0.75, fltShare) * (1.0 - lean_share()) * (1.0 - fltBrake),
		"effort": objLegs.fltEffort, "brake": objLegs.fltDrag, "wobble": objLegs.fltWobble,
		"speed": fltSpeed, "air": not bolGrounded,
		"standing": bolStanding, "passenger": fltPassenger, "slide": fltSlide, "camber": fltCamber,
		"tip": deg_to_rad(fltTipDeg) * fltTip, "wheel": objWheel.fltTurn if fltStrayPull > 0.0 else 0.0,
	}, fltDelta)


func _place_camera(fltDelta: float) -> void:
	if nodCamera == null:
		return
	var fltEase: float = _ease(8.0, fltDelta) if fltDelta > 0.0 else 1.0
	var fltShare: float = clampf(absf(fltSpeed) / fltTopSpeed, 0.0, 1.0)
	var fltFovNow: float = lerpf(fltFov, fltFastFov, fltShare * fltShare)
	nodCamera.fov = lerpf(nodCamera.fov, fltFovNow, _ease(3.0, fltDelta) if fltDelta > 0.0 else 1.0)
	_fltCamLean = lerpf(_fltCamLean, fltShownLean, fltEase)
	nodModel.set_seen_from_seat(bolRiderView and not bolCrashed)
	if bolRiderView and not bolCrashed:
		# Moves with the rider's head, but tilts and pitches less than the bike does.
		var bscLook: Basis = Basis(Vector3.UP, fltHeading) * Basis(Vector3.RIGHT, fltSlope * 0.9 + fltWheelie * 0.35 - 0.05)
		bscLook = bscLook * Basis(Vector3.UP, -_fltCamLean * 0.12) * Basis(Vector3.FORWARD, _fltCamLean * fltRiderLean)
		nodCamera.global_transform = Transform3D(bscLook, nodModel.eyes())
		return
	# In close for a corner, before it arrives if the game says so; back out along a straight.
	var fltClose: float = lean_share()
	if cbCorner.is_valid():
		fltClose = maxf(fltClose, float(cbCorner.call()))
	var fltRate: float = 2.2 if fltClose > _fltCloseness else 0.8
	_fltCloseness = lerpf(_fltCloseness, clampf(fltClose, 0.0, 1.0), _ease(fltRate, fltDelta) if fltDelta > 0.0 else 1.0)
	_fltCamHeading = lerp_angle(_fltCamHeading, fltHeading, _ease(6.5, fltDelta) if fltDelta > 0.0 else 1.0)
	# (The height lags a little, and stays below a jump: the bike goes up the screen.)
	var fltBelow: float = minf(fltAir, FLT_JUMP_SEEN) * fltJumpShows if not bolGrounded and not bolCrashed else 0.0
	_fltCamBelow = lerpf(_fltCamBelow, fltBelow, _ease(20.0, fltDelta))
	var fltFollow: float = global_position.y - _fltCamBelow
	_fltCamY = lerpf(_fltCamY, fltFollow, _ease(9.0, fltDelta) if fltDelta > 0.0 else 1.0)
	_fltCamY = clampf(_fltCamY, global_position.y - 2.5, global_position.y + 1.5)
	var fltBack: float = lerpf(fltChaseFar, fltChaseNear, _fltCloseness) + (2.5 if bolCrashed else 0.0)
	var fltUp: float = lerpf(fltChaseHeight * 1.25, fltChaseHeight * 0.92, _fltCloseness)
	var vc3Behind: Vector3 = Vector3(sin(_fltCamHeading), 0.0, cos(_fltCamHeading))
	var vc3At: Vector3 = Vector3(global_position.x, _fltCamY, global_position.z) + vc3Behind * fltBack
	vc3At.y += fltUp - sin(fltSlope) * fltBack
	vc3At.y = maxf(vc3At.y, ground_at(vc3At) + 0.6)
	var vc3Look: Vector3 = Vector3(global_position.x, fltFollow, global_position.z) - vc3Behind * fltChaseLookAhead + Vector3.UP * (fltChaseLookHeight + sin(fltSlope) * fltChaseLookAhead)
	nodCamera.global_transform = Transform3D(Basis.looking_at(vc3Look - vc3At) * Basis(Vector3.FORWARD, _fltCamLean * fltChaseLean), vc3At)


# ---------------------------------------------------------------- helpers

static func _ease(fltRate: float, fltDelta: float) -> float:
	return 1.0 - exp(-fltRate * fltDelta)


static func _heading_of(trnAt: Transform3D) -> float:
	var vc3Way: Vector3 = -trnAt.basis.z
	return atan2(-vc3Way.x, -vc3Way.z)
