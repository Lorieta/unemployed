extends CharacterBody3D

## Chibi adventurer with a procedural walk cycle and five hand-built weapons.
##
## Movement stays readable without an imported rig: limbs are pivoting mesh
## groups. Every weapon carries a whole-body profile that reshapes the idle
## stance, stride, hip/knee drive, torso lean and cape motion, so switching from
## a greatsword to a bow or a floating relic changes the character's movement,
## not only the thing in its hand. The HUD owns the assignable skill bar; attacks
## and skills both run through this node so cooldowns, animation and damage agree.

signal weapon_changed(weapon_id: String)
signal offhand_changed(offhand_id: String)
signal attack_started(weapon_id: String)
signal attack_finished(weapon_id: String)
signal combo_finisher(weapon_id: String)
signal skill_started(skill_id: String)
signal skill_finished(skill_id: String)
signal enemy_hit(target: Node, amount: float)
signal interaction_changed(prompt: String)

@export_group("Movement")
@export var walk_speed := 2.8
@export var run_speed := 4.8
@export var acceleration := 20.0
@export var turn_speed := 12.0
@export var gravity := 24.0

@export_group("Animation")
## World units travelled per full two-step walk cycle.
@export var stride_length := 1.35
@export var hip_swing := 0.56
@export var knee_bend := 0.88
@export var arm_swing := 0.62
## How much the toe lifts on the forward step and drops on the push-off.
@export var foot_roll := 0.07
## Extra ground clearance while the foot rolls, so toes never clip.
@export var foot_clearance := 0.011

@export_group("Combat")
@export var interaction_range := 2.6

## The dungeon floors run far below y = 0, so the fall rescue must stand down
## while the hero is inside. The dungeon manager flips this on entry and exit.
@export var allow_fall_rescue := true

const PROJECTILE := preload("res://scenes/player/weapons/projectile.gd")
const SHOCKWAVE := preload("res://scenes/player/weapons/shockwave.gd")
const SKILL_LIBRARY := preload("res://scenes/hud/skill_library.gd")
const OFFHAND_LIBRARY := preload("res://scenes/player/offhands/offhand_library.gd")
const ILLUSION_CLONE := preload("res://scenes/player/illusions/illusion_clone.gd")

## Character-space blade directions. Sword, dagger and staff are no longer posed
## in hand space: their grip is solved against the hero's own yaw, so the blade
## keeps a readable direction while the shoulder, elbow and torso swing beneath
## it. `carry` is the resting direction of the weapon's own +Y axis; the attack
## keys sweep that direction through the strike. The bow keeps its existing
## string simulation and the kitsune keeps its hover motion.
const GRIP_PROFILES := {
	"sword": {
		"roll": 0.34,
		# The blade lies up and back over the right shoulder: a resting knight
		# rather than a candle held in front of the eyes. Because the camera
		# sits front-right, a blade arcing over the crown reads as crossing the
		# face; laying it along the shoulder keeps the silhouette clear.
		"carry": Vector3(0.30, 0.55, 0.78),
		# A charging knight keeps the same shoulder carry, tipped a little
		# further back so the run never looks like a fencing lunge.
		"run": Vector3(0.34, 0.50, 0.80),
		"attack": [
			[0.0, Vector3(0.30, 0.55, 0.78)],
			[0.18, Vector3(0.92, 0.32, 0.20)],
			[0.34, Vector3(0.55, 0.18, -0.82)],
			[0.50, Vector3(-0.86, 0.08, -0.48)],
			[0.72, Vector3(-0.20, 0.58, -0.38)],
			[1.0, Vector3(0.30, 0.55, 0.78)],
		],
	},
	"dagger": {
		"roll": 0.55,
		# A low assassin guard: the knife points forward and down so the short
		# blade stays clear of the legs and the ground. Every attack key also
		# points forward, so the blade never spins end-over-end in the fist
		# between stabs.
		"carry": Vector3(0.18, -0.46, -0.87),
		"run": Vector3(0.26, -0.30, -0.92),
		"attack": [
			[0.0, Vector3(0.25, -0.34, -0.90)],
			[0.12, Vector3(0.16, -0.08, -0.98)],
			[0.24, Vector3(0.05, 0.06, -0.99)],
			[0.40, Vector3(0.20, -0.18, -0.96)],
			[0.58, Vector3(0.00, 0.10, -0.99)],
			[0.76, Vector3(0.18, -0.28, -0.94)],
			[1.0, Vector3(0.25, -0.34, -0.90)],
		],
	},
	"staff": {
		"roll": 0.0,
		# Planted just right of the centreline and held out in front of the
		# robe, so the shaft reads instead of sinking into the cloth. The tall
		# full-scale staff carries its crystal above the hat brim and clear of
		# the face.
		"carry": Vector3(0.06, 0.99, -0.12),
		"run": Vector3(0.04, 0.98, -0.18),
		"attack": [
			# Ranged cast: gather, present the staff and orb forward, release.
			[0.0, Vector3(0.06, 0.99, -0.12)],
			[0.22, Vector3(0.06, 0.86, 0.48)],
			[0.44, Vector3(0.04, 0.72, -0.68)],
			[0.58, Vector3(0.02, 0.62, -0.78)],
			[0.78, Vector3(0.04, 0.86, -0.50)],
			[1.0, Vector3(0.06, 0.99, -0.12)],
		],
	},
}

## Per-combo blade arcs. The first press opens with a clean horizontal cut,
## the second answers from the other quarter and the finisher falls from
## overhead; the dagger cycles through reverse-grip stabs, a rising slash, a
## wide backhand and a double lunge. Keeping these beside `GRIP_PROFILES` lets
## the weapon's direction and the arm pose change together.
const COMBO_GRIP_ATTACK := {
	"sword": [
		[
			[0.0, Vector3(0.30, 0.55, 0.78)],
			[0.16, Vector3(0.92, 0.32, 0.20)],
			[0.34, Vector3(0.55, 0.18, -0.82)],
			[0.50, Vector3(-0.86, 0.08, -0.48)],
			[0.72, Vector3(-0.20, 0.58, -0.38)],
			[1.0, Vector3(0.30, 0.55, 0.78)],
		],
		[
			[0.0, Vector3(0.30, 0.55, 0.78)],
			[0.16, Vector3(-0.46, -0.68, -0.56)],
			[0.34, Vector3(0.12, 0.22, -0.96)],
			[0.50, Vector3(0.78, 0.62, -0.14)],
			[0.74, Vector3(0.30, 0.78, -0.28)],
			[1.0, Vector3(0.30, 0.55, 0.78)],
		],
		[
			[0.0, Vector3(0.30, 0.55, 0.78)],
			[0.20, Vector3(0.16, 0.92, 0.36)],
			[0.40, Vector3(0.10, 0.82, 0.56)],
			[0.56, Vector3(0.08, -0.76, -0.64)],
			[0.76, Vector3(0.28, -0.24, -0.93)],
			[1.0, Vector3(0.30, 0.55, 0.78)],
		],
	],
	"dagger": [
		[
			[0.0, Vector3(0.25, -0.34, -0.90)],
			[0.12, Vector3(0.14, -0.06, -0.99)],
			[0.24, Vector3(0.04, 0.08, -0.99)],
			[0.40, Vector3(0.22, -0.16, -0.96)],
			[0.58, Vector3(-0.02, 0.12, -0.99)],
			[0.76, Vector3(0.18, -0.30, -0.94)],
			[1.0, Vector3(0.25, -0.34, -0.90)],
		],
		[
			[0.0, Vector3(0.25, -0.34, -0.90)],
			[0.12, Vector3(0.22, -0.55, -0.80)],
			[0.24, Vector3(0.10, 0.20, -0.97)],
			[0.40, Vector3(0.16, 0.62, -0.77)],
			[0.58, Vector3(0.02, 0.30, -0.95)],
			[0.78, Vector3(0.20, -0.20, -0.96)],
			[1.0, Vector3(0.25, -0.34, -0.90)],
		],
		[
			[0.0, Vector3(0.25, -0.34, -0.90)],
			[0.12, Vector3(0.85, -0.10, -0.52)],
			[0.24, Vector3(-0.78, 0.05, -0.62)],
			[0.42, Vector3(-0.30, -0.35, -0.89)],
			[0.58, Vector3(0.80, 0.10, -0.59)],
			[0.78, Vector3(0.22, -0.30, -0.93)],
			[1.0, Vector3(0.25, -0.34, -0.90)],
		],
		[
			[0.0, Vector3(0.25, -0.34, -0.90)],
			[0.12, Vector3(0.16, -0.08, -0.98)],
			[0.24, Vector3(0.04, 0.06, -0.99)],
			[0.40, Vector3(0.20, -0.16, -0.96)],
			[0.58, Vector3(-0.02, 0.10, -0.99)],
			[0.70, Vector3(0.26, -0.24, -0.93)],
			[0.82, Vector3(0.02, -0.10, -0.99)],
			[1.0, Vector3(0.25, -0.34, -0.90)],
		],
	],
}

## Where each prop is actually held, in the prop's own space. Sword and dagger
## originate at the pommel, so their grip sits above the origin; the staff's
## wrap is at its base. Anchoring the mesh by this point is what keeps the hilt
## inside the fist instead of hanging a hand's width below it.
const GRIP_POINTS := {
	"sword": Vector3(0.0, 0.075, 0.0),
	"dagger": Vector3(0.0, 0.065, 0.0),
	# The staff is gripped at mid-shaft: the butt lands beside the boot while the
	# taller crystal clears the hat. Full scale keeps the crystal above the face
	# instead of planting it across the eyes.
	"staff": Vector3(0.0, 0.50, 0.0),
	"bow": Vector3(0.0, 0.040, 0.0),
	"kitsune": Vector3.ZERO,
}

## Height along the staff, in the prop's own space, where the support hand
## closes on the shaft. It sits a palm above the main grip, which puts the left
## hand at chest height during the two-handed carry.
const STAFF_SUPPORT_Y := 0.80

## Hand targets for the two-bone arm solver, in upper-body space (shoulder is
## at y = 0.39, forward is -Z). Authoring the hand rather than the shoulder
## angle is what lets the weapon arm reach a sensible place while the elbow
## stays under it, and it keeps the fist on the prop through every gait.
const ARM_TARGETS := {
	"sword": {
		"main": "right",
		# Right fist up beside the shoulder, holding the blade in a shoulder
		# carry. The off hand hangs at the left hip: with the shield stowed a
		# guard fist floating in front of the chest read as holding air.
		"idle": {"main": Vector3(0.24, 0.45, -0.08), "support": Vector3(-0.23, 0.04, -0.10)},
		"walk": {"main": Vector3(0.24, 0.44, -0.07), "support": Vector3(-0.23, 0.05, -0.11)},
		"run": {"main": Vector3(0.25, 0.42, -0.02), "support": Vector3(-0.24, 0.10, -0.03)},
		"main_pole": Vector3(0.90, -0.80, 0.15),
		"support_pole": Vector3(-0.70, -1.0, 0.15),
	},
	"dagger": {
		"main": "right",
		# Knife low at the right ribs, blade angled forward and down. The off
		# hand rests in a low ready at the opposite hip instead of hanging in
		# the middle of the chest.
		"idle": {"main": Vector3(0.215, 0.205, -0.21), "support": Vector3(-0.19, 0.17, -0.23)},
		"walk": {"main": Vector3(0.215, 0.195, -0.22), "support": Vector3(-0.19, 0.17, -0.23)},
		"run": {"main": Vector3(0.23, 0.23, -0.11), "support": Vector3(-0.21, 0.18, -0.19)},
		"main_pole": Vector3(0.60, -1.0, 0.15),
		"support_pole": Vector3(-0.60, -1.0, 0.20),
	},
	"staff": {
		"main": "right",
		# Both hands on the shaft: the right hand at the waist, the left hand
		# higher up, solved onto the live shaft in `_animate_weapon` so it
		# tracks the staff exactly through every gait.
		"idle": {"main": Vector3(0.13, 0.08, -0.20), "support": Vector3(0.15, 0.38, -0.24)},
		"walk": {"main": Vector3(0.13, 0.16, -0.19), "support": Vector3(0.15, 0.46, -0.23)},
		"run": {"main": Vector3(0.14, 0.24, -0.14), "support": Vector3(0.16, 0.54, -0.18)},
		"main_pole": Vector3(0.70, -1.0, 0.10),
		"support_pole": Vector3(-0.70, -1.0, 0.25),
	},
	"bow": {
		"main": "left",
		# Bow carried out at the left hip, canted so both limbs clear the legs
		# and the ground; `_animate_bow` squares it up into BOW_AIM_HAND as the
		# shot is drawn. The right hand swings freely until it finds the string.
		"idle": {"main": Vector3(-0.415, 0.155, -0.15), "support": Vector3(0.205, 0.10, -0.15)},
		"walk": {"main": Vector3(-0.410, 0.175, -0.16), "support": Vector3(0.21, 0.11, -0.16)},
		"run": {"main": Vector3(-0.425, 0.20, -0.075), "support": Vector3(0.21, 0.16, -0.09)},
		"main_pole": Vector3(-0.85, -0.75, 0.15),
		"support_pole": Vector3(0.70, -1.0, 0.20),
		"draw_pole": Vector3(0.85, 0.10, 0.50),
	},
	"kitsune": {
		"main": "left",
		# Left palm is presented beneath the floating relic; the free hand
		# traces lazy foxfire at the other side instead of mirroring it.
		"idle": {"main": Vector3(-0.225, 0.235, -0.285), "support": Vector3(0.205, 0.20, -0.22)},
		"walk": {"main": Vector3(-0.23, 0.24, -0.275), "support": Vector3(0.205, 0.21, -0.22)},
		"run": {"main": Vector3(-0.24, 0.26, -0.20), "support": Vector3(0.215, 0.23, -0.16)},
		"main_pole": Vector3(-0.65, -1.0, 0.15),
		"support_pole": Vector3(0.65, -1.0, 0.15),
	},
}

## Bow hand at full draw, and where the drawing hand rests between shots. The
## bow is placed by the left hand; the right hand is then solved onto the live
## string nock, so the fingers stay on the string through the whole draw.
const BOW_AIM_HAND := Vector3(0.02, 0.30, -0.40)
const BOW_SKY_HAND := Vector3(0.04, 0.52, -0.34)
const BOW_DRAW_REST := Vector3(0.15, 0.07, -0.15)

## Authored fist paths for the melee swings, in upper-body space. The strike used
## to live only in shoulder eulers, which is why the blade could stall behind the
## body or vanish from a three-quarter view: the hand never actually travelled.
## These key the hand itself, so every cut sweeps through a real arc and the
## blade follows. `support` keeps the shield arm out of that arc; the finisher
## pulls it down and behind instead of letting the board eat the blade.
const ATTACK_HANDS := {
	"sword": [
		{
			# Opener: coil high on the right, then carve across the front.
			"main": [
				[0.0, Vector3(0.24, 0.45, -0.08)],
				[0.22, Vector3(0.42, 0.50, 0.03)],
				[0.34, Vector3(0.40, 0.42, -0.24)],
				[0.46, Vector3(0.10, 0.34, -0.35)],
				[0.58, Vector3(-0.15, 0.28, -0.20)],
				[0.76, Vector3(0.04, 0.32, -0.22)],
				[1.0, Vector3(0.24, 0.45, -0.08)],
			],
			"support": [
				[0.0, Vector3(-0.23, 0.04, -0.10)],
				[0.24, Vector3(-0.27, 0.15, 0.02)],
				[0.52, Vector3(-0.25, 0.12, 0.08)],
				[0.80, Vector3(-0.18, 0.16, -0.10)],
				[1.0, Vector3(-0.23, 0.04, -0.10)],
			],
		},
		{
			# Backhand: coil low over the lead knee, rip up through the centre.
			"main": [
				[0.0, Vector3(0.24, 0.45, -0.08)],
				[0.22, Vector3(0.34, 0.18, -0.24)],
				[0.40, Vector3(0.28, 0.26, -0.36)],
				[0.58, Vector3(0.02, 0.50, -0.24)],
				[0.74, Vector3(0.14, 0.56, -0.10)],
				[1.0, Vector3(0.24, 0.45, -0.08)],
			],
			"support": [
				[0.0, Vector3(-0.23, 0.04, -0.10)],
				[0.22, Vector3(-0.24, 0.30, 0.04)],
				[0.50, Vector3(-0.28, 0.15, 0.08)],
				[0.78, Vector3(-0.18, 0.20, -0.13)],
				[1.0, Vector3(-0.23, 0.04, -0.10)],
			],
		},
		{
			# Finisher: hoist over the crown, then cleave straight down.
			"main": [
				[0.0, Vector3(0.24, 0.45, -0.08)],
				[0.20, Vector3(0.22, 0.60, 0.02)],
				[0.40, Vector3(0.16, 0.64, 0.05)],
				[0.58, Vector3(0.11, 0.16, -0.35)],
				[0.76, Vector3(0.16, 0.08, -0.30)],
				[1.0, Vector3(0.24, 0.45, -0.08)],
			],
			"support": [
				[0.0, Vector3(-0.23, 0.04, -0.10)],
				[0.22, Vector3(-0.26, 0.22, 0.05)],
				[0.44, Vector3(-0.28, 0.23, 0.06)],
				[0.62, Vector3(-0.23, 0.12, 0.01)],
				[0.82, Vector3(-0.18, 0.18, -0.12)],
				[1.0, Vector3(-0.23, 0.04, -0.10)],
			],
		},
	],
	"dagger": [
		{
			# Reverse-grip double stab: short, fast, straight down the line.
			"main": [
				[0.0, Vector3(0.24, 0.20, -0.22)],
				[0.12, Vector3(0.30, 0.26, -0.16)],
				[0.24, Vector3(0.04, 0.32, -0.38)],
				[0.40, Vector3(0.24, 0.28, -0.18)],
				[0.58, Vector3(0.00, 0.34, -0.37)],
				[0.78, Vector3(0.16, 0.30, -0.22)],
				[1.0, Vector3(0.24, 0.20, -0.22)],
			],
			"support": [
				[0.0, Vector3(-0.20, 0.09, -0.22)],
				[0.24, Vector3(-0.24, 0.24, -0.26)],
				[0.58, Vector3(-0.23, 0.20, -0.24)],
				[0.82, Vector3(-0.18, 0.22, -0.22)],
				[1.0, Vector3(-0.20, 0.09, -0.22)],
			],
		},
		{
			# Rising slash: plunge low, then rip upward across the face.
			"main": [
				[0.0, Vector3(0.24, 0.20, -0.22)],
				[0.14, Vector3(0.24, 0.10, -0.22)],
				[0.26, Vector3(0.12, 0.16, -0.36)],
				[0.42, Vector3(0.10, 0.38, -0.30)],
				[0.60, Vector3(0.06, 0.56, -0.16)],
				[0.80, Vector3(0.16, 0.40, -0.14)],
				[1.0, Vector3(0.24, 0.20, -0.22)],
			],
			"support": [
				[0.0, Vector3(-0.20, 0.09, -0.22)],
				[0.16, Vector3(-0.21, 0.10, -0.17)],
				[0.34, Vector3(-0.28, 0.07, 0.01)],
				[0.62, Vector3(-0.26, 0.26, -0.06)],
				[0.84, Vector3(-0.18, 0.22, -0.20)],
				[1.0, Vector3(-0.20, 0.09, -0.22)],
			],
		},
		{
			# Wide backhand: whip the blade across, hips leading the turn.
			"main": [
				[0.0, Vector3(0.24, 0.20, -0.22)],
				[0.12, Vector3(0.36, 0.30, -0.10)],
				[0.24, Vector3(0.30, 0.34, -0.32)],
				[0.42, Vector3(-0.14, 0.30, -0.27)],
				[0.58, Vector3(0.32, 0.32, -0.16)],
				[0.80, Vector3(0.16, 0.30, -0.22)],
				[1.0, Vector3(0.24, 0.20, -0.22)],
			],
			"support": [
				[0.0, Vector3(-0.20, 0.09, -0.22)],
				[0.12, Vector3(-0.12, 0.26, -0.30)],
				[0.42, Vector3(-0.21, 0.22, -0.24)],
				[0.60, Vector3(-0.12, 0.30, -0.26)],
				[0.82, Vector3(-0.18, 0.24, -0.14)],
				[1.0, Vector3(-0.20, 0.09, -0.22)],
			],
		},
		{
			# Flurry: three tight stabs while the off hand stays in guard.
			"main": [
				[0.0, Vector3(0.24, 0.20, -0.22)],
				[0.12, Vector3(0.26, 0.26, -0.14)],
				[0.24, Vector3(0.04, 0.32, -0.38)],
				[0.40, Vector3(0.24, 0.26, -0.16)],
				[0.58, Vector3(0.00, 0.34, -0.38)],
				[0.70, Vector3(0.22, 0.28, -0.18)],
				[0.82, Vector3(0.06, 0.32, -0.36)],
				[1.0, Vector3(0.24, 0.20, -0.22)],
			],
			"support": [
				[0.0, Vector3(-0.20, 0.09, -0.22)],
				[0.16, Vector3(-0.20, 0.26, -0.30)],
				[0.44, Vector3(-0.22, 0.22, -0.27)],
				[0.72, Vector3(-0.20, 0.26, -0.29)],
				[1.0, Vector3(-0.20, 0.09, -0.22)],
			],
		},
	],
	"kitsune": [
		{
			# Opener: the relic hand draws a clawing arc across the front while
			# the free hand traces a lazy counter-sigil.
			"main": [
				[0.0, Vector3(-0.225, 0.235, -0.285)],
				[0.22, Vector3(-0.29, 0.28, -0.17)],
				[0.36, Vector3(-0.10, 0.32, -0.35)],
				[0.56, Vector3(0.02, 0.29, -0.36)],
				[0.78, Vector3(-0.12, 0.26, -0.29)],
				[1.0, Vector3(-0.225, 0.235, -0.285)],
			],
			"support": [
				[0.0, Vector3(0.205, 0.20, -0.22)],
				[0.26, Vector3(0.27, 0.28, -0.21)],
				[0.50, Vector3(0.16, 0.32, -0.32)],
				[0.76, Vector3(0.20, 0.24, -0.23)],
				[1.0, Vector3(0.205, 0.20, -0.22)],
			],
		},
		{
			# Sweeping foxfire: both hands rake from one side of the body to the
			# other as the spirit bolt curls out wide.
			"main": [
				[0.0, Vector3(-0.225, 0.235, -0.285)],
				[0.18, Vector3(-0.34, 0.29, -0.19)],
				[0.36, Vector3(-0.18, 0.32, -0.34)],
				[0.50, Vector3(0.01, 0.31, -0.38)],
				[0.66, Vector3(0.15, 0.28, -0.33)],
				[0.84, Vector3(-0.06, 0.25, -0.28)],
				[1.0, Vector3(-0.225, 0.235, -0.285)],
			],
			"support": [
				[0.0, Vector3(0.205, 0.20, -0.22)],
				[0.22, Vector3(0.32, 0.26, -0.24)],
				[0.44, Vector3(0.19, 0.30, -0.33)],
				[0.60, Vector3(0.04, 0.29, -0.35)],
				[0.78, Vector3(0.16, 0.25, -0.23)],
				[1.0, Vector3(0.205, 0.20, -0.22)],
			],
		},
		{
			# Finisher: the fox leaps into the cast, both palms thrust forward
			# and then sweep down as the foxfire ring bursts.
			"main": [
				[0.0, Vector3(-0.225, 0.235, -0.285)],
				[0.16, Vector3(-0.30, 0.35, -0.14)],
				[0.34, Vector3(-0.10, 0.33, -0.35)],
				[0.58, Vector3(-0.04, 0.30, -0.38)],
				[0.80, Vector3(-0.18, 0.20, -0.29)],
				[1.0, Vector3(-0.225, 0.235, -0.285)],
			],
			"support": [
				[0.0, Vector3(0.205, 0.20, -0.22)],
				[0.16, Vector3(0.29, 0.34, -0.12)],
				[0.34, Vector3(0.12, 0.32, -0.33)],
				[0.58, Vector3(0.08, 0.29, -0.36)],
				[0.80, Vector3(0.18, 0.21, -0.25)],
				[1.0, Vector3(0.205, 0.20, -0.22)],
			],
		},
	],
}


## How the left arm carries each off-hand. These are small offsets from the
## hand-authored mount positions, plus the character-space euler angle that
## keeps the prop readable, plus a guard angle used when the hero braces.
const OFFHAND_POSES := {
	# `euler` keeps the prop readable in the hero's own frame instead of letting
	# it tumble with the forearm. `hang` props (charm, lantern) stay gravity-down
	# and swing like pendulums; `follow` props (the gauntlet) are worn on the
	# hand and must inherit the hand's exact angle.
	"shield": {
		"idle": Vector3(0.0, 0.0, 0.012), "guard": Vector3(-0.03, 0.05, -0.06),
		"euler": Vector3(0.04, 0.34, -0.08), "guard_euler": Vector3(0.0, -0.04, -0.10),
		"sway": 0.026,
	},
	"gauntlet": {
		"idle": Vector3.ZERO, "guard": Vector3(0.0, 0.01, -0.02),
		"euler": Vector3.ZERO, "guard_euler": Vector3.ZERO,
		"sway": 0.012, "follow": true,
	},
	"tome": {
		"idle": Vector3(0.0, 0.02, 0.0), "guard": Vector3(0.0, 0.06, -0.05),
		"euler": Vector3(0.02, 0.44, 0.10), "guard_euler": Vector3(0.0, 0.04, 0.02),
		"sway": 0.02,
	},
	"charm": {
		"idle": Vector3.ZERO, "guard": Vector3.ZERO,
		"euler": Vector3.ZERO, "guard_euler": Vector3.ZERO,
		"sway": 0.18, "hang": true,
	},
	"lantern": {
		"idle": Vector3.ZERO, "guard": Vector3.ZERO,
		"euler": Vector3.ZERO, "guard_euler": Vector3.ZERO,
		"sway": 0.24, "hang": true,
	},
}

## Per-weapon carry poses. `arm`/`support` are shoulder euler angles,
## `elbow`/`support_elbow` bend the forearms, and `weapon_pos`/`weapon_rot` pose
## the weapon in the grip. `swing` and `support_swing` let the gait move the arms
## around those anchors so walking and running still read as locomotion. The bow
## ignores weapon_rot (it is stabilised upright) and uses `cant`/`pitch`; the
## kitsune drives its hover offset, energy and scale instead.
const CARRY_PROFILES := {
	"sword": {
		"main": "right",
		"idle": {
			"arm": Vector3(0.30, 0.0, 0.30), "elbow": 1.00,
			"support": Vector3(-0.03, 0.0, -0.08), "support_elbow": 0.30,
			"weapon_pos": Vector3(0.02, -0.06, -0.05), "weapon_rot": Vector3(-0.55, 0.25, -0.12),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.0, "support_swing": 0.10,
		},
		"walk": {
			"arm": Vector3(0.16, 0.0, 0.32), "elbow": 0.78,
			"support": Vector3(-0.04, 0.0, -0.09), "support_elbow": 0.32,
			"weapon_pos": Vector3(0.02, -0.05, -0.05), "weapon_rot": Vector3(-0.72, 0.30, -0.16),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.16, "support_swing": 0.38,
		},
		"run": {
			"arm": Vector3(-0.55, 0.0, 0.28), "elbow": 1.05,
			"support": Vector3(-0.08, 0.0, 0.02), "support_elbow": 0.40,
			"weapon_pos": Vector3(0.02, -0.04, -0.03), "weapon_rot": Vector3(-0.25, 0.18, 0.40),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.22, "support_swing": 0.55,
		},
	},
	"bow": {
		"main": "left",
		"idle": {
			# Bow held out at the left hip, tilted outward and forward so the
			# lower limb clears leg and ground; the draw hand rests ready.
			"arm": Vector3(0.26, 0.0, -0.34), "elbow": 0.66,
			"support": Vector3(-0.24, 0.0, 0.12), "support_elbow": 0.58,
			"weapon_pos": Vector3(0.0, -0.02, -0.06), "weapon_rot": Vector3.ZERO,
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.10, "pitch": 0.08, "yaw": 0.12,
			"swing": 0.0, "support_swing": 0.06,
		},
		"walk": {
			# Stalking hunter: the bow leans a little further out as it bobs.
			"arm": Vector3(0.10, 0.0, -0.38), "elbow": 0.54,
			"support": Vector3(-0.20, 0.0, 0.18), "support_elbow": 0.70,
			"weapon_pos": Vector3(0.0, -0.01, -0.07), "weapon_rot": Vector3.ZERO,
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.16, "pitch": 0.10, "yaw": 0.14,
			"swing": 0.06, "support_swing": 0.22,
		},
		"run": {
			# Sprint: bow kicks back and cants wider while the arms pump.
			"arm": Vector3(-0.34, 0.0, -0.40), "elbow": 0.80,
			"support": Vector3(-0.36, 0.0, 0.24), "support_elbow": 0.92,
			"weapon_pos": Vector3(0.0, 0.03, -0.05), "weapon_rot": Vector3.ZERO,
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.38, "pitch": 0.16, "yaw": 0.06,
			"swing": 0.08, "support_swing": 0.28,
		},
	},
	"staff": {
		"main": "right",
		"idle": {
			"arm": Vector3(0.22, 0.0, 0.14), "elbow": 0.55,
			"support": Vector3(0.02, 0.0, -0.08), "support_elbow": 0.28,
			"weapon_pos": Vector3(0.0, -0.05, -0.03), "weapon_rot": Vector3(-0.12, 0.0, -0.10),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.0, "support_swing": 0.12,
		},
		"walk": {
			"arm": Vector3(0.02, 0.0, 0.18), "elbow": 0.36,
			"support": Vector3(0.04, 0.0, -0.09), "support_elbow": 0.30,
			"weapon_pos": Vector3(0.0, -0.04, -0.04), "weapon_rot": Vector3(-0.30, 0.05, -0.16),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.10, "support_swing": 0.28,
		},
		"run": {
			# Robes flowing: staff arm trails behind, free hand leads the stride.
			"arm": Vector3(-0.78, 0.0, 0.26), "elbow": 0.52,
			"support": Vector3(0.02, 0.0, -0.02), "support_elbow": 0.36,
			"weapon_pos": Vector3(0.0, -0.05, -0.02), "weapon_rot": Vector3(-0.52, 0.12, 0.30),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.14, "support_swing": 0.40,
		},
	},
	"dagger": {
		"main": "right",
		"idle": {
			# Reverse-grip knife tucked at the ribs, free hand low in a guard.
			"arm": Vector3(0.18, 0.0, 0.18), "elbow": 1.36,
			"support": Vector3(-0.06, 0.0, -0.06), "support_elbow": 0.30,
			"weapon_pos": Vector3(0.0, -0.05, -0.04), "weapon_rot": Vector3(-0.95, 0.20, 0.25),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.0, "support_swing": 0.08,
		},
		"walk": {
			"arm": Vector3(0.10, 0.0, 0.20), "elbow": 1.24,
			"support": Vector3(-0.07, 0.0, -0.08), "support_elbow": 0.32,
			"weapon_pos": Vector3(0.0, -0.05, -0.04), "weapon_rot": Vector3(-0.82, 0.22, 0.38),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.14, "support_swing": 0.30,
		},
		"run": {
			"arm": Vector3(-0.62, 0.0, 0.18), "elbow": 0.66,
			"support": Vector3(-0.14, 0.0, 0.04), "support_elbow": 0.45,
			"weapon_pos": Vector3(0.0, -0.06, -0.02), "weapon_rot": Vector3(-0.35, 0.15, 0.72),
			"offset": Vector3.ZERO, "scale": 1.0, "energy": 0.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.20, "support_swing": 0.48,
		},
	},
	"kitsune": {
		"main": "left",
		"idle": {
			"arm": Vector3(0.36, 0.0, -0.24), "elbow": 0.92,
			"support": Vector3(-0.12, 0.0, 0.18), "support_elbow": 0.52,
			"weapon_pos": Vector3.ZERO, "weapon_rot": Vector3.ZERO,
			"offset": Vector3(0.0, 0.015, 0.0), "scale": 0.90, "energy": 1.0, "cant": 0.0, "pitch": 0.0,
			"swing": 0.0, "support_swing": 0.06,
		},
		"walk": {
			"arm": Vector3(0.26, 0.0, -0.28), "elbow": 0.78,
			"support": Vector3(-0.10, 0.0, 0.20), "support_elbow": 0.56,
			"weapon_pos": Vector3.ZERO, "weapon_rot": Vector3.ZERO,
			"offset": Vector3(0.0, 0.015, 0.06), "scale": 0.92, "energy": 1.08, "cant": 0.0, "pitch": 0.0,
			"swing": 0.06, "support_swing": 0.24,
		},
		"run": {
			"arm": Vector3(-0.40, 0.0, -0.28), "elbow": 0.60,
			"support": Vector3(-0.36, 0.0, 0.20), "support_elbow": 0.74,
			"weapon_pos": Vector3.ZERO, "weapon_rot": Vector3.ZERO,
			"offset": Vector3(0.0, 0.035, 0.18), "scale": 1.0, "energy": 1.32, "cant": 0.0, "pitch": 0.0,
			"swing": 0.08, "support_swing": 0.30,
		},
	},
}

## Baseline whole-body motion. Every weapon/state entry overrides only the keys
## it cares about, so the table stays readable while each stance still has a
## complete, deterministic pose.
const BODY_DEFAULTS := {
	"stride": 1.0,
	"hip": 1.0,
	"knee": 1.0,
	"stance": 0.0,
	"crouch": 0.0,
	"sway": 0.012,
	"roll": 1.0,
	"twist": 1.0,
	"lean": 1.0,
	"head_bob": 1.0,
	"head_look": 1.0,
	"head_tilt": 0.0,
	"bounce": 1.0,
	"float": 0.0,
	"cape": 1.0,
	"hip_yaw": 1.0,
	"foot_roll": 1.0,
	"arm": 1.0,
	# Gait detail. `step_lift` scales swing-foot clearance, `heel`/`toe` scale
	# the heel-strike and toe-off ankle rolls, `bob` and `weight` add pelvis
	# bounce and lateral weight transfer, `shoulder_roll` counter-rotates the
	# chest, `arm_lag` delays the arm swing, `flight` lifts a sprint off the
	# ground, and `head_stabilize` keeps the gaze level against the body.
	"step_lift": 1.0,
	"heel": 1.0,
	"toe": 1.0,
	"bob": 1.0,
	"weight": 1.0,
	"shoulder_roll": 1.0,
	"arm_lag": 1.0,
	"flight": 0.0,
	"head_stabilize": 1.0,
}

## Per-weapon whole-body motion for idle, walk and run. These values drive the
## hips, knees, feet, torso, head and cape in `_animate`, which is what makes a
## dagger crouch and dart while a staff strides slowly and a bow stands square.
const BODY_PROFILES := {
	"sword": {
		# A knight: planted, weighty, heel first.
		"idle": {"stance": 0.07, "crouch": 0.05, "sway": 0.012, "head_tilt": 0.02, "step_lift": 0.55, "heel": 0.95, "toe": 1.05, "bob": 0.8, "weight": 0.9, "shoulder_roll": 1.0, "arm_lag": 0.9, "flight": 0.0, "head_stabilize": 1.05},
		"walk": {"stride": 1.0, "hip": 1.0, "knee": 1.0, "stance": 0.09, "crouch": 0.04, "sway": 0.014, "roll": 1.05, "cape": 1.1, "head_look": 0.8, "step_lift": 0.8, "heel": 1.15, "toe": 1.2, "bob": 1.0, "weight": 1.05, "shoulder_roll": 1.1, "arm_lag": 1.0, "flight": 0.0, "head_stabilize": 1.1},
		"run": {"stride": 1.22, "hip": 1.12, "knee": 1.15, "stance": 0.08, "crouch": 0.03, "sway": 0.010, "roll": 0.9, "twist": 1.1, "lean": 1.25, "head_bob": 1.0, "head_look": 0.4, "bounce": 1.15, "cape": 1.5, "arm": 1.0, "step_lift": 1.2, "heel": 0.9, "toe": 1.3, "bob": 1.2, "weight": 1.1, "shoulder_roll": 1.2, "arm_lag": 1.15, "flight": 0.012, "head_stabilize": 1.15},
	},
	"bow": {
		# A hunter: quiet, low, almost no head bob.
		"idle": {"stance": 0.14, "crouch": 0.12, "sway": 0.006, "roll": 0.6, "twist": 0.55, "lean": 1.15, "head_bob": 0.35, "head_look": 0.25, "head_tilt": 0.01, "bounce": 0.5, "cape": 0.6, "hip_yaw": 0.5, "foot_roll": 0.7, "arm": 0.8, "step_lift": 0.4, "heel": 0.55, "toe": 0.55, "bob": 0.45, "weight": 0.65, "shoulder_roll": 0.5, "arm_lag": 0.65, "flight": 0.0, "head_stabilize": 1.4},
		"walk": {"stride": 0.82, "hip": 0.7, "knee": 0.85, "stance": 0.14, "crouch": 0.10, "sway": 0.007, "roll": 0.7, "twist": 0.6, "lean": 1.2, "head_bob": 0.35, "head_look": 0.2, "bounce": 0.45, "cape": 0.8, "hip_yaw": 0.55, "foot_roll": 0.8, "arm": 0.55, "step_lift": 0.6, "heel": 0.6, "toe": 0.7, "bob": 0.45, "weight": 0.7, "shoulder_roll": 0.55, "arm_lag": 0.7, "flight": 0.0, "head_stabilize": 1.4},
		"run": {"stride": 1.02, "hip": 0.9, "knee": 1.1, "stance": 0.12, "crouch": 0.05, "sway": 0.008, "roll": 0.75, "twist": 0.7, "lean": 1.4, "head_bob": 0.5, "head_look": 0.15, "bounce": 0.85, "cape": 1.35, "hip_yaw": 0.6, "foot_roll": 0.9, "arm": 0.65, "step_lift": 1.0, "heel": 0.5, "toe": 0.95, "bob": 0.75, "weight": 0.7, "shoulder_roll": 0.7, "arm_lag": 0.9, "flight": 0.018, "head_stabilize": 1.45},
	},
	"staff": {
		# A wizard: long, gliding strides under a heavy robe.
		"idle": {"stance": 0.12, "crouch": 0.05, "sway": 0.016, "roll": 1.2, "twist": 0.8, "lean": 0.8, "head_bob": 1.1, "head_look": 1.2, "head_tilt": 0.06, "cape": 1.1, "hip_yaw": 0.8, "foot_roll": 1.1, "arm": 0.9, "step_lift": 0.75, "heel": 0.9, "toe": 1.0, "bob": 0.8, "weight": 1.1, "shoulder_roll": 1.15, "arm_lag": 1.15, "flight": 0.0, "float": 0.012, "head_stabilize": 1.0},
		"walk": {"stride": 1.14, "hip": 0.92, "knee": 0.9, "stance": 0.13, "crouch": 0.035, "sway": 0.018, "roll": 1.35, "twist": 0.9, "lean": 0.78, "head_bob": 0.9, "head_look": 1.0, "bounce": 1.0, "cape": 1.4, "hip_yaw": 0.85, "arm": 0.85, "step_lift": 0.9, "heel": 0.85, "toe": 1.05, "bob": 0.9, "weight": 1.15, "shoulder_roll": 1.3, "arm_lag": 1.25, "flight": 0.0, "float": 0.008, "head_stabilize": 1.1},
		"run": {"stride": 1.36, "hip": 1.0, "knee": 1.1, "stance": 0.10, "crouch": 0.0, "sway": 0.014, "roll": 1.45, "twist": 1.05, "lean": 1.05, "head_bob": 0.95, "head_look": 0.5, "bounce": 1.1, "cape": 1.75, "hip_yaw": 0.95, "arm": 0.95, "step_lift": 1.35, "heel": 0.7, "toe": 1.25, "bob": 1.0, "weight": 1.0, "shoulder_roll": 1.4, "arm_lag": 1.35, "flight": 0.020, "float": 0.010, "head_stabilize": 1.2},
	},
	"dagger": {
		# An assassin: a silent, crouched prowl that breaks into a ninja sprint.
		"idle": {"stance": 0.04, "crouch": 0.26, "sway": 0.012, "roll": 1.2, "twist": 1.25, "lean": 1.7, "head_bob": 0.8, "head_look": 1.5, "head_tilt": 0.08, "bounce": 0.8, "cape": 0.9, "hip_yaw": 1.25, "foot_roll": 1.2, "arm": 1.1, "step_lift": 0.7, "heel": 0.35, "toe": 1.35, "bob": 0.7, "weight": 1.2, "shoulder_roll": 1.25, "arm_lag": 1.1, "flight": 0.0, "head_stabilize": 1.15},
		"walk": {"stride": 0.66, "hip": 1.35, "knee": 1.0, "stance": 0.025, "crouch": 0.28, "sway": 0.007, "roll": 1.35, "twist": 1.45, "lean": 2.1, "head_bob": 0.55, "head_look": 1.55, "bounce": 0.5, "cape": 1.05, "hip_yaw": 1.45, "foot_roll": 1.3, "arm": 1.0, "step_lift": 1.3, "heel": 0.3, "toe": 1.55, "bob": 0.6, "weight": 1.35, "shoulder_roll": 1.55, "arm_lag": 1.4, "flight": 0.0, "head_stabilize": 1.2},
		"run": {"stride": 1.24, "hip": 1.3, "knee": 1.45, "stance": 0.05, "crouch": 0.12, "sway": 0.006, "roll": 0.8, "twist": 1.55, "lean": 2.55, "head_bob": 0.6, "head_look": 0.5, "bounce": 1.05, "cape": 1.45, "hip_yaw": 1.2, "foot_roll": 0.95, "arm": 1.1, "step_lift": 1.8, "heel": 0.3, "toe": 2.0, "bob": 0.8, "weight": 0.7, "shoulder_roll": 1.7, "arm_lag": 1.4, "flight": 0.045, "head_stabilize": 1.3},
	},
	"kitsune": {
		# A fox spirit: a low prowl that uncoils into a bounding, beast-like run.
		"idle": {"stance": 0.14, "crouch": 0.10, "sway": 0.020, "roll": 1.2, "twist": 1.2, "lean": 1.1, "head_bob": 0.7, "head_look": 1.6, "head_tilt": 0.09, "bounce": 0.9, "float": 0.018, "cape": 1.3, "hip_yaw": 1.2, "foot_roll": 1.3, "arm": 1.0, "step_lift": 0.8, "heel": 0.6, "toe": 1.2, "bob": 0.9, "weight": 0.95, "shoulder_roll": 1.2, "arm_lag": 1.2, "flight": 0.0, "head_stabilize": 1.1},
		"walk": {"stride": 0.88, "hip": 1.15, "knee": 1.2, "stance": 0.12, "crouch": 0.20, "sway": 0.014, "roll": 1.1, "twist": 1.25, "lean": 1.4, "head_bob": 0.55, "head_look": 1.35, "bounce": 0.8, "float": 0.006, "cape": 1.4, "hip_yaw": 1.2, "foot_roll": 1.2, "arm": 0.95, "step_lift": 1.25, "heel": 0.4, "toe": 1.4, "bob": 1.0, "weight": 1.0, "shoulder_roll": 1.15, "arm_lag": 1.3, "flight": 0.0, "head_stabilize": 1.15},
		"run": {"stride": 1.32, "hip": 1.25, "knee": 1.35, "stance": 0.10, "crouch": 0.04, "sway": 0.010, "roll": 0.9, "twist": 1.35, "lean": 2.05, "head_bob": 0.65, "head_look": 0.6, "bounce": 1.45, "float": 0.003, "cape": 1.55, "hip_yaw": 1.3, "foot_roll": 1.0, "arm": 1.0, "step_lift": 1.9, "heel": 0.55, "toe": 1.8, "bob": 1.5, "weight": 0.9, "shoulder_roll": 1.2, "arm_lag": 1.2, "flight": 0.055, "head_stabilize": 1.25},
	},
}

## Lower-body language for each attack. Upper-body poses live in the `_pose_*`
## methods; these keys add the lead/back leg drive, hip yaw, body tilt and ground
## lift that turn an arm flourish into a whole-body strike.
const ATTACK_BODY := {
	"sword": {
		"lead": "left",
		"lead_hip": [[0.0, 0.0], [0.24, -0.12], [0.45, 0.34], [0.70, 0.18], [1.0, 0.0]],
		"back_hip": [[0.0, 0.0], [0.24, 0.08], [0.45, -0.26], [0.70, -0.14], [1.0, 0.0]],
		"lead_knee": [[0.0, 0.0], [0.24, -0.10], [0.45, -0.34], [0.70, -0.18], [1.0, 0.0]],
		"back_knee": [[0.0, 0.0], [0.24, -0.08], [0.45, -0.20], [0.70, -0.12], [1.0, 0.0]],
		"stance": [[0.0, 0.0], [0.30, 0.04], [0.50, 0.10], [0.80, 0.02], [1.0, 0.0]],
		"lunge": [[0.0, 0.0], [0.30, -0.05], [0.47, -0.16], [0.75, -0.02], [1.0, 0.0]],
		"lift": [[0.0, 0.0], [1.0, 0.0]],
		"body_yaw": [[0.0, 0.0], [0.24, -0.10], [0.46, 0.22], [0.72, 0.10], [1.0, 0.0]],
		"body_roll": [[0.0, 0.0], [0.24, 0.04], [0.46, -0.07], [0.72, -0.03], [1.0, 0.0]],
		"body_pitch": [[0.0, 0.0], [0.30, 0.04], [0.48, 0.12], [0.75, 0.04], [1.0, 0.0]],
		"foot_roll": [[0.0, 0.0], [1.0, 0.0]],
	},
	"bow": {
		"lead": "left",
		"lead_hip": [[0.0, 0.0], [0.24, 0.10], [0.60, 0.16], [0.82, 0.06], [1.0, 0.0]],
		"back_hip": [[0.0, 0.0], [0.24, -0.08], [0.60, -0.14], [0.82, -0.05], [1.0, 0.0]],
		"lead_knee": [[0.0, 0.0], [0.24, -0.10], [0.60, -0.20], [0.82, -0.08], [1.0, 0.0]],
		"back_knee": [[0.0, 0.0], [0.24, -0.14], [0.60, -0.24], [0.82, -0.10], [1.0, 0.0]],
		"stance": [[0.0, 0.0], [0.24, 0.08], [0.60, 0.14], [0.82, 0.04], [1.0, 0.0]],
		"lunge": [[0.0, 0.0], [1.0, 0.0]],
		"lift": [[0.0, 0.0], [0.30, -0.01], [0.62, -0.02], [0.80, 0.0], [1.0, 0.0]],
		"body_yaw": [[0.0, 0.0], [0.24, 0.08], [0.62, 0.12], [0.82, 0.03], [1.0, 0.0]],
		"body_roll": [[0.0, 0.0], [0.30, -0.03], [0.62, -0.04], [0.82, 0.0], [1.0, 0.0]],
		"body_pitch": [[0.0, 0.0], [0.30, -0.03], [0.62, -0.05], [0.82, 0.0], [1.0, 0.0]],
		"foot_roll": [[0.0, 0.0], [1.0, 0.0]],
	},
	"staff": {
		# Composed ranged-cast stance: a small brace and forward lean, not a leap.
		"lead": "right",
		"lead_hip": [[0.0, 0.0], [0.30, -0.04], [0.56, 0.10], [0.78, 0.05], [1.0, 0.0]],
		"back_hip": [[0.0, 0.0], [0.30, 0.04], [0.56, -0.08], [0.78, -0.04], [1.0, 0.0]],
		"lead_knee": [[0.0, 0.0], [0.30, -0.06], [0.56, -0.12], [0.78, -0.07], [1.0, 0.0]],
		"back_knee": [[0.0, 0.0], [0.30, -0.05], [0.56, -0.10], [0.78, -0.06], [1.0, 0.0]],
		"stance": [[0.0, 0.0], [0.30, 0.02], [0.56, 0.05], [0.82, 0.02], [1.0, 0.0]],
		"lunge": [[0.0, 0.0], [0.32, 0.0], [0.56, -0.03], [0.78, -0.01], [1.0, 0.0]],
		"lift": [[0.0, 0.0], [1.0, 0.0]],
		"body_yaw": [[0.0, 0.0], [0.30, -0.04], [0.56, 0.05], [0.80, 0.02], [1.0, 0.0]],
		"body_roll": [[0.0, 0.0], [0.30, 0.01], [0.56, -0.02], [0.80, -0.01], [1.0, 0.0]],
		"body_pitch": [[0.0, 0.0], [0.30, -0.02], [0.56, 0.04], [0.80, 0.02], [1.0, 0.0]],
		"foot_roll": [[0.0, 0.0], [1.0, 0.0]],
	},
	"dagger": {
		"lead": "right",
		"lead_hip": [[0.0, 0.0], [0.18, 0.10], [0.26, 0.42], [0.42, 0.18], [0.58, 0.44], [0.78, 0.14], [1.0, 0.0]],
		"back_hip": [[0.0, 0.0], [0.18, -0.08], [0.26, -0.30], [0.42, -0.14], [0.58, -0.32], [0.78, -0.10], [1.0, 0.0]],
		"lead_knee": [[0.0, 0.0], [0.18, -0.12], [0.26, -0.36], [0.42, -0.20], [0.58, -0.38], [0.78, -0.16], [1.0, 0.0]],
		"back_knee": [[0.0, 0.0], [0.18, -0.10], [0.26, -0.24], [0.42, -0.16], [0.58, -0.26], [0.78, -0.12], [1.0, 0.0]],
		"stance": [[0.0, 0.0], [0.20, 0.02], [0.30, 0.07], [0.60, 0.06], [0.82, 0.01], [1.0, 0.0]],
		"lunge": [[0.0, 0.0], [0.18, -0.04], [0.27, -0.13], [0.42, -0.04], [0.58, -0.15], [0.78, -0.02], [1.0, 0.0]],
		"lift": [[0.0, 0.0], [1.0, 0.0]],
		"body_yaw": [[0.0, 0.0], [0.24, -0.12], [0.36, 0.10], [0.58, -0.12], [0.80, 0.04], [1.0, 0.0]],
		"body_roll": [[0.0, 0.0], [0.24, 0.04], [0.40, -0.04], [0.58, 0.04], [1.0, 0.0]],
		"body_pitch": [[0.0, 0.0], [0.24, 0.08], [0.58, 0.10], [0.82, 0.02], [1.0, 0.0]],
		"foot_roll": [[0.0, 0.0], [1.0, 0.0]],
	},
	"kitsune": {
		"lead": "left",
		"lead_hip": [[0.0, 0.0], [0.24, 0.16], [0.46, 0.34], [0.72, 0.12], [1.0, 0.0]],
		"back_hip": [[0.0, 0.0], [0.24, -0.10], [0.46, -0.22], [0.72, -0.08], [1.0, 0.0]],
		"lead_knee": [[0.0, 0.0], [0.24, -0.16], [0.46, -0.46], [0.72, -0.18], [1.0, 0.0]],
		"back_knee": [[0.0, 0.0], [0.24, -0.12], [0.46, -0.30], [0.72, -0.10], [1.0, 0.0]],
		"stance": [[0.0, 0.0], [0.24, 0.10], [0.48, 0.18], [0.78, 0.04], [1.0, 0.0]],
		"lunge": [[0.0, 0.0], [0.26, -0.04], [0.48, -0.16], [0.74, -0.03], [1.0, 0.0]],
		"lift": [[0.0, 0.0], [0.24, 0.02], [0.46, 0.05], [0.72, 0.01], [1.0, 0.0]],
		"body_yaw": [[0.0, 0.0], [0.24, -0.14], [0.52, 0.12], [0.80, 0.04], [1.0, 0.0]],
		"body_roll": [[0.0, 0.0], [0.24, 0.06], [0.52, -0.08], [0.80, -0.02], [1.0, 0.0]],
		"body_pitch": [[0.0, 0.0], [0.26, -0.08], [0.48, 0.18], [0.78, 0.05], [1.0, 0.0]],
		"foot_roll": [[0.0, 0.0], [1.0, 0.0]],
	},
}

## Per-weapon controls and combat pacing. `BODY_PROFILES` already shape the walk
## cycle; this table shapes how the class actually *drives*: travel speed, turn
## rate, attack cadence, combo length, dodge profile and a one-line passive.
## Keeping it beside the animation profiles means a class's movement, stance and
## combat rhythm are tuned in one place.
const CLASS_STYLE := {
	"sword": {
		"name": "Vanguard",
		"walk": 1.0,
		"run": 1.0,
		"accel": 1.0,
		"turn": 1.0,
		"cooldown": 1.0,
		"combo": 3,
		"combo_window": 0.55,
		"attack_move": 0.35,
		"dodge": "step",
		"dodge_speed": 12.5,
		"dodge_time": 0.20,
		"dodge_iframes": 0.16,
		"dodge_cooldown": 0.85,
		"passive": "Planted stance: 5% damage reduction while standing still.",
		"accent": Color(0.96, 0.87, 0.6, 1.0),
	},
	"bow": {
		"name": "Skirmisher",
		"walk": 1.05,
		"run": 1.02,
		"accel": 1.08,
		"turn": 1.12,
		"cooldown": 1.0,
		"combo": 3,
		"combo_window": 0.60,
		"attack_move": 0.58,
		"dodge": "backstep",
		"dodge_speed": 11.5,
		"dodge_time": 0.24,
		"dodge_iframes": 0.19,
		"dodge_cooldown": 0.90,
		"passive": "Skirmisher's step: keeps 58% speed while loosing arrows.",
		"accent": Color(0.90, 0.80, 0.55, 1.0),
	},
	"staff": {
		"name": "Invoker",
		"walk": 0.92,
		"run": 0.94,
		"accel": 0.90,
		"turn": 0.90,
		"cooldown": 1.10,
		"combo": 2,
		"combo_window": 0.75,
		"attack_move": 0.30,
		"dodge": "blink",
		"dodge_speed": 17.0,
		"dodge_time": 0.16,
		"dodge_iframes": 0.18,
		"dodge_cooldown": 1.25,
		"passive": "Deep well: the finisher shockwave reaches 30% further.",
		"accent": Color(0.55, 0.95, 0.88, 1.0),
	},
	"dagger": {
		"name": "Assassin",
		"walk": 1.12,
		"run": 1.10,
		"accel": 1.28,
		"turn": 1.28,
		"cooldown": 0.90,
		"combo": 4,
		"combo_window": 0.65,
		"attack_move": 0.46,
		"dodge": "roll",
		"dodge_speed": 14.5,
		"dodge_time": 0.28,
		"dodge_iframes": 0.22,
		"dodge_cooldown": 0.68,
		"passive": "Cut and run: fastest feet and the shortest dodge recovery.",
		"accent": Color(0.95, 0.95, 1.0, 1.0),
	},
	"kitsune": {
		"name": "Foxcaller",
		"walk": 1.06,
		"run": 1.08,
		"accel": 1.12,
		"turn": 1.16,
		"cooldown": 1.0,
		"combo": 3,
		"combo_window": 0.70,
		"attack_move": 0.40,
		"dodge": "fox_step",
		"dodge_speed": 15.5,
		"dodge_time": 0.26,
		"dodge_iframes": 0.20,
		"dodge_cooldown": 0.80,
		"passive": "Foxfire drift: the dodge leaves a trail of embers.",
		"accent": Color(0.60, 0.98, 0.90, 1.0),
	},
}

const DASH_SPEED := 11.5
const GUARD_DURATION := 2.2
## A small vertical lift for the brief airborne beat of a sprint.
const RUN_FLIGHT_HEIGHT := 0.10
## How long a click may wait for the current swing/cooldown to clear. This is
## generous enough to bridge every class's recovery gap, so rapid presses chain
## instead of being silently swallowed.
const ATTACK_BUFFER_TIME := 0.50
## Attacks may be cancelled into a dodge once the strike beat has passed. The
## exact point is per-class so the finisher never gets robbed of its impact.
const DODGE_CANCEL_POINT := 0.62

@onready var _body: Node3D = $Visual/Body
@onready var _upper_body: Node3D = $Visual/Body/UpperBody
@onready var _head: Node3D = $Visual/Body/UpperBody/HeadPivot
@onready var _left_shoulder: Node3D = $Visual/Body/UpperBody/LeftShoulder
@onready var _right_shoulder: Node3D = $Visual/Body/UpperBody/RightShoulder
@onready var _left_elbow: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow
@onready var _right_elbow: Node3D = $Visual/Body/UpperBody/RightShoulder/Elbow
@onready var _left_hip: Node3D = $Visual/Body/LeftHip
@onready var _right_hip: Node3D = $Visual/Body/RightHip
@onready var _left_knee: Node3D = $Visual/Body/LeftHip/Knee
@onready var _right_knee: Node3D = $Visual/Body/RightHip/Knee
@onready var _left_foot: Node3D = $Visual/Body/LeftHip/Knee/Foot
@onready var _right_foot: Node3D = $Visual/Body/RightHip/Knee/Foot
@onready var _left_hand: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand
@onready var _right_hand: Node3D = $Visual/Body/UpperBody/RightShoulder/Elbow/Hand
@onready var _sword: Node3D = $Visual/Body/UpperBody/RightShoulder/Elbow/Hand/Mount/Sword
@onready var _dagger: Node3D = $Visual/Body/UpperBody/RightShoulder/Elbow/Hand/Mount/Dagger
@onready var _staff: Node3D = $Visual/Body/UpperBody/RightShoulder/Elbow/Hand/Mount/Staff
@onready var _bow: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/Mount/Bow
@onready var _kitsune: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/Mount/Kitsune
@onready var _offhand_mount: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/OffhandMount
@onready var _offhand_shield: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/OffhandMount/Shield
@onready var _offhand_gauntlet: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/OffhandMount/Gauntlet
@onready var _offhand_tome: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/OffhandMount/Tome
@onready var _offhand_charm: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/OffhandMount/Charm
@onready var _offhand_lantern: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/OffhandMount/Lantern
@onready var _torch_rig: Node3D = $Visual/Body/UpperBody/TorchRig
@onready var _torch_light: OmniLight3D = $Visual/Body/UpperBody/TorchRig/TorchLight
@onready var _blade_trail: BladeTrail = $BladeTrail
@onready var _hero_look: Node3D = $HeroLook
@onready var _bow_string: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/Mount/Bow/String
@onready var _bow_arrow: Node3D = $Visual/Body/UpperBody/LeftShoulder/Elbow/Hand/Mount/Bow/Arrow
@onready var _staff_light: OmniLight3D = $Visual/Body/UpperBody/RightShoulder/Elbow/Hand/Mount/Staff/SpiritLight
@onready var _staff_crystal: MeshInstance3D = $Visual/Body/UpperBody/RightShoulder/Elbow/Hand/Mount/Staff/Crystal

var equipped_weapon := "sword"
var equipped_offhand := "shield"
var movement_locked := false

## The off-hand is a stat carrier rather than a held prop: shields, tomes and
## lanterns remain equipped and keep their bonuses, but the physical prop is
## hidden so it can never clip the cleaned-up arm/weapon posing. Flip this to
## true if a future build wants to show the gear again.
var show_offhand := false

## Permanent forge upgrades bought from Bran. They are deliberately tiny, flat
## bonuses so the starter weapons still feel like the starter weapons.
var _weapon_power := 0.0
var _mitigation := 0.0

## Temporary dungeon-rune buffs. Each kind has its own expiry so a haste rune
## picked up mid-way through a power rune's lifetime doesn't cut it short.
var _buff_power := 0.0
var _buff_mitigation := 0.0
var _buff_speed := 1.0
var _buff_regen := 0.0
var _buff_expiry := {}
var _buff_aura: OmniLight3D

var _upper_leg_length := 0.0
var _lower_leg_length := 0.0
var _foot_drop := 0.0
var _walk_phase := 0.0
var _last_step_index := 0
var _was_grounded := true
var _move_blend := 0.0
var _idle_time := 0.0
## Landing absorb peak (0..1), decays back to zero as the knees straighten.
var _land_squash := 0.0
## Smoothed yaw rate used to tip the whole body into a running turn.
var _bank := 0.0
var _last_yaw := 0.0

var _weapon_rest := {}
var _offhand_nodes := {}
var _offhand_rest := {}
var _offhand_carry_blend := 1.0
var _offhand_bob := 0.0
var _bow_string_rest_position := Vector3.ZERO
var _bow_string_rest_scale := Vector3.ONE
var _staff_crystal_rest_scale := Vector3.ONE
var _carry_blend := 1.0
var _kitsune_anchor := Vector3.ZERO
var _kitsune_anchor_ready := false
var _kitsune_scale := 0.9

var _cape_root: Node3D
var _cape_upper: Node3D
var _cape_mid: Node3D
var _cape_lower: Node3D
var _cape_rest := {}

var _spawn_position := Vector3.ZERO
var _spawn_rotation := 0.0

var _attack_active := false
var _attack_time := 0.0
var _attack_duration := 0.0
var _attack_cooldown := 0.0
var _hit_stop := 0.0
var _event_flags := {}
var _combo_index := 0
var _combo_window := 0.0
## A press made a moment too early is remembered rather than dropped. Feels
## immensely better than making the player learn each class's exact cooldown.
var _attack_buffer := 0.0
var _dodge_time := 0.0
var _dodge_duration := 0.0
var _dodge_cooldown := 0.0
var _dodge_invuln := 0.0
## A Q press made during the committed part of a swing waits for the cancel
## window instead of being lost.
var _dodge_buffer := 0.0
var _dodge_direction := Vector3.ZERO
var _dodge_kind := ""
var _wisp_remaining := 0
var _wisp_timer := 0.0

var _skill_active := false
var _skill_id := ""
var _skill_time := 0.0
var _skill_duration := 0.0
var _skill_data := {}
var _dash_time := 0.0
var _dash_direction := Vector3.ZERO
var _guard_time := 0.0
var _wisp_power := 12.0
var _wisp_gap := 0.09
var _ult_sword: Node3D
var _ult_sword_tween: Tween

## Spirit Orbs outlive the short cast that summons them, so they keep their own
## little orbit rig and fire on a timer.
var _orb_root: Node3D
var _orb_nodes: Array[Node3D] = []
var _orb_life := 0.0
var _orb_timer := 0.0
var _orb_gap := 0.55
var _orb_power := 14.0
var _orb_index := 0

## Lingering ground hazards (Cinder Wall, Venom Mist) that keep ticking after
## the cast that laid them has finished.
var _hazards: Array = []

## The HUD projects the mouse onto the ground and feeds the point here. The hero
## turns to it while standing still, so the centre box reticle and the character
## always agree about which way is "forward".
var _aim_point := Vector3.ZERO
var _has_aim := false
var _aim_facing := false

var _trail_tip_offsets := {
	"sword": Vector3(0.0, 0.86, 0.0),
	"dagger": Vector3(0.0, 0.52, 0.0),
	"staff": Vector3(0.0, 1.5, 0.0),
	"bow": Vector3(0.0, 0.0, 0.0),
	"kitsune": Vector3(0.0, 0.0, 0.0),
}
var _combat_nodes := {}

var _torch_on := false
var _interaction_target: Node3D
var _interaction_scan := 0.0
var _camera_yaw := 0.0

func set_camera_yaw(yaw: float) -> void:
	_camera_yaw = yaw
	if not _attack_active and not _skill_active and _dash_time <= 0.0 and _dodge_time <= 0.0 and movement_locked == false:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input.length_squared() < 0.001:
			rotation.y = _camera_yaw

## Recompute the gait/grounding constants after HeroLook swaps to or from the
## shorter chibi leg pivots, so the soles always meet the ground exactly.
func refresh_leg_metrics() -> void:
	if _left_knee == null or _left_foot == null:
		return
	_upper_leg_length = absf(_left_knee.position.y)
	_lower_leg_length = absf(_left_foot.position.y)
	var foot_mesh := _left_foot.get_node_or_null("FootMesh") as MeshInstance3D
	if foot_mesh == null:
		return
	_foot_drop = absf(foot_mesh.position.y) + foot_mesh.get_aabb().size.y * 0.5

func _ready() -> void:
	refresh_leg_metrics()
	_spawn_position = global_position
	_spawn_rotation = rotation.y
	_last_yaw = rotation.y
	_combat_nodes = {
		"sword": _sword,
		"dagger": _dagger,
		"staff": _staff,
		"bow": _bow,
		"kitsune": _kitsune,
	}
	for id in _combat_nodes:
		var node := _combat_nodes[id] as Node3D
		_weapon_rest[id] = {
			"position": node.position,
			"rotation": node.rotation,
			"scale": node.scale,
		}
	_offhand_nodes = {
		"shield": _offhand_shield,
		"gauntlet": _offhand_gauntlet,
		"tome": _offhand_tome,
		"charm": _offhand_charm,
		"lantern": _offhand_lantern,
	}
	for id in _offhand_nodes:
		var node := _offhand_nodes[id] as Node3D
		_offhand_rest[id] = {
			"position": node.position,
			"basis": node.transform.basis,
			"scale": node.scale,
		}
	_offhand_bob = randf() * TAU
	if _bow_string != null:
		_bow_string_rest_position = _bow_string.position
		_bow_string_rest_scale = _bow_string.scale
	if _staff_crystal != null:
		_staff_crystal_rest_scale = _staff_crystal.scale
	var kitsune_rest: Dictionary = _weapon_rest.get("kitsune", {})
	var kitsune_scale: Vector3 = kitsune_rest.get("scale", Vector3.ONE * 0.9)
	_kitsune_scale = kitsune_scale.x
	_resolve_cape()
	_apply_weapon_visibility()
	update_trail_tip()
	call_deferred("_broadcast_initial_state")

func _resolve_cape() -> void:
	_cape_root = _upper_body.get_node_or_null("CapeRoot") as Node3D
	if _cape_root == null:
		return
	_cape_upper = _cape_root.get_node_or_null("CapeUpper") as Node3D
	_cape_mid = _cape_root.get_node_or_null("CapeUpper/CapeMid") as Node3D
	_cape_lower = _cape_root.get_node_or_null("CapeUpper/CapeMid/CapeLower") as Node3D
	for entry in [["upper", _cape_upper], ["mid", _cape_mid], ["lower", _cape_lower], ["root", _cape_root]]:
		var node := entry[1] as Node3D
		if node != null:
			_cape_rest[entry[0]] = node.rotation

func _broadcast_initial_state() -> void:
	weapon_changed.emit(equipped_weapon)
	interaction_changed.emit("")

func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _combo_window > 0.0:
		_combo_window = maxf(0.0, _combo_window - delta)
		if _combo_window <= 0.0:
			_combo_index = 0
	if _attack_buffer > 0.0:
		_attack_buffer = maxf(0.0, _attack_buffer - delta)
		# Replay the queued press the frame the hero is free again.
		if not movement_locked and not _skill_active and _dodge_time <= 0.0:
			_start_attack()
	if _dodge_buffer > 0.0:
		_dodge_buffer = maxf(0.0, _dodge_buffer - delta)
		if not movement_locked and not _skill_active and _dodge_time <= 0.0 \
				and _dodge_cooldown <= 0.0 and (not _attack_active or _can_cancel_attack()):
			_start_dodge()
	_update_dodge(delta)
	_update_buffs(delta)
	_update_attack(delta)
	_update_skill(delta)
	_update_wisps(delta)
	_update_orbs(delta)
	_update_hazards(delta)

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if movement_locked:
		input = Vector2.ZERO
	var move_direction := _camera_relative_direction(input)
	var has_input := move_direction.length_squared() > 0.001
	if has_input:
		move_direction = move_direction.normalized()

	if _dodge_time > 0.0:
		# Ease out of the burst: fast off the mark, settling into the recovery.
		var burst := clampf(1.0 - _dodge_time / maxf(_dodge_duration, 0.01), 0.0, 1.0)
		var speed := float(class_style()["dodge_speed"]) * (1.0 - 0.52 * burst * burst)
		velocity.x = _dodge_direction.x * speed
		velocity.z = _dodge_direction.z * speed
		rotation.y = atan2(-_dodge_direction.x, -_dodge_direction.z)
	elif _dash_time > 0.0:
		velocity.x = _dash_direction.x * DASH_SPEED
		velocity.z = _dash_direction.z * DASH_SPEED
		rotation.y = atan2(-_dash_direction.x, -_dash_direction.z)
	else:
		var style := class_style()
		var top_speed := (run_speed * float(style["run"]) if Input.is_action_pressed("sprint") else walk_speed * float(style["walk"])) * _buff_speed
		if _attack_active:
			top_speed *= float(style["attack_move"])
		if _skill_active:
			top_speed *= 0.45
		var target_velocity := move_direction * top_speed
		var current_velocity := Vector3(velocity.x, 0.0, velocity.z)
		current_velocity = current_velocity.move_toward(target_velocity, acceleration * float(style["accel"]) * delta)
		velocity.x = current_velocity.x
		velocity.z = current_velocity.z

	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta

	var fall_speed := -velocity.y
	move_and_slide()

	# A landing kick: only when the hero was airborne last frame and came down
	# with real speed, so walking down a slope never puffs dust.
	var grounded := is_on_floor()
	if grounded and not _was_grounded and fall_speed > 2.2:
		var drop := clampf(fall_speed / 16.0, 0.35, 1.0)
		_spawn_landing_dust(drop)
		# A visible knee dip so a drop from a ledge or a gate feels weighted.
		_land_squash = maxf(_land_squash, drop)
	_was_grounded = grounded

	if allow_fall_rescue and global_position.y < -5.0:
		global_position = _spawn_position
		velocity = Vector3.ZERO

	if not _attack_active and not _skill_active and _dash_time <= 0.0 and _dodge_time <= 0.0 and not movement_locked:
		# Character faces camera direction during gameplay
		var turn_mult := float(class_style()["turn"])
		rotation.y = lerp_angle(rotation.y, _camera_yaw, 1.0 - exp(-turn_speed * turn_mult * delta))
	elif _aim_facing and _has_aim and not _attack_active and not _skill_active and _dash_time <= 0.0 and _dodge_time <= 0.0 and not has_input:
		_turn_toward_aim(delta)

	if _torch_on:
		var flicker := 1.55 + sin(_idle_time * 14.0) * 0.12 + sin(_idle_time * 23.0) * 0.06
		_torch_light.light_energy = flicker

	_scan_interactions(delta)
	_animate(delta)

## WASD moves relative to the active camera: W is the camera's horizontal
## forward. Falls back to world-relative input when no camera is active.
func _camera_relative_direction(input: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3(input.x, 0.0, input.y)
	var cam_basis := camera.global_basis
	var cam_forward := -cam_basis.z
	cam_forward.y = 0.0
	var cam_right := cam_basis.x
	cam_right.y = 0.0
	cam_forward = cam_forward.normalized()
	cam_right = cam_right.normalized()
	return cam_right * input.x + cam_forward * -input.y

func _scan_interactions(delta: float) -> void:
	_interaction_scan -= delta
	if _interaction_scan > 0.0:
		return
	_interaction_scan = 0.18

	var best: Node3D = null
	var best_distance := INF
	for candidate in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("can_interact") and not candidate.can_interact():
			continue
		# Most props use the hero's reach, but big fixtures like the dungeon
		# ring can advertise a wider interaction radius.
		var reach := interaction_range
		if candidate.has_method("get_interaction_range"):
			reach = float(candidate.call("get_interaction_range"))
		var distance := global_position.distance_to((candidate as Node3D).global_position)
		if distance <= reach and distance < best_distance:
			best_distance = distance
			best = candidate as Node3D

	if best == _interaction_target:
		return
	_interaction_target = best
	var prompt := ""
	if best != null and best.has_method("get_interaction_prompt"):
		prompt = str(best.get_interaction_prompt())
	interaction_changed.emit(prompt)

func interact() -> bool:
	if _interaction_target == null or not is_instance_valid(_interaction_target):
		return false
	if not _interaction_target.has_method("interact"):
		return false
	_interaction_target.interact(self)
	return true

func equip_weapon(weapon_id: String) -> bool:
	if not WeaponLibrary.WEAPONS.has(weapon_id):
		return false
	if equipped_weapon == weapon_id:
		return true
	if _attack_active:
		_finish_attack()
	if _skill_active:
		_finish_skill()
	_combo_index = 0
	_combo_window = 0.0
	_dodge_time = 0.0
	_dodge_invuln = 0.0
	equipped_weapon = weapon_id
	_carry_blend = minf(_carry_blend, 0.30)
	_offhand_carry_blend = minf(_offhand_carry_blend, 0.30)
	_apply_weapon_visibility()
	# A quick draw pop: the new weapon springs up from a compressed scale as the
	# hand swings into the carry pose. The carry solver never writes scale.
	var drawn := _combat_nodes.get(weapon_id) as Node3D
	if drawn != null:
		var rest: Dictionary = _weapon_rest.get(weapon_id, {})
		_pop_in(drawn, rest.get("scale", drawn.scale))
	update_trail_tip()
	weapon_changed.emit(equipped_weapon)
	return true

## Off-hands are carried in the free left hand, so the two-handed bow and the
## floating kitsune relic simply put the left arm to work and the shield, book,
## glove, charm or lantern is stowed for the duration.
func equip_offhand(offhand_id: String) -> bool:
	if not OFFHAND_LIBRARY.has(offhand_id):
		return false
	if equipped_offhand == offhand_id:
		return true
	equipped_offhand = offhand_id
	_offhand_carry_blend = minf(_offhand_carry_blend, 0.30)
	_apply_offhand_visibility()
	var drawn := _offhand_nodes.get(offhand_id) as Node3D
	if drawn != null and show_offhand:
		var rest: Dictionary = _offhand_rest.get(offhand_id, {})
		_pop_in(drawn, rest.get("scale", drawn.scale))
	offhand_changed.emit(equipped_offhand)
	return true

## Springy scale-in used when a weapon or off-hand is drawn from rest.
func _pop_in(node: Node3D, target: Vector3) -> void:
	node.scale = target * 0.68
	var tween := create_tween()
	tween.tween_property(node, "scale", target, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func offhand_in_use() -> bool:
	return equipped_weapon != "bow" and equipped_weapon != "kitsune"

func get_offhand_data(offhand_id := "") -> Dictionary:
	var id := offhand_id if not offhand_id.is_empty() else equipped_offhand
	return OFFHAND_LIBRARY.get_offhand(id)

func offhand_bonus(key: String, fallback := 0.0) -> float:
	if not offhand_in_use():
		return fallback
	var bonus: Dictionary = get_offhand_data().get("bonus", {})
	return float(bonus.get(key, fallback))

## The HUD owns health, so it asks the hero to translate a raw hit through the
## carried off-hand. A shield blunts every blow and turns aside much more while
## guarding; the lantern steadies the arm a little further.
func mitigate_damage(amount: float) -> float:
	var reduction := _mitigation + _buff_mitigation
	if offhand_in_use():
		reduction += offhand_bonus("damage_reduction", 0.0)
		if is_guarding():
			reduction += offhand_bonus("guard_reduction", 0.0)
	# Vanguard passive: a planted knight braces better than a moving one.
	if equipped_weapon == "sword" and not _attack_active and not _skill_active \
			and Vector2(velocity.x, velocity.z).length_squared() < 0.25:
		reduction += 0.05
	reduction = clampf(reduction, 0.0, 0.85)
	return maxf(1.0, amount * (1.0 - reduction))

## Called by the HUD when Bran fits a new whetstone or rivet. Returns the new
## running total so the shop can show it.
func upgrade_weapon_power(amount: float) -> float:
	_weapon_power += amount
	return _weapon_power

func upgrade_mitigation(amount: float) -> float:
	_mitigation += amount
	return _mitigation

## ---------------------------------------------------------------------------
## Temporary rune buffs. Dungeon rune stones call `apply_buff` when the hero
## activates them; each kind runs on its own clock so overlapping runes stack
## instead of stepping on each other. A faint tinted aura marks the active buff.
## ---------------------------------------------------------------------------

const BUFF_AURA_COLORS := {
	"power": Color(1.0, 0.55, 0.25),
	"haste": Color(0.45, 1.0, 0.65),
	"ward": Color(0.45, 0.7, 1.0),
	"mend": Color(1.0, 0.75, 0.85),
}

func apply_buff(kind: String, amount: float, duration: float, label := "", silent := false) -> void:
	match kind:
		"power":
			_buff_power += amount
		"haste":
			_buff_speed += amount
		"ward":
			_buff_mitigation += amount
		"mend":
			_buff_regen += amount
		_:
			return
	_buff_expiry[kind] = maxf(float(_buff_expiry.get(kind, 0.0)), duration)
	if not silent:
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("show_toast"):
			var source := str(label) if not str(label).is_empty() else "Rune of %s" % kind.capitalize()
			hud.call("show_toast", "%s surges through you!" % source, 2.6)
	_light_buff_aura(kind)

func _update_buffs(delta: float) -> void:
	if _buff_expiry.is_empty():
		return
	var expired: Array[String] = []
	for kind in _buff_expiry:
		_buff_expiry[kind] = float(_buff_expiry[kind]) - delta
		if float(_buff_expiry[kind]) <= 0.0:
			expired.append(kind)
	for kind in expired:
		_buff_expiry.erase(kind)
		match kind:
			"power":
				_buff_power = 0.0
			"haste":
				_buff_speed = 1.0
			"ward":
				_buff_mitigation = 0.0
			"mend":
				_buff_regen = 0.0
	if _buff_regen > 0.0:
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("_heal"):
			hud.call("_heal", _buff_regen * delta)
	_refresh_buff_aura()

func _light_buff_aura(kind: String) -> void:
	if _buff_aura == null or not is_instance_valid(_buff_aura):
		_buff_aura = OmniLight3D.new()
		_buff_aura.position = Vector3(0.0, 0.6, 0.0)
		_buff_aura.omni_range = 3.2
		add_child(_buff_aura)
	var color: Color = BUFF_AURA_COLORS.get(kind, Color(1.0, 1.0, 1.0))
	_buff_aura.light_color = color
	_buff_aura.light_energy = 0.9

func _refresh_buff_aura() -> void:
	if _buff_aura == null or not is_instance_valid(_buff_aura):
		return
	if _buff_expiry.is_empty():
		_buff_aura.queue_free()
		_buff_aura = null
		return
	var strongest := 0.0
	var color := Color(1.0, 1.0, 1.0)
	for kind in _buff_expiry:
		var remaining := float(_buff_expiry[kind])
		if remaining > strongest:
			strongest = remaining
			color = BUFF_AURA_COLORS.get(kind, color)
	_buff_aura.light_color = color
	_buff_aura.light_energy = 0.55 + 0.35 * clampf(strongest / 10.0, 0.0, 1.0)

func weapon_power_bonus() -> float:
	return _weapon_power

func mitigation_bonus() -> float:
	return _mitigation

## Restores the complete standing bonus from a save (level growth + forge work
## + class relics) without stacking it a second time on continue.
func set_run_bonuses(power: float, mitigation: float) -> void:
	_weapon_power = maxf(0.0, power)
	_mitigation = maxf(0.0, mitigation)

func offhand_damage_multiplier(kind: String) -> float:
	if not offhand_in_use():
		return 1.0
	match kind:
		"melee":
			return offhand_bonus("melee", 1.0)
		"spell", "missile":
			return offhand_bonus("spell", 1.0)
	return 1.0

func gold_multiplier() -> float:
	return offhand_bonus("gold", 1.0)

func xp_multiplier() -> float:
	return offhand_bonus("xp", 1.0)

func perform_skill(skill_id: String) -> bool:
	if not SKILL_LIBRARY.SKILLS.has(skill_id):
		return false
	if _attack_active or _skill_active or _dodge_time > 0.0 or movement_locked:
		return false
	var data: Dictionary = SKILL_LIBRARY.SKILLS[skill_id]
	_skill_active = true
	_skill_id = skill_id
	_skill_time = 0.0
	_skill_duration = maxf(float(data.get("duration", 0.7)), 0.1)
	_skill_data = data
	_event_flags.clear()
	_face_aim_point()
	var effect := str(data.get("effect", ""))
	# Procedural SFX by skill/material style.
	var sfx_style := _fx_style_key()
	match sfx_style:
		"fire":
			_play_sfx("fire", -7.0, randf_range(0.92, 1.08))
		"lightning":
			_play_sfx("lightning", -6.0, randf_range(0.95, 1.05))
		"ice":
			_play_sfx("ice", -8.0, randf_range(0.95, 1.1))
		"wind":
			_play_sfx("wind", -9.0, randf_range(0.95, 1.1))
		"holy":
			_play_sfx("heal", -9.0, randf_range(0.98, 1.04))
		"poison":
			_play_sfx("poison", -9.0, randf_range(0.95, 1.05))
		"stone":
			_play_sfx("impact", -8.0, randf_range(0.8, 0.95))
		"shadow":
			_play_sfx("wind", -10.0, randf_range(0.7, 0.85))
		_:
			_play_sfx("arcane", -9.0, randf_range(0.96, 1.06))
	match effect:
		"dash":
			_dash_direction = _aim_direction()
			_dash_time = _skill_duration * 0.58
			_spawn_speed_lines()
		"dash_strike", "fox_dash", "shadow_dash":
			_dash_direction = _aim_direction()
			if effect == "shadow_dash":
				var victim := _find_nearest_dummy(12.0)
				if victim != null:
					var to_victim := victim.global_position - global_position
					to_victim.y = 0.0
					if to_victim.length_squared() > 0.04:
						_dash_direction = to_victim.normalized()
			rotation.y = atan2(-_dash_direction.x, -_dash_direction.z)
			_dash_time = _skill_duration * (0.52 if effect == "shadow_dash" else 0.42)
			_spawn_speed_lines()
		"guard":
			_guard_time = GUARD_DURATION
			_spawn_ward_ring(_skill_color(Color(0.7, 0.8, 0.95, 1.0)), GUARD_DURATION)
		"bash", "pierce_line":
			# Shoulder charge and lunging thrust both cover a short burst of
			# ground before the hit lands, like the other dash talents.
			_dash_direction = _aim_direction()
			rotation.y = atan2(-_dash_direction.x, -_dash_direction.z)
			_dash_time = _skill_duration * (0.30 if effect == "bash" else 0.34)
			_spawn_speed_lines()
		"fox_guard":
			_guard_time = float(data.get("ward_time", 3.0))
			_spawn_ward_ring(_skill_color(Color(0.62, 1.0, 0.86, 1.0)), _guard_time)
	# Every talent opens a rune circle under the caster, so casting a spell
	# reads even before the projectile or shockwave leaves the hand. Invokers
	# get a larger circle; ultimates get a grand one that outlives the cast.
	var ultimate := bool(data.get("ultimate", false)) or str(data.get("pose", "")) == "ultimate"
	var is_dash := effect == "dash" or effect == "dash_strike" or effect == "fox_dash" or effect == "shadow_dash" \
		or effect == "bash" or effect == "pierce_line"
	var cast_color := _skill_color(Color(0.55, 0.95, 0.88, 1.0))
	if equipped_weapon == "staff":
		var staff_radius := 1.75 if ultimate else 1.45
		_spawn_cast_rune(cast_color, staff_radius, _skill_duration + (0.60 if ultimate else 0.45))
	elif ultimate:
		_spawn_cast_rune(cast_color, 1.75, _skill_duration + 0.45)
	elif not is_dash:
		_spawn_cast_rune(cast_color, 1.05, _skill_duration + 0.30)
	skill_started.emit(skill_id)
	return true

func _update_dodge(delta: float) -> void:
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	_dodge_invuln = maxf(0.0, _dodge_invuln - delta)
	_dodge_time = maxf(0.0, _dodge_time - delta)

func _update_skill(delta: float) -> void:
	_dash_time = maxf(0.0, _dash_time - delta)
	_guard_time = maxf(0.0, _guard_time - delta)
	if not _skill_active:
		return
	_skill_time += delta
	var t := clampf(_skill_time / maxf(_skill_duration, 0.01), 0.0, 1.0)
	_trigger_skill_event(t)
	if _skill_time >= _skill_duration:
		_finish_skill()

func _finish_skill() -> void:
	if not _skill_active:
		return
	var finished := _skill_id
	_skill_active = false
	_skill_id = ""
	_skill_time = 0.0
	_skill_data = {}
	_wisp_remaining = 0
	_clear_ult_sword()
	skill_finished.emit(finished)

## Cast data from `SkillLibrary` decides *when* a talent lands, so a three-hit
## flurry, a five-arrow volley and a single heavy shockwave all share one code
## path while still feeling different.
func _trigger_skill_event(t: float) -> void:
	if _skill_data.is_empty():
		return
	var effect := str(_skill_data.get("effect", ""))
	if effect.begins_with("ult_"):
		_trigger_ultimate(effect, t)
		return
	match effect:
		"strike":
			var hits := maxi(1, int(_skill_data.get("hits", 1)))
			var first := float(_skill_data.get("hit_time", 0.34))
			var gap := float(_skill_data.get("hit_gap", 0.0))
			var reach := float(_skill_data.get("reach", 2.8))
			var damage := float(_skill_data.get("damage", 30.0))
			var min_dot := float(_skill_data.get("min_dot", 0.0))
			for i in hits:
				if t >= first + gap * float(i) and _once("skill_hit_%d" % i):
					_melee_strike(reach, damage, min_dot)
					_spawn_arc_slash(_skill_color(), reach * 0.85, 0.3, 105.0)
		"shockwave":
			var hit_time := float(_skill_data.get("hit_time", 0.5))
			if t >= hit_time and _once("skill_wave"):
				var radius := float(_skill_data.get("radius", 3.4))
				var damage := float(_skill_data.get("damage", 40.0))
				_melee_strike(radius, damage, -0.25)
				_spawn_shockwave(_skill_color(Color(0.62, 0.9, 0.98, 0.92)), radius, 0.62)
				_spawn_ground_rays(global_position, radius, Color(0.62, 0.9, 0.98), 8, 0.26, 0.5, 0.6)
				_spawn_light_pillar(global_position, 0.7, 5.0, Color(0.68, 0.92, 1.0), 0.45, 0.0, 0.6)
		"projectile":
			if t >= float(_skill_data.get("release_time", 0.55)) and _once("skill_shot"):
				_fire_projectile("arrow", float(_skill_data.get("damage", 30.0)))
		"volley":
			var count := maxi(1, int(_skill_data.get("count", 5)))
			var first := float(_skill_data.get("first_shot", 0.5))
			var gap := float(_skill_data.get("shot_gap", 0.08))
			var spread := float(_skill_data.get("spread", 0.12))
			for i in count:
				if t >= first + gap * float(i) and _once("skill_volley_%d" % i):
					var fan := (float(i) - float(count - 1) * 0.5) * spread
					var direction := _aim_direction().rotated(Vector3.UP, fan)
					_fire_projectile("arrow", float(_skill_data.get("damage", 20.0)), direction)
		"wisps":
			if t >= float(_skill_data.get("release_time", 0.3)) and _once("skill_wisps"):
				_wisp_remaining = maxi(1, int(_skill_data.get("count", 3)))
				_wisp_timer = 0.0
				_wisp_gap = 0.09
				_wisp_power = float(_skill_data.get("damage", 18.0))
		"whirlwind":
			# A spinning ring: every hit reaches all the way around the hero.
			var hits := maxi(1, int(_skill_data.get("hits", 2)))
			var first := float(_skill_data.get("hit_time", 0.28))
			var gap := float(_skill_data.get("hit_gap", 0.30))
			var radius := float(_skill_data.get("radius", 3.15))
			var damage := float(_skill_data.get("damage", 28.0))
			for i in hits:
				if t >= first + gap * float(i) and _once("skill_whirl_%d" % i):
					_melee_strike(radius, damage, -1.0)
					_spawn_arc_slash(_skill_color(), radius, 0.42, 360.0)
					_spawn_shockwave(_skill_color(Color(0.95, 0.88, 0.62, 0.8)), radius, 0.45)
		"dash_strike", "shadow_dash":
			# The dash carries the cut: the strike lands mid-lunge.
			var hit_time := float(_skill_data.get("hit_time", 0.28))
			if t >= hit_time and _once("skill_dash_hit"):
				_melee_strike(
					float(_skill_data.get("reach", 2.9)),
					float(_skill_data.get("damage", 40.0)),
					float(_skill_data.get("min_dot", 0.0))
				)
				_spawn_arc_slash(_skill_color(), float(_skill_data.get("reach", 2.9)) * 0.85, 0.26, 130.0)
		"wave":
			if t >= float(_skill_data.get("release_time", 0.30)) and _once("skill_wave_shot"):
				_fire_projectile("wave", float(_skill_data.get("damage", 38.0)))
				_spawn_arc_slash(_skill_color(), 1.5, 0.30, 360.0)
		"line":
			# Earth Splitter: a committed furrow straight ahead.
			var hit_time := float(_skill_data.get("hit_time", 0.52))
			if t >= hit_time and _once("skill_line"):
				_line_strike(
					float(_skill_data.get("length", 8.0)),
					float(_skill_data.get("width", 1.9)),
					float(_skill_data.get("damage", 54.0))
				)
				_spawn_dust_burst(float(_skill_data.get("length", 8.0)), float(_skill_data.get("width", 1.9)))
		"rain":
			# Loosed high: each arrow lands somewhere on the marked ground.
			var count := maxi(1, int(_skill_data.get("count", 7)))
			var first := float(_skill_data.get("first_shot", 0.44))
			var gap := float(_skill_data.get("shot_gap", 0.075))
			for i in count:
				if t >= first + gap * float(i) and _once("skill_rain_%d" % i):
					_fire_projectile("rain_arrow", float(_skill_data.get("damage", 17.0)), _rain_direction())
		"multishot":
			if t >= float(_skill_data.get("release_time", 0.46)) and _once("skill_multishot"):
				var count := maxi(1, int(_skill_data.get("count", 5)))
				var spread := float(_skill_data.get("spread", 0.17))
				var damage := float(_skill_data.get("damage", 20.0))
				for i in count:
					var fan := (float(i) - float(count - 1) * 0.5) * spread
					_fire_projectile("arrow", damage, _aim_direction().rotated(Vector3.UP, fan))
		"piercing":
			if t >= float(_skill_data.get("release_time", 0.55)) and _once("skill_pierce"):
				_fire_projectile("arrow", float(_skill_data.get("damage", 46.0)), Vector3.ZERO,
					{"pierce": maxi(1, int(_skill_data.get("pierce", 4)))})
		"explosive":
			if t >= float(_skill_data.get("release_time", 0.56)) and _once("skill_explosive"):
				_fire_projectile("arrow", float(_skill_data.get("damage", 34.0)), Vector3.ZERO, {
					"explode_radius": float(_skill_data.get("radius", 3.0)),
					"explode_damage": float(_skill_data.get("blast_damage", 30.0)),
				})
		"fireball":
			if t >= float(_skill_data.get("release_time", 0.48)) and _once("skill_fireball"):
				_fire_projectile("fireball", float(_skill_data.get("damage", 32.0)), Vector3.ZERO, {
					"explode_radius": float(_skill_data.get("radius", 2.8)),
					"explode_damage": float(_skill_data.get("blast_damage", 28.0)),
				}, Color(1.0, 0.52, 0.18, 1.0))
		"ice_lance":
			if t >= float(_skill_data.get("release_time", 0.46)) and _once("skill_ice"):
				_fire_projectile("ice_lance", float(_skill_data.get("damage", 34.0)), Vector3.ZERO, {
					"slow": float(_skill_data.get("slow", 0.45)),
					"slow_duration": float(_skill_data.get("slow_duration", 3.0)),
				}, Color(0.55, 0.82, 1.0, 1.0))
		"lightning":
			# Marked ground; the storm answers after a short call.
			if _once("skill_lightning_call"):
				var point := _aim_point
				var damage := float(_skill_data.get("damage", 48.0))
				var radius := float(_skill_data.get("radius", 2.8))
				var delay := float(_skill_data.get("delay", 0.38))
				_spawn_ground_mark(point, radius, delay + 0.15)
				_spawn_cast_rune_at(point, rotation.y, _skill_color(Color(0.8, 0.88, 1.0, 1.0)), 0.95, delay + 0.22)
				var lightning_color := _skill_color(Color(0.8, 0.88, 1.0, 1.0))
				get_tree().create_timer(delay).timeout.connect(func() -> void:
					if is_inside_tree():
						_lightning_strike(point, damage, radius, lightning_color)
				)
		"arcane":
			var hit_time := float(_skill_data.get("hit_time", 0.40))
			if t >= hit_time and _once("skill_arcane"):
				var radius := float(_skill_data.get("radius", 3.6))
				_melee_strike(radius, float(_skill_data.get("damage", 40.0)), -1.0)
				_spawn_shockwave(_skill_color(Color(0.72, 0.5, 0.98, 0.9)), radius, 0.6)
				_spawn_arc_slash(_skill_color(Color(0.76, 0.56, 1.0, 0.9)), 1.8, 0.36, 360.0)
		"fan":
			if t >= float(_skill_data.get("release_time", 0.28)) and _once("skill_fan"):
				var count := maxi(1, int(_skill_data.get("count", 5)))
				var spread := float(_skill_data.get("spread", 0.21))
				var damage := float(_skill_data.get("damage", 17.0))
				for i in count:
					var fan := (float(i) - float(count - 1) * 0.5) * spread
					_fire_projectile("dagger", damage, _aim_direction().rotated(Vector3.UP, fan), {}, Color(0.85, 0.88, 0.95, 1.0))
				_spawn_arc_slash(_skill_color(Color(0.88, 0.90, 0.98, 0.9)), 1.25, 0.24, 90.0)
		"poison":
			var hit_time := float(_skill_data.get("hit_time", 0.24))
			if t >= hit_time and _once("skill_poison_hit"):
				_melee_strike(
					float(_skill_data.get("reach", 2.6)),
					float(_skill_data.get("damage", 18.0)),
					float(_skill_data.get("min_dot", 0.0)),
					float(_skill_data.get("poison_damage", 8.0)),
					float(_skill_data.get("poison_duration", 6.0))
				)
				_spawn_arc_slash(_skill_color(Color(0.45, 0.85, 0.4, 0.9)), float(_skill_data.get("reach", 2.6)) * 0.85, 0.26, 120.0)
				_spawn_shockwave(_skill_color(Color(0.4, 0.85, 0.35, 0.6)), float(_skill_data.get("reach", 2.6)) * 0.6, 0.3)
		"foxfire_bolt":
			if t >= float(_skill_data.get("release_time", 0.34)) and _once("skill_foxbolt"):
				_fire_projectile("wisp", float(_skill_data.get("damage", 36.0)), Vector3.ZERO, {}, Color(1.0, 0.62, 0.3, 1.0))
		"clone":
			if t >= float(_skill_data.get("release_time", 0.4)) and _once("skill_clone"):
				_spawn_clone(
					float(_skill_data.get("clone_duration", 5.0)),
					float(_skill_data.get("radius", 8.0))
				)
		"orbs":
			if t >= 0.3 and _once("skill_orbs"):
				_spawn_orbs(
					float(_skill_data.get("count", 3)),
					float(_skill_data.get("damage", 14.0)),
					float(_skill_data.get("orb_interval", 0.55)),
					float(_skill_data.get("orb_duration", 5.0))
				)
		"heal":
			# The HUD applies the vitals; the visuals live here so the mend has
			# a body: green motes climbing out of the ground.
			if _once("skill_motes"):
				_spawn_motes(Color(0.55, 0.95, 0.55, 1.0), 10, 0.9, "rise")
		"mana":
			# Focus: blue motes drift down and settle into the chest.
			if _once("skill_motes"):
				_spawn_motes(Color(0.5, 0.75, 1.0, 1.0), 10, 0.9, "converge")
		"recall":
			# Returning to the well: a column of gold light around the hero.
			if _once("skill_recall_fx"):
				_spawn_recall_beam()
		"bash":
			# Rampart Bash: the shoulder lands mid-charge and staggers the front.
			var bash_time := float(_skill_data.get("hit_time", 0.34))
			if t >= bash_time and _once("skill_bash"):
				var bash_reach := float(_skill_data.get("reach", 3.3))
				_melee_strike(bash_reach, float(_skill_data.get("damage", 40.0)), float(_skill_data.get("min_dot", 0.2)))
				_stagger_in_arc(
					bash_reach + 0.3,
					float(_skill_data.get("slow", 0.35)),
					float(_skill_data.get("slow_duration", 2.4))
				)
				_spawn_rampart_bash_fx(bash_reach, _skill_color())
		"pierce_line":
			# Skewer Lunge: a narrow, long thrust lane that leaves the struck bleeding.
			var thrust_time := float(_skill_data.get("hit_time", 0.32))
			if t >= thrust_time and _once("skill_pierce_line"):
				_pierce_lane_strike(
					float(_skill_data.get("length", 6.4)),
					float(_skill_data.get("width", 1.25)),
					float(_skill_data.get("damage", 56.0)),
					float(_skill_data.get("bleed_damage", 6.0)),
					float(_skill_data.get("bleed_duration", 5.0))
				)
		"crescent_fan":
			# Sunforged Crescent: three burning arcs thrown from one wide sweep.
			var crescent_time := float(_skill_data.get("hit_time", 0.36))
			if t >= crescent_time and _once("skill_crescent"):
				_sunforged_crescent_strike()
		"snare_shot":
			if t >= float(_skill_data.get("release_time", 0.46)) and _once("skill_snare"):
				_fire_projectile("arrow", float(_skill_data.get("damage", 30.0)), Vector3.ZERO, {
					"slow": float(_skill_data.get("slow", 0.4)),
					"slow_duration": float(_skill_data.get("slow_duration", 4.0)),
				}, _skill_color())
				var snare_point := _skill_ground_point(16.0, 7.0)
				_spawn_snare_fx(
					snare_point,
					float(_skill_data.get("radius", 2.0)),
					float(_skill_data.get("slow_duration", 4.0)),
					_skill_color()
				)
		"ricochet":
			if t >= float(_skill_data.get("release_time", 0.48)) and _once("skill_ricochet"):
				_ricochet_strike(
					float(_skill_data.get("damage", 32.0)),
					maxi(1, int(_skill_data.get("jumps", 4))),
					float(_skill_data.get("jump_range", 7.5)),
					float(_skill_data.get("falloff", 0.82))
				)
		"dive_shot":
			var dive_time := float(_skill_data.get("hit_time", 0.36))
			if t >= dive_time and _once("skill_hawk"):
				var dive_point := _skill_ground_point(float(_skill_data.get("aim_range", 11.0)), 6.0)
				_spawn_hawk_dive(
					dive_point,
					float(_skill_data.get("radius", 2.9)),
					float(_skill_data.get("damage", 46.0)),
					float(_skill_data.get("delay", 0.42)),
					float(_skill_data.get("slow", 0.5)),
					float(_skill_data.get("slow_duration", 2.5)),
					_skill_color()
				)
		"frost_nova":
			var nova_time := float(_skill_data.get("hit_time", 0.36))
			if t >= nova_time and _once("skill_nova"):
				_frost_nova_strike(
					float(_skill_data.get("radius", 4.2)),
					float(_skill_data.get("damage", 40.0)),
					float(_skill_data.get("slow", 0.4)),
					float(_skill_data.get("slow_duration", 3.5)),
					maxi(4, int(_skill_data.get("shards", 16))),
					_skill_color()
				)
		"flame_wall":
			if t >= float(_skill_data.get("hit_time", 0.42)) and _once("skill_wall"):
				_raise_flame_wall()
		"chain_bolt":
			if t >= float(_skill_data.get("delay", 0.34)) and _once("skill_chain"):
				_chain_tempest_strike(
					float(_skill_data.get("damage", 44.0)),
					maxi(1, int(_skill_data.get("jumps", 5))),
					float(_skill_data.get("jump_range", 6.5)),
					float(_skill_data.get("falloff", 0.85)),
					float(_skill_data.get("range", 14.0)),
					float(_skill_data.get("stagger", 0.5)),
					_skill_color()
				)
		"poison_cloud":
			if t >= float(_skill_data.get("release_time", 0.38)) and _once("skill_cloud"):
				_throw_venom_mist()
		"rend_combo":
			# Eviscerate: four quick crossing cuts, each opening the same wound.
			var rend_hits := maxi(1, int(_skill_data.get("hits", 4)))
			var rend_first := float(_skill_data.get("hit_time", 0.16))
			var rend_gap := float(_skill_data.get("hit_gap", 0.15))
			var rend_reach := float(_skill_data.get("reach", 2.7))
			var rend_damage := float(_skill_data.get("damage", 16.0))
			var rend_min_dot := float(_skill_data.get("min_dot", 0.0))
			for i in rend_hits:
				if t >= rend_first + rend_gap * float(i) and _once("skill_rend_%d" % i):
					_melee_strike(
						rend_reach,
						rend_damage,
						rend_min_dot,
						float(_skill_data.get("poison_damage", 7.0)),
						float(_skill_data.get("poison_duration", 5.0))
					)
					_spawn_rend_cut(i % 2 == 0, _skill_color())
		"execute":
			var exec_time := float(_skill_data.get("hit_time", 0.44))
			if t >= exec_time and _once("skill_execute"):
				_execute_strike(
					float(_skill_data.get("reach", 3.1)),
					float(_skill_data.get("damage", 48.0)),
					float(_skill_data.get("min_dot", 0.1)),
					float(_skill_data.get("bonus", 0.7)),
					float(_skill_data.get("threshold", 0.3)),
					float(_skill_data.get("threshold_multiplier", 2.0)),
					_skill_color()
				)
		"fox_guard":
			if _once("skill_fox_ward"):
				_spawn_fox_ward_fx(_skill_color(), 3, 1.25, 1.05)
		"lantern":
			if _once("skill_lantern"):
				_spawn_soul_lantern_fx(_skill_color(), _skill_duration + 0.55)
				_spawn_motes(_skill_color(), 10, 1.0, "converge")
		"hex":
			if t >= float(_skill_data.get("hit_time", 0.42)) and _once("skill_hex"):
				_kitsune_hex_strike()

func is_skill_active() -> bool:
	return _skill_active

func is_guarding() -> bool:
	return _guard_time > 0.0

func _apply_weapon_visibility() -> void:
	for id in _combat_nodes:
		(_combat_nodes[id] as Node3D).visible = id == equipped_weapon
	_torch_rig.visible = _torch_on
	_apply_offhand_visibility()

func _apply_offhand_visibility() -> void:
	var visible_offhand := show_offhand and offhand_in_use()
	for id in _offhand_nodes:
		var node := _offhand_nodes[id] as Node3D
		node.visible = visible_offhand and id == equipped_offhand
	if _offhand_lantern != null:
		var lamp := _offhand_lantern.get_node_or_null("FireLight") as OmniLight3D
		if lamp != null:
			lamp.visible = visible_offhand and equipped_offhand == "lantern"
	if _offhand_charm != null:
		var glow := _offhand_charm.get_node_or_null("CharmGlow") as OmniLight3D
		if glow != null:
			glow.visible = visible_offhand and equipped_offhand == "charm"

func update_trail_tip() -> void:
	var node := _combat_nodes.get(equipped_weapon) as Node3D
	if node != null:
		_blade_trail.set_tip(node, _trail_tip_offsets.get(equipped_weapon, Vector3(0.0, 0.7, 0.0)))

func get_weapon_data(weapon_id := "") -> Dictionary:
	var id := weapon_id if not weapon_id.is_empty() else equipped_weapon
	return WeaponLibrary.WEAPONS.get(id, {})

## The active class's control and combat identity. Falls back to the sword so a
## malformed save can never leave the hero without a drive profile.
func class_style() -> Dictionary:
	return CLASS_STYLE.get(equipped_weapon, CLASS_STYLE["sword"])

func class_passive_text() -> String:
	return str(class_style().get("passive", ""))

func is_evading() -> bool:
	return _dodge_invuln > 0.0

func can_attack() -> bool:
	return not _attack_active and not _skill_active and _dash_time <= 0.0 \
		and _dodge_time <= 0.0 and _attack_cooldown <= 0.0 and not movement_locked

## A class-shaped evade. The knight takes a braced step, the hunter backsteps,
## the invoker blinks, the assassin rolls and the foxcaller glides on embers.
## Each profile owns its distance, duration, i-frames and recovery so the same
## key produces a genuinely different defensive tool.
func dodge() -> bool:
	if _start_dodge():
		return true
	# Pressing Q during the committed part of a swing is remembered; it fires
	# the moment the attack reaches its cancel window.
	if _attack_active and not _skill_active and not movement_locked:
		_dodge_buffer = ATTACK_BUFFER_TIME
		return true
	return false

func _start_dodge() -> bool:
	if _skill_active or movement_locked:
		return false
	if _attack_active and not _can_cancel_attack():
		return false
	if _dodge_time > 0.0 or _dodge_cooldown > 0.0:
		return false
	if _attack_active:
		_cancel_attack()
	_dodge_buffer = 0.0
	var style := class_style()
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_relative_direction(input)
	if input.length_squared() < 0.001:
		# Standing still: fall away from the aim mark so a backstep reads as an
		# evade instead of a random hop.
		direction = -_aim_direction()
		if direction.length_squared() < 0.001:
			direction = global_transform.basis.z
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		direction = Vector3.BACK
	_dodge_direction = direction.normalized()
	_dodge_duration = maxf(float(style["dodge_time"]), 0.05)
	_dodge_time = _dodge_duration
	_dodge_kind = str(style["dodge"])
	_dodge_invuln = maxf(float(style["dodge_iframes"]), 0.0)
	_dodge_cooldown = maxf(float(style["dodge_cooldown"]), _dodge_duration)
	_guard_time = 0.0
	rotation.y = atan2(-_dodge_direction.x, -_dodge_direction.z)
	_dash_direction = _dodge_direction
	_spawn_dodge_fx(style)
	return true

func attack() -> bool:
	if _start_attack():
		return true
	# Not quite ready: remember the press for a beat so it fires the instant the
	# swing/cooldown clears. A locked hero (cutscene, skill) must not queue, but
	# a press during a dodge is welcome to wait for the recovery.
	if movement_locked or _skill_active:
		return false
	_attack_buffer = ATTACK_BUFFER_TIME
	return true

## Begins a swing if the hero is free to act. Split out from `attack()` so the
## buffered press can replay the exact same start path without recursion.
func _start_attack() -> bool:
	if not can_attack():
		return false
	var data := get_weapon_data()
	if data.is_empty():
		return false

	var style := class_style()
	var chain := maxi(1, int(style["combo"]))
	# Pressing again inside the window advances the chain; letting it lapse
	# starts a fresh opener. The finisher is the last step of the chain.
	if _combo_window > 0.0:
		_combo_index = (_combo_index + 1) % chain
	else:
		_combo_index = 0

	_attack_buffer = 0.0
	_attack_active = true
	_attack_time = 0.0
	_attack_duration = float(data["anim_duration"])
	_attack_cooldown = float(data["cooldown"]) * float(style["cooldown"])
	_combo_window = _attack_duration + float(style["combo_window"])
	_event_flags.clear()
	_wisp_remaining = 0
	_wisp_power = 12.0

	_face_aim_point()
	if not _has_aim:
		_face_nearest_target(float(data["range"]))
	var trail_color: Color = data["trail_color"]
	if trail_color.a > 0.01 and equipped_weapon != "staff":
		_blade_trail.begin(trail_color, _attack_duration * 0.9)
	if equipped_weapon == "staff":
		_spawn_cast_rune(_skill_color(Color(0.74, 0.52, 0.98, 1.0)), 0.72, _attack_duration + 0.2)
	attack_started.emit(equipped_weapon)
	return true

## A swing may be cancelled into a class evade once its strike beat has landed,
## so a committed attack never traps the player in recovery. The cancel point is
## late enough that the hit, trail and pose have all read.
func _can_cancel_attack() -> bool:
	if not _attack_active:
		return true
	return _attack_time >= _attack_duration * DODGE_CANCEL_POINT

## Ends a swing early for a dodge. The hit events already fired are kept; only
## the unused recovery tail is discarded.
func _cancel_attack() -> void:
	_attack_active = false
	_attack_time = 0.0
	_hit_stop = 0.0
	_wisp_remaining = 0
	_attack_buffer = 0.0
	_blade_trail.end_trail()
	attack_finished.emit(equipped_weapon)

func _update_attack(delta: float) -> void:
	if not _attack_active:
		return
	# A few frames of local hit-stop on contact: the swing, the trail and the
	# pose all freeze at the moment of impact, then release. This is the single
	# cheapest way to make a hit feel like it has weight, and it never touches
	# the global clock or other actors.
	if _hit_stop > 0.0:
		_hit_stop = maxf(0.0, _hit_stop - delta)
		return
	_attack_time += delta
	var t := clampf(_attack_time / maxf(_attack_duration, 0.01), 0.0, 1.0)
	_trigger_attack_event(t)
	if _attack_time >= _attack_duration:
		_finish_attack()

func _finish_attack() -> void:
	_attack_active = false
	_attack_time = 0.0
	_wisp_remaining = 0
	_blade_trail.end_trail()
	attack_finished.emit(equipped_weapon)

func _trigger_attack_event(t: float) -> void:
	var finisher := _is_combo_finisher()
	if finisher and _once("combo_finisher_signal"):
		combo_finisher.emit(equipped_weapon)
	match equipped_weapon:
		"sword":
			if t >= 0.36 and _once("sword_hit"):
				var reach := 3.4 if finisher else (3.0 if _combo_index == 1 else 2.9)
				var damage := 44.0 if finisher else (34.0 if _combo_index == 1 else 30.0)
				var min_dot := 0.34 if finisher else (0.18 if _combo_index == 1 else 0.12)
				_melee_strike(reach, damage, min_dot)
				# A visible crescent at the impact beat sells the sword's arc.
				_spawn_arc_slash(_skill_color(Color(1.0, 0.80, 0.42, 0.85)), reach * 0.82, 0.26, 150.0 if finisher else 110.0)
				if finisher:
					_spawn_shockwave(_skill_color(Color(1.0, 0.84, 0.46, 0.9)), 3.0, 0.5)
					_spawn_ward_ring(Color(1.0, 0.9, 0.62, 0.85), 0.42)
		"dagger":
			if t >= 0.2 and _once("dagger_hit_1"):
				_melee_strike(2.2, 13.0 if _combo_index == 0 else 15.0, 0.0)
			if t >= 0.58 and _once("dagger_hit_2"):
				_melee_strike(2.4, 15.0 if _combo_index == 0 else 17.0, 0.0)
			if finisher and t >= 0.82 and _once("dagger_finisher"):
				_melee_strike(2.8, 14.0, 0.3)
				_spawn_speed_lines()
		"staff":
			# Normal/M1 attack launches a long-range, gently homing arcane bolt
			# from the mage's glowing orb hand; the combo finisher fires a spread.
			if t >= 0.50 and _once("staff_bolt"):
				var bolt_color := Color(0.76, 0.54, 0.98, 1.0)
				var damage := 28.0 if _combo_index == 0 else (32.0 if _combo_index == 1 else 38.0)
				var direction := _aim_direction_3d(1.05, 0.95)
				var homing := {"homing": 5.5}
				if finisher:
					_fire_projectile("bolt", damage + 6.0, direction, homing, bolt_color)
					_fire_projectile("bolt", 20.0, direction.rotated(Vector3.UP, 0.13), homing, Color(0.90, 0.72, 1.0, 1.0))
					_fire_projectile("bolt", 20.0, direction.rotated(Vector3.UP, -0.13), homing, Color(0.90, 0.72, 1.0, 1.0))
					_spawn_ward_ring(bolt_color, 0.42)
				else:
					_fire_projectile("bolt", damage, direction, homing, bolt_color)
		"bow":
			if t >= 0.56 and _once("bow_release"):
				if finisher:
					_fire_projectile("arrow", 40.0, Vector3.ZERO, {"pierce": 1}, Color(1.0, 0.86, 0.42, 1.0))
					_spawn_speed_lines()
				else:
					_fire_projectile("arrow", 26.0 if _combo_index == 0 else 30.0)
		"kitsune":
			if t >= 0.32 and _once("kitsune_cast"):
				if finisher:
					_wisp_power = 12.0
					_wisp_remaining = 5
					_spawn_ward_ring(Color(0.6, 0.98, 0.9, 0.8), 0.45)
				else:
					_wisp_power = 9.0 if _combo_index == 0 else 11.0
					_wisp_remaining = 3
				_wisp_timer = 0.0

func _is_combo_finisher() -> bool:
	var chain := maxi(1, int(class_style()["combo"]))
	return chain > 1 and _combo_index >= chain - 1

func _once(flag: String) -> bool:
	if _event_flags.has(flag):
		return false
	_event_flags[flag] = true
	return true

func _update_wisps(delta: float) -> void:
	if _wisp_remaining <= 0:
		return
	_wisp_timer -= delta
	if _wisp_timer > 0.0:
		return
	_wisp_remaining -= 1
	_wisp_timer = _wisp_gap
	_fire_projectile("wisp", _wisp_power)

## Spirit Orbs: three little spirits circle the hero and take turns spitting an
## ember at the nearest foe, outliving the cast that summoned them.
func _update_orbs(delta: float) -> void:
	if _orb_nodes.is_empty():
		return
	_orb_life -= delta
	if _orb_life <= 0.0:
		for orb in _orb_nodes:
			if is_instance_valid(orb):
				orb.queue_free()
		_orb_nodes.clear()
		_orb_root = null
		return
	if _orb_root != null and is_instance_valid(_orb_root):
		_orb_root.rotation.y += 1.8 * delta
	_orb_timer -= delta
	if _orb_timer > 0.0:
		return
	_orb_timer = _orb_gap
	_orb_index += 1
	_fire_projectile("wisp", _orb_power, Vector3.ZERO, {}, Color(1.0, 0.62, 0.3, 1.0))

func _melee_strike(reach: float, damage: float, min_dot: float, poison_damage := 0.0, poison_duration := 0.0) -> void:
	var forward := -global_transform.basis.z
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("melee")
	var lingering := (poison_damage + (_weapon_power + _buff_power) * 0.25) * offhand_damage_multiplier("melee")
	var spark_at := Vector3.ZERO
	var struck := false
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate.has_method("take_damage"):
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		var offset: Vector3 = candidate.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > reach:
			continue
		if distance > 0.01 and forward.dot(offset / distance) < min_dot:
			continue
		candidate.take_damage(dealt, global_position + Vector3(0.0, 1.0, 0.0))
		if poison_damage > 0.0 and candidate.has_method("apply_poison"):
			candidate.call("apply_poison", lingering, poison_duration, global_position)
		if not struck:
			struck = true
			var hit_node := candidate as Node3D
			spark_at = hit_node.global_position + Vector3(0.0, 0.9, 0.0) if hit_node != null else global_position + forward * 0.8
		enemy_hit.emit(candidate, dealt)
	if struck:
		var spark_color: Color = get_weapon_data().get("trail_color", Color(1.0, 0.78, 0.42, 1.0))
		_spawn_impact_sparks(spark_at, Color(spark_color.r, spark_color.g, spark_color.b))
		if _attack_active:
			var stop := _hit_stop_time() + (0.03 if _is_combo_finisher() else 0.0)
			_hit_stop = maxf(_hit_stop, stop)

## Heavier weapons hold the impact a beat longer than a dagger flick.
func _hit_stop_time() -> float:
	match equipped_weapon:
		"staff":
			return 0.09
		"sword":
			return 0.065
		"dagger":
			return 0.045
		"kitsune":
			return 0.055
		"bow":
			return 0.05
	return 0.05

## Earth Splitter's furrow: a committed straight line ahead of the hero, hit by
## length and width rather than a facing cone.
func _line_strike(length: float, width: float, damage: float) -> void:
	var forward := _aim_direction()
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("melee")
	var spark_at := Vector3.ZERO
	var struck := false
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - global_position
		offset.y = 0.0
		var along := forward.dot(offset)
		if along < 0.0 or along > length:
			continue
		var lateral := (offset - forward * along).length()
		if lateral > width * 0.5:
			continue
		var hit_node := candidate as Node3D
		hit_node.take_damage(dealt, global_position + Vector3(0.0, 1.0, 0.0))
		if not struck:
			struck = true
			spark_at = hit_node.global_position + Vector3(0.0, 0.9, 0.0)
		enemy_hit.emit(candidate, dealt)
	_spawn_furrow(length, width)
	if struck:
		_spawn_impact_sparks(spark_at, Color(0.95, 0.66, 0.3))

## The visual half of Earth Splitter: a jagged, glowing seam torn through the
## ground rather than a single plank. Short offset slabs and hot cracks tile the
## length, tapering at both ends.
func _spawn_furrow(length: float, width: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var center := global_position + forward * (length * 0.5)
	center.y = 0.05
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = center
	root.look_at(center + forward, Vector3.UP)

	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.30, 0.22, 0.14, 0.95)
	soil.roughness = 1.0
	soil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ember := _fx_material(Color(1.0, 0.62, 0.26), 0.9, 0.95)
	# A dark connecting strand keeps the torn slabs reading as one continuous
	# crack rather than loose cobbles.
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(maxf(width * 0.10, 0.05), 0.035, length * 0.98)
	base.mesh = base_mesh
	base.material_override = soil
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.position = Vector3(0.0, 0.005, 0.0)
	root.add_child(base)
	var chunks := 11
	for i in chunks:
		var u := float(i) / float(maxi(1, chunks - 1))
		var taper := 0.35 + 0.65 * sin(PI * u)
		var along := lerpf(-length * 0.5, length * 0.5, u)
		var side := sin(u * PI * 3.0) * width * 0.07 + randf_range(-width * 0.10, width * 0.10)
		var lean := randf_range(-0.30, 0.30)
		var lip := MeshInstance3D.new()
		var lip_mesh := BoxMesh.new()
		lip_mesh.size = Vector3(
			width * randf_range(0.10, 0.18) * taper,
			randf_range(0.05, 0.10),
			length / float(chunks) * randf_range(1.35, 1.75)
		)
		lip.mesh = lip_mesh
		lip.material_override = soil
		lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lip.position = Vector3(side, randf_range(-0.005, 0.015), along)
		lip.rotation.y = lean
		root.add_child(lip)

		var core := MeshInstance3D.new()
		var core_mesh := BoxMesh.new()
		core_mesh.size = Vector3(maxf(width * 0.045 * taper, 0.015), 0.02, length / float(chunks) * 1.0)
		core.mesh = core_mesh
		core.material_override = ember
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.position = Vector3(side, 0.045, along)
		core.rotation.y = lean
		root.add_child(core)

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(soil, "albedo_color:a", 0.0, 0.7)
	tween.tween_property(ember, "albedo_color:a", 0.0, 0.72)
	tween.chain().tween_callback(root.queue_free)

## Lightning Strike: a white pillar cracks down on the marked ground, flashes,
## and hammers everything near it.
func _lightning_strike(point: Vector3, damage: float, radius: float, tint := Color(0.80, 0.90, 1.0, 1.0)) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("spell")
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = point

	# Ground scorch mark (realistic impact).
	var scorch := MeshInstance3D.new()
	var scorch_mesh := CylinderMesh.new()
	scorch_mesh.top_radius = radius * 0.55
	scorch_mesh.bottom_radius = radius * 0.7
	scorch_mesh.height = 0.04
	scorch_mesh.radial_segments = 14
	scorch.mesh = scorch_mesh
	var scorch_mat := StandardMaterial3D.new()
	scorch_mat.albedo_color = Color(0.07, 0.07, 0.09, 0.9)
	scorch_mat.roughness = 1.0
	scorch.material_override = scorch_mat
	scorch.position = Vector3(0, 0.02, 0)
	root.add_child(scorch)

	# Jagged main bolt + branches.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var segments := 9
	var prev := Vector3(rng.randf_range(-0.35, 0.35), 14.0, rng.randf_range(-0.35, 0.35))
	for i in range(1, segments + 1):
		var t := float(i) / float(segments)
		var next := Vector3(rng.randf_range(-0.35, 0.35) * (1.0 - t * 0.6), lerpf(14.0, 0.0, t), rng.randf_range(-0.35, 0.35) * (1.0 - t * 0.6))
		if i == segments:
			next = Vector3.ZERO
		var mid := (prev + next) * 0.5
		var seg_len := prev.distance_to(next)
		var bolt := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.06
		bm.bottom_radius = 0.1
		bm.height = maxf(seg_len, 0.05)
		bm.radial_segments = 5
		bolt.mesh = bm
		bolt.material_override = _fx_material(tint, 2.4, 0.95)
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.position = mid
		bolt.look_at(root.global_position + next, Vector3.UP)
		bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		root.add_child(bolt)

		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.035
		cm.height = maxf(seg_len, 0.05)
		cm.radial_segments = 4
		core.mesh = cm
		core.material_override = _fx_material(Color(1.0, 1.0, 1.0), 3.2, 1.0)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.position = mid
		core.look_at(root.global_position + next, Vector3.UP)
		core.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		root.add_child(core)

		if i % 2 == 0 and i < segments - 1:
			var bdir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.3, 0.1), rng.randf_range(-1.0, 1.0)).normalized()
			var bend := next + bdir * rng.randf_range(0.7, 1.6)
			var bmid := (next + bend) * 0.5
			var blen := next.distance_to(bend)
			var br := MeshInstance3D.new()
			var brm := CylinderMesh.new()
			brm.top_radius = 0.012
			brm.bottom_radius = 0.035
			brm.height = maxf(blen, 0.05)
			brm.radial_segments = 4
			br.mesh = brm
			br.material_override = _fx_material(tint.lightened(0.25), 1.8, 0.75)
			br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			br.position = bmid
			br.look_at(root.global_position + bend, Vector3.UP)
			br.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			root.add_child(br)
		prev = next

	# Impact flash / glow.
	var flash := _fx_glow_quad(radius * 1.8, tint.lightened(0.35), 0.85, 2.0)
	flash.rotation.x = -PI * 0.5
	flash.position = Vector3(0, 0.05, 0)
	root.add_child(flash)
	var flash2 := _fx_glow_quad(radius * 0.8, Color(1, 1, 1), 0.95, 2.5)
	flash2.rotation.x = -PI * 0.5
	flash2.position = Vector3(0, 0.06, 0)
	root.add_child(flash2)

	var light := OmniLight3D.new()
	light.light_color = tint.lightened(0.25)
	light.light_energy = 4.5
	light.omni_range = radius * 3.0
	light.position = Vector3(0, 1.6, 0)
	light.shadow_enabled = false
	root.add_child(light)

	if VFXKit.enabled():
		VFXKit.impact(get_parent(), point, tint, 1.1, {"dust": true, "embers": false, "sparks": true, "big": false})
		VFXKit.dust(get_parent(), point + Vector3(0, 0.1, 0), Color(0.28, 0.28, 0.32, 0.7), {"amount": 10, "radius": radius * 0.5, "lifetime": 0.7, "spread": 0.8})

	_play_sfx("lightning", -4.0, randf_range(0.95, 1.08))

	var tween := root.create_tween()
	tween.tween_interval(0.16)
	tween.tween_callback(func():
		light.light_energy = 0.8
	)
	tween.tween_interval(0.28)
	tween.tween_callback(root.queue_free)

	_area_strike(point, radius, dealt, "spell")

func _rain_direction() -> Vector3:
	var radius := float(_skill_data.get("radius", 3.2))
	var offset := Vector3(randf_range(-radius, radius) * 0.8, 0.0, randf_range(-radius, radius) * 0.8)
	var goal := (_aim_point + offset)
	goal.y = 0.0
	var origin := _left_hand.global_position
	var flat := goal - origin
	flat.y = 0.0
	var distance := flat.length()
	# Rain arrows fall at gravity 16 while flying 20 m/s: aim the launch above
	# the mark so the drop lands the shaft on it.
	var lift := clampf(distance * distance * 16.0 / (2.0 * 20.0 * 20.0), 1.0, 4.0)
	var direction := (goal - origin + Vector3(0.0, lift + 0.4, 0.0)).normalized()
	if direction.length_squared() < 0.01:
		direction = Vector3.UP
	return direction

## Illusion Clone: a living copy of the hero stands in the road and nearby
## enemies argue with it instead of the hero, for a while. The clone is a real
## duplicate of the dressed rig, not a floating capsule: it keeps its class
## outfit, weapon and current pose, tinted like foxfire.
func _spawn_clone(duration: float, radius: float, offset := Vector3.ZERO, tint := Color(0.62, 1.0, 0.9, 1.0)) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var clone := ILLUSION_CLONE.new() as Node3D
	parent.add_child(clone)
	var rotated_offset := Basis(Vector3.UP, rotation.y) * offset
	var spot := global_position + _aim_direction() * 1.3 + rotated_offset
	spot.y = global_position.y + 0.02
	clone.global_position = spot
	clone.rotation.y = rotation.y
	if clone.has_method("setup"):
		clone.call("setup", self, duration, tint)
	# Each second of the illusion, pull aggro from everything in reach.
	var elapsed := 0.0
	while elapsed < duration and is_inside_tree():
		var wait := minf(1.0, duration - elapsed)
		await get_tree().create_timer(wait).timeout
		if not is_inside_tree() or not is_instance_valid(clone):
			return
		elapsed += wait
		var point := clone.global_position
		for candidate in _hostiles():
			if not is_instance_valid(candidate) or not candidate is Node3D:
				continue
			if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
				continue
			if candidate.has_method("distract") and (candidate as Node3D).global_position.distance_to(point) <= radius:
				candidate.call("distract", point, 1.5)
	if is_instance_valid(clone):
		clone.queue_free()

## Spirit Orbs: a small orbit of embers that circles the hero and takes turns
## spitting foxfire at whatever comes close. They outlive the cast.
func _spawn_orbs(count: int, damage: float, interval: float, duration: float) -> void:
	for orb in _orb_nodes:
		if is_instance_valid(orb):
			orb.queue_free()
	_orb_nodes.clear()
	_orb_root = null
	_orb_power = damage
	_orb_gap = maxf(interval, 0.2)
	_orb_timer = 0.0
	_orb_life = duration
	_orb_index = 0
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(0.0, 1.05, 0.0)
	_orb_root = root
	var color := Color(1.0, 0.62, 0.3, 1.0)
	for i in maxi(1, count):
		var orb := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.13
		mesh.height = 0.26
		mesh.radial_segments = 8
		mesh.rings = 5
		orb.mesh = mesh
		# Additive core plus a camera-facing halo so the orbiting spell reads as
		# motes of foxfire rather than shiny beads.
		var material := _fx_material(color, 0.9, 0.95)
		orb.material_override = material
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var halo := _fx_glow_quad(0.6, color, 0.45, 0.55)
		orb.add_child(halo)
		var ring_angle := TAU * (float(i) / float(maxi(1, count))) + 0.35
		orb.position = Vector3(cos(ring_angle) * 0.85, 0.0, sin(ring_angle) * 0.85)
		root.add_child(orb)
		_orb_nodes.append(orb)

## Every damageable target the hero may strike: practice dummies, wild monsters
## and the named elite all answer the same call, so one hit path serves the whole
## Reach.
func _hostiles() -> Array:
	var result := []
	for group in ["training_dummy", "enemy"]:
		for node in get_tree().get_nodes_in_group(group):
			if not result.has(node):
				result.append(node)
	return result

func _spawn_shockwave(color: Color, radius: float, duration: float) -> void:
	_spawn_shockwave_at(
		global_position + (-global_transform.basis.z) * 0.7 + Vector3(0.0, 0.08, 0.0),
		color, radius, duration
	)

func _spawn_shockwave_at(center: Vector3, color: Color, radius: float, duration: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var wave := SHOCKWAVE.new()
	parent.add_child(wave)
	wave.global_position = Vector3(center.x, center.y + 0.08, center.z)
	wave.setup(color, radius, duration)

# ---------------------------------------------------------------------------
# Skill visual effects
# ---------------------------------------------------------------------------

func _skill_shape_key() -> String:
	# Per-skill shape signatures (second-pass VFX identity). Falls back by effect/school.
	if not _skill_active:
		return "circle"
	var sid := str(_skill_data.get("id", ""))
	match sid:
		"windstep", "dash_strike", "shadowstep", "shadow_dash", "fox_dash", "hawks_dive":
			return "arrow"
		"bulwark", "aegis", "rampart_bash", "fox_ward":
			return "shield"
		"vanguard_arc", "whirlwind_slash", "sunforged_crescent", "sword_wave":
			return "crescent"
		"earth_splitter", "spirit_slam":
			return "cross"
		"skewer_lunge", "piercing_arrow", "ice_lance", "trueshot":
			return "diamond"
		"sovereign_verdict", "arcane_cataclysm", "coup_de_grace", "nine_tail_requiem":
			return "star"
		"rain_of_arrows", "starfall", "multishot", "ricochet_shot", "explosive_arrow", "hamstring_shot":
			return "hex"
		"fireball", "cinder_wall", "foxfire_bolt", "foxfire":
			return "flame"
		"lightning_strike", "chain_tempest":
			return "bolt"
		"arcane_explosion", "rime_nova", "spirit_orbs":
			return "nova"
		"mend", "spirit_mend", "soul_lantern", "fox_recall":
			return "halo"
		"poison_blade", "venom_mist", "thistle_flurry", "eviscerate":
			return "thorn"
		"smoke_veil", "illusion_clone", "kitsune_hex", "thousand_shadows":
			return "spiral"
		"twin_strike", "fan_of_knives", "steady_aim":
			return "tri"
	var effect := str(_skill_data.get("effect", ""))
	match effect:
		"dash", "dash_strike", "aoe_dash":
			return "arrow"
		"block", "invulnerable":
			return "shield"
		"heal", "hot":
			return "halo"
		"lightning":
			return "bolt"
		"fireball", "aoe_dot":
			return "flame"
		"poison", "poison_aoe":
			return "thorn"
	return "circle"

## The color a skill should wear: its school's hue when it has one, otherwise
## the trail color of whatever is in hand.
func _skill_color(fallback := Color(0.9, 0.85, 0.6, 1.0)) -> Color:
	# A talent may carry its own signature hue (rime blue, venom green, hex
	# violet); otherwise it borrows the school's colour.
	if _skill_active and _skill_data.has("color"):
		var own: Variant = _skill_data.get("color")
		if own is Color and (own as Color).a > 0.01:
			return own as Color
	if _skill_active:
		var school: Dictionary = SKILL_LIBRARY.school(str(_skill_data.get("school", "")))
		if school.has("color"):
			var scolor: Color = school["color"]
			if scolor.a > 0.01:
				return scolor
	var weapon := get_weapon_data()
	if weapon.has("trail_color"):
		var trail: Color = weapon["trail_color"]
		if trail.a > 0.01:
			return trail
	return fallback

var _fx_noise_tex: Texture2D
var _fx_rune_tex: Texture2D

var _fx_style_tex := {}

func _fx_style_key() -> String:
	if not _skill_active:
		return "arcane"
	var sid := str(_skill_data.get("id", ""))
	var effect := str(_skill_data.get("effect", ""))
	var school := str(_skill_data.get("school", ""))
	if sid.find("fire") != -1 or sid.find("cinder") != -1 or sid.find("sun") != -1 or effect in ["fireball", "aoe_dot"]:
		return "fire"
	if sid.find("ice") != -1 or sid.find("rime") != -1 or sid.find("frost") != -1 or sid.find("freeze") != -1:
		return "ice"
	if sid.find("lightning") != -1 or sid.find("storm") != -1 or sid.find("tempest") != -1 or sid.find("thunder") != -1 or effect == "lightning":
		return "lightning"
	if sid.find("poison") != -1 or sid.find("venom") != -1 or sid.find("toxic") != -1 or effect in ["poison", "poison_aoe"]:
		return "poison"
	if sid.find("heal") != -1 or sid.find("mend") != -1 or sid.find("ward") != -1 or sid.find("aegis") != -1 or effect in ["heal", "hot", "block", "invulnerable"]:
		return "holy"
	if sid.find("shadow") != -1 or sid.find("smoke") != -1 or sid.find("hex") != -1 or sid.find("illusion") != -1:
		return "shadow"
	if sid.find("earth") != -1 or sid.find("stone") != -1 or sid.find("rampart") != -1 or sid.find("bulwark") != -1:
		return "stone"
	if sid.find("wind") != -1 or sid.find("gale") != -1 or sid.find("dash") != -1 or sid.find("step") != -1:
		return "wind"
	if sid.find("arrow") != -1 or sid.find("shot") != -1 or sid.find("rain") != -1 or sid.find("starfall") != -1 or school == "bow":
		return "nature"
	if school == "dagger":
		return "shadow"
	if school == "staff":
		return "arcane"
	return "arcane"

func _fx_noise_texture() -> Texture2D:
	# Backward-compatible default texture.
	return _fx_style_texture("arcane")

func _fx_rune_texture() -> Texture2D:
	if _fx_rune_tex != null:
		return _fx_rune_tex
	_fx_rune_tex = _fx_style_texture("rune")
	return _fx_rune_tex

func _fx_style_texture(style: String) -> Texture2D:
	if _fx_style_tex.has(style):
		return _fx_style_tex[style]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + style.hash()
	for y in 128:
		for x in 128:
			var fx := float(x) / 127.0
			var fy := float(y) / 127.0
			var cx := fx - 0.5
			var cy := fy - 0.5
			var d := sqrt(cx * cx + cy * cy)
			var ang := atan2(cy, cx)
			var n := 0.45 + 0.35 * sin(fx * 18.0 + sin(fy * 7.0)) * cos(fy * 16.0)
			n += 0.1 * rng.randf()
			var a := clampf(n, 0.15, 1.0)
			match style:
				"fire":
					var flames := maxf(sin(fx * 22.0 + n * 2.0), 0.0) * (1.0 - fy)
					var cracks := smoothstep(0.72, 0.98, absf(sin((fx + fy * 0.4) * 28.0)))
					a = clampf(0.25 + flames * 0.8 + cracks * 0.35, 0.1, 1.0)
				"ice":
					var facets := absf(sin(fx * 26.0)) * absf(sin((fy + fx * 0.35) * 24.0))
					var crystal := smoothstep(0.55, 0.95, facets)
					a = clampf(0.25 + crystal * 0.9 + (1.0 - d) * 0.15, 0.1, 1.0)
				"lightning":
					var bolt := 1.0 - smoothstep(0.0, 0.06, absf(cx + sin(fy * 28.0) * 0.08))
					var bolt2 := 1.0 - smoothstep(0.0, 0.04, absf(cx * 0.6 + sin(fy * 42.0 + 0.8) * 0.05))
					a = clampf(0.12 + bolt * 0.9 + bolt2 * 0.6 + n * 0.1, 0.05, 1.0)
				"poison":
					var blot := smoothstep(0.35, 0.75, 0.5 + 0.5 * sin(fx * 14.0) * cos(fy * 13.0) + 0.2 * sin((fx + fy) * 9.0))
					var bubbles := 1.0 - smoothstep(0.02, 0.12, absf(sin(fx * 30.0) * sin(fy * 28.0)))
					a = clampf(0.18 + blot * 0.7 + bubbles * 0.25, 0.08, 1.0)
				"holy":
					var rings := 1.0 - smoothstep(0.02, 0.08, absf(sin(d * 34.0)))
					var rays := 1.0 - smoothstep(0.0, 0.08, absf(sin(ang * 8.0)))
					a = clampf(0.18 + rings * 0.45 + rays * 0.35 + (1.0 - smoothstep(0.2, 0.55, d)) * 0.25, 0.08, 1.0)
				"shadow":
					var smoke := 0.5 + 0.5 * sin(fx * 10.0 + sin(fy * 12.0) * 1.4)
					var wisps := 1.0 - smoothstep(0.0, 0.18, absf(sin(fx * 16.0 + fy * 8.0)))
					a = clampf(0.15 + smoke * 0.35 + wisps * 0.25, 0.05, 0.85)
				"stone":
					var cracks := smoothstep(0.7, 0.98, absf(sin(fx * 18.0 + fy * 5.0)) * absf(sin(fy * 17.0 - fx * 3.0)))
					var grain := 0.5 + 0.5 * sin((fx + fy) * 40.0)
					a = clampf(0.28 + grain * 0.25 + cracks * 0.55, 0.1, 1.0)
				"wind":
					var streaks := 1.0 - smoothstep(0.0, 0.12, absf(sin((fy * 24.0) + sin(fx * 10.0) * 1.2)))
					a = clampf(0.12 + streaks * 0.65 + (1.0 - fy) * 0.12, 0.05, 0.9)
				"nature":
					var grain := 0.5 + 0.5 * sin(fx * 18.0 + sin(fy * 10.0))
					var veins := 1.0 - smoothstep(0.0, 0.08, absf(sin(fy * 22.0 + sin(fx * 8.0))))
					a = clampf(0.2 + grain * 0.35 + veins * 0.35, 0.08, 1.0)
				"rune":
					var rings := 1.0 - smoothstep(0.015, 0.06, absf(sin(d * 40.0)))
					var rays := 1.0 - smoothstep(0.0, 0.06, absf(sin(ang * 10.0)))
					a = clampf(0.15 + rings * 0.55 + rays * 0.25 + (1.0 - smoothstep(0.35, 0.52, d)) * 0.2, 0.05, 1.0)
				_:
					var arcane := 0.5 + 0.5 * sin(fx * 20.0) * cos(fy * 20.0)
					var sig := 1.0 - smoothstep(0.0, 0.07, absf(sin((fx - fy) * 26.0)))
					a = clampf(0.2 + arcane * 0.35 + sig * 0.35, 0.08, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var tex := ImageTexture.create_from_image(img)
	_fx_style_tex[style] = tex
	return tex

# --- Procedural SFX (lightweight, no external assets) -----------------------
var _sfx_cache := {}

func _play_sfx(kind: String, volume_db := -8.0, pitch := 1.0) -> void:
	if get_parent() == null:
		return
	var stream := _sfx_stream(kind)
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = 30.0
	p.unit_size = 8.0
	get_parent().add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	p.play()

func _sfx_stream(kind: String) -> AudioStreamWAV:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind]
	var sr := 22050
	var duration := 0.28
	var freq := 220.0
	var noise := 0.35
	match kind:
		"fire":
			duration = 0.45; freq = 90.0; noise = 0.75
		"lightning":
			duration = 0.35; freq = 70.0; noise = 0.95
		"ice":
			duration = 0.30; freq = 880.0; noise = 0.15
		"wind":
			duration = 0.28; freq = 180.0; noise = 0.7
		"impact":
			duration = 0.18; freq = 120.0; noise = 0.6
		"heal":
			duration = 0.38; freq = 523.0; noise = 0.08
		"poison":
			duration = 0.32; freq = 160.0; noise = 0.45
		"arcane":
			duration = 0.32; freq = 420.0; noise = 0.2
		_:
			duration = 0.22; freq = 240.0; noise = 0.3
	var frames := int(sr * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	for i in frames:
		var t := float(i) / float(sr)
		var env := pow(1.0 - (float(i) / float(frames)), 2.2)
		var wave := sin(TAU * freq * t) * (1.0 - noise)
		wave += sin(TAU * freq * 2.03 * t) * 0.25 * (1.0 - noise)
		wave += (rng.randf() * 2.0 - 1.0) * noise
		if kind == "lightning":
			wave += (rng.randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.9
		elif kind == "ice":
			wave += sin(TAU * freq * 1.5 * t) * 0.25 * env
		elif kind == "heal":
			wave += sin(TAU * 660.0 * t) * 0.15
		var sample := int(clampf(wave * env, -1.0, 1.0) * 32000.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sr
	stream.stereo = false
	stream.data = data
	_sfx_cache[kind] = stream
	return stream

## Shared spell material. Additive blending is the difference between a glowing
## spell and a flat alpha cutout: light stacks on light instead of painting an
## opaque sheet over the world.
func _fx_material(color: Color, energy := 2.0, alpha := 0.9, additive := true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Materialized/textured spell surface (name/effect-driven, not flat color).
	var style := _fx_style_key()
	var tex := _fx_style_texture(style)
	material.albedo_texture = tex
	material.emission_texture = tex
	# Different "real material" tiling per style.
	match style:
		"fire", "poison", "stone":
			material.uv1_scale = Vector3(2.5, 2.5, 2.5)
		"lightning", "wind":
			material.uv1_scale = Vector3(1.5, 2.8, 1.5)
		"holy", "rune":
			material.uv1_scale = Vector3(1.0, 1.0, 1.0)
		_:
			material.uv1_scale = Vector3(2.0, 2.0, 2.0)
	return material

## Soft radial falloff used by the billboard bloom quads. Generated once per
## call from a gradient so no imported texture is needed.
func _fx_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.62, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.62),
		Color(1.0, 1.0, 1.0, 0.18),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture

## A camera-facing bloom of light. Every big cast gets one so the spell has a
## halo and a light source instead of only hard geometry.
func _fx_glow_quad(size: float, color: Color, alpha := 0.85, energy := 1.2) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	quad.mesh = mesh
	var material := _fx_material(color, energy, alpha)
	var glow_tex := _fx_glow_texture()
	material.albedo_texture = glow_tex
	material.emission_texture = glow_tex
	material.uv1_scale = Vector3(1.0, 1.0, 1.0)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad

## Builds a single ribbon that follows an arc. A flat ribbon lies in the XZ
## plane (the glowing cut itself); a vertical one stands on the arc (so the cut
## still reads edge-on). Both taper to points at the tips of a partial sweep.
## One continuous mesh is what makes the slash look like light instead of a row
## of floating cards.
func _make_arc_ribbon(radius: float, half: float, full_circle: bool, width: float, samples := 56, vertical := false) -> ArrayMesh:
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in samples + 1:
		var u := float(i) / float(samples)
		var a := TAU * u if full_circle else lerpf(-half, half, u)
		var taper := 1.0 if full_circle else 0.16 + 0.84 * sin(PI * u)
		var reach := radius
		if vertical:
			var lift := width * taper * 0.5
			verts.append(Vector3(sin(a) * reach, lift, -cos(a) * reach))
			verts.append(Vector3(sin(a) * reach, -lift, -cos(a) * reach))
		else:
			var edge := width * taper * 0.5
			verts.append(Vector3(sin(a) * (reach - edge), 0.0, -cos(a) * (reach - edge)))
			verts.append(Vector3(sin(a) * (reach + edge), 0.0, -cos(a) * (reach + edge)))
	for i in samples:
		var base := i * 2
		indices.append_array(PackedInt32Array([base, base + 1, base + 3, base, base + 3, base + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## A sweeping crescent of light that traces the swing: a tapered ribbon rides a
## pivot through `sweep_degrees` while the whole thing fades. A 360-degree
## sweep spins a full ring — the whirlwind's signature.
func _spawn_arc_slash(color: Color, radius: float, duration: float, sweep_degrees: float) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = Vector3(0.0, 1.0, 0.0)
	var forward := _aim_direction()
	var base_yaw := atan2(-forward.x, -forward.z)
	# Bank partial arcs into a diagonal cut; a full spin stays flat around the
	# waist like a whirlwind.
	pivot.rotation = Vector3(0.0, base_yaw, 0.0 if sweep_degrees >= 359.0 else 0.30)
	var full_circle := sweep_degrees >= 359.0
	# The damage range is much longer than the visible swing. Pull the crescent
	# in to arm's length so it traces the blade rather than the reach.
	var arc_radius := clampf(radius * 0.52, 0.85, 1.8)
	var half := deg_to_rad(sweep_degrees) * 0.5
	var sweep := TAU if full_circle else deg_to_rad(sweep_degrees)

	# Three flat layers and one standing curtain: a wide soft halo, the main
	# cut, a white-hot centre line and a faint wall of light for edge-on frames.
	var halo := _fx_material(color, 0.22, 0.24)
	var core := _fx_material(color.lightened(0.16), 0.65, 0.92)
	var hot := _fx_material(color.lightened(0.42), 0.95, 0.92)
	var curtain := _fx_material(color, 0.34, 0.28)
	var layers := [
		[halo, _make_arc_ribbon(arc_radius, half, full_circle, 0.36), 0.0],
		[curtain, _make_arc_ribbon(arc_radius, half, full_circle, 0.26, 56, true), 0.0],
		[core, _make_arc_ribbon(arc_radius, half, full_circle, 0.13), 0.01],
		[hot, _make_arc_ribbon(arc_radius, half, full_circle, 0.05), 0.02],
	]
	for entry in layers:
		var layer := MeshInstance3D.new()
		layer.mesh = entry[1]
		layer.material_override = entry[0]
		layer.position = Vector3(0.0, float(entry[2]), 0.0)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(layer)

	var bloom := _fx_glow_quad(arc_radius * 1.3, color.lightened(0.2), 0.20, 0.40)
	bloom.position = Vector3(0.0, 0.05, 0.0)
	pivot.add_child(bloom)
	var bloom_material := bloom.material_override as StandardMaterial3D

	var tween := pivot.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pivot, "rotation:y", base_yaw + sweep, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(core, "albedo_color:a", 0.0, duration)
	tween.tween_property(hot, "albedo_color:a", 0.0, duration * 0.92)
	tween.tween_property(halo, "albedo_color:a", 0.0, duration * 1.08)
	tween.tween_property(curtain, "albedo_color:a", 0.0, duration * 1.04)
	if bloom_material != null:
		tween.tween_property(bloom_material, "albedo_color:a", 0.0, duration * 0.75)
	tween.chain().tween_callback(pivot.queue_free)
	var vfx_parent := get_parent()
	if vfx_parent != null and VFXKit.enabled():
		var center := global_position
		var big := full_circle or sweep_degrees >= 150.0
		VFXKit.sparks(vfx_parent, center + Vector3(0.0, 1.0, 0.0), color.lightened(0.15), {
			"amount": 10 if not big else 16,
			"scale": clampf(0.55 + arc_radius * 0.28, 0.6, 1.25) * (1.25 if full_circle else 1.0),
			"speed": 4.2 if not full_circle else 5.6,
			"lifetime": clampf(duration * 1.35, 0.28, 0.55),
			"spread": 88.0,
			"quad": "glow",
			"align": false,
			"gravity": Vector3(0.0, -3.5, 0.0),
			"explosiveness": 0.85,
			"direction": forward,
		})
		if big:
			VFXKit.ring_burst(vfx_parent, Vector3(center.x, center.y + 0.07, center.z), color, arc_radius * 1.3, clampf(duration * 0.75, 0.25, 0.5), {"scale": 0.85, "amount": 18})
		if full_circle:
			VFXKit.embers(vfx_parent, center + Vector3(0.0, 0.5, 0.0), color, {
				"shape": "ring",
				"ring_radius": arc_radius * 0.85,
				"ring_inner": arc_radius * 0.5,
				"amount": 16,
				"lifetime": 0.85,
				"turbulence": 1.2,
				"tangential": 1.6,
				"scale": 0.85,
			})

## A ward pulse: a flat ring of light around the hero that beats like a heart
## while the guard holds, then fades.
func _spawn_ward_ring(color: Color, duration: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(0.0, 0.11, 0.0)

	# A flat pool of light under the feet plus two additive rings and a crown of
	# spinning glyphs. The pool is what makes the ward feel planted on the
	# ground rather than a hoop floating in the air.
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(2.2, 2.2)
	pool.mesh = pool_mesh
	var pool_material := _fx_material(color, 0.22, 0.20)
	pool_material.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_material
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0.0, -0.055, 0.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)

	var ring_material := _fx_material(color, 0.55, 0.72)
	var ring := _make_rune_mesh(0.82, 1.0, 36, ring_material)
	ring.scale = Vector3(1.0, 0.8, 1.0)
	root.add_child(ring)
	var inner_material := _fx_material(color.lightened(0.25), 0.8, 0.58)
	var inner := _make_rune_mesh(0.55, 0.63, 30, inner_material)
	inner.scale = Vector3(0.74, 0.9, 0.74)
	root.add_child(inner)

	var glyphs := Node3D.new()
	root.add_child(glyphs)
	var glyph_material := _fx_material(color.lightened(0.3), 1.0, 0.85)
	for i in 10:
		var angle := TAU * float(i) / 10.0
		var glyph := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.045, 0.012, 0.14 if i % 2 == 0 else 0.09)
		glyph.mesh = box
		glyph.material_override = glyph_material
		glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.position = Vector3(sin(angle), 0.0, cos(angle)) * 0.91
		glyph.rotation.y = angle
		glyphs.add_child(glyph)

	root.scale = Vector3.ONE * 0.78
	var beat := maxf(duration / 3.0, 0.15)
	var pulse := root.create_tween().set_loops(3)
	pulse.tween_property(root, "scale", Vector3.ONE * 1.18, beat) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(root, "scale", Vector3.ONE * 0.82, beat) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var spin := glyphs.create_tween()
	spin.tween_property(glyphs, "rotation:y", TAU * 1.1, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var counter := inner.create_tween()
	counter.tween_property(inner, "rotation:y", -TAU * 0.8, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var fade := root.create_tween()
	fade.set_parallel(true)
	fade.tween_property(ring_material, "albedo_color:a", 0.0, duration)
	fade.tween_property(inner_material, "albedo_color:a", 0.0, duration)
	fade.tween_property(glyph_material, "albedo_color:a", 0.0, duration)
	fade.tween_property(pool_material, "albedo_color:a", 0.0, duration)
	fade.chain().tween_callback(root.queue_free)
	var vfx_parent := get_parent()
	if vfx_parent != null and VFXKit.enabled():
		var base := global_position + Vector3(0.0, 0.09, 0.0)
		VFXKit.ring_burst(vfx_parent, base, color, 1.45, clampf(duration * 0.5, 0.3, 0.6), {"scale": 0.9, "amount": 18})
		VFXKit.embers(vfx_parent, base, color, {
			"shape": "ring",
			"ring_radius": 0.82,
			"ring_inner": 0.62,
			"amount": 16,
			"lifetime": maxf(duration, 0.5) * 1.15,
			"explosiveness": 0.3,
			"speed_min": 0.25,
			"speed_max": 0.9,
			"gravity": Vector3(0.0, 0.85, 0.0),
			"scale": 0.75,
			"turbulence": 0.8,
			"tangential": 0.6,
		})

## Little lights that travel along the hero: they rise out of the ground for a
## mend ("rise") or drift down and inward for a focus ("converge").
func _spawn_motes(color: Color, count: int, duration: float, mode: String) -> void:
	for i in maxi(1, count):
		var mote := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.05
		mesh.height = 0.10
		mesh.radial_segments = 6
		mesh.rings = 3
		mote.mesh = mesh
		var material := _fx_material(color, 1.2, 0.9)
		mote.material_override = material
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		# Every mote carries a soft halo; hard spheres alone read as beads.
		var halo := _fx_glow_quad(0.42, color, 0.45, 0.55)
		mote.add_child(halo)
		var angle := TAU * float(i) / float(maxi(1, count)) + randf() * 0.5
		var start_radius := randf_range(0.8, 1.3)
		var target_height := randf_range(0.7, 1.6)
		var start: Vector3
		var goal: Vector3
		if mode == "converge":
			start = Vector3(cos(angle) * (start_radius + 0.6), target_height + 1.3, sin(angle) * (start_radius + 0.6))
			goal = Vector3(cos(angle) * 0.2, target_height, sin(angle) * 0.2)
		else:
			start = Vector3(cos(angle) * start_radius, randf_range(0.05, 0.3), sin(angle) * start_radius)
			goal = Vector3(cos(angle) * 0.15, target_height + 0.6, sin(angle) * 0.15)
			# A rising mote drifts in toward the caster as it climbs, giving the
			# trail a gentle spiral instead of a straight elevator line.
			goal = goal + Vector3(cos(angle + 1.6), 0.0, sin(angle + 1.6)) * 0.22
		mote.position = start
		mote.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), 0.0)
		mote.scale = Vector3.ONE * randf_range(0.7, 1.15)
		var delay := randf_range(0.0, duration * 0.3)
		var travel := maxf(duration - delay, 0.1)
		var tween := mote.create_tween()
		tween.tween_interval(delay)
		tween.tween_property(mote, "position", goal, travel) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(mote, "rotation:y", mote.rotation.y + TAU * randf_range(0.5, 1.4), travel) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.chain().tween_callback(mote.queue_free)
		var fade := mote.create_tween()
		fade.tween_interval(delay)
		fade.tween_property(material, "albedo_color:a", 0.0, travel)
		var halo_material := halo.material_override as StandardMaterial3D
		if halo_material != null:
			var halo_fade := halo.create_tween()
			halo_fade.tween_interval(delay)
			halo_fade.tween_property(halo_material, "albedo_color:a", 0.0, travel)
	var vfx_parent := get_parent()
	if vfx_parent != null and VFXKit.enabled():
		var base := global_position + Vector3(0.0, 0.25, 0.0)
		if mode == "converge":
			VFXKit.embers(vfx_parent, base, color, {
				"shape": "ring",
				"ring_radius": 1.15,
				"ring_inner": 0.7,
				"amount": maxi(10, count * 3),
				"lifetime": maxf(duration, 0.5),
				"explosiveness": 0.25,
				"speed_min": 0.15,
				"speed_max": 0.6,
				"spread": 30.0,
				"gravity": Vector3(0.0, 0.35, 0.0),
				"radial": -0.75,
				"tangential": 1.25,
				"turbulence": 0.7,
				"scale": 0.9,
			})
		else:
			VFXKit.embers(vfx_parent, base, color, {
				"amount": maxi(10, count * 3),
				"lifetime": duration + 0.3,
				"explosiveness": 0.22,
				"radius": 0.95,
				"spread": 24.0,
				"direction": Vector3.UP,
				"speed_min": 0.55,
				"speed_max": 1.6,
				"gravity": Vector3(0.0, 1.5, 0.0),
				"damping": 0.3,
				"turbulence": 0.55,
				"scale": 0.95,
			})

## Returning to the well: a column of gold light around the hero plus motes
## climbing it, so the recall reads before the world lets go.
func _spawn_recall_beam() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var beam := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.62
	mesh.height = 5.5
	mesh.radial_segments = 10
	beam.mesh = mesh
	var material := _fx_material(Color(1.0, 0.85, 0.5), 0.7, 0.5)
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	beam.global_position = global_position + Vector3(0.0, 2.6, 0.0)
	var core := MeshInstance3D.new()
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.18
	core_mesh.bottom_radius = 0.24
	core_mesh.height = 5.5
	core_mesh.radial_segments = 8
	core.mesh = core_mesh
	var core_material := _fx_material(Color(1.0, 0.95, 0.78), 1.0, 0.65)
	core.material_override = core_material
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(core)
	var tween := beam.create_tween()
	tween.set_parallel(true)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.9)
	tween.tween_property(core_material, "albedo_color:a", 0.0, 0.9)
	tween.chain().tween_callback(beam.queue_free)
	_spawn_motes(Color(1.0, 0.85, 0.5, 1.0), 12, 1.0, "rise")
	if VFXKit.enabled():
		var gold := Color(1.0, 0.86, 0.5, 1.0)
		VFXKit.flash(parent, beam.global_position, gold, 2.4, 0.3)
		VFXKit.light_burst(parent, beam.global_position, gold, 3.8, 7.0, 0.9)
		VFXKit.ring_burst(parent, global_position + Vector3(0.0, 0.09, 0.0), gold, 2.1, 0.55, {"scale": 0.95, "amount": 28})
		var column := VFXKit.ambient_emitter(parent, Vector3.ZERO, gold, {
			"amount": 34,
			"lifetime": 1.15,
			"radius": 0.42,
			"spread": 8.0,
			"direction": Vector3.UP,
			"speed_min": 1.4,
			"speed_max": 3.0,
			"gravity": Vector3(0.0, 0.8, 0.0),
			"damping": 0.2,
			"scale": 0.17,
			"turbulence": 0.5,
		})
		if column != null:
			column.global_position = global_position + Vector3(0.0, 0.4, 0.0)
			VFXKit.stop_emitter(column, 1.3)

## Dash streaks: thin light lines ahead of the hero streaming backward, so the
## lunge has visible wind in it.
func _spawn_speed_lines() -> void:
	var direction := _dash_direction
	if direction.length_squared() < 0.01:
		direction = -global_transform.basis.z
	direction = direction.normalized()
	var lateral := direction.cross(Vector3.UP).normalized()
	for i in 6:
		var line := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.035, 0.035, randf_range(0.5, 0.9))
		line.mesh = mesh
		var material := _fx_material(Color(0.95, 0.96, 1.0), 0.9, 0.55)
		line.material_override = material
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
		var spot := global_position \
			+ direction * randf_range(0.7, 1.7) \
			+ lateral * randf_range(-0.9, 0.9) \
			+ Vector3(0.0, randf_range(0.2, 1.4), 0.0)
		line.global_position = spot
		line.look_at(spot + direction, Vector3.UP)
		var tween := line.create_tween()
		tween.set_parallel(true)
		tween.tween_property(line, "global_position", spot - direction * 2.6, 0.28)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.28)
		tween.chain().tween_callback(line.queue_free)

## Each class advertises its evade with a different silhouette of light: a
## braced steel ring, a hunter's dust kick, an invoker's blink motes, a rogue's
## speed lines, or a foxcaller's ember wake.
func _spawn_dodge_fx(style: Dictionary) -> void:
	var accent: Color = style["accent"]
	match _dodge_kind:
		"step":
			_spawn_footstep_dust(global_position, 1.15)
			_spawn_ward_ring(Color(0.82, 0.88, 1.0, 0.8), 0.26)
		"backstep":
			_spawn_footstep_dust(global_position, 1.0)
			_spawn_speed_lines()
		"blink":
			_spawn_ward_ring(accent, 0.36)
			_spawn_motes(accent, 6, 0.42, "rise")
			_spawn_footstep_dust(global_position, 0.6)
		"roll":
			_spawn_footstep_dust(global_position, 1.3)
			_spawn_speed_lines()
		"fox_step":
			_spawn_ward_ring(accent, 0.4)
			_spawn_motes(accent, 8, 0.5, "rise")
			_spawn_footstep_dust(global_position, 0.8)

## Earth Splitter's dust: clods and grit puff up along the furrow as the ground
## tears open.
func _spawn_dust_burst(length: float, width: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var lateral := Vector3(forward.z, 0.0, -forward.x)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.4, 0.28, 0.75)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 7
	mesh.rings = 4
	for i in 9:
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		puff.material_override = material
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var along := (0.12 + 0.76 * float(i) / 8.0) * length + randf_range(-0.3, 0.3)
		var side := randf_range(-width, width) * 0.5
		var spot := global_position + forward * along + lateral * side
		spot.y = randf_range(0.1, 0.35)
		parent.add_child(puff)
		puff.global_position = spot
		puff.scale = Vector3.ONE * randf_range(0.5, 0.8)
		var tween := puff.create_tween()
		tween.set_parallel(true)
		tween.tween_property(puff, "scale", Vector3.ONE * randf_range(1.5, 2.1), 0.55)
		tween.tween_property(puff, "global_position", spot + Vector3(
			randf_range(-0.4, 0.4), randf_range(0.5, 0.9), randf_range(-0.4, 0.4)), 0.55)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.55)
		tween.chain().tween_callback(puff.queue_free)
	if VFXKit.enabled():
		for i in 4:
			var along := (0.18 + 0.24 * float(i)) * length + randf_range(-0.15, 0.15)
			var spot := global_position + forward * along + lateral * randf_range(-width * 0.22, width * 0.22)
			spot.y += 0.1
			VFXKit.dust(parent, spot, Color(0.52, 0.44, 0.33), {
				"amount": 8,
				"scale": 0.95 + 0.15 * float(i % 2),
				"lifetime": 0.85,
				"radius": 0.24,
				"speed_min": 0.55,
				"speed_max": 2.0,
				"alpha": 0.5,
				"scale_curve": "grow",
			})
			VFXKit.sparks(parent, spot, Color(0.86, 0.68, 0.4), {
				"amount": 5,
				"scale": 0.46,
				"speed": 3.2,
				"lifetime": 0.42,
				"spread": 62.0,
				"quad": "glow",
				"align": false,
				"gravity": Vector3(0.0, -10.0, 0.0),
			})

## A short-lived spray of hot sparks where a blade or spell connects. The
## streaks read as a bright accent against the muted world, then vanish.
func _spawn_impact_sparks(point: Vector3, color := Color(1.0, 0.78, 0.42)) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.028, 0.028, 0.085)
	var bloom := _fx_glow_quad(0.95, color, 0.7, 0.5)
	parent.add_child(bloom)
	bloom.global_position = point
	var bloom_material := bloom.material_override as StandardMaterial3D
	var bloom_tween := bloom.create_tween()
	bloom_tween.set_parallel(true)
	bloom_tween.tween_property(bloom, "scale", Vector3.ONE * 1.5, 0.24)
	if bloom_material != null:
		bloom_tween.tween_property(bloom_material, "albedo_color:a", 0.0, 0.26)
	bloom_tween.chain().tween_callback(bloom.queue_free)
	for i in 14:
		var spark := MeshInstance3D.new()
		spark.mesh = mesh
		var material := _fx_material(color.lightened(0.18), 1.6, 0.95)
		spark.material_override = material
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(spark)
		spark.global_position = point
		spark.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), 0.0)
		var dir := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(0.15, 1.0),
			randf_range(-1.0, 1.0)
		).normalized()
		var reach := point + dir * randf_range(0.45, 1.05)
		var tween := spark.create_tween()
		tween.set_parallel(true)
		tween.tween_property(spark, "global_position", reach, 0.24) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3.ONE * 0.18, 0.28)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.3)
		tween.chain().tween_callback(spark.queue_free)
	# Extra hit ring for readability.
	var ring := _make_rune_mesh(0.22, 0.34, 20, _fx_material(color.lightened(0.25), 1.2, 0.8))
	parent.add_child(ring)
	ring.global_position = point + Vector3(0, 0.05, 0)
	ring.scale = Vector3.ONE * 0.3
	var rt := ring.create_tween()
	rt.set_parallel(true)
	rt.tween_property(ring, "scale", Vector3(1.8, 1.0, 1.8), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rt.chain().tween_callback(ring.queue_free)
	# Skill-specific impact signature.
	if _skill_active:
		match _skill_shape_key():
			"cross":
				for i in 2:
					var bar := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(1.4 if i == 0 else 0.08, 0.03, 0.08 if i == 0 else 1.4)
					bar.mesh = bm
					var mm := _fx_material(color.lightened(0.2), 1.0, 0.75)
					bar.material_override = mm
					bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					parent.add_child(bar)
					bar.global_position = point + Vector3(0, 0.06, 0)
					var tw := bar.create_tween()
					tw.set_parallel(true)
					tw.tween_property(bar, "scale", Vector3(1.4, 1.0, 1.4), 0.2)
					tw.tween_property(mm, "albedo_color:a", 0.0, 0.25)
					tw.chain().tween_callback(bar.queue_free)
			"flame":
				for i in 5:
					var f := MeshInstance3D.new()
					var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18
					f.mesh = sm
					var mm := _fx_material(color.lightened(0.15), 1.3, 0.85)
					f.material_override = mm
					f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					parent.add_child(f)
					f.global_position = point + Vector3(randf_range(-0.2,0.2), 0.05, randf_range(-0.2,0.2))
					var tw := f.create_tween()
					tw.set_parallel(true)
					tw.tween_property(f, "global_position", f.global_position + Vector3(randf_range(-0.2,0.2), randf_range(0.5,1.0), randf_range(-0.2,0.2)), 0.35)
					tw.tween_property(mm, "albedo_color:a", 0.0, 0.35)
					tw.chain().tween_callback(f.queue_free)
			"thorn":
				for i in 6:
					var a := TAU * float(i) / 6.0
					var spike := MeshInstance3D.new()
					var bm := BoxMesh.new(); bm.size = Vector3(0.05, 0.05, 0.45)
					spike.mesh = bm
					var mm := _fx_material(color, 1.0, 0.8)
					spike.material_override = mm
					spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					parent.add_child(spike)
					spike.global_position = point + Vector3(0,0.06,0)
					spike.rotation.y = a
					var tw := spike.create_tween()
					tw.set_parallel(true)
					tw.tween_property(spike, "global_position", point + Vector3(cos(a)*0.8, 0.06, sin(a)*0.8), 0.18)
					tw.tween_property(mm, "albedo_color:a", 0.0, 0.25)
					tw.chain().tween_callback(spike.queue_free)
			"bolt":
				for i in 3:
					var seg := MeshInstance3D.new()
					var bm := BoxMesh.new(); bm.size = Vector3(0.05, 0.6, 0.05)
					seg.mesh = bm
					var mm := _fx_material(color.lightened(0.4), 1.6, 0.9)
					seg.material_override = mm
					seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					parent.add_child(seg)
					seg.global_position = point + Vector3(randf_range(-0.25,0.25), 0.5, randf_range(-0.25,0.25))
					seg.rotation.z = randf_range(-0.5,0.5)
					var tw := seg.create_tween()
					tw.tween_property(mm, "albedo_color:a", 0.0, 0.18)
					tw.tween_callback(seg.queue_free)
			_:
				pass
	VFXKit.impact(parent, point, color, 1.25, {"big": true, "dust": true, "embers": true})

## Two soft puffs kicked up at each footfall. Sized by gait so a sprint throws a
## little more ground than a quiet walk.
func _spawn_footstep_dust(at: Vector3, strength := 1.0) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.11 * strength
	mesh.height = 0.22 * strength
	mesh.radial_segments = 6
	mesh.rings = 3
	for i in 2:
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.52, 0.45, 0.34, 0.5)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 1.0
		puff.material_override = material
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(puff)
		var spot := at + Vector3(
			randf_range(-0.12, 0.12),
			randf_range(0.02, 0.09),
			randf_range(-0.12, 0.12)
		)
		puff.global_position = spot
		puff.scale = Vector3.ONE * randf_range(0.6, 1.0)
		var tween := puff.create_tween()
		tween.set_parallel(true)
		tween.tween_property(puff, "scale", Vector3.ONE * randf_range(1.8, 2.5), 0.42)
		tween.tween_property(puff, "global_position", spot + Vector3(
			randf_range(-0.1, 0.1), 0.28, randf_range(-0.1, 0.1)), 0.42)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.42)
		tween.chain().tween_callback(puff.queue_free)
	var s := clampf(strength, 0.5, 1.7)
	VFXKit.dust(parent, Vector3(at.x, at.y + 0.03, at.z), Color(0.6, 0.54, 0.44), {
		"amount": 3 + int(s >= 1.15),
		"scale": 0.32 * s,
		"lifetime": 0.42 + 0.12 * s,
		"radius": 0.07,
		"speed_min": 0.22,
		"speed_max": 0.7 + 0.35 * s,
		"alpha": 0.34,
		"spin": 22.0,
	})

## A radial burst when the hero drops from a jump or ledge, spread by impact
## speed so a heavy fall lands with a proper ring of dust.
func _spawn_landing_dust(strength: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.13
	mesh.height = 0.26
	mesh.radial_segments = 6
	mesh.rings = 3
	var count := 7
	for i in count:
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.48, 0.42, 0.32, 0.6)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 1.0
		puff.material_override = material
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(puff)
		var angle := TAU * float(i) / float(count)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var spot := global_position + dir * 0.18
		spot.y = 0.06
		puff.global_position = spot
		puff.scale = Vector3.ONE * randf_range(0.5, 0.8)
		var tween := puff.create_tween()
		tween.set_parallel(true)
		tween.tween_property(
			puff, "global_position",
			spot + dir * (0.7 + 0.4 * strength) + Vector3(0.0, 0.18, 0.0), 0.5)
		tween.tween_property(puff, "scale", Vector3.ONE * randf_range(1.6, 2.2), 0.5)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.5)
		tween.chain().tween_callback(puff.queue_free)
	var s := clampf(strength, 0.4, 2.2)
	VFXKit.dust(parent, Vector3(global_position.x, 0.09, global_position.z), Color(0.58, 0.52, 0.42), {
		"shape": "ring",
		"ring_radius": 0.42 + 0.3 * s,
		"ring_inner": 0.2 + 0.18 * s,
		"ring_height": 0.12,
		"direction": Vector3.UP,
		"spread": 45.0,
		"flatness": 0.6,
		"amount": roundi(8.0 + 4.0 * s),
		"scale": 0.62 + 0.2 * s,
		"lifetime": 0.75,
		"speed_min": 0.6,
		"speed_max": 1.5 + 0.85 * s,
		"alpha": 0.42,
		"scale_curve": "grow",
	})

## The storm's promise: a faint ring burned onto the marked ground while the
## lightning gathers, then hammered by the strike itself.
func _spawn_ground_mark(point: Vector3, radius: float, duration: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var mark := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	mark.mesh = torus
	var material := _fx_material(Color(0.85, 0.90, 1.0), 0.7, 0.62)
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mark)
	mark.global_position = point + Vector3(0.0, 0.09, 0.0)
	mark.scale = Vector3.ONE * radius * 0.35
	var tween := mark.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mark, "scale", Vector3.ONE * radius, duration * 0.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(mark.queue_free)
	VFXKit.embers(parent, point + Vector3(0.0, 0.1, 0.0), Color(0.78, 0.88, 1.0), {
		"shape": "ring",
		"ring_radius": radius * 0.9,
		"ring_inner": radius * 0.55,
		"amount": 16,
		"lifetime": maxf(duration, 0.5) * 1.1,
		"explosiveness": 0.2,
		"speed_min": 0.1,
		"speed_max": 0.5,
		"gravity": Vector3(0.0, 1.1, 0.0),
		"scale": 0.8,
		"turbulence": 1.1,
	})
	VFXKit.ring_burst(parent, point + Vector3(0.0, 0.07, 0.0), Color(0.78, 0.88, 1.0), radius, maxf(duration * 0.7, 0.4), {"scale": 0.8, "amount": 20})

## A rune circle for the invoker's spells: concentric rings, a ring of ticking
## glyph marks on the ground and a small crown halo that spins at staff height.
## Built from cheap procedural meshes so every cast has readable arcane sigils
## without needing an imported texture or a new scene.
func _make_rune_mesh(inner_radius: float, outer_radius: float, rings: int, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner_radius
	torus.outer_radius = outer_radius
	torus.rings = rings
	torus.ring_segments = 4
	node.mesh = torus
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _spawn_cast_rune(color: Color, radius: float, duration: float) -> void:
	_spawn_cast_rune_at(global_position, rotation.y, color, radius, duration)

func _spawn_cast_rune_at(center: Vector3, yaw: float, color: Color, radius: float, duration: float) -> void:
	var parent := get_parent()
	if parent == null or color.a <= 0.01:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + 0.045, center.z)
	root.rotation.y = yaw

	var material := _fx_material(color.lightened(0.08), 0.92, 0.72)
	var bright := _fx_material(color.lightened(0.35), 1.15, 0.62)
	var solid := _fx_material(color.lightened(0.12), 0.55, 0.34)

	# A soft pool on the ground and a vertical bloom at chest height give the
	# circle a body of light; the rings alone read as a diagram, not a spell.
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(2.6, 2.6)
	pool.mesh = pool_mesh
	var pool_material := _fx_material(color, 0.30, 0.22)
	pool_material.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_material
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0.0, 0.005, 0.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)
	var column := _fx_glow_quad(2.2, color.lightened(0.15), 0.24, 0.34)
	column.position = Vector3(0.0, 0.95, 0.0)
	root.add_child(column)
	var column_material := column.material_override as StandardMaterial3D

	# Solid materialized disc under the rune so spells feel grounded and real.
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.92
	disc_mesh.bottom_radius = 0.96
	disc_mesh.height = 0.03
	disc.mesh = disc_mesh
	disc.material_override = solid
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var outer := _make_rune_mesh(0.86, 1.0, 36, material)
	root.add_child(outer)
	var inner := _make_rune_mesh(0.56, 0.65, 28, bright)
	inner.scale = Vector3(0.74, 1.0, 0.74)
	root.add_child(inner)
	# Extra outer ring + sparks for a more "spell-casting" look.
	var outer2 := _make_rune_mesh(1.04, 1.12, 42, bright)
	root.add_child(outer2)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var spark := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.06, 0.22, 0.06)
		spark.mesh = sm
		spark.material_override = bright
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.position = Vector3(cos(a) * 0.98, 0.12, sin(a) * 0.98)
		root.add_child(spark)

	var glyphs := Node3D.new()
	root.add_child(glyphs)
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var glyph := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.052, 0.012, 0.17 if i % 3 == 0 else 0.11)
		glyph.mesh = box
		glyph.material_override = material
		glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.position = Vector3(sin(angle), 0.0, cos(angle)) * 0.77
		glyph.rotation.y = angle
		glyphs.add_child(glyph)
	for i in 8:
		var angle := TAU * (float(i) + 0.5) / 8.0
		var mark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.012, 0.13)
		mark.mesh = box
		mark.material_override = material
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.position = Vector3(sin(angle), 0.0, cos(angle)) * 0.40
		mark.rotation.y = angle
		glyphs.add_child(mark)

	var crown := Node3D.new()
	crown.position = Vector3(0.0, 1.18, 0.0)
	# Tip the circlet forward so it reads as an open halo face-on to the
	# camera instead of an edge-on bar across the sky.
	crown.rotation.x = -0.92
	root.add_child(crown)
	var halo := _make_rune_mesh(0.26, 0.34, 28, bright)
	crown.add_child(halo)
	var halo_b := _make_rune_mesh(0.32, 0.36, 28, bright)
	halo_b.rotation = Vector3(0.0, 0.5, 0.62)
	halo_b.scale = Vector3(0.9, 0.9, 0.9)
	crown.add_child(halo_b)
	var crown_glow := _fx_glow_quad(0.82, color.lightened(0.2), 0.26, 0.30)
	crown.add_child(crown_glow)
	var crown_glow_material := crown_glow.material_override as StandardMaterial3D
	for i in 4:
		var angle := TAU * float(i) / 4.0
		var sigil := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.045, 0.12, 0.012)
		sigil.mesh = box
		sigil.material_override = material
		sigil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sigil.position = Vector3(sin(angle), 0.0, cos(angle)) * 0.42
		sigil.rotation.y = angle
		crown.add_child(sigil)

	# Per-skill shape signature accents (second pass).
	var sig_shape := _skill_shape_key()
	match sig_shape:
		"arrow":
			for i in 3:
				var arm := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 0.015, 0.72)
				arm.mesh = bm
				arm.material_override = bright
				arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				arm.position = Vector3((float(i) - 1.0) * 0.28, 0.01, -0.1)
				glyphs.add_child(arm)
			var tip := MeshInstance3D.new()
			# diamond tip
			var tm := BoxMesh.new()
			tm.size = Vector3(0.22, 0.015, 0.22)
			tip.mesh = tm
			tip.material_override = bright
			tip.rotation.y = PI * 0.25
			tip.position = Vector3(0.0, 0.01, -0.52)
			tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glyphs.add_child(tip)
		"shield":
			for i in 4:
				var a := TAU * float(i) / 4.0 + PI * 0.25
				var bar := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.42, 0.02, 0.07)
				bar.mesh = bm
				bar.material_override = bright
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bar.position = Vector3(cos(a) * 0.42, 0.01, sin(a) * 0.42)
				bar.rotation.y = -a
				glyphs.add_child(bar)
		"crescent":
			var cres := _make_rune_mesh(0.62, 0.78, 20, bright)
			cres.scale = Vector3(1.2, 1.0, 0.55)
			cres.position = Vector3(0.0, 0.01, -0.08)
			glyphs.add_child(cres)
		"cross":
			for i in 2:
				var bar := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.35 if i == 0 else 0.10, 0.02, 0.10 if i == 0 else 1.35)
				bar.mesh = bm
				bar.material_override = bright
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bar.position = Vector3(0.0, 0.012, 0.0)
				glyphs.add_child(bar)
		"diamond":
			for i in 2:
				var d := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.55, 0.015, 0.55)
				d.mesh = bm
				d.material_override = bright
				d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				d.rotation.y = PI * 0.25
				d.position = Vector3(0.0, 0.012, -0.18 + float(i) * 0.36)
				d.scale = Vector3(1.0 - float(i) * 0.35, 1.0, 1.0 - float(i) * 0.35)
				glyphs.add_child(d)
		"star":
			for i in 8:
				var a := TAU * float(i) / 8.0
				var ray := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.06, 0.015, 0.55 if i % 2 == 0 else 0.32)
				ray.mesh = bm
				ray.material_override = bright
				ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ray.position = Vector3(sin(a) * 0.28, 0.012, cos(a) * 0.28)
				ray.rotation.y = a
				glyphs.add_child(ray)
		"hex":
			for i in 6:
				var a := TAU * float(i) / 6.0
				var p := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.10, 0.015, 0.28)
				p.mesh = bm
				p.material_override = bright
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				p.position = Vector3(sin(a) * 0.55, 0.012, cos(a) * 0.55)
				p.rotation.y = a
				glyphs.add_child(p)
		"flame":
			for i in 5:
				var a := TAU * float(i) / 5.0
				var f := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.10, 0.02, 0.34)
				f.mesh = bm
				f.material_override = bright
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				f.position = Vector3(sin(a) * 0.45, 0.08 + float(i % 2) * 0.05, cos(a) * 0.45)
				f.rotation = Vector3(0.7, a, 0.0)
				glyphs.add_child(f)
		"bolt":
			for i in 3:
				var b := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 0.015, 0.55)
				b.mesh = bm
				b.material_override = bright
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				b.position = Vector3((float(i) - 1.0) * 0.22, 0.012, 0.0)
				b.rotation.y = 0.45 if i == 1 else -0.25
				glyphs.add_child(b)
		"nova":
			var nring := _make_rune_mesh(0.34, 0.42, 18, bright)
			nring.position = Vector3(0.0, 0.012, 0.0)
			glyphs.add_child(nring)
			for i in 6:
				var a := TAU * float(i) / 6.0
				var ray := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.05, 0.015, 0.26)
				ray.mesh = bm
				ray.material_override = bright
				ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ray.position = Vector3(sin(a) * 0.58, 0.012, cos(a) * 0.58)
				ray.rotation.y = a
				glyphs.add_child(ray)
		"halo":
			var h := _make_rune_mesh(0.42, 0.50, 24, bright)
			h.position = Vector3(0.0, 0.012, 0.0)
			glyphs.add_child(h)
			var h2 := _make_rune_mesh(0.18, 0.24, 18, bright)
			h2.position = Vector3(0.0, 0.012, 0.0)
			glyphs.add_child(h2)
		"thorn":
			for i in 6:
				var a := TAU * float(i) / 6.0
				var thorn := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.06, 0.015, 0.36)
				thorn.mesh = bm
				thorn.material_override = bright
				thorn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				thorn.position = Vector3(sin(a) * 0.48, 0.012, cos(a) * 0.48)
				thorn.rotation.y = a + 0.35
				glyphs.add_child(thorn)
		"spiral":
			for i in 8:
				var t := float(i) / 8.0
				var a := t * TAU * 1.2
				var r := 0.18 + t * 0.42
				var s := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.06, 0.015, 0.16)
				s.mesh = bm
				s.material_override = bright
				s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				s.position = Vector3(sin(a) * r, 0.012, cos(a) * r)
				s.rotation.y = a
				glyphs.add_child(s)
		"tri":
			for i in 3:
				var a := TAU * float(i) / 3.0 - PI * 0.5
				var bar := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 0.015, 0.62)
				bar.mesh = bm
				bar.material_override = bright
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bar.position = Vector3(sin(a) * 0.28, 0.012, cos(a) * 0.28)
				bar.rotation.y = a
				glyphs.add_child(bar)
		_:
			pass

	root.scale = Vector3.ONE * 0.35
	var grow := root.create_tween()
	grow.set_parallel(true)
	grow.tween_property(root, "scale", Vector3.ONE * radius, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(root, "rotation:y", yaw + TAU * 0.45, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var glyph_spin := glyphs.create_tween()
	glyph_spin.tween_property(glyphs, "rotation:y", -TAU * 1.1, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var crown_spin := crown.create_tween()
	crown_spin.set_parallel(true)
	crown_spin.tween_property(crown, "rotation:y", TAU * 1.4, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	crown_spin.tween_property(crown, "position:y", 1.42, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var fade := root.create_tween()
	fade.tween_interval(maxf(duration - 0.40, 0.12))
	fade.tween_property(material, "albedo_color:a", 0.0, 0.40)
	fade.parallel().tween_property(bright, "albedo_color:a", 0.0, 0.40)
	fade.parallel().tween_property(pool_material, "albedo_color:a", 0.0, 0.40)
	if column_material != null:
		fade.parallel().tween_property(column_material, "albedo_color:a", 0.0, 0.40)
	if crown_glow_material != null:
		fade.parallel().tween_property(crown_glow_material, "albedo_color:a", 0.0, 0.40)
	fade.chain().tween_callback(root.queue_free)
	if VFXKit.enabled():
		var r := clampf(radius, 0.5, 2.2)
		var base := root.global_position
		VFXKit.embers(parent, base + Vector3(0.0, 0.06, 0.0), color, {
			"shape": "ring",
			"ring_radius": 0.92 * r,
			"ring_inner": 0.52 * r,
			"amount": 28,
			"lifetime": maxf(duration, 0.5) * 1.15,
			"explosiveness": 0.28,
			"speed_min": 0.35,
			"speed_max": 1.6,
			"gravity": Vector3(0.0, 0.9, 0.0),
			"scale": 0.82 * r,
			"turbulence": 1.4,
			"tangential": 1.2,
		})
		VFXKit.embers(parent, base + Vector3(0.0, 0.2, 0.0), color.lightened(0.2), {
			"amount": 14,
			"lifetime": 0.7,
			"speed_min": 0.8,
			"speed_max": 2.4,
			"gravity": Vector3(0.0, 1.8, 0.0),
			"scale": 0.55 * r,
			"turbulence": 1.8,
		})
		VFXKit.light_burst(parent, base + Vector3(0.0, 0.8, 0.0), color, 2.6, 4.2 + 1.6 * r, minf(duration, 0.9))
		VFXKit.flash(parent, base + Vector3(0.0, 0.9, 0.0), color.lightened(0.15), 1.8 * r, 0.32)

## A brief bloom where a shot or spell leaves the hand — small, quick, colored
## like the projectile it launches.
func _spawn_cast_flash(spawn: Vector3, color: Color, cast_light := true) -> void:
	var parent := get_parent()
	if parent == null or color.a <= 0.01:
		return
	var flash := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.radial_segments = 8
	mesh.rings = 4
	flash.mesh = mesh
	var material := _fx_material(color, 1.2, 0.85)
	flash.material_override = material
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flash)
	flash.global_position = spawn
	flash.scale = Vector3.ONE * 0.5
	# A wide halo and a smaller hot corona turn the pop into a layered bloom
	# instead of a single hard ball.
	var halo := _fx_glow_quad(1.25, color, 0.62, 0.5)
	flash.add_child(halo)
	var corona := _fx_glow_quad(0.6, color.lightened(0.35), 0.75, 0.8)
	flash.add_child(corona)
	var halo_material := halo.material_override as StandardMaterial3D
	var corona_material := corona.material_override as StandardMaterial3D
	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * 1.6, 0.22)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.22)
	if halo_material != null:
		tween.tween_property(halo_material, "albedo_color:a", 0.0, 0.22)
	if corona_material != null:
		tween.tween_property(corona_material, "albedo_color:a", 0.0, 0.18)
	tween.chain().tween_callback(flash.queue_free)
	# Particle bloom layered over the mesh pop: a soft camera flash, a cone of
	# sparks thrown along the shot, and a few drifting embers in the spell colour.
	VFXKit.flash(parent, spawn, color, 1.7 if cast_light else 1.15, 0.22)
	var aim := _aim_direction()
	if aim.length_squared() < 0.01:
		aim = -global_transform.basis.z
	VFXKit.sparks(parent, spawn, color, {
		"amount": 9 if cast_light else 4,
		"scale": 0.6 if cast_light else 0.42,
		"speed": 3.6 if cast_light else 2.4,
		"spread": 48.0,
		"direction": aim.normalized(),
		"gravity": Vector3(0.0, -3.0, 0.0),
		"lifetime": 0.3,
		"quad": "glow",
		"align": false,
		"explosiveness": 0.95,
	})
	if cast_light:
		VFXKit.embers(parent, spawn, color, {
			"amount": 8,
			"scale": 0.55,
			"lifetime": 0.62,
			"radius": 0.14,
			"speed_min": 0.3,
			"speed_max": 1.15,
			"explosiveness": 0.8,
		})
	# A brief point light lets a real cast spill its colour onto the ground
	# and nearby foes. Cheap arrows skip it so a rain of shots stays light.
	if not cast_light:
		return
	var light := OmniLight3D.new()
	light.light_color = Color(color.r, color.g, color.b)
	light.light_energy = 2.8
	light.omni_range = 4.6
	light.omni_attenuation = 1.5
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = spawn
	var light_tween := light.create_tween()
	light_tween.tween_property(light, "light_energy", 0.0, 0.28)
	light_tween.tween_callback(light.queue_free)


# ---------------------------------------------------------------------------
# Expanded school talents: combat helpers and bespoke visual effects
# ---------------------------------------------------------------------------

## Where a ground-targeted talent lands: the aim mark clamped to `max_distance`,
## or a point straight ahead when the player is aiming by facing alone.
func _skill_ground_point(max_distance: float, fallback_distance: float) -> Vector3:
	var origin := global_position
	var forward := _aim_direction()
	var fallback := origin + forward * clampf(fallback_distance, 0.5, max_distance)
	fallback.y = origin.y
	if not _has_aim:
		return fallback
	var offset := _aim_point - origin
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.3:
		return fallback
	if distance > max_distance:
		offset = offset / distance * max_distance
	var point := origin + offset
	point.y = origin.y
	return point

## Rampart Bash's stagger: enemies in the forward wedge lose a step for a while.
func _stagger_in_arc(reach: float, factor: float, duration: float) -> int:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var staggered := 0
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("apply_slow"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > reach:
			continue
		if distance > 0.05 and forward.dot(offset / distance) < 0.1:
			continue
		candidate.call("apply_slow", factor, duration)
		staggered += 1
	return staggered

## Rampart Bash: a fan of light plus three raised shield-gold slabs that snap
## up in front of the hero like a rampart taking the blow.
func _spawn_rampart_bash_fx(reach: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(0.0, 0.16, 0.0)
	var arc_radius := clampf(reach * 0.34, 0.95, 1.45)
	var half := deg_to_rad(84.0)
	var halo := _fx_material(color, 0.24, 0.22)
	var core := _fx_material(color.lightened(0.2), 0.7, 0.86)
	var hot := _fx_material(color.lightened(0.45), 1.0, 0.9)
	var curtain := _fx_material(color, 0.32, 0.24)
	var layers := [
		[halo, _make_arc_ribbon(arc_radius, half, false, 0.40, 44), 0.0],
		[curtain, _make_arc_ribbon(arc_radius, half, false, 0.28, 44, true), 0.0],
		[core, _make_arc_ribbon(arc_radius, half, false, 0.14, 44), 0.02],
		[hot, _make_arc_ribbon(arc_radius, half, false, 0.05, 44), 0.04],
	]
	for entry in layers:
		var layer := MeshInstance3D.new()
		layer.mesh = entry[1]
		layer.material_override = entry[0]
		layer.position = Vector3(0.0, float(entry[2]), 0.0)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(layer)
	var plate_mat := _fx_material(color.lightened(0.06), 0.28, 0.60)
	var plate_hot := _fx_material(color.lightened(0.42), 0.0, 0.82)
	for i in 3:
		var angle := (float(i) - 1.0) * 0.52
		var plate := Node3D.new()
		plate.position = Vector3(sin(angle) * 1.05, 0.52, -cos(angle) * 1.05)
		plate.rotation = Vector3(-0.22, angle, 0.0)
		root.add_child(plate)
		_fx_box(plate, Vector3(0.78, 0.88 if i == 1 else 0.72, 0.10), plate_mat, Vector3.ZERO)
		_fx_box(plate, Vector3(0.50, 0.11, 0.14), plate_hot, Vector3(0.0, 0.12, -0.02))
		_fx_box(plate, Vector3(0.11, 0.48, 0.14), plate_hot, Vector3(0.0, 0.04, -0.02))
		plate.scale = Vector3(1.0, 0.08, 1.0)
		var rise := plate.create_tween()
		rise.tween_property(plate, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, 0.42, 0.14)
	if VFXKit.enabled():
		var center := global_position
		var impact_at := center + Vector3(0.0, 0.9, 0.0) + forward * 1.1
		VFXKit.sparks(parent, impact_at, color, {
			"amount": 16, "scale": 0.7, "speed": 5.0, "lifetime": 0.36, "spread": 70.0,
			"direction": forward, "quad": "glow", "align": false,
			"gravity": Vector3(0.0, -5.0, 0.0), "explosiveness": 0.9,
		})
		VFXKit.dust(parent, center + Vector3(0.0, 0.1, 0.0) + forward * 0.9, color.lerp(Color(0.55, 0.46, 0.34), 0.5), {
			"amount": 10, "scale": 1.0, "lifetime": 0.7, "radius": 0.5,
			"speed_min": 0.8, "speed_max": 2.4, "alpha": 0.45, "scale_curve": "grow",
		})
		VFXKit.light_burst(parent, impact_at, color, 2.0, 5.0, 0.28)
		VFXKit.ring_burst(parent, Vector3(center.x, center.y + 0.08, center.z), color, 2.3, 0.42, {"scale": 0.9, "amount": 20})
	_spawn_ground_rays(global_position + forward * 0.9, 2.0, color, 7, 0.2, 0.42, 0.7)

## Skewer Lunge's damage half: a long, narrow lane that also opens a bleeding wound.
func _pierce_lane_strike(length: float, width: float, damage: float, bleed_damage: float, bleed_duration: float) -> void:
	var forward := _aim_direction()
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("melee")
	var lingering := (bleed_damage + (_weapon_power + _buff_power) * 0.2) * offhand_damage_multiplier("melee")
	var spark_at := Vector3.ZERO
	var struck := false
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - global_position
		offset.y = 0.0
		var along := forward.dot(offset)
		if along < 0.0 or along > length:
			continue
		var lateral := (offset - forward * along).length()
		if lateral > width * 0.5 + 0.45:
			continue
		(candidate as Node3D).take_damage(dealt, global_position + Vector3(0.0, 1.0, 0.0))
		if candidate.has_method("apply_poison"):
			candidate.call("apply_poison", lingering, bleed_duration, global_position)
		if not struck:
			struck = true
			spark_at = (candidate as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
		enemy_hit.emit(candidate, dealt)
	_spawn_skewer_fx(length, width, _skill_color())
	if struck:
		_spawn_impact_sparks(spark_at, _skill_color().lightened(0.15))

## Skewer Lunge: a long four-sided spear of light with marching chevrons and
## slipstream lines, stretched out along the lane the blade just pierced.
func _spawn_skewer_fx(length: float, width: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(global_position.x, 0.95, global_position.z)
	root.look_at(root.global_position + forward, Vector3.UP)
	root.rotate_object_local(Vector3.RIGHT, 0.14)
	var sheath := _fx_material(color, 0.24, 0.16)
	var beam := _fx_material(color, 0.44, 0.36)
	var core := _fx_material(color.lightened(0.3), 0.7, 0.80)
	var hot := _fx_material(color.lightened(0.55), 0.9, 0.92)
	_fx_box(root, Vector3(width * 0.9, 0.10, length * 0.86), sheath, Vector3(0.0, 0.0, -length * 0.48))
	_fx_box(root, Vector3(width * 0.36, 0.06, length * 0.9), beam, Vector3(0.0, 0.0, -length * 0.5))
	_fx_box(root, Vector3(maxf(width * 0.09, 0.035), 0.05, length * 0.94), core, Vector3(0.0, 0.0, -length * 0.52))
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = width * 0.34
	tip_mesh.height = 1.5
	tip_mesh.radial_segments = 4
	_fx_add_mesh(root, tip_mesh, beam, Vector3(0.0, 0.0, -length - 0.5), Vector3(-PI * 0.5, 0.0, 0.0))
	var tip_core := CylinderMesh.new()
	tip_core.top_radius = 0.0
	tip_core.bottom_radius = width * 0.16
	tip_core.height = 1.2
	tip_core.radial_segments = 4
	_fx_add_mesh(root, tip_core, hot, Vector3(0.0, 0.0, -length - 0.38), Vector3(-PI * 0.5, 0.0, 0.0))
	for i in 6:
		var along := 0.9 + (length - 1.0) * float(i) / 5.0
		var chev_size := 0.36 - 0.035 * float(i)
		var chevron := Node3D.new()
		chevron.position = Vector3(0.0, 0.0, -along)
		root.add_child(chevron)
		for side in 2:
			var side_sign := 1.0 if side == 0 else -1.0
			var wing := _fx_box(chevron, Vector3(maxf(width * 0.10, 0.035), 0.05, chev_size), beam, Vector3(side_sign * chev_size * 0.34, 0.0, 0.0))
			wing.rotation.y = -side_sign * 0.7
	for side in 2:
		var side_sign := 1.0 if side == 0 else -1.0
		_fx_box(root, Vector3(0.03, 0.03, length * 0.7), core, Vector3(side_sign * width * 0.45, 0.06, -length * 0.42))
	root.scale = Vector3(0.7, 1.0, 0.2)
	var grow := root.create_tween()
	grow.tween_property(root, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, 0.42, 0.14)
	if VFXKit.enabled():
		for i in 5:
			var along := (0.15 + 0.2 * float(i)) * length
			var spot := global_position + forward * along + Vector3(0.0, 0.95, 0.0)
			VFXKit.sparks(parent, spot, color.lightened(0.15), {
				"amount": 6, "scale": 0.55, "speed": 4.6, "lifetime": 0.32, "spread": 42.0,
				"direction": forward, "quad": "glow", "align": false,
				"gravity": Vector3(0.0, -2.5, 0.0), "explosiveness": 0.9,
			})
		VFXKit.flash(parent, global_position + Vector3(0.0, 1.0, 0.0) + forward * minf(length, 3.5), color.lightened(0.2), 2.0, 0.24)

## Sunforged Crescent: one sweep throws three burning lanes; each foe is seared
## once, by whichever crescent reaches it first.
func _sunforged_crescent_strike() -> void:
	var count := maxi(1, int(_skill_data.get("count", 3)))
	var spread := float(_skill_data.get("spread", 0.34))
	var length := float(_skill_data.get("length", 7.2))
	var width := float(_skill_data.get("width", 1.3))
	var damage := float(_skill_data.get("damage", 34.0))
	var burn_damage := float(_skill_data.get("burn_damage", 5.0))
	var burn_duration := float(_skill_data.get("burn_duration", 4.0))
	var forward := _aim_direction()
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("melee")
	var lingering := (burn_damage + (_weapon_power + _buff_power) * 0.2) * offhand_damage_multiplier("melee")
	var hit_any := {}
	var spark_at := Vector3.ZERO
	for i in count:
		var fan := (float(i) - float(count - 1) * 0.5) * spread
		var lane := forward.rotated(Vector3.UP, fan)
		for candidate in _hostiles():
			if not is_instance_valid(candidate) or not candidate is Node3D:
				continue
			if hit_any.has(candidate):
				continue
			if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
				continue
			var offset: Vector3 = (candidate as Node3D).global_position - global_position
			offset.y = 0.0
			var along := lane.dot(offset)
			if along < 0.0 or along > length:
				continue
			var lateral := (offset - lane * along).length()
			if lateral > width * 0.5 + 0.5:
				continue
			hit_any[candidate] = true
			(candidate as Node3D).take_damage(dealt, global_position + Vector3(0.0, 1.0, 0.0))
			if candidate.has_method("apply_poison"):
				candidate.call("apply_poison", lingering, burn_duration, global_position)
			if spark_at == Vector3.ZERO:
				spark_at = (candidate as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
			enemy_hit.emit(candidate, dealt)
	_spawn_crescent_fan_fx(count, spread, length, _skill_color())
	if spark_at != Vector3.ZERO:
		_spawn_impact_sparks(spark_at, _skill_color().lightened(0.2))

## Three (or more) giant golden crescent ribbons flung forward in a fan, each
## banking and fading as it flies.
func _spawn_crescent_fan_fx(count: int, spread: float, length: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var base_yaw := atan2(-forward.x, -forward.z)
	var half := deg_to_rad(74.0)
	for i in count:
		var fan := (float(i) - float(count - 1) * 0.5) * spread
		var lane := forward.rotated(Vector3.UP, fan)
		var root := Node3D.new()
		parent.add_child(root)
		var start := global_position + Vector3(0.0, 1.05 + 0.12 * float(i % 2), 0.0) + lane * 0.5
		root.global_position = start
		root.rotation = Vector3(-0.10 + 0.06 * float(i), base_yaw + fan, 0.0)
		var radius := 1.55 + 0.12 * float(i % 2)
		var halo := _fx_material(color, 0.24, 0.22)
		var curtain := _fx_material(color, 0.32, 0.26)
		var core := _fx_material(color.lightened(0.22), 0.75, 0.9)
		var hot := _fx_material(color.lightened(0.55), 1.0, 0.92)
		var layers := [
			[halo, _make_arc_ribbon(radius, half, false, 0.42, 40), 0.0],
			[curtain, _make_arc_ribbon(radius, half, false, 0.26, 40, true), 0.0],
			[core, _make_arc_ribbon(radius, half, false, 0.13, 40), 0.02],
			[hot, _make_arc_ribbon(radius, half, false, 0.05, 40), 0.04],
		]
		for entry in layers:
			var layer := MeshInstance3D.new()
			layer.mesh = entry[1]
			layer.material_override = entry[0]
			layer.position = Vector3(0.0, float(entry[2]), 0.0)
			layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(layer)
		var bloom := _fx_glow_quad(radius * 1.6, color.lightened(0.15), 0.22, 0.4)
		bloom.position = Vector3(0.0, 0.06, 0.0)
		root.add_child(bloom)
		var travel := lane * length * 0.92
		var tween := root.create_tween()
		tween.set_parallel(true)
		tween.tween_property(root, "global_position", start + travel, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(root, "rotation:y", base_yaw + fan + 0.5, 0.52)
		tween.tween_property(halo, "albedo_color:a", 0.0, 0.52)
		tween.tween_property(curtain, "albedo_color:a", 0.0, 0.5)
		tween.tween_property(core, "albedo_color:a", 0.0, 0.56)
		tween.tween_property(hot, "albedo_color:a", 0.0, 0.5)
		tween.chain().tween_callback(root.queue_free)
		if VFXKit.enabled():
			VFXKit.sparks(parent, start, color.lightened(0.15), {
				"amount": 10, "scale": 0.62, "speed": 5.0, "lifetime": 0.42, "spread": 46.0,
				"direction": lane, "quad": "glow", "align": false,
				"gravity": Vector3(0.0, -2.2, 0.0), "explosiveness": 0.75,
			})
	if VFXKit.enabled():
		VFXKit.ring_burst(parent, global_position + Vector3(0.0, 0.08, 0.0), color, 2.0, 0.45, {"scale": 0.9, "amount": 22})
		VFXKit.light_burst(parent, global_position + Vector3(0.0, 1.1, 0.0), color, 2.4, 6.0, 0.36)
	_spawn_ground_rays(global_position + forward * 0.6, 2.6, color, 9, 0.16, 0.46, 0.75)

## Hamstring Shot: a bramble snare tightening on the ground where the low arrow
## was loosed, closing like a trap before it fades.
func _spawn_snare_fx(point: Vector3, radius: float, duration: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var hold := clampf(duration * 0.32, 0.6, 1.3)
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(point.x, point.y + 0.06, point.z)
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(radius * 2.4, radius * 2.4)
	pool.mesh = pool_mesh
	var pool_material := _fx_material(color, 0.22, 0.20)
	pool_material.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_material
	pool.rotation.x = -PI * 0.5
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)
	var ring_material := _fx_material(color, 0.6, 0.85)
	var ring := _make_rune_mesh(0.86, 1.0, 36, ring_material)
	root.add_child(ring)
	var inner_material := _fx_material(color.lightened(0.25), 0.8, 0.7)
	var inner := _make_rune_mesh(0.52, 0.62, 28, inner_material)
	root.add_child(inner)
	# Bramble teeth: short curved cones that point inward and snap shut.
	var teeth := Node3D.new()
	root.add_child(teeth)
	var tooth_material := _fx_material(color.lightened(0.1), 0.5, 0.9)
	var tooth_mesh := CylinderMesh.new()
	tooth_mesh.top_radius = 0.0
	tooth_mesh.bottom_radius = 0.075
	tooth_mesh.height = 0.55
	tooth_mesh.radial_segments = 5
	for i in 7:
		var angle := TAU * float(i) / 7.0
		var tooth := _fx_add_mesh(teeth, tooth_mesh, tooth_material, Vector3(cos(angle), 0.02, sin(angle)) * 0.64)
		tooth.rotation = Vector3(0.0, 0.0, 0.0)
		tooth.look_at(tooth.global_position + Vector3(-cos(angle), -0.25, -sin(angle)), Vector3.UP)
		tooth.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	root.scale = Vector3.ONE * radius * 1.5
	var snap := root.create_tween()
	snap.set_parallel(true)
	snap.tween_property(root, "scale", Vector3.ONE * radius, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	snap.tween_property(teeth, "rotation:y", 1.9, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	snap.tween_property(inner, "scale", Vector3.ONE * 0.35, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var fade := root.create_tween()
	fade.tween_interval(hold)
	fade.set_parallel(true)
	fade.tween_property(ring_material, "albedo_color:a", 0.0, 0.35)
	fade.tween_property(inner_material, "albedo_color:a", 0.0, 0.35)
	fade.tween_property(tooth_material, "albedo_color:a", 0.0, 0.35)
	fade.tween_property(pool_material, "albedo_color:a", 0.0, 0.35)
	fade.chain().tween_callback(root.queue_free)
	if VFXKit.enabled():
		var base := Vector3(point.x, point.y + 0.08, point.z)
		VFXKit.ring_burst(parent, base, color, radius, 0.45, {"scale": 0.85, "amount": 18})
		VFXKit.embers(parent, base, color, {
			"shape": "ring", "ring_radius": radius * 0.85, "ring_inner": radius * 0.45,
			"amount": 16, "lifetime": 0.9, "explosiveness": 0.3,
			"speed_min": 0.3, "speed_max": 1.2, "gravity": Vector3(0.0, 0.7, 0.0),
			"scale": 0.7, "turbulence": 0.9, "tangential": 0.8,
		})

## Ricochet Shot: the arrow caroms from foe to foe, each jump weaker than the
## last, painting a zig-zag of light between every mark.
func _ricochet_strike(damage: float, jumps: int, jump_range: float, falloff: float) -> void:
	var color := _skill_color()
	var target := _find_nearest_dummy(18.0)
	if target == null:
		_fire_projectile("arrow", damage, Vector3.ZERO, {}, color)
		return
	var from_point := global_position + Vector3(0.0, 1.05, 0.0)
	var hit_set := {}
	var power := damage
	var last_target: Node3D = null
	for hop in jumps:
		if target == null or not is_instance_valid(target):
			break
		var aim_point := target.global_position + Vector3(0.0, 0.9, 0.0)
		_spawn_carom_arrow(from_point, aim_point, color, 0.11 + 0.02 * float(hop))
		var dealt := (power + _weapon_power + _buff_power) * offhand_damage_multiplier("missile")
		if target.has_method("take_damage"):
			target.take_damage(dealt, from_point)
			enemy_hit.emit(target, dealt)
			_spawn_impact_sparks(aim_point, color.lightened(0.2) if hop == 0 else color)
		hit_set[target] = true
		last_target = target
		from_point = aim_point
		var anchor := target.global_position
		var best: Node3D = null
		var best_distance := jump_range
		for candidate in _hostiles():
			if not is_instance_valid(candidate) or not candidate is Node3D:
				continue
			if hit_set.has(candidate):
				continue
			if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
				continue
			var distance := (candidate as Node3D).global_position.distance_to(anchor)
			if distance < best_distance:
				best_distance = distance
				best = candidate as Node3D
		target = best
		power *= falloff
	if last_target != null and VFXKit.enabled():
		VFXKit.light_burst(get_parent(), global_position + Vector3(0.0, 1.1, 0.0), color, 1.8, 4.5, 0.24)

## A bright arrow-like dart that streaks from one carom point to the next.
func _spawn_carom_arrow(from: Vector3, to: Vector3, color: Color, duration: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var delta := to - from
	var distance := delta.length()
	if distance < 0.05:
		return
	var arrow := Node3D.new()
	parent.add_child(arrow)
	arrow.global_position = from
	arrow.look_at(to, Vector3.UP)
	var glow := _fx_glow_quad(0.9, color, 0.55, 0.7)
	arrow.add_child(glow)
	var glow_mat := glow.material_override as StandardMaterial3D
	var shaft_mat := _fx_material(color.lightened(0.35), 1.0, 0.92)
	var trail_mat := _fx_material(color, 0.6, 0.8)
	_fx_box(arrow, Vector3(0.035, 0.035, 0.75), shaft_mat, Vector3(0.0, 0.0, -0.3))
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.075
	head.height = 0.24
	head.radial_segments = 4
	_fx_add_mesh(arrow, head, shaft_mat, Vector3(0.0, 0.0, -0.72), Vector3(-PI * 0.5, 0.0, 0.0))
	for i in 3:
		_fx_box(arrow, Vector3(0.02, 0.02, 0.9), trail_mat, Vector3(0.0, 0.0, 0.35 + 0.3 * float(i)))
	var step := maxf(duration, 0.05)
	var tween := arrow.create_tween()
	tween.set_parallel(true)
	tween.tween_property(arrow, "global_position", to, step).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(arrow, "scale", Vector3(1.6, 1.6, 1.0), step)
	if glow_mat != null:
		tween.tween_property(glow_mat, "albedo_color:a", 0.0, step)
	tween.tween_property(shaft_mat, "albedo_color:a", 0.0, step * 0.4).set_delay(step * 0.6)
	tween.tween_property(trail_mat, "albedo_color:a", 0.0, step)
	tween.chain().tween_callback(arrow.queue_free)

## A jagged additive lightning bolt built from oriented slabs between jittered
## points, with a bright core, a soft outer sheath and a bloom at every kink.
func _fx_bolt_polyline(parent: Node, from: Vector3, to: Vector3, color: Color, thickness: float, duration: float, jitter: float, segments := 7) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var delta := to - from
	var distance := delta.length()
	if distance < 0.05:
		return root
	var direction := delta / distance
	var up := Vector3.UP if absf(direction.y) < 0.92 else Vector3.RIGHT
	var side := direction.cross(up).normalized()
	var lift := side.cross(direction).normalized()
	var points: Array[Vector3] = [from]
	for i in segments - 1:
		var u := float(i + 1) / float(segments)
		var envelope := sin(PI * u)
		var offset := side * randf_range(-jitter, jitter) * envelope + lift * randf_range(-jitter, jitter) * envelope
		points.append(from + delta * u + offset)
	points.append(to)
	var outer := _fx_material(color, 0.8, 0.5)
	var core := _fx_material(color.lightened(0.55), 1.6, 0.95)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var mid := (a + b) * 0.5
		var seg := b - a
		var seg_len := seg.length()
		if seg_len < 0.01:
			continue
		var seg_dir := seg / seg_len
		var seg_up := Vector3.UP if absf(seg_dir.y) < 0.92 else Vector3.RIGHT
		for layer in 2:
			var mesh := BoxMesh.new()
			var thick := thickness * (3.2 if layer == 0 else 1.0)
			mesh.size = Vector3(thick, thick, seg_len * 1.08)
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.material_override = outer if layer == 0 else core
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)
			node.global_position = mid
			node.look_at(mid + seg_dir, seg_up)
	for i in range(1, points.size() - 1):
		var bloom := _fx_glow_quad(thickness * 9.0, color.lightened(0.2), 0.45, 0.7)
		root.add_child(bloom)
		bloom.global_position = points[i]
	_fade_fx_tree(root, duration * 0.65, duration * 0.35)
	return root

## Hawk's Dive: a spectral hawk stoops from the clouds onto the marked ground,
## then scatters everything beneath its wings.
func _spawn_hawk_dive(point: Vector3, radius: float, damage: float, delay: float, slow: float, slow_duration: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var lateral := Vector3(forward.z, 0.0, -forward.x)
	var start := point + Vector3(0.0, 9.5, 0.0) - forward * 4.2 + lateral * 1.6
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = start
	var direction := (point + Vector3(0.0, 0.6, 0.0)) - start
	if direction.length_squared() > 0.01:
		root.look_at(start + direction, Vector3.UP)
	_build_hawk_rig(root, color)
	var glow := _fx_glow_quad(3.2, color.lightened(0.15), 0.5, 0.6)
	root.add_child(glow)
	var glow_mat := glow.material_override as StandardMaterial3D
	var finish := point + Vector3(0.0, 0.7, 0.0)
	var step := maxf(delay, 0.12)
	var dive := root.create_tween()
	dive.set_parallel(true)
	dive.tween_property(root, "global_position", finish, step).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dive.tween_property(root, "scale", Vector3.ONE * 1.25, step)
	if glow_mat != null:
		dive.tween_property(glow_mat, "albedo_color:a", 0.2, step * 0.7)
	dive.chain().tween_callback(func() -> void:
		if not is_inside_tree():
			return
		_hawk_impact(point, radius, damage, slow, slow_duration, color)
		if is_instance_valid(root):
			root.queue_free()
	)
	if VFXKit.enabled():
		var trail := VFXKit.ambient_emitter(parent, Vector3.ZERO, color, {
			"amount": 30, "lifetime": 0.55, "radius": 0.35,
			"speed_min": 0.2, "speed_max": 0.9, "gravity": Vector3(0.0, 1.4, 0.0),
			"scale": 0.22, "turbulence": 0.6,
		})
		if trail != null:
			trail.global_position = start
			VFXKit.stop_emitter(trail, 0.7)
		_spawn_sky_flare(point, color, 4.6, step + 0.12, 9.0)

## The hawk itself: tapered body, hooked beak, bright eyes, swept feather
## blades and a fanned tail, all in translucent amber spirit-light.
func _build_hawk_rig(root: Node3D, color: Color) -> void:
	var body_mat := _fx_material(color.lightened(0.12), 0.55, 0.85)
	var wing_mat := _fx_material(color, 0.42, 0.72)
	var tip_mat := _fx_material(color.lightened(0.45), 0.9, 0.88)
	var eye_mat := _fx_material(Color(1.0, 1.0, 0.92), 1.4, 0.95)
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.0
	body_mesh.bottom_radius = 0.34
	body_mesh.height = 1.5
	body_mesh.radial_segments = 6
	_fx_add_mesh(root, body_mesh, body_mat, Vector3(0.0, 0.0, -0.25), Vector3(-PI * 0.5, 0.0, 0.0))
	_fx_add_mesh(root, _fx_sphere_mesh(0.26, 6, 4), body_mat, Vector3(0.0, 0.0, 0.42))
	_fx_add_mesh(root, _fx_sphere_mesh(0.22, 7, 4), body_mat, Vector3(0.0, 0.06, -0.92))
	var beak := CylinderMesh.new()
	beak.top_radius = 0.0
	beak.bottom_radius = 0.09
	beak.height = 0.42
	beak.radial_segments = 4
	_fx_add_mesh(root, beak, tip_mat, Vector3(0.0, 0.02, -1.28), Vector3(-PI * 0.5, 0.0, 0.0))
	_fx_add_mesh(root, _fx_sphere_mesh(0.055, 5, 3), eye_mat, Vector3(0.12, 0.14, -1.04))
	_fx_add_mesh(root, _fx_sphere_mesh(0.055, 5, 3), eye_mat, Vector3(-0.12, 0.14, -1.04))
	for side in 2:
		var side_sign := 1.0 if side == 0 else -1.0
		var wing_root := Node3D.new()
		wing_root.position = Vector3(side_sign * 0.2, 0.12, -0.15)
		root.add_child(wing_root)
		for i in 3:
			var feather_len := 1.9 - 0.36 * float(i)
			var feather := _fx_box(wing_root, Vector3(feather_len, 0.05, 0.42 - 0.08 * float(i)), wing_mat if i < 2 else tip_mat, Vector3.ZERO)
			feather.position = Vector3(side_sign * (0.25 + feather_len * 0.5), 0.05 * float(i), 0.18 + 0.3 * float(i))
			feather.rotation = Vector3(0.0, side_sign * (-0.52 - 0.2 * float(i)), side_sign * (0.18 + 0.08 * float(i)))
		for i in 2:
			var bar := _fx_box(wing_root, Vector3(0.86, 0.035, 0.14), tip_mat, Vector3.ZERO)
			bar.position = Vector3(side_sign * (1.55 + 0.36 * float(i)), 0.12, 0.62 + 0.2 * float(i))
			bar.rotation = Vector3(0.0, side_sign * (-0.72 - 0.12 * float(i)), side_sign * 0.26)
	for i in 3:
		var tail := _fx_box(root, Vector3(0.16, 0.04, 0.9), wing_mat, Vector3.ZERO)
		tail.position = Vector3((float(i) - 1.0) * 0.16, 0.02, 0.95)
		tail.rotation = Vector3(0.0, (float(i) - 1.0) * 0.22, 0.0)

func _hawk_impact(point: Vector3, radius: float, damage: float, slow: float, slow_duration: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("missile")
	var spark_at := Vector3.ZERO
	var struck := 0
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("take_damage"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - point
		offset.y = 0.0
		if offset.length() > radius + 0.45:
			continue
		(candidate as Node3D).take_damage(dealt, point + Vector3(0.0, 1.0, 0.0))
		if candidate.has_method("apply_slow"):
			candidate.call("apply_slow", slow, slow_duration)
		if struck == 0:
			spark_at = (candidate as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
		struck += 1
		enemy_hit.emit(candidate, dealt)
	if struck > 0:
		_spawn_impact_sparks(spark_at, color.lightened(0.2))
	_spawn_shockwave_at(point, color, radius, 0.55)
	_spawn_ground_rays(point, radius, color, 10, 0.2, 0.5, 0.8)
	_spawn_light_pillar(point, radius * 0.38, 4.2, color, 0.42, 0.0, 0.6)
	if VFXKit.enabled():
		var base := point + Vector3(0.0, 0.1, 0.0)
		VFXKit.ring_burst(parent, base, color, radius, 0.5, {"scale": 1.0, "amount": 26})
		VFXKit.flash(parent, point + Vector3(0.0, 1.2, 0.0), color, 3.2, 0.26)
		VFXKit.light_burst(parent, point + Vector3(0.0, 1.4, 0.0), color, 3.0, 6.5, 0.36)
		VFXKit.dust(parent, base, color.lerp(Color(0.6, 0.52, 0.42), 0.55), {
			"shape": "ring", "ring_radius": radius * 0.8, "ring_inner": radius * 0.4,
			"amount": 16, "scale": 1.1, "lifetime": 0.8, "speed_min": 0.8, "speed_max": 2.6,
			"alpha": 0.4, "scale_curve": "grow",
		})

## Rime Nova: everything near the caster is bitten by cold, and a ring of ice
## crystals erupts out of the ground around them.
func _frost_nova_strike(radius: float, damage: float, slow: float, slow_duration: float, shards: int, color: Color) -> void:
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("spell")
	var spark_at := Vector3.ZERO
	var struck := 0
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("take_damage"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - global_position
		offset.y = 0.0
		if offset.length() > radius + 0.45:
			continue
		(candidate as Node3D).take_damage(dealt, global_position + Vector3(0.0, 1.0, 0.0))
		if candidate.has_method("apply_slow"):
			candidate.call("apply_slow", slow, slow_duration)
		if struck == 0:
			spark_at = (candidate as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
		struck += 1
		enemy_hit.emit(candidate, dealt)
	if struck > 0:
		_spawn_impact_sparks(spark_at, color.lightened(0.25))
	_spawn_frost_nova_fx(radius, shards, color)

func _spawn_frost_nova_fx(radius: float, shards: int, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var center := global_position
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + 0.02, center.z)
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(radius * 2.6, radius * 2.6)
	pool.mesh = pool_mesh
	var pool_mat := _fx_material(color, 0.2, 0.26)
	pool_mat.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_mat
	pool.rotation.x = -PI * 0.5
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)
	var ice_mat := _fx_material(color.lightened(0.18), 0.42, 0.86)
	var deep_mat := _fx_material(Color(0.36, 0.62, 0.95, 1.0), 0.36, 0.9)
	var hot_mat := _fx_material(color.lightened(0.55), 0.85, 0.92)
	for i in shards:
		var angle := TAU * float(i) / float(maxi(1, shards)) + randf_range(-0.12, 0.12)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var ring := randf_range(0.42, 0.96) * radius
		var height := randf_range(0.7, 1.75) * (1.15 if i % 3 == 0 else 0.85)
		var base_w := randf_range(0.16, 0.3)
		var crystal := Node3D.new()
		crystal.position = dir * ring
		crystal.rotation.y = PI * 0.5 - angle
		root.add_child(crystal)
		var spike_mesh := CylinderMesh.new()
		spike_mesh.top_radius = 0.0
		spike_mesh.bottom_radius = base_w
		spike_mesh.height = height
		spike_mesh.radial_segments = 5
		spike_mesh.rings = 2
		var spike := _fx_add_mesh(crystal, spike_mesh, ice_mat if i % 2 == 0 else deep_mat, Vector3(0.0, height * 0.5, 0.0))
		spike.rotation = Vector3(0.16 + randf_range(0.0, 0.22), 0.0, randf_range(-0.1, 0.1))
		# A bright core sliver down the spine of every other crystal.
		if i % 2 == 0:
			var sliver_mesh := CylinderMesh.new()
			sliver_mesh.top_radius = 0.0
			sliver_mesh.bottom_radius = base_w * 0.34
			sliver_mesh.height = height * 0.9
			sliver_mesh.radial_segments = 4
			var sliver := _fx_add_mesh(crystal, sliver_mesh, hot_mat, Vector3(0.0, height * 0.46, 0.0))
			sliver.rotation = spike.rotation
		crystal.scale = Vector3(1.0, 0.05, 1.0)
		var grow := crystal.create_tween()
		grow.tween_interval(0.025 * float(i % 5))
		grow.tween_property(crystal, "scale", Vector3.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, 0.7, 0.75)
	_spawn_shockwave(color, radius, 0.62)
	_spawn_ground_rays(global_position, radius * 0.9, color, 12, 0.18, 0.55, 0.8)
	if VFXKit.enabled():
		var base := Vector3(center.x, center.y + 0.08, center.z)
		VFXKit.ring_burst(parent, base, color, radius, 0.55, {"scale": 1.0, "amount": 28})
		VFXKit.flash(parent, center + Vector3(0.0, 1.0, 0.0), color, 3.0, 0.26)
		VFXKit.light_burst(parent, center + Vector3(0.0, 1.1, 0.0), color, 2.6, radius + 2.0, 0.4)
		VFXKit.embers(parent, base, color.lightened(0.15), {
			"amount": 30, "lifetime": 0.95, "radius": radius * 0.85,
			"speed_min": 1.0, "speed_max": 3.4, "spread": 78.0,
			"direction": Vector3.UP, "gravity": Vector3(0.0, -5.5, 0.0),
			"scale": 0.8, "turbulence": 0.8, "explosiveness": 0.6,
		})
		VFXKit.dust(parent, base, Color(0.78, 0.9, 1.0), {
			"shape": "ring", "ring_radius": radius * 0.7, "ring_inner": radius * 0.3,
			"amount": 18, "scale": 1.2, "lifetime": 0.9, "speed_min": 0.4, "speed_max": 1.6,
			"alpha": 0.28, "scale_curve": "grow",
		})

## Cinder Wall: lays a burning line across the aimed ground, perpendicular to
## the hero's facing, that scorches anything crossing it for several seconds.
func _raise_flame_wall() -> void:
	var distance := float(_skill_data.get("cast_range", 6.5))
	var point := _skill_ground_point(distance, 3.2)
	var forward := _aim_direction()
	var to_point := point - global_position
	to_point.y = 0.0
	if to_point.length() < 1.2:
		point = global_position + forward * 2.0
		point.y = global_position.y
	var dealt := (float(_skill_data.get("tick_damage", 14.0)) + _weapon_power + _buff_power) * offhand_damage_multiplier("spell")
	_spawn_flame_wall_hazard(
		point, forward,
		float(_skill_data.get("length", 7.0)),
		float(_skill_data.get("width", 1.5)),
		float(_skill_data.get("wall_duration", 4.5)),
		dealt,
		float(_skill_data.get("tick_interval", 0.55)),
		_skill_color()
	)

func _spawn_flame_wall_hazard(center: Vector3, forward: Vector3, length: float, width: float, duration: float, tick_damage: float, interval: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var flat_forward := forward
	flat_forward.y = 0.0
	flat_forward = flat_forward.normalized()
	var lateral := Vector3(flat_forward.z, 0.0, -flat_forward.x)
	_hazards.append({
		"kind": "line",
		"center": center,
		"forward": flat_forward,
		"lateral": lateral,
		"half_length": length * 0.5,
		"half_width": width * 0.5 + 0.25,
		"damage": tick_damage,
		"interval": interval,
		"timer": 0.2,
		"life": duration,
		"tick_poison": 0.0,
		"poison_duration": 0.0,
		"color": color,
	})
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + 0.04, center.z)
	root.look_at(root.global_position + flat_forward, Vector3.UP)
	# Scorched strip under the flames.
	var scorch := StandardMaterial3D.new()
	scorch.albedo_color = Color(0.08, 0.05, 0.04, 0.72)
	scorch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scorch.roughness = 1.0
	_fx_box(root, Vector3(length + 0.5, 0.02, width * 1.1), scorch, Vector3(0.0, 0.0, 0.0))
	var ember_mat := _fx_material(Color(1.0, 0.42, 0.12, 1.0), 0.7, 0.55)
	_fx_box(root, Vector3(length + 0.2, 0.025, width * 0.62), ember_mat, Vector3(0.0, 0.012, 0.0))
	var outer_mat := _fx_material(color, 0.42, 0.62)
	var mid_mat := _fx_material(Color(1.0, 0.72, 0.26, 1.0), 0.62, 0.8)
	var core_mat := _fx_material(Color(1.0, 0.95, 0.72, 1.0), 0.9, 0.92)
	var posts := 8
	for i in posts:
		var u := float(i) / float(posts - 1)
		var along := lerpf(-length * 0.5, length * 0.5, u)
		var post := Node3D.new()
		post.position = Vector3(along + randf_range(-0.12, 0.12), 0.0, randf_range(-width * 0.24, width * 0.24))
		root.add_child(post)
		var tall := 1.65 + 0.55 * sin(u * PI) + randf_range(-0.12, 0.18)
		var flame_a := _fx_add_mesh(post, _fx_cone_mesh(0.44, tall), outer_mat, Vector3(0.0, tall * 0.5, 0.0))
		flame_a.rotation = Vector3(randf_range(-0.1, 0.1), randf_range(0.0, TAU), randf_range(-0.1, 0.1))
		var flame_b := _fx_add_mesh(post, _fx_cone_mesh(0.30, tall * 0.78), mid_mat, Vector3(0.0, tall * 0.40, 0.0))
		flame_b.rotation = flame_a.rotation
		var flame_c := _fx_add_mesh(post, _fx_cone_mesh(0.15, tall * 0.5), core_mat, Vector3(0.0, tall * 0.27, 0.0))
		flame_c.rotation = flame_a.rotation
		var halo := _fx_glow_quad(tall * 1.5, color.lightened(0.1), 0.32, 0.5)
		halo.position = Vector3(0.0, tall * 0.45, 0.0)
		post.add_child(halo)
		post.scale = Vector3(1.0, 0.05, 1.0)
		var rise := post.create_tween()
		rise.tween_interval(0.035 * float(i))
		rise.tween_property(post, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var flicker := post.create_tween().set_loops()
		flicker.tween_interval(0.30 + 0.06 * float(i % 3))
		flicker.tween_property(post, "scale", Vector3(0.92, 1.16, 0.92), 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		flicker.tween_property(post, "scale", Vector3(1.05, 0.9, 1.05), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		flicker.tween_property(post, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.2
	light.omni_range = length * 0.7 + 2.0
	light.omni_attenuation = 1.5
	light.position = Vector3(0.0, 1.0, 0.0)
	light.shadow_enabled = false
	root.add_child(light)
	_fade_fx_tree(root, 0.55, duration)
	if VFXKit.enabled():
		var base := Vector3(center.x, center.y + 0.15, center.z)
		VFXKit.ring_burst(parent, base, color, length * 0.55, 0.5, {"scale": 0.9, "amount": 24})
		VFXKit.flash(parent, base + Vector3(0.0, 0.9, 0.0), color, 3.4, 0.28)
		for i in 3:
			var offset := lateral * ((float(i) - 1.0) * length * 0.32)
			var column := VFXKit.ambient_emitter(parent, Vector3.ZERO, color.lightened(0.08), {
				"amount": 26, "lifetime": 0.95, "radius": 0.55,
				"spread": 16.0, "direction": Vector3.UP,
				"speed_min": 1.3, "speed_max": 3.2,
				"gravity": Vector3(0.0, 1.1, 0.0), "damping": 0.2,
				"scale": 0.22, "turbulence": 0.7, "explosiveness": 0.2,
			})
			if column != null:
				column.global_position = base + offset
				VFXKit.stop_emitter(column, duration + 0.6)

func _fx_cone_mesh(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 2
	return mesh

## Advances every lingering ground hazard and fires its next damage tick.
func _update_hazards(delta: float) -> void:
	if _hazards.is_empty():
		return
	var index := _hazards.size() - 1
	while index >= 0:
		var hazard: Dictionary = _hazards[index]
		hazard["life"] = float(hazard.get("life", 0.0)) - delta
		if float(hazard["life"]) <= 0.0:
			_hazards.remove_at(index)
			index -= 1
			continue
		hazard["timer"] = float(hazard.get("timer", 0.0)) - delta
		if float(hazard["timer"]) <= 0.0:
			hazard["timer"] = float(hazard.get("interval", 0.5))
			_tick_hazard(hazard)
		index -= 1

func _tick_hazard(hazard: Dictionary) -> void:
	var kind := str(hazard.get("kind", "circle"))
	var center: Vector3 = hazard.get("center", Vector3.ZERO)
	var damage := float(hazard.get("damage", 0.0))
	var color: Color = hazard.get("color", Color(1.0, 0.6, 0.3, 1.0))
	var forward: Vector3 = hazard.get("forward", Vector3.FORWARD)
	var lateral: Vector3 = hazard.get("lateral", Vector3.RIGHT)
	var hit_any := false
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("take_damage"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - center
		offset.y = 0.0
		if kind == "line":
			var along := offset.dot(lateral)
			var across := offset.dot(forward)
			if absf(along) > float(hazard.get("half_length", 3.0)) + 0.3 or absf(across) > float(hazard.get("half_width", 0.9)):
				continue
		else:
			if offset.length() > float(hazard.get("radius", 2.5)) + 0.3:
				continue
		(candidate as Node3D).take_damage(damage, center + Vector3(0.0, 0.4, 0.0))
		var poison := float(hazard.get("tick_poison", 0.0))
		if poison > 0.0 and candidate.has_method("apply_poison"):
			candidate.call("apply_poison", poison, float(hazard.get("poison_duration", 2.0)), center)
		enemy_hit.emit(candidate, damage)
		hit_any = true
	if hit_any:
		_spawn_impact_sparks(Vector3(center.x, center.y + 0.6, center.z), color.lightened(0.15))

## Chain Tempest: one bolt falls on the nearest foe, then leaps to the next and
## the next, weakening slightly with each jump and leaving jagged light behind.
func _chain_tempest_strike(damage: float, jumps: int, jump_range: float, falloff: float, max_range: float, stagger_time: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var target := _find_nearest_dummy(max_range)
	if target == null:
		# Nothing in reach: the bolt still cracks down on the aim mark.
		var point := _skill_ground_point(max_range, 6.0)
		_fx_bolt_polyline(parent, point + Vector3(0.0, 10.0, 0.0), point + Vector3(0.0, 0.2, 0.0), color, 0.075, 0.5, 1.3, 9)
		_spawn_shockwave_at(point, color, 2.0, 0.42)
		if VFXKit.enabled():
			VFXKit.flash(parent, point + Vector3(0.0, 0.8, 0.0), color, 3.0, 0.24)
			VFXKit.light_burst(parent, point + Vector3(0.0, 1.0, 0.0), color, 3.0, 6.0, 0.3)
		return
	var hit_set := {}
	var power := damage
	var previous_point := global_position + Vector3(0.0, 1.1, 0.0)
	for hop in jumps:
		if target == null or not is_instance_valid(target):
			break
		var aim_point := target.global_position + Vector3(0.0, 0.95, 0.0)
		if hop == 0:
			var sky_point := Vector3(aim_point.x + randf_range(-0.5, 0.5), aim_point.y + 10.0, aim_point.z + randf_range(-0.5, 0.5))
			_fx_bolt_polyline(parent, sky_point, aim_point, color, 0.085, 0.55, 1.5, 10)
		else:
			_fx_bolt_polyline(parent, previous_point, aim_point, color, 0.065, 0.42, 0.85, 7)
		_spawn_light_pillar(target.global_position, 0.26, 3.6, color, 0.3, 0.0, 0.4)
		var dealt := (power + _weapon_power + _buff_power) * offhand_damage_multiplier("spell")
		if target.has_method("take_damage"):
			target.take_damage(dealt, previous_point)
			if target.has_method("apply_slow"):
				target.call("apply_slow", 0.5, stagger_time)
			enemy_hit.emit(target, dealt)
		_spawn_impact_sparks(aim_point, color.lightened(0.25) if hop == 0 else color.lightened(0.1))
		hit_set[target] = true
		previous_point = aim_point
		var anchor := target.global_position
		var best: Node3D = null
		var best_distance := jump_range
		for candidate in _hostiles():
			if not is_instance_valid(candidate) or not candidate is Node3D:
				continue
			if hit_set.has(candidate):
				continue
			if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
				continue
			var distance := (candidate as Node3D).global_position.distance_to(anchor)
			if distance < best_distance:
				best_distance = distance
				best = candidate as Node3D
		target = best
		power *= falloff
	if VFXKit.enabled():
		VFXKit.light_burst(parent, previous_point, color, 3.4, 7.0, 0.34)
		VFXKit.flash(parent, previous_point, color.lightened(0.15), 3.0, 0.24)

## Venom Mist: lobs a glowing bulb of distilled venom in an arc; it shatters
## where it lands and leaves a creeping cloud hazard behind.
func _throw_venom_mist() -> void:
	if get_parent() == null:
		return
	var cast_range := float(_skill_data.get("cast_range", 7.0))
	var point := _skill_ground_point(cast_range, 6.0)
	var forward := _aim_direction()
	var flat := point - global_position
	flat.y = 0.0
	if flat.length() < 1.4:
		point = global_position + forward * 2.2
		point.y = global_position.y
	var radius := float(_skill_data.get("radius", 3.0))
	var duration := float(_skill_data.get("cloud_duration", 4.5))
	var tick_damage := (float(_skill_data.get("tick_damage", 10.0)) + _weapon_power + _buff_power) * offhand_damage_multiplier("spell")
	var poison := (float(_skill_data.get("poison_damage", 6.0)) + (_weapon_power + _buff_power) * 0.2) * offhand_damage_multiplier("spell")
	var interval := float(_skill_data.get("tick_interval", 0.6))
	var poison_duration := float(_skill_data.get("poison_duration", 3.0))
	var color := _skill_color()
	var start := global_position + Vector3(0.0, 1.25, 0.0) + forward * 0.45
	_spawn_flask_toss(start, point, color, func() -> void:
		if is_inside_tree():
			_spawn_poison_cloud_hazard(point, radius, duration, tick_damage, interval, poison, poison_duration, color)
	)

## The thrown venom bulb: a glassy bulb with a bright core and a tiny cork that
## spins along a parabolic arc before bursting at the target point.
func _spawn_flask_toss(from: Vector3, to: Vector3, color: Color, on_land: Callable) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var flask := Node3D.new()
	parent.add_child(flask)
	flask.global_position = from
	var glass := _fx_material(color.lightened(0.1), 0.5, 0.86)
	var bright := _fx_material(color.lightened(0.45), 1.0, 0.9)
	_fx_add_mesh(flask, _fx_sphere_mesh(0.17, 8, 4), glass, Vector3.ZERO)
	_fx_add_mesh(flask, _fx_sphere_mesh(0.10, 6, 3), bright, Vector3(0.0, -0.02, 0.0))
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.05
	neck_mesh.bottom_radius = 0.085
	neck_mesh.height = 0.16
	neck_mesh.radial_segments = 6
	_fx_add_mesh(flask, neck_mesh, glass, Vector3(0.0, 0.2, 0.0))
	_fx_box(flask, Vector3(0.12, 0.05, 0.12), bright, Vector3(0.0, 0.29, 0.0))
	var halo := _fx_glow_quad(1.1, color.lightened(0.15), 0.3, 0.5)
	flask.add_child(halo)
	var spin := flask.create_tween().set_loops()
	spin.tween_property(flask, "rotation:y", TAU, 0.34).set_trans(Tween.TRANS_LINEAR)
	var start := from
	var end := to
	var flight := flask.create_tween()
	flight.tween_method(func(u: float) -> void:
		if not is_instance_valid(flask):
			return
		var pos := start.lerp(end, u)
		pos.y += sin(u * PI) * 2.3
		flask.global_position = pos
	, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.tween_callback(func() -> void:
		if is_instance_valid(flask):
			flask.queue_free()
		if on_land.is_valid():
			on_land.call()
	)

## The lingering pool of venom mist: a sickly glowing floor, a creeping ring of
## drifting gas blobs and a scatter of popping bubbles. Deals its damage through
## the shared hazard ticker until it thins out.
func _spawn_poison_cloud_hazard(center: Vector3, radius: float, duration: float, tick_damage: float, interval: float, poison_damage: float, poison_duration: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	_hazards.append({
		"kind": "circle",
		"center": center,
		"radius": radius,
		"damage": tick_damage,
		"interval": interval,
		"timer": 0.25,
		"life": duration,
		"tick_poison": poison_damage,
		"poison_duration": poison_duration,
		"color": color,
	})
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + 0.05, center.z)
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(radius * 2.6, radius * 2.6)
	pool.mesh = pool_mesh
	var pool_mat := _fx_material(color, 0.22, 0.26)
	pool_mat.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_mat
	pool.rotation.x = -PI * 0.5
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)
	var ring_mat := _fx_material(color, 0.5, 0.6)
	var ring := _make_rune_mesh(radius * 0.82, radius * 0.9, 40, ring_mat)
	root.add_child(ring)
	ring.scale = Vector3(0.3, 1.0, 0.3)
	var open := ring.create_tween()
	open.tween_property(ring, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Drifting gas blobs: overlapping translucent spheres that swell out of the
	# shattered flask and breathe up and down for as long as the cloud lives.
	var blob_mat := _fx_material(color.lightened(0.08), 0.16, 0.26)
	var blob_dark := _fx_material(color.darkened(0.2), 0.12, 0.30)
	for i in 7:
		var angle := TAU * float(i) / 7.0 + randf_range(-0.25, 0.25)
		var dist := radius * randf_range(0.15, 0.58)
		var blob := Node3D.new()
		blob.position = Vector3(cos(angle) * dist, randf_range(0.28, 0.72), sin(angle) * dist)
		root.add_child(blob)
		var blob_radius := radius * randf_range(0.26, 0.42)
		var blob_mesh := SphereMesh.new()
		blob_mesh.radius = blob_radius
		blob_mesh.height = blob_radius * 1.5
		blob_mesh.radial_segments = 10
		blob_mesh.rings = 5
		_fx_add_mesh(blob, blob_mesh, blob_mat if i % 2 == 0 else blob_dark, Vector3.ZERO)
		var halo := _fx_glow_quad(blob_radius * 2.6, color.lightened(0.15), 0.2, 0.4)
		blob.add_child(halo)
		var base_y: float = blob.position.y
		blob.scale = Vector3.ONE * 0.2
		var puff := blob.create_tween()
		puff.tween_interval(0.04 * float(i))
		puff.tween_property(blob, "scale", Vector3.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var drift := blob.create_tween().set_loops()
		drift.tween_property(blob, "position:y", base_y + randf_range(0.12, 0.24), 0.9 + 0.1 * float(i % 4)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(blob, "position:y", base_y - randf_range(0.04, 0.12), 1.0 + 0.1 * float(i % 3)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(blob, "position:y", base_y, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Bubbles welling up and popping on the surface of the pool.
	var bubble_mat := _fx_material(color.lightened(0.4), 0.7, 0.8)
	for i in 9:
		var bubble_angle := TAU * float(i) / 9.0 + randf_range(-0.3, 0.3)
		var bubble_dist := radius * sqrt(randf()) * 0.66
		var bubble := _fx_add_mesh(
			root,
			_fx_sphere_mesh(randf_range(0.07, 0.14), 6, 3),
			bubble_mat,
			Vector3(cos(bubble_angle) * bubble_dist, 0.04, sin(bubble_angle) * bubble_dist)
		)
		bubble.scale = Vector3.ONE * 0.05
		var pop := bubble.create_tween().set_loops()
		pop.tween_interval(randf_range(0.15, 0.7))
		pop.tween_property(bubble, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		pop.tween_property(bubble, "scale", Vector3.ONE * 0.05, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.1
	light.omni_range = radius * 2.0 + 1.5
	light.position = Vector3(0.0, 0.8, 0.0)
	light.shadow_enabled = false
	root.add_child(light)
	_fade_fx_tree(root, 0.6, maxf(duration - 0.6, 0.1))
	if VFXKit.enabled():
		var base := Vector3(center.x, center.y + 0.12, center.z)
		VFXKit.ring_burst(parent, Vector3(center.x, center.y + 0.07, center.z), color, radius, 0.5, {"scale": 0.9, "amount": 22})
		VFXKit.flash(parent, base + Vector3(0.0, 0.7, 0.0), color, 2.8, 0.26)
		var gas := VFXKit.ambient_emitter(parent, Vector3.ZERO, color.lightened(0.08), {
			"amount": 22, "lifetime": 1.5, "radius": radius * 0.62,
			"spread": 70.0, "direction": Vector3.UP,
			"speed_min": 0.2, "speed_max": 0.7,
			"gravity": Vector3(0.0, 0.25, 0.0), "damping": 0.3,
			"scale": 0.7, "turbulence": 0.9, "explosiveness": 0.1,
		})
		if gas != null:
			gas.global_position = base
			VFXKit.stop_emitter(gas, duration + 0.4)

## Eviscerate: one crossing cut of the dagger — alternating diagonal crimson
## arcs that sweep across the foe in front of the hero.
func _spawn_rend_cut(flip: bool, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = global_position + Vector3(0.0, 1.22 if flip else 1.0, 0.0) + forward * (0.95 if flip else 0.8)
	var base_tilt := 0.86 if flip else -0.86
	root.rotation = Vector3(0.0, _forward_yaw(), base_tilt + 0.5)
	var layers := [
		[_fx_material(color, 0.22, 0.20), Vector3(2.05, 0.30, 0.05)],
		[_fx_material(color, 0.52, 0.42), Vector3(1.95, 0.16, 0.05)],
		[_fx_material(color.lightened(0.2), 0.78, 0.9), Vector3(1.9, 0.055, 0.06)],
		[_fx_material(color.lightened(0.5), 1.0, 0.95), Vector3(1.75, 0.022, 0.07)],
	]
	for entry in layers:
		_fx_box(root, entry[1], entry[0], Vector3.ZERO)
	root.scale = Vector3(0.25, 1.0, 1.0)
	var sweep := root.create_tween().set_parallel(true)
	sweep.tween_property(root, "rotation:z", base_tilt - 0.55, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sweep.tween_property(root, "scale", Vector3.ONE, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, 0.16, 0.10)
	if VFXKit.enabled():
		var chest := root.global_position + forward * 0.5
		VFXKit.sparks(parent, chest, color.lightened(0.25), {
			"amount": 9, "scale": 0.55, "speed": 5.0, "lifetime": 0.3, "spread": 55.0,
			"direction": forward, "quad": "glow", "align": false,
			"gravity": Vector3(0.0, -4.0, 0.0), "explosiveness": 0.95,
		})
		VFXKit.light_burst(parent, chest, color, 1.4, 3.6, 0.2)

## Coup de Grâce: measures every foe in the blade's arc and brings the final
## blade down on the one closest to death. The blow grows heavier the more
## wounded its victim already is, and heavier still under the threshold.
func _execute_strike(reach: float, damage: float, min_dot: float, bonus: float, threshold: float, threshold_mult: float, color: Color) -> void:
	var forward := _aim_direction()
	var victim: Node3D = null
	var victim_ratio := 1.0
	var reach_limit := reach + 0.45
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("take_damage"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > reach_limit:
			continue
		if distance > 0.6 and forward.dot(offset / distance) < min_dot:
			continue
		var ratio := 0.5
		var max_hp: Variant = candidate.get("max_health")
		var hp: Variant = candidate.get("health")
		if (max_hp is float or max_hp is int) and (hp is float or hp is int) and float(max_hp) > 0.0:
			ratio = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		if victim == null or ratio < victim_ratio:
			victim = candidate as Node3D
			victim_ratio = ratio
	if victim == null:
		var empty_point := global_position + forward * minf(reach * 0.72, 2.2)
		empty_point.y = global_position.y
		_spawn_execute_fx(empty_point, color, false)
		return
	var multiplier := 1.0 + bonus * (1.0 - victim_ratio)
	var below_threshold := victim_ratio <= threshold
	if below_threshold:
		multiplier *= threshold_mult
	var dealt := (damage * multiplier + _weapon_power + _buff_power) * offhand_damage_multiplier("melee")
	var hit_point := victim.global_position
	victim.take_damage(dealt, hit_point + Vector3(0.0, 1.0, 0.0))
	if victim.has_method("apply_slow"):
		victim.call("apply_slow", 0.55, 1.4 if below_threshold else 0.8)
	enemy_hit.emit(victim, dealt)
	_spawn_execute_fx(Vector3(hit_point.x, global_position.y, hit_point.z), color, true)

## The falling blade of Coup de Grâce: a blood-seal circle opens under the
## condemned mark while a heavy guillotine slab drops out of the air, strikes
## with a wide burst and is drawn back up as the seals fade.
func _spawn_execute_fx(point: Vector3, color: Color, on_victim: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var yaw := _forward_yaw()
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(point.x, point.y + 0.05, point.z)
	var ring_mat := _fx_material(color, 0.5, 0.78)
	var outer := _make_rune_mesh(1.02, 1.2, 40, ring_mat)
	root.add_child(outer)
	var inner_mat := _fx_material(color.lightened(0.3), 0.8, 0.72)
	var inner := _make_rune_mesh(0.56, 0.66, 28, inner_mat)
	root.add_child(inner)
	outer.scale = Vector3(0.3, 1.0, 0.3)
	var open := outer.create_tween().set_parallel(true)
	open.tween_property(outer, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	open.tween_property(outer, "rotation:y", 1.6, 0.9)
	inner.scale = Vector3(0.2, 1.0, 0.2)
	var open_inner := inner.create_tween()
	open_inner.tween_property(inner, "scale", Vector3.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var blade := Node3D.new()
	root.add_child(blade)
	blade.position = Vector3(0.0, 6.2, 0.0)
	blade.rotation = Vector3(0.0, yaw, 0.32)
	var steel := _fx_material(color.darkened(0.2), 0.2, 0.92)
	var edge := _fx_material(color.lightened(0.35), 0.9, 0.95)
	var aura := _fx_material(color, 0.3, 0.22)
	_fx_box(blade, Vector3(1.5, 2.7, 0.42), aura, Vector3(0.0, 0.9, 0.0))
	_fx_box(blade, Vector3(0.95, 2.5, 0.16), steel, Vector3(0.0, 0.95, 0.0))
	_fx_box(blade, Vector3(0.16, 2.6, 0.2), edge, Vector3(-0.52, 0.9, 0.0))
	_fx_box(blade, Vector3(0.2, 2.2, 0.2), edge, Vector3(0.0, 0.95, 0.0))
	_fx_box(blade, Vector3(1.5, 0.34, 0.5), steel, Vector3(0.0, 2.32, 0.0))
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.66
	tip_mesh.height = 1.15
	tip_mesh.radial_segments = 4
	_fx_add_mesh(blade, tip_mesh, steel, Vector3(0.0, -1.25, 0.0), Vector3(PI, PI * 0.25, 0.0))
	var blade_halo := _fx_glow_quad(4.4, color.lightened(0.1), 0.28, 0.45)
	blade_halo.position = Vector3(0.0, 0.8, 0.0)
	blade.add_child(blade_halo)
	var fall := blade.create_tween()
	fall.tween_interval(0.05)
	fall.tween_property(blade, "position:y", 0.9, 0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(_execute_impact.bind(point, color, on_victim))
	fall.tween_interval(0.24)
	fall.tween_property(blade, "position:y", 5.6, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_fade_fx_tree(root, 0.24, 0.66)

## The instant the guillotine blade lands: a vertical wide slash, sparks and a
## pillar of light over the condemned spot.
func _execute_impact(point: Vector3, color: Color, on_victim: bool) -> void:
	if not is_inside_tree():
		return
	var yaw := _forward_yaw()
	var ground := Vector3(point.x, point.y, point.z)
	_spawn_wide_slash(ground, color, 1.55, 0.44, 200.0, yaw, 1.0, 0.45)
	_spawn_shockwave_at(ground, color, 2.3, 0.5)
	_spawn_ground_rays(ground, 2.4, color, 9, 0.18, 0.42, 0.9)
	if on_victim:
		_spawn_light_pillar(ground, 0.42, 5.4, color, 0.34, 0.0, 1.0)
		_spawn_impact_sparks(Vector3(point.x, point.y + 1.0, point.z), color.lightened(0.3))
	var parent := get_parent()
	if parent != null and VFXKit.enabled():
		var chest := Vector3(point.x, point.y + (1.0 if on_victim else 0.15), point.z)
		VFXKit.flash(parent, chest, color.lightened(0.1), 3.4 if on_victim else 2.4, 0.24)
		VFXKit.light_burst(parent, chest, color, 3.6, 7.0, 0.3)
		VFXKit.ring_burst(parent, Vector3(point.x, point.y + 0.08, point.z), color, 2.4, 0.42, {"scale": 0.9, "amount": 22})
		VFXKit.sparks(parent, chest, color.lightened(0.25), {
			"amount": 22 if on_victim else 12, "scale": 0.7, "speed": 6.0, "lifetime": 0.42, "spread": 180.0,
			"direction": Vector3.UP, "quad": "glow", "align": false,
			"gravity": Vector3(0.0, -8.0, 0.0), "explosiveness": 0.95,
		})

## Fox Ward: a mint ward circle opens under the hero while three foxfire wisps
## with trailing tail ribbons orbit overhead, bobbing as they circle.
func _spawn_fox_ward_fx(color: Color, count: int, orbit: float, duration: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(0.0, 0.06, 0.0)
	var ring_mat := _fx_material(color, 0.55, 0.72)
	var ring := _make_rune_mesh(orbit * 0.84, orbit * 0.96, 36, ring_mat)
	root.add_child(ring)
	ring.scale = Vector3(0.25, 1.0, 0.25)
	var open := ring.create_tween()
	open.tween_property(ring, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var inner_mat := _fx_material(color.lightened(0.3), 0.85, 0.66)
	var inner := _make_rune_mesh(orbit * 0.34, orbit * 0.42, 28, inner_mat)
	root.add_child(inner)
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(orbit * 2.3, orbit * 2.3)
	pool.mesh = pool_mesh
	var pool_mat := _fx_material(color, 0.22, 0.2)
	pool_mat.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_mat
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0.0, 0.01, 0.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(pivot)
	var outer_mat := _fx_material(color, 0.56, 0.62)
	var mid_mat := _fx_material(color.lightened(0.25), 0.8, 0.82)
	var hot_mat := _fx_material(Color(1.0, 0.98, 0.92, 1.0), 1.0, 0.95)
	var ribbon_mat := _fx_material(color, 0.4, 0.42)
	for i in count:
		var angle := TAU * float(i) / float(maxi(1, count))
		var wisp := Node3D.new()
		wisp.position = Vector3(cos(angle) * orbit, sin(angle * 2.0) * 0.12, sin(angle) * orbit)
		pivot.add_child(wisp)
		_fx_add_mesh(wisp, _fx_cone_mesh(0.22, 0.62), outer_mat, Vector3(0.0, 0.31, 0.0))
		_fx_add_mesh(wisp, _fx_cone_mesh(0.13, 0.44), mid_mat, Vector3(0.0, 0.22, 0.0))
		_fx_add_mesh(wisp, _fx_cone_mesh(0.06, 0.28), hot_mat, Vector3(0.0, 0.14, 0.0))
		_fx_add_mesh(wisp, _fx_sphere_mesh(0.11, 6, 3), hot_mat, Vector3.ZERO)
		var halo := _fx_glow_quad(1.6, color.lightened(0.2), 0.34, 0.5)
		halo.position = Vector3(0.0, 0.3, 0.0)
		wisp.add_child(halo)
		# Three trailing tail ribbons that stream behind each orbiting wisp.
		for tail_i in 3:
			var streamer := _fx_box(
				wisp,
				Vector3(0.06, 0.36 + 0.08 * float(tail_i), 0.02),
				ribbon_mat,
				Vector3(-0.18 - 0.08 * float(tail_i), -0.12 - 0.10 * float(tail_i), 0.08 * float(tail_i - 1))
			)
			streamer.rotation.z = 0.85 + 0.12 * float(tail_i)
		var base_y: float = wisp.position.y
		var bob := wisp.create_tween().set_loops()
		bob.tween_property(wisp, "position:y", base_y + 0.16, 0.55 + 0.1 * float(i % 3)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(wisp, "position:y", base_y - 0.06, 0.6 + 0.08 * float(i % 2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(wisp, "position:y", base_y, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var spin := pivot.create_tween()
	spin.tween_property(pivot, "rotation:y", TAU, maxf(duration, 0.3)).set_trans(Tween.TRANS_LINEAR)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = orbit * 2.0 + 1.5
	light.position = Vector3(0.0, 1.0, 0.0)
	light.shadow_enabled = false
	root.add_child(light)
	_fade_fx_tree(root, 0.4, maxf(duration - 0.4, 0.05))
	if VFXKit.enabled():
		var base := global_position + Vector3(0.0, 0.12, 0.0)
		VFXKit.ring_burst(parent, Vector3(global_position.x, global_position.y + 0.07, global_position.z), color, orbit + 0.5, 0.45, {"scale": 0.9, "amount": 20})
		VFXKit.flash(parent, base + Vector3(0.0, 0.95, 0.0), color, 2.2, 0.24)
		VFXKit.light_burst(parent, base + Vector3(0.0, 1.0, 0.0), color, 2.0, orbit + 2.4, 0.34)
		VFXKit.embers(parent, base, color.lightened(0.15), {
			"shape": "ring", "ring_radius": orbit * 0.9, "ring_inner": orbit * 0.55,
			"amount": 18, "lifetime": 0.9, "explosiveness": 0.3,
			"speed_min": 0.3, "speed_max": 1.1, "gravity": Vector3(0.0, 0.9, 0.0),
			"scale": 0.65, "turbulence": 0.9, "tangential": 0.9,
		})

## Soul Lantern: a paper lantern kindles itself above the hero's head, rises
## slowly and sways on an unseen cord while spilling warm rose-gold light.
func _spawn_soul_lantern_fx(color: Color, duration: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = global_position
	var lantern := Node3D.new()
	root.add_child(lantern)
	lantern.position = Vector3(0.0, 3.05, 0.0)
	lantern.rotation = Vector3(0.0, rotation.y, 0.0)
	lantern.scale = Vector3.ONE * 0.1
	var unfurl := lantern.create_tween().set_parallel(true)
	unfurl.tween_property(lantern, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	unfurl.tween_property(lantern, "position:y", 3.75, maxf(duration * 0.8, 0.4)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var sway := lantern.create_tween().set_loops()
	sway.tween_property(lantern, "rotation:z", 0.16, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(lantern, "rotation:z", -0.16, 0.78).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(lantern, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Glowing paper body with lacquer ribs and dark wooden caps.
	var paper_mat := _fx_material(color.lightened(0.12), 0.85, 0.72)
	var rib_mat := _fx_material(color.darkened(0.5), 0.08, 0.9)
	var cap_mat := _fx_material(color.darkened(0.62), 0.05, 0.95)
	var core_mat := _fx_material(Color(1.0, 0.97, 0.88, 1.0), 1.0, 0.95)
	var paper_mesh := _fx_sphere_mesh(0.3, 12, 6)
	paper_mesh.height = 0.84
	_fx_add_mesh(lantern, paper_mesh, paper_mat, Vector3.ZERO)
	_fx_add_mesh(lantern, _fx_sphere_mesh(0.13, 8, 4), core_mat, Vector3.ZERO)
	for rib_i in 3:
		var rib_ring := _make_rune_mesh(0.285, 0.325, 24, rib_mat)
		rib_ring.position = Vector3(0.0, (float(rib_i) - 1.0) * 0.2, 0.0)
		var rib_girth := 0.92 if rib_i == 1 else 0.78
		rib_ring.scale = Vector3(rib_girth, 1.0, rib_girth)
		lantern.add_child(rib_ring)
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.17
	cap_mesh.bottom_radius = 0.2
	cap_mesh.height = 0.07
	cap_mesh.radial_segments = 10
	_fx_add_mesh(lantern, cap_mesh, cap_mat, Vector3(0.0, 0.42, 0.0))
	_fx_add_mesh(lantern, cap_mesh, cap_mat, Vector3(0.0, -0.42, 0.0))
	var tassel := _fx_box(lantern, Vector3(0.045, 0.42, 0.045), _fx_material(color, 0.6, 0.85), Vector3(0.0, -0.68, 0.0))
	var tassel_tip := _fx_add_mesh(lantern, _fx_cone_mesh(0.09, 0.24), _fx_material(color.lightened(0.2), 0.8, 0.9), Vector3(0.0, -0.98, 0.0), Vector3(PI, 0.0, 0.0))
	var tassel_sway := tassel.create_tween().set_loops()
	tassel_sway.tween_property(tassel, "rotation:z", 0.22, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tassel_sway.tween_property(tassel, "rotation:z", -0.22, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tassel_sway.tween_property(tassel, "rotation:z", 0.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var tip_sway := tassel_tip.create_tween().set_loops()
	tip_sway.tween_property(tassel_tip, "rotation:z", 0.26, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tip_sway.tween_property(tassel_tip, "rotation:z", -0.26, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tip_sway.tween_property(tassel_tip, "rotation:z", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var halo := _fx_glow_quad(3.2, color, 0.34, 0.55)
	lantern.add_child(halo)
	var crown := _fx_glow_quad(2.2, Color(1.0, 0.9, 0.74, 1.0), 0.22, 0.5)
	crown.position = Vector3(0.0, 0.04, 0.0)
	lantern.add_child(crown)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 7.5
	light.position = Vector3(0.0, 0.1, 0.0)
	light.shadow_enabled = false
	lantern.add_child(light)
	_fade_fx_tree(root, 0.5, maxf(duration - 0.5, 0.05))
	if VFXKit.enabled():
		var bloom_at := global_position + Vector3(0.0, 2.4, 0.0)
		VFXKit.flash(parent, bloom_at, color, 2.6, 0.32)
		VFXKit.light_burst(parent, bloom_at, color, 2.4, 6.5, 0.46)
		VFXKit.ring_burst(parent, Vector3(global_position.x, global_position.y + 0.08, global_position.z), color, 1.8, 0.5, {"scale": 0.85, "amount": 18})
		VFXKit.embers(parent, bloom_at, color.lightened(0.18), {
			"amount": 16, "lifetime": 1.3, "radius": 0.7, "speed_min": 0.3, "speed_max": 1.2,
			"spread": 60.0, "direction": Vector3.UP, "gravity": Vector3(0.0, 0.6, 0.0),
			"scale": 0.55, "turbulence": 0.7, "explosiveness": 0.2,
		})

## Kitsune Hex: every foe in reach is seared by violet foxfire, slowed and left
## burning; a talisman is pinned to each of them.
func _kitsune_hex_strike() -> void:
	var damage := float(_skill_data.get("damage", 30.0))
	var radius := float(_skill_data.get("radius", 4.8))
	var slow := float(_skill_data.get("slow", 0.45))
	var slow_duration := float(_skill_data.get("slow_duration", 4.0))
	var hex_damage := float(_skill_data.get("hex_damage", 8.0))
	var hex_duration := float(_skill_data.get("hex_duration", 5.0))
	var seals := maxi(1, int(_skill_data.get("seals", 6)))
	var color := _skill_color()
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("spell")
	var lingering := (hex_damage + (_weapon_power + _buff_power) * 0.2) * offhand_damage_multiplier("spell")
	var targets: Array[Vector3] = []
	var spark_at := Vector3.ZERO
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("take_damage"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - global_position
		offset.y = 0.0
		if offset.length() > radius + 0.45:
			continue
		(candidate as Node3D).take_damage(dealt, global_position + Vector3(0.0, 1.0, 0.0))
		if candidate.has_method("apply_slow"):
			candidate.call("apply_slow", slow, slow_duration)
		if candidate.has_method("apply_poison"):
			candidate.call("apply_poison", lingering, hex_duration, global_position)
		if targets.is_empty():
			spark_at = (candidate as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
		targets.append((candidate as Node3D).global_position)
		enemy_hit.emit(candidate, dealt)
	if not targets.is_empty():
		_spawn_impact_sparks(spark_at, color.lightened(0.25))
	_spawn_hex_fx(radius, seals, targets, color)

## Kitsune Hex staging: a violet rune circle unfurls around the caster, a fan of
## paper talismans flies out to hover and sway over every marked foe, and
## columns of violet foxfire lick up around each one.
func _spawn_hex_fx(radius: float, seals: int, targets: Array[Vector3], color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var forward := _aim_direction()
	var caster_pos := global_position
	var circle := Node3D.new()
	parent.add_child(circle)
	circle.global_position = Vector3(caster_pos.x, caster_pos.y + 0.05, caster_pos.z)
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(radius * 2.4, radius * 2.4)
	pool.mesh = pool_mesh
	var pool_mat := _fx_material(color, 0.2, 0.22)
	pool_mat.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_mat
	pool.rotation.x = -PI * 0.5
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	circle.add_child(pool)
	var ring_mat := _fx_material(color, 0.5, 0.8)
	var outer := _make_rune_mesh(radius * 0.9, radius, 48, ring_mat)
	circle.add_child(outer)
	var mid_mat := _fx_material(color.lightened(0.22), 0.7, 0.68)
	var mid := _make_rune_mesh(radius * 0.52, radius * 0.6, 36, mid_mat)
	circle.add_child(mid)
	var glyphs := Node3D.new()
	circle.add_child(glyphs)
	var glyph_mat := _fx_material(color.lightened(0.4), 1.0, 0.9)
	for i in seals * 3:
		var angle := TAU * float(i) / float(maxi(1, seals * 3))
		var glyph := _fx_box(glyphs, Vector3(0.07, 0.02, 0.24 if i % 2 == 0 else 0.14), glyph_mat, Vector3(cos(angle), 0.02, sin(angle)) * radius * 0.76)
		glyph.rotation.y = -angle
	outer.scale = Vector3(0.2, 1.0, 0.2)
	var unfurl_outer := outer.create_tween()
	unfurl_outer.tween_property(outer, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	mid.scale = Vector3(0.2, 1.0, 0.2)
	var unfurl_mid := mid.create_tween()
	unfurl_mid.tween_property(mid, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var spin := circle.create_tween()
	spin.tween_property(glyphs, "rotation:y", 1.2, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Paper talismans: each flies from the caster's hand to a marked foe, or
	# fans out to hover on its own when there is nobody to pin.
	var paper_mat := _fx_material(Color(1.0, 0.94, 0.8, 1.0), 0.35, 0.94)
	var ink_mat := _fx_material(color, 0.9, 0.95)
	var talismans_root := Node3D.new()
	parent.add_child(talismans_root)
	var fly_from := caster_pos + Vector3(0.0, 1.35, 0.0) + forward * 0.4
	var talisman_count := maxi(seals, targets.size())
	for i in talisman_count:
		var has_foe := i < targets.size()
		var destination := Vector3.ZERO
		if has_foe:
			destination = targets[i] + Vector3(0.0, 1.85 + 0.1 * float(i % 2), 0.0)
		else:
			var spare_angle := float(i - targets.size()) * 1.35 + randf() * 0.4
			destination = caster_pos + Vector3(cos(spare_angle), 0.0, sin(spare_angle)) * radius * 0.55 + Vector3(0.0, 2.2 + 0.25 * float(i % 3), 0.0)
		var talisman := Node3D.new()
		talismans_root.add_child(talisman)
		talisman.global_position = fly_from
		_fx_box(talisman, Vector3(0.30, 0.52, 0.025), paper_mat, Vector3.ZERO)
		_fx_box(talisman, Vector3(0.075, 0.36, 0.03), ink_mat, Vector3(0.0, 0.03, 0.0))
		_fx_box(talisman, Vector3(0.20, 0.05, 0.03), ink_mat, Vector3(0.0, -0.17, 0.0))
		var talisman_halo := _fx_glow_quad(1.05, color.lightened(0.15), 0.32, 0.5)
		talisman_halo.position = Vector3(0.0, 0.0, 0.03)
		talisman.add_child(talisman_halo)
		talisman.look_at(destination, Vector3.UP)
		var travel := func(u: float) -> void:
			if not is_instance_valid(talisman):
				return
			var pos := fly_from.lerp(destination, u)
			pos.y += sin(u * PI) * 1.15
			talisman.global_position = pos
		var fly := talisman.create_tween()
		fly.tween_interval(0.035 * float(i % 4))
		fly.tween_method(travel, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fly.tween_property(talisman, "rotation:z", 0.3, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(talisman, "rotation:z", -0.3, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(talisman, "rotation:z", 0.26, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(talisman, "rotation:z", -0.22, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(talisman, "rotation:z", 0.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade_fx_tree(talismans_root, 0.45, 1.25)
	# Violet foxfire columns on every marked foe.
	var outer_flame := _fx_material(color, 0.5, 0.56)
	var mid_flame := _fx_material(color.lightened(0.25), 0.78, 0.78)
	var core_flame := _fx_material(Color(1.0, 0.94, 1.0, 1.0), 1.0, 0.92)
	for i in targets.size():
		var base_point := targets[i]
		var flames := Node3D.new()
		parent.add_child(flames)
		flames.global_position = Vector3(base_point.x, base_point.y + 0.05, base_point.z)
		for j in 3:
			var flame_angle := TAU * float(j) / 3.0 + float(i) * 0.6
			var flame := Node3D.new()
			flame.position = Vector3(cos(flame_angle) * 0.42, 0.0, sin(flame_angle) * 0.42)
			flames.add_child(flame)
			var tall := 1.5 + 0.3 * float(j % 2)
			_fx_add_mesh(flame, _fx_cone_mesh(0.28, tall), outer_flame, Vector3(0.0, tall * 0.5, 0.0))
			_fx_add_mesh(flame, _fx_cone_mesh(0.18, tall * 0.76), mid_flame, Vector3(0.0, tall * 0.38, 0.0))
			_fx_add_mesh(flame, _fx_cone_mesh(0.09, tall * 0.46), core_flame, Vector3(0.0, tall * 0.23, 0.0))
			var flame_halo := _fx_glow_quad(1.7, color.lightened(0.12), 0.26, 0.45)
			flame_halo.position = Vector3(0.0, 0.7, 0.0)
			flame.add_child(flame_halo)
			flame.scale = Vector3(1.0, 0.04, 1.0)
			var grow := flame.create_tween()
			grow.tween_interval(0.3 + 0.04 * float(j))
			grow.tween_property(flame, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var lick := flame.create_tween().set_loops()
			lick.tween_interval(0.3 + 0.07 * float(j))
			lick.tween_property(flame, "scale", Vector3(0.92, 1.18, 0.92), 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			lick.tween_property(flame, "scale", Vector3(1.06, 0.9, 1.06), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			lick.tween_property(flame, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var seal := _make_rune_mesh(0.62, 0.76, 28, _fx_material(color.lightened(0.2), 0.7, 0.76))
		flames.add_child(seal)
		seal.rotation.x = PI * 0.5
		seal.position = Vector3(0.0, 0.06, 0.0)
		_fade_fx_tree(flames, 0.5, 0.72)
		if VFXKit.enabled():
			VFXKit.flash(parent, base_point + Vector3(0.0, 1.2, 0.0), color, 2.4, 0.24)
			VFXKit.embers(parent, base_point + Vector3(0.0, 0.15, 0.0), color.lightened(0.2), {
				"amount": 16, "lifetime": 0.9, "radius": 0.5, "speed_min": 1.0, "speed_max": 2.8,
				"spread": 30.0, "direction": Vector3.UP, "gravity": Vector3(0.0, 1.0, 0.0),
				"scale": 0.7, "turbulence": 0.9, "explosiveness": 0.6,
			})
	_fade_fx_tree(circle, 0.5, 0.55)
	if VFXKit.enabled():
		VFXKit.ring_burst(parent, caster_pos + Vector3(0.0, 0.08, 0.0), color, radius, 0.5, {"scale": 0.9, "amount": 26})
		VFXKit.flash(parent, caster_pos + Vector3(0.0, 1.1, 0.0), color, 2.8, 0.26)
		VFXKit.light_burst(parent, caster_pos + Vector3(0.0, 1.1, 0.0), color, 2.8, radius + 1.5, 0.36)

# ---------------------------------------------------------------------------
# Ultimate visual effects
# ---------------------------------------------------------------------------

func _forward_yaw() -> float:
	var forward := _aim_direction()
	return atan2(-forward.x, -forward.z)

func _ultimate_center(max_distance: float) -> Vector3:
	var origin := global_position
	var forward := _aim_direction()
	var fallback := origin + forward * (max_distance * 0.55)
	fallback.y = origin.y
	if not _has_aim:
		return fallback
	var offset := _aim_point - origin
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.4:
		return fallback
	if distance > max_distance:
		offset = offset / distance * max_distance
	return origin + offset

func _starfall_spot(center: Vector3, radius: float) -> Vector3:
	var angle := randf() * TAU
	var reach := sqrt(randf()) * radius * 0.9
	return Vector3(center.x + cos(angle) * reach, center.y, center.z + sin(angle) * reach)

func _fx_add_mesh(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, rotation := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position
	node.rotation = rotation
	node.scale = scale
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _fx_box(parent: Node3D, size: Vector3, material: Material, position: Vector3, rotation := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _fx_add_mesh(parent, box, material, position, rotation)

func _fx_sphere_mesh(radius: float, segments := 8, rings := 4) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh

func _collect_fx_materials(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var material := mesh.material_override as StandardMaterial3D
		if material != null and not out.has(material):
			out.append(material)
	elif node is OmniLight3D:
		if not out.has(node):
			out.append(node)
	for child in node.get_children():
		_collect_fx_materials(child, out)

## Fades every additive mesh material and light under `root` together after
## `delay` seconds, then frees the whole tree. Using one helper keeps the big
## ultimate effects from leaking nodes or lingering alpha cards.
func _fade_fx_tree(root: Node3D, duration: float, delay := 0.0) -> void:
	if root == null or not is_instance_valid(root):
		return
	var entries: Array = []
	_collect_fx_materials(root, entries)
	var fade := root.create_tween()
	fade.set_parallel(true)
	for entry in entries:
		if entry is OmniLight3D:
			fade.tween_property(entry, "light_energy", 0.0, duration).set_delay(delay)
		elif entry is StandardMaterial3D:
			fade.tween_property(entry, "albedo_color:a", 0.0, duration).set_delay(delay)
	var cleanup := root.create_tween()
	cleanup.tween_interval(delay + duration + 0.05)
	cleanup.tween_callback(root.queue_free)

## Damages every hostile inside `radius` around an arbitrary world point. Used
## by the ultimates whose impact lands away from the hero or repeats several
## times, so each wave is its own strike instead of one giant hit at cast time.
func _area_strike(center: Vector3, radius: float, damage: float, multiplier := "spell") -> int:
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier(multiplier)
	var struck := 0
	var spark_at := Vector3.ZERO
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if not candidate.has_method("take_damage"):
			continue
		var offset: Vector3 = (candidate as Node3D).global_position - center
		offset.y = 0.0
		if offset.length() > radius + 0.45:
			continue
		(candidate as Node3D).take_damage(dealt, center + Vector3(0.0, 1.0, 0.0))
		if struck == 0:
			spark_at = (candidate as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
		struck += 1
		enemy_hit.emit(candidate, dealt)
	if struck > 0:
		_spawn_impact_sparks(spark_at, _skill_color().lightened(0.2))
	return struck

## Bottom-anchored column of light. Built from a wide transparent sheath, a
## bright core, a ground pool and a soft bloom halo, so it reads from every
## camera angle and works for both charge markers and impact strikes.
func _spawn_light_pillar(center: Vector3, radius: float, height: float, color: Color, duration: float, delay := 0.0, energy := 0.8) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y, center.z)
	var columns := Node3D.new()
	root.add_child(columns)

	# The sheath is only a faint tint; most of the column's body comes from
	# the camera-facing glow so it feathers into the air instead of reading as
	# a hard plastic cone.
	# Pure albedo + additive keeps the column a translucent tint of light.
	# Any emission here stacks past 1.0 and clips the whole pillar to flat
	# white; the body of the column comes from the soft billboard glows.
	var outer_material := _fx_material(color, 0.0, 0.16)
	var outer_mesh := CylinderMesh.new()
	outer_mesh.top_radius = radius * 0.42
	outer_mesh.bottom_radius = radius
	outer_mesh.height = height
	outer_mesh.radial_segments = 12
	_fx_add_mesh(columns, outer_mesh, outer_material, Vector3(0.0, height * 0.5, 0.0))

	var core_material := _fx_material(color.lightened(0.12), 0.0, 0.34)
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = radius * 0.10
	core_mesh.bottom_radius = radius * 0.24
	core_mesh.height = height
	core_mesh.radial_segments = 10
	_fx_add_mesh(columns, core_mesh, core_material, Vector3(0.0, height * 0.5, 0.0))

	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(radius * 3.4, radius * 3.4)
	pool.mesh = pool_mesh
	var pool_material := _fx_material(color, 0.0, 0.42)
	pool_material.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_material
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0.0, 0.03, 0.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)

	var halo := _fx_glow_quad(height * 0.56, color.lightened(0.04), 0.34, 0.0)
	halo.position = Vector3(0.0, height * 0.34, 0.0)
	root.add_child(halo)
	var inner_halo := _fx_glow_quad(height * 0.26, color.lightened(0.20), 0.42, 0.0)
	inner_halo.position = Vector3(0.0, height * 0.32, 0.0)
	root.add_child(inner_halo)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4 + energy * 0.9
	light.omni_range = radius * 4.0 + 2.5
	light.omni_attenuation = 1.4
	light.position = Vector3(0.0, minf(height * 0.35, 3.0), 0.0)
	light.shadow_enabled = false
	root.add_child(light)

	columns.scale = Vector3(1.0, 0.02, 1.0)
	var grow := root.create_tween()
	grow.set_parallel(true)
	grow.tween_property(columns, "scale:y", 1.0, 0.16).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, maxf(duration - 0.10, 0.10), delay + 0.10)

## Flat rays fanning out from a point on the ground. A cheap radial punctuation
## mark that reads as force spilling out of a shockwave.
func _spawn_ground_rays(center: Vector3, radius: float, color: Color, count: int, width: float, duration: float, energy := 0.7, delay := 0.0) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + 0.045, center.z)
	var material := _fx_material(color, minf(energy * 0.45, 0.55), 0.52)
	for i in maxi(1, count):
		var angle := TAU * float(i) / float(maxi(1, count))
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var ray := _fx_box(root, Vector3(width, 0.022, radius * 0.92), material, direction * (radius * 0.46))
		ray.rotation.y = atan2(direction.x, direction.z)
	root.scale = Vector3(0.3, 1.0, 0.3)
	var grow := root.create_tween()
	grow.tween_property(root, "scale", Vector3.ONE, 0.22).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, duration * 0.65, delay + duration * 0.35)

## A huge billboard flare high above the field: the sign that something is
## gathering in the sky before it comes down.
func _spawn_sky_flare(center: Vector3, color: Color, size: float, duration: float, height: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var flare := _fx_glow_quad(size, color.lightened(0.12), 0.0, 0.85)
	parent.add_child(flare)
	flare.global_position = Vector3(center.x, center.y + height, center.z)
	flare.scale = Vector3.ONE * 0.55
	var material := flare.material_override as StandardMaterial3D
	var fade_in := minf(0.18, duration * 0.3)
	var fade_out := maxf(duration - fade_in, 0.1)
	var tween := flare.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.55, fade_in)
	tween.parallel().tween_property(flare, "scale", Vector3.ONE * 1.1, fade_in)
	tween.tween_property(material, "albedo_color:a", 0.0, fade_out)
	tween.parallel().tween_property(flare, "scale", Vector3.ONE * 1.35, fade_out)
	tween.tween_callback(flare.queue_free)

## Ultimate-scale crescent. `_spawn_arc_slash` is clamped to arm's length for
## normal swings; this helper builds a ribbon at any radius so a falling sword
## or a dozen shadow slashes can cut across a whole clearing.
func _spawn_wide_slash(center: Vector3, color: Color, radius: float, duration: float, sweep_degrees := 240.0, yaw := 0.0, height := 1.2, tilt := 0.2) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + height, center.z)
	root.rotation = Vector3(tilt, yaw, 0.0)
	var full_circle := sweep_degrees >= 359.0
	var half := deg_to_rad(sweep_degrees) * 0.5
	var halo := _fx_material(color, 0.24, 0.22)
	var core := _fx_material(color.lightened(0.16), 0.68, 0.88)
	var hot := _fx_material(color.lightened(0.42), 1.05, 0.90)
	var curtain := _fx_material(color, 0.32, 0.26)
	var layers := [
		[halo, _make_arc_ribbon(radius, half, full_circle, radius * 0.16, 72, false), 0.0],
		[curtain, _make_arc_ribbon(radius, half, full_circle, radius * 0.22, 72, true), 0.0],
		[core, _make_arc_ribbon(radius, half, full_circle, radius * 0.06, 72, false), 0.03],
		[hot, _make_arc_ribbon(radius, half, full_circle, radius * 0.024, 72, false), 0.06],
	]
	for entry in layers:
		var layer := MeshInstance3D.new()
		layer.mesh = entry[1]
		layer.material_override = entry[0]
		layer.position = Vector3(0.0, float(entry[2]), 0.0)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(layer)
	var bloom := _fx_glow_quad(radius * 0.95, color.lightened(0.12), 0.14, 0.3)
	bloom.position = Vector3(0.0, 0.05, 0.0)
	root.add_child(bloom)
	var spin := root.create_tween()
	spin.tween_property(root, "rotation:y", yaw + deg_to_rad(sweep_degrees), duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, duration * 0.85, duration * 0.15)

## The golden sword of Sovereign's Verdict: a colossal spectral blade built
## from glowing primitive blocks, floating above the marked ground until it is
## called down.
func _spawn_spectral_sword(center: Vector3, color: Color) -> void:
	_clear_ult_sword()
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	# Kept low enough that the whole blade hangs in frame above the marked
	# ground from a normal third-person camera, not just its tip.
	var hover_y := center.y + 7.6
	root.global_position = Vector3(center.x, hover_y, center.z)
	root.rotation = Vector3(0.0, rotation.y + 0.35, 0.0)
	root.scale = Vector3.ONE * 0.80
	# Low-energy additive layers: the aura, blade and core stack, so keeping
	# each layer translucent lets the sword silhouette stay crisp instead of
	# clipping to a white bar.
	var aura := _fx_material(color, 0.0, 0.14)
	var blade := _fx_material(color.lightened(0.05), 0.0, 0.46)
	var hot := _fx_material(color.lightened(0.28), 0.16, 0.72)
	_fx_box(root, Vector3(2.35, 7.5, 0.50), aura, Vector3(0.0, 0.72, 0.0))
	_fx_box(root, Vector3(1.72, 7.2, 0.26), blade, Vector3(0.0, 0.72, 0.0))
	_fx_box(root, Vector3(0.62, 7.0, 0.32), hot, Vector3(0.0, 0.76, 0.0))
	_fx_box(root, Vector3(1.22, 1.5, 0.26), blade, Vector3(0.0, -3.45, 0.0))
	_fx_box(root, Vector3(0.74, 1.0, 0.26), blade, Vector3(0.0, -4.5, 0.0))
	_fx_box(root, Vector3(0.30, 0.62, 0.26), hot, Vector3(0.0, -5.10, 0.0))
	_fx_box(root, Vector3(4.4, 0.55, 0.66), hot, Vector3(0.0, 4.50, 0.0))
	_fx_add_mesh(root, _fx_sphere_mesh(0.34, 8, 4), hot, Vector3(2.15, 4.50, 0.0))
	_fx_add_mesh(root, _fx_sphere_mesh(0.34, 8, 4), hot, Vector3(-2.15, 4.50, 0.0))
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.20
	grip_mesh.bottom_radius = 0.23
	grip_mesh.height = 1.8
	grip_mesh.radial_segments = 8
	_fx_add_mesh(root, grip_mesh, blade, Vector3(0.0, 5.55, 0.0))
	_fx_add_mesh(root, _fx_sphere_mesh(0.44, 8, 4), hot, Vector3(0.0, 6.55, 0.0))
	var halo := _fx_glow_quad(8.4, color.lightened(0.12), 0.32, 0.35)
	halo.position = Vector3(0.0, 0.4, 0.0)
	root.add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.8
	light.omni_range = 16.0
	light.omni_attenuation = 1.4
	light.position = Vector3(0.0, 1.0, 0.0)
	light.shadow_enabled = false
	root.add_child(light)
	_ult_sword = root
	_ult_sword_tween = root.create_tween().set_loops()
	_ult_sword_tween.tween_property(root, "global_position:y", hover_y + 0.65, 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ult_sword_tween.tween_property(root, "global_position:y", hover_y, 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _clear_ult_sword() -> void:
	if _ult_sword_tween != null and _ult_sword_tween.is_valid():
		_ult_sword_tween.kill()
	_ult_sword_tween = null
	if _ult_sword != null and is_instance_valid(_ult_sword):
		_ult_sword.queue_free()
	_ult_sword = null

## One falling star of Starfall: a bright core with a long tail and halo,
## dropping from high above the marked spot and detonating on contact.
func _spawn_falling_star(spot: Vector3, delay: float, blast_radius: float, damage: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(spot.x, spot.y + 16.0, spot.z)
	var core_material := _fx_material(color.lightened(0.34), 1.1, 0.95)
	_fx_add_mesh(root, _fx_sphere_mesh(0.34, 8, 4), core_material, Vector3.ZERO)
	var tail_material := _fx_material(color, 0.78, 0.60)
	var tail_mesh := CylinderMesh.new()
	tail_mesh.top_radius = 0.04
	tail_mesh.bottom_radius = 0.30
	tail_mesh.height = 3.9
	tail_mesh.radial_segments = 6
	_fx_add_mesh(root, tail_mesh, tail_material, Vector3(0.0, 2.0, 0.0))
	var halo := _fx_glow_quad(2.7, color.lightened(0.16), 0.55, 0.7)
	root.add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.shadow_enabled = false
	root.add_child(light)
	var tween := root.create_tween()
	tween.tween_interval(maxf(delay, 0.0))
	tween.tween_property(root, "global_position", Vector3(spot.x, spot.y + 0.22, spot.z), 0.17) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_star_impact(spot, blast_radius, damage, color)
	)
	tween.tween_callback(root.queue_free)

func _star_impact(spot: Vector3, blast_radius: float, damage: float, color: Color) -> void:
	_area_strike(spot, blast_radius, damage, "missile")
	_spawn_shockwave_at(spot, color.lightened(0.15), blast_radius, 0.42)
	_spawn_ground_rays(spot, blast_radius, color, 8, 0.22, 0.42, 0.8)
	_spawn_light_pillar(spot, 0.55, 6.0, color.lightened(0.20), 0.38, 0.0, 0.75)
	_spawn_cast_flash(spot + Vector3(0.0, 0.5, 0.0), color, false)

## The Nine-Tail Requiem: nine sinuous foxfire tails, each a dense chain of
## small tapering embers that rises from the caster, sweeps out over the field
## and curls back at the tip like a fox's brush. A soft glow rides the spine of
## every tail so the beads read as one continuous plume of spirit flame.
func _spawn_nine_tails(center: Vector3, radius: float, color: Color, duration: float, phase: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(center.x, center.y + 0.12, center.z)
	var mat_a := _fx_material(color, 0.58, 0.60)
	var mat_b := _fx_material(color.lightened(0.14), 0.68, 0.64)
	var tip_mat := _fx_material(color.lightened(0.30), 0.80, 0.74)
	var seg_count := 16
	var seg_meshes: Array[SphereMesh] = []
	for j in seg_count:
		var u := float(j) / float(seg_count - 1)
		seg_meshes.append(_fx_sphere_mesh(lerpf(0.30, 0.065, u), 8, 4))
	for i in 9:
		var tail := Node3D.new()
		tail.rotation.y = phase + TAU * float(i) / 9.0
		root.add_child(tail)
		var tail_height := 1.95 + 0.6 * float(i % 3)
		var spread := 0.28 + 0.08 * float((i * 2) % 3)
		var bend := 0.35 + 0.12 * float(i % 2)
		for j in seg_count:
			var u := float(j) / float(seg_count - 1)
			var reach := radius * (spread + 0.50 * u)
			var lift := 0.22 + tail_height * sin(u * PI * 0.78) + 0.55 * u
			# S-curve: bows out to one side, then flicks the tip back the other
			# way so each plume reads as a brush tail rather than a spoke.
			var curl := sin(u * PI * 1.45 + float(i) * 0.55) * bend * u
			var pos := Vector3(curl, lift, -reach)
			var material := mat_a if i % 2 == 0 else mat_b
			if j >= seg_count - 2:
				material = tip_mat
			_fx_add_mesh(tail, seg_meshes[j], material, pos)
		# A soft ribbon of light under the beads binds the chain together.
		for k in 4:
			var u := (float(k) + 0.5) / 4.0
			var reach := radius * (spread + 0.50 * u)
			var lift := 0.22 + tail_height * sin(u * PI * 0.78) + 0.55 * u
			var curl := sin(u * PI * 1.45 + float(i) * 0.55) * bend * u
			var halo := _fx_glow_quad(lerpf(2.2, 0.95, u), color.lightened(0.08), 0.24, 0.34)
			halo.position = Vector3(curl, lift, -reach)
			tail.add_child(halo)
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(radius * 2.3, radius * 2.3)
	pool.mesh = pool_mesh
	var pool_material := _fx_material(color, 0.26, 0.22)
	pool_material.albedo_texture = _fx_glow_texture()
	pool.material_override = pool_material
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0.0, -0.08, 0.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool)
	root.scale = Vector3.ONE * 0.15
	var grow := root.create_tween()
	grow.tween_property(root, "scale", Vector3.ONE, 0.42) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var spin := root.create_tween()
	spin.tween_property(root, "rotation:y", TAU * 0.55, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fade_fx_tree(root, 0.55, maxf(duration - 0.42, 0.30))

func _fx_foxfire_burst(center: Vector3, radius: float, color: Color, count: int) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var mesh := _fx_sphere_mesh(0.11, 6, 3)
	for i in maxi(1, count):
		var mote := MeshInstance3D.new()
		mote.mesh = mesh
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mote)
		var material := _fx_material(color.lightened(randf_range(0.0, 0.22)), 0.95, 0.9)
		mote.material_override = material
		var angle := TAU * float(i) / float(maxi(1, count)) + randf() * 0.4
		var start := Vector3(center.x, center.y + randf_range(0.2, 0.8), center.z)
		mote.global_position = start
		var halo := _fx_glow_quad(randf_range(0.7, 1.1), color.lightened(0.10), 0.5, 0.5)
		mote.add_child(halo)
		var halo_material := halo.material_override as StandardMaterial3D
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var goal := start + direction * (radius * randf_range(0.35, 0.85)) \
			+ Vector3(0.0, randf_range(0.6, 2.4), 0.0)
		var travel := randf_range(0.55, 0.95)
		var tween := mote.create_tween()
		tween.set_parallel(true)
		tween.tween_property(mote, "global_position", goal, travel) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(mote, "scale", Vector3.ONE * 0.25, travel)
		tween.tween_property(material, "albedo_color:a", 0.0, travel * 0.92)
		if halo_material != null:
			tween.tween_property(halo_material, "albedo_color:a", 0.0, travel * 0.88)
		tween.chain().tween_callback(mote.queue_free)

func _trigger_ultimate(effect: String, t: float) -> void:
	var data := _skill_data
	var color := _skill_color()
	match effect:
		"ult_verdict":
			var center := _ultimate_center(9.0)
			var hit_time := float(data.get("hit_time", 0.56))
			if _once("ult_verdict_charge"):
				_fx_verdict_charge(center, color)
			if t >= hit_time - 0.12 and _once("ult_verdict_slam"):
				_fx_verdict_slam(center, color)
			if t >= hit_time and _once("ult_verdict_land"):
				_verdict_land(center, data, color)
		"ult_starfall":
			var center := _ultimate_center(float(data.get("aim_range", 12.0)))
			if _once("ult_starfall_open"):
				_fx_starfall_open(center, data, color)
			var count := maxi(1, int(data.get("count", 13)))
			var first := float(data.get("first_hit", 0.30))
			var gap := float(data.get("hit_gap", 0.042))
			for i in count:
				if t >= first + gap * float(i) and _once("ult_star_%d" % i):
					var spot := _starfall_spot(center, float(data.get("radius", 8.0)))
					_spawn_falling_star(spot, 0.0, float(data.get("blast_radius", 2.6)), float(data.get("damage", 24.0)), color)
		"ult_cataclysm":
			var center := global_position
			var hit_time := float(data.get("hit_time", 0.56))
			if _once("ult_cataclysm_charge"):
				_fx_cataclysm_charge(center, color)
			if t >= hit_time and _once("ult_cataclysm_impact"):
				_fx_cataclysm_impact(center, data, color)
			var echo_count := maxi(1, int(data.get("echo_count", 3)))
			var echo_first := float(data.get("echo_first", 0.72))
			var echo_gap := float(data.get("echo_gap", 0.085))
			for i in echo_count:
				if t >= echo_first + echo_gap * float(i) and _once("ult_cataclysm_echo_%d" % i):
					_fx_cataclysm_echo(center, data, color, i)
		"ult_shadows":
			var center := global_position
			if _once("ult_shadows_start"):
				_fx_shadows_start(center, data, color)
			var hits := maxi(1, int(data.get("hits", 8)))
			var first := float(data.get("first_hit", 0.30))
			var gap := float(data.get("hit_gap", 0.075))
			for i in hits:
				if t >= first + gap * float(i) and _once("ult_shadow_hit_%d" % i):
					_fx_shadows_hit(center, data, color, i)
			if t >= 0.90 and _once("ult_shadow_finish"):
				_fx_shadows_finish(center, data, color)
		"ult_ninetails":
			var center := global_position
			var hit_time := float(data.get("hit_time", 0.50))
			var echo_time := float(data.get("echo_time", 0.68))
			if _once("ult_ninetails_charge"):
				_fx_ninetails_charge(center, data, color)
			if t >= hit_time and _once("ult_ninetails_hit"):
				_fx_ninetails_hit(center, data, color)
			if t >= echo_time and _once("ult_ninetails_echo"):
				_fx_ninetails_echo(center, data, color)

func _fx_verdict_charge(center: Vector3, color: Color) -> void:
	_spawn_spectral_sword(center, color)
	_spawn_cast_rune_at(center, rotation.y, color, 2.2, 1.2)
	_spawn_ground_rays(center, 5.2, color, 10, 0.36, 1.0, 0.65)
	_spawn_light_pillar(center, 1.0, 12.0, color, 0.55, 0.0, 0.55)
	_spawn_sky_flare(center, color, 9.0, 0.7, 11.0)

func _fx_verdict_slam(center: Vector3, color: Color) -> void:
	if _ult_sword != null and is_instance_valid(_ult_sword):
		if _ult_sword_tween != null and _ult_sword_tween.is_valid():
			_ult_sword_tween.kill()
		_ult_sword_tween = _ult_sword.create_tween()
		_ult_sword_tween.set_parallel(true)
		_ult_sword_tween.tween_property(
			_ult_sword, "global_position",
			Vector3(center.x, center.y + 3.0, center.z), 0.14
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_ult_sword_tween.tween_property(_ult_sword, "scale", Vector3.ONE * 0.97, 0.14)
	_spawn_wide_slash(center, color, 6.0, 0.22, 220.0, _forward_yaw(), 8.5, 0.34)

func _verdict_land(center: Vector3, data: Dictionary, color: Color) -> void:
	var radius := float(data.get("radius", 8.5))
	_area_strike(center, radius, float(data.get("damage", 140.0)), "melee")
	_spawn_shockwave_at(center, color, radius, 0.95)
	var crystal := color.lightened(0.18)
	_spawn_ground_rays(center, radius, crystal, 12, 0.34, 0.85, 0.85)
	_spawn_light_pillar(center, 1.45, 15.0, color.lightened(0.1), 0.85, 0.0, 0.95)
	_spawn_wide_slash(center, crystal, radius * 0.92, 0.42, 320.0, _forward_yaw(), 1.0, 0.06)
	_spawn_wide_slash(center, color, radius * 0.70, 0.35, 250.0, _forward_yaw() + PI, 2.2, -0.12)
	for i in 5:
		var angle := -PI * 0.5 + float(i) * TAU / 5.0
		var spot := center + Vector3(cos(angle) * radius * 0.45, 0.0, sin(angle) * radius * 0.45)
		_spawn_light_pillar(spot, 0.55, 8.0 + float(i), crystal, 0.6, 0.06 * float(i), 0.85)
	_spawn_impact_sparks(center + Vector3(0.0, 1.0, 0.0), crystal)
	if _ult_sword != null and is_instance_valid(_ult_sword):
		var sword := _ult_sword
		_ult_sword = null
		if _ult_sword_tween != null and _ult_sword_tween.is_valid():
			_ult_sword_tween.kill()
		_ult_sword_tween = null
		_fade_fx_tree(sword, 0.45)
	var tree := get_tree()
	if tree != null:
		tree.create_timer(0.10).timeout.connect(func() -> void:
			if is_inside_tree():
				_spawn_shockwave_at(center, crystal, radius * 0.62, 0.75)
		)

func _fx_starfall_open(center: Vector3, data: Dictionary, color: Color) -> void:
	var radius := float(data.get("radius", 8.0))
	_spawn_cast_rune_at(center, rotation.y, color, 2.5, _skill_duration + 0.1)
	_spawn_ground_rays(center, radius * 0.65, color, 14, 0.36, 1.7, 0.65)
	_spawn_sky_flare(center, color, 10.0, 1.2, 13.0)

func _fx_cataclysm_charge(center: Vector3, color: Color) -> void:
	_spawn_ground_rays(center, 3.8, color, 12, 0.4, 1.3, 0.7)
	_spawn_motes(color.lightened(0.1), 12, 1.1, "rise")
	_spawn_sky_flare(center, color, 11.0, 1.2, 14.0)

func _fx_cataclysm_impact(center: Vector3, data: Dictionary, color: Color) -> void:
	var radius := float(data.get("radius", 9.0))
	var crystal := color.lightened(0.2)
	_area_strike(center, radius, float(data.get("damage", 125.0)), "spell")
	_spawn_light_pillar(center, 1.65, 20.0, color, 1.05, 0.0, 0.95)
	_spawn_shockwave_at(center, color, radius, 1.0)
	_spawn_shockwave_at(center, crystal, radius * 0.62, 0.8)
	_spawn_ground_rays(center, radius, crystal, 14, 0.34, 1.0, 0.85)
	_spawn_wide_slash(center, crystal, radius * 0.88, 0.5, 360.0, rotation.y, 0.9, 0.0)
	_spawn_wide_slash(center, color, radius * 0.72, 0.45, 360.0, rotation.y + PI * 0.5, 3.2, 0.0)
	for i in 12:
		var angle := TAU * float(i) / 12.0 + 0.2
		var reach := radius * (0.36 + 0.54 * float((i * 5) % 7) / 6.0)
		var spot := center + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		_spawn_light_pillar(spot, 0.48, 11.0 + float(i % 4) * 1.6, crystal, 0.42, 0.02 * float(i), 0.8)
	_spawn_cast_flash(global_position + Vector3(0.0, 1.2, 0.0), color, true)

func _fx_cataclysm_echo(center: Vector3, data: Dictionary, color: Color, index: int) -> void:
	var radius := float(data.get("echo_radius", 7.0))
	var crystal := color.lightened(0.16)
	_area_strike(center, radius, float(data.get("echo_damage", 32.0)), "spell")
	_spawn_shockwave_at(center, color, radius, 0.62)
	_spawn_wide_slash(center, crystal, radius * 0.84, 0.42, 360.0, rotation.y + float(index) * 0.9, 1.2 + float(index) * 1.1, 0.06 if index % 2 == 0 else -0.06)
	_spawn_ground_rays(center, radius, color, 12, 0.32, 0.5, 0.65)
	_spawn_light_pillar(center, 0.85, 12.0, crystal, 0.36, 0.0, 0.8)
	for i in 3:
		var angle := TAU * (float(i) / 3.0 + 0.21 * float(index))
		var reach := radius * (0.42 + 0.1 * float(i))
		var spot := center + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		_spawn_light_pillar(spot, 0.45, 9.0, crystal, 0.36, 0.03 * float(i), 0.75)

func _fx_shadows_start(center: Vector3, data: Dictionary, color: Color) -> void:
	var tint := Color(0.92, 0.32, 0.42, 1.0)
	_spawn_ground_rays(center, 4.8, tint, 10, 0.30, 0.9, 0.7)
	_spawn_clone(1.05, 0.0, Vector3(1.7, 0.0, 0.2), tint)
	_spawn_clone(1.05, 0.0, Vector3(-1.5, 0.0, 0.6), tint)
	_spawn_clone(1.05, 0.0, Vector3(0.2, 0.0, 1.7), tint)
	_spawn_clone(1.0, 0.0, Vector3(1.15, 0.0, -1.55), tint)
	_spawn_clone(1.0, 0.0, Vector3(-1.25, 0.0, -1.45), tint)

func _fx_shadows_hit(center: Vector3, data: Dictionary, color: Color, index: int) -> void:
	var tint := Color(0.92, 0.32, 0.42, 1.0)
	var reach := float(data.get("radius", 6.5))
	_area_strike(global_position, reach, float(data.get("damage", 24.0)), "melee")
	var yaw := rotation.y + float(index) * 2.39996
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var slash_center := center + forward * 1.1
	var tint_b := tint.lightened(0.16 if index % 2 == 0 else 0.0)
	# Two crossing crescents per strike, each lasting a touch longer than the
	# gap between hits, so several slashes overlap into a tempest of blades.
	_spawn_wide_slash(
		slash_center, tint_b, reach * 0.80, 0.34, 210.0, yaw,
		0.62 + 0.16 * float(index % 4), -0.32 + 0.20 * float(index % 3)
	)
	var cross_yaw := yaw + 1.15 + 0.18 * float(index % 3)
	var cross_forward := Vector3(-sin(cross_yaw), 0.0, -cos(cross_yaw))
	_spawn_wide_slash(
		slash_center + cross_forward * 0.9, tint, reach * 0.63, 0.30, 175.0, cross_yaw,
		1.35 + 0.24 * float(index % 3), 0.24 - 0.16 * float(index % 2)
	)
	_spawn_ground_rays(global_position, reach * 0.9, tint, 6, 0.18, 0.24, 0.6)

func _fx_shadows_finish(center: Vector3, data: Dictionary, color: Color) -> void:
	var tint := Color(0.92, 0.32, 0.42, 1.0)
	var radius := float(data.get("finish_radius", 7.5))
	_area_strike(global_position, radius, float(data.get("finish_damage", 110.0)), "melee")
	_spawn_wide_slash(center, tint.lightened(0.18), radius * 0.82, 0.55, 360.0, rotation.y, 1.0, 0.0)
	_spawn_wide_slash(center, tint, radius * 0.90, 0.45, 360.0, rotation.y + PI, 2.3, 0.0)
	_spawn_shockwave_at(center, tint, radius, 0.7)
	_spawn_ground_rays(center, radius, tint, 14, 0.30, 0.7, 0.8)
	_spawn_light_pillar(center, 1.0, 9.0, tint, 0.55, 0.0, 0.75)
	_spawn_cast_flash(center + Vector3(0.0, 1.1, 0.0), tint.lightened(0.15), true)

func _fx_ninetails_charge(center: Vector3, data: Dictionary, color: Color) -> void:
	_spawn_ground_rays(center, 4.2, color, 10, 0.36, 1.35, 0.68)
	_spawn_sky_flare(center, color, 8.5, 1.3, 9.0)
	_spawn_nine_tails(center, float(data.get("radius", 8.5)), color, _skill_duration, rotation.y)

func _fx_ninetails_hit(center: Vector3, data: Dictionary, color: Color) -> void:
	var radius := float(data.get("radius", 8.5))
	_area_strike(center, radius, float(data.get("damage", 70.0)), "spell")
	_spawn_shockwave_at(center, color, radius, 0.9)
	_spawn_ground_rays(center, radius, color, 14, 0.34, 0.9, 0.85)
	_spawn_wide_slash(center, color, radius * 0.85, 0.5, 360.0, rotation.y, 0.9, 0.05)
	_fx_foxfire_burst(center, radius, color, 16)

func _fx_ninetails_echo(center: Vector3, data: Dictionary, color: Color) -> void:
	var radius := float(data.get("echo_radius", 8.5))
	var crystal := color.lightened(0.15)
	_area_strike(center, radius, float(data.get("echo_damage", 95.0)), "spell")
	_spawn_shockwave_at(center, crystal, radius, 1.0)
	_spawn_shockwave_at(center, color, radius * 0.6, 0.8)
	_spawn_wide_slash(center, crystal, radius * 0.95, 0.6, 360.0, rotation.y + PI * 0.5, 1.4, -0.04)
	_spawn_wide_slash(center, color, radius * 0.70, 0.5, 300.0, rotation.y, 3.0, 0.15)
	_spawn_light_pillar(center, 1.4, 14.0, color, 0.9, 0.0, 0.9)
	_spawn_sky_flare(center, color, 10.0, 0.9, 9.0)
	for i in 5:
		var angle := float(i) * TAU / 5.0 + 0.4
		var spot := center + Vector3(cos(angle) * radius * 0.48, 0.0, sin(angle) * radius * 0.48)
		_spawn_light_pillar(spot, 0.55, 8.5, crystal, 0.6, 0.05 * float(i), 0.8)
	_fx_foxfire_burst(center, radius, crystal, 24)

func _fire_projectile(kind: String, damage: float, direction_override := Vector3.ZERO, options := {}, color_override := Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var target := _find_nearest_dummy(18.0)
	var dealt := (damage + _weapon_power + _buff_power) * offhand_damage_multiplier("missile")
	var direction := _aim_direction()
	if direction_override.length_squared() > 0.001:
		direction = direction_override.normalized()
	elif kind == "arrow" or kind == "rain_arrow":
		# Arrows follow the box reticle. If the HUD has not supplied an aim
		# point, fall back to the nearest straw man, then to the hero's facing.
		direction = _aim_direction_3d(1.04, 0.92)
		if not _has_aim and target != null:
			direction = (target.global_position + Vector3(0.0, 0.9, 0.0) \
				- (global_position + Vector3(0.0, 1.04, 0.0))).normalized()
	elif kind == "wisp" or kind == "dagger":
		# Wisps and thrown knives curve after the nearest foe.
		if target != null:
			direction = (target.global_position + Vector3(0.0, 0.9, 0.0) \
				- (global_position + Vector3(0.0, 1.05, 0.0))).normalized()
	else:
		# Spells and energy waves fly the aimed line.
		direction = _aim_direction_3d(1.05, 0.95)
	var spawn := global_position + Vector3(0.0, 1.02, 0.0) + direction * 0.55
	if kind == "arrow" or kind == "rain_arrow" or kind == "bolt":
		spawn = _left_hand.global_position + direction * 0.22
	var projectile := PROJECTILE.new()
	get_parent().add_child(projectile)
	projectile.global_position = spawn
	projectile.hit_target.connect(_on_projectile_hit)
	var color := color_override
	# Prefer the active skill's unique signature color when casting a skill.
	if _skill_active and _skill_data.has("color"):
		var sig: Variant = _skill_data.get("color")
		if sig is Color and (sig as Color).a > 0.01:
			color = sig as Color
	if color.a <= 0.01:
		color = _projectile_color(kind)
	var proj_opts: Dictionary = options.duplicate(true) if options is Dictionary else {}
	if _skill_active:
		proj_opts["sig"] = _skill_shape_key()
		proj_opts["vfx_style"] = _fx_style_key()
		proj_opts["skill_name"] = str(_skill_data.get("name", ""))
	projectile.configure(kind, direction, target, dealt, color, proj_opts)
	_spawn_cast_flash(spawn, color, kind != "arrow" and kind != "rain_arrow")

func _projectile_color(kind: String) -> Color:
	match kind:
		"wisp":
			return Color(0.62, 0.98, 0.9, 1.0)
		"wave":
			return Color(0.98, 0.92, 0.62, 1.0)
		"dagger":
			return Color(0.85, 0.88, 0.95, 1.0)
		"bolt":
			return Color(0.85, 0.92, 1.0, 1.0)
		"fireball":
			return Color(1.0, 0.52, 0.18, 1.0)
		"ice_lance":
			return Color(0.55, 0.82, 1.0, 1.0)
	return Color(0.96, 0.86, 0.55, 1.0)

func _on_projectile_hit(target: Node, amount: float) -> void:
	enemy_hit.emit(target, amount)
	var hit_node := target as Node3D
	if hit_node != null:
		_spawn_impact_sparks(hit_node.global_position + Vector3(0.0, 0.9, 0.0), Color(0.98, 0.86, 0.5))

func _find_nearest_dummy(max_range: float) -> Node3D:
	var best: Node3D = null
	var best_distance := max_range
	for candidate in _hostiles():
		if not is_instance_valid(candidate) or not candidate is Node3D:
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		var distance := global_position.distance_to((candidate as Node3D).global_position)
		if distance < best_distance:
			best_distance = distance
			best = candidate as Node3D
	return best

func _face_nearest_target(max_range: float) -> void:
	var target := _find_nearest_dummy(max_range)
	if target == null:
		return
	var direction := target.global_position - global_position
	if Vector2(direction.x, direction.z).length_squared() < 0.01:
		return
	rotation.y = atan2(-direction.x, -direction.z)

## The HUD owns the mouse-to-ground projection; the character only needs the
## resulting world point. Aiming is separate from movement so a walking hero can
## still shoot or cast at the box while the body keeps its travel heading.
func set_aim_point(point: Vector3) -> void:
	_aim_point = point
	_has_aim = true

func get_aim_point() -> Vector3:
	return _aim_point

func has_aim_point() -> bool:
	return _has_aim

func set_aim_facing(enabled: bool) -> void:
	_aim_facing = enabled

func is_aim_facing() -> bool:
	return _aim_facing

## Flat direction from the hero to the aim mark, falling back to the body's
## forward axis when the reticle is too close to resolve a heading.
func _aim_direction() -> Vector3:
	var direction := -global_transform.basis.z
	direction.y = 0.0
	if _has_aim:
		var offset := _aim_point - global_position
		offset.y = 0.0
		if offset.length_squared() > 0.04:
			direction = offset.normalized()
	if direction.length_squared() < 0.001:
		direction = Vector3.FORWARD
	return direction.normalized()

## A 3D aim vector for projectiles: the reticle lies on the ground, so lift the
## goal to chest height to avoid firing every arrow into the dirt.
func _aim_direction_3d(from_height: float, to_height: float) -> Vector3:
	var origin := global_position + Vector3(0.0, from_height, 0.0)
	var goal := _aim_point + Vector3(0.0, to_height, 0.0)
	if _has_aim and (goal - origin).length_squared() > 0.25:
		return (goal - origin).normalized()
	var flat := -global_transform.basis.z
	flat.y = 0.0
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	return (flat.normalized() + Vector3(0.0, 0.04, 0.0)).normalized()

func _face_aim_point() -> void:
	var direction := _aim_direction()
	rotation.y = atan2(-direction.x, -direction.z)

func _turn_toward_aim(delta: float) -> void:
	var direction := _aim_direction()
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * 0.65 * float(class_style()["turn"]) * delta))

func _animate(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var style := class_style()
	var target_blend := clampf(horizontal_speed / maxf(walk_speed * float(style["walk"]), 0.1), 0.0, 1.15)
	_move_blend = lerpf(_move_blend, target_blend, 1.0 - exp(-11.0 * delta))
	_idle_time += delta
	_land_squash = maxf(0.0, _land_squash - delta / 0.34)
	# Yaw rate, smoothed, so a hero carving a running turn can bank into it.
	var yaw_rate := wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(delta, 0.001)
	_last_yaw = rotation.y
	_bank = lerpf(_bank, clampf(yaw_rate, -6.0, 6.0), 1.0 - exp(-9.0 * delta))

	var amp := _move_blend
	var body_pose := _current_body_pose(horizontal_speed)
	var stride := maxf(stride_length * float(body_pose["stride"]), 0.35)
	if horizontal_speed > 0.05:
		_walk_phase = fmod(_walk_phase + TAU * (horizontal_speed / stride) * delta, TAU)
		# A half cycle is one footfall. Alternate the kick to the planted side.
		var step_index := int(_walk_phase / PI)
		if step_index != _last_step_index:
			_last_step_index = step_index
			if is_on_floor():
				var side := global_transform.basis.x * (0.09 if step_index % 2 == 0 else -0.09)
				_spawn_footstep_dust(global_position + side, clampf(_move_blend, 0.45, 1.1))
	else:
		_last_step_index = int(_walk_phase / PI)

	var swing := sin(_walk_phase)
	var idle_weight := 1.0 - clampf(amp, 0.0, 1.0)
	var run_lean := clampf((horizontal_speed - walk_speed) / maxf(run_speed - walk_speed, 0.01), 0.0, 1.0)
	var bounce := float(body_pose["bounce"])
	var breath := sin(_idle_time * 1.7) * 0.007 * idle_weight
	var idle_sway := sin(_idle_time * 0.85) * idle_weight

	# --- Legs -------------------------------------------------------------
	# The cycle is read as four beats per foot: contact, mid-stance, toe-off and
	# swing. `swing` drives the hip; the raised cosines isolate the leg that is
	# actually off the ground, so each weapon can dial its own foot clearance.
	var hip_mult := float(body_pose["hip"])
	var knee_mult := float(body_pose["knee"])
	var crouch := float(body_pose["crouch"]) * (0.45 + 0.55 * amp)
	var stance := float(body_pose["stance"])
	var step_lift := float(body_pose["step_lift"])
	var heel := float(body_pose["heel"])
	var toe := float(body_pose["toe"])
	var pelvis_bob := float(body_pose["bob"])
	var weight_shift := float(body_pose["weight"])
	var shoulder_roll := float(body_pose["shoulder_roll"])
	var arm_lag := float(body_pose["arm_lag"])
	var flight := float(body_pose["flight"])
	var head_stabilize := float(body_pose["head_stabilize"])

	# Knee lift peaks just *before* mid-swing and decays quickly, so the leg is
	# already straightening as it reaches forward. Bending hardest exactly as the
	# foot reached out is what made the old stride read as a held pose instead of
	# a step.
	var left_lift := pow(maxf(cos(_walk_phase + 0.55), 0.0), 2.2) * step_lift
	var right_lift := pow(maxf(-cos(_walk_phase + 0.55), 0.0), 2.2) * step_lift
	var left_hip_angle := swing * hip_swing * amp * hip_mult
	var right_hip_angle := -swing * hip_swing * amp * hip_mult
	# The planted leg takes the landing with a little knee give, so the pelvis
	# dips into each contact instead of gliding on rails.
	var give := (0.10 + 0.09 * run_lean) * amp * knee_mult
	var left_absorb := pow(clampf(sin(_walk_phase), 0.0, 1.0), 3.0) * give
	var right_absorb := pow(clampf(-sin(_walk_phase), 0.0, 1.0), 3.0) * give
	var left_knee_angle := -knee_bend * amp * knee_mult * left_lift - 0.035 * amp - crouch - left_absorb
	var right_knee_angle := -knee_bend * amp * knee_mult * right_lift - 0.035 * amp - crouch - right_absorb

	_left_hip.rotation.x = left_hip_angle
	_right_hip.rotation.x = right_hip_angle
	_left_hip.rotation.z = -stance
	_right_hip.rotation.z = stance
	_left_knee.rotation.x = left_knee_angle
	_right_knee.rotation.x = right_knee_angle

	# --- Feet -------------------------------------------------------------
	# Contact is a heel strike (toe up); push-off is a toe-off (toe down). A
	# swinging foot relaxes instead of holding the shin's angle, which is what
	# makes the step read as a step rather than a pendulum.
	var left_strike := clampf(sin(_walk_phase), 0.0, 1.0)
	var right_strike := clampf(-sin(_walk_phase), 0.0, 1.0)
	var left_push := clampf(-sin(_walk_phase), 0.0, 1.0)
	var right_push := clampf(sin(_walk_phase), 0.0, 1.0)
	var roll_mult := float(body_pose["foot_roll"])
	var left_foot_roll := foot_roll * amp * roll_mult * (left_strike * heel - left_push * 0.9 * toe)
	var right_foot_roll := foot_roll * amp * roll_mult * (right_strike * heel - right_push * 0.9 * toe)
	left_foot_roll *= 1.0 - clampf(left_lift, 0.0, 1.0) * 0.35
	right_foot_roll *= 1.0 - clampf(right_lift, 0.0, 1.0) * 0.35
	_left_foot.rotation.x = -(left_hip_angle + left_knee_angle) + left_foot_roll
	_right_foot.rotation.x = -(right_hip_angle + right_knee_angle) + right_foot_roll

	# --- Arms -------------------------------------------------------------
	# The arm swing lags the legs by a fraction of a beat. Elbows tighten on the
	# forward swing, and the run adds a compact, purposeful bend.
	var arm_phase := _walk_phase - 0.10 * arm_lag
	var arm_swing_value := sin(arm_phase)
	var arm_mult := float(body_pose["arm"])
	_left_shoulder.rotation.x = -arm_swing_value * arm_swing * amp * arm_mult
	_right_shoulder.rotation.x = arm_swing_value * arm_swing * amp * arm_mult
	_left_shoulder.rotation.z = -0.08 - 0.018 * amp
	_right_shoulder.rotation.z = 0.08 + 0.018 * amp
	_left_elbow.rotation.x = 0.25 + maxf(0.0, arm_swing_value) * 0.24 * amp + run_lean * 0.2
	_right_elbow.rotation.x = 0.25 + maxf(0.0, -arm_swing_value) * 0.24 * amp + run_lean * 0.2

	# --- Class gait -------------------------------------------------------
	# Every school moves with its own legs: stance width, crouch, knee lift and
	# foot attitude all differ, so the silhouette reads even at a distance.
	_apply_class_gait(amp, run_lean, idle_weight)
	# Landing absorb: both knees give as the boots plant, the hips sink and the
	# shins tip forward, then the legs spring straight again over a third of a
	# second. The foot re-level below keeps the soles flat through the dip.
	if _land_squash > 0.0:
		var dip := _land_squash * _land_squash
		_left_hip.rotation.x += 0.16 * dip
		_right_hip.rotation.x += 0.16 * dip
		_left_knee.rotation.x -= 0.46 * dip
		_right_knee.rotation.x -= 0.46 * dip
	left_hip_angle = _left_hip.rotation.x
	right_hip_angle = _right_hip.rotation.x
	left_knee_angle = _left_knee.rotation.x
	right_knee_angle = _right_knee.rotation.x
	_left_foot.rotation.x = -(left_hip_angle + left_knee_angle) + left_foot_roll
	_right_foot.rotation.x = -(right_hip_angle + right_knee_angle) + right_foot_roll
	_apply_class_foot_style(amp, run_lean)

	# --- Pelvis -----------------------------------------------------------
	# Keep the pelvis at the height of the longest leg so the planted foot stays
	# on the ground while the other swings through. Two bobs per cycle ride over
	# the stance leg; a sprint gets a light airborne lift.
	var left_leg_height := _upper_leg_length * cos(left_hip_angle) \
		+ _lower_leg_length * cos(left_hip_angle + left_knee_angle)
	var right_leg_height := _upper_leg_length * cos(right_hip_angle) \
		+ _lower_leg_length * cos(right_hip_angle + right_knee_angle)
	var hip_height := maxf(left_leg_height, right_leg_height) + _foot_drop + 0.003
	hip_height += foot_clearance * amp
	var bob_wave := 0.5 - 0.5 * cos(_walk_phase * 2.0)
	hip_height += bob_wave * 0.016 * amp * pelvis_bob
	hip_height += flight * RUN_FLIGHT_HEIGHT * amp * run_lean * (0.35 + 0.65 * bob_wave)
	var hover := float(body_pose["float"]) * (0.55 + 0.45 * idle_weight)
	hip_height += sin(_idle_time * 1.6) * hover

	var sway := float(body_pose["sway"])
	var roll := float(body_pose["roll"])
	_body.position.y = hip_height
	# Weight settles over whichever foot is planted, so the hips travel sideways
	# with the stance leg and the free hip drops.
	_body.position.x = cos(_walk_phase) * sway * amp * weight_shift + idle_sway * sway * 0.5
	_body.position.z = 0.0
	_body.rotation.y = -swing * 0.050 * amp * float(body_pose["hip_yaw"])
	_body.rotation.z = -swing * 0.032 * amp * roll * weight_shift + idle_sway * 0.006 * roll

	# Sprint banking: the whole body tips into a hard turn at speed, strongest
	# at a full sprint and gone at a standstill so it never fights idle stances.
	var bank := clampf(_bank * 0.040, -0.22, 0.22) * clampf(amp, 0.0, 1.0) * (0.30 + 0.70 * run_lean)
	_body.rotation.z += bank

	# --- Torso ------------------------------------------------------------
	_upper_body.position.y = breath + sin(_walk_phase * 2.0) * 0.009 * amp * bounce
	var lean_mult := float(body_pose["lean"])
	_upper_body.rotation.x = -0.050 * amp * lean_mult - 0.10 * run_lean * lean_mult \
		- 0.15 * _land_squash * _land_squash
	_upper_body.rotation.y = swing * 0.140 * amp * float(body_pose["twist"])
	# The chest counter-rolls against the pelvis, keeping the shoulders square
	# while the hips do the walking.
	_upper_body.rotation.z = swing * 0.024 * amp * shoulder_roll

	# --- Head -------------------------------------------------------------
	# The gaze stays level: the neck counters most of the torso lean and pelvis
	# roll, then adds only as much bob as this weapon allows.
	var head_look := float(body_pose["head_look"])
	var head_bob := float(body_pose["head_bob"])
	var idle_look := sin(_idle_time * 0.55) * 0.22 * idle_weight * head_look
	var stabilize := clampf(head_stabilize, 0.0, 1.6)
	_head.rotation.y = -_upper_body.rotation.y * 0.70 + idle_look
	_head.rotation.x = 0.03 + run_lean * 0.075 * head_bob \
		+ sin(_walk_phase * 2.0) * 0.015 * amp * head_bob \
		- _upper_body.rotation.x * 0.55 * stabilize
	_head.rotation.z = -_body.rotation.z * 0.45 * stabilize + float(body_pose["head_tilt"]) * idle_weight \
		+ sin(_idle_time * 0.9 + 0.4) * 0.02 * idle_weight * head_look \
		- bank * 0.35

	var carry := _current_carry_pose(horizontal_speed)
	_apply_carry_pose(carry, amp, delta, body_pose)
	_apply_locomotion_style(amp, run_lean, idle_weight)
	_apply_locomotion_ik(amp, run_lean)

	var attack_t := 0.0
	if _attack_active:
		attack_t = clampf(_attack_time / maxf(_attack_duration, 0.01), 0.0, 1.0)
		_apply_attack_pose(attack_t)
	elif _skill_active:
		var skill_t := clampf(_skill_time / maxf(_skill_duration, 0.01), 0.0, 1.0)
		_apply_skill_pose(str(_skill_data.get("pose", _skill_id)), skill_t)
	elif _dodge_time > 0.0:
		var dodge_t := clampf(1.0 - _dodge_time / maxf(_dodge_duration, 0.01), 0.0, 1.0)
		_apply_dodge_pose(dodge_t, _dodge_kind)
	else:
		_animate_idle_tells(idle_weight)
	_animate_cape(delta, body_pose, attack_t)
	_animate_weapon(delta, attack_t, carry, amp)
	_animate_offhand(delta, carry, amp)

## Class evades get their own silhouette instead of sliding while the walk cycle
## keeps running underneath. The pose peaks at the middle of the burst, then
## releases into the recovery.
func _apply_dodge_pose(t: float, kind: String) -> void:
	var w := sin(clampf(t, 0.0, 1.0) * PI)
	if w <= 0.001:
		return
	match kind:
		"step":
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, 0.34, w)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, -0.44, w)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.50, w)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.30, w)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.75, w)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 0.58, w)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 1.45, w)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 1.10, w)
			_upper_body.rotation.x += 0.20 * w
			_head.rotation.x -= 0.10 * w
		"backstep":
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, -0.30, w)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, 0.46, w)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.18, w)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.52, w)
			_upper_body.rotation.y += 0.24 * w
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.16, w)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 0.30, w)
			_head.rotation.y -= 0.18 * w
		"blink":
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, -0.56, w)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, -0.42, w)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.78, w)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.62, w)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.72, w)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.72, w)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, -0.45, w)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, -0.55, w)
			_upper_body.rotation.x += 0.28 * w
			_head.rotation.x -= 0.18 * w
		"roll":
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, 0.66, w)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, 0.58, w)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -1.02, w)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.94, w)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 1.10, w)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 1.18, w)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 1.55, w)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 1.62, w)
			_upper_body.rotation.x += 0.46 * w
			_head.rotation.x -= 0.34 * w
		"fox_step":
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, -0.34, w)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, 0.30, w)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.62, w)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.36, w)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.62, w)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.46, w)
			_upper_body.rotation.z += 0.18 * w
			_upper_body.rotation.x += 0.12 * w
			_head.rotation.z += 0.12 * w
	_ground_feet(0.015 * w)

## Idle personality, layered on top of the authored carry and walk poses. These
## are tiny offsets, but they are what lets a player read the class at a glance
## while the hero is standing still.
func _animate_idle_tells(idle_weight: float) -> void:
	var w := clampf(idle_weight, 0.0, 1.0)
	if w <= 0.02:
		return
	var t := _idle_time
	# Each class owns a slow, looping performance rather than a frozen A-pose:
	# weight travels between the feet, the chest breathes, the weapon hand
	# drifts and the head keeps watch. The amplitudes are deliberately large
	# enough to read at gameplay distance while staying under the walk cycle.
	match equipped_weapon:
		"sword":
			# A knight settles his weight and glances over the shield rim.
			var shift := sin(t * 0.62)
			_body.position.x += shift * 0.014 * w
			_body.rotation.z += shift * 0.020 * w
			_upper_body.rotation.x += sin(t * 1.35) * 0.022 * w
			_right_shoulder.rotation.x += sin(t * 0.90 + 0.3) * 0.050 * w
			_right_shoulder.rotation.z += sin(t * 0.62 + 0.9) * 0.030 * w
			_left_shoulder.rotation.x -= sin(t * 0.90 + 0.15) * 0.030 * w
			_left_shoulder.rotation.z += sin(t * 0.70 + 1.1) * 0.032 * w
			_head.rotation.y += sin(t * 0.34 + 0.4) * 0.14 * w
			_head.rotation.x += sin(t * 0.50 + 1.2) * 0.022 * w
		"bow":
			# A hunter scans the tree line in a slow arc, bow held quiet.
			_upper_body.rotation.y += sin(t * 0.42) * 0.13 * w
			_head.rotation.y += sin(t * 0.42 + 0.35) * 0.30 * w
			_head.rotation.x += sin(t * 0.58) * 0.026 * w
			_left_shoulder.rotation.x += sin(t * 0.78) * 0.045 * w
			_right_shoulder.rotation.x += sin(t * 0.66 + 1.0) * 0.025 * w
			_right_shoulder.rotation.z += sin(t * 0.66 + 1.0) * 0.035 * w
			_body.position.x += sin(t * 0.30) * 0.010 * w
			_body.rotation.z += sin(t * 0.30 + 0.4) * 0.012 * w
		"staff":
			# An invoker leans into the staff and lets the crystal breathe.
			_upper_body.rotation.z += sin(t * 0.52) * 0.055 * w
			_upper_body.rotation.x += sin(t * 0.44) * 0.022 * w
			_right_shoulder.rotation.x += sin(t * 0.60 + 0.8) * 0.055 * w
			_left_shoulder.rotation.z += sin(t * 0.50 + 0.4) * 0.032 * w
			_head.rotation.x += sin(t * 0.36) * 0.036 * w
			_head.rotation.z += sin(t * 0.31 + 1.4) * 0.050 * w
			_body.position.y += sin(t * 1.10) * 0.006 * w
		"dagger":
			# A rogue rocks on the balls of the feet and flicks the knife.
			_body.position.y += absf(sin(t * 2.25)) * 0.024 * w
			_body.rotation.z += sin(t * 1.10) * 0.030 * w
			_right_shoulder.rotation.z += sin(t * 2.10) * 0.070 * w
			_left_shoulder.rotation.z -= sin(t * 2.10) * 0.040 * w
			_right_shoulder.rotation.x += sin(t * 1.55 + 0.6) * 0.035 * w
			_head.rotation.y += sin(t * 0.80 + 0.7) * 0.22 * w
			_head.rotation.z += sin(t * 1.70) * 0.030 * w
		"kitsune":
			# A foxcaller drifts, letting the relic and sleeves trail.
			_body.position.y += sin(t * 1.25) * 0.030 * w
			_upper_body.rotation.z += sin(t * 0.68) * 0.060 * w
			_upper_body.rotation.y += sin(t * 0.50 + 0.6) * 0.080 * w
			_right_shoulder.rotation.x += sin(t * 0.72 + 0.4) * 0.050 * w
			_right_shoulder.rotation.z += sin(t * 0.56 + 1.1) * 0.030 * w
			_left_shoulder.rotation.z += sin(t * 0.64 + 1.2) * 0.040 * w
			_head.rotation.z += sin(t * 0.52 + 1.0) * 0.080 * w
			_head.rotation.y += sin(t * 0.37 + 0.2) * 0.12 * w
	_animate_idle_stance(w)

## Scheduled idle flourishes over the slow breathing loop. Each class gets two
## bell-shaped beats per cycle: an attitude beat (weapon readied, shoulder
## rolled, stance tightened) and a watch beat (a glance over the shoulder or a
## slow sweep), then the hero settles back. They only read at a standstill and
## fade with idle weight, so walking never snaps.
func _animate_idle_stance(w: float) -> void:
	if w <= 0.05:
		return
	var t := _idle_time
	var cycle := fmod(t, 8.4)
	var beat_a := pow(sin(clampf(cycle / 2.3, 0.0, 1.0) * PI), 2.0) * w
	var beat_b := pow(sin(clampf((cycle - 3.8) / 2.6, 0.0, 1.0) * PI), 2.0) * w
	# A slow weight transfer under every stance, left foot to right foot, with
	# the shoulders counter-balancing so the head stays over the hips.
	var settle := sin(t * 0.42)
	_body.position.x += settle * 0.009 * w
	_body.rotation.z += settle * 0.010 * w
	_upper_body.rotation.z -= settle * 0.014 * w
	match equipped_weapon:
		"sword":
			# Beat A: squares the shoulders and lifts the blade arm to a high
			# guard, chest proud, chin up. Beat B: a slow glance over the
			# shield shoulder with the off hand easing out.
			_right_shoulder.rotation.x -= 0.16 * beat_a
			_right_shoulder.rotation.z += 0.11 * beat_a
			_upper_body.rotation.x -= 0.036 * beat_a
			_upper_body.rotation.y += 0.07 * beat_a
			_head.rotation.x += 0.045 * beat_a
			_upper_body.rotation.y += 0.17 * beat_b
			_head.rotation.y += 0.34 * beat_b
			_left_shoulder.rotation.z -= 0.09 * beat_b
			_body.position.x -= 0.010 * beat_b
		"bow":
			# Beat A: lifts the bow and turns the torso to check the string.
			# Beat B: sweeps the eyes across the far tree line, off hand raised.
			_left_shoulder.rotation.x -= 0.13 * beat_a
			_left_shoulder.rotation.z -= 0.09 * beat_a
			_upper_body.rotation.y -= 0.11 * beat_a
			_head.rotation.y -= 0.18 * beat_a
			_head.rotation.x += 0.03 * beat_a
			_upper_body.rotation.y += 0.19 * beat_b
			_head.rotation.y += 0.32 * beat_b
			_right_shoulder.rotation.x -= 0.15 * beat_b
			_right_shoulder.rotation.z += 0.07 * beat_b
		"staff":
			# Beat A: plants the staff taller and lifts the chin as the crystal
			# catches the light. Beat B: rolls the staff arm outward in a slow
			# half-circle, torso and hat following.
			_right_shoulder.rotation.x -= 0.12 * beat_a
			_head.rotation.x += 0.055 * beat_a
			_upper_body.rotation.z += 0.045 * beat_a
			_right_shoulder.rotation.z += 0.20 * beat_b
			_right_shoulder.rotation.x -= 0.07 * beat_b
			_upper_body.rotation.y -= 0.17 * beat_b
			_head.rotation.z += 0.07 * beat_b
			_body.position.y += 0.010 * beat_b
		"dagger":
			# Beat A: a quick knife flourish at the right hip, shoulder rolling
			# and knees dipping. Beat B: a hard glance behind the left shoulder
			# with the off hand drifting back.
			_right_shoulder.rotation.z += 0.20 * beat_a
			_right_shoulder.rotation.x -= 0.15 * beat_a
			_upper_body.rotation.z -= 0.055 * beat_a
			_upper_body.position.y -= 0.018 * beat_a
			_head.rotation.z -= 0.04 * beat_a
			_upper_body.rotation.y += 0.24 * beat_b
			_head.rotation.y += 0.42 * beat_b
			_left_shoulder.rotation.x += 0.12 * beat_b
			_head.rotation.z += 0.05 * beat_b
		"kitsune":
			# Beat A: spreads the sleeves and rolls both shoulders as if
			# shaking off embers. Beat B: tips the head and turns, muzzle
			# following, while the hover lifts a touch.
			_left_shoulder.rotation.z -= 0.14 * beat_a
			_right_shoulder.rotation.z += 0.14 * beat_a
			_upper_body.rotation.z += 0.06 * beat_a
			_head.rotation.x -= 0.03 * beat_a
			_upper_body.rotation.y += 0.16 * beat_b
			_head.rotation.y += 0.24 * beat_b
			_head.rotation.z += 0.09 * beat_b
			_body.position.y += 0.014 * beat_b

func _current_body_pose(horizontal_speed: float) -> Dictionary:
	var profile: Dictionary = BODY_PROFILES.get(equipped_weapon, BODY_PROFILES["sword"])
	var idle := _body_state(profile, "idle")
	var walk := _body_state(profile, "walk")
	var run := _body_state(profile, "run")
	var run_w := clampf((horizontal_speed - walk_speed) / maxf(run_speed - walk_speed, 0.01), 0.0, 1.0)
	var move_w := clampf(_move_blend, 0.0, 1.0)
	var walk_w := move_w * (1.0 - run_w)
	var run_w_final := move_w * run_w
	var result := {}
	for key in BODY_DEFAULTS:
		var blend := lerpf(float(idle[key]), float(walk[key]), walk_w)
		result[key] = lerpf(blend, float(run[key]), run_w_final)
	return result

func _body_state(profile: Dictionary, state: String) -> Dictionary:
	var result := BODY_DEFAULTS.duplicate()
	var overrides: Dictionary = profile.get(state, {})
	result.merge(overrides, true)
	return result

func _current_carry_pose(horizontal_speed: float) -> Dictionary:
	var profile: Dictionary = CARRY_PROFILES.get(equipped_weapon, CARRY_PROFILES["sword"])
	var idle: Dictionary = profile["idle"]
	var walk: Dictionary = profile["walk"]
	var run: Dictionary = profile["run"]
	var run_w := clampf((horizontal_speed - walk_speed) / maxf(run_speed - walk_speed, 0.01), 0.0, 1.0)
	var move_w := clampf(_move_blend, 0.0, 1.0)
	var walk_w := move_w * (1.0 - run_w)
	var run_w_final := move_w * run_w
	var idle_w := 1.0 - move_w
	return {
		"main": profile["main"],
		"arm": idle["arm"] * idle_w + walk["arm"] * walk_w + run["arm"] * run_w_final,
		"elbow": float(idle["elbow"]) * idle_w + float(walk["elbow"]) * walk_w + float(run["elbow"]) * run_w_final,
		"support": idle["support"] * idle_w + walk["support"] * walk_w + run["support"] * run_w_final,
		"support_elbow": float(idle["support_elbow"]) * idle_w + float(walk["support_elbow"]) * walk_w + float(run["support_elbow"]) * run_w_final,
		"weapon_pos": idle["weapon_pos"] * idle_w + walk["weapon_pos"] * walk_w + run["weapon_pos"] * run_w_final,
		"weapon_rot": idle["weapon_rot"] * idle_w + walk["weapon_rot"] * walk_w + run["weapon_rot"] * run_w_final,
		"offset": idle["offset"] * idle_w + walk["offset"] * walk_w + run["offset"] * run_w_final,
		"scale": float(idle["scale"]) * idle_w + float(walk["scale"]) * walk_w + float(run["scale"]) * run_w_final,
		"energy": float(idle["energy"]) * idle_w + float(walk["energy"]) * walk_w + float(run["energy"]) * run_w_final,
		"cant": float(idle["cant"]) * idle_w + float(walk["cant"]) * walk_w + float(run["cant"]) * run_w_final,
		"pitch": float(idle["pitch"]) * idle_w + float(walk["pitch"]) * walk_w + float(run["pitch"]) * run_w_final,
		"yaw": float(idle.get("yaw", 0.0)) * idle_w + float(walk.get("yaw", 0.0)) * walk_w + float(run.get("yaw", 0.0)) * run_w_final,
		"swing": float(idle["swing"]) * idle_w + float(walk["swing"]) * walk_w + float(run["swing"]) * run_w_final,
		"support_swing": float(idle["support_swing"]) * idle_w + float(walk["support_swing"]) * walk_w + float(run["support_swing"]) * run_w_final,
		"run_lean": run_w,
	}

func _apply_carry_pose(carry: Dictionary, amp: float, delta: float, body_pose: Dictionary = {}) -> void:
	_carry_blend = lerpf(_carry_blend, 1.0, 1.0 - exp(-9.0 * delta))
	var gait := clampf(amp, 0.0, 1.0)
	var arm_phase := _walk_phase - 0.10 * float(body_pose.get("arm_lag", 1.0))
	var main_is_right := str(carry.get("main", "right")) == "right"
	var swing_sign := 1.0 if main_is_right else -1.0
	var arm_mult := float(body_pose.get("arm", 1.0))
	var main_swing := sin(arm_phase) * swing_sign * float(carry["swing"]) * gait * arm_mult
	var support_swing := -sin(arm_phase) * swing_sign * float(carry["support_swing"]) * gait * arm_mult
	var arm: Vector3 = carry["arm"]
	var support: Vector3 = carry["support"]
	var main_shoulder: Node3D = _right_shoulder if main_is_right else _left_shoulder
	var main_elbow: Node3D = _right_elbow if main_is_right else _left_elbow
	var support_shoulder: Node3D = _left_shoulder if main_is_right else _right_shoulder
	var support_elbow: Node3D = _left_elbow if main_is_right else _right_elbow
	var weight := _carry_blend

	main_shoulder.rotation.x = lerpf(main_shoulder.rotation.x, arm.x + main_swing, weight)
	main_shoulder.rotation.y = lerpf(main_shoulder.rotation.y, arm.y, weight)
	main_shoulder.rotation.z = lerpf(main_shoulder.rotation.z, arm.z, weight)
	main_elbow.rotation.x = lerpf(main_elbow.rotation.x, float(carry["elbow"]) + main_swing * 0.35, weight)

	support_shoulder.rotation.x = lerpf(support_shoulder.rotation.x, support.x + support_swing, weight)
	support_shoulder.rotation.y = lerpf(support_shoulder.rotation.y, support.y, weight)
	support_shoulder.rotation.z = lerpf(support_shoulder.rotation.z, support.z, weight)
	support_elbow.rotation.x = lerpf(support_elbow.rotation.x, float(carry["support_elbow"]) + support_swing * 0.30, weight)

## Body language on top of the shared carry pose. The arms are handled by the
## hand-target solver; this layer shapes the chest, head and pelvis so a knight
## still marches square, a hunter stalks, a wizard glides, an assassin slinks
## and the fox spirit bounds. It fades with the gait so it never fights the
## idle tells.
func _apply_class_gait(amp: float, run_lean: float, idle_weight: float) -> void:
	var gait := clampf(amp, 0.0, 1.0)
	if gait <= 0.02:
		return
	var phase := _walk_phase
	var run := clampf(run_lean, 0.0, 1.0)
	match equipped_weapon:
		"sword":
			# Wide, planted knight's stride: bigger hip drive, high deliberate
			# knee lift and a broad stance that lands flat.
			var l_wave := pow(maxf(cos(phase + 0.55), 0.0), 2.2)
			var r_wave := pow(maxf(-cos(phase + 0.55), 0.0), 2.2)
			_left_hip.rotation.x *= 1.14
			_right_hip.rotation.x *= 1.14
			_left_knee.rotation.x -= (0.17 + 0.07 * run) * l_wave * gait
			_right_knee.rotation.x -= (0.17 + 0.07 * run) * r_wave * gait
			_left_hip.rotation.z -= 0.045 * gait
			_right_hip.rotation.z += 0.045 * gait
		"bow":
			# Loaded hunter's crouch: short, quiet steps with springy knees and a
			# loping surge when the pace picks up.
			var l_wave := pow(maxf(cos(phase + 0.55), 0.0), 2.2)
			var r_wave := pow(maxf(-cos(phase + 0.55), 0.0), 2.2)
			_left_hip.rotation.x = _left_hip.rotation.x * 0.84 + 0.04 * gait
			_right_hip.rotation.x = _right_hip.rotation.x * 0.84 + 0.04 * gait
			_left_knee.rotation.x -= (0.11 + 0.09 * run) * gait + 0.07 * l_wave * gait
			_right_knee.rotation.x -= (0.11 + 0.09 * run) * gait + 0.07 * r_wave * gait
			var lope := sin(phase * 2.0) * 0.05 * run * gait
			_left_hip.rotation.x += lope
			_right_hip.rotation.x += lope
		"staff":
			# Soft, gliding step: knees barely drive and the hips swing narrow so
			# the robe seems to float over the ground.
			_left_hip.rotation.x *= 0.88
			_right_hip.rotation.x *= 0.88
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.045 * gait, 0.45)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.045 * gait, 0.45)
			_left_hip.rotation.z -= 0.015 * gait
			_right_hip.rotation.z += 0.015 * gait
		"dagger":
			# Low assassin's prowl: deep crouch, tucked knees and a ninja sprint
			# that folds even tighter.
			var l_wave := pow(maxf(cos(phase + 0.55), 0.0), 2.2)
			var r_wave := pow(maxf(-cos(phase + 0.55), 0.0), 2.2)
			var crouch := gait + 0.25 * run * gait
			_left_hip.rotation.x = _left_hip.rotation.x * 0.92 + 0.07 * crouch
			_right_hip.rotation.x = _right_hip.rotation.x * 0.92 + 0.07 * crouch
			_left_knee.rotation.x -= (0.15 + 0.09 * run) * crouch + (0.20 + 0.12 * run) * l_wave * gait
			_right_knee.rotation.x -= (0.15 + 0.09 * run) * crouch + (0.20 + 0.12 * run) * r_wave * gait
			_left_hip.rotation.z -= 0.02 * gait
			_right_hip.rotation.z += 0.02 * gait
		"kitsune":
			# Bounding fox prance: high knees, lightly staggered hips and a leap
			# that kicks up through the stride.
			var l_wave := pow(maxf(cos(phase + 0.55), 0.0), 2.2)
			var r_wave := pow(maxf(-cos(phase + 0.55), 0.0), 2.2)
			_left_knee.rotation.x -= (0.26 + 0.14 * run) * l_wave * gait
			_right_knee.rotation.x -= (0.26 + 0.14 * run) * r_wave * gait
			var stagger := sin(phase + 0.35) * 0.05 * gait
			_left_hip.rotation.z += -0.03 * gait + stagger
			_right_hip.rotation.z += 0.03 * gait + stagger
			_left_hip.rotation.x *= 1.06
			_right_hip.rotation.x *= 1.06

## Foot attitude per class, applied after the feet have been levelled against
## the class gait. Positive `rotation.x` lifts the toe, negative points it down.
func _apply_class_foot_style(amp: float, run_lean: float) -> void:
	var gait := clampf(amp, 0.0, 1.0)
	if gait <= 0.02:
		return
	var phase := _walk_phase
	var run := clampf(run_lean, 0.0, 1.0)
	var left_wave := pow(maxf(cos(phase + 0.55), 0.0), 2.2)
	var right_wave := pow(maxf(-cos(phase + 0.55), 0.0), 2.2)
	var left_strike := clampf(sin(phase), 0.0, 1.0)
	var right_strike := clampf(-sin(phase), 0.0, 1.0)
	var left_push := clampf(-sin(phase), 0.0, 1.0)
	var right_push := clampf(sin(phase), 0.0, 1.0)
	match equipped_weapon:
		"sword":
			# Heavy stomp: a firm toe-up on contact and nearly no toe-off.
			_left_foot.rotation.x += gait * (0.09 * left_strike * (0.55 + 0.45 * run) - 0.025 * left_push)
			_right_foot.rotation.x += gait * (0.09 * right_strike * (0.55 + 0.45 * run) - 0.025 * right_push)
		"bow":
			# Gripping feet with a light spring under the lope.
			_left_foot.rotation.x += gait * (0.045 * left_wave + 0.11 * run * left_push)
			_right_foot.rotation.x += gait * (0.045 * right_wave + 0.11 * run * right_push)
		"staff":
			# Long trailing toe sweep under the robe.
			_left_foot.rotation.x += gait * (-0.11 * left_push - 0.06 * left_wave)
			_right_foot.rotation.x += gait * (-0.11 * right_push - 0.06 * right_wave)
		"dagger":
			# Balanced on the balls of the feet, toes pointed down throughout.
			var tiptoe := 0.175 * gait * (0.86 + 0.14 * run)
			_left_foot.rotation.x -= tiptoe
			_right_foot.rotation.x -= tiptoe
		"kitsune":
			# Light, flicking toes on the prance.
			_left_foot.rotation.x += gait * (0.14 * left_wave - 0.05 * left_push * (0.5 + 0.5 * run))
			_right_foot.rotation.x += gait * (0.14 * right_wave - 0.05 * right_push * (0.5 + 0.5 * run))

func _apply_locomotion_style(amp: float, run_lean: float, idle_weight: float) -> void:
	var gait := clampf(amp, 0.0, 1.0)
	if gait <= 0.02:
		return
	var run := clampf(run_lean, 0.0, 1.0) * gait
	var stride := sin(_walk_phase)
	match equipped_weapon:
		"sword":
			# A knight's march: square planted chest, proud head, heavy shoulders.
			_upper_body.rotation.x -= 0.040 * run
			_upper_body.rotation.z += stride * 0.016 * gait
			_upper_body.rotation.y += -stride * 0.022 * gait
			_head.rotation.x += 0.034 * run
			_head.rotation.z += -stride * 0.016 * gait
			_left_shoulder.rotation.z -= 0.030 * gait
			_right_shoulder.rotation.z += 0.030 * gait
			_body.position.x += stride * 0.008 * gait
		"bow":
			# A hunter's stalk: low shoulders, forward prowl, slow scan.
			_upper_body.rotation.x -= 0.065 * run + 0.030 * gait
			_upper_body.rotation.z += sin(_walk_phase * 2.0) * 0.020 * gait
			_head.rotation.y += stride * 0.070 * gait
			_head.rotation.x += 0.040 * gait + 0.030 * run
			_left_shoulder.rotation.z -= 0.045 * gait
			_body.position.y -= 0.006 * gait
		"staff":
			# A wizard's glide: long rolling stride under heavy robes, sleeves
			# trailing, chin lifted.
			_upper_body.rotation.y += stride * 0.065 * gait
			_upper_body.rotation.z += cos(_walk_phase) * 0.045 * gait
			_head.rotation.y -= stride * 0.035 * gait
			_head.rotation.x -= 0.030 * gait
			_left_shoulder.rotation.z -= 0.055 * gait
			_right_shoulder.rotation.z += 0.028 * gait
			_body.position.x += cos(_walk_phase) * 0.010 * gait
		"dagger":
			# An assassin's slink: chest closed and low, hips leading, head level
			# and watchful.
			var sneak := gait * (1.0 - run)
			_upper_body.rotation.x -= 0.095 * gait + 0.135 * run
			_upper_body.rotation.y += stride * 0.105 * gait
			_upper_body.rotation.z += cos(_walk_phase) * 0.022 * gait
			_head.rotation.x += 0.085 * gait + 0.100 * run
			_head.rotation.y -= stride * 0.065 * gait
			_body.position.x += stride * 0.016 * sneak
			_left_shoulder.rotation.z -= 0.035 * gait
		"kitsune":
			# A fox spirit's bound: shoulders pitch with each leap, sleeves flare,
			# the muzzle leads the bounce.
			var bound := gait * (0.35 + 0.65 * run)
			var pound := sin(_walk_phase * 2.0 + 0.4)
			_upper_body.rotation.x -= 0.105 * bound + 0.105 * run
			_upper_body.rotation.z += pound * 0.050 * bound
			_upper_body.rotation.y += stride * 0.035 * gait
			_head.rotation.x += 0.125 * bound + 0.085 * run
			_head.rotation.z -= pound * 0.038 * bound
			_left_shoulder.rotation.z -= 0.050 * bound
			_right_shoulder.rotation.z += 0.045 * bound
			_body.position.y += absf(sin(_walk_phase * 2.0)) * 0.010 * bound

## Two-bone IK for the shoulder/elbow chain. The target is the hand centre in
## upper-body space (or world space when `target_is_global` is set), so authoring
## where the fist belongs is enough to place the whole arm. The pole only picks
## which way the elbow folds; it is projected onto the plane perpendicular to
## the shoulder-to-target line.
func _solve_arm_ik(side: String, target: Vector3, pole: Vector3, target_is_global := false) -> void:
	var shoulder: Node3D = _right_shoulder if side == "right" else _left_shoulder
	var elbow: Node3D = _right_elbow if side == "right" else _left_elbow
	var hand: Node3D = _right_hand if side == "right" else _left_hand
	var upper := absf(elbow.position.y)
	var lower := absf(hand.position.y)
	var target_global := target if target_is_global else _upper_body.global_transform * target
	var to_target := target_global - shoulder.global_position
	if to_target.length_squared() < 0.000001:
		return
	var distance := clampf(to_target.length(), absf(upper - lower) + 0.01, upper + lower - 0.012)
	var direction := to_target.normalized()
	var cos_angle := clampf(
		(upper * upper + distance * distance - lower * lower) / maxf(2.0 * upper * distance, 0.0001),
		-1.0, 1.0
	)
	var angle := acos(cos_angle)
	var pole_world := _upper_body.global_transform.basis * pole
	var perpendicular := pole_world - direction * pole_world.dot(direction)
	if perpendicular.length_squared() < 0.00001:
		perpendicular = Vector3.UP - direction * direction.dot(Vector3.UP)
	if perpendicular.length_squared() < 0.00001:
		perpendicular = Vector3.RIGHT
	perpendicular = perpendicular.normalized()
	var elbow_pos := shoulder.global_position + (direction * cos(angle) + perpendicular * sin(angle)) * upper
	_point_bone(shoulder, elbow_pos - shoulder.global_position)
	_point_bone(elbow, target_global - elbow.global_position)

## Rotates a bone so its local -Y (the limb's length axis) points along `dir`.
func _point_bone(bone: Node3D, dir: Vector3) -> void:
	if dir.length_squared() < 0.000001:
		return
	var y_axis := -dir.normalized()
	var reference := Vector3.BACK
	if absf(y_axis.dot(reference)) > 0.97:
		reference = Vector3.RIGHT
	var x_axis := y_axis.cross(reference).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var xform := bone.global_transform
	xform.basis = Basis(x_axis, y_axis, z_axis)
	bone.global_transform = xform

## Places both fists from the authored hand table at the current blend between
## idle, walk and run. Skipped while an attack, skill or dodge owns the arms, so
## those poses keep their authored swing instead of being forced onto a target.
func _apply_locomotion_ik(amp: float, run_lean: float) -> void:
	if equipped_weapon == "bow":
		return
	if _attack_active or _skill_active or _dodge_time > 0.0:
		return
	var data: Dictionary = ARM_TARGETS.get(equipped_weapon, ARM_TARGETS["sword"])
	var move_w := clampf(_move_blend, 0.0, 1.0)
	var run_w := clampf(run_lean, 0.0, 1.0)
	var walk_w := move_w * (1.0 - run_w)
	var run_w_final := move_w * run_w
	var idle_w := 1.0 - move_w
	var main_target: Vector3 = (data["idle"]["main"] as Vector3) * idle_w \
		+ (data["walk"]["main"] as Vector3) * walk_w \
		+ (data["run"]["main"] as Vector3) * run_w_final
	var support_target: Vector3 = (data["idle"]["support"] as Vector3) * idle_w \
		+ (data["walk"]["support"] as Vector3) * walk_w \
		+ (data["run"]["support"] as Vector3) * run_w_final
	var gait := clampf(amp, 0.0, 1.0)
	var double := sin(_walk_phase * 2.0)
	var swing := sin(_walk_phase)
	# The hands bob against the stride: the weapon hand settles as the same-side
	# leg lands, the off hand lifts on the opposite beat. Small, but enough that
	# the arms stop reading as two rigid poles.
	main_target += Vector3(0.0, -double * 0.012 * gait, swing * 0.020 * gait)
	support_target += Vector3(0.0, double * 0.009 * gait, -swing * 0.018 * gait)
	# The thief pumps both arms harder as the pace picks up; the free hand
	# keeps a lighter guard swing so the pair stops looking like a statue.
	if equipped_weapon == "dagger":
		main_target += Vector3(0.0, double * 0.010 * gait, -swing * 0.065 * gait)
		support_target += Vector3(0.0, -double * 0.012 * gait, swing * 0.048 * gait)
	var main_side := str(data.get("main", "right"))
	var support_side := "left" if main_side == "right" else "right"
	_solve_arm_ik(main_side, main_target, data["main_pole"])
	_solve_arm_ik(support_side, support_target, data["support_pole"])

func _level_feet(left_roll := 0.0, right_roll := 0.0) -> void:
	_left_foot.rotation.x = -(_left_hip.rotation.x + _left_knee.rotation.x) + left_roll
	_right_foot.rotation.x = -(_right_hip.rotation.x + _right_knee.rotation.x) + right_roll

func _ground_feet(extra_lift := 0.0) -> void:
	var left_height := _upper_leg_length * cos(_left_hip.rotation.x) \
		+ _lower_leg_length * cos(_left_hip.rotation.x + _left_knee.rotation.x)
	var right_height := _upper_leg_length * cos(_right_hip.rotation.x) \
		+ _lower_leg_length * cos(_right_hip.rotation.x + _right_knee.rotation.x)
	_body.position.y = maxf(left_height, right_height) + _foot_drop + 0.003 + extra_lift
	# A pitched foot or a rolled hip drops a boot corner below the ankle line, so
	# sample the actual soles and lift the hips just enough to keep them planted.
	var sole := _lowest_sole_offset()
	if sole < 0.003:
		_body.position.y += 0.003 - sole

## Lowest boot corner relative to the hero's own origin. The headless scene tree
## has no floor, so the character body itself can sit at a negative world Y.
func _lowest_sole_offset() -> float:
	var lowest := 999.0
	for foot in [_left_foot, _right_foot]:
		var mesh := foot.get_node_or_null("FootMesh") as MeshInstance3D
		if mesh == null:
			continue
		var bounds := mesh.get_aabb()
		var xform := mesh.global_transform
		for i in 8:
			var corner := bounds.position + Vector3(
				bounds.size.x * float(i & 1),
				bounds.size.y * float((i >> 1) & 1),
				bounds.size.z * float((i >> 2) & 1)
			)
			lowest = minf(lowest, (xform * corner).y)
	return lowest - global_position.y

## Cape reactions are keyed by the skill's effect and pose rather than by its
## id, so a talent added to `SkillLibrary` later still gets a sensible flare
## without another match arm here.
func _skill_flare() -> float:
	if bool(_skill_data.get("ultimate", false)) or str(_skill_data.get("pose", "")) == "ultimate":
		return 1.3
	match str(_skill_data.get("effect", "")):
		"dash":
			return 0.58
		"guard":
			return 0.18
		"heal":
			return 0.14
		"mana":
			return 0.22
		"recall":
			return 0.48
		"shockwave":
			return 0.60
		"volley":
			return 0.34
		"projectile":
			return 0.26
		"wisps":
			return 0.50
		"strike":
			return 0.42
	match str(_skill_data.get("pose", "")):
		"slash":
			return 0.42
		"shot":
			return 0.24
		"volley":
			return 0.32
		"slam":
			return 0.58
		"flurry":
			return 0.44
		"spirit":
			return 0.50
		"mend":
			return 0.14
		"focus":
			return 0.20
		"dash":
			return 0.56
		"guard":
			return 0.18
	return 0.24

func _animate_cape(delta: float, body_pose: Dictionary, attack_t: float) -> void:
	if _cape_upper == null or _cape_mid == null or _cape_lower == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var run_w := clampf((speed - walk_speed) / maxf(run_speed - walk_speed, 0.01), 0.0, 1.0)
	var gait := clampf(_move_blend, 0.0, 1.0)
	var strength := float(body_pose.get("cape", 1.0))
	var wave := sin(_walk_phase + 0.55)
	var lag_wave := sin(_walk_phase + 0.95)
	var drift := sin(_idle_time * 1.05) * (1.0 - gait)

	var attack_weight := _attack_weight(attack_t) if _attack_active else 0.0
	var skill_weight := 1.0
	if _skill_active:
		skill_weight = smoothstep(0.0, 0.18, _skill_time / maxf(_skill_duration, 0.01))
		skill_weight *= 1.0 - smoothstep(0.74, 1.0, _skill_time / maxf(_skill_duration, 0.01))
	else:
		skill_weight = 0.0
	var flare := 0.0
	if _attack_active:
		match equipped_weapon:
			"sword": flare = 0.30
			"dagger": flare = 0.36
			"staff": flare = 0.52
			"bow": flare = 0.22
			"kitsune": flare = 0.60
	if _skill_active:
		flare = _skill_flare()
	var extra := flare * (attack_weight + skill_weight)

	var upper_rest: Vector3 = _cape_rest.get("upper", Vector3.ZERO)
	var mid_rest: Vector3 = _cape_rest.get("mid", Vector3.ZERO)
	var lower_rest: Vector3 = _cape_rest.get("lower", Vector3.ZERO)
	var upper_target := upper_rest + Vector3(
		-0.025 * gait * strength - 0.045 * run_w * strength - extra * 0.20 + drift * 0.012,
		wave * 0.035 * gait * strength + drift * 0.010,
		-wave * 0.030 * gait * strength
	)
	var mid_target := mid_rest + Vector3(
		-0.035 * gait * strength - 0.055 * run_w * strength - extra * 0.26 + lag_wave * 0.018,
		wave * 0.025 * gait * strength + drift * 0.014,
		-wave * 0.042 * gait * strength
	)
	var lower_target := lower_rest + Vector3(
		-0.045 * gait * strength - 0.065 * run_w * strength - extra * 0.32 + lag_wave * 0.026,
		lag_wave * 0.030 * gait * strength + drift * 0.018,
		-lag_wave * 0.055 * gait * strength
	)
	var blend := 1.0 - exp(-8.5 * delta)
	_cape_upper.rotation = _cape_upper.rotation.lerp(upper_target, blend)
	_cape_mid.rotation = _cape_mid.rotation.lerp(mid_target, blend)
	_cape_lower.rotation = _cape_lower.rotation.lerp(lower_target, blend)

func _animate_weapon(delta: float, t: float, carry: Dictionary, amp: float) -> void:
	var weapon_id := equipped_weapon
	var weight := _attack_weight(t) if _attack_active else 0.0
	if weapon_id == "bow":
		_animate_bow(delta, t, weight, carry, amp)
		return
	if weapon_id == "kitsune":
		_animate_kitsune(delta, t, weight, carry, amp)
		return

	var node := _combat_nodes.get(weapon_id) as Node3D
	if node == null:
		return
	var gait := clampf(amp, 0.0, 1.0)
	var main_side := str(CARRY_PROFILES.get(weapon_id, CARRY_PROFILES["sword"])["main"])
	var hand: Node3D = _right_hand if main_side == "right" else _left_hand
	var hero_basis := Basis(Vector3.UP, rotation.y)
	# Secondary motion moves the prop *inside the fist*; the grip point itself
	# stays on the palm, so the weapon never drifts away from the hand.
	var wobble := Vector3.ZERO
	var idle_w := clampf(1.0 - gait, 0.0, 1.0) * (1.0 - weight)
	if idle_w > 0.001:
		wobble += _idle_weapon_motion(weapon_id) * idle_w
	if weight > 0.0:
		var flourish := _weapon_flourish(weapon_id, t)
		wobble += (flourish["position"] as Vector3) * weight * 0.15

	# Melee swings are driven by the fist, not the shoulder euler. While the
	# attack owns the arms, solve the main arm onto its authored path so the
	# blade genuinely travels through the arc instead of stalling behind the
	# hip. The shield arm is pulled clear of that path at the same time, which
	# stops the board from eating the cut. Both blend out of the current pose by
	# `weight`, so entering and leaving the swing stays continuous.
	if weight > 0.0 and ATTACK_HANDS.has(weapon_id):
		var arm_data: Dictionary = ARM_TARGETS.get(weapon_id, ARM_TARGETS["sword"])
		var paths: Array = ATTACK_HANDS[weapon_id]
		var path: Dictionary = paths[clampi(_combo_index, 0, paths.size() - 1)]
		var rest_hand := _upper_body.global_transform.affine_inverse() * hand.global_position
		var swing_hand := _keys_point(t, path["main"] as Array)
		_solve_arm_ik(main_side, rest_hand.lerp(swing_hand, weight), arm_data["main_pole"])
		# The shield tuck only makes sense when the board is actually shown.
		# With the off-hand stowed the authored `_pose_*` left-arm gestures own
		# the support arm, so an empty fist never rides a shield path.
		if show_offhand and equipped_offhand == "shield" and path.has("support"):
			var support_rest := _upper_body.global_transform.affine_inverse() * _left_hand.global_position
			var tuck := _keys_point(t, path["support"] as Array)
			_solve_arm_ik("left", support_rest.lerp(tuck, weight), arm_data["support_pole"])

	# Solve the grip against the actual hand instead of the parent mount. The arm
	# and torso swing beneath it, but the weapon's own +Y is read from the
	# character-space keys above, so a greatsword never rolls over in the fist as
	# the elbow bends. The authored grip point is what lands on the palm.
	var desired := _grip_basis(weapon_id, t, weight, carry, gait)
	var rest: Dictionary = _weapon_rest.get(weapon_id, {})
	var scale: Vector3 = rest.get("scale", Vector3.ONE)
	var grip: Vector3 = GRIP_POINTS.get(weapon_id, Vector3.ZERO)
	var world_basis := hero_basis * desired * Basis.from_scale(scale)
	node.global_transform = Transform3D(
		world_basis,
		hand.global_position + hero_basis * wobble - world_basis * grip
	)

	# The staff is a two-handed carry: the left hand rides the live shaft just
	# above the right fist. Solving it from the placed staff (rather than a
	# fixed offset) keeps both palms on the wood through idle, walk and run;
	# during an attack it releases into the authored casting hand.
	if weapon_id == "staff":
		# During Arcane Cataclysm the support hand lets go of the wood and rises
		# to the sky with the spell; a normal strike only briefly loses its hold.
		var support_hold := (1.0 - weight) * _ultimate_support_weight()
		if support_hold > 0.01:
			var shaft_world := node.global_transform * Vector3(0.0, STAFF_SUPPORT_Y, 0.0)
			var shaft_target := _upper_body.global_transform.affine_inverse() * shaft_world
			var support_rest := _upper_body.global_transform.affine_inverse() * _left_hand.global_position
			_solve_arm_ik("left", support_rest.lerp(shaft_target, support_hold), ARM_TARGETS["staff"]["support_pole"])

	if weapon_id == "staff":
		var cast_flare := 1.0 - _ultimate_support_weight()
		if _staff_light != null:
			_staff_light.light_energy = 0.7 + 1.8 * weight + 2.4 * cast_flare + sin(_idle_time * 2.2) * 0.08
		if _staff_crystal != null:
			_staff_crystal.scale = _staff_crystal_rest_scale * (1.0 + 0.18 * weight + 0.55 * cast_flare)

## How much the staff support hand stays glued to the shaft. Arcane Cataclysm
## releases it for the overhead cast and catches it again on the recovery.
func _ultimate_support_weight() -> float:
	if not _skill_active or str(_skill_data.get("effect", "")) != "ult_cataclysm":
		return 1.0
	var t := clampf(_skill_time / maxf(_skill_duration, 0.01), 0.0, 1.0)
	return smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.88, 1.0, t))

## Slow, weapon-specific secondary motion for the idle stance. Keeping these
## tiny but distinct is what lets a player read the class from body language
## even when the hero is standing still.
func _idle_weapon_motion(weapon_id: String) -> Vector3:
	var t := _idle_time
	match weapon_id:
		"sword":
			return Vector3(sin(t * 0.7) * 0.012, sin(t * 1.3) * 0.016, sin(t * 0.9 + 0.4) * 0.010)
		"bow":
			return Vector3(sin(t * 0.5 + 1.0) * 0.008, sin(t * 0.9) * 0.008, sin(t * 0.7 + 0.4) * 0.004)
		"staff":
			return Vector3(sin(t * 0.6) * 0.016, sin(t * 1.1 + 0.3) * 0.024, cos(t * 0.8) * 0.012)
		"dagger":
			return Vector3(sin(t * 1.7) * 0.014, absf(sin(t * 1.9)) * 0.020, sin(t * 1.4) * 0.012)
		"kitsune":
			return Vector3(sin(t * 0.8) * 0.016, sin(t * 1.4 + 0.5) * 0.020, cos(t * 0.7) * 0.012)
	return Vector3.ZERO

## Character-space grip solved from the blade's own +Y direction. `roll` turns
## the flat of the blade around that axis, so an edge leads the cut instead of a
## random face. The resting direction leans into the run-carry as the hero picks
## up speed, and the attack arc is chosen from the current combo step so each
## press draws a different cut.
func _grip_basis(weapon_id: String, t: float, weight: float, carry: Dictionary, gait: float) -> Basis:
	var profile: Dictionary = GRIP_PROFILES.get(weapon_id, GRIP_PROFILES["sword"])
	var direction: Vector3 = profile["carry"]
	if profile.has("run"):
		var run_dir: Vector3 = profile["run"]
		direction = direction.normalized().lerp(run_dir.normalized(), clampf(float(carry.get("run_lean", 0.0)), 0.0, 1.0)).normalized()
	if weight > 0.0:
		var arc: Array = profile.get("attack", [])
		var combo_arcs: Array = COMBO_GRIP_ATTACK.get(weapon_id, [])
		if not combo_arcs.is_empty():
			arc = combo_arcs[clampi(_combo_index, 0, combo_arcs.size() - 1)]
		var attack_dir := _keys_vec(t, arc)
		direction = direction.normalized().lerp(attack_dir, weight).normalized()
	if _skill_active and not _attack_active and weight <= 0.001:
		var skill_t := clampf(_skill_time / maxf(_skill_duration, 0.01), 0.0, 1.0)
		var skill_dir := _skill_grip_direction(weapon_id, skill_t)
		if skill_dir.length_squared() > 0.001:
			var skill_w := smoothstep(0.0, 0.12, skill_t) * (1.0 - smoothstep(0.84, 1.0, skill_t))
			direction = direction.normalized().lerp(skill_dir.normalized(), skill_w).normalized()
	var sway := sin(_walk_phase) * 0.035 * gait + sin(_idle_time * 1.15 + 0.6) * 0.02 * (1.0 - gait)
	direction = direction.rotated(Vector3.UP, sway)
	var basis := _basis_from_y(direction, float(profile["roll"]))
	var torso_yaw := _upper_body.rotation.y * 0.55
	if absf(torso_yaw) > 0.0001:
		basis = Basis(Vector3.UP, torso_yaw) * basis
	return basis

## Direction keys for weapons whose cast animation turns the prop through a
## large arc. Returns zero for weapons that animate themselves (bow, kitsune)
## or that should keep their carry orientation.
func _skill_grip_direction(weapon_id: String, skill_t: float) -> Vector3:
	match weapon_id:
		"sword":
			# Raise overhead, cleave down into the ground, then hold the plant.
			return _keys_vec(skill_t, [
				[0.0, Vector3(0.25, 0.62, 0.74)],
				[0.30, Vector3(0.06, 0.97, 0.22)],
				[0.48, Vector3(0.0, 0.98, 0.10)],
				[0.58, Vector3(0.0, -0.70, -0.71)],
				[0.72, Vector3(0.0, -0.90, -0.44)],
				[0.90, Vector3(0.02, -0.82, -0.57)],
				[1.0, Vector3(0.30, 0.55, 0.78)],
			])
		"staff":
			# Crystal held high, then slammed down and forward.
			return _keys_vec(skill_t, [
				[0.0, Vector3(0.06, 0.99, -0.12)],
				[0.34, Vector3(0.02, 0.99, 0.12)],
				[0.50, Vector3(0.0, 0.96, 0.28)],
				[0.60, Vector3(0.0, -0.62, -0.78)],
				[0.74, Vector3(0.0, -0.82, -0.57)],
				[0.92, Vector3(0.0, -0.74, -0.67)],
				[1.0, Vector3(0.06, 0.99, -0.12)],
			])
		"dagger":
			# Forward-hemisphere arcs only, alternating sides so the blade never
			# spins end-over-end during the shadow flurry.
			return _keys_vec(skill_t, [
				[0.0, Vector3(0.25, -0.34, -0.90)],
				[0.16, Vector3(0.05, 0.25, -0.97)],
				[0.30, Vector3(-0.58, 0.06, -0.81)],
				[0.44, Vector3(0.56, -0.08, -0.82)],
				[0.58, Vector3(-0.52, 0.18, -0.83)],
				[0.72, Vector3(0.52, -0.04, -0.85)],
				[0.86, Vector3(-0.20, 0.28, -0.94)],
				[0.94, Vector3(0.0, 0.30, -0.95)],
				[1.0, Vector3(0.25, -0.34, -0.90)],
			])
	return Vector3.ZERO

## Builds a right-handed basis whose local +Y points along `direction` and whose
## local -Z faces forward. The blade roll is then applied around the local +Y
## axis so the edge follows the arc.
func _basis_from_y(direction: Vector3, roll: float) -> Basis:
	var y_axis := direction.normalized()
	if y_axis.length_squared() < 0.001:
		y_axis = Vector3.UP
	var reference := Vector3.BACK
	if absf(y_axis.dot(reference)) > 0.96:
		reference = Vector3.RIGHT
	var x_axis := y_axis.cross(reference).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var basis := Basis(x_axis, y_axis, z_axis)
	if absf(roll) > 0.0001:
		basis = basis * Basis(Vector3.UP, roll)
	return basis

## Same keyed easing as `_keys_vec`, but the sampled value is a *point* rather
## than a direction, so it must not be re-normalised. Used for fist paths.
func _keys_point(t: float, keys: Array) -> Vector3:
	if keys.is_empty():
		return Vector3.ZERO
	if t <= float(keys[0][0]):
		return keys[0][1] as Vector3
	for i in range(1, keys.size()):
		var previous: Array = keys[i - 1]
		var current: Array = keys[i]
		if t <= float(current[0]):
			var span := maxf(float(current[0]) - float(previous[0]), 0.0001)
			var local := clampf((t - float(previous[0])) / span, 0.0, 1.0)
			local = local * local * (3.0 - 2.0 * local)
			return (previous[1] as Vector3).lerp(current[1] as Vector3, local)
	return keys[keys.size() - 1][1] as Vector3

func _keys_vec(t: float, keys: Array) -> Vector3:
	if keys.is_empty():
		return Vector3.ZERO
	if t <= float(keys[0][0]):
		return (keys[0][1] as Vector3).normalized()
	for i in range(1, keys.size()):
		var previous: Array = keys[i - 1]
		var current: Array = keys[i]
		if t <= float(current[0]):
			var span := maxf(float(current[0]) - float(previous[0]), 0.0001)
			var local := clampf((t - float(previous[0])) / span, 0.0, 1.0)
			local = local * local * (3.0 - 2.0 * local)
			return (previous[1] as Vector3).lerp(current[1] as Vector3, local).normalized()
	return (keys[keys.size() - 1][1] as Vector3).normalized()

## Poses the off-hand on the left arm. The shield and tome are stabilised in the
## hero's frame so they stay readable while the arm swings; the gauntlet stays
## welded to the hand; the charm and lantern hang from their cords and swing
## with the stride. Guarding (or bracing through an attack) draws the prop into
## its guard angle.
func _animate_offhand(delta: float, carry: Dictionary, amp: float) -> void:
	if not offhand_in_use():
		return
	# The prop itself stays out of the rig, but the shield arm still receives
	# its support tuck from `_animate_weapon`, so dropping the visual never
	# removes the guard silhouette or the off-hand's stat bonuses.
	if not show_offhand:
		return
	var node := _offhand_nodes.get(equipped_offhand) as Node3D
	if node == null:
		return

	_offhand_carry_blend = lerpf(_offhand_carry_blend, 1.0, 1.0 - exp(-9.0 * delta))
	var blend := _offhand_carry_blend
	var pose: Dictionary = OFFHAND_POSES.get(equipped_offhand, OFFHAND_POSES["shield"])
	var gait := clampf(amp, 0.0, 1.0)
	var guard := 1.0 if is_guarding() else 0.0
	if _attack_active:
		var attack_t := clampf(_attack_time / maxf(_attack_duration, 0.01), 0.0, 1.0)
		guard = maxf(guard, _attack_weight(attack_t) * 0.35)
	guard = clampf(guard, 0.0, 1.0)

	# The shield is strapped to the forearm, so its grip (0.16 above the board
	# centre, 0.04 behind the face) is pinned to the actual hand. The board still
	# faces the hero's forward, but its position now rides the arm instead of
	# hanging a fixed offset from the shoulder.
	if equipped_offhand == "shield":
		var idle_euler: Vector3 = pose.get("euler", Vector3.ZERO)
		var guard_euler: Vector3 = pose.get("guard_euler", Vector3.ZERO)
		var euler: Vector3 = idle_euler.lerp(guard_euler, guard)
		euler.x += sin(_idle_time * 1.1 + 0.4) * float(pose.get("sway", 0.02)) * 0.30
		var hero_basis := Basis(Vector3.UP, rotation.y)
		var world_basis := hero_basis * Basis.from_euler(euler)
		var shield_rest: Dictionary = _offhand_rest.get("shield", {})
		var shield_scale: Vector3 = shield_rest.get("scale", Vector3.ONE)
		var grip := Vector3(0.0, 0.16, 0.04)
		var anchor := _left_hand.global_position + hero_basis * Vector3(0.0, 0.0, -0.02 * guard)
		node.global_transform = Transform3D(
			world_basis * Basis.from_scale(shield_scale),
			anchor - world_basis * shield_scale * grip
		)
		return

	var rest: Dictionary = _offhand_rest.get(equipped_offhand, {})
	var rest_position: Vector3 = rest.get("position", Vector3.ZERO)
	var idle_offset: Vector3 = pose.get("idle", Vector3.ZERO)
	var guard_offset: Vector3 = pose.get("guard", Vector3.ZERO)
	var target_position := rest_position + (idle_offset as Vector3).lerp(guard_offset as Vector3, guard)

	var sway := float(pose.get("sway", 0.02))
	var hang := bool(pose.get("hang", false))
	_offhand_bob += delta * (2.4 + gait * 2.2)
	var bob := (0.0035 + 0.008 * gait) * (1.0 + sway * 2.0)
	target_position.y += sin(_offhand_bob) * bob
	if hang:
		target_position.z += sin(_offhand_bob * 0.8 + 0.7) * 0.006 * (0.4 + gait)

	node.position = node.position.lerp(target_position, blend)

	if not bool(pose.get("follow", false)):
		var hero_basis := Basis(Vector3.UP, rotation.y)
		var desired := Basis.IDENTITY
		if hang:
			# A hanging prop keeps its cord pointing at the ground, then swings
			# against the stride like a real pendulum.
			var swing := sway * (0.18 + 0.82 * gait)
			var ease := sin(_walk_phase) * swing + sin(_idle_time * 1.3) * sway * 0.25
			var side := cos(_walk_phase * 0.5) * swing * 0.55 + sin(_idle_time * 0.9 + 1.1) * sway * 0.18
			desired = Basis(Vector3.RIGHT, ease) * Basis(Vector3.BACK, side)
		else:
			var idle_euler: Vector3 = pose.get("euler", Vector3.ZERO)
			var guard_euler: Vector3 = pose.get("guard_euler", Vector3.ZERO)
			var euler := (idle_euler as Vector3).lerp(guard_euler as Vector3, guard)
			euler.x += sin(_idle_time * 1.1 + 0.4) * sway * 0.30
			euler.z += sin(_idle_time * 0.8) * sway * 0.24
			desired = Basis.from_euler(euler)
		var parent := node.get_parent() as Node3D
		var target_basis_world := hero_basis * desired
		var target_local := parent.global_transform.basis.inverse() * target_basis_world
		var target_quat := target_local.get_rotation_quaternion()
		var local := node.transform
		var scale := local.basis.get_scale()
		var current_quat := local.basis.get_rotation_quaternion()
		local.basis = Basis(current_quat.slerp(target_quat, blend)) * Basis.from_scale(scale)
		node.transform = local

	if equipped_offhand == "lantern" and _offhand_lantern != null:
		var lamp := _offhand_lantern.get_node_or_null("FireLight") as OmniLight3D
		if lamp != null:
			lamp.light_energy = 1.05 + sin(_idle_time * 8.5) * 0.13 + sin(_idle_time * 14.0 + 1.7) * 0.07
	if equipped_offhand == "charm" and _offhand_charm != null:
		var glow := _offhand_charm.get_node_or_null("CharmGlow") as OmniLight3D
		if glow != null:
			glow.light_energy = 0.42 + sin(_idle_time * 2.3) * 0.09

func _animate_bow(delta: float, t: float, weight: float, carry: Dictionary, amp: float) -> void:
	var gait := clampf(amp, 0.0, 1.0)
	var aim := weight
	var skill_t := 0.0
	var skill_pose := ""
	var sky_w := 0.0
	if _skill_active:
		skill_t = clampf(_skill_time / maxf(_skill_duration, 0.01), 0.0, 1.0)
		skill_pose = str(_skill_data.get("pose", ""))
		var skill_w := smoothstep(0.0, 0.16, skill_t) * (1.0 - smoothstep(0.76, 1.0, skill_t))
		if skill_pose == "shot" or skill_pose == "volley":
			aim = maxf(aim, skill_w)
		elif skill_pose == "ultimate":
			sky_w = smoothstep(0.0, 0.14, skill_t) * (1.0 - smoothstep(0.80, 1.0, skill_t))
			aim = maxf(aim, sky_w)

	# The drawing hand pulls the string; the bow itself stays near full draw
	# while the hand rides the nock. Keyed separately from the attack weight so
	# the release reads as a snap instead of a slow return.
	var draw := 0.0
	if weight > 0.0:
		draw = _keys(t, [[0.0, 0.0], [0.16, 0.28], [0.34, 0.88], [0.54, 1.0], [0.61, 0.0], [0.72, 0.24], [0.86, 0.0], [1.0, 0.0]]) * weight
	elif skill_pose == "shot":
		draw = _keys(skill_t, [[0.0, 0.0], [0.20, 0.35], [0.48, 0.95], [0.66, 1.0], [0.72, 0.0], [1.0, 0.0]]) * aim
	elif skill_pose == "volley":
		draw = clampf(0.55 + 0.55 * sin(clampf((skill_t - 0.30) / 0.50, 0.0, 1.0) * PI * 5.0), 0.0, 1.0) * aim
	elif skill_pose == "ultimate":
		draw = _keys(skill_t, [[0.0, 0.0], [0.16, 0.35], [0.34, 0.92], [0.54, 1.0], [0.60, 0.0], [0.72, 0.7], [0.82, 0.0], [1.0, 0.0]]) * aim

	var data: Dictionary = ARM_TARGETS["bow"]
	# Left arm carries the bow out at the hip, then extends it toward the target
	# as the draw comes up. Blending in upper-body space keeps the arm attached
	# to the twisting torso.
	var move_w := clampf(_move_blend, 0.0, 1.0)
	var run_w := clampf(float(carry.get("run_lean", 0.0)), 0.0, 1.0)
	var walk_w := move_w * (1.0 - run_w)
	var idle_w := 1.0 - move_w
	var carry_hand: Vector3 = (data["idle"]["main"] as Vector3) * idle_w \
		+ (data["walk"]["main"] as Vector3) * walk_w \
		+ (data["run"]["main"] as Vector3) * move_w * run_w
	var swing := sin(_walk_phase)
	var double_swing := sin(_walk_phase * 2.0)
	carry_hand += Vector3(0.0, -double_swing * 0.010 * gait, swing * 0.024 * gait)
	var aim_w := clampf(aim, 0.0, 1.0)
	var bow_hand := carry_hand.lerp(BOW_AIM_HAND, smoothstep(0.0, 0.25, aim_w))
	if sky_w > 0.0:
		bow_hand = bow_hand.lerp(BOW_SKY_HAND, sky_w)
	_solve_arm_ik("left", bow_hand, data["main_pole"])

	# Keep the bow steady in the character's frame no matter how the arm swings.
	# The local +Z axis points up, the string (+Y) faces the archer and the
	# belly (-Y) faces the target. At rest the bow leans out and forward at the
	# left hip so both limbs clear the legs; raising to aim squares it upright
	# and the cant opens on the draw so the limbs clear the face.
	var cant := float(carry["cant"]) + sin(_idle_time * 0.8) * 0.02 * (1.0 - gait)
	var pitch := float(carry["pitch"]) + sin(_idle_time * 0.6 + 0.5) * 0.015 * (1.0 - gait)
	var twist := float(carry.get("yaw", 0.0)) + sin(_walk_phase) * 0.030 * gait
	cant = lerpf(cant, 0.08, aim_w)
	pitch = lerpf(pitch, 0.0, aim_w)
	twist = lerpf(twist, 0.0, aim_w)
	if aim > 0.0:
		cant -= 0.10 * aim
		pitch -= _keys(t if weight > 0.0 else skill_t, [[0.0, 0.0], [0.24, -0.05], [0.6, -0.03], [0.82, 0.0], [1.0, 0.0]]) * aim
	# Starfall angles the whole bow skyward so the arrows are loosed at the
	# heavens rather than at the horizon.
	pitch += 0.55 * sky_w
	var yaw := rotation.y + _upper_body.rotation.y * 0.35
	var desired := Basis(Vector3.UP, yaw) \
		* Basis(Vector3.UP, twist) \
		* Basis(Vector3(0.0, 0.0, 1.0), cant) \
		* Basis(Vector3.RIGHT, pitch) \
		* Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0))
	var rest: Dictionary = _weapon_rest.get("bow", {})
	var scale: Vector3 = rest.get("scale", Vector3.ONE)
	var world_basis := desired * Basis.from_scale(scale)
	var grip: Vector3 = GRIP_POINTS["bow"]
	_bow.global_transform = Transform3D(world_basis, _left_hand.global_position - world_basis * grip)

	var string_offset := 0.15 * draw
	if _bow_string != null:
		_bow_string.position = _bow_string_rest_position + Vector3(0.0, string_offset, 0.0)
		_bow_string.scale = Vector3(
			_bow_string_rest_scale.x,
			_bow_string_rest_scale.y * (1.0 - 0.26 * draw),
			_bow_string_rest_scale.z
		)

	# Right hand at rest swings naturally against the stride like a walker's
	# free arm, instead of being pinned beside the string. As the aim comes up
	# it glides to the full-draw anchor; the string is keyed back to meet the
	# fingers, so the hand never gets yanked forward when the string snaps home
	# on release.
	var right_rest: Vector3 = (data["idle"]["support"] as Vector3) * idle_w \
		+ (data["walk"]["support"] as Vector3) * walk_w \
		+ (data["run"]["support"] as Vector3) * move_w * run_w
	right_rest += Vector3(0.0, double_swing * 0.010 * gait, -swing * 0.095 * gait * (0.8 + 0.35 * run_w))
	var upper_inv := _upper_body.global_transform.affine_inverse()
	var rest_nock := upper_inv * (_bow.global_transform * Vector3(0.0, _bow_string_rest_position.y, 0.0))
	var full_nock := upper_inv * (_bow.global_transform * Vector3(0.0, _bow_string_rest_position.y + 0.15, 0.0))
	var hand_pull := clampf(maxf(draw, 0.82), 0.0, 1.0)
	var nock_target := rest_nock.lerp(full_nock, hand_pull)
	var draw_target := right_rest.lerp(nock_target, smoothstep(0.0, 0.32, aim_w))
	var draw_pole: Vector3 = data.get("draw_pole", data["support_pole"])
	_solve_arm_ik("right", draw_target, draw_pole)

	# The arrow is a real mesh in the bow rig: it rides the string back through
	# the draw, then disappears at the release beat where the projectile is
	# spawned. Hiding it outside that window keeps a clean, empty bow at rest.
	if _bow_arrow != null:
		var nocked := aim > 0.02 and draw > 0.02 and (weight <= 0.0 or t < 0.56)
		_bow_arrow.visible = nocked
		if nocked:
			_bow_arrow.position = Vector3(0.0, _bow_string_rest_position.y + string_offset, 0.045)

func _animate_kitsune(delta: float, t: float, weight: float, carry: Dictionary, amp: float) -> void:
	var gait := clampf(amp, 0.0, 1.0)
	var offset: Vector3 = carry["offset"]
	var energy := float(carry["energy"])
	var target_scale := float(carry["scale"])
	var data: Dictionary = ARM_TARGETS["kitsune"]
	var upper_inv := _upper_body.global_transform.affine_inverse()
	# Melee casts solve both palms onto authored claw/raking paths, then blend
	# back into the locomotion targets, so the gesture travels through the
	# hands instead of hiding inside a shoulder euler.
	if weight > 0.0 and ATTACK_HANDS.has("kitsune"):
		var main_rest := upper_inv * _left_hand.global_position
		var support_rest := upper_inv * _right_hand.global_position
		var paths: Array = ATTACK_HANDS["kitsune"]
		var path: Dictionary = paths[clampi(_combo_index, 0, paths.size() - 1)]
		_solve_arm_ik("left", main_rest.lerp(_keys_point(t, path["main"] as Array), weight), data["main_pole"])
		_solve_arm_ik("right", support_rest.lerp(_keys_point(t, path["support"] as Array), weight), data["support_pole"])
		var surge := _keys(t, [[0.0, 0.0], [0.28, 0.8], [0.5, 1.25], [0.74, 0.55], [1.0, 0.0]]) * weight
		offset += Vector3(0.0, 0.02 * surge, -0.15 * surge)
		energy += 1.9 * surge
		target_scale += 0.20 * surge
	# Nine-Tail Requiem floods the relic with foxfire and sweeps it far out in
	# front of the caster while the whole spirit spins faster around it.
	var ult_w := 0.0
	var skill_glow := 0.0
	var skill_t := 0.0
	if _skill_active:
		skill_t = clampf(_skill_time / maxf(_skill_duration, 0.01), 0.0, 1.0)
		skill_glow = smoothstep(0.0, 0.12, skill_t) * (1.0 - smoothstep(0.80, 1.0, skill_t))
		if str(_skill_data.get("pose", "")) == "ultimate" or str(_skill_data.get("effect", "")) == "ult_ninetails":
			ult_w = smoothstep(0.0, 0.14, skill_t) * (1.0 - smoothstep(0.78, 1.0, skill_t))
	if ult_w > 0.0:
		offset += Vector3(0.0, 0.03, -0.26) * ult_w
		energy += 3.2 * ult_w
		target_scale += 0.7 * ult_w
	# Any skill floods all nine tails with foxfire; the ultimate burns brightest.
	if _hero_look != null and _hero_look.has_method("set_tail_flare"):
		_hero_look.call("set_tail_flare", maxf(0.78 * skill_glow, ult_w))

	# The relic lives in the hero's own frame, floating a hand's breadth above
	# the left palm. Solving it against the palm position (not the hand's
	# rotation) keeps it level and readable while the arm swings, runs or
	# casts; the spring smooth gives it a little weight and trail.
	var hero_basis := Basis(Vector3.UP, rotation.y)
	var hero_inv := global_transform.affine_inverse()
	var palm_world := _left_hand.global_position + hero_basis * Vector3(0.0, 0.045, -0.02)
	var palm_char := hero_inv * palm_world
	var target_anchor := palm_char + Vector3(0.0, 0.095, 0.0) + offset
	if not _kitsune_anchor_ready:
		_kitsune_anchor = target_anchor
		_kitsune_anchor_ready = true
	else:
		_kitsune_anchor = _kitsune_anchor.lerp(target_anchor, 1.0 - exp(-13.0 * maxf(delta, 0.0001)))
	_kitsune_scale = lerpf(_kitsune_scale, target_scale, 1.0 - exp(-10.0 * maxf(delta, 0.0001)))
	var hover := Vector3(
		sin(_idle_time * 1.15) * 0.018,
		sin(_idle_time * 2.1) * 0.026,
		cos(_idle_time * 0.9) * 0.016
	) * (0.75 + 0.25 * clampf(energy, 0.5, 2.5)) \
		+ Vector3(0.0, -absf(sin(_walk_phase)) * 0.010 * gait, 0.0)
	var spin := skill_t * 5.2 * ult_w if ult_w > 0.0 else 0.0
	var sway := Basis(Vector3.UP, sin(_idle_time * 0.7) * 0.12 + sin(_walk_phase) * 0.05 * gait + spin)
	var tilt := Basis(Vector3.RIGHT, sin(_idle_time * 1.2) * 0.08 + sin(_walk_phase) * 0.05 * gait \
		+ sin(_idle_time * 6.0) * 0.06 * ult_w)
	var local_basis := sway * tilt * Basis.from_scale(Vector3.ONE * _kitsune_scale)
	_kitsune.set("driven_externally", true)
	_kitsune.global_transform = Transform3D(
		hero_basis * local_basis,
		global_position + hero_basis * (_kitsune_anchor + hover)
	)
	_kitsune.call("set_motion_offset", offset)
	_kitsune.call("set_energy", energy)

func _weapon_flourish(weapon_id: String, t: float) -> Dictionary:
	match weapon_id:
		"sword":
			return {
				"position": Vector3(
					_keys(t, [[0.0, 0.0], [0.2, 0.03], [0.45, -0.06], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, 0.05], [0.45, -0.02], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, 0.05], [0.45, -0.12], [1.0, 0.0]])
				),
				"rotation": Vector3(
					_keys(t, [[0.0, 0.0], [0.2, -0.9], [0.36, 0.55], [0.56, 0.35], [0.8, 0.1], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, 0.35], [0.4, -0.3], [0.7, -0.1], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, -0.6], [0.4, 0.7], [0.62, 0.35], [1.0, 0.0]])
				),
			}
		"dagger":
			return {
				"position": Vector3(
					_keys(t, [[0.0, 0.0], [0.2, 0.02], [0.3, -0.02], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, 0.02], [0.3, 0.0], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, -0.10], [0.3, 0.02], [0.55, -0.10], [0.65, 0.02], [1.0, 0.0]])
				),
				"rotation": Vector3(
					_keys(t, [[0.0, 0.0], [0.16, -0.35], [0.26, 0.40], [0.4, 0.0], [0.5, -0.30], [0.6, 0.45], [0.8, 0.0], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, 0.18], [0.4, -0.12], [0.6, 0.18], [0.8, 0.0], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.2, -0.5], [0.35, 0.35], [0.6, -0.4], [0.75, 0.2], [1.0, 0.0]])
				),
			}
		"staff":
			return {
				"position": Vector3(
					_keys(t, [[0.0, 0.0], [0.3, 0.02], [0.66, -0.04], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.35, 0.08], [0.66, -0.12], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.3, 0.03], [0.66, -0.08], [1.0, 0.0]])
				),
				"rotation": Vector3(
					_keys(t, [[0.0, 0.0], [0.3, -0.40], [0.55, -0.55], [0.66, 0.55], [0.8, 0.2], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.3, 0.5], [0.62, -0.3], [1.0, 0.0]]),
					_keys(t, [[0.0, 0.0], [0.3, -0.25], [0.66, 0.4], [1.0, 0.0]])
				),
			}
	return {"position": Vector3.ZERO, "rotation": Vector3.ZERO}

func _apply_attack_pose(t: float) -> void:
	var weight := _attack_weight(t)
	_apply_attack_lower_body(t, weight)
	match equipped_weapon:
		"sword":
			_pose_sword(t, weight)
		"bow":
			_pose_bow(t, weight)
		"staff":
			_pose_staff(t, weight)
		"dagger":
			_pose_dagger(t, weight)
		"kitsune":
			_pose_kitsune(t, weight)
	# Later combo steps open from the other quarter, so a chain reads as a
	# sequence of arcs instead of the same swing repeated.
	if weight > 0.001 and _combo_index > 0:
		var side := 1.0 if _combo_index % 2 == 0 else -1.0
		var twist := sin(t * PI) * weight * 0.16 * side
		_upper_body.rotation.y += twist
		_body.rotation.y += twist * 0.35

func _attack_weight(t: float) -> float:
	return smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.86, 1.0, t))

## Turns the upper-body flourish into a full-body strike: the lead leg plants,
## the back leg drives, the hips counter-rotate and the whole stance drops into
## the blow. Hip heights are recomputed afterwards so a lunge never sinks the
## feet through the floor.
func _apply_attack_lower_body(t: float, weight: float) -> void:
	if weight <= 0.0:
		return
	var profile: Dictionary = ATTACK_BODY.get(equipped_weapon, ATTACK_BODY["sword"])
	var lead_left := str(profile.get("lead", "left")) == "left"
	var lead_hip := _left_hip if lead_left else _right_hip
	var back_hip := _right_hip if lead_left else _left_hip
	var lead_knee := _left_knee if lead_left else _right_knee
	var back_knee := _right_knee if lead_left else _left_knee
	var lead_sign := -1.0 if lead_left else 1.0

	lead_hip.rotation.x = lerpf(lead_hip.rotation.x, _keys(t, profile["lead_hip"]), weight)
	back_hip.rotation.x = lerpf(back_hip.rotation.x, _keys(t, profile["back_hip"]), weight)
	lead_knee.rotation.x = lerpf(lead_knee.rotation.x, _keys(t, profile["lead_knee"]), weight)
	back_knee.rotation.x = lerpf(back_knee.rotation.x, _keys(t, profile["back_knee"]), weight)
	var stance := _keys(t, profile["stance"]) * weight
	lead_hip.rotation.z += lead_sign * stance
	back_hip.rotation.z += -lead_sign * stance

	var roll := _keys(t, profile["foot_roll"]) * weight
	_level_feet(roll * -lead_sign, roll * lead_sign)
	_body.position.z += _keys(t, profile["lunge"]) * weight
	_body.rotation.y += _keys(t, profile["body_yaw"]) * weight
	_body.rotation.z += _keys(t, profile["body_roll"]) * weight
	_upper_body.rotation.x += _keys(t, profile["body_pitch"]) * weight
	_ground_feet(_keys(t, profile["lift"]) * weight)

## Assignable skills each have their own whole-body casting pose so the bar does
## not just replay a weapon swing when a non-combat skill is used. The HUD passes
## a `pose` archetype from `SkillLibrary`, not the skill id, so two schools can
## share a stance without sharing a spell.
func _apply_skill_pose(pose: String, t: float) -> void:
	var weight := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.76, 1.0, t))
	if pose == "ultimate":
		weight = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.84, 1.0, t))
	if weight <= 0.0:
		return
	var pulse := sin(t * PI)
	match pose:
		"dash":
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, 0.52, weight)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, -0.34, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.62, weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.44, weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, -0.85, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, -0.95, weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.30, weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.34, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.55, weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 0.60, weight)
			_upper_body.rotation.x += 0.34 * pulse * weight
			_head.rotation.x += 0.16 * weight
		"guard":
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.18, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.34, weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.30, weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 1.18, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 1.02, weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, 0.34, weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, -0.34, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 1.95, weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 1.88, weight)
			_upper_body.rotation.x += 0.14 * weight
			_head.rotation.x += 0.12 * weight
		"mend":
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.08, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.08, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.20, weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.24, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 0.62, weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, -0.58, weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 2.0, weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.35, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 1.45, weight)
			_upper_body.rotation.x += 0.12 * weight
			_head.rotation.x += 0.26 * weight
			_head.rotation.z += 0.10 * weight
		"focus":
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.16, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.14, weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.14, weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.28, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 0.28, weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -1.05, weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 1.05, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.42, weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 0.42, weight)
			_upper_body.rotation.x += -0.10 * weight
			_head.rotation.x += -0.12 * weight
		"recall":
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.14, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.24, weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.18, weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 1.72, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 1.72, weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.34, weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.34, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.16, weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 0.16, weight)
			_upper_body.rotation.x += -0.16 * weight
			_head.rotation.x += -0.18 * weight
		"slash":
			_skill_pose_slash(t, weight)
		"shot":
			_skill_pose_shot(t, weight)
		"volley":
			_skill_pose_volley(t, weight)
		"slam":
			_skill_pose_slam(t, weight)
		"flurry":
			_skill_pose_flurry(t, weight)
		"spirit":
			_skill_pose_spirit(t, weight)
		"bash":
			_skill_pose_bash(t, weight)
		"thrust":
			_skill_pose_thrust(t, weight)
		"crescent":
			_skill_pose_crescent(t, weight)
		"shot_low":
			_skill_pose_shot_low(t, weight)
		"dive":
			_skill_pose_dive(t, weight)
		"nova":
			_skill_pose_nova(t, weight)
		"wall":
			_skill_pose_wall(t, weight)
		"storm":
			_skill_pose_storm(t, weight)
		"mist":
			_skill_pose_mist(t, weight)
		"rend":
			_skill_pose_rend(t, weight)
		"execute":
			_skill_pose_execute(t, weight)
		"ward":
			_skill_pose_ward(t, weight)
		"lantern":
			_skill_pose_lantern(t, weight)
		"hex":
			_skill_pose_hex(t, weight)
		"ultimate":
			_skill_pose_ultimate(t, weight)
	_level_feet()
	_ground_feet()

func _skill_pose_slash(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.10], [0.46, 0.34], [0.72, 0.16], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 0.10], [0.46, -0.30], [0.72, -0.14], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.16], [0.46, -0.42], [0.72, -0.22], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.14], [0.46, -0.26], [0.72, -0.14], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.10, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.12, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.2], [0.24, -2.3], [0.46, 1.02], [0.62, 1.24], [0.82, 0.34], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.1], [0.24, 0.95], [0.46, -0.38], [0.66, -0.52], [1.0, 0.1]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.88], [0.46, 0.10], [0.72, 0.22], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 0.82], [0.46, -0.22], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.42, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.72, weight)
	var twist := _keys(t, [[0.0, 0.0], [0.24, -0.58], [0.46, 0.58], [0.72, 0.30], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.24, -0.08], [0.46, 0.18], [0.74, 0.06], [1.0, 0.0]]) * weight
	_head.rotation.y += twist * -0.35 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.30, 0.02], [0.48, -0.16], [0.78, -0.03], [1.0, 0.0]]) * weight

func _skill_pose_shot(t: float, weight: float) -> void:
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.14, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.16, weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.20, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 1.42], [0.66, 1.48], [0.80, 1.10], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.18, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.06, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 1.0], [0.66, 1.16], [0.74, 0.22], [0.84, 0.45], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.56, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.20, 1.42], [0.66, 1.72], [0.74, 0.14], [0.84, 0.62], [1.0, 0.25]]), weight)
	var twist := _keys(t, [[0.0, 0.0], [0.22, 0.34], [0.66, 0.40], [0.82, 0.12], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_head.rotation.y += twist * -0.42 * weight
	_head.rotation.x += 0.05 * weight

func _skill_pose_volley(t: float, weight: float) -> void:
	var draw := 0.55 + 0.55 * sin(clampf((t - 0.30) / 0.50, 0.0, 1.0) * PI * 5.0)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.16, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.18, weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.22, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 1.46, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.20, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.08, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, draw, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.58, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 0.55 + 0.95 * draw, weight)
	_upper_body.rotation.y += 0.38 * weight
	_upper_body.rotation.x += 0.05 * weight
	_head.rotation.y += -0.18 * weight

func _skill_pose_slam(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.40, -0.12], [0.62, 0.18], [0.82, 0.06], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.40, 0.06], [0.62, -0.16], [0.82, -0.05], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.40, -0.20], [0.62, -0.46], [0.82, -0.18], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.40, -0.24], [0.62, -0.40], [0.82, -0.16], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.2], [0.22, -1.2], [0.42, -2.9], [0.56, -3.0], [0.66, 0.95], [0.80, 1.25], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.42, -0.16], [0.66, 0.28], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.42, 0.72], [0.60, 0.58], [0.68, 0.10], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -1.0], [0.44, -2.5], [0.58, -2.62], [0.68, 0.82], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.24, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.44, 1.10], [0.62, 0.95], [0.72, 0.20], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.36, -0.24], [0.58, -0.28], [0.68, 0.30], [0.86, 0.10], [1.0, 0.0]]) * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.40, 0.20], [0.66, -0.18], [1.0, 0.0]]) * weight

func _skill_pose_flurry(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, 0.22, weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, -0.18, weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.38, weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.30, weight)
	var thrust := 0.35 + 1.10 * absf(sin(clampf((t - 0.10) / 0.72, 0.0, 1.0) * PI * 3.0))
	var elbow := 0.95 - 0.85 * absf(sin(clampf((t - 0.10) / 0.72, 0.0, 1.0) * PI * 3.0))
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, thrust, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.05, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, elbow, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.35, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.42, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 1.15, weight)
	var twist := sin(t * PI * 3.0) * 0.26
	_upper_body.rotation.y += twist * weight
	_head.rotation.y += twist * -0.4 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.18, -0.03], [0.30, -0.12], [0.62, -0.04], [0.76, -0.12], [1.0, 0.0]]) * weight

func _skill_pose_spirit(t: float, weight: float) -> void:
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.10, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.10, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.18, weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.22, weight)
	var reach := _keys(t, [[0.0, 0.0], [0.22, 1.12], [0.38, 1.56], [0.70, 1.42], [1.0, 0.0]])
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, reach, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.20, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.30, 0.16], [0.62, 0.10], [1.0, 0.25]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.26, 1.02], [0.50, 1.20], [0.75, 0.78], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.42, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 1.18 + 0.30 * sin(t * PI * 2.0), weight)
	_upper_body.rotation.x += -0.08 * weight
	_upper_body.rotation.y += _keys(t, [[0.0, 0.0], [0.30, -0.26], [0.70, -0.20], [1.0, 0.0]]) * weight
	_head.rotation.y += _keys(t, [[0.0, 0.0], [0.30, 0.22], [0.70, 0.16], [1.0, 0.0]]) * weight
	_head.rotation.z += 0.08 * weight

## Rampart Bash: the hero drops a shoulder and drives forward behind a tucked
## guard, the whole upper body twisting into the slam before squaring back up.
func _skill_pose_bash(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 0.10], [0.36, 0.50], [0.60, 0.36], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.06], [0.36, -0.40], [0.60, -0.28], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.20], [0.36, -0.62], [0.60, -0.48], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.18], [0.36, -0.32], [0.60, -0.26], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.12, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.14, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.18, 0.85], [0.36, 1.32], [0.56, 1.22], [0.80, 0.5], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.15], [0.20, -0.42], [0.36, 0.22], [0.60, 0.06], [1.0, -0.15]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.20, 1.75], [0.36, 1.95], [0.60, 1.60], [1.0, 0.25]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 0.35], [0.36, -0.55], [0.60, -0.30], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.42, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 1.15, weight)
	var twist := _keys(t, [[0.0, 0.0], [0.20, -0.32], [0.36, 0.38], [0.64, 0.20], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.20, 0.16], [0.36, 0.34], [0.62, 0.20], [1.0, 0.0]]) * weight
	_head.rotation.y += twist * -0.45 * weight
	_head.rotation.x += -0.14 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.20, 0.04], [0.36, -0.20], [0.62, -0.10], [1.0, 0.0]]) * weight

## Skewer Lunge: the blade is drawn back to the hip, then the hero drops into a
## deep lunging thrust with the off-hand thrown out behind for balance.
func _skill_pose_thrust(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.12], [0.34, 0.56], [0.66, 0.46], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 0.10], [0.34, -0.46], [0.66, -0.36], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.18], [0.34, -0.64], [0.66, -0.50], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.16], [0.34, -0.24], [0.66, -0.20], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.10, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.14, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.22, -0.30], [0.32, 1.50], [0.64, 1.46], [0.82, 0.60], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.05], [0.22, 0.55], [0.32, 0.06], [0.64, 0.08], [1.0, 0.05]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 1.90], [0.32, 0.05], [0.64, 0.08], [0.84, 0.45], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 1.00], [0.32, -0.50], [0.64, -0.42], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.42, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 1.10], [0.32, 0.70], [1.0, 0.25]]), weight)
	var twist := _keys(t, [[0.0, 0.0], [0.22, -0.50], [0.32, 0.45], [0.66, 0.36], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.22, -0.06], [0.32, 0.30], [0.66, 0.24], [1.0, 0.0]]) * weight
	_head.rotation.y += twist * -0.45 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.22, 0.06], [0.33, -0.26], [0.66, -0.20], [1.0, 0.0]]) * weight

## Sunforged Crescent: a coiling wind-up to one side, then a huge flat sweep
## across the body with the blade arm leading and the off-hand trailing.
func _skill_pose_crescent(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 0.14], [0.36, 0.36], [0.70, 0.24], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.08], [0.36, -0.30], [0.70, -0.20], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.22], [0.36, -0.40], [0.70, -0.28], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.24], [0.36, -0.32], [0.70, -0.24], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.20, 1.10], [0.34, 1.28], [0.56, 0.90], [0.78, 0.30], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.10], [0.20, -0.75], [0.34, 0.90], [0.60, 0.70], [1.0, 0.10]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.20, 0.36], [0.34, 0.06], [0.62, 0.16], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 0.90], [0.34, -0.35], [0.62, -0.12], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.20, 0.35], [0.34, -0.70], [0.62, -0.55], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.20, 1.20], [0.34, 0.70], [1.0, 0.25]]), weight)
	var twist := _keys(t, [[0.0, 0.0], [0.20, -0.72], [0.34, 0.70], [0.62, 0.50], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.20, -0.10], [0.34, 0.14], [0.70, 0.06], [1.0, 0.0]]) * weight
	_head.rotation.y += twist * -0.45 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.22, 0.05], [0.36, -0.16], [0.70, -0.08], [1.0, 0.0]]) * weight

## Hamstring Shot: the archer drops onto one knee, bow levelled low along the
## ground, and lets the arrow loose with a short snap of the draw hand.
func _skill_pose_shot_low(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 0.75], [0.62, 0.70], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.30], [0.62, -0.30], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.95], [0.62, -0.90], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -1.25], [0.62, -1.20], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.20, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.20, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 1.02], [0.62, 1.08], [0.80, 0.60], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.16, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.06, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 0.90], [0.60, 1.02], [0.70, 0.10], [0.82, 0.42], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.42, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 1.45], [0.60, 1.75], [0.70, 0.10], [0.82, 0.60], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.24, 0.32], [0.62, 0.34], [0.80, 0.12], [1.0, 0.0]]) * weight
	_upper_body.rotation.y += 0.30 * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.24, -0.20], [0.80, -0.10], [1.0, 0.0]]) * weight
	_head.rotation.y += -0.18 * weight
	_body.position.z += 0.04 * weight

## Hawk's Dive: the bow is snapped up toward the sky to loose the hawk, then
## the hero pitches forward and sweeps it down to follow the stoop.
func _skill_pose_dive(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.10], [0.36, 0.30], [0.70, 0.20], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 0.08], [0.36, -0.26], [0.70, -0.18], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.20], [0.36, -0.40], [0.70, -0.26], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.22], [0.36, -0.30], [0.70, -0.22], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.16, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -1.90], [0.34, -1.15], [0.56, 0.95], [0.80, 0.50], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.20, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 0.20], [0.56, 0.05], [1.0, 0.25]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -1.40], [0.34, 1.20], [0.56, 1.35], [0.80, 0.60], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.15], [0.24, 0.55], [0.56, 0.20], [1.0, 0.15]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 1.50], [0.34, 0.10], [0.60, 0.12], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.22, -0.32], [0.40, 0.10], [0.58, 0.36], [0.82, 0.16], [1.0, 0.0]]) * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.22, -0.36], [0.58, 0.16], [0.82, 0.06], [1.0, 0.0]]) * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.24, 0.05], [0.58, -0.14], [0.82, -0.06], [1.0, 0.0]]) * weight

## Rime Nova: the staff is gathered in close, then planted as both arms fling
## wide and the chest opens to the sky while the frost ring bursts outward.
func _skill_pose_nova(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.10], [0.36, 0.16], [0.70, 0.10], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 0.08], [0.36, -0.18], [0.70, -0.12], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.40], [0.36, -0.14], [0.70, -0.10], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.42], [0.36, -0.16], [0.70, -0.12], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, _keys(t, [[0.0, -0.12], [0.22, -0.08], [0.36, -0.26], [1.0, -0.12]]), weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, _keys(t, [[0.0, 0.12], [0.22, 0.08], [0.36, 0.26], [1.0, 0.12]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.22, 0.90], [0.36, 1.15], [0.70, 1.00], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.22, 0.45], [0.36, -0.35], [0.70, -0.40], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 1.40], [0.36, 0.20], [0.70, 0.30], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 0.70], [0.36, 0.55], [0.70, 0.90], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.22, 0.30], [0.36, -1.25], [0.70, -1.10], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 1.60], [0.36, 0.25], [0.70, 0.40], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.22, 0.20], [0.36, -0.12], [0.70, -0.06], [1.0, 0.0]]) * weight
	_upper_body.rotation.y += _keys(t, [[0.0, 0.0], [0.22, -0.24], [0.36, 0.0], [1.0, 0.0]]) * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.22, 0.16], [0.36, -0.16], [0.70, -0.06], [1.0, 0.0]]) * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.22, 0.03], [0.36, -0.08], [0.70, -0.05], [1.0, 0.0]]) * weight

## Cinder Wall: the hero drops wide and drags the staff hand across the ground
## as if drawing a burning line, the free palm held up to ward off the heat.
func _skill_pose_wall(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 0.30], [0.62, 0.34], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.22], [0.62, -0.30], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.46], [0.62, -0.52], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.38], [0.62, -0.42], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.20, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.20, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.24, 1.30], [0.42, 1.28], [0.60, 0.80], [0.78, 0.40], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.24, -0.55], [0.42, 0.85], [0.62, 0.50], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.35], [0.42, 0.08], [0.62, 0.30], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 1.50], [0.42, 1.35], [0.62, 1.50], [0.78, 0.60], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.24, -0.25], [0.42, -0.45], [0.62, -0.15], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.15], [0.42, 0.12], [0.62, 0.50], [1.0, 0.25]]), weight)
	var twist := _keys(t, [[0.0, 0.0], [0.24, -0.50], [0.42, 0.55], [0.62, 0.40], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.24, 0.22], [0.42, 0.32], [0.78, 0.12], [1.0, 0.0]]) * weight
	_head.rotation.y += twist * -0.40 * weight
	_head.rotation.x += -0.10 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.24, 0.03], [0.42, -0.10], [0.66, -0.06], [1.0, 0.0]]) * weight

## Chain Tempest: the staff is hoisted high overhead to call the lightning and
## both arms sweep down together as the first bolt lands on the field.
func _skill_pose_storm(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.08], [0.36, 0.24], [0.70, 0.14], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 0.06], [0.36, -0.22], [0.70, -0.14], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.14], [0.36, -0.36], [0.70, -0.22], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.22, -0.16], [0.36, -0.28], [0.70, -0.20], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.24, -2.86], [0.44, -2.96], [0.56, 1.12], [0.72, 1.30], [0.88, 0.60], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.24, 0.18], [0.44, 0.10], [0.56, 0.20], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.42], [0.44, 0.34], [0.56, 0.08], [0.80, 0.25], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -2.60], [0.44, -2.72], [0.56, 1.00], [0.72, 1.16], [0.88, 0.50], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.24, -0.40], [0.44, -0.34], [0.56, -0.18], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.50], [0.44, 0.40], [0.56, 0.10], [0.80, 0.30], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.26, -0.34], [0.44, -0.40], [0.58, 0.32], [0.80, 0.14], [1.0, 0.0]]) * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.26, -0.30], [0.58, 0.18], [0.82, 0.06], [1.0, 0.0]]) * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.26, 0.05], [0.58, -0.12], [0.82, -0.06], [1.0, 0.0]]) * weight

## Venom Mist: a low scoop with the off-hand, then an underhand fling that
## twists the torso open as the venom bulb sails out.
func _skill_pose_mist(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 0.30], [0.36, 0.22], [0.70, 0.12], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.26], [0.36, -0.20], [0.70, -0.10], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.50], [0.36, -0.30], [0.70, -0.20], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.20, -0.42], [0.36, -0.24], [0.70, -0.18], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 1.35], [0.36, 1.00], [0.52, -0.55], [0.70, 0.35], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.20, 0.35], [0.52, -0.55], [0.70, -0.30], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.20, 1.10], [0.52, 0.10], [0.70, 0.40], [1.0, 0.25]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.20, 0.60], [0.36, 0.35], [0.70, 0.20], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.20, -0.20], [0.52, 0.55], [0.70, 0.40], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.20, 1.30], [0.52, 0.90], [1.0, 0.25]]), weight)
	var twist := _keys(t, [[0.0, 0.0], [0.24, 0.42], [0.52, -0.42], [0.72, -0.20], [1.0, 0.0]])
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.20, 0.24], [0.40, 0.10], [0.56, -0.14], [0.80, -0.04], [1.0, 0.0]]) * weight
	_head.rotation.y += twist * -0.40 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.20, 0.04], [0.52, -0.12], [1.0, 0.0]]) * weight

## Eviscerate: a low, coiled stance where both daggers whip through crossing
## diagonal cuts, the torso snapping from side to side with every slash.
func _skill_pose_rend(t: float, weight: float) -> void:
	var run_t := clampf((t - 0.08) / 0.72, 0.0, 1.0)
	var swing := sin(run_t * PI * 4.0) * smoothstep(0.0, 0.10, run_t) * (1.0 - smoothstep(0.84, 1.0, run_t))
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, 0.34, weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, -0.26, weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.18, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.20, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.50, weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.40, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, 0.55 + 0.55 * maxf(0.0, swing), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, -0.55 + 0.75 * swing, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, 0.55 - 0.35 * swing, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.55 + 0.55 * maxf(0.0, -swing), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, 0.55 + 0.75 * swing, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 0.55 + 0.35 * swing, weight)
	_upper_body.rotation.y += swing * 0.34 * weight
	_upper_body.rotation.x += (0.20 + 0.06 * absf(swing)) * weight
	_head.rotation.y += -swing * 0.24 * weight
	_body.position.z += (-0.04 - 0.10 * absf(swing)) * weight

## Coup de Grâce: both hands hoist the blade overhead, hold the verdict for a
## heartbeat, then drive it straight down into a deep forward lunge.
func _skill_pose_execute(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.26, -0.10], [0.44, 0.50], [0.70, 0.42], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.26, 0.08], [0.44, -0.38], [0.70, -0.32], [1.0, 0.0]]), weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.26, -0.14], [0.44, -0.62], [0.70, -0.50], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.26, -0.16], [0.44, -0.34], [0.70, -0.28], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.16, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.24, -2.86], [0.42, -3.00], [0.50, 1.10], [0.62, 1.28], [0.82, 0.80], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.24, 0.20], [0.42, 0.10], [0.50, 0.22], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.56], [0.42, 0.44], [0.50, 0.06], [0.82, 0.20], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -2.78], [0.42, -2.94], [0.50, 1.00], [0.62, 1.16], [0.82, 0.70], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.24, -0.18], [0.42, -0.10], [0.50, -0.24], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.24, 0.50], [0.42, 0.40], [0.50, 0.08], [0.82, 0.24], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.26, -0.32], [0.42, -0.38], [0.52, 0.34], [0.72, 0.26], [0.86, 0.10], [1.0, 0.0]]) * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.26, -0.14], [0.52, 0.22], [0.84, 0.06], [1.0, 0.0]]) * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.26, 0.04], [0.50, -0.18], [0.76, -0.14], [1.0, 0.0]]) * weight

## Fox Ward: arms open wide and lifted to let the wisps settle around the hero,
## then gather back in toward the chest as the ward closes.
func _skill_pose_ward(t: float, weight: float) -> void:
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.12, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.12, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.12, weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.14, weight)
	var open := _keys(t, [[0.0, 0.0], [0.30, 1.0], [0.62, 0.90], [0.86, 0.35], [1.0, 0.0]])
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.30, 0.55], [0.62, 0.50], [0.86, 0.90], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.12], [0.30, -1.15], [0.62, -1.05], [0.86, -0.30], [1.0, -0.12]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.30, 0.50], [0.62, 0.40], [0.86, 1.60], [1.0, 0.25]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.30, 0.50], [0.62, 0.58], [0.86, 0.80], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.12], [0.30, 1.15], [0.62, 1.05], [0.86, 0.28], [1.0, 0.12]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.30, 0.45], [0.62, 0.50], [0.86, 1.55], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.30, -0.14], [0.62, -0.10], [0.86, 0.08], [1.0, 0.0]]) * weight
	_head.rotation.x += -0.12 * open * weight
	_head.rotation.z += 0.14 * sin(t * PI * 2.0) * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.30, 0.03], [0.62, 0.01], [0.86, -0.04], [1.0, 0.0]]) * weight

## Soul Lantern: the hero rises onto the toes, lifts the lantern hand high and
## cups the other beneath it, head tilting up to follow the rising light.
func _skill_pose_lantern(t: float, weight: float) -> void:
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.10, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.10, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.30, -0.08], [0.70, -0.06], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.30, -0.08], [0.70, -0.06], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.28, -2.55], [0.58, -2.70], [0.82, -2.55], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.28, 0.50], [0.58, 0.55], [0.82, 0.45], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.28, 0.35], [0.58, 0.30], [0.82, 0.40], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.28, 0.70], [0.58, 0.95], [0.82, 0.80], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.28, 0.45], [0.58, 0.30], [0.82, 0.45], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.28, 1.50], [0.58, 1.70], [0.82, 1.50], [1.0, 0.25]]), weight)
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.30, -0.14], [0.60, -0.18], [0.84, -0.10], [1.0, 0.0]]) * weight
	_head.rotation.x += _keys(t, [[0.0, 0.0], [0.30, -0.32], [0.60, -0.36], [0.84, -0.24], [1.0, 0.0]]) * weight
	_head.rotation.z += 0.08 * sin(t * PI * 2.0) * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.30, 0.03], [0.70, 0.02], [1.0, 0.0]]) * weight

## Kitsune Hex: both arms fan outward and sweep across the body as the talismans
## are flung, the torso turning with the throw before pushing both palms out.
func _skill_pose_hex(t: float, weight: float) -> void:
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, 0.20], [0.66, 0.16], [1.0, 0.0]]), weight)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.16], [0.66, -0.12], [1.0, 0.0]]), weight)
	_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.18, weight)
	_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.28], [0.66, -0.24], [1.0, 0.0]]), weight)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.24, -0.24], [0.66, -0.22], [1.0, 0.0]]), weight)
	var sweep_twist := _keys(t, [[0.0, 0.0], [0.24, -0.50], [0.44, 0.70], [0.66, 0.40], [1.0, 0.0]])
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.20], [0.22, 1.42], [0.44, 1.30], [0.66, 1.40], [0.86, 0.50], [1.0, 0.0]]), weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.22, 0.42], [0.44, -0.62], [0.66, -0.35], [1.0, 0.08]]), weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 0.16], [0.44, 0.05], [0.66, 0.12], [0.86, 0.40], [1.0, 0.25]]), weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.22, 1.20], [0.44, 1.42], [0.66, 1.26], [0.86, 0.50], [1.0, 0.0]]), weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.22, -0.42], [0.44, 0.60], [0.66, 0.32], [1.0, -0.10]]), weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.22, 0.20], [0.44, 0.06], [0.66, 0.16], [0.86, 0.40], [1.0, 0.25]]), weight)
	_upper_body.rotation.y += sweep_twist * weight
	_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.24, -0.08], [0.44, 0.12], [0.70, 0.06], [1.0, 0.0]]) * weight
	_head.rotation.y += sweep_twist * -0.42 * weight
	_body.position.z += _keys(t, [[0.0, 0.0], [0.24, 0.03], [0.44, -0.10], [0.70, -0.05], [1.0, 0.0]]) * weight

## Bespoke whole-body casting animations for the five ultimates. Each school
## gets a large, readable silhouette: a knight's overhead judgment, an archer
## arching to the sky, an invoker raising the staff and free hand, an assassin
## coiled into a shadow flurry and a foxcaller spreading into a spirit wing.
func _skill_pose_ultimate(t: float, weight: float) -> void:
	match equipped_weapon:
		"sword":
			# Sovereign's Verdict: both hands hoist the greatsword overhead, then
			# drive it down into the marked ground and hold the deep plant.
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.30, -0.12], [0.56, 0.34], [0.72, 0.28], [1.0, 0.0]]), weight)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.30, 0.10], [0.56, -0.34], [0.72, -0.28], [1.0, 0.0]]), weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.30, -0.18], [0.56, -0.54], [0.72, -0.42], [1.0, 0.0]]), weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.30, -0.22], [0.56, -0.48], [0.72, -0.38], [1.0, 0.0]]), weight)
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.16, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.2], [0.28, -2.80], [0.50, -2.98], [0.58, 0.92], [0.68, 1.16], [0.86, 0.78], [1.0, 0.0]]), weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.30, 0.26], [0.52, 0.10], [0.60, 0.34], [1.0, 0.08]]), weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.28, 0.68], [0.50, 0.48], [0.58, 0.08], [0.80, 0.20], [1.0, 0.25]]), weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.28, -2.55], [0.50, -2.76], [0.58, 0.80], [0.68, 0.98], [0.86, 0.52], [1.0, 0.0]]), weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.22, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.28, 0.58], [0.50, 0.44], [0.58, 0.10], [0.80, 0.30], [1.0, 0.25]]), weight)
			_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.30, -0.28], [0.50, -0.34], [0.60, 0.36], [0.78, 0.20], [1.0, 0.0]]) * weight
			_upper_body.rotation.y += _keys(t, [[0.0, 0.0], [0.30, -0.20], [0.58, 0.10], [0.80, 0.06], [1.0, 0.0]]) * weight
			_head.rotation.x += _keys(t, [[0.0, 0.0], [0.32, 0.22], [0.58, -0.16], [0.80, -0.08], [1.0, 0.0]]) * weight
			_body.position.z += _keys(t, [[0.0, 0.0], [0.30, 0.04], [0.58, -0.14], [0.80, -0.10], [1.0, 0.0]]) * weight
		"bow":
			# Starfall: a wide braced stance, arching back to draw the sky, then
			# throwing the whole body forward as the arrows loose.
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.10], [0.56, 0.26], [0.78, 0.18], [1.0, 0.0]]), weight)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.34, 0.08], [0.56, -0.30], [0.78, -0.22], [1.0, 0.0]]), weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.22], [0.56, -0.44], [0.78, -0.32], [1.0, 0.0]]), weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.24], [0.56, -0.36], [0.78, -0.28], [1.0, 0.0]]), weight)
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.16, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.18, weight)
			_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.34, -0.20], [0.54, -0.24], [0.62, 0.16], [0.82, 0.08], [1.0, 0.0]]) * weight
			_upper_body.rotation.y += _keys(t, [[0.0, 0.0], [0.34, 0.28], [0.58, 0.34], [0.78, 0.16], [1.0, 0.0]]) * weight
			_head.rotation.x += _keys(t, [[0.0, 0.0], [0.34, -0.18], [0.56, 0.10], [1.0, 0.0]]) * weight
			_head.rotation.y += _keys(t, [[0.0, 0.0], [0.34, -0.22], [0.60, -0.12], [1.0, 0.0]]) * weight
			_body.position.z += _keys(t, [[0.0, 0.0], [0.34, 0.03], [0.58, -0.10], [0.82, -0.06], [1.0, 0.0]]) * weight
		"staff":
			# Arcane Cataclysm: the staff is raised overhead, the free hand opens
			# to the sky, then both come down together with the impact.
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.16, weight)
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.10], [0.56, 0.20], [0.78, 0.12], [1.0, 0.0]]), weight)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, _keys(t, [[0.0, 0.0], [0.34, 0.08], [0.56, -0.22], [0.78, -0.14], [1.0, 0.0]]), weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.20], [0.56, -0.42], [0.78, -0.28], [1.0, 0.0]]), weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.22], [0.56, -0.36], [0.78, -0.26], [1.0, 0.0]]), weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.2], [0.30, -2.72], [0.52, -2.92], [0.60, 0.86], [0.72, 1.12], [0.88, 0.62], [1.0, 0.0]]), weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.32, 0.18], [0.54, 0.06], [0.62, 0.26], [1.0, 0.08]]), weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.32, 0.72], [0.52, 0.56], [0.60, 0.10], [0.84, 0.30], [1.0, 0.25]]), weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.28, -2.42], [0.48, -2.68], [0.58, 0.74], [0.70, 0.96], [0.88, 0.44], [1.0, 0.0]]), weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.10], [0.30, -0.72], [0.50, -0.62], [0.60, -0.20], [1.0, -0.10]]), weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.30, 0.30], [0.50, 0.18], [0.60, 0.42], [0.84, 0.70], [1.0, 0.25]]), weight)
			_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.34, -0.30], [0.52, -0.36], [0.62, 0.32], [0.80, 0.16], [1.0, 0.0]]) * weight
			_head.rotation.x += _keys(t, [[0.0, 0.0], [0.34, -0.22], [0.60, 0.20], [0.82, 0.06], [1.0, 0.0]]) * weight
			_body.position.z += _keys(t, [[0.0, 0.0], [0.34, 0.05], [0.60, -0.12], [0.82, -0.08], [1.0, 0.0]]) * weight
		"dagger":
			# Thousand Shadows: drop into a deep coiled crouch, cross-guard, then
			# burst through a blur of alternating slashes and a low finisher.
			var flurry_t := clampf((t - 0.12) / 0.72, 0.0, 1.0)
			var slash_wave := sin(flurry_t * PI * 6.0) * smoothstep(0.0, 0.12, flurry_t) * (1.0 - smoothstep(0.82, 1.0, flurry_t))
			var thrust := 0.35 + 0.85 * absf(slash_wave)
			_left_hip.rotation.x = lerpf(_left_hip.rotation.x, 0.34, weight)
			_right_hip.rotation.x = lerpf(_right_hip.rotation.x, -0.30, weight)
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.20, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.22, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, -0.58, weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, -0.46, weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, thrust, weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, slash_wave * 0.65, weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.16, 1.45], [0.28, 0.55], [0.90, 0.65], [1.0, 0.25]]), weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, 0.52, weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.50, weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, 1.22, weight)
			_upper_body.rotation.y += slash_wave * 0.42 * weight
			_upper_body.rotation.x += (0.16 + 0.08 * absf(slash_wave)) * weight
			_head.rotation.y += -slash_wave * 0.30 * weight
			_body.position.z += _keys(t, [[0.0, 0.0], [0.14, 0.04], [0.30, -0.16], [0.78, -0.10], [0.92, -0.18], [1.0, 0.0]]) * weight
		"kitsune":
			# Nine-Tail Requiem: arms spread like wings with the relic overhead,
			# then sweep down and forward to loose the nine tails.
			_left_hip.rotation.z = lerpf(_left_hip.rotation.z, -0.14, weight)
			_right_hip.rotation.z = lerpf(_right_hip.rotation.z, 0.14, weight)
			_left_knee.rotation.x = lerpf(_left_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.24], [0.56, -0.30], [0.80, -0.14], [1.0, 0.0]]), weight)
			_right_knee.rotation.x = lerpf(_right_knee.rotation.x, _keys(t, [[0.0, 0.0], [0.34, -0.24], [0.56, -0.30], [0.80, -0.14], [1.0, 0.0]]), weight)
			_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, _keys(t, [[0.0, 0.0], [0.30, -2.34], [0.50, -2.58], [0.60, 0.62], [0.74, 0.92], [0.88, 0.36], [1.0, 0.0]]), weight)
			_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, _keys(t, [[0.0, -0.2], [0.30, -2.34], [0.50, -2.58], [0.60, 0.62], [0.74, 0.92], [0.88, 0.36], [1.0, 0.0]]), weight)
			_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, _keys(t, [[0.0, -0.08], [0.30, -0.95], [0.52, -0.80], [0.62, -0.34], [1.0, -0.08]]), weight)
			_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, _keys(t, [[0.0, 0.08], [0.30, 0.95], [0.52, 0.80], [0.62, 0.34], [1.0, 0.08]]), weight)
			_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.30, 0.22], [0.54, 0.16], [0.64, 0.36], [1.0, 0.25]]), weight)
			_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, _keys(t, [[0.0, 0.25], [0.30, 0.22], [0.54, 0.16], [0.64, 0.36], [1.0, 0.25]]), weight)
			_upper_body.rotation.x += _keys(t, [[0.0, 0.0], [0.34, -0.22], [0.50, -0.26], [0.60, 0.24], [0.82, 0.10], [1.0, 0.0]]) * weight
			_upper_body.rotation.z += sin(t * PI) * 0.06 * weight
			_head.rotation.x += _keys(t, [[0.0, 0.0], [0.34, -0.18], [0.58, 0.14], [1.0, 0.0]]) * weight
			_head.rotation.z += sin(t * PI) * 0.10 * weight
			_body.position.z += _keys(t, [[0.0, 0.0], [0.34, 0.05], [0.58, -0.14], [0.82, -0.06], [1.0, 0.0]]) * weight

func _pose_sword(t: float, weight: float) -> void:
	var combo := _combo_index % 3
	var rx := 0.0
	var rz := 0.0
	var elbow := 0.0
	var torso_yaw := 0.0
	var lean := 0.0
	var roll := 0.0
	var left_rx := 0.0
	var left_rz := -0.42
	var left_elbow := 0.7
	match combo:
		1:
			# Backhand cut: coil low over the lead side, then rip the blade up
			# and across to the opposite quarter.
			rx = _keys(t, [[0.0, -0.2], [0.22, 0.95], [0.40, -0.15], [0.58, -0.75], [0.82, 0.1], [1.0, 0.0]])
			rz = _keys(t, [[0.0, 0.08], [0.22, -0.85], [0.42, -0.25], [0.58, 1.05], [0.82, 0.35], [1.0, 0.08]])
			elbow = _keys(t, [[0.0, 0.25], [0.22, 1.05], [0.44, 0.18], [0.66, 0.45], [1.0, 0.25]])
			torso_yaw = _keys(t, [[0.0, 0.0], [0.22, 0.58], [0.44, -0.55], [0.7, -0.28], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.22, -0.06], [0.44, 0.22], [0.7, 0.1], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.22, -0.10], [0.44, 0.12], [0.7, 0.04], [1.0, 0.0]])
			left_rx = _keys(t, [[0.0, 0.0], [0.22, 0.35], [0.44, 0.85], [0.72, 0.25], [1.0, 0.0]])
			left_rz = -0.55
			left_elbow = 0.95
		2:
			# Overhead finisher: both hands hoist the blade high, then cleave
			# down through the target while the body drops into the blow.
			rx = _keys(t, [[0.0, -0.2], [0.20, -2.55], [0.40, -2.85], [0.58, 0.95], [0.76, 1.30], [1.0, 0.0]])
			rz = _keys(t, [[0.0, 0.08], [0.20, 0.30], [0.42, 0.12], [0.60, -0.22], [0.8, 0.08], [1.0, 0.08]])
			elbow = _keys(t, [[0.0, 0.25], [0.2, 0.72], [0.42, 0.55], [0.58, 0.10], [0.82, 0.28], [1.0, 0.25]])
			torso_yaw = _keys(t, [[0.0, 0.0], [0.22, -0.18], [0.44, 0.10], [0.62, 0.42], [0.84, 0.18], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.22, -0.18], [0.42, -0.24], [0.6, 0.36], [0.82, 0.1], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.22, 0.06], [0.42, 0.02], [0.58, -0.10], [0.82, -0.02], [1.0, 0.0]])
			# The off-hand joins the overhead grip and drives down with the main.
			left_rx = _keys(t, [[0.0, 0.0], [0.2, -2.35], [0.4, -2.6], [0.58, 0.78], [0.8, 0.45], [1.0, 0.0]])
			left_rz = -0.18
			left_elbow = _keys(t, [[0.0, 0.25], [0.2, 0.55], [0.42, 0.5], [0.6, 0.12], [1.0, 0.25]])
		_:
			# Opener: a clean horizontal cut sweeping from the right shoulder
			# across the front.
			rx = _keys(t, [[0.0, -0.2], [0.24, -2.4], [0.42, 0.95], [0.58, 1.28], [0.8, 0.35], [1.0, 0.0]])
			rz = _keys(t, [[0.0, 0.08], [0.24, 1.02], [0.44, -0.32], [0.66, -0.56], [1.0, 0.08]])
			elbow = _keys(t, [[0.0, 0.25], [0.24, 0.85], [0.44, 0.1], [0.68, 0.24], [1.0, 0.25]])
			torso_yaw = _keys(t, [[0.0, 0.0], [0.24, -0.62], [0.45, 0.55], [0.7, 0.34], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.24, -0.1], [0.45, 0.2], [0.7, 0.1], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.24, 0.08], [0.45, -0.08], [0.7, -0.03], [1.0, 0.0]])
			left_rx = _keys(t, [[0.0, 0.0], [0.24, 0.75], [0.45, -0.25], [1.0, 0.0]])
			left_rz = -0.42
			left_elbow = 0.7

	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, rx, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, rz, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, elbow, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, left_rx, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, left_rz, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, left_elbow, weight)
	_upper_body.rotation.y += torso_yaw * weight
	_upper_body.rotation.x += lean * weight
	_upper_body.rotation.z += roll * weight
	_head.rotation.y += torso_yaw * -0.35 * weight
	_head.rotation.x -= lean * 0.35 * weight

func _pose_bow(t: float, weight: float) -> void:
	var combo := _combo_index % 3
	# The bow arm stays locked on the target in every shot; the draw hand, torso
	# twist and hold length change per combo so the chain reads as aimed shots
	# rather than one animation replayed.
	var aim := _keys(t, [[0.0, 0.0], [0.20, 1.40], [0.64, 1.46], [0.80, 0.55], [1.0, 0.0]])
	var left_elbow := _keys(t, [[0.0, 0.25], [0.20, 0.05], [0.76, 0.08], [1.0, 0.25]])
	var draw := 0.0
	var draw_elbow := 0.0
	var torso_yaw := 0.0
	var roll := 0.0
	match combo:
		2:
			# Finisher: a long, heavy draw that leans the whole body into the
			# loosing of a piercing shot.
			draw = _keys(t, [[0.0, 0.0], [0.20, 0.85], [0.42, 1.30], [0.54, 1.35], [0.60, 0.70], [0.72, 0.95], [1.0, 0.0]])
			draw_elbow = _keys(t, [[0.0, 0.25], [0.20, 1.35], [0.44, 1.85], [0.56, 1.9], [0.62, 0.12], [0.78, 0.7], [1.0, 0.25]])
			torso_yaw = _keys(t, [[0.0, 0.0], [0.2, 0.34], [0.58, 0.44], [0.72, 0.15], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.2, 0.12], [0.58, 0.18], [0.78, 0.05], [1.0, 0.0]])
		1:
			# Quick snapped shot from a closed stance.
			draw = _keys(t, [[0.0, 0.0], [0.18, 0.9], [0.44, 1.15], [0.56, 0.6], [0.7, 0.85], [1.0, 0.0]])
			draw_elbow = _keys(t, [[0.0, 0.25], [0.2, 1.42], [0.48, 1.72], [0.6, 0.14], [0.78, 0.62], [1.0, 0.25]])
			torso_yaw = _keys(t, [[0.0, 0.0], [0.2, 0.44], [0.56, 0.5], [0.78, 0.14], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.2, -0.06], [0.56, -0.08], [0.8, 0.0], [1.0, 0.0]])
		_:
			# Opener: a brisk draw and loose.
			draw = _keys(t, [[0.0, 0.0], [0.24, 1.05], [0.5, 1.2], [0.6, 0.65], [0.74, 0.9], [1.0, 0.0]])
			draw_elbow = _keys(t, [[0.0, 0.25], [0.25, 1.5], [0.52, 1.75], [0.6, 0.15], [0.78, 0.6], [1.0, 0.25]])
			torso_yaw = _keys(t, [[0.0, 0.0], [0.25, 0.32], [0.6, 0.38], [0.8, 0.1], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.3, -0.04], [0.62, -0.05], [0.82, 0.0], [1.0, 0.0]])

	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, aim, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.16, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, left_elbow, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, draw, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.55, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, draw_elbow, weight)
	_upper_body.rotation.y += torso_yaw * weight
	_upper_body.rotation.z += roll * weight
	_head.rotation.y += torso_yaw * -0.4 * weight
	_head.rotation.x += 0.05 * weight

func _pose_staff(t: float, weight: float) -> void:
	if _combo_index % 2 == 1:
		# Finisher: both hands hoist the staff overhead and bring the crystal
		# crashing down as the rune detonates beneath the target.
		var right_rx := _keys(t, [[0.0, -0.2], [0.26, -2.7], [0.48, -2.95], [0.60, 1.18], [0.78, 1.42], [1.0, 0.0]])
		var right_rz := _keys(t, [[0.0, 0.08], [0.26, 0.20], [0.5, 0.10], [0.62, -0.10], [0.8, 0.08], [1.0, 0.08]])
		var right_elbow := _keys(t, [[0.0, 0.25], [0.28, 0.7], [0.5, 0.55], [0.62, 0.08], [0.82, 0.28], [1.0, 0.25]])
		var left_rx := _keys(t, [[0.0, 0.0], [0.26, -2.35], [0.48, -2.6], [0.60, 0.88], [0.8, 0.5], [1.0, 0.0]])
		var left_elbow := _keys(t, [[0.0, 0.25], [0.28, 0.85], [0.5, 0.65], [0.62, 0.14], [0.82, 0.4], [1.0, 0.25]])
		var lean := _keys(t, [[0.0, 0.0], [0.28, -0.24], [0.5, -0.28], [0.62, 0.34], [0.82, 0.1], [1.0, 0.0]])
		var twist := _keys(t, [[0.0, 0.0], [0.3, -0.16], [0.62, 0.18], [0.82, 0.06], [1.0, 0.0]])
		_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, right_rx, weight)
		_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, right_rz, weight)
		_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, right_elbow, weight)
		_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, left_rx, weight)
		_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.18, weight)
		_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, left_elbow, weight)
		_upper_body.rotation.x += lean * weight
		_upper_body.rotation.y += twist * weight
		_head.rotation.x -= lean * 0.25 * weight
		return

	# Opener: a sweeping channel, the staff cutting a wide horizontal arc while
	# the free hand paints a sigil and then thrusts it forward.
	var sweep_rx := _keys(t, [[0.0, -0.2], [0.28, -1.15], [0.5, -1.3], [0.62, 0.38], [0.78, 0.78], [1.0, 0.0]])
	var sweep_rz := _keys(t, [[0.0, 0.08], [0.28, 0.82], [0.52, 0.92], [0.64, -0.52], [0.8, -0.28], [1.0, 0.08]])
	var sweep_elbow := _keys(t, [[0.0, 0.25], [0.3, 0.98], [0.54, 0.74], [0.64, 0.12], [0.82, 0.34], [1.0, 0.25]])
	var cast_rx := _keys(t, [[0.0, 0.0], [0.28, 1.25], [0.52, 1.52], [0.64, 1.28], [0.82, 0.55], [1.0, 0.0]])
	var cast_elbow := _keys(t, [[0.0, 0.25], [0.3, 0.95], [0.52, 0.38], [0.66, 0.55], [1.0, 0.25]])
	var sweep_lean := _keys(t, [[0.0, 0.0], [0.3, -0.12], [0.52, -0.15], [0.64, 0.22], [1.0, 0.0]])
	var sweep_twist := _keys(t, [[0.0, 0.0], [0.3, 0.30], [0.52, 0.34], [0.66, -0.26], [1.0, 0.0]])

	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, sweep_rx, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, sweep_rz, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, sweep_elbow, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, cast_rx, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, -0.22, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, cast_elbow, weight)
	_upper_body.rotation.x += sweep_lean * weight
	_upper_body.rotation.y += sweep_twist * weight
	_head.rotation.y -= sweep_twist * 0.25 * weight

func _pose_dagger(t: float, weight: float) -> void:
	var combo := _combo_index % 4
	var thrust := 0.0
	var elbow := 0.0
	var twist := 0.0
	var roll := 0.0
	var lean := 0.0
	var left_rx := 0.0
	var left_rz := -0.35
	var left_elbow := 0.85
	match combo:
		1:
			# Rising slash: plunge the blade low, then rip upward as the body
			# uncoils and the off-hand balances the turn.
			thrust = _keys(t, [[0.0, 0.0], [0.14, -0.35], [0.26, 1.25], [0.42, 0.85], [0.6, 1.45], [0.78, 0.5], [1.0, 0.0]])
			elbow = _keys(t, [[0.0, 0.25], [0.16, 0.75], [0.26, 0.22], [0.44, 0.95], [0.6, 0.12], [0.78, 0.7], [1.0, 0.25]])
			twist = _keys(t, [[0.0, 0.0], [0.18, -0.30], [0.34, 0.32], [0.58, -0.28], [0.8, 0.08], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.2, 0.12], [0.36, -0.14], [0.6, 0.1], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.2, 0.08], [0.36, -0.10], [0.62, -0.04], [1.0, 0.0]])
			left_rx = _keys(t, [[0.0, 0.0], [0.2, 0.5], [0.34, -0.3], [0.6, 0.35], [1.0, 0.0]])
		2:
			# Wide backhand: the blade whips from one side of the body to the
			# other while the shoulders counter-rotate.
			thrust = _keys(t, [[0.0, 0.0], [0.14, 0.85], [0.24, 0.55], [0.42, 1.25], [0.56, 0.65], [0.74, 1.3], [0.86, 0.45], [1.0, 0.0]])
			elbow = _keys(t, [[0.0, 0.25], [0.14, 1.15], [0.26, 0.35], [0.42, 1.05], [0.58, 0.25], [0.76, 0.9], [1.0, 0.25]])
			twist = _keys(t, [[0.0, 0.0], [0.2, 0.55], [0.4, -0.48], [0.58, 0.42], [0.82, -0.12], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.2, -0.16], [0.42, 0.16], [0.6, -0.12], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.22, 0.08], [0.44, 0.12], [0.8, 0.04], [1.0, 0.0]])
			left_rx = _keys(t, [[0.0, 0.0], [0.22, -0.2], [0.42, 0.6], [0.6, -0.15], [1.0, 0.0]])
			left_elbow = 1.0
		3:
			# Finisher: both arms drive forward in a double lunge, then the
			# knife hand rips back across for a parting cut.
			thrust = _keys(t, [[0.0, 0.0], [0.12, 0.6], [0.22, 1.5], [0.36, 0.75], [0.58, 1.56], [0.7, 0.7], [0.82, 1.4], [1.0, 0.0]])
			elbow = _keys(t, [[0.0, 0.25], [0.12, 0.9], [0.22, 0.05], [0.38, 0.85], [0.58, 0.04], [0.72, 0.8], [0.82, 0.08], [1.0, 0.25]])
			twist = _keys(t, [[0.0, 0.0], [0.22, 0.4], [0.4, 0.08], [0.58, 0.48], [0.7, 0.1], [0.84, 0.36], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.24, -0.08], [0.42, 0.06], [0.6, -0.08], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.22, 0.16], [0.42, 0.10], [0.6, 0.18], [0.82, 0.06], [1.0, 0.0]])
			left_rx = _keys(t, [[0.0, 0.0], [0.14, 0.5], [0.24, 1.42], [0.4, 0.6], [0.58, 1.48], [0.74, 0.5], [1.0, 0.0]])
			left_rz = -0.30
			left_elbow = _keys(t, [[0.0, 0.85], [0.14, 1.1], [0.24, 0.1], [0.4, 0.8], [0.58, 0.06], [0.76, 0.7], [1.0, 0.85]])
		_:
			# Opener: two quick reverse-grip stabs.
			thrust = _keys(t, [[0.0, 0.0], [0.14, 0.52], [0.24, 1.4], [0.34, 0.58], [0.47, 0.48], [0.58, 1.48], [0.72, 0.6], [1.0, 0.0]])
			elbow = _keys(t, [[0.0, 0.25], [0.14, 0.95], [0.24, 0.06], [0.36, 0.85], [0.56, 0.05], [0.74, 0.6], [1.0, 0.25]])
			twist = _keys(t, [[0.0, 0.0], [0.24, 0.28], [0.34, 0.12], [0.58, 0.34], [0.8, 0.1], [1.0, 0.0]])
			roll = _keys(t, [[0.0, 0.0], [0.24, -0.06], [0.58, -0.10], [0.82, 0.0], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.24, 0.1], [0.58, 0.12], [0.82, 0.04], [1.0, 0.0]])

	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, thrust, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, 0.04, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, elbow, weight)
	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, left_rx, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, left_rz, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, left_elbow, weight)
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.z += roll * weight
	_upper_body.rotation.x += lean * weight
	_head.rotation.y += twist * -0.4 * weight

func _pose_kitsune(t: float, weight: float) -> void:
	var combo := _combo_index % 3
	var reach := 0.0
	var left_elbow := 0.0
	var support := 0.0
	var support_elbow := 0.0
	var twist := 0.0
	var lean := 0.0
	var left_rz := -0.2
	var right_rz := 0.42
	match combo:
		1:
			# A sweeping foxfire arc: both hands rake across the front as the
			# spirit bolt curls out wide.
			reach = _keys(t, [[0.0, 0.0], [0.18, 0.6], [0.34, 1.45], [0.62, 1.35], [0.82, 0.55], [1.0, 0.0]])
			left_elbow = _keys(t, [[0.0, 0.25], [0.24, 0.55], [0.5, 0.25], [1.0, 0.25]])
			support = _keys(t, [[0.0, 0.0], [0.2, 0.8], [0.44, 1.38], [0.7, 1.18], [1.0, 0.0]])
			support_elbow = _keys(t, [[0.0, 0.25], [0.3, 0.9], [0.55, 0.55], [1.0, 0.25]])
			twist = _keys(t, [[0.0, 0.0], [0.24, 0.42], [0.44, -0.42], [0.76, -0.16], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.26, 0.10], [0.48, -0.08], [0.8, 0.0], [1.0, 0.0]])
			left_rz = -0.5
			right_rz = 0.5
		2:
			# Finisher: the fox leaps into the cast, both claws thrown forward as
			# the foxfire ring bursts.
			reach = _keys(t, [[0.0, 0.0], [0.16, -0.45], [0.32, 1.55], [0.6, 1.5], [0.82, 0.6], [1.0, 0.0]])
			left_elbow = _keys(t, [[0.0, 0.25], [0.22, 0.95], [0.4, 0.12], [0.66, 0.18], [1.0, 0.25]])
			support = _keys(t, [[0.0, 0.0], [0.16, -0.35], [0.32, 1.45], [0.6, 1.4], [0.82, 0.55], [1.0, 0.0]])
			support_elbow = _keys(t, [[0.0, 0.25], [0.22, 0.85], [0.38, 0.1], [0.66, 0.16], [1.0, 0.25]])
			twist = _keys(t, [[0.0, 0.0], [0.2, -0.14], [0.42, 0.10], [0.7, 0.04], [1.0, 0.0]])
			lean = _keys(t, [[0.0, 0.0], [0.22, -0.22], [0.42, 0.24], [0.72, 0.12], [1.0, 0.0]])
			left_rz = -0.32
			right_rz = 0.32
		_:
			# Opener: a clawing reach with the relic hand while the free hand
			# traces the foxfire.
			reach = _keys(t, [[0.0, 0.0], [0.22, 1.1], [0.36, 1.55], [0.7, 1.4], [1.0, 0.0]])
			left_elbow = _keys(t, [[0.0, 0.25], [0.3, 0.18], [0.62, 0.12], [1.0, 0.25]])
			support = _keys(t, [[0.0, 0.0], [0.26, 1.05], [0.5, 1.22], [0.75, 0.8], [1.0, 0.0]])
			support_elbow = 1.25
			twist = _keys(t, [[0.0, 0.0], [0.3, -0.26], [0.7, -0.2], [1.0, 0.0]])

	_left_shoulder.rotation.x = lerpf(_left_shoulder.rotation.x, reach, weight)
	_left_shoulder.rotation.z = lerpf(_left_shoulder.rotation.z, left_rz, weight)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, left_elbow, weight)
	_right_shoulder.rotation.x = lerpf(_right_shoulder.rotation.x, support, weight)
	_right_shoulder.rotation.z = lerpf(_right_shoulder.rotation.z, right_rz, weight)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, support_elbow, weight)
	_upper_body.rotation.y += twist * weight
	_upper_body.rotation.x += lean * weight
	_head.rotation.y += -twist * 0.85 * weight

func _keys(t: float, keys: Array) -> float:
	if keys.is_empty():
		return 0.0
	if t <= float(keys[0][0]):
		return float(keys[0][1])
	for i in range(1, keys.size()):
		var previous: Array = keys[i - 1]
		var current: Array = keys[i]
		if t <= float(current[0]):
			var span := maxf(float(current[0]) - float(previous[0]), 0.0001)
			var local := clampf((t - float(previous[0])) / span, 0.0, 1.0)
			local = local * local * (3.0 - 2.0 * local)
			return lerpf(float(previous[1]), float(current[1]), local)
	return float(keys[keys.size() - 1][1])

func set_movement_locked(locked: bool) -> void:
	movement_locked = locked
	if locked:
		velocity.x = 0.0
		velocity.z = 0.0

func set_torch(on: bool) -> void:
	_torch_on = on
	_torch_rig.visible = on

func is_torch_on() -> bool:
	return _torch_on

func return_to_spawn() -> void:
	var manager := get_tree().get_first_node_in_group("dungeon_manager")
	if manager != null and bool(manager.call("is_inside_dungeon")):
		allow_fall_rescue = true
		manager.call("exit_dungeon")
	global_position = _spawn_position
	rotation.y = _spawn_rotation
	velocity = Vector3.ZERO
