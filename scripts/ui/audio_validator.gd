class_name AudioValidator
extends Control

@onready var music_player: AudioStreamPlayer = %MusicPlayer
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer
@onready var now_playing_label: Label = %NowPlayingLabel
@onready var demo_crate: BreakableProp = %DemoCrate
@onready var crate_status_label: Label = %CrateStatusLabel

var _loop_music: bool = true


func _ready() -> void:
	music_player.finished.connect(_on_music_finished)

	(%PlayMainThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/menu_music_2.mp3", "MENU PRINCIPAL — Dojo Erhu & Tambours (CC0)"))
	(%PlayCharSelectBtn as Button).pressed.connect(_play_music.bind("res://assets/music/char_select_loop.ogg", "SÉLECTION DE PERSOS — Theme Loop (CC0)"))
	(%PlayBattleThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/before_the_final_strike.mp3", "MAP 1 DOJO — Before the Final Strike"))
	(%PlayStreetThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/street_night_battle.mp3", "MAP 2 RUELLE NOCTURNE — Cyberpunk Moonlight Sonata (CC0)"))
	(%PlayDojoAmbBtn as Button).pressed.connect(_play_music.bind("res://assets/sounds/ambience_dojo.wav", "AMBIANCE MAP 1 — Brise Dojo, Grillons & Carillon"))
	(%PlayStreetAmbBtn as Button).pressed.connect(_play_music.bind("res://assets/sounds/ambience_street_night.wav", "AMBIANCE MAP 2 — Néons, Bruine & Nuit Urbaine"))
	(%SfxMetalHitBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/prop_metal_hit.wav", "SFX PROP MAP 2 — Choc Baril Métallique"))
	(%SfxMetalBreakBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/prop_metal_break.wav", "SFX PROP MAP 2 — Casse Baril Métallique"))
	(%PlayBlastThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/blast_theme.wav", "THÈME DE BLAST / CLASH (150 BPM)"))
	(%StopMusicBtn as Button).pressed.connect(_stop_music)

	(%SfxJumpBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/jump.wav", "SFX : Son de Saut"))
	(%SfxJumpBoostBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/jump_boost.wav", "SFX : Saut Boosté (Woosh air fendu)"))
	(%SfxPunchBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/punch_light.wav", "SFX : Coup Léger"))
	(%SfxHeavyBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/hit_heavy.wav", "SFX : Impact Lourd"))

	(%SfxGuardBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/guard_block.wav", "SFX : Garde Bloquée (actuel)"))
	(%SfxGuardV1Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/guard_block_v1.wav", "Garde V1 — Bouclier Acier Arcade (0.24s)"))
	(%SfxGuardV2Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/guard_block_v2.wav", "Garde V2 — Garde Fer Lourd / Parry Sec (0.22s)"))
	(%SfxGuardV3Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/guard_block_v3.wav", "Garde V3 — Parade Bracer Cristallin 16-bit (0.28s)"))

	(%SfxSpecialBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/special_cast.wav", "SFX : Coup Spécial Ki (actuel)"))
	(%SfxSpecialV1Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/special_cast_v1.wav", "Spécial Ki V1 — Hadouken Classique (1.20s)"))
	(%SfxSpecialV2Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/special_cast_v2.wav", "Spécial Ki V2 — Éclair Plasma 16-bit (1.15s)"))
	(%SfxSpecialV3Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/special_cast_v3.wav", "Spécial Ki V3 — Vague Ki Lourde (1.35s)"))

	(%SfxKoBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/ko_impact.wav", "SFX : Impact K.O. (actuel)"))
	(%SfxKoV1Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/ko_impact_v1.wav", "K.O. V1 — Arcade Classique + 80ms silence (1.50s)"))
	(%SfxKoV2Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/ko_impact_v2.wav", "K.O. V2 — Tonnerre / Dragon Massif (1.72s)"))
	(%SfxKoV3Btn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/ko_impact_v3.wav", "K.O. V3 — Neo Geo 16-bit Punchy (1.35s)"))

	(%HitCrateBtn as Button).pressed.connect(_on_hit_crate_pressed)
	(%ResetCrateBtn as Button).pressed.connect(_on_reset_crate_pressed)
	demo_crate.prop_hit.connect(_on_crate_hit)
	demo_crate.prop_broken.connect(_on_crate_broken)


func _exit_tree() -> void:
	if music_player != null:
		music_player.stop()


func _on_music_finished() -> void:
	if _loop_music and music_player.stream != null:
		music_player.play()


func _play_music(path: String, label_text: String) -> void:
	if not ResourceLoader.exists(path):
		now_playing_label.text = "Fichier introuvable : " + path
		return
	var res: Resource = load(path)
	if res is AudioStream:
		music_player.stop()
		music_player.stream = res as AudioStream
		music_player.play()
		now_playing_label.text = "♪ En lecture : " + label_text


func _stop_music() -> void:
	music_player.stop()
	now_playing_label.text = "♪ Arrêté"


func _play_sfx(path: String, label_text: String) -> void:
	if not ResourceLoader.exists(path):
		now_playing_label.text = "Fichier introuvable : " + path
		return
	var res: Resource = load(path)
	if res is AudioStream:
		sfx_player.stop()
		sfx_player.stream = res as AudioStream
		sfx_player.play()
		now_playing_label.text = "🔊 " + label_text


func _on_hit_crate_pressed() -> void:
	demo_crate.take_hit(1)


func _on_reset_crate_pressed() -> void:
	demo_crate.reset_prop()
	crate_status_label.text = "Caisse intacte (3/3 PV)"


func _on_crate_hit(remaining_hp: int) -> void:
	crate_status_label.text = "Caisse fissurée (%d/3 PV)" % remaining_hp


func _on_crate_broken(_pos: Vector2) -> void:
	crate_status_label.text = "CAISSE BRISÉE ! (clique Réparer)"
