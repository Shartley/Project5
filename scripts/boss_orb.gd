class_name BossOrb
extends MeshInstance3D
## A slow projectile from a shaman or boss: aimed at the head where it was when the first orb of
## the volley left, so one lean of 0.25 m clears it (ORB_HIT_RADIUS is 0.2). The raised dagger
## blocks it and a swing through it breaks it. `delay` holds the later orbs of a volley back.

var velocity := Vector3.ZERO
var damage := 0.0
var delay := 0.0
var life := 5.0


static func make(origin: Vector3, direction: Vector3, speed: float, dmg: float, wait: float) -> BossOrb:
	var orb := BossOrb.new()
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	orb.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("7f5bff")
	orb.material_override = mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.velocity = direction.normalized() * speed
	orb.damage = dmg
	orb.delay = wait
	orb.position = origin
	orb.visible = wait <= 0.0
	return orb
