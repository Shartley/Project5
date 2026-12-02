extends CharacterBody3D
## An enemy (Rickey's Enemies mechanic, GDD 2.2): approaches, circles at 3 m until it gets an
## attack token, winds up, attacks, recovers. Hits can stagger it, a parry stuns it with 0 armor,
## and on death it plays its death animation and its body stays for 6 s. Types with a real model
## use it; the rest are still box stand-ins. Rocky's practice mode drives the same states.
const Art = preload("res://scripts/world_builder.gd")
const Rules = preload("res://scripts/models/combat_rules.gd")
const GOBLIN_MODEL = preload("res://assets/models/enemies/goblin/goblin.tscn")
const KOBOLD_MODEL = preload("res://assets/models/enemies/kobold/kobold.tscn")
## Enemy types that already have real models, with the scale to show them at.
const CHIEF_CIRCLE := 1.8
const MODEL_SCALE := {
	"goblin": 1.0, "goblin_chief": 1.6, "chieftain": 1.5, "kobold": 1.0, "statue": 1.45,
	"hobgoblin": 1.3, "kobold_shaman": 1.05, "kobold_warlord": 2.0, "hobgoblin_captain": 1.9,
	"shaman_elder": 1.9, "iron_warden": 2.0, "gate_sovereign": 2.4,
}
## Enemies built on the kobold model; every other modelled type uses the goblin.
const KOBOLD_FAMILY := ["kobold", "kobold_shaman", "kobold_warlord", "shaman_elder"]
## Material variants over the shared models: tint, metal, emission (null keys are left alone).
const LOOKS := {
	"hobgoblin": {"flat": Color(0.55, 0.14, 0.12), "glow": Color(0.55, 0.14, 0.12), "glow_energy": 0.35},
	"hobgoblin_captain": {"flat": Color(0.45, 0.1, 0.09), "glow": Color(0.45, 0.1, 0.09), "glow_energy": 0.4},
	"kobold_shaman": {"tint": Color(0.55, 0.65, 0.95), "glow": Color(0.25, 0.55, 1.0), "glow_energy": 0.6},
	"shaman_elder": {"tint": Color(0.5, 0.6, 1.0), "glow": Color(0.25, 0.55, 1.0), "glow_energy": 0.9},
	"kobold_warlord": {"flat": Color(0.6, 0.42, 0.24), "glow": Color(0.6, 0.42, 0.24), "glow_energy": 0.3},
	"iron_warden": {"flat": Color(0.5, 0.52, 0.57), "metal": 0.9, "rough": 0.35, "glow": Color(0.5, 0.52, 0.57), "glow_energy": 0.3},
	"gate_sovereign": {"flat": Color(0.11, 0.09, 0.11), "metal": 0.35, "rough": 0.5, "glow": Color(1.0, 0.76, 0.2), "glow_energy": 0.12, "light": Color(1.0, 0.76, 0.3)},
}
const STONE_MATERIAL = preload("res://assets/materials/warren_pillar.tres")
## Butt and tip of the hand-held weapon in the right-hand bone's space, measured from the models
## (the Goblin's club is 0.62 m, the Kobold's spear 1.36 m; see tools/blender). VR blocks and
## parries test against this segment, so they follow the club you see.
const HAND_BONE := "hand.R"
const MODEL_WEAPON := {
	"goblin": [Vector3(0.0585, 0.122, 0.0459), Vector3(-0.3433, -0.0606, -0.3889)],
	"kobold": [Vector3(0.2966, 0.3852, 0.0747), Vector3(-0.6376, -0.5749, -0.16)],
}
var definition: Resource
var training: bool = false
var hp: float = 40.0
var state: String = "approach"
var windup_start: float = 0.0
var impact_at: float = 0.0
var ready_at: float = 0.0
var attack_id: int = -1
var attempts: Array[float] = []
var parried: bool = false
var weapon: Node3D
var torso: MeshInstance3D
var title: Label3D
var warning: Label3D
var attack_origin: Vector3
var attack_direction: Vector3
var model: Node3D  # real art when this type has a model; null keeps the box stand-in
var model_anim: StringName = &""
var anim_lock: float = 0.0
var swung: bool = false
var body_height: float = 1.6
var stunned_until: float = -1.0
var stagger_until: float = -1.0
var strafe_dir: float = 1.0
var summoned: bool = false
var collider: CollisionShape3D
## How far in front of the weapon node the blade tip is (m); the chief's club is longer.
var tip_length := 0.85
## The Goblin Chief's telegraph: a red ring on the ground and a fill that closes on it by the impact.
var ring: MeshInstance3D
var ring_fill: MeshInstance3D
## The Goblin Chief's HP bar: a System-style outlined box with a fill.
var boss_bar: Node3D
var bar_fill: Sprite3D  # the whole bar: outline and fill in one texture
var bar_ratio := 1.0
## Rank scaling (GateRanks): max_hp and the damage multiplier applied at spawn.
var max_hp := 40.0
var dmg_mult := 1.0
## The attack being wound up (see AttackPatterns); {} for an enemy with the plain one-swing attack.
var attack: Dictionary = {}
var attack_index := 0
var combo_left := 0
var ring_k := 1.0
const BAR_WIDTH := 1.3
const BAR_PIXELS := 130
const BAR_ROWS := 10
var weapon_base_marker: Marker3D  # on the hand bone when the model has one
var weapon_tip_marker: Marker3D

