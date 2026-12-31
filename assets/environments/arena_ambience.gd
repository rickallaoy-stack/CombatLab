extends Node2D

@export var flicker_speed: float = 1.4
@export var flicker_strength: float = 0.045
@export var scale_pulse: float = 0.02

var _elapsed: float = 0.0
var _glows: Array[Sprite2D] = []
var _base_alphas: Array[float] = []
var _base_scales: Array[Vector2] = []


func _ready() -> void:
	for child: Node in get_children():
		if child is Sprite2D:
			var sprite: Sprite2D = child as Sprite2D
			_glows.append(sprite)
			_base_alphas.append(sprite.modulate.a)
			_base_scales.append(sprite.scale)


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	for i: int in range(_glows.size()):
		var phase: float = float(i) * 1.35
		var wave: float = sin(_elapsed * flicker_speed + phase)
		var alpha: float = clampf(_base_alphas[i] + wave * flicker_strength, 0.15, 0.85)
		_glows[i].modulate.a = alpha
		var mult: float = 1.0 + wave * scale_pulse
		_glows[i].scale = _base_scales[i] * mult
