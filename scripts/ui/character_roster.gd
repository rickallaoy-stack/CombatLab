class_name CharacterRoster
extends RefCounted

const SHADER_PATH: String = "res://assets/characters/fighter/p2_palette.gdshader"
const CHARACTERS_DIR: String = "res://resources/characters/"
const PRIORITY_IDS: Array[String] = ["ryuji", "hikari", "issa", "jay"]

const FIGHTER1_FRAMES_PATH: String = "res://assets/characters/fighter/fighter_frames.tres"
const FIGHTER1_PORTRAIT_PATH: String = "res://assets/characters/fighter/frames/idle/idle_0.png"

static var p1_character_id: String = "ryuji"
static var p2_character_id: String = "hikari"

static var _loaded: bool = false
static var _resources_by_id: Dictionary = {}
static var characters: Array[Dictionary] = []

const LEGACY_PALETTE_VARIANTS: Array[Dictionary] = [
	{
		"id": "kenji",
		"name": "KENJI",
		"style": "Kickboxing Éclair",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": true,
		"hue_shift": 0.42,
		"accent": Color(0.26, 0.72, 0.96, 1.0),
		"aura_color": Color(0.26, 0.78, 1.0, 1.0),
		"ki_color": Color(0.55, 0.9, 1.0, 1.0),
		"power": 74,
		"speed": 88,
		"defense": 66,
	},
	{
		"id": "raiden",
		"name": "RAIDEN",
		"style": "Kung-Fu Ombre",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": true,
		"hue_shift": -0.22,
		"accent": Color(0.68, 0.42, 0.96, 1.0),
		"aura_color": Color(0.75, 0.42, 1.0, 1.0),
		"ki_color": Color(0.84, 0.56, 1.0, 1.0),
		"power": 88,
		"speed": 68,
		"defense": 78,
	},
	{
		"id": "kaze",
		"name": "KAZE",
		"style": "Viet Vo Dao",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": true,
		"hue_shift": 0.24,
		"accent": Color(0.28, 0.86, 0.54, 1.0),
		"aura_color": Color(0.32, 0.95, 0.62, 1.0),
		"ki_color": Color(0.55, 1.0, 0.72, 1.0),
		"power": 68,
		"speed": 85,
		"defense": 85,
	},
]


static func ensure_loaded() -> void:
	if _loaded:
		return
	reload_roster()


static func reload_roster() -> void:
	_loaded = true
	_resources_by_id.clear()
	characters.clear()

	var loaded_list: Array[CharacterData] = []
	var dir: DirAccess = DirAccess.open(CHARACTERS_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.ends_with(".tres"):
				var full_path: String = CHARACTERS_DIR + fname
				var res: Resource = load(full_path)
				if res is CharacterData:
					loaded_list.append(res as CharacterData)
			fname = dir.get_next()
		dir.list_dir_end()

	# Fallback explicite si l'export ne liste pas les fichiers texte du dossier
	if loaded_list.is_empty():
		for fallback_id: String in PRIORITY_IDS:
			var p: String = CHARACTERS_DIR + fallback_id + ".tres"
			if ResourceLoader.exists(p):
				var res: Resource = load(p)
				if res is CharacterData:
					loaded_list.append(res as CharacterData)

	# Ordre stable : Ryuji & Hikari d'abord, puis nouveaux persos par ordre alphabétique
	loaded_list.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		var ia: int = PRIORITY_IDS.find(a.id)
		var ib: int = PRIORITY_IDS.find(b.id)
		if ia != -1 and ib != -1:
			return ia < ib
		if ia != -1:
			return true
		if ib != -1:
			return false
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0
	)

	for char_res: CharacterData in loaded_list:
		_resources_by_id[char_res.id] = char_res
		characters.append(_resource_to_dict(char_res))

	# Conserve les variantes palette tant qu'aucun .tres du même id n'existe
	for variant: Dictionary in LEGACY_PALETTE_VARIANTS:
		var vid: String = String(variant["id"])
		if not _resources_by_id.has(vid):
			characters.append(variant.duplicate())