func setup(data: Resource, practice: bool) -> void:
	definition = data
	training = practice
	hp = definition.health
	max_hp = definition.health
	collision_layer = 2
	collision_mask = 1
	add_to_group("test_enemies")
	strafe_dir = 1.0 if randf() < 0.5 else -1.0
	collider = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.5
	collider.shape = capsule
	add_child(collider)
	collider.position.y = 0.75
	var label_height := 1.92
	if MODEL_SCALE.has(definition.id):
		var size := float(MODEL_SCALE[definition.id])
		model = (KOBOLD_MODEL if is_kobold_model() else GOBLIN_MODEL).instantiate()
		model.scale = Vector3.ONE * size
		model.rotation.y = PI  # the model faces +Z; this body faces -Z after look_at
		add_child(model)
		torso = MeshInstance3D.new()  # invisible: kept so the shared tint and boss scaling still work
		add_child(torso)
		if is_statue():
			stone_look()
		elif LOOKS.has(definition.id):
			variant_look(LOOKS[definition.id])
		body_height = (1.0 if is_kobold_model() else 1.3) * size
		capsule.height = maxf(1.5, body_height)
		capsule.radius = 0.32 * sqrt(size)
		collider.position.y = capsule.height * 0.5
		label_height = (1.1 if is_kobold_model() else 1.45) * size + 0.25
		attach_weapon_markers()
	elif definition.id == "dummy":
		build_dummy()
	else:
		torso = Art.box(self, Vector3(0, 0.85, 0), Vector3(0.65, 0.72, 0.4), definition.color)
		Art.box(self, Vector3(0, 1.4, 0), Vector3(0.43, 0.4, 0.4), definition.color.lightened(0.15))
		for side in [-1, 1]:
			Art.box(self, Vector3(side * 0.18, 0.25, 0), Vector3(0.2, 0.5, 0.25), Color("172c3a"))
			Art.box(self, Vector3(side * 0.11, 1.45, -0.211), Vector3(0.075, 0.04, 0.02), Art.GOLD)
	weapon = Node3D.new()
	add_child(weapon)
	weapon.position = Vector3(-0.5, 1.1, 0)
	if is_boss():
		weapon.position = Vector3(-0.6, 1.3, 0)
		tip_length = 1.5
	if model == null and definition.id != "dummy":
		Art.box(weapon, Vector3(0, 0, -0.4), Vector3(0.08, 0.08, 0.85), Color("dadada"))
	title = Art.label(self, definition.display_name, Vector3(0, label_height, 0), 25)
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.visible = not is_statue() and definition.id != "dummy"  # a stone figure carries no name tag
	if is_boss():
		title.font = SystemStyle.font(SystemStyle.OXANIUM, 600)
		build_ring()
		build_boss_bar(label_height + 0.22)
	warning = Art.label(self, "!", Vector3(0, label_height + 0.38, 0), 75, Color("e5383b"))
	warning.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	warning.visible = false
	if definition.id == "centipede":
		body_height = 0.6
		for i in range(3):
			Art.box(self, Vector3(0, 0.3, (i + 1) * 0.35), Vector3(0.65, 0.35, 0.3), definition.color.darkened(i * 0.1))
	if definition.id in ["chieftain", "kasaka"]:
		torso.scale *= 1.3

