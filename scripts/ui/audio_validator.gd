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

	(%PlayMainThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/main_theme.wav", "MAIN THEME — Dojo Héroïque (112 BPM)"))
	(%PlayBattleThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/before_the_final_strike.mp3", "BEFORE THE FINAL STRIKE — Combat"))
	(%PlayBlastThemeBtn as Button).pressed.connect(_play_music.bind("res://assets/music/blast_theme.wav", "THEME DE BLAST / CLASH (150 BPM)"))
	(%StopMusicBtn as Button).pressed.connect(_stop_music)

	(%SfxJumpBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/jump.wav", "SFX : Son de Saut"))
	(%SfxJumpBoostBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/jump_boost.wav", "SFX : Saut Boosté"))
	(%SfxPunchBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/punch_light.wav", "SFX : Coup Léger"))
	(%SfxHeavyBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/hit_heavy.wav", "SFX : Impact Lourd"))
	(%SfxGuardBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/guard_block.wav", "SFX : Garde Bloquée"))
	(%SfxSpecialBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/special_cast.wav", "SFX : Spécial Ki"))
	(%SfxKoBtn as Button).pressed.connect(_play_sfx.bind("res://assets/sounds/ko_impact.wav", "SFX : K.O. Impact"))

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
		return
	var res: Resource = load(path)
	if res is AudioStream:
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
