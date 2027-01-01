class_name ControlsConfig
extends RefCounted

const CONFIG_PATH: String = "user://controls.cfg"
const DEVICE_ALL: int = -1

const ACTIONS: Array[Dictionary] = [
	{"id": "move_up", "label": "Haut"},
	{"id": "move_down", "label": "Bas"},
	{"id": "move_left", "label": "Gauche"},
	{"id": "move_right", "label": "Droite"},
	{"id": "jump", "label": "Saut"},
	{"id": "run", "label": "Course"},
	{"id": "attack", "label": "Attaque"},
	{"id": "charge", "label": "Charge MP"},
	{"id": "special", "label": "Technique Spé"},
	{"id": "awaken", "label": "Éveil / Stand"},
]

static var _loaded: bool = false
static var _defaults_cached: bool = false
static var _default_events: Dictionary = {}
static var _player_devices: Dictionary = {1: 0, 2: 1}


static func ensure_loaded() -> void:
	_cache_defaults_once()
	if not _loaded:
		_loaded = true
		load_from_disk()


static func _cache_defaults_once() -> void:
	if _defaults_cached:
		return
	_defaults_cached = true
	for player_id: int in [1, 2]:
		for item: Dictionary in ACTIONS:
			var act: StringName = get_action_name(String(item["id"]), player_id)
			if InputMap.has_action(act):
				var copies: Array[InputEvent] = []
				for ev: InputEvent in InputMap.action_get_events(act):
					copies.append(ev.duplicate())
				_default_events[act] = copies


static func get_action_name(base_id: String, player_id: int) -> StringName:
	return StringName("%s_p%d" % [base_id, player_id])


static func get_action_label(base_id: String) -> String:
	for item: Dictionary in ACTIONS:
		if String(item["id"]) == base_id:
			return String(item["label"])
	return base_id


static func get_player_device(player_id: int) -> int:
	return int(_player_devices.get(player_id, player_id - 1))


static func format_device_name(device_id: int) -> String:
	if device_id == DEVICE_ALL:
		return "Toutes les manettes"
	var connected: PackedInt32Array = Input.get_connected_joypads()
	if connected.has(device_id):
		var raw_name: String = Input.get_joy_name(device_id)
		if raw_name.length() > 22:
			raw_name = raw_name.substr(0, 21) + "…"
		return "Manette %d (%s)" % [device_id + 1, raw_name]
	return "Manette %d (Port %d)" % [device_id + 1, device_id]


static func set_player_device(player_id: int, device_id: int) -> void:
	_cache_defaults_once()
	_player_devices[player_id] = device_id
	for item: Dictionary in ACTIONS:
		var act: StringName = get_action_name(String(item["id"]), player_id)
		if not InputMap.has_action(act):
			continue
		var updated: Array[InputEvent] = []
		for ev: InputEvent in InputMap.action_get_events(act):
			var copy_ev: InputEvent = ev.duplicate()
			if copy_ev is InputEventJoypadButton or copy_ev is InputEventJoypadMotion:
				copy_ev.device = device_id
			updated.append(copy_ev)
		InputMap.action_erase_events(act)
		for ev: InputEvent in updated:
			InputMap.action_add_event(act, ev)
	save_to_disk()


static func get_key_event(action_name: StringName) -> InputEventKey:
	if not InputMap.has_action(action_name):
		return null
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			return ev as InputEventKey
	return null


static func get_joy_events(action_name: StringName) -> Array[InputEvent]:
	var result: Array[InputEvent] = []
	if not InputMap.has_action(action_name):
		return result
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			result.append(ev)
	return result


static func _make_clean_key(src: InputEventKey) -> InputEventKey:
	var clean_key: InputEventKey = InputEventKey.new()
	clean_key.keycode = src.keycode if src.keycode != KEY_NONE else src.physical_keycode
	clean_key.physical_keycode = 0
	clean_key.unicode = src.unicode
	return clean_key


static func _make_clean_joy(src: InputEvent, device_id: int) -> InputEvent:
	if src is InputEventJoypadButton:
		var jb: InputEventJoypadButton = InputEventJoypadButton.new()
		jb.device = device_id
		jb.button_index = (src as InputEventJoypadButton).button_index
		return jb
	if src is InputEventJoypadMotion:
		var src_jm: InputEventJoypadMotion = src as InputEventJoypadMotion
		var jm: InputEventJoypadMotion = InputEventJoypadMotion.new()
		jm.device = device_id
		jm.axis = src_jm.axis
		jm.axis_value = 1.0 if src_jm.axis_value >= 0.0 else -1.0
		return jm
	return null