## A training dummy: a wooden post with a cross-bar for arms, a straw head and a base.
func build_dummy() -> void:
	var wood := Color("5e4528")
	var straw := Color("9a7a38")
	torso = Art.box(self, Vector3(0, 0.8, 0), Vector3(0.28, 1.2, 0.28), wood)
	Art.box(self, Vector3(0, 1.1, 0), Vector3(1.0, 0.13, 0.13), wood)
	Art.box(self, Vector3(0, 0.07, 0), Vector3(0.7, 0.14, 0.7), wood.darkened(0.2))
	var bundle := Art.box(self, Vector3(0, 0.95, 0), Vector3(0.5, 0.45, 0.32), straw)
	bundle.material_override = Art.material(straw)
	var head := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	head.mesh = ball
	head.material_override = Art.material(straw)
	add_child(head)
	head.position = Vector3(0, 1.5, 0)
	body_height = 1.7

func is_chief() -> bool:
	return definition != null and definition.id == "goblin_chief"

func is_boss() -> bool:
	return definition != null and definition.boss

func is_kobold_model() -> bool:
	return definition != null and definition.id in KOBOLD_FAMILY

## Gate rank scaling: HP and damage x `mult` (GateRanks.multiplier). Call right after setup.
func apply_rank(mult: float) -> void:
	max_hp = definition.health * mult
	hp = max_hp
	dmg_mult = mult

## Damage of the blow being resolved (before blocking): the definition x the attack x the rank.
func attack_damage() -> float:
	return definition.damage * float(attack.get("dmg", 1.0)) * dmg_mult

## How far the blow in flight reaches (m): a slam covers its wide ring.
func attack_reach() -> float:
	var radius := float(attack.get("radius", 0.0))
	return radius if radius > 0.0 else definition.reach

func attack_kind() -> String:
	return String(attack.get("kind", "swing"))

## Picks the next blow: the rest of a combo, else the next one in the boss's list.
func choose_attack() -> void:
	if combo_left > 0:
		combo_left -= 1
		return
	var list := AttackPatterns.sequence(definition.id, AttackPatterns.phase_for(definition.id, hp, max_hp))
	if list.is_empty():
		attack = {}
		return
	attack = list[attack_index % list.size()]
	attack_index += 1
	combo_left = int(attack.get("hits", 1)) - 1

## Tints, flattens or lights every mesh of the model without touching the shared materials.
func variant_look(look: Dictionary) -> void:
	if look.has("light"):  # a gold glow around the black Sovereign so it reads in the dark warren
		var lamp := OmniLight3D.new()
		lamp.light_color = look["light"]
		lamp.light_energy = 1.6
		lamp.omni_range = QuestBudget.omni_range(4.0)
		lamp.shadow_enabled = false
		lamp.position = Vector3(0, 1.6, -0.9)
		lamp.name = "VariantLamp"
		add_child(lamp)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).ends_with("Eyes"):
			continue
		for i in range(mesh.get_surface_override_material_count()):
			var source := mesh.get_active_material(i)
			if not source is StandardMaterial3D:
				continue
			var m: StandardMaterial3D = source.duplicate()
			if look.has("tint"):
				m.albedo_color = m.albedo_color * (look["tint"] as Color)
			if look.has("flat"):
				m.albedo_texture = null
				m.albedo_color = look["flat"]
			if look.has("metal"):
				m.metallic = float(look["metal"])
				m.roughness = float(look.get("rough", 0.4))
			if look.has("glow"):
				m.emission_enabled = true
				m.emission = look["glow"]
				m.emission_energy_multiplier = float(look.get("glow_energy", 0.5))
			mesh.set_surface_override_material(i, m)
