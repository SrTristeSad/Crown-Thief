extends RefCounted
class_name FactionCatalog
## Canonical faction and roster catalog.
##
## This is the docs-facing source of truth for the Eight. Runtime systems
## should consume this through FactionDB, while menus/codex screens may read
## the presentation fields here directly. Old prototype ids are retained only
## as aliases so existing maps/tests can migrate without breaking.

const ARCH_BUILDER := &"builder"
const ARCH_MELEE := &"melee"
const ARCH_RANGED := &"ranged"
const ARCH_SIEGE := &"siege"
const ARCH_CAVALRY := &"cavalry"
const ARCH_HERO := &"hero"

const SLOT_BUILDER := &"builder"
const SLOT_MELEE := &"melee"
const SLOT_RANGED := &"ranged"
const SLOT_CAVALRY := &"cavalry"
const SLOT_HERO := &"hero"
const SLOT_SIGNATURE := &"signature"

const ORDER: Array[StringName] = [
	&"dardanor",
	&"mirgath",
	&"verdant",
	&"ashen",
	&"sahanar",
	&"granmar",
	&"pirust",
	&"houndar",
]

const FACTION_ALIASES: Dictionary = {
	&"kingdom": &"dardanor",
	&"argent": &"dardanor",
	&"argent_dominion": &"dardanor",
	&"horde": &"mirgath",
	&"iron": &"mirgath",
	&"iron_horde": &"mirgath",
	&"verdant_pact": &"verdant",
	&"ashen_cult": &"ashen",
	&"sandstrider": &"sahanar",
	&"sandstrider_caliphate": &"sahanar",
	&"frostbound": &"granmar",
	&"frostbound_kin": &"granmar",
	&"bronzeworks": &"pirust",
	&"bronzeworks_guild": &"pirust",
	&"hollowkin": &"houndar",
	&"hollowkin_clans": &"houndar",
}

const UNIT_ALIASES: Dictionary = {}

const FACTIONS := {
	&"dardanor": {
		"id": &"dardanor",
		"display_name": "Dardanor",
		"short_name": "Dardanor",
		"alignment": "good",
		"capital": "Ulpian",
		"motto": "The Council holds.",
		"formed": "Y -18",
		"population": "1.4M",
		"field": "#1d3f78",
		"charge": "#cdd2da",
		"accent": "#e8e0cf",
		"glyph": "chevron",
		"silhouette": "boxy-upright",
		"ethos": "Disciplined civic federation. Durable lines, banner discipline, and reliable combined arms.",
		"signature": "Sunward Templar",
		"trait": "Banner discipline. Footguards and captains project a courage aura that staves off rout.",
		"stats": {"economy": 2, "infantry": 5, "cavalry": 3, "ranged": 3, "magic": 1, "special": 4},
		"leitmotif": "Slow march, 4/4, 80 BPM",
		"starting_gold": 500,
	},
	&"mirgath": {
		"id": &"mirgath",
		"display_name": "Mirgath",
		"short_name": "Mirgath",
		"alignment": "evil_core",
		"capital": "Daorson",
		"motto": "We rebuild after every flood.",
		"formed": "Y -60",
		"population": "0.9M",
		"field": "#3a1d18",
		"charge": "#a83c2a",
		"accent": "#d8c8a0",
		"glyph": "sun",
		"silhouette": "jagged-triangular",
		"ethos": "Marsh throngs built for early pressure. Cheap infantry and brutal momentum.",
		"signature": "Skull-paint Berserker",
		"trait": "Throng wages. Idle soldiers cost less; combat reignites the wage tab.",
		"stats": {"economy": 4, "infantry": 4, "cavalry": 2, "ranged": 2, "magic": 1, "special": 3},
		"leitmotif": "Hand-drum chant, 120 BPM",
		"starting_gold": 500,
	},
	&"verdant": {
		"id": &"verdant",
		"display_name": "Verdant",
		"short_name": "Verdant",
		"alignment": "good",
		"capital": "Lothenor",
		"motto": "Roots remember.",
		"formed": "Y ~ -230",
		"population": "1.1M",
		"field": "#c4a73e",
		"charge": "#3a5a2a",
		"accent": "#1c1810",
		"glyph": "oak",
		"silhouette": "tall-leaning",
		"ethos": "Forest monastics built around cover, ambushes, and patient map control.",
		"signature": "Thornwoven Hunter",
		"trait": "Forest walk. Units in tree cover gain stealth and accuracy.",
		"stats": {"economy": 3, "infantry": 3, "cavalry": 2, "ranged": 4, "magic": 4, "special": 4},
		"leitmotif": "Wooden flute, 70 BPM, modal",
		"starting_gold": 500,
	},
	&"ashen": {
		"id": &"ashen",
		"display_name": "Ashen",
		"short_name": "Ashen",
		"alignment": "evil_core",
		"capital": "Velkun",
		"motto": "Grief is also a banner.",
		"formed": "Y ~ -210",
		"population": "0.4M",
		"field": "#4a2f5a",
		"charge": "#e8e0cf",
		"accent": "#2a1830",
		"glyph": "circle",
		"silhouette": "robed-narrow",
		"ethos": "Attrition faction that turns death and prolonged fights into pressure.",
		"signature": "Bone Reaver",
		"trait": "Reaping tithe. Deaths near Ashen units heal nearby Ashen forces.",
		"stats": {"economy": 2, "infantry": 2, "cavalry": 1, "ranged": 2, "magic": 5, "special": 5},
		"leitmotif": "Bell and strings, 50 BPM",
		"starting_gold": 500,
	},
	&"sahanar": {
		"id": &"sahanar",
		"display_name": "Sahanar",
		"short_name": "Sahanar",
		"alignment": "evil_ally",
		"capital": "Idrisar",
		"motto": "We do not stop.",
		"formed": "Pre-Crown",
		"population": "1.6M",
		"field": "#1f2a5e",
		"charge": "#b88a3e",
		"accent": "#e8c878",
		"glyph": "disc",
		"silhouette": "long-arched",
		"ethos": "Mobile economy and cavalry pressure. The caravan never stops.",
		"signature": "Falcon Rider",
		"trait": "Caravan routes. Workers earn gold while moving.",
		"stats": {"economy": 5, "infantry": 2, "cavalry": 5, "ranged": 5, "magic": 2, "special": 4},
		"leitmotif": "Plucked ud, 140 BPM, syncopated",
		"starting_gold": 500,
	},
	&"granmar": {
		"id": &"granmar",
		"display_name": "Granmar",
		"short_name": "Granmar",
		"alignment": "good",
		"capital": "Edorath",
		"motto": "We hold the line.",
		"formed": "Y ~ -280",
		"population": "0.5M",
		"field": "#dcdacd",
		"charge": "#16161a",
		"accent": "#5a6068",
		"glyph": "antler",
		"silhouette": "wide-stocky",
		"ethos": "Slow, durable, expensive forces that win by refusing to break.",
		"signature": "Glacier-bound Jarl-thane",
		"trait": "Cold endurance. Durable units recover after they leave combat.",
		"stats": {"economy": 1, "infantry": 5, "cavalry": 2, "ranged": 3, "magic": 2, "special": 5},
		"leitmotif": "Low voice and horn, 60 BPM",
		"starting_gold": 500,
	},
	&"pirust": {
		"id": &"pirust",
		"display_name": "Pirust",
		"short_name": "Pirust",
		"alignment": "good",
		"capital": "Skadar",
		"motto": "Ledger and lathe.",
		"formed": "Pre-Crown",
		"population": "0.7M",
		"field": "#2c2924",
		"charge": "#b88a3e",
		"accent": "#e0c890",
		"glyph": "cog",
		"silhouette": "geometric-mechanical",
		"ethos": "Engineers and accountants who treat war as a balance sheet.",
		"signature": "Brassguard Sentinel",
		"trait": "Mechanical frame. Units are repairable and counter math is flatter.",
		"stats": {"economy": 3, "infantry": 2, "cavalry": 1, "ranged": 5, "magic": 1, "special": 5},
		"leitmotif": "Anvil rhythm and brass, 100 BPM",
		"starting_gold": 500,
	},
	&"houndar": {
		"id": &"houndar",
		"display_name": "Houndar",
		"short_name": "Houndar",
		"alignment": "evil_ally",
		"capital": "Maugrad",
		"motto": "We were here before names.",
		"formed": "Pre-history",
		"population": "0.6M",
		"field": "#5a3a1e",
		"charge": "#c8a878",
		"accent": "#2a1810",
		"glyph": "paw",
		"silhouette": "narrow-loping",
		"ethos": "Pack tactics. Many weak pieces become dangerous in proximity.",
		"signature": "Alpha Pack Rider",
		"trait": "Pack bonus. Damage scales with nearby allies.",
		"stats": {"economy": 2, "infantry": 4, "cavalry": 4, "ranged": 3, "magic": 3, "special": 4},
		"leitmotif": "Drums and chorus, 110 BPM",
		"starting_gold": 500,
	},
}

