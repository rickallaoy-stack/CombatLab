extends Node2D

@export var flicker_speed: float = 3.8
@export var flicker_strength: float = 0.14

var _elapsed: float = 0.0
var _glows: Array[Sprite2D] = []
var _base_alphas: Array[float] = []


func _ready() -> void:
	for child: Node in get_children():
		if child is Sprite2D:
			var sprite: Sprite2D = child as Sprite2D
			_glows.append(sprite)
			_base_alphas.append(sprite.modulate.a)


func _process(delta: float) -> void:
	_elapsed += delta
	for i: int in range(_glows.size()):
		var phase: float = float(i) * 1.7
		var wave: float = sin(_elapsed * flicker_speed + phase) * 0.6 + sin(_elapsed * (flicker_speed * 2.1) + phase) * 0.4
		var alpha: float = clampf(_base_alphas[i] + wave * flicker_strength, 0.15, 0.9)
		_glows[i].modulate.a = alpha
		var pulse_scale: float = 1.0 + wave * 0.06
		_glows[i].scale = Vector2(pulse_scale, pulse_scale)
