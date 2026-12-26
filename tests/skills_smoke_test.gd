extends Node

## Skills smoke test: validates the 54-skill library (entries, order, icons,
## metadata) and then casts every skill through the real player scene against
## practice dummies, letting timers, tweens, hazards and poses play out under
## physics so every new effect handler is exercised end to end.

const HERO_SCENE := preload("res://scenes/player/tiny_human.tscn")
const SKILL_LIBRARY := preload("res://scenes/hud/skill_library.gd")

const KNOWN_POSES := [
	"dash", "guard", "mend", "focus", "recall", "slash", "shot", "volley",
	"slam", "flurry", "spirit", "ultimate",
	"bash", "thrust", "crescent", "shot_low", "dive", "nova", "wall", "storm",
	"mist", "rend", "execute", "ward", "lantern", "hex", "whirl",
]
const NEW_SKILLS := [
	"rampart_bash", "skewer_lunge", "sunforged_crescent",
	"hamstring_shot", "ricochet_shot", "hawks_dive",
	"rime_nova", "cinder_wall", "chain_tempest",
	"venom_mist", "eviscerate", "coup_de_grace",
	"fox_ward", "soul_lantern", "kitsune_hex",
]

## Effects whose damage, slow or poison must visibly land during the run.
const EXPECT_HIT := [
	"strike", "shockwave", "whirlwind", "dash_strike", "shadow_dash", "line",
	"lightning", "arcane", "poison", "orbs",
	"bash", "pierce_line", "crescent_fan", "ricochet", "dive_shot", "frost_nova",
	"flame_wall", "chain_bolt", "poison_cloud", "rend_combo", "execute", "hex",
	"ult_verdict", "ult_starfall", "ult_cataclysm", "ult_shadows", "ult_ninetails",
]

## Effects that restore, shield or reposition: no hostile needs to be struck.
const EXPECT_SUPPORT := [
	"heal", "mana", "recall", "guard", "fox_guard", "lantern", "clone",
	"snare_shot", "wisps", "dash", "fox_dash",
]

## Ranged effects whose projectile / delayed impact is not simulated by the
## practice dummy stage; they only need to cast and animate cleanly.
const PROJECTILE_EFFECTS := [
	"projectile", "volley", "rain", "multishot", "piercing", "explosive",
	"fireball", "ice_lance", "wave", "fan", "foxfire_bolt", "snare_shot",
	"hawks_dive", "dive_shot",
]

class Dummy extends Node3D:
	var max_health := 1000.0
	var health := 1000.0
	var damage_taken := 0.0
	var hits := 0
	var slows := 0
	var poisons := 0

	func take_damage(amount: float, _hit_pos: Variant = null) -> void:
		damage_taken += amount
		health = maxf(0.0, health - amount)
		hits += 1

	func apply_slow(_factor: float, _duration: float) -> void:
		slows += 1

	func apply_poison(_dps: float, _duration: float, _source: Variant = null) -> void:
		poisons += 1

	func is_defeated() -> bool:
		return health <= 0.0

var _fails := 0
var _skills_tested := 0
var _poses_tested := {}
var _hero: Node3D
var _dummies: Array[Dummy] = []

func _ready() -> void:
	_run()

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: ", msg)

