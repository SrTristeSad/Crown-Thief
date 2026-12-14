# Factions — Design Doc

> **Status:** canonical runtime-facing faction brief. The playable build uses
> the eight faction ids in `FactionCatalog`; legacy ids such as `kingdom` and
> `horde` remain aliases only.
> Source-vector banners, code-built silhouette markers, producer markers, and
> faction skirmish and capital map links live in `FactionAssetCatalog`.
>
> **Originality rule:** names, lore, and visual identifiers are original.
> Archetypes (knights, nomads, undead, etc.) are generic and unencumbered;
> proper nouns and any direct allusion to specific copyrighted IPs are
> avoided. If something here drifts close to a known IP, rename it.

---

## Goals

1. **Eight factions, distinct silhouettes.** A player should know which
   faction they are looking at within one second by color + shape.
2. **Same counter triangle, different feel.** Every faction fields the
   four core archetypes — melee, ranged, cavalry/mobile, hero — plus a
   builder. Stats and a faction-specific *hook* make play asymmetric.
3. **Identical infrastructure.** Keeps, farms, mines, three producers,
   and watchtowers exist for everyone (re-tinted, optionally re-meshed).
   The faction's identity lives in the **roster + hook**, not in a new
   building tree.
4. **No copyrighted material.** No Tolkien/Blizzard/Games-Workshop names,
   no Star Wars references, no Marvel/DC characters. Generic fantasy
   archetypes are fine; specific brand names are not.

---

## Counter triangle (unchanged)

```
melee    >  cavalry
cavalry  >  ranged
ranged   >  melee
```

`BONUS_MULT = 1.75` ×damage when an attacker's archetype is strong
against the defender's. Heroes and builders sit outside the triangle.
Every faction's roster covers all three archetypes plus a hero plus a
builder — five unit slots minimum.

---

## The eight factions

For each faction below: **theme**, **color**, **roster**, **hook**,
and **rough strengths/weaknesses**. Runtime values are generated from
`FactionCatalog` and surfaced through `FactionDB`.

### 1. Dardanor

- **Theme:** disciplined civic federation; banners, plate armor, shield walls.
- **Color:** ivory + cobalt blue (`#e8e6da`, `#3b6db4`).
- **Roster:**
  - Builder: **Mason** — slow but sturdy.
  - Melee: **Footguard** — shield + arming sword. Solid, no surprises.
  - Ranged: **Longbow Marshal** — high accuracy, slow reload.
  - Cavalry: **Lance Knight** — heavy charge bonus on first hit.
  - Hero: **Captain-Lieutenant Aelric** — heal aura, Strike of the Line
    single-target damage.
- **Hook — Banner Discipline:** units within 8m of a friendly Footguard
  or any Dardanor hero get **+10% armor** (damage taken −10%). Stacks once.
  Encourages clumping into tight formations.
- **Strong vs.** swarm-style factions that rely on chip damage.
- **Weak vs.** mobility/AoE — formations get punished by area attacks.

### 2. Mirgath

- **Theme:** raider clans, bone fetishes, rough iron, fire pits. Legacy
  `horde` data resolves to this faction for old maps and tests.
- **Color:** rust red + scorched black (`#a13b29`, `#1f1614`).
- **Roster:**
  - Builder: **Drudge** — cheap, frail.
  - Melee: **Pit Reaver** — cleaves; bonus vs. clustered enemies.
  - Ranged: **Bone Slinger** — short range, fast reload, low damage.
  - Cavalry: **Tusker Rider** — boar mount, ignores regrown tree blockers.
  - Hero: **Warlord Kazran** — bloodlust aura (+50% damage 8s), hellfire
    AoE.
- **Hook — Throng Wages:** every Mirgath unit costs **20% less gold**
  but trains **15% slower**, and they collect **a small cut of any kill
  reward**. Aggressive economy that rewards staying on the front foot.
- **Strong vs.** static, expensive opposition.
- **Weak vs.** ranged kiting and tower lines — paper-thin individually.

### 3. Verdant

