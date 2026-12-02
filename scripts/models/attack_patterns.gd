class_name AttackPatterns
extends RefCounted
## What each enemy's attack cycle is. A boss goes round its list (the Gate Sovereign has a second
## list below half HP); an enemy that is not listed keeps the plain one-swing attack. Each attack:
##   kind     heavy / thrust / combo / swing / slam / orb
##   windup   seconds from the red glow to the impact
##   dmg      x the enemy's damage
##   radius   the ground ring and the reach of the blow, 0 = the enemy's own reach
##   hits     blows in a row (combo), `gap` seconds between them
##   orbs     projectiles (orb kind), `speed` m/s and `gap` s between them
##   parry    a raised dagger or a parry answers it; dodge: leaning or stepping away does too
## Bosses close to 1.2 m first (seated players), so every melee radius covers that.

const ORB_HIT_RADIUS := 0.2
const SLAM_RADIUS := 2.2

const HEAVY := {"kind": "heavy", "windup": 0.9, "dmg": 1.0, "radius": 0.0, "hits": 1, "parry": true, "dodge": true}

const PATTERNS := {
	"goblin_chief": [HEAVY],
	"kobold_warlord": [
		{"kind": "thrust", "windup": 0.8, "dmg": 1.0, "radius": 0.0, "hits": 1, "parry": true, "dodge": true},
		{"kind": "combo", "windup": 0.5, "dmg": 0.5, "radius": 0.0, "hits": 3, "gap": 0.3, "parry": true, "dodge": true},
	],
	"hobgoblin_captain": [
		{"kind": "swing", "windup": 0.8, "dmg": 0.6, "radius": 0.0, "hits": 1, "parry": true, "dodge": true},
		{"kind": "slam", "windup": 1.2, "dmg": 1.2, "radius": SLAM_RADIUS, "hits": 1, "parry": true, "dodge": false},
	],
	"shaman_elder": [
		{"kind": "orb", "windup": 1.0, "dmg": 0.8, "radius": 0.0, "hits": 1, "orbs": 3, "speed": 2.2, "gap": 0.5, "parry": true, "dodge": true},
	],
	"iron_warden": [
		{"kind": "heavy", "windup": 1.0, "dmg": 1.0, "radius": 0.0, "hits": 1, "parry": true, "dodge": true},
		{"kind": "swing", "windup": 0.7, "dmg": 0.6, "radius": 0.0, "hits": 1, "parry": true, "dodge": true},
	],
	"kobold_shaman": [
		{"kind": "orb", "windup": 1.1, "dmg": 1.0, "radius": 0.0, "hits": 1, "orbs": 1, "speed": 2.0, "gap": 0.0, "parry": true, "dodge": true},
	],
}
## The Gate Sovereign mixes the slam and orbs; below half HP the slams come quicker and the orbs in threes.
const SOVEREIGN_ONE := [
	{"kind": "slam", "windup": 1.1, "dmg": 1.0, "radius": SLAM_RADIUS, "hits": 1, "parry": true, "dodge": false},
	{"kind": "orb", "windup": 1.0, "dmg": 0.7, "radius": 0.0, "hits": 1, "orbs": 1, "speed": 2.4, "gap": 0.0, "parry": true, "dodge": true},
]
const SOVEREIGN_TWO := [
	{"kind": "slam", "windup": 0.9, "dmg": 1.2, "radius": SLAM_RADIUS, "hits": 1, "parry": true, "dodge": false},
	{"kind": "orb", "windup": 0.9, "dmg": 0.7, "radius": 0.0, "hits": 1, "orbs": 3, "speed": 2.4, "gap": 0.45, "parry": true, "dodge": true},
	{"kind": "slam", "windup": 0.8, "dmg": 1.2, "radius": SLAM_RADIUS, "hits": 1, "parry": true, "dodge": false},
	{"kind": "orb", "windup": 0.8, "dmg": 0.7, "radius": 0.0, "hits": 1, "orbs": 3, "speed": 2.6, "gap": 0.35, "parry": true, "dodge": true},
]


## The attack list for an enemy; phase 2 is the Gate Sovereign below half HP.
static func sequence(enemy_id: String, phase := 1) -> Array:
	if enemy_id == "gate_sovereign":
		return SOVEREIGN_TWO if phase >= 2 else SOVEREIGN_ONE
	return PATTERNS.get(enemy_id, [])


static func phase_for(enemy_id: String, hp: float, max_hp: float) -> int:
	return 2 if enemy_id == "gate_sovereign" and hp <= max_hp * 0.5 else 1
