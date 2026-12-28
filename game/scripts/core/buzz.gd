class_name Buzz
extends RefCounted
## Short vibrations of the phone: hits, hard landings, pay and El Sonido.

## Hits weaker than this are not felt.
const HIT_FROM := 3.0
## In milliseconds. Many small hits must not become one long hum.
const PAUSE := 180

static var _again := 0


static func follow(vehicle: ArcadeVehicle) -> void:
	vehicle.crashed.connect(func(impact: float) -> void:
		if impact > HIT_FROM:
			now(roundi(clampf(impact * 7.0, 25.0, 110.0)), clampf(impact / 14.0, 0.25, 1.0)))
	vehicle.landed.connect(func(air: float) -> void:
		if air > 0.35:
			now(roundi(clampf(air * 60.0, 25.0, 90.0)), clampf(air * 0.6, 0.25, 0.9)))


## Returns true when the phone was asked to vibrate.
static func now(milliseconds: int, strength: float) -> bool:
	if not GameSettings.vibration or Time.get_ticks_msec() < _again:
		return false
	_again = Time.get_ticks_msec() + milliseconds + PAUSE
	Input.vibrate_handheld(milliseconds, strength)
	return true
