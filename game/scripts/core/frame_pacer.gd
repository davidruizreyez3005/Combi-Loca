class_name FramePacer
extends Node
## Measures where the time of a frame goes. When the game is slow it tries a lower 3D resolution,
## and keeps it only if that really makes this phone faster: when the processor is the slow part,
## fewer pixels only make the picture ugly. The interface always stays sharp.

const LOOK_EVERY := 2.0
## Below this many frames a second the picture gets a bit less sharp.
const TOO_SLOW := 45.0
const EASY := 58.0
const STEP := 0.08
const LEAST := 0.6
## A lower resolution must save this part of the frame time.
const WORTH := 0.06
## After a useless try, wait this many looks (1 minute) before the next.
const REST := 30

## Averages in milliseconds.
var physics := 0.0
var logic := 0.0
var drawing := 0.0
var fps := 60.0
## Seconds of each frame, on a real clock. Slow motion does not change them.
var frames := PackedFloat32Array()
var scale := 1.0
## Off while loading, or a slow start would lower the resolution.
var may_change := false

var _tick_start := 0
var _process_start := 0
var _draw_start := 0
var _last := 0
var _spent := 0.0
var _count := 0
var _sums := Vector3.ZERO
var _calm := 0
## Frame times of a try: sharp, less sharp, sharp again, less sharp again.
var _tries := PackedFloat32Array()
var _rest := 2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("settings")
	get_tree().physics_frame.connect(func() -> void:
		if _tick_start == 0:
			_tick_start = Time.get_ticks_usec())
	get_tree().process_frame.connect(_on_process)
	RenderingServer.frame_pre_draw.connect(func() -> void: _draw_start = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_on_drawn)
	apply_settings()


## The settings choose the best resolution. From there it only goes down.
func apply_settings() -> void:
	scale = GameSettings.resolution()
	_calm = 0
	_tries.clear()
	_rest = 2


func _on_process() -> void:
	_process_start = Time.get_ticks_usec()


func _on_drawn() -> void:
	var now := Time.get_ticks_usec()
	if _process_start == 0 or _draw_start == 0:
		return
	if _tick_start != 0:
		_sums.x += _process_start - _tick_start
	_sums.y += _draw_start - _process_start
	_sums.z += now - _draw_start
	_tick_start = 0
	_count += 1
	if _last != 0:
		var seconds := (now - _last) / 1000000.0
		_spent += seconds
		frames.append(seconds)
		if frames.size() > 600:
			frames = frames.slice(300)
	_last = now
	if _spent >= LOOK_EVERY:
		physics = _sums.x / _count / 1000.0
		logic = _sums.y / _count / 1000.0
		drawing = _sums.z / _count / 1000.0
		fps = _count / _spent
		_spent = 0.0
		_count = 0
		_sums = Vector3.ZERO
		if may_change and not get_tree().paused:
			_adapt()


func _adapt() -> void:
	var best := GameSettings.resolution()
	var lower := maxf(scale - STEP, minf(LEAST, best))
	if not _tries.is_empty():
		_continue_try(lower)
		return
	_rest = maxi(_rest - 1, 0)
	if fps < TOO_SLOW and _rest == 0 and lower < scale - 0.01:
		_calm = 0
		_tries.append(1.0 / fps)
		_show(lower)
	elif fps > EASY and scale < best:
		# Sharp again, but only after a long quiet time, so it does not go up and down.
		_calm += 1
		if _calm >= 8:
			_calm = 0
			scale = minf(scale + STEP, best)
			_show(scale)
	else:
		_calm = 0


func _continue_try(lower: float) -> void:
	_tries.append(1.0 / fps)
	if _tries.size() < 4:
		_show(lower if _tries.size() % 2 == 1 else scale)
		return
	var sharp := _tries[0] + _tries[2]
	var saved := sharp - _tries[1] - _tries[3]
	if saved > sharp * WORTH:
		scale = lower
		_rest = 2
	else:
		_rest = REST
	_tries.clear()
	_show(scale)


func _show(resolution: float) -> void:
	get_tree().root.scaling_3d_scale = resolution