const CORE_UNIT_IDS := {
	&"dardanor": [&"mason", &"footguard", &"longbow_marshal", &"lance_knight", &"captain_lieutenant"],
	&"mirgath": [&"drudge", &"pit_reaver", &"bone_slinger", &"tusker_rider", &"kazran"],
	&"verdant": [&"grovekeeper", &"thornblade", &"briar_caster", &"stagrider", &"sila_heartwarden"],
	&"ashen": [&"censurer", &"husk_bearer", &"pyre_lobber", &"pale_charger", &"zeb_caretaker"],
	&"sahanar": [&"wayfarer", &"curved_blade", &"horse_archer", &"dune_lancer", &"aman_vizier"],
	&"granmar": [&"hearthward", &"berserkskin", &"axe_caster", &"wolfback", &"vrenn_jarl"],
	&"pirust": [&"cog_tinker", &"hammerwright", &"crank_bowyer", &"steam_walker", &"ilta_foundress"],
	&"houndar": [&"pup_handler", &"tooth_and_claw", &"stone_thrower", &"ridgeback", &"vona_packmother"],
}

const SIGNATURE_PRODUCERS := {
	&"dardanor": {"base": &"barracks", "upgrade": &"sanctified_barracks", "display_name": "Sanctified Barracks", "signature": &"sunward_templar"},
	&"mirgath": {"base": &"barracks", "upgrade": &"bone_forge", "display_name": "Bone Forge", "signature": &"skullpaint"},
	&"verdant": {"base": &"archery", "upgrade": &"greenheart_chapel", "display_name": "Greenheart Chapel", "signature": &"thornwoven_hunter"},
	&"ashen": {"base": &"barracks", "upgrade": &"crypt_reliquary", "display_name": "Crypt Reliquary", "signature": &"bone_reaver"},
	&"sahanar": {"base": &"stable", "upgrade": &"wind_stables", "display_name": "Wind Stables", "signature": &"falcon_rider"},
	&"granmar": {"base": &"barracks", "upgrade": &"runeforge_hall", "display_name": "Runeforge Hall", "signature": &"jarl_thane"},
	&"pirust": {"base": &"stable", "upgrade": &"steamworks", "display_name": "Steamworks", "signature": &"brassguard"},
	&"houndar": {"base": &"stable", "upgrade": &"den_of_elders", "display_name": "Den of Elders", "signature": &"alpha_pack_rider"},
}

