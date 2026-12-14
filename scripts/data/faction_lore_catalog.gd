extends RefCounted
class_name FactionLoreCatalog
## Presentation lore for faction wiki surfaces.
##
## FactionCatalog stays the gameplay-facing source of truth. This companion
## catalog keeps authored Codex/Banners prose centralized so screens do not
## fork faction names, capitals, requirements, or tab copy.

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

const BUILDING_NAMES: Dictionary = {
	&"": "Keep",
	&"keep": "Keep",
	&"farm": "Farm",
	&"mine": "Mine",
	&"barracks": "Barracks",
	&"archery": "Archery",
	&"stable": "Stable",
	&"tower": "Watchtower",
	&"sanctified_barracks": "Sanctified Barracks",
	&"bone_forge": "Bone Forge",
	&"greenheart_chapel": "Greenheart Chapel",
	&"crypt_reliquary": "Crypt Reliquary",
	&"wind_stables": "Wind Stables",
	&"runeforge_hall": "Runeforge Hall",
	&"steamworks": "Steamworks",
	&"den_of_elders": "Den of Elders",
}

const CAPITAL_PROFILES: Dictionary = {
	&"dardanor": {
		"seat": "Ulpian",
		"terrain": "River council city with stone roads and parade yards",
		"profile": "Ulpian turns civic law into military habit: drilling squares, banner courts, and stores audited before each march.",
		"war_room": "Council orders favor clean rally lines, watchtower anchors, and measured advances.",
	},
	&"mirgath": {
		"seat": "Daorson",
		"terrain": "Marsh capital rebuilt on flood mounds and timber causeways",
		"profile": "Daorson survives by moving fast after every flood, then turning that urgency into hard early pressure.",
		"war_room": "War councils prize cheap bodies, river crossings, and momentum before rivals stabilize.",
	},
	&"verdant": {
		"seat": "Lothenor",
		"terrain": "Archive-grove longhouses folded into deep forest",
		"profile": "Lothenor treats memory as infrastructure: roots, records, and patrol paths all reinforce the same territory.",
		"war_room": "Grove-wardens prefer cover, patient angles, and ambushes that turn terrain into force.",
	},
	&"ashen": {
		"seat": "Velkun",
		"terrain": "Bell temples and ash streets built around old cremation fields",
		"profile": "Velkun measures duty in names, bells, and the useful pressure of grief.",
		"war_room": "Ashen priests extend fights, harvest attrition, and make every death change the exchange.",
	},
	&"sahanar": {
		"seat": "Idrisar",
		"terrain": "Sun-baked caravan capital of courtyards, wells, and rider courts",
		"profile": "Idrisar is a moving ledger: families, riders, and cargo routes remain in motion even during council season.",
		"war_room": "Commands favor mobility, moving income, cavalry pressure, and rapid map pivots.",
	},
	&"granmar": {
		"seat": "Edorath",
		"terrain": "Cliff-ringed holdfast with horn halls and stone causeways",
		"profile": "Edorath turns endurance into law; arguments can last days, but the shield line moves as one.",
		"war_room": "Clan-jarls buy time with durable bodies, slow pressure, and punishing counter-marches.",
	},
	&"pirust": {
		"seat": "Skadar",
		"terrain": "Harbor foundry city of mills, ledgers, cranes, and brass yards",
		"profile": "Skadar treats battle as a production problem, balancing repair crews, metal flow, and debt.",
		"war_room": "Guild plans flatten counterplay with machines, long range, and fast repairs.",
	},
	&"houndar": {
		"seat": "Maugrad",
		"terrain": "Ridge dens and old stone rings beneath the disputed highlands",
		"profile": "Maugrad keeps memory in songs, pack marks, and claims older than the Compact language.",
		"war_room": "Pack leaders seek proximity, surround angles, and fights where many weak pieces become one threat.",
	},
}