## The ground telegraph: a red ring at the heavy attack's reach, and a disc that grows to meet it.
func build_ring() -> void:
	var reach: float = definition.reach
	ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = reach - 0.12
	torus.outer_radius = reach
	ring.mesh = torus
	ring.scale = Vector3(1, 0.05, 1)
	ring.material_override = _red_material(0.95)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.03
	ring.visible = false
	add_child(ring)
	ring_fill = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = reach - 0.1
	disc.bottom_radius = reach - 0.1
	disc.height = 0.004
	ring_fill.mesh = disc
	ring_fill.material_override = _red_material(0.3)
	ring_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_fill.position.y = 0.02
	ring_fill.visible = false
	add_child(ring_fill)

func _red_material(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(SystemStyle.RED.r, 0.12, 0.1, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func ring_visible() -> bool:
	return ring != null and ring.visible

func ring_color() -> Color:
	return (ring.material_override as StandardMaterial3D).albedo_color

func show_ring(shown: bool) -> void:
	if ring == null:
		return
	ring_k = attack_reach() / definition.reach if shown else 1.0
	ring.scale = Vector3(ring_k, 0.05, ring_k)  # a slam draws the same ring, wider
	ring.visible = shown
	ring_fill.visible = shown
	ring_fill.scale = Vector3(0.02, 1, 0.02)

## The System HP bar over the boss: a 1 px light outline box with a red fill inside, one sprite redrawn on every hit.
func build_boss_bar(height: float) -> void:
	boss_bar = Node3D.new()
	boss_bar.position.y = height
	add_child(boss_bar)
	bar_fill = Sprite3D.new()
	bar_fill.pixel_size = BAR_WIDTH / BAR_PIXELS
	bar_fill.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar_fill.shaded = false
	bar_fill.double_sided = true
	bar_fill.transparent = true
	boss_bar.add_child(bar_fill)
	set_bar_ratio(1.0)

func set_bar_ratio(ratio: float) -> void:
	bar_ratio = clampf(ratio, 0.0, 1.0)
	if bar_fill == null:
		return
	var image := Image.create(BAR_PIXELS, BAR_ROWS, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0.45))
	var inner := roundi((BAR_PIXELS - 4) * bar_ratio)
	for x in range(2, 2 + inner):
		for y in range(2, BAR_ROWS - 2):
			image.set_pixel(x, y, SystemStyle.RED)
	for x in range(BAR_PIXELS):
		image.set_pixel(x, 0, SystemStyle.LINE)
		image.set_pixel(x, BAR_ROWS - 1, SystemStyle.LINE)
	for y in range(BAR_ROWS):
		image.set_pixel(0, y, SystemStyle.LINE)
		image.set_pixel(BAR_PIXELS - 1, y, SystemStyle.LINE)
	bar_fill.texture = ImageTexture.create_from_image(image)

func boss_bar_fill() -> float:
	return bar_ratio

## The temple's stone figures reuse the goblin model with a grey stone material.
func is_statue() -> bool:
	return definition != null and definition.id == "statue"

func stone_look() -> void:
	var stone: BaseMaterial3D = STONE_MATERIAL.duplicate()
	stone.albedo_color = Color(0.55, 0.57, 0.62)
	stone.uv1_scale = Vector3.ONE * 1.5
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = stone

## Moves toward the target. With wants_attack false (no token yet, or not ready) it circles the
## player at about 3 m instead of closing in, as GDD 2.2 orders: Approach, Circle, Wind-up.
func approach(target: Vector3, delta: float, wants_attack: bool = true) -> void:
	var to_target := target - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance > 0.05:
		look_at(global_position + to_target, Vector3.UP)
	var move := Vector3.ZERO
	# The chief fights close (a seated player's arm must reach it): it closes to 1.2 m and backs off only to 1.8 m.
	var circle := CHIEF_CIRCLE if is_boss() else Rules.CIRCLE_DISTANCE
	if wants_attack or distance > circle + 0.6:
		var stop_at := minf(definition.reach - 0.25, 2.0) if wants_attack else circle
		if distance > stop_at:
			move = to_target.normalized() * definition.speed
	elif distance > 0.05:
		var tangent := to_target.normalized().cross(Vector3.UP) * strafe_dir
		var radial := to_target.normalized() * (distance - circle)
		move = (tangent * 0.55 + radial).limit_length(1.0) * definition.speed * 0.55
	velocity = move
	velocity.y = -1.0
	move_and_slide()
	if not wants_attack and get_slide_collision_count() > 0:
		strafe_dir = -strafe_dir  # bumped into a wall or another enemy: circle the other way
	weapon.rotation.x = lerpf(weapon.rotation.x, 0.0, delta * 8.0)
	if model != null:
		anim_lock = maxf(0.0, anim_lock - delta)
		if anim_lock <= 0.0:
			play_model(&"walk" if Vector2(velocity.x, velocity.z).length() > 0.1 else &"idle")

## The wind-up animation is authored at 0.8 s (WINDUP_CLIP); faster or slower wind-ups play it
## at a matching speed so the raised weapon always comes down on the impact.
const WINDUP_CLIP := 0.8

func play_model(anim: StringName, lock: float = 0.0, speed: float = 1.0) -> void:
	if model == null or (anim == model_anim and lock <= 0.0):
		return
	model_anim = anim
	anim_lock = lock
	model.play(anim, 0.08 if lock > 0.0 else 0.2, speed)

func begin_attack(now: float, speed: float, id: int, target: Vector3) -> void:
	state = "windup"
	windup_start = now
	choose_attack()
	var base_windup: float = float(attack.get("windup", definition.windup))
	impact_at = now + minf(base_windup, Rules.windup_time(base_windup, hp, max_hp, definition.boss)) / speed
	attack_id = id
	attempts.clear()
	parried = false
	attack_origin = global_position
	attack_direction = (target - global_position).normalized()
	warning.visible = training  # the countdown is a practice aid; in gates the red glow and sound warn
	torso.material_override = Art.material(Color("e5383b"))
	show_ring(is_boss())
	swung = false
	play_model(&"windup", 99.0, WINDUP_CLIP / maxf(0.05, impact_at - now - 0.2))

func animate_windup(now: float) -> void:
	var progress := clampf((now - windup_start) / (impact_at - windup_start), 0.0, 1.0)
	weapon.rotation.x = -0.9 * sin(progress * PI)
	if ring_visible():
		ring_fill.scale = Vector3(maxf(0.02, progress) * ring_k, 1, maxf(0.02, progress) * ring_k)
	# Start the swing a little before impact so the club comes down as the hit lands.
	if model != null and not swung and now >= impact_at - 0.2:
		swung = true
		play_model(&"attack", 0.6)
	warning.text = "!  %.2f" % maxf(0.0, impact_at - now)

func recover(now: float, stun: bool = false) -> void:
	state = "recover"
	ready_at = now + (definition.stun_time if stun else (float(attack.get("gap", 0.3)) if combo_left > 0 else Rules.RECOVER_TIME))
	if stun:
		combo_left = 0  # a parry breaks the combo
		stunned_until = now + definition.stun_time
	warning.visible = false
	show_ring(false)
	torso.material_override = Art.material(definition.color)
	if stun:
		play_model(&"hit", 0.5)  # a parry staggers it
	elif not swung:
		play_model(&"attack", 0.5)

## Short stagger after a heavy blow: cancels a wind-up, which gives its attack token back.
func stagger(now: float) -> void:
	state = "recover"
	stagger_until = now + Rules.STAGGER_TIME
	ready_at = maxf(ready_at, now + Rules.STAGGER_TIME)
	warning.visible = false
	show_ring(false)
	torso.material_override = Art.material(definition.color)
	play_model(&"hit", Rules.STAGGER_TIME)

func is_stunned(now: float) -> bool:
	return now < stunned_until

## Applies a hit of `raw` damage (before armor). Armor is 0 while stunned by a parry, and an allied
## shadow never wears its source's armor (armor only protects a hostile Warden).
## Returns {dealt, killed, staggered}.
func receive_hit(raw: float, now: float) -> Dictionary:
	var result := {"dealt": 0, "killed": false, "staggered": false}
	if training or state == "dying":
		return result
	var armor: float = 0.0 if (ally or is_stunned(now)) else definition.armor
	var dealt := maxi(0, roundi(raw - armor))
	hp = maxf(0.0, hp - dealt)
	result.dealt = dealt
	result.killed = hp <= 0.0
	if is_boss():
		set_bar_ratio(hp / max_hp)
	else:
		title.text = "%s / %d HP" % [definition.display_name, ceili(hp)]
	if not result.killed:
		if Rules.staggers(dealt, max_hp, definition.boss):
			stagger(now)
			result.staggered = true
		elif state != "windup":
			play_model(&"hit", 0.35)
	return result

## Death: stop colliding and attacking, play the death animation, and remove the body after
## BODY_STAYS seconds (GDD 2.2; a full ragdoll can replace the animation later).
func die() -> void:
	state = "dying"
	velocity = Vector3.ZERO
	warning.visible = false
	title.visible = false
	show_ring(false)
	if boss_bar: boss_bar.visible = false
	collision_layer = 0
	collision_mask = 1
	if model != null:
		play_model(&"death", 99.0)
	else:
		rotation.x = -PI / 2.0
		position.y += 0.3
	get_tree().create_timer(Rules.BODY_STAYS).timeout.connect(queue_free)

## Puts markers at the ends of the model's club or spear, riding on the right-hand bone.
func attach_weapon_markers() -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.find_bone(HAND_BONE) < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "WeaponHand"
	attachment.bone_name = HAND_BONE
	skeleton.add_child(attachment)
	var ends: Array = MODEL_WEAPON["kobold" if is_kobold_model() else "goblin"]
	weapon_base_marker = Marker3D.new()
	weapon_base_marker.name = "WeaponBase"
	weapon_base_marker.position = ends[0]
	attachment.add_child(weapon_base_marker)
	weapon_tip_marker = Marker3D.new()
	weapon_tip_marker.name = "WeaponTip"
	weapon_tip_marker.position = ends[1]
	attachment.add_child(weapon_tip_marker)

## The far end of the enemy's weapon.
func blade_tip() -> Vector3:
	if is_instance_valid(weapon_tip_marker):
		return weapon_tip_marker.global_position
	return weapon.to_global(Vector3(0, 0, -tip_length))

## The hand end of the enemy's weapon.
func blade_base() -> Vector3:
	if is_instance_valid(weapon_base_marker):
		return weapon_base_marker.global_position
	return weapon.global_position

## The body as a capsule for VR blade hits: [from, to, radius] in world space.
func hit_capsule() -> Array:
	if definition.id == "centipede":
		return [to_global(Vector3(0, 0.3, -0.2)), to_global(Vector3(0, 0.3, 1.1)), 0.33]
	var radius: float = minf((collider.shape as CapsuleShape3D).radius, body_height * 0.5)
	var up := global_basis.y.normalized()
	return [global_position + up * radius, global_position + up * maxf(radius, body_height - radius), radius]

## --- Ally mode: a shadow of an extracted enemy (ShadowArmy) ---------------------------------
const SHADOW_BODY := Color("1A0F2E")
const SHADOW_GLOW := Color("7F5BFF")
## Seconds from raising the weapon to the blow, and between blows.
const ALLY_WINDUP := 0.4
const ALLY_GAP := 1.3
var ally := false
var ally_ready_at := 0.0
## Seconds after appearing during which it is never snapped back to the player (a fresh shadow walks over from where its boss fell).
var ally_grace := 3.0

## The same model as the source enemy in black and dark violet, with glowing violet eyes. It never
## takes a hit (layer 0), is not in the enemy list or the test_enemies group, and shows no name tag.
func setup_ally(data: Resource) -> void:
	setup(data, false)
	ally = true
	remove_from_group("test_enemies")
	collision_layer = 0
	collision_mask = 1
	title.visible = false
	warning.visible = false
	if boss_bar != null: boss_bar.visible = false
	# a shadow keeps no light of its source (no gold glow, no extra lights on the Quest)
	for lamp: Node in find_children("*", "OmniLight3D", true, false):
		lamp.queue_free()
	shadow_look()

func shadow_look() -> void:
	if model == null:
		if torso != null and torso.mesh != null:
			torso.material_override = Art.material(SHADOW_BODY)
		return
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var eyes := String(mesh.name).ends_with("Eyes")
		for i in range(maxi(1, mesh.get_surface_override_material_count())):
			var m := StandardMaterial3D.new()
			m.albedo_color = SHADOW_GLOW if eyes else SHADOW_BODY
			m.emission_enabled = true
			m.emission = SHADOW_GLOW
			m.emission_energy_multiplier = 3.0 if eyes else 0.12
			if not eyes:
				m.metallic = 0.2
				m.roughness = 0.7
			mesh.set_surface_override_material(i, m)

## One frame as an ally: strike `target` when in reach (else chase it), otherwise go to `anchor`.
## Returns {"target": enemy, "damage": float} on the frame a blow lands, else {}. The damage is
## half the source's base (the rank multiplier does not apply to a shadow).
func ally_step(delta: float, clock: float, anchor: Vector3, target: Node3D) -> Dictionary:
	var result := {}
	ally_grace = maxf(0.0, ally_grace - delta)
	var speed := maxf(definition.speed * 1.5, 3.0)
	var goal := global_position
	var live: bool = target != null and is_instance_valid(target) and target.get("state") != "dying"
	if state == "windup":
		if live: _face(target.global_position)
		if clock >= impact_at:
			state = "approach"
			ally_ready_at = clock + ALLY_GAP
			if live and flat_to(target.global_position) <= definition.reach + 0.4:
				result = {"target": target, "damage": definition.damage * 0.5}
		elif model != null and not swung and clock >= impact_at - 0.2:
			swung = true
			play_model(&"attack", 0.6)
	elif live:
		var stop_at := minf(definition.reach, 1.6) * 0.8
		if flat_to(target.global_position) > stop_at:
			goal = target.global_position
		else:
			_face(target.global_position)
			if clock >= ally_ready_at:
				state = "windup"
				swung = false
				impact_at = clock + ALLY_WINDUP
				play_model(&"windup", 99.0, WINDUP_CLIP / ALLY_WINDUP)
	elif flat_to(anchor) > 0.35:
		goal = anchor
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if state != "windup" and to_goal.length() > 0.05:
		_face(goal)
		velocity = to_goal.normalized() * minf(speed, to_goal.length() / maxf(delta, 0.001))
	else:
		velocity = Vector3.ZERO
	velocity.y = 0.0  # the gate floor is flat: a downward push would stop move_and_collide dead
	move_and_collide(velocity * delta)  # by the given delta, so the army moves the same however it is stepped
	if model != null and state != "windup":
		anim_lock = maxf(0.0, anim_lock - delta)
		if anim_lock <= 0.0:
			play_model(&"walk" if Vector2(velocity.x, velocity.z).length() > 0.1 else &"idle")
	return result

func flat_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()

func _face(point: Vector3) -> void:
	var flat := point - global_position
	flat.y = 0.0
	if flat.length() > 0.05:
		look_at(global_position + flat, Vector3.UP)
