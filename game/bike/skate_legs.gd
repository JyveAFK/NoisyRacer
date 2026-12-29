class_name SkateLegs
extends RefCounted
## What a roller skater's body does to their speed: pushing, tiring, tucking in against the wind, dragging a skate to brake, and
## wobbling when they push their luck. Only numbers: SkaterModel shows it.
##
## Drop it in: new(), then step() many times a second with what the skater is asked to do. It answers with how much faster or
## slower they go (m/s2, without the hill), and keeps fltStamina, fltTuck, fltEffort, fltDrag and fltWobble for the picture and the read-outs.
##
## How it skates: holding the throttle pushes. Legs are strong at first and tire: with nothing left they still push, but only with
## fltTiredPower. Let go and the skater tucks in by themselves once they roll fast enough, which rests them and cuts the wind,
## so down a hill it is faster to tuck than to push. Pushing at more than fltPushSpeed does nothing but make them wobble, as does
## leaning on the last of the grip; a wobble that gets to 1 is a fall (bolFell). Gliding along calms it.

## The tuck starts to pay at the first of these speeds and is all the way down at the second (m/s).
const VC2_TUCK_SPEED: Vector2 = Vector2(3.0, 6.5)
## More than this share of the grip used for turning unsettles them.
const FLT_EDGY: float = 0.9
const FLT_GRAVITY: float = 9.8
const FLT_LAUNCH: float = 3.2
const FLT_PUSH_SPEED: float = 13.5
const VC2_AIR: Vector2 = Vector2(0.0039, 0.0015) # upright, tucked in
const FLT_ROLLING: float = 0.07

var fltPower: float = 9.5                       # watts per kg with fresh legs, sprinting
var fltTiredPower: float = 4.4                  # and with none left
var fltLaunch: float = FLT_LAUNCH                      # m/s2, the hardest push from a standstill
var fltPushSpeed: float = FLT_PUSH_SPEED                  # legs can't follow faster wheels than this (m/s; 13.5 is 30 mph)
var fltAirUpright: float = VC2_AIR.x               # the wind: this times the speed squared, in m/s2, stood up and pushing
var fltAirTucked: float = VC2_AIR.y                # and tucked in
var fltRolling: float = FLT_ROLLING                    # m/s2 the wheels take
var fltTireTime: float = 45.0                   # of pushing flat out until the legs are empty (s); 0: they never tire
var fltRestTime: float = 28.0                   # to get them back tucked or standing still (s)
var fltWobbleTime: float = 2.6                  # of pushing much too fast until a fall (s); 0: no wobbling
var fltCalmTime: float = 1.4                    # until a full wobble has died away again (s)

var fltStamina: float = 1.0                     # 1 fresh .. 0 empty
var fltEffort: float = 0.0                      # 0 gliding .. 1 pushing
var fltTuck: float = 0.0                        # 0 upright .. 1 tucked in
var fltDrag: float = 0.0                        # 0 .. 1 a skate dragged behind
var fltWobble: float = 0.0                      # 0 steady .. 1 down
var bolFell: bool = false
var fltClock: float = 0.0


func reset(bolRested: bool = false) -> void:
	fltStamina = 1.0 if bolRested else fltStamina
	fltEffort = 0.0
	fltTuck = 0.0
	fltDrag = 0.0
	fltWobble = 0.0
	bolFell = false


## One moment. fltPush and fltBrake are 0 to 1, fltGripUsed the share of the grip that turning takes, fltHold how much grip the ground
## leaves (1 on a dry road), bolGround false in the air. Gives m/s2 along the road; the hill's pull is for the caller to add.
func step(fltDelta: float, fltSpeed: float, fltPush: float, fltBrake: float, fltGripUsed: float, fltHold: float, bolGround: bool) -> float:
	fltClock += fltDelta
	var fltGoing: float = absf(fltSpeed)
	var fltPushing: float = fltPush * (1.0 - fltBrake) * (1.0 - smoothstep(0.55, 0.95, fltGripUsed)) if bolGround else 0.0
	fltEffort = move_toward(fltEffort, fltPushing, fltDelta * 3.5)
	fltDrag = move_toward(fltDrag, fltBrake if bolGround else 0.0, fltDelta * 4.0)
	var fltDown: float = (1.0 - fltPush) * (1.0 - fltBrake) * smoothstep(VC2_TUCK_SPEED.x, VC2_TUCK_SPEED.y, fltGoing)
	fltTuck = move_toward(fltTuck, fltDown, fltDelta * (2.2 if fltDown > fltTuck else 3.5))
	_tire(fltDelta, fltPushing)
	_wobble(fltDelta, fltGoing, fltPushing, fltGripUsed, fltHold)
	var fltAir: float = air_drag() * fltGoing * fltGoing
	if not bolGround:
		return -fltAir * signf(fltSpeed)
	return push_now(fltGoing) * fltEffort * lerpf(0.6, 1.0, fltHold) - (fltAir + fltRolling * clampf(fltGoing * 2.0, 0.0, 1.0)) * signf(fltSpeed)


