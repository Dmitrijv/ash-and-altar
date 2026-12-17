extends RefCounted

static var _noise := FastNoiseLite.new()


static func _static_init() -> void:
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.frequency = 0.045


static func _offset(seed: int, time: float) -> float:
	return 11.0 * _noise.get_noise_2d(time, seed % 65536)


static func drift(seed: int, time: float) -> Vector2:
	return Vector2(14.0 * time + _offset(seed, time), 3.2 * time)


static func breeze(seed: int, time: float) -> float:
	# Only the faster stretches of the cloud path stir the branches.
	var speed := (_offset(seed, time + 1.0) - _offset(seed, time - 1.0)) * 0.5
	return smoothstep(0.1, 1.6, speed)
