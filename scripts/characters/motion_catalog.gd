extends RefCounted
## Deterministic 400-entry procedural action catalogue.
## Eight biomechanical variants are generated for each authored movement family.
## External CMU mocap clips can be layered over these fallbacks as they are retargeted.
const VARIANTS_PER_FAMILY := 8
const FAMILIES := [
	"idle_breathing", "idle_alert", "idle_relaxed", "idle_guard", "idle_sword_low",
	"walk_forward", "walk_backward", "walk_left", "walk_right", "walk_diagonal",
	"walk_cautious", "walk_heavy", "walk_injured", "walk_snow", "walk_mud",
	"jog_forward", "jog_backward", "jog_left", "jog_right", "run_forward",
	"run_sprint", "run_heavy", "run_injured", "run_turn", "run_stop",
	"strafe_left", "strafe_right", "circle_left", "circle_right", "backpedal_guard",
	"start_walk", "stop_walk", "start_run", "stop_run", "sharp_turn",
	"jump_start", "jump_rising", "jump_apex", "jump_falling", "jump_land_soft",
	"jump_land_heavy", "fall_forward", "fall_backward", "fall_side", "roll_recovery",
	"dodge_forward", "dodge_back", "dodge_left", "dodge_right", "dodge_roll",
	"sword_draw", "sword_sheathe", "sword_guard", "sword_ready", "sword_slash_horizontal",
	"sword_slash_vertical", "sword_slash_diagonal", "sword_thrust", "sword_uppercut", "sword_spin",
	"sword_combo_one", "sword_combo_two", "sword_combo_three", "sword_heavy_charge", "sword_heavy_release",
	"sword_recoil", "sword_recover", "sword_parry", "sword_block", "sword_counter",
	"unarmed_guard", "unarmed_jab", "unarmed_cross", "unarmed_hook", "unarmed_kick",
	"martial_low_stance", "martial_high_stance", "martial_palm_strike", "martial_elbow", "martial_sweep",
	"staff_guard", "staff_thrust", "staff_sweep", "staff_spin", "spear_guard",
	"spear_thrust", "spear_sweep", "spear_recover", "bow_draw", "bow_release",
	"hit_light_front", "hit_heavy_front", "hit_left", "hit_right", "hit_back",
	"stagger_short", "stagger_long", "knockdown_front", "knockdown_back", "get_up",
	"cultivate_stand", "cultivate_seated", "cultivate_kneel", "cultivate_breath", "cultivate_cycle",
	"qi_gather_hands", "qi_gather_body", "qi_orbit", "qi_release", "qi_overload",
	"meditate", "meditate_deep", "meditate_awaken", "breakthrough", "ascension",
	"energy_push", "energy_pull", "energy_shield", "energy_burst", "energy_channel",
	"inspect_ground", "pick_up", "collect_herb", "mine_pickaxe", "chop_wood",
	"build_hammer", "craft_table", "open_chest", "interact_talk", "interact_trade",
	"climb_start", "climb_up", "climb_down", "vault_low", "vault_high",
	"swim_idle", "swim_forward", "swim_fast", "wade", "tread_water",
	"sit_down", "sit_idle", "stand_up", "kneel_down", "kneel_idle",
	"wave", "point", "beckon", "shrug", "celebrate",
	"taunt", "laugh", "bow_respect", "salute", "look_around",
	"horse_mount", "horse_dismount", "ride_idle", "ride_walk", "ride_gallop",
	"fly_takeoff", "fly_hover", "fly_forward", "fly_turn", "fly_land",
	"beast_idle", "beast_walk", "beast_run", "beast_attack", "beast_rear",
	"creature_bite", "creature_claw", "creature_pounce", "creature_roar", "creature_death",
	"two_hand_guard", "two_hand_swing", "two_hand_overhead", "two_hand_thrust", "two_hand_recover",
	"dual_wield_guard", "dual_wield_slash", "dual_wield_combo", "dagger_stab", "dagger_evade",
	"greatsword_guard", "greatsword_charge", "greatsword_slam", "greatsword_sweep", "greatsword_recover",
	"staff_cast", "spell_cast_short", "spell_cast_long", "spell_channel", "spell_finish",
	"element_fire", "element_water", "element_wind", "element_earth", "element_lightning",
	"element_ice", "element_light", "element_shadow", "element_wood", "element_metal",
	"qi_sword_form_one", "qi_sword_form_two", "qi_sword_form_three", "qi_sword_form_four", "qi_sword_form_five",
	"qi_palm_form_one", "qi_palm_form_two", "qi_palm_form_three", "qi_kick_form_one", "qi_kick_form_two",
	"breath_in", "breath_out", "focus", "tremble_power", "aura_surge",
	"land_balance", "foot_adjust", "weight_shift", "turn_in_place", "pivot",
	"combat_idle", "combat_advance", "combat_retreat", "combat_circle", "combat_feint",
	"combat_evade", "combat_duck", "combat_lean", "combat_bait", "combat_finish"
]

static func motion_count() -> int:
	return FAMILIES.size() * VARIANTS_PER_FAMILY

static func motion_names() -> PackedStringArray:
	var result := PackedStringArray()
	for family in FAMILIES:
		for variant in range(VARIANTS_PER_FAMILY):
			result.append("%s_%02d" % [family, variant + 1])
	return result

static func has_motion(motion_name: String) -> bool:
	return get_profile(motion_name).size() > 0

static func get_profile(motion_name: String) -> Dictionary:
	var suffix := motion_name.rfind("_")
	if suffix < 0:
		return {}
	var family := motion_name.substr(0, suffix)
	var variant := motion_name.substr(suffix + 1).to_int()
	if not FAMILIES.has(family) or variant < 1 or variant > VARIANTS_PER_FAMILY:
		return {}
	var seed_value := FAMILIES.find(family) * VARIANTS_PER_FAMILY + variant
	return {
		"family": family,
		"variant": variant - 1,
		"seed": seed_value,
		"amplitude": 0.82 + float((seed_value * 17) % 37) / 100.0,
		"tempo": 0.88 + float((seed_value * 13) % 29) / 100.0,
		"phase": float((seed_value * 23) % 100) / 100.0 * TAU,
		"duration": 0.42 + float((seed_value * 19) % 90) / 100.0,
		"loop": family.begins_with("idle") or family.begins_with("walk") or family.begins_with("run") or family.begins_with("cultivate") or family.begins_with("meditate") or family.begins_with("qi_gather") or family.begins_with("combat_idle")
	}
