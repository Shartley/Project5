extends Resource
class_name WeaponDefinition
## One weapon the player can equip. GDD 2.1 defines the two daggers; the swords are additions.
## The weapon scene carries two Marker3D nodes, BladeBase and Tip, so VR hit checks use the
## same blade as the model.
@export var id: String = "rusty_dagger"
@export var display_name: String = "Rusty Dagger"
## The "base" in Damage = base x swing x Strength x zone x crit - armor.
@export var base_damage: float = 10.0
## Strength needed to equip it (0 = none).
@export var strength_required: int = 0
## Length of the keyboard attack ray in metres (GDD: 2.2 m for the daggers).
@export var desktop_reach: float = 2.2
## Shown in the Armory while the player does not own the weapon yet.
@export var unlock_hint: String = ""
## One short line for the Armory.
@export var description: String = ""
@export var scene: PackedScene
## Extra rotation of the weapon in the right hand's grip pose, in degrees. Tune on the headset.
@export var vr_grip_rotation_degrees: Vector3 = Vector3.ZERO
## Where the weapon sits in front of the desktop camera.
@export var desktop_position: Vector3 = Vector3(0.33, -0.28, -0.5)
@export var desktop_rotation_degrees: Vector3 = Vector3.ZERO