static func _resource_to_dict(res: CharacterData) -> Dictionary:
	return {
		"id": res.id,
		"name": res.display_name,
		"style": res.fighting_style,
		"frames": res.sprite_frames.resource_path if res.sprite_frames != null else FIGHTER1_FRAMES_PATH,
		"portrait": res.portrait_texture.resource_path if res.portrait_texture != null else FIGHTER1_PORTRAIT_PATH,
		"portrait_region": res.portrait_region,
		"use_shader": res.use_palette_shader,
		"hue_shift": res.hue_shift,
		"accent": res.accent_color,
		"aura_color": res.aura_color,
		"ki_color": res.ki_color,
		"power": res.ui_power,
		"speed": res.ui_speed,
		"defense": res.ui_defense,
	}


static func get_index_by_id(char_id: String) -> int:
	ensure_loaded()
	for i: int in range(characters.size()):
		if String(characters[i]["id"]) == char_id:
			return i
	return 0


static func get_character(char_id: String) -> Dictionary:
	ensure_loaded()
	return characters[get_index_by_id(char_id)]


static func get_player_character(player_id: int) -> Dictionary:
	ensure_loaded()
	return get_character(p1_character_id if player_id == 1 else p2_character_id)


static func get_character_resource(char_id: String) -> CharacterData:
	ensure_loaded()
	if _resources_by_id.has(char_id):
		return _resources_by_id[char_id] as CharacterData
	# Pour une variante palette sans .tres dédié, clone les données de base de Ryuji
	if _resources_by_id.has("ryuji"):
		var base_res: CharacterData = (_resources_by_id["ryuji"] as CharacterData).duplicate() as CharacterData
		var dict: Dictionary = get_character(char_id)
		base_res.id = String(dict["id"])
		base_res.display_name = String(dict["name"])
		base_res.fighting_style = String(dict["style"])
		base_res.use_palette_shader = bool(dict["use_shader"])
		base_res.hue_shift = float(dict["hue_shift"])
		base_res.accent_color = dict.get("accent", base_res.accent_color) as Color
		base_res.aura_color = dict.get("aura_color", base_res.aura_color) as Color
		base_res.ki_color = dict.get("ki_color", base_res.ki_color) as Color
		return base_res
	return null


static func get_player_resource(player_id: int) -> CharacterData:
	ensure_loaded()
	return get_character_resource(p1_character_id if player_id == 1 else p2_character_id)


static func create_material_for(char_id: String) -> ShaderMaterial:
	ensure_loaded()
	var data: Dictionary = get_character(char_id)
	if not bool(data["use_shader"]):
		return null
	if not ResourceLoader.exists(SHADER_PATH):
		return null
	var shader_res: Resource = load(SHADER_PATH)
	if not (shader_res is Shader):
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader_res as Shader
	mat.set_shader_parameter("enabled", true)
	mat.set_shader_parameter("hue_shift", float(data["hue_shift"]))
	mat.set_shader_parameter("saturation_mult", 1.05)
	mat.set_shader_parameter("value_mult", 1.0)
	return mat


static func load_frames_for(char_id: String) -> SpriteFrames:
	ensure_loaded()
	if _resources_by_id.has(char_id):
		var char_res: CharacterData = _resources_by_id[char_id] as CharacterData
		if char_res.sprite_frames != null:
			return char_res.sprite_frames
	var data: Dictionary = get_character(char_id)
	var frames_path: String = String(data["frames"])
	if ResourceLoader.exists(frames_path):
		var res: Resource = load(frames_path)
		if res is SpriteFrames:
			return res as SpriteFrames
	return null


static func load_portrait_for(char_id: String) -> Texture2D:
	ensure_loaded()
	if _resources_by_id.has(char_id):
		var char_res: CharacterData = _resources_by_id[char_id] as CharacterData
		if char_res.portrait_texture != null:
			var atlas_res: AtlasTexture = AtlasTexture.new()
			atlas_res.atlas = char_res.portrait_texture
			atlas_res.region = char_res.portrait_region
			return atlas_res
	var data: Dictionary = get_character(char_id)
	var portrait_path: String = String(data.get("portrait", FIGHTER1_PORTRAIT_PATH))
	if ResourceLoader.exists(portrait_path):
		var res: Resource = load(portrait_path)
		if res is Texture2D:
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = res as Texture2D
			atlas.region = data.get("portrait_region", Rect2(20, 10, 70, 62)) as Rect2
			return atlas
	return null