const HISTORY_ROWS: Dictionary = {
	&"dardanor": [
		{"label": "Founding", "value": "Y -18: Ulpian ratifies the council charter and binds its city militias under one banner."},
		{"label": "Compact role", "value": "Y 0: Dardanor signs the Compact and makes border law part of field doctrine."},
		{"label": "Vault year", "value": "Y 214: The council votes by a thin margin to march west after the Vault reopens."},
	],
	&"mirgath": [
		{"label": "Founding", "value": "Y -60: Daorson formalizes the river councils after three flood wars."},
		{"label": "Compact role", "value": "Y 0: Mirgath signs late, trading border recognition for floodplain rights."},
		{"label": "Vault year", "value": "Y 214: Bray Three-Tooth pushes the throng across the Salt River before the vote cools."},
	],
	&"verdant": [
		{"label": "Founding", "value": "Y ~ -230: Lothenor's grove schools outlast Crown tax raids and become a polity."},
		{"label": "Compact role", "value": "Y 0: Verdant signs to preserve archive woods and passage rights."},
		{"label": "Vault year", "value": "Y 214: The archives call the reopening a regrowth and send wardens to the passes."},
	],
	&"ashen": [
		{"label": "Founding", "value": "Y ~ -210: Velkun's bell orders consolidate after the southern eruptions."},
		{"label": "Compact role", "value": "Y 0: Ashen accepts the clauses but keeps its rites outside council review."},
		{"label": "Vault year", "value": "Y 214: Thirty-two new bells are named before the priests declare a posture."},
	],
	&"sahanar": [
		{"label": "Founding", "value": "Pre-Crown: Idrisar's caravan houses hold the wells before royal maps exist."},
		{"label": "Compact role", "value": "Y 0: Sahanar signs for free movement and protects road law with riders."},
		{"label": "Vault year", "value": "Y 214: Thirty-four riders leave Idrisar under House Idris; none return."},
	],
	&"granmar": [
		{"label": "Founding", "value": "Y ~ -280: Edorath's holdfasts survive the Old Crown's northern winter."},
		{"label": "Compact role", "value": "Y 0: Granmar joins to fix mountain borders and keep clan judgment intact."},
		{"label": "Vault year", "value": "Y 214: The clan-jarls debate nine days, wait, then reverse by sunrise."},
	],
	&"pirust": [
		{"label": "Founding", "value": "Pre-Crown: Skadar's guild charters predate the royal mint."},
		{"label": "Compact role", "value": "Y 0: Pirust signs after securing patent law, road tolls, and port arbitration."},
		{"label": "Vault year", "value": "Y 214: The ledger says hold; the Foundry ships anyway and balances after."},
	],
	&"houndar": [
		{"label": "Founding", "value": "Pre-history: Maugrad's old rings mark claims older than written borders."},
		{"label": "Compact role", "value": "Y 0: Houndar hears the Compact from the margins and disputes the highland clauses."},
		{"label": "Vault year", "value": "Y 214: Pack-howlers gather at Maugrad, singing that the Vault was theirs to find."},
	],
}

const DIPLOMACY_ROWS: Dictionary = {
	&"dardanor": [
		{"label": "Compact seat", "value": "Founding signatory and loudest legalist voice."},
		{"label": "Pressure", "value": "Ashen attrition and Houndar land claims strain the council line."},
		{"label": "War stance", "value": "Frames the Vault crisis as lawful mobilization from Ulpian."},
	],
	&"mirgath": [
		{"label": "Compact seat", "value": "Recognized border state with old grievances over floodplain taxes."},
		{"label": "Pressure", "value": "Dardanor law and Pirust tolls slow Mirgath raids and trade alike."},
		{"label": "War stance", "value": "Daorson backs action while momentum and wages are favorable."},
	],
	&"verdant": [
		{"label": "Compact seat", "value": "Archivist signatory with special protection for grove roads."},
		{"label": "Pressure", "value": "Skadar industry and Mirgath crossings both threaten old forest borders."},
		{"label": "War stance", "value": "Lothenor sends wardens only where record, root, and road agree."},
	],
	&"ashen": [
		{"label": "Compact seat", "value": "Signatory by clause, outsider by rite."},
		{"label": "Pressure", "value": "Dardanor law contests Velkun rites; Houndar claims overlap ash roads."},
		{"label": "War stance", "value": "Velkun waits for the bells, then makes attrition the answer."},
	],
	&"sahanar": [
		{"label": "Compact seat", "value": "Free-movement guarantor and road-law enforcer."},
		{"label": "Pressure", "value": "Pirust contracts, Mirgath crossings, and Granmar passes contest caravan routes."},
		{"label": "War stance", "value": "Idrisar mobilizes riders first and negotiates from motion."},
	],
	&"granmar": [
		{"label": "Compact seat", "value": "Mountain signatory with clan judgment preserved."},
		{"label": "Pressure", "value": "Sahanar road law and Houndar ridge claims test Edorath's patience."},
		{"label": "War stance", "value": "Edorath waits until the line must move, then refuses to yield it."},
	],
	&"pirust": [
		{"label": "Compact seat", "value": "Port arbitrator, patent holder, and habitual invoice writer."},
		{"label": "Pressure", "value": "Verdant timber limits, Sahanar road rights, and Mirgath raids hit the books."},
		{"label": "War stance", "value": "Skadar ships hardware early and justifies the expense afterward."},
	],
	&"houndar": [
		{"label": "Compact seat", "value": "Heard late, recorded poorly, and still contesting Maugrad's borders."},
		{"label": "Pressure", "value": "Dardanor clauses and Granmar pass claims deny old pack paths."},
		{"label": "War stance", "value": "Maugrad treats the Vault as proof that older claims still breathe."},
	],
}