- **Theme:** forest wardens, druidic ritualists, antlered helms, bark
  shields. Humans + animals; **not** elves, no pointy ears, no bows of
  Lothlórien.
- **Color:** moss green + amber (`#3f6234`, `#c98c2e`).
- **Roster:**
  - Builder: **Grovekeeper** — regrows 50g tree props that block lanes.
  - Melee: **Thornblade** — bleeding strike, leaves DoT.
  - Ranged: **Briar Caster** — short-range thorn javelin.
  - Cavalry: **Stagrider** — fast, low HP, dodges first hit per fight.
  - Hero: **Heartwarden Sila** — entangle (root in radius), birdsong
    (reveals fog patch).
- **Hook — Forest Walk:** Verdant units inside any **tree cluster**
  (3+ trees within 6m) gain **+1m vision range and +15% move speed**.
  Trees become tactical terrain, not just decoration.
- **Strong vs.** factions that ignore terrain.
- **Weak vs.** open-map sieges — clear-cut their forests, neuter the
  hook.

### 4. Ashen

- **Theme:** death-worshipping zealots, ash-painted faces, bone fetters,
  reanimation rites. **Not** liches/Scourge — original branding.
- **Color:** violet + bone-grey (`#5a2f6e`, `#cbc4b4`).
- **Roster:**
  - Builder: **Censurer** — chants while building (faster build, drains
    own HP).
  - Melee: **Husk Bearer** — slow zombie-soldier hybrid; **respawns once**
    after death.
  - Ranged: **Pyre Lobber** — throws burning ash; AoE on impact.
  - Cavalry: **Pale Charger** — skeletal mount; passes through allied
    units without bumping.
  - Hero: **Caretaker Zeb** — life-drain attack, reanimate-corpse spell
    (turns 3 nearby corpses into temporary Husks).
- **Hook — Reaping Tithe:** when any unit (friend or foe) dies within 12m
  of an Ashen unit, the cultist gains **5% HP healed**. Late-game
  fights become self-sustaining.
- **Strong vs.** prolonged engagements, wars of attrition.
- **Weak vs.** quick-kill nukes (towers, hero AoE) — fights too short
  for the Tithe to matter.

### 5. Sahanar

- **Theme:** desert horse archers, scimitar dancers, bronze inlay. A
  cavalry-and-skirmisher culture; spiritual but not deity-specific.
- **Color:** sun-bronze + indigo (`#c79b3d`, `#314287`).
- **Roster:**
  - Builder: **Wayfarer** — fastest builder; can build at half-distance
    from keep (extends `BUILD_RADIUS_FROM_KEEP` for this faction only).
  - Melee: **Curved-blade** — fast attacker, low HP.
  - Ranged: **Horse Archer** — kites while moving (can fire while
    walking; everyone else stops to shoot).
  - Cavalry: **Dune Lancer** — base cavalry, baseline stats.
  - Hero: **Vizier Aman** — sandstorm (reveals 25m fog patch + slows
    enemies), mirage decoy.
- **Hook — Caravan Routes:** every Sahanar Wayfarer carries **+2
  gold/sec** while idle, and **+0.5 gold/sec** while moving. Their
  builders double as a portable economy. Encourages multiple builders.
- **Strong vs.** stationary defenses and slow factions.
- **Weak vs.** anti-cavalry compositions; paper armor across the board.

### 6. Granmar

- **Theme:** northern raiders, fur cloaks, antler helms, runes carved
  into shields. Tall, slow, hits like a glacier.
- **Color:** glacier white + slate (`#dceaf2`, `#3a4858`).
- **Roster:**
  - Builder: **Hearthward** — slow, very high HP; doubles as a fall-back
    melee unit (small attack).
  - Melee: **Berserk-skin** — slow, huge HP, hits hard.
  - Ranged: **Throwing-axe Caster** — short range, splash damage.
  - Cavalry: **Tundra Wolfback** — slow for cavalry; freezes target on hit
    (200ms stun).
  - Hero: **Jarl Vrenn** — hammerfall (knockback AoE), ice-aura (slows
    enemies in 6m).
