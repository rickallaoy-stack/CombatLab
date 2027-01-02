extends Node2D

# Halo de Lumière (Stand d'Hikari) : sprite animé du Halo sacré derrière elle + burst Nova à l'éveil + particules dorées
const HALO_FRAMES_PATH: String = "res://assets/effects/light_halo/halo_frames.tres"
const NOVA_FRAMES_PATH: String = "res://assets/effects/light_nova/nova_frames.tres"

var stand_color: Color = Color(1.0, 0.86, 0.32, 1.0)

var _time: float = 0.0
var _bloom_aura: Sprite2D
var _halo_sprite: AnimatedSprite2D
var _burst_sprite: AnimatedSprite2D
var _particles: CPUParticles2D


func _ready() -> void:
	z_index = -1
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_create_bloom_aura(add_mat)

	_halo_sprite = AnimatedSprite2D.new()
	var halo_res: Resource = load(HALO_FRAMES_PATH)
	if halo_res is SpriteFrames:
		_halo_sprite.sprite_frames = halo_res as SpriteFrames
	_halo_sprite.material = add_mat
	_halo_sprite.position = Vector2(0.0, -68.0)
	_halo_sprite.scale = Vector2(0.82, 0.82)
	_halo_sprite.modulate = Color(1.45, 1.32, 0.92, 0.92)
	add_child(_halo_sprite)
	_halo_sprite.play(&"halo")

	_burst_sprite = AnimatedSprite2D.new()
	var nova_res: Resource = load(NOVA_FRAMES_PATH)
	if nova_res is SpriteFrames:
		_burst_sprite.sprite_frames = nova_res as SpriteFrames
	_burst_sprite.z_index = 3
	_burst_sprite.material = add_mat
	_burst_sprite.position = Vector2(0.0, -48.0)
	_burst_sprite.scale = Vector2(1.05, 1.05)
	_burst_sprite.modulate = Color(1.55, 1.35, 0.85, 1.0)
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
				var falloff: float = pow(1.0 - d, 2.2)
				img.set_pixel(x, y, Color(1.0, 0.90, 0.48, falloff * 0.62))
	_bloom_aura.texture = ImageTexture.create_from_image(img)
	_bloom_aura.position = Vector2(0.0, -54.0)
	_bloom_aura.scale = Vector2(1.85, 2.05)
	_bloom_aura.modulate = Color(1.42, 1.24, 0.72, 0.88)
	add_child(_bloom_aura)


func _create_particles(add_mat: CanvasItemMaterial) -> void:
	_particles = CPUParticles2D.new()
	_particles.z_index = 2
	_particles.material = add_mat
	_particles.local_coords = true
	_particles.position = Vector2(0.0, -38.0)
	_particles.amount = 20
	_particles.lifetime = 0.85
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(26.0, 34.0)
	_particles.direction = Vector2(0.0, -1.0)
	_particles.spread = 22.0
	_particles.gravity = Vector2(0.0, -42.0)
	_particles.initial_velocity_min = 24.0
	_particles.initial_velocity_max = 66.0
	_particles.scale_amount_min = 2.0
	_particles.scale_amount_max = 4.2
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 0.9, 0.0),
		Color(stand_color.r, stand_color.g, stand_color.b, 0.92),
		Color(1.0, 0.78, 0.24, 0.65),
		Color(1.0, 0.62, 0.12, 0.0),
	])
	_particles.color_ramp = grad
	add_child(_particles)


func set_stand_color(col: Color) -> void:
	stand_color = col
	if _particles != null and _particles.color_ramp != null:
		_particles.color_ramp.set_color(1, Color(col.r, col.g, col.b, 0.92))


func play_activation_burst() -> void:
	if _burst_sprite != null:
		_burst_sprite.visible = true
		_burst_sprite.frame = 0
		_burst_sprite.play(&"nova")
	if _particles != null:
		_particles.restart()


func _process(delta: float) -> void:
	_time += delta
	if _bloom_aura != null:
		var bp: float = 1.0 + 0.08 * sin(_time * 4.6)
		_bloom_aura.scale = Vector2(1.85 * bp, 2.05 * bp)
	if _halo_sprite != null:
		var pulse: float = 0.8 + 0.07 * sin(_time * 5.2)
		_halo_sprite.position.y = -68.0 + sin(_time * 3.4) * 3.0
		_halo_sprite.scale = Vector2(pulse, pulse)
		_halo_sprite.rotation = sin(_time * 1.1) * 0.16