const TACTIC_ROWS: Dictionary = {
	&"dardanor": [
		{"label": "Opening", "value": "Hold a tight infantry front while Longbow Marshals punish overextension."},
		{"label": "Power turn", "value": "Upgrade Barracks into Sanctified Barracks and mass Sunward Templars."},
		{"label": "Weak point", "value": "Low early economy punishes greedy losses and scattered rally lines."},
	],
	&"mirgath": [
		{"label": "Opening", "value": "Use cheap melee to force fights before towers and late heroes come online."},
		{"label": "Power turn", "value": "Bone Forge unlocks Skull-paint Berserkers and keeps pressure lethal."},
		{"label": "Weak point", "value": "Thin individual units fold if the first wave loses momentum."},
	],
	&"verdant": [
		{"label": "Opening", "value": "Claim forest angles, kite through cover, and let Grovekeepers repair tempo."},
		{"label": "Power turn", "value": "Greenheart Chapel turns archery control into Thornwoven ambushes."},
		{"label": "Weak point", "value": "Open-field brawls remove the cover math that makes Verdant efficient."},
	],
	&"ashen": [
		{"label": "Opening", "value": "Accept trades near the army and turn deaths into sustain."},
		{"label": "Power turn", "value": "Crypt Reliquary makes Bone Reavers and late heroes convert attrition into pressure."},
		{"label": "Weak point", "value": "Short, decisive burst damage denies the long fight Ashen wants."},
	],
	&"sahanar": [
		{"label": "Opening", "value": "Keep workers and cavalry moving so map pressure also funds the army."},
		{"label": "Power turn", "value": "Wind Stables turn mounted archery into full-speed harassment."},
		{"label": "Weak point", "value": "Pinned fights and blocked retreat routes remove the faction's economy edge."},
	],
	&"granmar": [
		{"label": "Opening", "value": "Buy fewer, stronger bodies and force the enemy to hit the line repeatedly."},
		{"label": "Power turn", "value": "Runeforge Hall adds Jarl-thanes and slow immunity to the front."},
		{"label": "Weak point", "value": "Expensive losses and slow rotations make bad positioning costly."},
	],
	&"pirust": [
		{"label": "Opening", "value": "Build around repair, range, and turret timing rather than raw bodies."},
		{"label": "Power turn", "value": "Steamworks unlocks Brassguard Sentinels and flattens counter bonuses."},
		{"label": "Weak point", "value": "Low cavalry and magic ratings make flanks dangerous if machines are isolated."},
	],
	&"houndar": [
		{"label": "Opening", "value": "Pair-train, swarm, and keep units close enough for pack math."},
		{"label": "Power turn", "value": "Den of Elders expands pack pressure through Alpha Pack Riders."},
		{"label": "Weak point", "value": "Area damage and forced splits break the proximity bonus."},
	],
}