- **Hook — Cold Endurance:** Granmar units regenerate **+1 HP/sec**
  out of combat. They never need to retreat to a healer — given a moment,
  they're full again. But every Granmar unit costs **+25% gold** and
  trains **+30% slower**, so you commit hard with what you have.
- **Strong vs.** sustained head-on fights, sieges.
- **Weak vs.** mobility — they can't catch Sahanar, can't dodge a
  bombard.

### 7. Pirust

- **Theme:** mountain artisans, geared automata, alchemical brass.
  Engineers, not dwarves — short isn't a faction trait, **mechanical**
  is.
- **Color:** bronze + soot (`#9a6b35`, `#2a221b`).
- **Roster:**
  - Builder: **Cog-tinker** — instantly deploys the first two team
    watchtowers inside the normal build radius; later towers use the
    regular builder walk.
  - Melee: **Hammerwright** — heavy infantry; hits like a bell.
  - Ranged: **Crank Bowyer** — slow but very high single-shot damage.
  - Cavalry: **Steam Walker** — bipedal walker; medium speed, splash
    damage on kill.
  - Hero: **Foundress Ilta** — repair-burst (full HP to nearest building
    on cooldown), overdrive (+50% nearby allied attack speed 6s).
- **Hook — Mechanical Frame:** Pirust units **don't take counter-
  triangle penalties** (no ×1.75 against them) but **also don't deal**
  the bonus damage. They fight on flat math. Their **Foundress's repair-
  burst also restores 25% HP to mechanical units**, not just buildings.