const TECH_UPGRADES := {
	&"dardanor": [
		{"id": &"tempered_steel", "display_name": "Tempered Steel", "building": &"barracks", "cost": 300, "research_time": 25.0, "targets": [&"footguard", &"sunward_templar"], "effects": {"damage_mult": 1.25}},
		{"id": &"plated_surcoat", "display_name": "Plated Surcoat", "building": &"barracks", "cost": 300, "research_time": 25.0, "targets": [&"footguard", &"sunward_templar", &"mason"], "effects": {"hp_mult": 1.25}},
		{"id": &"marshals_standard", "display_name": "Marshal's Standard", "building": &"barracks", "cost": 250, "research_time": 20.0, "targets": [&"footguard"], "effects": {"xp_gain_mult": 1.5}},
		{"id": &"yew_heart_arrows", "display_name": "Yew-Heart Arrows", "building": &"archery", "cost": 300, "research_time": 30.0, "targets": [&"longbow_marshal"], "effects": {"attack_range_mult": 1.20, "damage_mult": 1.10}},
		{"id": &"cobalt_quiver", "display_name": "Cobalt Quiver", "building": &"archery", "cost": 200, "research_time": 20.0, "targets": [&"longbow_marshal"], "effects": {"attack_cooldown_mult": 0.85}},
		{"id": &"dardanor_stirrup", "display_name": "Dardanor Stirrup", "building": &"stable", "cost": 350, "research_time": 30.0, "targets": [&"lance_knight"], "effects": {"charge_first_hit_mult": 1.50}},
		{"id": &"eight_ray_blessing", "display_name": "Eight-Ray Blessing", "building": &"sanctified_barracks", "cost": 400, "research_time": 30.0, "targets": [&"sunward_templar"], "effects": {"nearby_same_unit_damage_mult": 1.10, "nearby_same_unit_min": 3, "nearby_same_unit_radius": 8.0}},
	],
	&"mirgath": [
		{"id": &"rust_edge_iron", "display_name": "Rust-Edge Iron", "building": &"barracks", "cost": 250, "research_time": 22.0, "targets": [&"pit_reaver", &"skullpaint"], "effects": {"damage_mult": 1.25}},
		{"id": &"reed_mat_hauberk", "display_name": "Reed-Mat Hauberk", "building": &"barracks", "cost": 220, "research_time": 22.0, "targets": [&"pit_reaver", &"drudge"], "effects": {"hp_mult": 1.20}},
		{"id": &"bone_tooth_spear", "display_name": "Bone-Tooth Spear", "building": &"archery", "cost": 260, "research_time": 26.0, "targets": [&"bone_slinger"], "effects": {"damage_mult": 1.15, "attack_range_mult": 1.10}},
		{"id": &"tusk_sharpener", "display_name": "Tusk-Sharpener", "building": &"stable", "cost": 320, "research_time": 28.0, "targets": [&"tusker_rider"], "effects": {"charge_first_hit_mult": 1.50}},
		{"id": &"twin_skull_paint", "display_name": "Twin-Skull Paint", "building": &"bone_forge", "cost": 380, "research_time": 30.0, "targets": [&"skullpaint"], "effects": {"frenzy_duration_mult": 1.25}},
	],
	&"verdant": [
		{"id": &"heartwood_stave", "display_name": "Heartwood Stave", "building": &"barracks", "cost": 280, "research_time": 25.0, "targets": [&"thornblade"], "effects": {"damage_mult": 1.25}},
		{"id": &"bark_mantle", "display_name": "Bark Mantle", "building": &"barracks", "cost": 260, "research_time": 22.0, "targets": [&"thornblade", &"grovekeeper"], "effects": {"hp_mult": 1.25}},
		{"id": &"thorn_tip_quiver", "display_name": "Thorn-Tip Quiver", "building": &"archery", "cost": 300, "research_time": 28.0, "targets": [&"briar_caster", &"thornwoven_hunter"], "effects": {"attack_range_mult": 1.20, "damage_mult": 1.10}},
		{"id": &"antler_caparison", "display_name": "Antler Caparison", "building": &"stable", "cost": 340, "research_time": 28.0, "targets": [&"stagrider"], "effects": {"dodge_first_attack_chance": 0.30}},
		{"id": &"greenheart_vow", "display_name": "Greenheart Vow", "building": &"greenheart_chapel", "cost": 420, "research_time": 30.0, "targets": [&"thornwoven_hunter"], "effects": {"camouflage_radius_add": 5.0}},
	],
	&"ashen": [
		{"id": &"bound_iron_plate", "display_name": "Bound-Iron Plate", "building": &"barracks", "cost": 320, "research_time": 28.0, "targets": [&"husk_bearer", &"bone_reaver"], "effects": {"hp_mult": 1.25}},
		{"id": &"sworn_names", "display_name": "Sworn Names", "building": &"barracks", "cost": 240, "research_time": 20.0, "targets": [&"husk_bearer"], "effects": {"damage_mult": 1.15}},
		{"id": &"pyre_bottle", "display_name": "Pyre Bottle", "building": &"archery", "cost": 300, "research_time": 26.0, "targets": [&"pyre_lobber"], "effects": {"splash_radius_mult": 1.20, "damage_mult": 1.10}},
		{"id": &"pale_bridle", "display_name": "Pale Bridle", "building": &"stable", "cost": 340, "research_time": 28.0, "targets": [&"pale_charger"], "effects": {"pass_through_distance_mult": 1.50}},
		{"id": &"three_bound_vow", "display_name": "Three-Bound Vow", "building": &"crypt_reliquary", "cost": 440, "research_time": 32.0, "targets": [&"bone_reaver"], "effects": {"extra_death_spawn_count": 1}},
	],
	&"sahanar": [
		{"id": &"curved_steel", "display_name": "Curved-Steel", "building": &"barracks", "cost": 260, "research_time": 22.0, "targets": [&"curved_blade"], "effects": {"damage_mult": 1.25}},
		{"id": &"wind_light_mantle", "display_name": "Wind-Light Mantle", "building": &"barracks", "cost": 240, "research_time": 22.0, "targets": [&"curved_blade", &"wayfarer"], "effects": {"move_speed_mult": 1.20}},
		{"id": &"recurve_bow", "display_name": "Recurve Bow", "building": &"archery", "cost": 300, "research_time": 26.0, "targets": [&"horse_archer", &"falcon_rider"], "effects": {"attack_range_mult": 1.15, "attack_cooldown_mult": 0.90}},
		{"id": &"iron_stirrup", "display_name": "Iron Stirrup", "building": &"stable", "cost": 320, "research_time": 26.0, "targets": [&"dune_lancer"], "effects": {"charge_first_hit_mult": 1.30}},
		{"id": &"falcons_eye_vow", "display_name": "Falcon's Eye Vow", "building": &"wind_stables", "cost": 440, "research_time": 32.0, "targets": [&"falcon_rider"], "effects": {"moving_accuracy_mult": 1.25}},
	],
	&"granmar": [
		{"id": &"cliff_cut_steel", "display_name": "Cliff-Cut Steel", "building": &"barracks", "cost": 320, "research_time": 32.0, "targets": [&"berserkskin", &"jarl_thane"], "effects": {"damage_mult": 1.25}},
		{"id": &"tundra_skin_hauberk", "display_name": "Tundra-Skin Hauberk", "building": &"barracks", "cost": 300, "research_time": 30.0, "targets": [&"berserkskin", &"hearthward", &"jarl_thane"], "effects": {"hp_mult": 1.25}},
		{"id": &"runic_throw", "display_name": "Runic Throw", "building": &"archery", "cost": 320, "research_time": 28.0, "targets": [&"axe_caster"], "effects": {"attack_range_mult": 1.20, "splash_radius_mult": 1.10}},
		{"id": &"wolf_speak", "display_name": "Wolf-Speak", "building": &"stable", "cost": 360, "research_time": 32.0, "targets": [&"wolfback"], "effects": {"freeze_duration_mult": 1.30}},
		{"id": &"stone_speak_vow", "display_name": "Stone-Speak Vow", "building": &"runeforge_hall", "cost": 480, "research_time": 36.0, "targets": [&"jarl_thane"], "effects": {"slow_immunity_duration_mult": 1.50}},
	],
	&"pirust": [
		{"id": &"tempered_hammer", "display_name": "Tempered Hammer", "building": &"barracks", "cost": 340, "research_time": 30.0, "targets": [&"hammerwright"], "effects": {"damage_mult": 1.25}},
		{"id": &"riveted_plate", "display_name": "Riveted Plate", "building": &"barracks", "cost": 320, "research_time": 28.0, "targets": [&"hammerwright", &"cog_tinker"], "effects": {"hp_mult": 1.30}},
		{"id": &"geared_crank", "display_name": "Geared Crank", "building": &"archery", "cost": 340, "research_time": 30.0, "targets": [&"crank_bowyer"], "effects": {"damage_mult": 1.20, "attack_cooldown_mult": 0.80}},
		{"id": &"pressure_boiler", "display_name": "Pressure Boiler", "building": &"stable", "cost": 380, "research_time": 32.0, "targets": [&"steam_walker"], "effects": {"splash_radius_mult": 1.20, "hp_mult": 1.10}},
		{"id": &"brass_frame_vow", "display_name": "Brass-Frame Vow", "building": &"steamworks", "cost": 500, "research_time": 36.0, "targets": [&"brassguard"], "effects": {"counter_bonus_reduction_mult": 0.50}},
	],
	&"houndar": [
		{"id": &"tooth_bound", "display_name": "Tooth-Bound", "building": &"barracks", "cost": 240, "research_time": 22.0, "targets": [&"tooth_and_claw"], "effects": {"bleed_dps_mult": 1.25, "damage_mult": 1.10}},
		{"id": &"hide_hauberk", "display_name": "Hide Hauberk", "building": &"barracks", "cost": 220, "research_time": 20.0, "targets": [&"tooth_and_claw", &"pup_handler"], "effects": {"hp_mult": 1.20}},
		{"id": &"stone_hardened", "display_name": "Stone-Hardened", "building": &"archery", "cost": 260, "research_time": 24.0, "targets": [&"stone_thrower"], "effects": {"attack_range_mult": 1.20, "damage_mult": 1.10}},
		{"id": &"wolf_bound", "display_name": "Wolf-Bound", "building": &"stable", "cost": 320, "research_time": 28.0, "targets": [&"ridgeback"], "effects": {"pack_bonus_per_ally_mult": 1.20}},
		{"id": &"alpha_vow", "display_name": "Alpha Vow", "building": &"den_of_elders", "cost": 440, "research_time": 32.0, "targets": [&"alpha_pack_rider"], "effects": {"pack_bonus_radius_add": 2.0, "pack_bonus_max_bonus_add": 0.15}},
	],
}