const MUSIC_ROWS: Dictionary = {
	&"dardanor": [
		{"label": "Instrumentation", "value": "Low drum, restrained horn, and ordered brass cadence."},
		{"label": "Trigger color", "value": "Ulpian cues favor disciplined marches and banner raises."},
	],
	&"mirgath": [
		{"label": "Instrumentation", "value": "Hand drums, rasped chant, and reed drones."},
		{"label": "Trigger color", "value": "Daorson cues accelerate when wage pressure turns into a raid."},
	],
	&"verdant": [
		{"label": "Instrumentation", "value": "Wood flute, soft frame drum, and modal strings."},
		{"label": "Trigger color", "value": "Lothenor cues thin out under cover and bloom during ambushes."},
	],
	&"ashen": [
		{"label": "Instrumentation", "value": "Single bell, low strings, breath choir, and long rests."},
		{"label": "Trigger color", "value": "Velkun cues count deaths before they count victories."},
	],
	&"sahanar": [
		{"label": "Instrumentation", "value": "Plucked ud, hand percussion, and short rider calls."},
		{"label": "Trigger color", "value": "Idrisar cues stay in motion under raids and caravan turns."},
	],
	&"granmar": [
		{"label": "Instrumentation", "value": "Low voice, horn, frame drum, and stone-heavy downbeats."},
		{"label": "Trigger color", "value": "Edorath cues lengthen while the line holds under pressure."},
	],
	&"pirust": [
		{"label": "Instrumentation", "value": "Anvil pulse, muted brass, mill clack, and dry snare."},
		{"label": "Trigger color", "value": "Skadar cues click into meter when machines complete."},
	],
	&"houndar": [
		{"label": "Instrumentation", "value": "Drums, chorus, barked calls, and close harmony."},
		{"label": "Trigger color", "value": "Maugrad cues stack voices as packs gather."},
	],
}

const VAULT_POSTURES: Dictionary = {
	&"dardanor": "The Council voted by a thin margin to march. Templars under Sera Olwen hold the western road.",
	&"mirgath": "Bray Three-Tooth's throng crossed the Salt River three nights running. Daorson votes to push.",
	&"verdant": "Lothenor archives the Vault's reopening as a regrowth, not a wound. Grove-wardens watch the passes.",
	&"ashen": "Velkun priests count thirty-two new bells. Ashen takes no formal posture; the bells decide.",
	&"sahanar": "Sahanar sent thirty-four riders under House Idris's chairmanship. None returned. Fastest mobilization in two centuries.",
	&"granmar": "The clan-jarls debated nine days. The vote was unanimous to wait, then change of mind by sunrise.",
	&"pirust": "The ledger says hold. The lathe says ship. The Foundry shipped, then re-balanced the ledger.",
	&"houndar": "Maugrad's Pack-howlers gather. The Vault, they sing, was always theirs to find.",
}

const TOPIC_ROWS: Dictionary = {
	"The Old Crown": [
		{"label": "Core question", "value": "The Old Crown is the absent power every faction defines itself against."},
		{"label": "Inheritance", "value": "Dardanor keeps its law, Granmar keeps its garrisons, and Pirust keeps its foundry habits."},
		{"label": "Campaign hook", "value": "If the Vault returns a claimant, every current border becomes an argument again."},
	],
	"The Hollow Years": [
		{"label": "Break", "value": "Plague, revolt, and failed royal succession begin roughly Y -280."},
		{"label": "Survivors", "value": "Velkun's rites, Lothenor's archives, and Maugrad's songs all carry incompatible memories."},
		{"label": "Design role", "value": "The era explains why no faction treats monarchy as a clean solution."},
	],
	"The Eight Wars": [
		{"label": "Span", "value": "Nine major battles over roughly ninety years settle the present faction borders."},
		{"label": "Outcome", "value": "The wars do not create trust; they create exhaustion and enough maps to negotiate."},
		{"label": "Field echo", "value": "Skirmish maps sit on old roads, flood lines, passes, and border scars from those wars."},
	],
	"The Compact": [
		{"label": "Nature", "value": "The Compact is a practical border and movement code, not a peace treaty."},
		{"label": "Fault line", "value": "Maugrad hearings have not been honored for forty years, weakening the pact before the Vault opens."},
		{"label": "Match role", "value": "Factions fight under inherited clauses while visibly breaking the spirit behind them."},
	],
	"The Vault": [
		{"label": "Location", "value": "The Vault opens in Houndar territory, closest to Maugrad and the disputed interior."},
		{"label": "Trigger", "value": "Thirty-four Sahanar riders return no bodies and no banners after entering the site."},
		{"label": "Question", "value": "Its contents remain a campaign mystery; the war begins because every answer has a claimant."},
	],
	"Calendar": [
		{"label": "Y -280", "value": "Old Crown collapse and the start of the Hollow Years."},
		{"label": "Y 0", "value": "Compact begins after the Eight Wars exhaust the continent."},
		{"label": "Y 214", "value": "Vault unsealed in Houndar territory; the Year of Disquiet begins."},
	],
}


