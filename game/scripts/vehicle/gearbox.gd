class_name Gearbox
extends RefCounted
## The feeling of a worn manual gearbox, driven by itself. The engine almost dies when you
## floor it from a stop, the push pauses at every shift, and each new gear kicks.
## Holding brake and gas together revs the engine; letting go of the brake launches.

signal shifted(up: bool)
## The engine nearly died.
signal stalled
## A start with the engine already revving. 1 is perfect.
signal launched(quality: float)
## The driver let go of the gas at high revs.
signal popped

const IDLE := 0.16
const BEST_FROM := 0.62
const BEST_TO := 0.94

var spec: VehicleSpec
## 0 is first gear.
var gear := 0
## Engine speed, from 0 to a little over 1.
var rpm := IDLE
var revving := false

var _shift := 0.0
var _kick := 0.0
var _stall := 0.0
var _still := 0.0
var _last_throttle := 0.0
var _time := 0.0


func _init(vehicle_spec: VehicleSpec) -> void:
	spec = vehicle_spec


## The same driver in another vehicle.
func fit(vehicle_spec: VehicleSpec) -> void:
	spec = vehicle_spec
	reset()


func reset() -> void:
	gear = 0
	rpm = IDLE
	_shift = 0.0
	_kick = 0.0
	_stall = 0.0
	revving = false


func is_shifting() -> bool:
	return _shift > 0.0


func is_stalling() -> bool:
	return _stall > 0.0


## Returns how strong the engine pushes, as a factor of the normal acceleration.
func update(delta: float, speed: float, throttle: float, brake: float, grounded: bool, sliding: bool) -> float:
	_time += delta
	_still = _still + delta if absf(speed) < 1.0 else 0.0
	var both := throttle > 0.3 and brake > 0.3 and absf(speed) < 2.5
	if both:
		revving = true
		gear = 0
		_stall = 0.0
		# Bouncing against the limiter.
		rpm = move_toward(rpm, 1.0 + 0.05 * sin(_time * 55.0), delta * 0.8)
		_last_throttle = throttle
		return 0.0
	if revving:
		revving = false
		if throttle > 0.3:
			var quality := 1.0 if rpm > BEST_FROM and rpm < BEST_TO else 0.45
			_kick = 0.9 if quality == 1.0 else 0.4
			launched.emit(quality)
	elif throttle > 0.7 and _last_throttle < 0.2 and _still > 0.4 and brake < 0.1 and spec.stall_time > 0.0:
		# Too much gas for a cold clutch.
		_stall = spec.stall_time
		rpm = 0.34
		stalled.emit()
	if _last_throttle > 0.6 and throttle < 0.2 and rpm > 0.72 and grounded:
		popped.emit()
	_last_throttle = throttle

	var tops := spec.gears
	var forward := maxf(speed, 0.0)
	if _shift > 0.0:
		_shift -= delta
		rpm = move_toward(rpm, clampf(forward / float(tops[gear]), 0.3, 1.0), delta * 2.6)
		if _shift <= 0.0:
			_kick = spec.shift_kick
		return 0.0 if not sliding else 0.6
	if _stall > 0.0:
		_stall -= delta
		# The engine coughs, catches, and coughs again.
		var cough := sin(_time * 34.0)
		rpm = lerpf(rpm, 0.13 + 0.09 * cough, 1.0 - exp(-18.0 * delta))
		if _stall <= 0.0:
			_kick = 0.6
		return 0.42 + 0.5 * cough
	if throttle > 0.3 and grounded and gear < tops.size() - 1 and forward > float(tops[gear]) * 0.965:
		gear += 1
		_shift = spec.shift_time * (0.5 if sliding else 1.0)
		shifted.emit(true)
	elif gear > 0 and forward < float(tops[gear - 1]) * (0.78 if throttle > 0.7 else 0.55):
		gear -= 1
		_shift = spec.shift_time * 0.45 if throttle > 0.3 else 0.0
		rpm = minf(rpm + 0.25, 1.0)
		if throttle > 0.3:
			shifted.emit(false)
	var target := maxf(IDLE + 0.02 * sin(_time * 9.0), forward / float(tops[gear]))
	if not grounded:
		# Nothing holds the wheels back in the air.
		target = 1.05 if throttle > 0.3 else maxf(target, 0.4)
	elif gear == 0:
		# The clutch slips in first gear.
		target = maxf(target, IDLE + 0.34 * throttle)
	if sliding and throttle > 0.3:
		target = maxf(target, 0.82 + 0.06 * sin(_time * 21.0))
	rpm = lerpf(rpm, target, 1.0 - exp(-11.0 * delta))
	var pull := float(spec.gear_pull[gear])
	if _kick > 0.0:
		_kick -= delta
		pull *= 1.55
	return pull
