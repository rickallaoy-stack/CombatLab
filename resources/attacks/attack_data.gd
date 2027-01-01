class_name AttackData
extends Resource

@export_group("Identité & Move List")
@export var id: String = "attack1"
@export var display_name: String = "Coup Direct"
@export var input_hint: String = "F / X"
@export var animation_name: StringName = &"attack1"

@export_group("Contrat Combat (AGENTS.md)")
@export var damage: int = 8
@export var startup: float = 0.08
@export var active: float = 0.12
@export var recovery: float = 0.16
@export var mana_cost: int = 0

@export_group("Recul, Garde & Mise au Sol")
@export var knockback: Vector2 = Vector2(140.0, 0.0)
@export_range(0.0, 1.0, 0.05) var guard_knockback_ratio: float = 0.45
@export var guard_damage: float = 20.0
@export var causes_knockdown: bool = false
@export var knockdown_duration: float = 0.75

@export_group("Propriétés & Feedback")
@export var is_special: bool = false
@export var is_projectile: bool = false
@export var projectile_speed: float = 520.0
@export var hitstop_duration: float = 0.045
@export var sfx: AudioStream
