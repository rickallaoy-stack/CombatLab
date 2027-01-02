extends Node2D

# Zone de test dédiée au mode Éveil :
# Fait apparaître Hikari (J1 — HALO DE LUMIÈRE) et Jay (J2 — SINGULARITÉ) directement éveillés,
# avec régénération MP/PV, maintien d'Éveil (et ré-éveil auto après Coup Final ou Brise-Stand)
# et panneau d'aide rapide commutable Clavier / Manette.

@export var keep_awakening_active: bool = true
@export var auto_reawaken_delay: float = 1.8
@export var mp_regen_per_sec: float = 35.0
@export var hp_refill_delay: float = 1.4

@onready var hud: CombatHUD = $UILayer/HUD
@onready var pause_menu: PauseMenu = $UILayer/PauseMenu
@onready var help_label: Label = $UILayer/LabBanner/HelpLabel

var _p1: PlayerController
var _p2: PlayerController
var _p1_reawaken_timer: float = 0.0
var _p2_reawaken_timer: float = 0.0
var _p1_hp_timer: float = 0.0
var _p2_hp_timer: float = 0.0
var _p1_mp_accum: float = 0.0
var _p2_mp_accum: float = 0.0
var _show_gamepad_hints: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	CharacterRoster.p1_character_id = "hikari"
	CharacterRoster.p2_character_id = "jay"
	_setup_lab.call_deferred()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _setup_lab() -> void:
	_p1 = find_child("Player1", true, false) as PlayerController
	_p2 = find_child("Player2", true, false) as PlayerController

	var hikari_res: CharacterData = CharacterRoster.get_character_resource("hikari")
	var jay_res: CharacterData = CharacterRoster.get_character_resource("jay")
	if _p1 != null and hikari_res != null:
		_p1.apply_character_data(hikari_res)
	if _p2 != null and jay_res != null:
		_p2.apply_character_data(jay_res)

	if hud != null:
		hud._apply_roster_metadata()
		hud.timer_running = false
		hud.timer_label.text = "∞"
		hud.bind_players(_p1, _p2)
		hud.show_banner("LABO ÉVEIL !", 1.1, Color(1.0, 0.88, 0.36, 1.0))

	_reset_lab_fighters()
	_refresh_help_text()


func _reset_lab_fighters() -> void:
	_p1_reawaken_timer = 0.0
	_p2_reawaken_timer = 0.0
	_p1_hp_timer = 0.0
	_p2_hp_timer = 0.0

	if _p1 != null:
		_p1.position = Vector2(400.0, 540.0)
		_p1.facing = 1
		_p1._apply_facing()
		_p1.hp = _p1.max_hp
		_p1.mp = _p1.max_mp
		_p1.guard_gauge = _p1.guard_max
		_p1.z_pos = 0.0
		_p1.z_velocity = 0.0
		_p1.set_controls_locked(false)
		_p1.health_changed.emit(_p1.hp, _p1.max_hp)
		_p1.mana_changed.emit(_p1.mp, _p1.max_mp)
		_p1.guard_changed.emit(_p1.guard_gauge, _p1.guard_max)
		if _p1.awakening != null:
			_p1.awakening.force_activate_instant()

	if _p2 != null:
		_p2.position = Vector2(880.0, 540.0)
		_p2.facing = -1
		_p2._apply_facing()
		_p2.hp = _p2.max_hp
		_p2.mp = _p2.max_mp
		_p2.guard_gauge = _p2.guard_max
		_p2.z_pos = 0.0
		_p2.z_velocity = 0.0
		_p2.set_controls_locked(false)
		_p2.health_changed.emit(_p2.hp, _p2.max_hp)
		_p2.mana_changed.emit(_p2.mp, _p2.max_mp)
		_p2.guard_changed.emit(_p2.guard_gauge, _p2.guard_max)
		if _p2.awakening != null:
			_p2.awakening.force_activate_instant()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_F5:
			_reset_lab_fighters()
		elif key_ev.keycode == KEY_TAB:
			_show_gamepad_hints = not _show_gamepad_hints
			_refresh_help_text()


