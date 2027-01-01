class_name CharacterData
extends Resource

@export_group("Identité")
@export var id: String = "ryuji"
@export var display_name: String = "RYUJI"
@export var fighting_style: String = "Karaté de Rue"

@export_group("Visuels & Portrait")
@export var sprite_frames: SpriteFrames
@export var portrait_texture: Texture2D
@export var portrait_region: Rect2 = Rect2(20, 10, 70, 62)
@export var use_palette_shader: bool = false
@export_range(-1.0, 1.0, 0.01) var hue_shift: float = 0.0

@export_group("Couleurs Aura & Ki")
@export var accent_color: Color = Color(0.92, 0.28, 0.28, 1.0)
@export var aura_color: Color = Color(0.32, 0.80, 1.0, 1.0)
@export var ki_color: Color = Color(1.0, 1.0, 1.0, 1.0)

@export_group("Barres de Présentation (Sélection)")
@export_range(0, 100) var ui_power: int = 80
@export_range(0, 100) var ui_speed: int = 75
@export_range(0, 100) var ui_defense: int = 74

@export_group("Stats de Combat")
@export var max_hp: int = 100
@export var max_mp: int = 100
@export var walk_speed: float = 260.0
@export var run_multiplier: float = 1.7
@export var depth_speed: float = 180.0
@export var jump_velocity: float = 520.0
@export var leap_speed: float = 900.0
@export var leap_height: float = 400.0
@export var leap_cost: int = 10

@export_group("Réactions, Recul & Relevé")
@export var knockback_friction: float = 950.0
@export var default_knockdown_duration: float = 0.75
@export var getup_invuln_duration: float = 0.6

@export_group("Garde Semi-Auto")
@export var guard_max: float = 100.0
@export var guard_regen_delay: float = 1.5
@export var guard_regen_rate: float = 28.0
@export var guard_break_stun_duration: float = 1.0
@export var guard_blockstun_duration: float = 0.22

@export_group("Grab & Projection")
@export var grab_range: float = 68.0
@export var grab_depth_tolerance: float = 28.0
@export var grab_damage: int = 12
@export var grab_hold_duration: float = 0.35
@export var grab_whiff_recovery: float = 0.5
@export var grab_throw_recovery: float = 0.25
@export var grab_throw_force: Vector2 = Vector2(460.0, 290.0)
@export var grab_knockdown_duration: float = 0.85

@export_group("Coups & Techniques (Move List)")
@export var combo_attacks: Array[AttackData] = []
@export var special_attacks: Array[AttackData] = []

@export_group("Stand / Éveil")
@export var has_stand: bool = false
@export var stand_name: String = ""
@export var stand_color: Color = Color(1.0, 0.86, 0.32, 1.0)


func get_combo_attack(step_1_based: int) -> AttackData:
	var idx: int = step_1_based - 1
	if idx >= 0 and idx < combo_attacks.size():
		return combo_attacks[idx]
	return null


func get_primary_special() -> AttackData:
	if not special_attacks.is_empty():
		return special_attacks[0]
	return null


func get_all_attacks() -> Array[AttackData]:
	var all_list: Array[AttackData] = []
	for atk: AttackData in combo_attacks:
		if atk != null:
			all_list.append(atk)
	for sp: AttackData in special_attacks:
		if sp != null:
			all_list.append(sp)
	return all_list
