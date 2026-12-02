extends Resource
class_name EnemyDefinition
@export var id: String = "goblin"
@export var display_name: String = "Goblin"
@export var health: float = 40.0
@export var damage: float = 10.0
@export var armor: float = 0.0
@export var speed: float = 2.0
@export var reach: float = 1.8
@export var windup: float = 0.8
@export var color: Color = Color("7b9b73")
## Base XP before the gate-rank multiplier (GDD 2.2).
@export var base_xp: int = 25
## Bosses do not stagger, drop 2 health potions, and wind up faster below half HP.
@export var boss: bool = false
## Seconds it stays stunned (and takes full damage) after a parry.
@export var stun_time: float = 1.5