func _run() -> void:
	var skills: Dictionary = SKILL_LIBRARY.SKILLS
	if skills.size() != 54:
		_fail("expected 54 skills, got %d" % skills.size())
	var order: Array = SKILL_LIBRARY.ORDER
	if order.size() != skills.size():
		_fail("ORDER has %d entries for %d skills" % [order.size(), skills.size()])
	var ordered := {}
	for id in order:
		if ordered.has(id):
			_fail("ORDER repeats %s" % str(id))
		ordered[id] = true
		if not skills.has(id):
			_fail("ORDER references unknown skill %s" % str(id))
	for id in skills.keys():
		if not ordered.has(id):
			_fail("skill %s missing from ORDER" % str(id))
	var school_counts := {}
	var school_total := 0
	for school_id in SKILL_LIBRARY.SCHOOLS.keys():
		var list: Array = SKILL_LIBRARY.skills_in_school(String(school_id))
		school_counts[school_id] = list.size()
		school_total += list.size()
		if list.size() < 10:
			_fail("school %s only has %d skills" % [school_id, list.size()])
	if school_total != 54:
		_fail("school folders only list %d skills" % school_total)
	for id in skills.keys():
		var data: Dictionary = skills[id]
		for field in ["school", "name", "tag", "icon", "mana", "cooldown", "duration", "pose", "effect", "toast", "description"]:
			if not data.has(field):
				_fail("%s missing field %s" % [id, field])
		if not SKILL_LIBRARY.SKILL_ICONS.has(id):
			_fail("%s missing icon preload" % str(id))
		var icon: Variant = data.get("icon")
		if not (icon is Texture2D):
			_fail("%s icon is not a texture" % str(id))
		if data.has("color") and not (data.get("color") is Color):
			_fail("%s color is not a Color" % str(id))
		var pose := String(data.get("pose", ""))
		if not KNOWN_POSES.has(pose):
			_fail("%s uses unknown pose %s" % [id, pose])
		var school_of := String(data.get("school", ""))
		if school_of == "" or not SKILL_LIBRARY.SCHOOLS.has(school_of):
			_fail("%s has bad school %s" % [id, school_of])
	for id in NEW_SKILLS:
		if not skills.has(id):
			_fail("missing new skill %s" % id)
			continue
		var new_data: Dictionary = skills[id]
		if not (new_data.get("color") is Color):
			_fail("%s has no bespoke color" % id)
		if not (new_data.get("icon") is Texture2D):
			_fail("%s has no icon texture" % id)

	var stage := Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	_hero = HERO_SCENE.instantiate() as Node3D
	stage.add_child(_hero)
	_hero.global_position = Vector3.ZERO
	var spawn_points := [
		Vector3(0.0, 0.0, -2.5),
		Vector3(1.5, 0.0, -3.2),
		Vector3(-1.6, 0.0, -3.0),
		Vector3(0.5, 0.0, -3.9),
	]
	for i in spawn_points.size():
		var dummy := Dummy.new()
		dummy.name = "Dummy%d" % i
		dummy.add_to_group("training_dummy")
		stage.add_child(dummy)
		dummy.global_position = spawn_points[i]
		_dummies.append(dummy)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# Every pose archetype must animate at its midpoint without error.
	for pose in KNOWN_POSES:
		var probe: String = pose
		_hero.call("_apply_skill_pose", probe, 0.5)
		_hero.call("_apply_skill_pose", probe, 0.1)
		_hero.call("_apply_skill_pose", probe, 0.9)
		_poses_tested[pose] = true

	for id in order:
		var data: Dictionary = skills[id]
		var skill_id := String(id)
		await _test_skill(skill_id, data)

	# Skill library five-slot picker: any of the five slots can be targeted.
	var picker := SkillListPanel.new()
	add_child(picker)
	await get_tree().process_frame
	picker.set_assigned(["strike", "", "guard", "", ""])
	picker.open_for_slot(1)
	var picked_slots: Array = []
	picker.skill_chosen.connect(func(_skill_id: String, slot_index: int) -> void: picked_slots.append(slot_index))
	var picker_ok := true
	for slot_index in 5:
		picked_slots.clear()
		picker.call("_on_slot_button_pressed", slot_index)
		picker.call("_choose_skill", "strike")
		if picked_slots.size() != 1 or int(picked_slots[0]) != slot_index:
			picker_ok = false
		var clear_button := picker.get("_clear_button") as Button
		if clear_button == null or not clear_button.visible or not clear_button.text.contains("SLOT %d" % (slot_index + 1)):
			picker_ok = false
	if not picker_ok:
		_fail("five-slot skill picker did not route all five slots")
	picked_slots.clear()
	picker.open_browser("sword")
	picker.call("_on_slot_button_pressed", 4)
	picker.call("_choose_skill", "strike")
	if picked_slots.size() != 1 or int(picked_slots[0]) != 4:
		_fail("browser-opened skill library could not switch to slot 5")
	picker.queue_free()

	print("skills tested: ", _skills_tested, "  poses: ", _poses_tested.size(), "  school counts: ", school_counts)
	if _fails == 0:
		print("SKILLS SMOKE PASS")
	else:
		print("SKILLS SMOKE FAIL: %d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

func _reset_dummies() -> void:
	for i in _dummies.size():
		var d := _dummies[i]
		d.max_health = 1000.0
		d.health = 1000.0
		if i == 1:
			d.health = 180.0
		d.damage_taken = 0.0
		d.hits = 0
		d.slows = 0
		d.poisons = 0

func _test_skill(skill_id: String, data: Dictionary) -> void:
	var school_id := String(data.get("school", "sword"))
	if not bool(_hero.call("equip_weapon", school_id)):
		_fail("%s: could not equip %s" % [skill_id, school_id])
	_reset_dummies()
	# Drop lingering hazards, orbs and wisps from the previous skill so a field
	# left burning on the ground cannot poison the next skill's assertions.
	var hazards: Array = _hero.get("_hazards")
	hazards.clear()
	var orbs: Array = _hero.get("_orb_nodes")
	for orb in orbs:
		if is_instance_valid(orb):
			orb.queue_free()
	orbs.clear()
	_hero.set("_orb_root", null)
	_hero.set("_wisp_remaining", 0)
	var hero_parent := _hero.get_parent()
	if hero_parent != null:
		for child in hero_parent.get_children():
			if child != _hero and child.has_method("configure"):
				child.queue_free()
	await get_tree().physics_frame
	_hero.global_position = Vector3.ZERO
	_hero.rotation = Vector3.ZERO
	_hero.call("set_aim_point", Vector3(0.0, 0.0, -4.0))
	var started := bool(_hero.call("perform_skill", skill_id))
	if not started:
		_fail("%s: perform_skill returned false" % skill_id)
		return
	_skills_tested += 1
	var frames := 0
	while bool(_hero.call("is_skill_active")) and frames < 360:
		await get_tree().physics_frame
		frames += 1
	if frames >= 360:
		_fail("%s: skill never finished" % skill_id)
		_hero.call("_finish_skill")
	# Let delayed impacts, flying talismans, clouds and flame walls play out.
	for i in 150:
		await get_tree().physics_frame
	var effect := String(data.get("effect", ""))
	var hits := 0
	var slows := 0
	var poisons := 0
	for d in _dummies:
		hits += d.hits
		slows += d.slows
		poisons += d.poisons
	if EXPECT_HIT.has(effect) and hits == 0 and poisons == 0:
		_fail("%s (%s) landed no damage" % [skill_id, effect])
	if effect == "bash" and hits == 0 and slows == 0:
		_fail("%s (%s) applied no slow" % [skill_id, effect])
	if effect in ["pierce_line", "rend_combo", "venom_mist", "poison_cloud", "kitsune_hex", "hex"] and poisons == 0:
		_fail("%s (%s) applied no poison/bleed" % [skill_id, effect])
	if effect in ["heal", "mana", "recall", "guard", "fox_guard", "lantern", "clone"] and hits > 0:
		var detail := ""
		for d in _dummies:
			if d.hits > 0:
				detail += " dmg=%.1f hits=%d" % [d.damage_taken, d.hits]
		_fail("%s (%s) unexpectedly damaged a dummy:%s" % [skill_id, effect, detail])
	if not PROJECTILE_EFFECTS.has(effect) and not EXPECT_SUPPORT.has(effect) and not EXPECT_HIT.has(effect):
		_fail("%s uses unclassified effect %s" % [skill_id, effect])
	if bool(_hero.call("is_guarding")) and effect not in ["guard", "fox_guard"]:
		_fail("%s left the hero guarding" % skill_id)
