extends Node2D

# Pluie d'Épées Céleste (Coup Final d'Hikari) :
# Un cercle magique doré s'ouvre au sol, puis 4 vagues d'épées de lumière pleuvent du ciel
# en multi-hits jusqu'à une détonation finale qui projette et met au sol.

const FRAMES_PATH: String = "res://assets/effects/light_sword_rain/sword_rain_frames.tres"
const WAVE_FRAMES: PackedInt32Array = [5, 7, 9, 11]
const HIT_HALF_WIDTH: float = 118.0
const HIT_DEPTH: float = 52.0

var caster: PlayerController
var total_damage: int = 26
var side_damage: int = 18
var sprite: AnimatedSprite2D
var _triggered_waves: int = 0
var _props_hit: Array[Node] = []


func _ready() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.material = add_mat
	# Le cercle magique au sol est à ~88% de la hauteur (282px) -> décalage -108px pose le centre du cercle au sol
	sprite.position.y = -108.0
	sprite.scale = Vector2(1.08, 1.08)
	sprite.modulate = Color(1.48, 1.30, 0.86, 1.0)
	sprite.z_index = 4
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"sword_rain")


func _physics_process(_delta: float) -> void:
	if sprite == null:
		return
	var f: int = sprite.frame

	while _triggered_waves < WAVE_FRAMES.size() and f >= WAVE_FRAMES[_triggered_waves]:
		var wave_idx: int = _triggered_waves
		_triggered_waves += 1
		var is_final: bool = (wave_idx == WAVE_FRAMES.size() - 1)
		_apply_wave_hits(wave_idx, is_final)


func _apply_wave_hits(wave_idx: int, is_final: bool) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null and cam.has_method("trigger_hitstop"):
		if is_final:
			cam.call("trigger_hitstop", 0.08, 9.0)
		else:
			cam.call("trigger_hitstop", 0.032, 4.8)

	# Répartit exactement total_damage sur les 4 vagues (ex: 26 -> 6 + 6 + 6 + 8)
	var base_tick: int = maxi(1, total_damage / 4)
	var final_tick: int = maxi(base_tick, total_damage - base_tick * 3)
	var center_dmg: int = final_tick if is_final else base_tick
	var outer_base: int = maxi(1, side_damage / 4)
	var outer_final: int = maxi(outer_base, side_damage - outer_base * 3)
	var outer_dmg: int = outer_final if is_final else outer_base

	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == caster or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= HIT_HALF_WIDTH and absf(gap.y) <= HIT_DEPTH and target.z_pos < 165.0:
			var is_center: bool = absf(gap.x) <= HIT_HALF_WIDTH * 0.65
			var dmg: int = center_dmg if is_center else outer_dmg
			var away: int = 1 if gap.x >= 0.0 else -1
			if absf(gap.x) < 12.0 and is_instance_valid(caster):
				away = caster.facing
			target.take_damage(dmg, {
				"direction": away,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2(440.0, 230.0) if is_final else Vector2(45.0, 0.0),
				"guard_damage": 22.0 if is_final else 14.0,
				"causes_knockdown": is_final,
				"knockdown_duration": 0.95,
				"hitstop_duration": 0.075 if is_final else 0.028,
			})

	# Brise les caisses dans le cercle magique dès la 1re vague
	if wave_idx == 0 and get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp and not (child in _props_hit):
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= HIT_HALF_WIDTH and absf(pgap.y) <= HIT_DEPTH:
					_props_hit.append(prop)
					prop.take_hit(3)