const DOC_ROSTERS := {
	&"dardanor": [
		{"slot": SLOT_BUILDER, "id": &"mason", "display_name": "Mason", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair"},
		{"slot": SLOT_MELEE, "id": &"footguard", "display_name": "Footguard", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Line infantry"},
		{"slot": SLOT_RANGED, "id": &"longbow_marshal", "display_name": "Longbow Marshal", "tier": 1, "archetype": ARCH_RANGED, "role_text": "Skirmisher"},
		{"slot": SLOT_CAVALRY, "id": &"lance_knight", "display_name": "Lance Knight", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Charge cavalry"},
		{"slot": SLOT_HERO, "id": &"captain_lieutenant", "display_name": "Captain-Lieutenant Aelric", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"marshal_theoda", "display_name": "Marshal Theoda Coldfields", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero"},
		{"slot": SLOT_HERO, "id": &"commander_bevan", "display_name": "Grand Commander Bevan", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_HERO, "id": &"lance_orin", "display_name": "Pup-Lance Orin", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_SIGNATURE, "id": &"sunward_templar", "display_name": "Sunward Templar", "tier": 3, "archetype": ARCH_MELEE, "role_text": "Elite shock"},
	],
	&"mirgath": [
		{"slot": SLOT_BUILDER, "id": &"drudge", "display_name": "Drudge", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair"},
		{"slot": SLOT_MELEE, "id": &"pit_reaver", "display_name": "Pit Reaver", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Cleave infantry"},
		{"slot": SLOT_RANGED, "id": &"bone_slinger", "display_name": "Bone Slinger", "tier": 1, "archetype": ARCH_RANGED, "role_text": "Skirmisher"},
		{"slot": SLOT_CAVALRY, "id": &"tusker_rider", "display_name": "Tusker Rider", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Charge cavalry"},
		{"slot": SLOT_HERO, "id": &"kazran", "display_name": "Warlord Kazran", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"drogan_quickfoot", "display_name": "Drogan Quickfoot", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"vela_threnn", "display_name": "Vela of the Long Knife", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero, anti-armor"},
		{"slot": SLOT_HERO, "id": &"khorga_marshal", "display_name": "Khorga, Marshal of Bone", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"skullpaint", "display_name": "Skull-paint Berserker", "tier": 3, "archetype": ARCH_MELEE, "role_text": "Elite shock"},
	],
	&"verdant": [
		{"slot": SLOT_BUILDER, "id": &"grovekeeper", "display_name": "Grovekeeper", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair"},
		{"slot": SLOT_MELEE, "id": &"thornblade", "display_name": "Thornblade", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Skirmish melee"},
		{"slot": SLOT_RANGED, "id": &"briar_caster", "display_name": "Briar Caster", "tier": 1, "archetype": ARCH_RANGED, "role_text": "Skirmisher"},
		{"slot": SLOT_CAVALRY, "id": &"stagrider", "display_name": "Stagrider", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Light cavalry"},
		{"slot": SLOT_HERO, "id": &"sila_heartwarden", "display_name": "Heartwarden Sila", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"pen_brightleaf", "display_name": "Pen Brightleaf", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"master_oran", "display_name": "Master Oran of Lothenor", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero, support"},
		{"slot": SLOT_HERO, "id": &"green_marshal", "display_name": "The Green Marshal", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"thornwoven_hunter", "display_name": "Thornwoven Hunter", "tier": 3, "archetype": ARCH_RANGED, "role_text": "Elite stealth ranged"},
	],
	&"ashen": [
		{"slot": SLOT_BUILDER, "id": &"censurer", "display_name": "Censurer", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair"},
		{"slot": SLOT_MELEE, "id": &"husk_bearer", "display_name": "Husk Bearer", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Heavy infantry, respawns once"},
		{"slot": SLOT_RANGED, "id": &"pyre_lobber", "display_name": "Pyre Lobber", "tier": 1, "archetype": ARCH_RANGED, "role_text": "AoE skirmisher"},
		{"slot": SLOT_CAVALRY, "id": &"pale_charger", "display_name": "Pale Charger", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Ghost cavalry"},
		{"slot": SLOT_HERO, "id": &"zeb_caretaker", "display_name": "Caretaker Zeb", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"mira_lampbearer", "display_name": "Mira the Lampbearer", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"praetor_lemnos", "display_name": "Praetor of Lemnos", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero, heal-on-kill"},
		{"slot": SLOT_HERO, "id": &"unspeaker", "display_name": "The Unspeaker", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"bone_reaver", "display_name": "Bone Reaver", "tier": 3, "archetype": ARCH_MELEE, "role_text": "Elite undead-splitter"},
	],
	&"sahanar": [
		{"slot": SLOT_BUILDER, "id": &"wayfarer", "display_name": "Wayfarer", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair / mobile economy"},
		{"slot": SLOT_MELEE, "id": &"curved_blade", "display_name": "Curved-Blade", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Light infantry"},
		{"slot": SLOT_RANGED, "id": &"horse_archer", "display_name": "Horse Archer", "tier": 1, "archetype": ARCH_RANGED, "role_text": "Mounted archer"},
		{"slot": SLOT_CAVALRY, "id": &"dune_lancer", "display_name": "Dune Lancer", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Charge cavalry"},
		{"slot": SLOT_HERO, "id": &"aman_vizier", "display_name": "Vizier Aman", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"sela_courier", "display_name": "Sela the Courier", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"house_thend", "display_name": "Khan-Marshal Thend", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero, raid"},
		{"slot": SLOT_HERO, "id": &"the_sun_chair", "display_name": "The Sun-Chair (Aelia)", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"falcon_rider", "display_name": "Falcon Rider", "tier": 3, "archetype": ARCH_RANGED, "role_text": "Elite mounted archer"},
	],
	&"granmar": [
		{"slot": SLOT_BUILDER, "id": &"hearthward", "display_name": "Hearthward", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair / fall-back melee"},
		{"slot": SLOT_MELEE, "id": &"berserkskin", "display_name": "Berserk-skin", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Heavy infantry"},
		{"slot": SLOT_RANGED, "id": &"axe_caster", "display_name": "Throwing-axe Caster", "tier": 1, "archetype": ARCH_RANGED, "role_text": "Splash skirmisher"},
		{"slot": SLOT_CAVALRY, "id": &"wolfback", "display_name": "Tundra Wolfback", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Slow cavalry, freeze"},
		{"slot": SLOT_HERO, "id": &"vrenn_jarl", "display_name": "Jarl Vrenn", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"tyra_runner", "display_name": "Tyra of the Quick Path", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"aldorr_keeper", "display_name": "Aldorr the Keeper", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late support hero"},
		{"slot": SLOT_HERO, "id": &"stone_speaker", "display_name": "The Stone-Speaker (Mern)", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"jarl_thane", "display_name": "Glacier-bound Jarl-thane", "tier": 3, "archetype": ARCH_MELEE, "role_text": "Elite shock"},
	],
	&"pirust": [
		{"slot": SLOT_BUILDER, "id": &"cog_tinker", "display_name": "Cog-tinker", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair / deploys turrets"},
		{"slot": SLOT_MELEE, "id": &"hammerwright", "display_name": "Hammerwright", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Heavy infantry"},
		{"slot": SLOT_RANGED, "id": &"crank_bowyer", "display_name": "Crank Bowyer", "tier": 1, "archetype": ARCH_RANGED, "role_text": "High-damage long-range"},
		{"slot": SLOT_CAVALRY, "id": &"steam_walker", "display_name": "Steam Walker", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Splash mech"},
		{"slot": SLOT_HERO, "id": &"ilta_foundress", "display_name": "Foundress Ilta", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"pip_apprentice", "display_name": "Pip the Apprentice", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"master_korrin", "display_name": "Master Korrin of the Mill", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero, support"},
		{"slot": SLOT_HERO, "id": &"the_brass_judge", "display_name": "The Brass Judge (Vermyn)", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"brassguard", "display_name": "Brassguard Sentinel", "tier": 3, "archetype": ARCH_CAVALRY, "role_text": "Elite splash mech"},
	],
	&"houndar": [
		{"slot": SLOT_BUILDER, "id": &"pup_handler", "display_name": "Pup-handler", "tier": 1, "archetype": ARCH_BUILDER, "role_text": "Build / repair / pair-train"},
		{"slot": SLOT_MELEE, "id": &"tooth_and_claw", "display_name": "Tooth-and-claw", "tier": 1, "archetype": ARCH_MELEE, "role_text": "Fast melee + bleed"},
		{"slot": SLOT_RANGED, "id": &"stone_thrower", "display_name": "Stone-thrower", "tier": 1, "archetype": ARCH_RANGED, "role_text": "Short-range skirmisher"},
		{"slot": SLOT_CAVALRY, "id": &"ridgeback", "display_name": "Ridgeback", "tier": 2, "archetype": ARCH_CAVALRY, "role_text": "Pack-bonus cavalry"},
		{"slot": SLOT_HERO, "id": &"vona_packmother", "display_name": "Pack-mother Vona", "tier": 2, "archetype": ARCH_HERO, "role_text": "Mid hero"},
		{"slot": SLOT_HERO, "id": &"roon_pup", "display_name": "Roon the Pup", "tier": 1, "archetype": ARCH_HERO, "role_text": "Cheap utility hero"},
		{"slot": SLOT_HERO, "id": &"elder_yarra", "display_name": "Elder Yarra of the Hollow", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late hero, support"},
		{"slot": SLOT_HERO, "id": &"the_first_alpha", "display_name": "The First Alpha (Krell)", "tier": 3, "archetype": ARCH_HERO, "role_text": "Late ultimate hero"},
		{"slot": SLOT_SIGNATURE, "id": &"alpha_pack_rider", "display_name": "Alpha Pack Rider", "tier": 3, "archetype": ARCH_CAVALRY, "role_text": "Elite pack cavalry"},
	],
}

const UNIT_STAT_OVERRIDES := {
	&"mason": {"cost": 50, "train_time": 8.0, "hp": 80, "damage": 0, "attack_range": 0.0, "attack_cooldown": 1.0, "move_speed": 5.0, "color": "#d9bf8c"},
	&"footguard": {"cost": 60, "train_time": 4.0, "hp": 75, "damage": 10, "attack_range": 1.6, "attack_cooldown": 1.1, "move_speed": 4.5, "color": "#598c4d"},
	&"longbow_marshal": {"cost": 35, "train_time": 5.5, "hp": 55, "damage": 14, "attack_range": 11.5, "attack_cooldown": 1.6, "move_speed": 4.0, "color": "#8c6640"},
	&"lance_knight": {"cost": 110, "train_time": 7.0, "hp": 180, "damage": 16, "attack_range": 1.8, "attack_cooldown": 1.4, "move_speed": 7.0, "color": "#ccd1e0"},
	&"captain_lieutenant": {"cost": 450, "train_time": 14.0, "hp": 400, "damage": 30, "attack_range": 2.0, "attack_cooldown": 1.2, "move_speed": 5.0, "requires": &"", "color": "#ffd936"},
	&"lance_orin": {"cost": 200, "train_time": 10.0, "hp": 220, "damage": 14, "attack_range": 1.5, "attack_cooldown": 1.2, "move_speed": 8.0, "requires": &"stable", "color": "#d7c477"},
	&"marshal_theoda": {"cost": 700, "train_time": 18.0, "hp": 480, "damage": 36, "attack_range": 2.0, "attack_cooldown": 1.3, "move_speed": 6.5, "requires": &"sanctified_barracks", "color": "#cfd7e8"},
	&"commander_bevan": {"cost": 1100, "train_time": 24.0, "hp": 620, "damage": 44, "attack_range": 2.2, "attack_cooldown": 1.4, "move_speed": 4.5, "requires": &"sanctified_barracks", "requires_tier3_towers": 1, "color": "#e6d06f"},
	&"drudge": {"cost": 50, "train_time": 8.0, "hp": 80, "damage": 0, "attack_range": 0.0, "attack_cooldown": 1.0, "move_speed": 5.0, "color": "#8c7359"},
	&"pit_reaver": {"cost": 55, "train_time": 3.5, "hp": 45, "damage": 9, "attack_range": 1.7, "attack_cooldown": 1.2, "move_speed": 4.2, "color": "#4d5933"},
	&"bone_slinger": {"cost": 95, "train_time": 4.5, "hp": 28, "damage": 11, "attack_range": 8.5, "attack_cooldown": 1.1, "move_speed": 4.2, "color": "#739959"},
	&"tusker_rider": {"cost": 160, "train_time": 6.5, "hp": 85, "damage": 14, "attack_range": 1.8, "attack_cooldown": 1.3, "move_speed": 8.0, "color": "#666673"},
	&"kazran": {"cost": 450, "train_time": 14.0, "hp": 400, "damage": 30, "attack_range": 2.0, "attack_cooldown": 1.2, "move_speed": 5.0, "requires": &"", "color": "#bf2626"},
	&"drogan_quickfoot": {"cost": 150, "train_time": 9.0, "hp": 200, "damage": 16, "attack_range": 1.4, "attack_cooldown": 1.0, "move_speed": 7.5, "requires": &"barracks", "color": "#b84c32"},
	&"vela_threnn": {"cost": 600, "train_time": 18.0, "hp": 380, "damage": 28, "attack_range": 1.6, "attack_cooldown": 1.0, "move_speed": 5.5, "requires": &"bone_forge", "color": "#a5322a"},
	&"khorga_marshal": {"cost": 1100, "train_time": 24.0, "hp": 580, "damage": 42, "attack_range": 2.4, "attack_cooldown": 1.5, "move_speed": 4.5, "requires": &"bone_forge", "requires_towers": 2, "color": "#d3b889"},
	&"grovekeeper": {"cost": 55, "train_time": 8.0, "hp": 90, "damage": 0, "attack_range": 0.0, "attack_cooldown": 1.0, "move_speed": 5.2, "color": "#758f4d"},
	&"thornblade": {"cost": 55, "train_time": 4.2, "hp": 60, "damage": 10, "attack_range": 1.5, "attack_cooldown": 1.1, "move_speed": 5.0, "color": "#4d7a3d"},
	&"briar_caster": {"cost": 40, "train_time": 5.0, "hp": 75, "damage": 12, "attack_range": 8.0, "attack_cooldown": 1.2, "move_speed": 4.5, "color": "#9e8033"},
	&"stagrider": {"cost": 100, "train_time": 6.7, "hp": 150, "damage": 14, "attack_range": 1.7, "attack_cooldown": 1.3, "move_speed": 7.5, "color": "#6b5938"},
	&"sila_heartwarden": {"cost": 480, "train_time": 14.0, "hp": 380, "damage": 28, "attack_range": 2.0, "attack_cooldown": 1.2, "move_speed": 5.0, "requires": &"", "color": "#dbc740"},
	&"pen_brightleaf": {"cost": 200, "train_time": 10.0, "hp": 220, "damage": 16, "attack_range": 1.6, "attack_cooldown": 1.0, "move_speed": 7.0, "requires": &"archery", "color": "#c7aa3e"},
	&"master_oran": {"cost": 720, "train_time": 18.0, "hp": 460, "damage": 30, "attack_range": 2.0, "attack_cooldown": 1.3, "move_speed": 5.0, "requires": &"greenheart_chapel", "color": "#7fa845"},
	&"green_marshal": {"cost": 1100, "train_time": 24.0, "hp": 600, "damage": 44, "attack_range": 2.4, "attack_cooldown": 1.5, "move_speed": 4.8, "requires": &"greenheart_chapel", "requires_towers": 2, "color": "#4f8c43"},
	&"censurer": {"color": "#a394b3"},
	&"husk_bearer": {"cost": 70, "train_time": 4.6, "hp": 75, "damage": 9, "move_speed": 3.8, "color": "#7a6b8a"},
	&"pyre_lobber": {"cost": 120, "train_time": 5.8, "hp": 30, "damage": 16, "attack_range": 8.0, "attack_cooldown": 1.9, "move_speed": 3.8, "color": "#8f5770"},
	&"pale_charger": {"cost": 175, "train_time": 7.0, "hp": 86, "damage": 16, "move_speed": 7.2, "color": "#b8b3a8"},
	&"zeb_caretaker": {"cost": 480, "train_time": 13.5, "hp": 380, "damage": 26, "attack_range": 1.8, "attack_cooldown": 1.3, "move_speed": 4.6, "requires": &"", "color": "#bda3e0"},
	&"mira_lampbearer": {"cost": 220, "train_time": 10.0, "hp": 200, "damage": 0, "attack_range": 0.0, "attack_cooldown": 1.0, "move_speed": 5.5, "requires": &"barracks", "color": "#d8c9e6"},
	&"praetor_lemnos": {"cost": 720, "train_time": 18.0, "hp": 460, "damage": 32, "attack_range": 2.0, "attack_cooldown": 1.3, "move_speed": 5.0, "requires": &"crypt_reliquary", "color": "#7f5f92"},
	&"unspeaker": {"cost": 1200, "train_time": 24.0, "hp": 580, "damage": 38, "attack_range": 2.0, "attack_cooldown": 1.5, "move_speed": 4.5, "requires": &"crypt_reliquary", "requires_towers": 2, "color": "#4f365c"},
	&"wayfarer": {"color": "#b88a42"},
	&"curved_blade": {"cost": 65, "train_time": 3.9, "hp": 52, "damage": 11, "attack_cooldown": 0.95, "move_speed": 5.4, "color": "#a37538"},
	&"horse_archer": {"cost": 125, "train_time": 5.5, "hp": 42, "damage": 12, "attack_range": 8.5, "attack_cooldown": 1.35, "move_speed": 6.5, "color": "#5c6bad", "mounted_visual": true},
	&"dune_lancer": {"cost": 165, "train_time": 6.2, "hp": 82, "damage": 17, "attack_cooldown": 1.15, "move_speed": 8.4, "color": "#bf8f47"},
	&"aman_vizier": {"cost": 480, "train_time": 14.0, "hp": 380, "damage": 28, "attack_range": 2.0, "attack_cooldown": 1.2, "move_speed": 6.5, "requires": &"", "color": "#d9a83d"},
	&"sela_courier": {"cost": 180, "train_time": 10.0, "hp": 180, "damage": 0, "attack_range": 0.0, "attack_cooldown": 1.0, "move_speed": 9.0, "requires": &"stable", "color": "#e0b85a"},
	&"house_thend": {"cost": 720, "train_time": 18.0, "hp": 460, "damage": 32, "attack_range": 2.0, "attack_cooldown": 1.1, "move_speed": 7.0, "requires": &"wind_stables", "color": "#bd8f40", "mounted_visual": true},
	&"the_sun_chair": {"cost": 1200, "train_time": 24.0, "hp": 520, "damage": 26, "attack_range": 1.8, "attack_cooldown": 1.4, "move_speed": 6.0, "requires": &"wind_stables", "requires_towers": 2, "color": "#efc263"},
	&"hearthward": {"color": "#c7ccc7"},
	&"berserkskin": {"cost": 95, "train_time": 5.0, "hp": 90, "damage": 12, "attack_cooldown": 1.35, "move_speed": 3.7, "color": "#bdc7cc"},
	&"axe_caster": {"cost": 115, "train_time": 5.7, "hp": 44, "damage": 15, "attack_range": 7.5, "attack_cooldown": 1.75, "move_speed": 3.8, "color": "#8f9ead"},
	&"wolfback": {"cost": 190, "train_time": 7.3, "hp": 105, "damage": 16, "attack_cooldown": 1.35, "move_speed": 6.8, "color": "#949aa3"},
	&"vrenn_jarl": {"cost": 540, "train_time": 14.0, "hp": 480, "damage": 32, "attack_range": 2.0, "attack_cooldown": 1.3, "move_speed": 4.5, "requires": &"", "color": "#dbe0d1"},
	&"tyra_runner": {"cost": 240, "train_time": 10.0, "hp": 220, "damage": 14, "attack_range": 8.0, "attack_cooldown": 1.0, "move_speed": 7.5, "requires": &"barracks", "color": "#d0d7de"},
	&"aldorr_keeper": {"cost": 720, "train_time": 18.0, "hp": 540, "damage": 30, "attack_range": 1.8, "attack_cooldown": 1.4, "move_speed": 4.5, "requires": &"runeforge_hall", "color": "#cfd6d4"},
	&"stone_speaker": {"cost": 1300, "train_time": 26.0, "hp": 600, "damage": 36, "attack_range": 2.4, "attack_cooldown": 1.6, "move_speed": 4.5, "requires": &"runeforge_hall", "requires_towers": 2, "color": "#f0f0e8"},
	&"cog_tinker": {"cost": 90, "train_time": 8.0, "hp": 90, "damage": 4, "attack_range": 1.4, "attack_cooldown": 1.4, "move_speed": 4.5, "color": "#b88040"},
	&"hammerwright": {"cost": 100, "train_time": 4.8, "hp": 110, "damage": 14, "attack_range": 1.6, "attack_cooldown": 1.4, "move_speed": 4.0, "color": "#947a57"},
	&"crank_bowyer": {"cost": 85, "train_time": 5.8, "hp": 75, "damage": 28, "attack_range": 13.0, "attack_cooldown": 2.4, "move_speed": 4.0, "color": "#7a7061"},
	&"steam_walker": {"cost": 200, "train_time": 8.0, "hp": 240, "damage": 24, "attack_range": 1.6, "attack_cooldown": 1.6, "move_speed": 5.0, "color": "#948a7a"},
	&"ilta_foundress": {"cost": 540, "train_time": 14.0, "hp": 380, "damage": 30, "attack_range": 1.8, "attack_cooldown": 1.3, "move_speed": 5.0, "requires": &"", "color": "#db9e47"},
	&"pip_apprentice": {"cost": 220, "train_time": 10.0, "hp": 200, "damage": 12, "attack_range": 8.0, "attack_cooldown": 1.2, "move_speed": 6.0, "requires": &"barracks", "color": "#d79b4a"},
	&"master_korrin": {"cost": 800, "train_time": 20.0, "hp": 460, "damage": 32, "attack_range": 1.8, "attack_cooldown": 1.4, "move_speed": 4.5, "requires": &"steamworks", "color": "#bd8d46"},
	&"the_brass_judge": {"cost": 1200, "train_time": 24.0, "hp": 540, "damage": 38, "attack_range": 2.0, "attack_cooldown": 1.5, "move_speed": 4.5, "requires": &"steamworks", "requires_towers": 2, "color": "#e3bd6c"},
	&"pup_handler": {"color": "#946638"},
	&"tooth_and_claw": {"cost": 55, "train_time": 3.4, "hp": 46, "damage": 10, "attack_range": 1.4, "attack_cooldown": 0.9, "move_speed": 5.6, "color": "#80522e"},
	&"stone_thrower": {"cost": 85, "train_time": 4.2, "hp": 32, "damage": 11, "attack_range": 7.0, "attack_cooldown": 1.2, "move_speed": 4.7, "color": "#8f6b42"},
	&"ridgeback": {"cost": 150, "train_time": 5.8, "hp": 78, "damage": 14, "attack_range": 1.7, "attack_cooldown": 1.05, "move_speed": 8.2, "color": "#70573d"},
	&"vona_packmother": {"cost": 480, "train_time": 13.5, "hp": 380, "damage": 28, "attack_range": 1.6, "attack_cooldown": 1.0, "move_speed": 6.5, "requires": &"", "color": "#b3854d"},
	&"roon_pup": {"cost": 200, "train_time": 10.0, "hp": 200, "damage": 14, "attack_range": 1.4, "attack_cooldown": 1.0, "move_speed": 8.0, "requires": &"stable", "color": "#c19057"},
	&"elder_yarra": {"cost": 720, "train_time": 18.0, "hp": 440, "damage": 26, "attack_range": 1.8, "attack_cooldown": 1.4, "move_speed": 4.8, "requires": &"den_of_elders", "color": "#a97843"},
	&"the_first_alpha": {"cost": 1200, "train_time": 24.0, "hp": 580, "damage": 38, "attack_range": 2.0, "attack_cooldown": 1.2, "move_speed": 7.0, "requires": &"den_of_elders", "requires_towers": 2, "color": "#c49a6b"},
	&"sunward_templar": {"cost": 420, "train_time": 18.0, "hp": 300, "damage": 30, "attack_range": 1.8, "attack_cooldown": 1.4, "move_speed": 4.6, "color": "#f0d780", "ai_weight": 1.45},
	&"skullpaint": {"cost": 450, "train_time": 16.0, "hp": 220, "damage": 24, "attack_range": 1.5, "attack_cooldown": 1.2, "move_speed": 5.2, "color": "#c94b32", "ai_weight": 1.60},
	&"thornwoven_hunter": {"cost": 460, "train_time": 18.0, "hp": 240, "damage": 32, "attack_range": 13.0, "attack_cooldown": 1.7, "move_speed": 4.2, "color": "#4f7d3b", "ai_weight": 1.45},
	&"bone_reaver": {"cost": 460, "train_time": 20.0, "hp": 320, "damage": 28, "attack_range": 1.6, "attack_cooldown": 1.4, "move_speed": 4.5, "color": "#a695b8", "ai_weight": 1.45, "tags": [&"undead"]},
	&"falcon_rider": {"cost": 430, "train_time": 18.0, "hp": 240, "damage": 26, "attack_range": 12.0, "attack_cooldown": 1.3, "move_speed": 8.0, "color": "#c89a47", "mounted_visual": true, "ai_weight": 1.55},
	&"jarl_thane": {"cost": 400, "train_time": 16.0, "hp": 320, "damage": 36, "attack_range": 1.8, "attack_cooldown": 1.6, "move_speed": 4.0, "color": "#e1e7e3", "ai_weight": 1.50},
	&"brassguard": {"cost": 540, "train_time": 20.0, "hp": 280, "damage": 30, "attack_range": 1.6, "attack_cooldown": 1.8, "move_speed": 3.5, "color": "#b88a4b", "mounted_visual": true, "ai_weight": 1.50},
	&"alpha_pack_rider": {"cost": 410, "train_time": 18.0, "hp": 240, "damage": 26, "attack_range": 1.6, "attack_cooldown": 1.2, "move_speed": 7.0, "color": "#9b6a3c", "mounted_visual": true, "ai_weight": 1.60},
}


static func normalize_faction_id(id: StringName) -> StringName:
	return FACTION_ALIASES.get(id, id)


static func normalize_unit_id(id: StringName) -> StringName:
	return UNIT_ALIASES.get(id, id)


# Buildings a builder may place directly. Keeps spawn with the map and
# signature producers arrive as upgrades — neither is hand-placeable.
const PLACEABLE_BUILDING_IDS: Array[StringName] = [
	&"farm", &"mine", &"barracks", &"archery", &"stable", &"tower",
	&"wall", &"wall_ns", &"gate", &"gate_ns", &"siege_workshop",
]


static func placeable_building_ids() -> Array[StringName]:
	return PLACEABLE_BUILDING_IDS.duplicate()


static func faction_ids() -> Array[StringName]:
	return ORDER.duplicate()


static func faction(id: StringName) -> Dictionary:
	var normalized: StringName = normalize_faction_id(id)
	var data: Dictionary = FACTIONS.get(normalized, {})
	if data.is_empty():
		return {}
	var out: Dictionary = data.duplicate(true)
	out["color"] = Color(String(out.field))
	out["unit_ids"] = core_unit_ids(normalized)
	out["core_unit_ids"] = core_unit_ids(normalized)
	out["roster_unit_ids"] = roster_unit_ids(normalized)
	return out


static func faction_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in ORDER:
		out.append(faction(id))
	return out


static func faction_map() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in ORDER:
		out[id] = faction(id)
	return out


static func faction_ui_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in ORDER:
		var entry: Dictionary = _to_ui_entry(faction(id))
		if not entry.is_empty():
			out.append(entry)
	return out


static func faction_ui_map() -> Dictionary:
	var out: Dictionary = {}
	for entry: Dictionary in faction_ui_entries():
		out[entry.id] = entry
	return out


static func core_unit_ids(faction_id: StringName) -> Array[StringName]:
	var normalized: StringName = normalize_faction_id(faction_id)
	var ids: Array = CORE_UNIT_IDS.get(normalized, [])
	var out: Array[StringName] = []
	for uid in ids:
		out.append(uid)
	return out


static func roster_unit_ids(faction_id: StringName) -> Array[StringName]:
	var normalized: StringName = normalize_faction_id(faction_id)
	var rows: Array = DOC_ROSTERS.get(normalized, [])
	var out: Array[StringName] = []
	for row in rows:
		out.append(row.id)
	return out


static func signature_producer(faction_id: StringName) -> Dictionary:
	var normalized: StringName = normalize_faction_id(faction_id)
	var data: Dictionary = SIGNATURE_PRODUCERS.get(normalized, {})
	return data.duplicate(true)


static func signature_producer_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for faction_id: StringName in ORDER:
		var data: Dictionary = signature_producer(faction_id)
		if not data.is_empty():
			data["faction"] = faction_id
			out.append(data)
	return out


static func tech_upgrade_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for faction_id: StringName in ORDER:
		var rows: Array = TECH_UPGRADES.get(faction_id, [])
		for row in rows:
			var tech: Dictionary = row.duplicate(true)
			tech["faction"] = faction_id
			out.append(tech)
	return out


static func tech_upgrades_for_faction(faction_id: StringName) -> Array[Dictionary]:
	var normalized: StringName = normalize_faction_id(faction_id)
	var out: Array[Dictionary] = []
	for row in TECH_UPGRADES.get(normalized, []):
		var tech: Dictionary = row.duplicate(true)
		tech["faction"] = normalized
		out.append(tech)
	return out


static func unit_definitions() -> Dictionary:
	var out: Dictionary = {}
	for faction_id: StringName in ORDER:
		for row: Dictionary in DOC_ROSTERS.get(faction_id, []):
			var unit_data: Dictionary = _compose_unit(faction_id, row)
			out[unit_data.id] = unit_data
	out[&"walking_oak"] = {
		"id": &"walking_oak",
		"faction": &"verdant",
		"slot": SLOT_SIGNATURE,
		"archetype": ARCH_MELEE,
		"role": ARCH_MELEE,
		"tier": 3,
		"display_name": "Walking Oak",
		"role_text": "Temporary animated tree",
		"cost": 0,
		"train_time": 0.0,
		"hp": 420,
		"damage": 34,
		"attack_range": 2.2,
		"attack_cooldown": 1.6,
		"move_speed": 2.8,
		"can_build": false,
		"requires": &"",
		"requires_towers": 0,
		"requires_tier3_towers": 0,
		"color": Color("#4f6b32"),
		"tooltip": "Walking Oak. Temporary animated tree.",
		"ai_weight": 0.0,
		"implemented": true,
		"mounted_visual": false,
		"tags": [&"summon", &"plant"],
	}
	for faction_id: StringName in ORDER:
		for kind: StringName in [&"catapult", &"ram"]:
			var siege: Dictionary = _siege_definition(faction_id, kind)
			out[siege.id] = siege
	return out


static func siege_unit_id(faction_id: StringName, kind: StringName) -> StringName:
	return StringName("%s_siege_%s" % [normalize_faction_id(faction_id), kind])


static func _siege_definition(faction_id: StringName, kind: StringName) -> Dictionary:
	var catapult: bool = kind == &"catapult"
	var cost: int = 350 if catapult else 280
	var duration: float = 18.0 if catapult else 14.0
	# Preserve the original faction-wide recruitment modifiers.
	if faction_id == &"mirgath":
		cost = int(round(cost * 0.8))
		duration *= 1.15
	elif faction_id == &"granmar":
		cost = int(round(cost * 1.25))
		duration *= 1.30
	return {
		"id": siege_unit_id(faction_id, kind), "faction": faction_id,
		"slot": ARCH_SIEGE, "archetype": ARCH_SIEGE, "role": ARCH_SIEGE, "tier": 2,
		"display_name": "Catapult" if catapult else "Battering Ram",
		"role_text": "Long-range siege; splash against nearby enemies" if catapult else "Close-range assault on buildings only",
		"tooltip": "Deals 100 base damage to buildings, 25 to units, with limited splash." if catapult else "Deals 90 base damage to buildings; cannot attack units.",
		"cost": cost, "train_time": duration, "hp": 220 if catapult else 360,
		"damage": 25 if catapult else 90, "attack_range": 16.0 if catapult else 1.5,
		"attack_cooldown": 4.5 if catapult else 3.0, "move_speed": 2.2 if catapult else 2.6,
		"can_build": false, "requires": &"siege_workshop", "requires_towers": 0,
		"requires_tier3_towers": 0, "color": Color(_faction_color_hex(faction_id)),
		"ai_weight": 0.0, "implemented": true, "mounted_visual": false,
		"tags": [&"siege"], "siege_kind": kind, "building_damage_mult": 4.0 if catapult else 1.0,
	}


static func unit_for_archetype(faction_id: StringName, archetype: StringName) -> StringName:
	var normalized: StringName = normalize_faction_id(faction_id)
	var all_units: Dictionary = unit_definitions()
	for uid: StringName in core_unit_ids(normalized):
		var unit_data: Dictionary = all_units.get(uid, {})
		if unit_data.get("archetype", &"") == archetype:
			return uid
	return &""


static func _to_ui_entry(faction_data: Dictionary) -> Dictionary:
	if faction_data.is_empty():
		return {}
	var stats: Dictionary = faction_data.stats
	return {
		"id": faction_data.id,
		"name": faction_data.display_name,
		"short": faction_data.short_name,
		"capital": faction_data.capital,
		"motto": faction_data.motto,
		"kicker": "Banner of the %s" % String(faction_data.short_name),
		"formed": faction_data.formed,
		"population": faction_data.population,
		"field": faction_data.field,
		"charge": faction_data.charge,
		"accent": faction_data.accent,
		"glyph": faction_data.glyph,
		"silhouette": faction_data.silhouette,
		"ethos": faction_data.ethos,
		"signature": faction_data.signature,
		"trait": faction_data.trait,
		"economy": int(stats.get("economy", 0)),
		"infantry": int(stats.get("infantry", 0)),
		"cavalry": int(stats.get("cavalry", 0)),
		"ranged": int(stats.get("ranged", 0)),
		"magic": int(stats.get("magic", 0)),
		"special": int(stats.get("special", 0)),
		"leitmotif": faction_data.leitmotif,
		"unit_ids": faction_data.core_unit_ids,
		"roster_unit_ids": faction_data.roster_unit_ids,
		"difficulty": _difficulty_for_stats(stats),
		"diff_label": _difficulty_label(_difficulty_for_stats(stats)),
		"traits": [faction_data.trait, faction_data.signature, faction_data.silhouette],
		"hook": _first_sentence(String(faction_data.trait)),
		"hook_body": faction_data.trait,
		"lore": faction_data.ethos,
		"roster": roster_cards(faction_data.id),
		"mvp": _core_hero_name(faction_data.id),
		"mvp_role": "Hero",
	}


static func roster_cards(faction_id: StringName) -> Array:
	var normalized: StringName = normalize_faction_id(faction_id)
	var rows: Array = DOC_ROSTERS.get(normalized, [])
	var out: Array = []
	for row: Dictionary in rows:
		var slot: StringName = row.slot
		var include: bool = slot in [SLOT_BUILDER, SLOT_MELEE, SLOT_RANGED, SLOT_CAVALRY, SLOT_SIGNATURE]
		if slot == SLOT_HERO and CORE_UNIT_IDS.get(normalized, []).has(row.id):
			include = true
		if include:
			out.append([String(slot).capitalize(), String(row.display_name), slot == SLOT_SIGNATURE])
	return out


static func _difficulty_for_stats(stats: Dictionary) -> int:
	var special: int = int(stats.get("special", 3))
	var magic: int = int(stats.get("magic", 2))
	return clampi(1 + int(round(float(special + magic) / 3.0)), 1, 5)


static func _difficulty_label(value: int) -> String:
	var clamped: int = clampi(value, 1, 5)
	if clamped <= 2:
		return "Recruit"
	if clamped == 3:
		return "Standard"
	if clamped == 4:
		return "Veteran"
	return "Jarl"


static func _first_sentence(text: String) -> String:
	var dot: int = text.find(".")
	if dot <= 0:
		return text
	return text.substr(0, dot)


static func _core_hero_name(faction_id: StringName) -> String:
	var normalized: StringName = normalize_faction_id(faction_id)
	var core: Array = CORE_UNIT_IDS.get(normalized, [])
	for row: Dictionary in DOC_ROSTERS.get(normalized, []):
		if row.get("archetype", &"") == ARCH_HERO and core.has(row.id):
			return String(row.display_name)
	return String(FACTIONS.get(normalized, {}).get("signature", "Champion"))


static func _compose_unit(faction_id: StringName, row: Dictionary) -> Dictionary:
	var uid: StringName = row.id
	var archetype: StringName = row.archetype
	var tier: int = int(row.get("tier", 1))
	var stats: Dictionary = _default_stats_for(archetype, tier)
	var overrides: Dictionary = UNIT_STAT_OVERRIDES.get(uid, {})
	for key in overrides.keys():
		stats[key] = overrides[key]
	if faction_id == &"mirgath":
		stats["cost"] = max(1, int(round(float(stats.cost) * 0.8)))
		stats["train_time"] = float(stats.train_time) * 1.15
	elif faction_id == &"granmar":
		stats["cost"] = max(1, int(round(float(stats.cost) * 1.25)))
		stats["train_time"] = float(stats.train_time) * 1.30

	var unit_data: Dictionary = row.duplicate(true)
	unit_data["id"] = uid
	unit_data["faction"] = faction_id
	unit_data["archetype"] = archetype
	unit_data["role"] = archetype
	unit_data["tier"] = tier
	unit_data["slot"] = row.get("slot", archetype)
	unit_data["role_text"] = String(row.get("role_text", ""))
	unit_data["cost"] = int(stats.cost)
	unit_data["train_time"] = float(stats.train_time)
	unit_data["hp"] = int(stats.hp)
	unit_data["damage"] = int(stats.damage)
	unit_data["attack_range"] = float(stats.attack_range)
	unit_data["attack_cooldown"] = float(stats.attack_cooldown)
	unit_data["move_speed"] = float(stats.move_speed)
	unit_data["color"] = Color(String(stats.get("color", _faction_color_hex(faction_id))))
	unit_data["can_build"] = archetype == ARCH_BUILDER
	var requirement: StringName = stats.get("requires", _default_requirement(archetype))
	if row.get("slot", archetype) == SLOT_SIGNATURE:
		var signature_producer_data: Dictionary = signature_producer(faction_id)
		requirement = signature_producer_data.get("upgrade", requirement)
	unit_data["requires"] = requirement
	unit_data["requires_towers"] = int(stats.get("requires_towers", 0))
	unit_data["requires_tier3_towers"] = int(stats.get("requires_tier3_towers", 0))
	unit_data["tooltip"] = "%s. %s." % [String(unit_data.display_name), String(unit_data.role_text)]
	unit_data["ai_weight"] = float(stats.get("ai_weight", _default_ai_weight(archetype, tier)))
	unit_data["implemented"] = true
	unit_data["mounted_visual"] = bool(stats.get("mounted_visual", false))
	unit_data["tags"] = stats.get("tags", [])
	return unit_data


static func _default_stats_for(archetype: StringName, tier: int) -> Dictionary:
	match archetype:
		ARCH_BUILDER:
			return {"cost": 50, "train_time": 8.0, "hp": 80, "damage": 0, "attack_range": 0.0, "attack_cooldown": 1.0, "move_speed": 5.0}
		ARCH_MELEE:
			return {"cost": 70 + tier * 30, "train_time": 3.8 + float(tier), "hp": 50 + tier * 24, "damage": 9 + tier * 4, "attack_range": 1.6, "attack_cooldown": 1.2, "move_speed": 4.4}
		ARCH_RANGED:
			return {"cost": 90 + tier * 35, "train_time": 4.3 + float(tier), "hp": 28 + tier * 10, "damage": 11 + tier * 4, "attack_range": 8.0 + float(tier), "attack_cooldown": 1.5, "move_speed": 4.1}
		ARCH_CAVALRY:
			return {"cost": 135 + tier * 40, "train_time": 5.2 + float(tier), "hp": 75 + tier * 20, "damage": 13 + tier * 4, "attack_range": 1.8, "attack_cooldown": 1.25, "move_speed": 7.2}
		ARCH_HERO:
			return {"cost": 300 + tier * 90, "train_time": 11.0 + float(tier), "hp": 300 + tier * 70, "damage": 22 + tier * 4, "attack_range": 2.0, "attack_cooldown": 1.15, "move_speed": 5.2}
		_:
			return {"cost": 100, "train_time": 5.0, "hp": 60, "damage": 10, "attack_range": 1.6, "attack_cooldown": 1.2, "move_speed": 4.5}


static func _default_requirement(archetype: StringName) -> StringName:
	if archetype == ARCH_CAVALRY or archetype == ARCH_HERO:
		return &"barracks"
	return &""


static func _default_ai_weight(archetype: StringName, tier: int) -> float:
	match archetype:
		ARCH_BUILDER:
			return 0.2
		ARCH_HERO:
			return 0.35 if tier > 1 else 0.45
		ARCH_CAVALRY:
			return 0.8
		_:
			return 1.0


static func _faction_color_hex(faction_id: StringName) -> String:
	var data: Dictionary = FACTIONS.get(normalize_faction_id(faction_id), {})
	return String(data.get("field", "#cccccc"))