static func history_rows(faction_id: StringName) -> Array[Dictionary]:
	return _rows_for(HISTORY_ROWS, faction_id)


static func diplomacy_rows(faction_id: StringName) -> Array[Dictionary]:
	return _rows_for(DIPLOMACY_ROWS, faction_id)


static func tactics_rows(faction_id: StringName) -> Array[Dictionary]:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var faction: Dictionary = FactionCatalogScript.faction(normalized)
	var rows: Array[Dictionary] = [
		{"label": "Trait", "value": String(faction.get("trait", ""))},
		{"label": "Signature", "value": String(faction.get("signature", ""))},
	]
	rows.append_array(_rows_for(TACTIC_ROWS, normalized))
	return rows


static func music_rows(faction_id: StringName) -> Array[Dictionary]:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var faction: Dictionary = FactionCatalogScript.faction(normalized)
	var rows: Array[Dictionary] = [
		{"label": "Leitmotif", "value": String(faction.get("leitmotif", ""))},
	]
	rows.append_array(_rows_for(MUSIC_ROWS, normalized))
	return rows


static func capital_profile(faction_id: StringName) -> Dictionary:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var fallback: Dictionary = CAPITAL_PROFILES.get(&"dardanor", {})
	return (CAPITAL_PROFILES.get(normalized, fallback) as Dictionary).duplicate(true)


static func vault_posture(faction_id: StringName) -> String:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	return String(VAULT_POSTURES.get(normalized, VAULT_POSTURES.get(&"dardanor", "")))


static func topic_rows(topic_name: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in TOPIC_ROWS.get(topic_name, []):
		rows.append(row.duplicate(true))
	return rows


static func building_display_name(building_id: StringName) -> String:
	return String(BUILDING_NAMES.get(building_id, String(building_id).capitalize()))


static func requirement_text(unit_data: Dictionary) -> String:
	if unit_data.is_empty():
		return ""
	var parts: PackedStringArray = []
	var req: StringName = StringName(unit_data.get("requires", &""))
	if req == &"":
		parts.append("Keep")
	else:
		parts.append(building_display_name(req))
	var tower_count: int = int(unit_data.get("requires_towers", 0))
	if tower_count > 0:
		parts.append("%d Watchtower%s" % [tower_count, "" if tower_count == 1 else "s"])
	var tier3_tower_count: int = int(unit_data.get("requires_tier3_towers", 0))
	if tier3_tower_count > 0:
		parts.append("%d Tier 3 Watchtower%s" % [tier3_tower_count, "" if tier3_tower_count == 1 else "s"])
	return ", ".join(parts)


static func slot_label(slot_id: StringName) -> String:
	match slot_id:
		&"builder":
			return "Builder"
		&"melee":
			return "Melee"
		&"ranged":
			return "Ranged"
		&"cavalry":
			return "Cavalry"
		&"hero":
			return "Hero"
		&"signature":
			return "Signature"
	return String(slot_id).capitalize()


static func _rows_for(table: Dictionary, faction_id: StringName) -> Array[Dictionary]:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var rows: Array[Dictionary] = []
	for row: Dictionary in table.get(normalized, []):
		rows.append(row.duplicate(true))
	return rows
