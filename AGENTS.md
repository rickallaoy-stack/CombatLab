# COMBAT LAB — Règles du projet (Godot 4.3+ / GDScript)

Jeu de combat 2.5D (*belt-scroller* façon Little Fighter 2), 1280x720, 60 FPS, Renderer `Compatibility`, 2 joueurs en local (LAN en bonus Jour 3).

## 1. Règles strictes Godot 4
- GDScript 2.0 uniquement avec **typage statique strict** (`var hp: int = 100`, `func take_damage(amount: int) -> void:`).
- Zéro syntaxe Godot 3 : utilise `move_and_slide()` sans argument, `@export`, `@onready`, `signal.connect()`.
- Ne réécris jamais un module fonctionnel sans demande explicite.

## 2. Arborescence imposée
```
CombatLab/
├── project.godot
├── AGENTS.md
├── .gitignore
├── scenes/
│   ├── main/ (main.tscn, arena.tscn)
│   ├── players/ (player.tscn)
│   ├── combat/ (hitbox.tscn)
│   └── ui/ (hud.tscn, main_menu.tscn, victory_screen.tscn)
├── scripts/
│   ├── core/ (game_manager.gd)
│   ├── player/ (player_controller.gd, player_state_machine.gd, player_combat.gd, player_animation.gd)
│   ├── combat/ (hitbox.gd, combat_manager.gd)
│   ├── network/ (network_manager.gd)
│   └── ui/ (hud.gd)
├── assets/ (characters/, environments/, effects/, sounds/, music/)
└── resources/ (attacks/, characters/)
```

## 3. Structure exacte de `player.tscn` (2.5D)
```
Player (CharacterBody2D)
├── Shadow (Sprite2D)               # RESTE AU SOL (y = 0) — ne jamais mettre dans VisualRoot
├── VisualRoot (Node2D)             # Se décale verticalement pour simuler le saut (z_pos)
│   ├── AnimatedSprite2D
│   └── Effects (Node2D)
├── CollisionShape2D                # Collision au sol uniquement
├── Hurtbox (Area2D) -> CollisionShape2D
├── AttackPivot (Node2D)            # Scale.x = 1 ou -1 pour retourner la Hitbox avec le perso
│   └── Hitbox (Area2D) -> CollisionShape2D
└── StateMachine (Node)
```

- Profondeur : `Y-Sort Enabled = true` sur le parent contenant les joueurs dans `arena.tscn`.
- Tolérance de profondeur sur les coups : `abs(attacker.global_position.y - target.global_position.y) <= 25.0`.
- Anti-dégâts infinis : chaque attaque mémorise ses `hit_targets` pour ne toucher une cible qu'une seule fois par activation.

## 4. Contrats techniques (NE PAS MODIFIER)
- **Signaux du joueur** :
  - `signal health_changed(current: int, maximum: int)`
  - `signal mana_changed(current: int, maximum: int)`
  - `signal attack_started(attack_name: String)`
  - `signal player_damaged(amount: int)`
  - `signal player_knocked_out(player_id: int)`
- **Inputs AZERTY** (suffixés `_p1` et `_p2` selon `player_id`) :
  - P1 : `Z/S/Q/D` (mouvement), `F` (attaque), `G` (défense), `H` (spécial), `E` (saut)
  - P2 : `Flèches` (mouvement), `K` (attaque), `L` (défense), `M` (spécial), `O` (saut)
- **Format d'une attaque** : `id`, `damage`, `startup`, `active`, `recovery`, `mana_cost`.
- **États FSM v0.1** : `IDLE`, `WALK`, `ATTACK`, `DEFEND`, `HITSTUN`, `KNOCKDOWN`, `DEAD`.

## 5. Périmètres Équipe (Git)
- **Personne A (Gameplay)** : `scripts/core/`, `scripts/player/`, `scripts/combat/`, `scripts/network/`, `scenes/players/player.tscn`.
- **Personne B (DA & Intégration)** : `assets/`, `scenes/main/arena.tscn`, `scenes/ui/`, `scripts/ui/`.
- Ne jamais modifier un fichier de l'autre périmètre sans le signaler.
