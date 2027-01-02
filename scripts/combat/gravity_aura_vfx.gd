extends Node2D

# Aura de Gravité (Stand de Jay — SINGULARITÉ) :
# Bloom radial cramoisi/magenta + burst sphère de répulsion à l'éveil + particules gravitationnelles.

const ORB_FRAMES_PATH: String = "res://assets/effects/orb/orb_frames.tres"

var stand_color: Color = Color(0.95, 0.22, 0.62, 1.0)

var _time: float = 0.0
var _bloom_aura: Sprite2D
var _ring_sprite: Sprite2D
var _burst_sprite: AnimatedSprite2D
var _particles: CPUParticles2D


func _ready() -> void:
	z_index = -1
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_create_bloom_aura(add_mat)
	_create_gravity_ring(add_mat)

	_burst_sprite = AnimatedSprite2D.new()
	var orb_res: Resource = load(ORB_FRAMES_PATH)
	if orb_res is SpriteFrames:
		_burst_sprite.sprite_frames = orb_res as SpriteFrames
	_burst_sprite.z_index = 3
	_burst_sprite.material = add_mat
	_burst_sprite.position = Vector2(0.0, -48.0)
	_burst_sprite.scale = Vector2(1.2, 1.2)
	_burst_sprite.modulate = Color(1.55, 0.55, 1.15, 1.0)
	_burst_sprite.visible = false
	add_child(_burst_sprite)
	_burst_sprite.animation_finished.connect(func() -> void: _burst_sprite.visible = false)

	_create_particles(add_mat)


func _create_bloom_aura(add_mat: CanvasItemMaterial) -> void:
	_bloom_aura = Sprite2D.new()
	_bloom_aura.z_index = -2
	_bloom_aura.material = add_mat
	var img: Image = Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var half: float = 47.5
	for y: int in range(96):
		for x: int in range(96):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			if d < 1.0:
				var falloff: float = pow(1.0 - d, 2.1)
				img.set_pixel(x, y, Color(1.0, 0.25, 0.68, falloff * 0.62))
	_bloom_aura.texture = ImageTexture.create_from_image(img)
	_bloom_aura.position = Vector2(0.0, -52.0)
	_bloom_aura.scale = Vector2(1.9, 2.05)
	_bloom_aura.modulate = Color(1.45, 0.48, 1.05, 0.90)
	add_child(_bloom_aura)


func _create_gravity_ring(add_mat: CanvasItemMaterial) -> void:
	_ring_sprite = Sprite2D.new()
	_ring_sprite.z_index = -1
	_ring_sprite.material = add_mat
	var img: Image = Image.create(96, 36, false, Image.FORMAT_RGBA8)
	var cx: float = 47.5
	var cy: float = 17.5
	for y: int in range(36):
		for x: int in range(96):
			var dx: float = (float(x) - cx) / 44.0
			var dy: float = (float(y) - cy) / 14.0
			var r: float = sqrt(dx * dx + dy * dy)
			var band: float = 1.0 - clampf(absf(r - 0.84) / 0.16, 0.0, 1.0)
			if band > 0.01:
				var alpha: float = pow(band, 1.5) * 0.82
				img.set_pixel(x, y, Color(1.0, 0.34, 0.78, alpha))
	_ring_sprite.texture = ImageTexture.create_from_image(img)
	_ring_sprite.position = Vector2(0.0, -6.0)
	_ring_sprite.scale = Vector2(1.25, 1.15)
	_ring_sprite.modulate = Color(1.45, 0.52, 1.12, 0.88)
	add_child(_ring_sprite)


func _create_particles(add_mat: CanvasItemMaterial) -> void:
	_particles = CPUParticles2D.new()
	_particles.z_index = 2
	_particles.material = add_mat
	_particles.local_coords = true
	_particles.position = Vector2(0.0, -34.0)
	_particles.amount = 22
	_particles.lifetime = 0.8
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(30.0, 34.0)
	_particles.direction = Vector2(0.0, -1.0)
	_particles.spread = 28.0
	_particles.gravity = Vector2(0.0, -52.0)
	_particles.initial_velocity_min = 26.0
	_particles.initial_velocity_max = 72.0
	_particles.scale_amount_min = 2.2
	_particles.scale_amount_max = 4.6
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.78, 0.96, 0.0),
		Color(stand_color.r, stand_color.g, stand_color.b, 0.95),
		Color(0.62, 0.14, 0.78, 0.7),
		Color(0.32, 0.06, 0.48, 0.0),
	])
	_particles.color_ramp = grad
	add_child(_particles)


func set_stand_color(col: Color) -> void:
	stand_color = col
	if _particles != null and _particles.color_ramp != null:
		_particles.color_ramp.set_color(1, Color(col.r, col.g, col.b, 0.95))


func play_activation_burst() -> void:
	if _burst_sprite != null:
		_burst_sprite.visible = true
		_burst_sprite.frame = 0
		_burst_sprite.play(&"orb")
	if _particles != null:
		_particles.restart()


func _process(delta: float) -> void:
	_time += delta
	if _bloom_aura != null:
		var bp: float = 1.0 + 0.09 * sin(_time * 5.2)
		_bloom_aura.scale = Vector2(1.9 * bp, 2.05 * bp)
	if _ring_sprite != null:
		var rp: float = 1.0 + 0.08 * sin(_time * 6.4)
		_ring_sprite.scale = Vector2(1.25 * rp, 1.15 * rp)
		_ring_sprite.modulate.a = 0.68 + 0.24 * absf(sin(_time * 4.2))
