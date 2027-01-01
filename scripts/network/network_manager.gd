extends Node

# Étape 1 : connexion LAN uniquement (ENet)
const FIGHT_SCENE: String = "res://scenes/main/main.tscn"

signal status_changed(text: String)

var online: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)


func host(port: int) -> void:
	leave()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_server(port, 1) != OK:
		status_changed.emit("Impossible d'héberger sur le port %d" % port)
		return
	multiplayer.multiplayer_peer = peer
	online = true
	status_changed.emit("En attente d'un joueur...")


func join(ip: String, port: int) -> void:
	leave()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		status_changed.emit("Adresse invalide")
		return
	multiplayer.multiplayer_peer = peer
	online = true
	status_changed.emit("Connexion à %s..." % ip)


func leave() -> void:
	if online:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		online = false


func _on_connection_failed() -> void:
	leave()
	status_changed.emit("Connexion impossible")


func _on_peer_connected(_id: int) -> void:
	if multiplayer.is_server():
		start_game.rpc()


@rpc("authority", "call_local", "reliable")
func start_game() -> void:
	get_tree().change_scene_to_file(FIGHT_SCENE)