- **Strong vs.** hard-counter compositions (counter math doesn't bite).
- **Weak vs.** sheer numbers — math is flat, but throughput still wins.

### 8. Houndar

- **Theme:** beastfolk (mixed mammalian — boarkin, foxkin, cervids).
  **Not** gnolls / kobolds / specifically licensed beastfolk; original.
  Pack tactics, rapid breeding, raid culture.
- **Color:** umber + ochre (`#7a4a2a`, `#c89c4a`).
- **Roster:**
  - Builder: **Pup-handler** — *trains* builders 2-at-a-time when
    queued (one click queues a pair).
  - Melee: **Tooth-and-claw** — bites; bleed DoT; faster than other
    melee.
  - Ranged: **Stone-thrower** — short range, very fast reload.
  - Cavalry: **Ridgeback** — wolf-mounted; pack-bonus damage.
  - Hero: **Pack-mother Vona** — howl (allies in 12m get +25% move
    speed for 6s), feral leap.
- **Hook — Pack Bonus:** every Houndar unit gains **+10% damage per
  friendly Houndar within 4m**, capped at **+50%** (5 stacks). Solo,
  they're weakest in the game; in a pack of 5+, they outdamage almost
  anyone.
- **Strong vs.** factions that fight in scattered formations.
- **Weak vs.** AoE — bunching them up is suicide against Pyre Lobbers,
  Hellfire, Sandstorm.

---

## Signature units

Every faction gets a **single elite unit** behind a building **upgrade**.
Think Rohirrim or Mirkwood Archers — flavor-defining, expensive, fewer
in number, and the win-condition stack of the faction. Without their
signature unit a faction is "fine"; with it, it has a real identity.

### Gating

- Signature units sit on the existing tier ladder above tier 2. Their
  unit dict carries `requires = &"<upgraded_producer_id>"` (mirroring
  the cavalry/hero tier-2 gate).
- The producer building can be **upgraded** in-place (mechanic mirrors
  tower tier): pay a gold cost at the producer, no rebuild, the building
  swaps id (`barracks` → `sanctified_barracks` for Dardanor, etc.). Once
  upgraded, the producer trains both its regular tier-1 melee/ranged/
  cavalry **and** the faction signature unit.
- Each upgrade costs **400 gold**, takes **15s**, raises producer max
  HP to `1.5×`, and is one-way per building (no downgrade).

### Per-faction signature

| Faction   | Signature unit          | Trains at        | Upgrade name        | Trait                             |
|-----------|-------------------------|------------------|---------------------|-----------------------------------|
| Dardanor  | **Sunward Templar**     | barracks         | Sanctified Barracks | +50% damage to Ashen + undead     |
| Mirgath   | **Skull-paint Berserker** | barracks       | Bone Forge          | Frenzy: +50% atk speed under 50%HP|
| Verdant   | **Thornwoven Hunter**   | archery          | Greenheart Chapel   | Camouflaged when idle in forest   |
| Ashen     | **Bone Reaver**         | barracks         | Crypt Reliquary     | On death → spawns 2 Husk Bearers  |
| Sahanar   | **Falcon Rider**        | stable           | Wind Stables        | Fires at full move speed, +range, +reveal |
| Granmar   | **Glacier-bound Jarl-thane** | barracks    | Runeforge Hall      | Knockback on hit, slow-immune     |
| Pirust    | **Brassguard Sentinel** | stable           | Steamworks          | Heavy splash, +200% HP            |
| Houndar   | **Alpha Pack Rider**    | stable           | Den of Elders       | Pack bonus radius 8m, cap +75%    |

### Stats target

Tier-1 units are 60–110 HP, 9–14 damage, 50–250 gold. Signature units
sit at:

- **HP:** 220–320 (≈3× a line trooper)
- **Damage:** 24–36 (≈2× a line trooper)
- **Cost:** 350–500 gold
- **Train time:** 16–22 s
- **Cap per side:** none, but the upgrade gates the supply.

### Examples in detail

#### Dardanor — Sunward Templar
Heavy white-and-gold plated knights with two-handed maces. **HP 300,
DMG 30, range 1.8, cooldown 1.4, speed 4.6.** When attacking targets of
faction `ashen` or archetype `undead`, deals **+50% damage**. Synergizes
with Captain's heal aura.

#### Mirgath — Skull-paint Berserker
Bone-and-warpaint shock infantry with twin axes. **HP 220, DMG 24,
range 1.5, cooldown 1.2, speed 5.2.** Below **50% HP** enters Frenzy:
**+50% attack speed** for the rest of the unit's life. Mirgath leans
into the fragile-but-deadly identity even at the elite tier.

#### Verdant — Thornwoven Hunter
Cloaked archers with thorn-tipped longbows. **HP 240, DMG 32, range
13.0, cooldown 1.7, speed 4.2.** While **idle and within a tree cluster**
(reuses Forest Walk's proximity check), the Hunter is **invisible to
enemies** — they don't appear on the enemy view or minimap until they
fire or move outside the cluster. Pairs with Verdant's terrain hook.

#### Ashen — Bone Reaver
Hulking armored corpse with chained gauntlets. **HP 320, DMG 28, range
1.6, cooldown 1.4, speed 4.5.** When the Reaver dies, it spawns **2
Husk Bearers** at the death site (free, on the Ashen team). Cap to one
spawn cycle (the spawned Husks die normally).

#### Sahanar — Falcon Rider
Falconer on a swift courser, composite recurve bow. **HP 240, DMG 26,
range 12.0, cooldown 1.3, speed 8.0.** Like Horse Archers but **longer
range and identical damage at full move speed**. Frees the player from
ever stopping; ideal for kiting against Granmar and Mirgath.

#### Granmar — Glacier-bound Jarl-thane
Antlered berserker with a runic two-handed hammer. **HP 320, DMG 36,
range 1.8, cooldown 1.6, speed 4.0.** Every hit applies **knockback**
(small impulse on the target's `velocity`, breaks formations). The
Jarl-thane is **immune to slow / freeze / root** effects (ignores
incoming `move_speed_mult` < 1).

#### Pirust — Brassguard Sentinel
Steam-driven heavy walker, riveted plates. **HP 280 (Mechanical), DMG
30 splash 3m, range 1.6, cooldown 1.6, speed 5.0.** Splash 3m at 50%
falloff. Already enjoys the faction's flat counter-math hook; this unit
is the apex of that strategy.

#### Houndar — Alpha Pack Rider
Largest of the Ridgebacks, pack alpha. **HP 240, DMG 26, range 1.6,
cooldown 1.2, speed 7.0.** Pack-bonus **radius doubles to 8m** and the
**cap rises to +75%** (8 stacks of +10%). Force-multiplier for an
already-swarm faction.

### Implementation footprint

- `FactionCatalog` / `FactionDB` — eight upgraded producer entries
  (`sanctified_barracks`, `bone_forge`, `greenheart_chapel`, …) are
  generated as `KIND_PRODUCER` buildings with upgrade metadata.
- `FactionCatalog` — eight signature units are implemented and each
  carries `requires = &"<upgraded_producer_id>"`.
- `FactionCatalog` / `FactionDB` — all 32 documented heroes are runtime
  units exposed from the Keep. Cheap heroes unlock from their documented
  first producer, late heroes unlock from the upgraded producer, and
  ultimate heroes add the documented tower gate.
- `FactionDB.producer_units` — upgraded producers return both their base
  archetype unit and the signature unit; HUD filters by `unit_unlocked()`
  so locked entries grey out until the upgrade completes.
- `Building` — `upgrade_producer()` mirrors tower upgrades: spend 400g,
  run a 15s timed state, swap `building_id`, refresh visuals, and bump
  max/current HP by the same 1.5× ratio.
- `AI` — faction build/wave profiles are keyed per canonical faction;
  once barracks+archery+stable are finished, the AI upgrades its
  signature producer when it has spare gold. Signature units are weighted
  into `_train_from_producers` like other unlocked options.
- Visuals — `assets/factions/<id>/banner.svg` stores the generated source
  vector for each canonical banner. `FactionAssetCatalog` assigns every
  faction a named unit silhouette marker and upgraded-producer marker, and
  `Unit` / `Building` build those markers into the code-generated meshes.

### Win condition pressure

Signature units are the late-game answer to a stalled match. They are
expensive enough that you can't open with them, but they reset who's
winning when they land. Tower stacks and tier-2 cavalry trade evenly;
six Sunward Templars or four Glacier-bound Jarl-thanes do not.

---

## At-a-glance matrix

| Faction  | Alignment   | Color        | Hook                              | Signature unit            | Plays like        |
|----------|-------------|--------------|-----------------------------------|---------------------------|-------------------|
| Dardanor | good        | white-blue   | Banner Discipline (-10% taken)    | Sunward Templar           | Solid, formation  |
| Mirgath  | evil core   | rust-black   | Throng Wages (cheap, slow train)  | Skull-paint Berserker     | Aggro economy     |
| Verdant  | good        | moss-amber   | Forest Walk (terrain bonus)       | Thornwoven Hunter         | Ambush + map ctrl |
| Ashen    | evil core   | violet-bone  | Reaping Tithe (heal on kill)      | Bone Reaver               | Attrition         |
| Sahanar  | evil ally   | bronze-indigo| Caravan Routes (mobile economy)   | Falcon Rider              | Mobile harass     |
| Granmar  | good        | white-slate  | Cold Endurance (+1 hp/s, costly)  | Glacier-bound Jarl-thane  | Slow tank         |
| Pirust   | good        | bronze-soot  | Mechanical Frame (flat counters)  | Brassguard Sentinel       | Mid math + turrets|
| Houndar  | evil ally   | umber-ochre  | Pack Bonus (+10%/ally up to +50%) | Alpha Pack Rider          | Swarm             |

---

## Runtime implementation notes

The playable Eight now live in the catalog, runtime hook, core-roster,
scripted-AI, producer-upgrade, faction-research, signature-unit, hero
unlock, core hero-power, non-core hero-power, and generated source-asset
layers. Real LAN soak execution, AI-vs-AI soak execution, and final
animation/audio production remain release gates outside static code work.

1. **`FactionCatalog`** — canonical ids are `dardanor`, `mirgath`,
   `verdant`, `ashen`, `sahanar`, `granmar`, `pirust`, `houndar`.
   Legacy ids (`kingdom`, `argent`, `horde`, `iron`, and old long slugs)
   normalize through aliases only.
2. **`FactionDB`** — runtime data is generated from `FactionCatalog`.
   Every canonical faction has a builder, melee, ranged, cavalry, four
   documented heroes, signature roster entry, upgraded signature producer,
   and documented producer research table.
3. **Hooks** — implemented code paths per faction:
   - Dardanor Banner Discipline → `Unit._incoming_damage_after_faction_hooks`
     damage-taken multiplier sourced from nearby Footguards and heroes.
   - Mirgath Throng Wages → cost/train_time multipliers in catalog composition
     and a fixed kill-gold hook in `Unit._award_kill_xp`.
   - Verdant Forest Walk → vision/move-speed bumps when the unit's
     `global_position` is near tree props (cheap proximity scan).
   - Verdant Grovekeeper Regrown Tree → contextual 50g build command;
     creates a `trees`/`regrown_trees` prop with navigation obstacle,
     tree-blocker collision, Forest Walk/camouflage eligibility, and
     match-save persistence.
   - Ashen Reaping Tithe → `Unit._die` emits a death event position;
     nearby Ashen units heal.
   - Sahanar Caravan Routes → builder ticks gold at idle and moving rates.
   - Granmar Cold Endurance → `_physics_process` HP regen when
     `attack_cooldown_left == 0` and `state == STATE_IDLE` for ≥2s, plus
     catalog cost/train-time penalties.
   - Pirust Mechanical Frame → `FactionDB.damage_after_bonus` early-
     out when attacker or defender faction is `pirust`.
   - Pirust Cog-tinker turret deployment → first two team watchtowers
     placed by `cog_tinker` spawn instantly inside normal build radius;
     later towers fall back to regular builder walk.
   - Mirgath Tusker tree bypass → Tusker Riders skip the regrown-tree
     blocker collision layer that normal units use.
   - Houndar Pack Bonus → 4m proximity scan in `_perform_attack`.
   - Houndar Pair-training → `pup_handler` Keep training queues two
     builders for 75g through `FactionDB.unit_train_*` helpers.
4. **Core roster mechanics** — `scripts/tests/core_roster_mechanics_probe.gd`
   covers Thornblade/Tooth-and-claw bleed, Pit Reaver cleave, Throwing-axe
   and Pyre Lobber splash, Pyre burn DoT, Husk Bearer one-time rebirth,
   Horse Archer moving fire, Tundra Wolfback freeze, Steam Walker kill
   splash, Jarl-thane slow/freeze/root immunity, and Wayfarer extended
   placement radius.
5. **Signature runtime** — upgraded producers unlock the eight signature
   units. Unit hooks implement Sunward anti-Ashen damage, Skull-paint
   Frenzy, Thornwoven camouflage, Bone Reaver split, Falcon moving fire
   plus passive reveal, Jarl-thane knockback, Brassguard splash, and
   Alpha Pack radius/cap.
6. **Hero powers** — `scripts/tests/hero_power_runtime_probe.gd` covers the
   first runtime pass for all eight core heroes: Dardanor heal/Strike,
   Mirgath Bloodlust/Hellfire, Verdant Entangle/Birdsong reveal, Ashen
   Life-Drain/Reanimate, Sahanar Sandstorm/Mirage, Granmar Hammerfall/Ice
   Aura, Pirust Repair-Burst/Overdrive, and Houndar Howl/Feral Leap.
7. **Late hero unlocks** — `scripts/tests/late_hero_unlocks_probe.gd`
   covers all four documented heroes per faction. Keeps expose every hero;
   core heroes are open immediately, cheap heroes require their documented
   first producer, late heroes require the faction upgraded producer, and
   ultimate heroes require that producer plus either two finished
   Watchtowers or, for Dardanor, a Tier 3 Watchtower.
8. **Non-core hero powers** — `scripts/tests/non_core_hero_power_runtime_probe.gd`
   covers power catalog coverage for every documented hero plus runtime
   smoke for new reusable kinds: train-speed rally, summons, damage+root,
   damage-taken mark, global fire-while-moving, Ash-Voice attack/move slow,
   self-speed, and scout passive speed/vision. Doc-exact late-hero edges
   are covered by `scripts/tests/hero_edge_cases_probe.gd`: armor pierce,
   dispels, Walking Oak blockers, once-per-match ultimates, counter
   immunity, max pack pressure, and level-3 path blockers.
9. **Faction research** — `FactionCatalog.TECH_UPGRADES` carries the
   documented upgrade rows for all eight factions. Producers spend gold,
   enter timed research, record completions on `Player.researched_techs`,
   and apply matching effects to alive and future units. Runtime hooks cover
   generic HP/damage/range/reload/speed effects plus special hooks for charge
   first-hit damage, first-attack dodge, XP gain, moving-fire accuracy,
   bleed/splash/freeze/frenzy/immunity/counter-bonus scaling, Thornwoven
   camouflage radius, Bone Reaver extra Husk split, and Houndar pack bonus
   scaling. Covered by `scripts/tests/faction_tech_upgrades_probe.gd` and
   `scripts/tests/faction_tech_effect_keys_probe.gd`.
10. **AI** — `ai_controller.BUILD_ORDERS` and `WAVE_TABLES` are keyed by
   canonical faction id, with all eight factions getting explicit economy,
   producer, defense, and wave priorities. Legacy ids normalize through
   `FactionDB` before profile lookup. The AI upgrades one signature
   producer after core production is online, researches available faction
   techs at finished producers, trains signatures through unit `ai_weight`,
   and trains distinct unlocked Keep heroes by highest affordable cost.
   `scripts/tests/faction_balance_matrix_probe.gd` adds a deterministic
   static guardrail for final-wave shape, cost, power, and >60% projected
   dominance outliers. `scripts/tests/ai_vs_ai_balance_soak_probe.gd`
   runs every ordered non-mirror faction pairing on `forest_crossing`,
   attaches real AI controllers, enforces the same >60% field win-share
   outlier ceiling, and emits `[AI_BALANCE_REPORT]` JSON;
   `scripts/tests/ai_vs_ai_balance_coverage_probe.gd` pins that soak
   harness contract for static review.
11. **Visuals/assets** — `FactionAssetCatalog` connects canonical ids,
   renamed capitals, skirmish/capital map links, material tags, `assets/factions/<id>/banner.svg`,
   unit silhouette markers, upgraded-producer markers, and audio preview
   status. `Unit` and `Building` consume the named markers so silhouettes
   are no longer only palette swaps.
12. **Maps** — `players[].faction` in map JSON already accepts any string
   that resolves in `FactionDB`. `MapCatalog` adds one code-built asset set
   per built-in climate map so `MapWorldBuilder` can pick sky, ambient, and
   ground colors from catalog data. The map editor still spawns units and
   buildings by id instead of faction-specific palette rows, while prop
   buttons come from `MapData.PROP_IDS` so every supported map asset is
   placeable. Capturable map objectives are first-class map objects now:
   `MapObjective` covers the documented neutral watchtowers, fire-pits,
   mossy ruins, oases, brass-pipe ruins, and clan-cairns as `vision`,
   `income`, `morale`, or `forward_base` points, with ownership/progress
   persisted by `MatchSave`.

The work splits cleanly into **data** (factions+units+rosters) and
**hooks** (per-faction code). Data first lets every new faction be
playable on stats alone; hooks land one at a time after.

---

## Release notes / remaining gates

- **Mirror match policy:** allowed at the data/session layer. `MultiplayerState`
  returns a lobby warning when both human players pick the same faction; `Unit`
  and `Building` add a named `TeamOverlay` mesh pass using
  `GameState.team_overlay_color(team)` so same-faction armies still read by
  side.
- **Faction balance pass:** numbers above are first-pass budgets. The static
  matrix probe catches obvious final-wave budget and projected dominance
  drift; run `scripts/tests/ai_vs_ai_balance_soak_probe.gd` at fixed
  difficulty/time scale to collect real AI-vs-AI win-rate reads. Adjust
  outliers (>60% win rate against the field) until the matrix is roughly even.