static func _joy_events_match(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var am: InputEventJoypadMotion = a as InputEventJoypadMotion
		var bm: InputEventJoypadMotion = b as InputEventJoypadMotion
		return am.axis == bm.axis and signf(am.axis_value) == signf(bm.axis_value)
	return false


static func _replace_key_only(action_name: StringName, new_key: InputEventKey) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var preserved_joy: Array[InputEvent] = get_joy_events(action_name)
	InputMap.action_erase_events(action_name)
	if new_key != null:
		InputMap.action_add_event(action_name, new_key)
	for ev: InputEvent in preserved_joy:
		InputMap.action_add_event(action_name, ev)


static func _replace_joy_only(action_name: StringName, new_joys: Array[InputEvent]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var preserved_key: InputEventKey = get_key_event(action_name)
	InputMap.action_erase_events(action_name)
	if preserved_key != null:
		InputMap.action_add_event(action_name, preserved_key)
	for ev: InputEvent in new_joys:
		if ev != null:
			InputMap.action_add_event(action_name, ev)


## Rebind clavier style Brawlhalla : échange automatiquement si la touche existe déjà sur le même joueur.
## Retourne un message d'état optionnel (échange ou conflit avec l'autre joueur).
static func rebind_key(base_id: String, player_id: int, new_event: InputEventKey) -> String:
	_cache_defaults_once()
	var action_name: StringName = get_action_name(base_id, player_id)
	var clean_key: InputEventKey = _make_clean_key(new_event)
	var old_key: InputEventKey = get_key_event(action_name)
	var status_msg: String = ""

	# Vérifie doublon chez le même joueur -> échange automatique (façon Brawlhalla)
	for item: Dictionary in ACTIONS:
		var other_base: String = String(item["id"])
		if other_base == base_id:
			continue
		var other_act: StringName = get_action_name(other_base, player_id)
		var other_key: InputEventKey = get_key_event(other_act)
		if other_key != null and other_key.keycode == clean_key.keycode:
			_replace_key_only(other_act, old_key.duplicate() as InputEventKey if old_key != null else null)
			status_msg = "↔ Touche échangée avec « %s » !" % String(item["label"])
			break

	_replace_key_only(action_name, clean_key)

	# Avertit si la même touche clavier est utilisée par l'autre joueur
	var rival_id: int = 2 if player_id == 1 else 1
	for item: Dictionary in ACTIONS:
		var rival_act: StringName = get_action_name(String(item["id"]), rival_id)
		var rival_key: InputEventKey = get_key_event(rival_act)
		if rival_key != null and rival_key.keycode == clean_key.keycode:
			var warn: String = "⚠ Touche également utilisée par P%d (%s)" % [rival_id, String(item["label"])]
			status_msg = warn if status_msg.is_empty() else (status_msg + "  |  " + warn)
			break

	save_to_disk()
	return status_msg


## Rebind manette style Brawlhalla : échange automatiquement si le bouton/axe existe déjà sur le même joueur.
static func rebind_joy(base_id: String, player_id: int, new_event: InputEvent) -> String:
	_cache_defaults_once()
	var action_name: StringName = get_action_name(base_id, player_id)
	var target_device: int = get_player_device(player_id)
	var clean_joy: InputEvent = _make_clean_joy(new_event, target_device)
	if clean_joy == null:
		return ""

	var old_joys: Array[InputEvent] = get_joy_events(action_name)
	var status_msg: String = ""

	# Vérifie doublon chez le même joueur -> échange automatique
	for item: Dictionary in ACTIONS:
		var other_base: String = String(item["id"])
		if other_base == base_id:
			continue
		var other_act: StringName = get_action_name(other_base, player_id)
		var other_joys: Array[InputEvent] = get_joy_events(other_act)
		var matched: bool = false
		for ev: InputEvent in other_joys:
			if _joy_events_match(ev, clean_joy):
				matched = true
				break
		if matched:
			var swapped_joys: Array[InputEvent] = []
			for ev: InputEvent in old_joys:
				var copy_ev: InputEvent = ev.duplicate()
				copy_ev.device = target_device
				swapped_joys.append(copy_ev)
			_replace_joy_only(other_act, swapped_joys)
			status_msg = "↔ Bouton échangé avec « %s » !" % String(item["label"])
			break

	var single_list: Array[InputEvent] = [clean_joy]
	_replace_joy_only(action_name, single_list)
	save_to_disk()
	return status_msg


static func reset_to_defaults(player_id: int = 0) -> void:
	_cache_defaults_once()
	var players: Array[int] = []
	if player_id == 0:
		players.append(1)
		players.append(2)
	else:
		players.append(player_id)
	for pid: int in players:
		_player_devices[pid] = pid - 1
		for item: Dictionary in ACTIONS:
			var act: StringName = get_action_name(String(item["id"]), pid)
			if _default_events.has(act):
				InputMap.action_erase_events(act)
				var defs: Array = _default_events[act]
				for ev_var: Variant in defs:
					if ev_var is InputEvent:
						InputMap.action_add_event(act, (ev_var as InputEvent).duplicate())
	save_to_disk()


static func format_key_event(ev: InputEventKey) -> String:
	if ev == null:
		return "—"
	var code: Key = ev.keycode if ev.keycode != KEY_NONE else ev.physical_keycode
	var label: String = OS.get_keycode_string(code)
	match label:
		"Up":
			return "↑ Flèche Haut"
		"Down":
			return "↓ Flèche Bas"
		"Left":
			return "← Flèche Gauche"
		"Right":
			return "→ Flèche Droite"
		"Shift":
			return "Shift"
		"Space":
			return "Espace"
		"Return", "Enter":
			return "Entrée"
		"Control":
			return "Ctrl"
		_:
			return label if not label.is_empty() else "—"


static func format_joy_event(ev: InputEvent) -> String:
	if ev == null:
		return "—"
	if ev is InputEventJoypadButton:
		var idx: JoyButton = (ev as InputEventJoypadButton).button_index
		match idx:
			JOY_BUTTON_A:
				return "A / ✕"
			JOY_BUTTON_B:
				return "B / ○"
			JOY_BUTTON_X:
				return "X / □"
			JOY_BUTTON_Y:
				return "Y / △"
			JOY_BUTTON_LEFT_SHOULDER:
				return "LB / L1"
			JOY_BUTTON_RIGHT_SHOULDER:
				return "RB / R1"
			JOY_BUTTON_LEFT_STICK:
				return "L3"
			JOY_BUTTON_RIGHT_STICK:
				return "R3"
			JOY_BUTTON_START:
				return "Start / Options"
			JOY_BUTTON_BACK:
				return "Select / Share"
			JOY_BUTTON_DPAD_UP:
				return "Croix ↑"
			JOY_BUTTON_DPAD_DOWN:
				return "Croix ↓"
			JOY_BUTTON_DPAD_LEFT:
				return "Croix ←"
			JOY_BUTTON_DPAD_RIGHT:
				return "Croix →"
			_:
				return "Bouton %d" % int(idx)
	elif ev is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
		match jm.axis:
			JOY_AXIS_LEFT_X:
				return "Stick G →" if jm.axis_value > 0.0 else "Stick G ←"
			JOY_AXIS_LEFT_Y:
				return "Stick G ↓" if jm.axis_value > 0.0 else "Stick G ↑"
			JOY_AXIS_RIGHT_X:
				return "Stick D →" if jm.axis_value > 0.0 else "Stick D ←"
			JOY_AXIS_RIGHT_Y:
				return "Stick D ↓" if jm.axis_value > 0.0 else "Stick D ↑"
			JOY_AXIS_TRIGGER_LEFT:
				return "LT / L2"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT / R2"
			_:
				return "Axe %d (%s)" % [int(jm.axis), "+" if jm.axis_value > 0.0 else "-"]
	return "—"


static func format_joy_events(action_name: StringName) -> String:
	var events: Array[InputEvent] = get_joy_events(action_name)
	if events.is_empty():
		return "—"
	var labels: PackedStringArray = PackedStringArray()
	for ev: InputEvent in events:
		var txt: String = format_joy_event(ev)
		if not labels.has(txt):
			labels.append(txt)
	return " / ".join(labels)


static func get_binding_token(base_id: String, mode: String) -> String:
	ensure_loaded()
	if mode == "kb1" or mode == "kb2":
		var pid: int = 1 if mode == "kb1" else 2
		var act: StringName = get_action_name(base_id, pid)
		var ev: InputEventKey = get_key_event(act)
		if ev == null:
			return "—"
		var code: Key = ev.keycode if ev.keycode != KEY_NONE else ev.physical_keycode
		var s: String = OS.get_keycode_string(code)
		match s:
			"Up":
				return "↑"
			"Down":
				return "↓"
			"Left":
				return "←"
			"Right":
				return "→"
			"Space":
				return "Espace"
			"Return", "Enter":
				return "Entrée"
			_:
				return s if not s.is_empty() else "—"
	# Mode manette uniquement (jamais de touche clavier)
	match base_id:
		"move_up":
			return "Haut"
		"move_down":
			return "Bas"
		"move_left":
			return "Gauche"
		"move_right":
			return "Droite"
		_:
			var act_j: StringName = get_action_name(base_id, 1)
			var joys: Array[InputEvent] = get_joy_events(act_j)
			if joys.is_empty():
				return "—"
			return format_joy_event(joys[0])


static func save_to_disk() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for player_id: int in [1, 2]:
		var section: String = "p%d" % player_id
		cfg.set_value(section, "joy_device", get_player_device(player_id))
		for item: Dictionary in ACTIONS:
			var base_id: String = String(item["id"])
			var act: StringName = get_action_name(base_id, player_id)
			var k: InputEventKey = get_key_event(act)
			if k != null:
				cfg.set_value(section, base_id + "_key", int(k.keycode))
			else:
				cfg.set_value(section, base_id + "_key", 0)
			var joys: Array[InputEvent] = get_joy_events(act)
			var serialized_joys: Array[Dictionary] = []
			for j: InputEvent in joys:
				if j is InputEventJoypadButton:
					serialized_joys.append({
						"type": "btn",
						"val": int((j as InputEventJoypadButton).button_index),
					})
				elif j is InputEventJoypadMotion:
					var jm: InputEventJoypadMotion = j as InputEventJoypadMotion
					serialized_joys.append({
						"type": "axis",
						"val": int(jm.axis),
						"dir": 1.0 if jm.axis_value >= 0.0 else -1.0,
					})
			cfg.set_value(section, base_id + "_joys", serialized_joys)
	cfg.save(CONFIG_PATH)


static func load_from_disk() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	for player_id: int in [1, 2]:
		var section: String = "p%d" % player_id
		if not cfg.has_section(section):
			continue
		var dev_id: int = int(cfg.get_value(section, "joy_device", player_id - 1))
		_player_devices[player_id] = dev_id
		for item: Dictionary in ACTIONS:
			var base_id: String = String(item["id"])
			var act: StringName = get_action_name(base_id, player_id)
			if not InputMap.has_action(act):
				continue
			var has_key: bool = cfg.has_section_key(section, base_id + "_key")
			var has_joys: bool = cfg.has_section_key(section, base_id + "_joys")
			if not has_key and not has_joys:
				continue
			InputMap.action_erase_events(act)
			if has_key:
				var kc: int = int(cfg.get_value(section, base_id + "_key", 0))
				if kc != 0:
					var k: InputEventKey = InputEventKey.new()
					k.keycode = kc as Key
					InputMap.action_add_event(act, k)
			if has_joys:
				var raw_list: Variant = cfg.get_value(section, base_id + "_joys", [])
				if raw_list is Array:
					for entry_var: Variant in raw_list as Array:
						if not (entry_var is Dictionary):
							continue
						var entry: Dictionary = entry_var as Dictionary
						var jtype: String = String(entry.get("type", ""))
						if jtype == "btn":
							var jb: InputEventJoypadButton = InputEventJoypadButton.new()
							jb.device = dev_id
							jb.button_index = int(entry.get("val", 0)) as JoyButton
							InputMap.action_add_event(act, jb)
						elif jtype == "axis":
							var jm: InputEventJoypadMotion = InputEventJoypadMotion.new()
							jm.device = dev_id
							jm.axis = int(entry.get("val", 0)) as JoyAxis
							jm.axis_value = float(entry.get("dir", 1.0))
							InputMap.action_add_event(act, jm)