func _physics_process(delta: float) -> void:
	_maintain_fighter(_p1, delta, true)
	_maintain_fighter(_p2, delta, false)


func _maintain_fighter(p: PlayerController, delta: float, is_p1: bool) -> void:
	if p == null or not is_instance_valid(p):
		return

	# Régénération MP continue pour tester toutes les techniques librement
	if p.mp < p.max_mp:
		if is_p1:
			_p1_mp_accum += mp_regen_per_sec * delta
			var add1: int = int(_p1_mp_accum)
			if add1 > 0:
				_p1_mp_accum -= float(add1)
				p.mp = mini(p.max_mp, p.mp + add1)
				p.mana_changed.emit(p.mp, p.max_mp)
		else:
			_p2_mp_accum += mp_regen_per_sec * delta
			var add2: int = int(_p2_mp_accum)
			if add2 > 0:
				_p2_mp_accum -= float(add2)
				p.mp = mini(p.max_mp, p.mp + add2)
				p.mana_changed.emit(p.mp, p.max_mp)

	# Maintien en vie / régénération PV après 1,4 s hors coup reçu
	if p.hp <= 15 or p.state == PlayerController.State.KO:
		p.hp = p.max_hp
		p.state = PlayerController.State.NORMAL
		p.health_changed.emit(p.hp, p.max_hp)
	elif p.hp < p.max_hp:
		if p.state == PlayerController.State.NORMAL:
			if is_p1:
				_p1_hp_timer += delta
				if _p1_hp_timer >= hp_refill_delay:
					_p1_hp_timer = 0.0
					p.hp = p.max_hp
					p.health_changed.emit(p.hp, p.max_hp)
			else:
				_p2_hp_timer += delta
				if _p2_hp_timer >= hp_refill_delay:
					_p2_hp_timer = 0.0
					p.hp = p.max_hp
					p.health_changed.emit(p.hp, p.max_hp)
		else:
			if is_p1:
				_p1_hp_timer = 0.0
			else:
				_p2_hp_timer = 0.0

	# Maintien de l'Éveil (infini tant qu'actif ; ré-éveil auto 1,8 s après Coup Final / Brise-Stand)
	if keep_awakening_active and p.awakening != null:
		if p.awakening.is_active:
			p.awakening.time_remaining = p.awakening.stand_duration
			if is_p1:
				_p1_reawaken_timer = 0.0
			else:
				_p2_reawaken_timer = 0.0
		else:
			if is_p1:
				_p1_reawaken_timer += delta
				if _p1_reawaken_timer >= auto_reawaken_delay and p.state == PlayerController.State.NORMAL:
					_p1_reawaken_timer = 0.0
					p.awakening.force_activate_instant()
			else:
				_p2_reawaken_timer += delta
				if _p2_reawaken_timer >= auto_reawaken_delay and p.state == PlayerController.State.NORMAL:
					_p2_reawaken_timer = 0.0
					p.awakening.force_activate_instant()


func _refresh_help_text() -> void:
	if help_label == null:
		return
	if _show_gamepad_hints:
		help_label.text = "LABO ÉVEIL [MANETTE]  •  Épées Orbitales / Écrasement : △+Haut+□   |   Épée Téléguidée / Attraction : △+Gauche/Droite+□   |   Coup Final : L1+□   |   Dash : R2×2   |   [TAB] Clavier   [F5] Reset"
	else:
		help_label.text = "LABO ÉVEIL [CLAVIER]  •  J1 Hikari : G+Z+F (Épées)  G+Q/D+F (Téléguidée)  R+F (Final)   |   J2 Jay : L+↑+K (Écrasement)  L+←/→+K (Attraction)  U+K (Final)   |   [TAB] Manette   [F5] Reset"