## The wind now: this times the speed squared (m/s2).
func air_drag() -> float:
	return lerpf(fltAirUpright, fltAirTucked, fltTuck)


## Is there any use in pushing at this speed on this slope (radians up)? Not where tucked in would be faster.
func should_push(fltSpeed: float, fltSlope: float) -> bool:
	return fltSpeed < fltPushSpeed * 0.94 and coasting_speed(-fltSlope) < maxf(fltSpeed, 7.0) + 1.0


## What a skater of so much power speeds up by at this speed, on a slope of so many metres up for each along: pushing or tucked, whichever
## is better (m/s2). fltWheels is what those take. For lap times and racing speeds.
static func racing_push(fltLegPower: float, fltSpeed: float, fltClimb: float, fltWheels: float = FLT_ROLLING) -> float:
	var fltLegs: float = minf(FLT_LAUNCH, fltLegPower / maxf(fltSpeed, 0.5)) if fltSpeed < FLT_PUSH_SPEED else 0.0
	var fltSquare: float = fltSpeed * fltSpeed
	return maxf(fltLegs - VC2_AIR.x * fltSquare, -VC2_AIR.y * fltSquare) - fltWheels - FLT_GRAVITY * fltClimb


## The push the legs have in them at this speed (m/s2): less when they are tired, none when the wheels run away from them.
func push_now(fltGoing: float) -> float:
	var fltNow: float = lerpf(fltTiredPower, fltPower, smoothstep(0.0, 0.45, fltStamina))
	return minf(fltLaunch, fltNow / maxf(fltGoing, 0.5)) * (1.0 - smoothstep(fltPushSpeed * 0.85, fltPushSpeed * 1.1, fltGoing))


## The speed tucked in down (or up: 0) a slope of so many radians comes to (m/s).
func coasting_speed(fltDownhill: float) -> float:
	return sqrt(maxf(FLT_GRAVITY * sin(fltDownhill) - fltRolling, 0.0) / fltAirTucked)


func _tire(fltDelta: float, fltPushing: float) -> void:
	if fltTireTime <= 0.0:
		fltStamina = 1.0
		return
	var fltRest: float = (1.0 - fltPushing) * lerpf(0.75, 1.0, fltTuck) / fltRestTime
	fltStamina = clampf(fltStamina + (fltRest - fltPushing / fltTireTime) * fltDelta, 0.0, 1.0)


func _wobble(fltDelta: float, fltGoing: float, fltPushing: float, fltGripUsed: float, fltHold: float) -> void:
	if fltWobbleTime <= 0.0:
		fltWobble = 0.0
		return
	var fltUneasy: float = fltPushing * smoothstep(fltPushSpeed, fltPushSpeed * 1.35, fltGoing)
	fltUneasy += clampf((fltGripUsed - FLT_EDGY) * 4.0, 0.0, 1.0) * smoothstep(5.0, 9.0, fltGoing)
	fltUneasy += clampf((0.8 - fltHold) * 1.5, 0.0, 0.6) * smoothstep(6.0, 12.0, fltGoing) # Grass, gravel.
	if fltUneasy > 0.05:
		fltWobble = minf(fltWobble + fltUneasy / fltWobbleTime * fltDelta, 1.0)
	else:
		fltWobble = maxf(fltWobble - fltDelta / fltCalmTime, 0.0)
	bolFell = fltWobble >= 1.0
