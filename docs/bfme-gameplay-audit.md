# BFME Gameplay Audit — Banners of the Eight

**Date:** 2026-06-11 · **Benchmark:** LOTR Battle for Middle-earth 1/2 gameplay pillars (original IP — mechanics benchmark only, no IP echo per `Game.md` §8).
**Scope:** full codebase (~38k lines GDScript, Godot 4.6) — units/combat, economy/buildings, faction data, multiplayer/lockstep, AI, maps/nav/fog, UI/audio/FX.
**Companion:** the actionable task list lives in [`plans/bfme-gameplay-todo.md`](plans/bfme-gameplay-todo.md).

Confidence labels: **[confirmed]** = verified directly in source during this audit. **[reported]** = flagged by subsystem audit, needs a verification probe before acting on the specific claim.

---

## 1. Executive summary

The project is much further along than "scaffold": a full single-player skirmish loop works end-to-end (menu → setup → match → results), with 8 genuinely asymmetric factions, 32 heroes with runtime powers, faction power tracks (the spellbook analog), tech research, worker economy, custom A* navigation, fog of war, save/load, LAN lockstep plumbing, a map editor, and ~70 headless probes guarding it all.

What it is **not yet** is BFME. The single biggest structural gap is that **combat has no middle layer**: individual units with a 3-way counter triangle on one end, rich hero powers on the other — but no battalions, no veterancy, no stances/formations, no siege archetype, no armor/damage-type matrix, no cavalry charge, no garrison, no walls. BFME's feel lives in exactly that middle layer. The second major gap: the **AI never uses any power or hero ability and runs at Normal difficulty no matter what the player picks** (a confirmed one-line wiring bug). Third: the **LAN lockstep is structurally correct but sits on a non-deterministic foundation** (Godot RVO avoidance), so the release-gate "real LAN soak without desync" is unlikely to pass as-is.

Verdict in one line: **excellent engine room, hollow midgame** — the systems that make a BFME match *feel* like BFME (battalions, ranks, sieges, stances, hero respawn) are the remaining work, and the codebase's data-driven catalog architecture is well-shaped to receive them.

---

## 2. What we have

### 2.1 Factions & data (strong)
- 8 factions, each: 1 builder, 3 core combat units (melee/ranged/cavalry), 1 signature unit behind an upgraded producer, 4 heroes (core / cheap / late / ultimate), 5-power faction track, faction tech tree. Canonical data in `scripts/data/faction_catalog.gd`, runtime API in `scripts/globals/faction_db.gd`.
- All 8 faction passives implemented in runtime code and probed (`faction_hooks_probe.gd`): Dardanor banner discipline (−10% dmg taken near hero/Footguard), Mirgath throng wages (0.8× cost, 1.15× time, +5g per kill), Verdant forest walk (+15% speed/+1 vision in tree clusters, Thornwoven camouflage), Ashen reaping tithe (heal on nearby deaths) + Husk rebirth + Bone Reaver split, Sahanar caravan gold (Wayfarer idle/moving income) + Falcon fire-on-move, Granmar cold endurance regen + Jarl-thane knockback/status immunity, Pirust flat counter math (`faction_db.gd:456`) + Cog-tinker instant turrets + Brassguard splash, Houndar pack damage (+10%/ally, cap +50%; Alpha 8 m/+75%) + pair-training.
- Counter system: melee > cavalry > ranged > melee at ×1.75 (`faction_db.gd:30-37`) **[confirmed]**.
- Heroes: XP on kills (+assist share within 30 m), max level 3 (+25% dmg / +20% HP per level, `faction_db.gd:51-52`), 26 runtime power kinds, ~40 power entries, per-hero cooldowns. Unlock gates data-driven (producer / upgraded producer / tower gates), probed for all 32 heroes.
- Faction powers (spellbook analog): 5 per faction incl. once-per-match ultimate; points earned from kills (+1/kill, `game_state.gd:156`), gathered gold (1 pt per 200 g, `game_state.gd:121-125`), and passive time accrual **[confirmed — an earlier sub-audit claiming "manual only" was wrong]**; F1–F5 hotkeys, `power_targeter.gd` ground targeting, HUD power bar.

### 2.2 Economy & buildings (functional, intentionally non-BFME)
- Single resource (gold). Worker-driven harvesting: builder fills 20 cargo at Farm/Mine, deposits at nearest finished Keep (`building.gd:1114-1149`). No passive trickle (`_economy_tick()` is a dead stub, `building.gd:592`). This is a **documented deliberate choice** (`Game.md` §7) — different from BFME's passive farms, fine as designed.
- Freeform placement inside keep radius 60 (Sahanar ×1.5), footprint validation, builder walks to site, BFME-style stepped construction rise, repair, rally points, training queues (cap 8) with batch training.
- Producer upgrades (8 signature producers), tower tiers 1→3 (damage ×1.0/1.8/3.0), per-faction tech research applied to alive + future units.

### 2.3 Combat core (works, shallow)
- State machine in `unit.gd` (3,515 lines): IDLE/MOVE/ATTACK_MOVE/ATTACK/DEAD/BUILD/REPAIR/HARVEST. Plain move disengages; attack-move auto-acquires at 1.5× range; stop command. Status effects (bleed/burn/freeze/root/buffs), splash/cleave variants, instant-hit damage (no projectiles).
- Squads: `squad_id` spawn grouping + click-selects-whole-squad (`command_controller.gd:167-172`) — a selection convenience, **not** a battalion entity.

### 2.4 Maps, nav, fog
- 10 maps (8 skirmish + 2 authored capital variants: ulpian_capital, daorson_warseat), JSON schema v1 (validated, size 80–220 m), climate-themed world builder (HDRIs, ~20 procedural prop types, landmark GLBs), in-game map editor usable end-to-end (palette, validate, playtest, save to `user://maps/`).
- Navigation: custom AStar3D grid (1 m cells, 4-connected, Bresenham LOS string-pull, `nav_system.gd`), dynamic obstacle enable/disable on building place/destroy, plus NavigationAgent3D RVO for local avoidance.
- Fog of war: 0.2 s tick, per-source vision radii, minimap integration. No shroud memory (revealed enemy buildings vanish when vision is lost).

### 2.5 Multiplayer & persistence
- 1v1 LAN lockstep: 20 Hz ticks, 2-tick input delay, tick-indexed command envelope, deterministic same-tick ordering (tick→team→sequence→checksum), comprehensive `simulation_checksum()`, 1 s sync heartbeats, desync lock + copyable report overlay, pause-on-not-ready enforced in three layers, UDP lobby discovery, joiner auto-reconnect, rejoin resync via snapshot request/ack.
- Save/load: 3 slots, snapshot covers units/buildings/timers/queues/tiers/techs/hero XP/cooldowns/regrown trees/stats; LAN remote-resume with digest validation.

### 2.6 AI
- Scripted per-faction build orders + timed wave tables (8 personalities, e.g. Mirgath rushes barracks, Pirust fortifies with 3 towers + 2 mines), harvester dispatch, repair, hero training, producer upgrades, tech cycling, fair economy (handicap trickle, no resource cheat). Difficulty profiles Easy/Normal/Hard exist in `ai_controller.gd:23-45`.

### 2.7 UI, audio, FX
- Modular HUD (15 panels post-v0.3 refactor, `hud.gd` orchestrator ≤590 lines): top bar, build panel, selection panel (queue/research/hero cooldowns), minimap (CPU-drawn, camera-bounds aware, viewport rect, click-to-pan), alerts ticker, faction power bar, tech overlay, pause/end/desync/help/settings overlays.
- Controls: drag/shift/double-click selection, Ctrl+1-9 control groups, attack-move (X), stop (S), camera pan/rotate/zoom/edge-scroll **[confirmed — `rts_camera.gd:7`]**.
- App flow: main menu → faction select → war room (turn loop: treasury income, region pins, launches tactical battles) → skirmish setup (LAN host/join, presets, previews) → loading → match → results (real match stats). Codex + Banners lore screens fed by `faction_lore_catalog.gd`.
- Audio: `AudioDirector` with 8 leitmotif profiles + 16 event cues — all **procedural placeholder tones**; exactly one recorded asset (`assets/audio/Before_the_Fallen_Spire.mp3`, currently unmapped to any cue).
- VFX: hit spark, muzzle flash, damage numbers, command pings (3 colors), motion trails, build-complete dust — all wired, self-cleaning.

### 2.8 Test culture (exceptional for an indie RTS)
- ~70 headless probes + release checklist (`docs/v1-release-checklist.md`) covering faction data integrity, hooks, hero powers, lockstep contracts, save/load round-trip, HUD behavior, memory churn, AI-vs-AI 56-matchup balance soak with win-share guardrails.

---

## 3. What's right

1. **Catalog-first, text-first architecture.** All gameplay data in code catalogs (no `.tres`, no hand-built scenes), diffable and agent-friendly. Adding a unit/tech/power is a data edit, and probes catch drift. This is exactly the right shape for the remaining BFME feature work.
2. **Faction asymmetry is real, implemented, and tested** — not promised-in-docs vaporware. Every passive, signature mechanic, and hero kit has runtime code and a probe.
3. **The BFME skeleton is present**: counter system, hero leveling + powers, spellbook-style faction powers earned from combat/economy, signature units behind tech, fog, keep-destruction win condition, per-faction AI personalities, leitmotif-per-faction audio design.
4. **Probe-gated development** with a release checklist that explicitly distinguishes static checks from runtime gates. Rare discipline; keep it.
5. **Deliberate scope honesty** in `Game.md` §7 (V1 = 1v1 skirmish, no campaign/naval/diplomacy) — the gaps below are mostly *within* the declared scope, not scope creep.
6. **Custom A* + string-pull nav** sidesteps Godot navmesh fragility; the recent obstacle-registration and stall fixes (commits a9c7379, cbeee06) landed in the right layer.

---

## 4. What's wrong

### 4.1 Confirmed bugs
| # | Severity | Where | Issue |
|---|----------|-------|-------|
| W1 | **Critical** | `game_setup.gd` `_build_ai()` (~line 172) | Sets `ai.difficulty = 1.0` (a float; no such tuning field semantics) and **never sets `ai.difficulty_level`** — Easy/Hard profiles (`ai_controller.gd:23-45`) are unreachable from the UI. Every skirmish runs Normal. The skirmish setup difficulty choice is cosmetic. |
| W2 | **Critical (scope contradiction)** | nowhere | **No hero respawn exists.** `Game.md` §7 explicitly puts "hero permadeath" out of scope ("heroes respawn at the keep"), but no respawn/revive code path exists anywhere in `scripts/` — heroes die permanently. Doc and code directly contradict on a V1 item. |
| W3 | High | whole movement stack | **RVO avoidance (NavigationAgent3D) is non-deterministic** while the LAN design is lockstep + checksums. Crowded fights will diverge positions → checksum mismatch → desync lock (which is detection-only; no mid-match resync exists). The `lan_deterministic_soak_probe` runs a **single peer**, so this is invisible to the current gate. |
| W4 | High | `ai_controller.gd:740, 626, 559, 463` | AI mutates units/buildings directly (`attack_move_to`, `enqueue_unit`, `start_build`, `start_harvest`) instead of submitting through `CommandBus`. Moot today (AI disabled in LAN) but it forks the command architecture, makes AI actions invisible to command history/checksums, and blocks any future co-op-vs-AI. |
| W5 | Medium | `ai_controller.gd:637-638` | AI uses unseeded `randi()`/`randf()` for training picks — breaks reproducibility of AI-vs-AI balance soaks and any future deterministic replay. |
| W6 | Medium | `unit.gd:160` | `PATH_TRACE_ENABLED := true` — debug path logging on by default in every build. |
| W7 | Medium | `command_bus.gd`, `multiplayer_state.gd`, `match_save.gd`, `lobby_discovery.gd` | `_stable_string()` checksum serializer duplicated 4×; dictionary keys are sorted but **array order is taken as-is**, and several checksum inputs come from `get_nodes_in_group()` whose order is not a cross-machine guarantee. |
| W8 | Low | `building.gd:592` | `_economy_tick()` dead stub never called (removed 2026-06-11). ~~map JSON `instant` flag unused~~ — CORRECTION: `instant` is consumed (`map_world_builder` → `Building.setup(id, team, instant)`); the original claim was wrong. |
| W9 | Low | `unit.gd:1019` | Facing uses `lerp_angle(..., 0.2)` per physics frame — frame-rate-coupled rotation speed. |
| W10 | Medium | `hud.gd:243` | Buildable structure list hardcoded (`farm/mine/barracks/archery/stable/tower`) instead of derived from `FactionDB.buildings()` — silently wrong the moment any faction's building set diverges. |

### 4.2 Reported by sub-audits — verify before fixing
- `unit.gd` `_tick_status_effects()` early-returns mid-iteration when DoT kills the unit (stale remaining effects); area/splash damage may lack `is_instance_valid()` re-checks between group query and apply; tech damage multipliers reportedly stack without caps; `data.duplicate()` on hero level-up is shallow. None of these have probes; all are in the hottest file in the repo.
- `building.gd:399-409` `_refresh_tier_mark()` partial null-guarding; producer-upgrade visual refresh path untested.
- Desync overlay path, rejoin flow, and LAN save-resume have **never been exercised by two real peers** — all probes are single-process contract checks.
- Hero "power formula" balance probe and matchup guardrails are static math, not simulated combat (acceptable, but don't mistake them for balance evidence).

### 4.3 Design-level wrongness (works as coded, wrong vs intent)
- **War room is thinner than `Game.md` promises**: turn loop does treasury income and label refresh (probed), but "deterministic regional garrison pressure" is skeletal, and there is **no strategic-layer persistence** — war room state resets every visit.
- **Match objective chips in the HUD top bar are hardcoded fiction** ("Hold the line", "Reach Tier II") with no link to actual win conditions (`hud_top_bar.gd:255-282`).
- **Help overlay keybinds are hardcoded strings**, not read from `InputMap` — will silently lie if bindings ever change; there is no rebinding UI.
- **AI never casts a single hero power or faction power**, never retreats, never harasses — it trains heroes whose abilities then rot. Combined with W1, the shipped opponent is one-difficulty, no-powers, single-target (enemy keep only).

---

## 5. What's missing vs BFME

| BFME pillar | Status here | Gap size |
|---|---|---|
| **Battalions/squads as entities** (formation slots, shared HP bar, squad XP, banner-carrier upgrade) | `squad_id` click-grouping only | **Large — the defining BFME gap** |
| **Unit veterancy** (rank chevrons, stat growth) | Heroes only (cap lvl 3); regular units never grow | Large |
| **Command points / population cap** | None — only the 8-slot training queue throttles army size | Medium (one system) |
| **Hero respawn at fortress** | Missing despite being in V1 scope (W2) | Medium |
| **Stances** (aggressive/defensive/hold ground) | None | Medium |
| **Formations** (line/wedge…) | Group-move offsets only (`command_bus` formation offsets) | Medium |
| **Siege archetype** (catapults/rams; buildings resist non-siege) | No siege units at all; any unit razes buildings at full damage | **Large** |
| **Armor classes × damage types** (slash/pierce/siege/fire/magic/crush) | 3-archetype triangle ×1.75 only | Large (pairs with siege) |
| **Cavalry charge/trample** | Only Jarl-thane hero knockback | Medium |
| **Garrisoning** (towers/buildings) | None | Medium |
| **Walls & gates as gameplay** | Keep gate is decorative mesh | Medium-Large |
| **Capturable neutrals / creep lairs** (inns, outposts, signal fires) | None on any map | Medium |
| **Fog shroud memory** (remember seen terrain/buildings) | None — buildings blink out of fog | Small-Medium |
| **Projectiles** (dodgeable arrows, visible volleys) | Instant-hit damage | Small (feel/polish) |
| **Target leashing** (pursuit gives up) | Infinite pursuit | Small |
| **Power-point UI feedback** (BFME spellbook ding/progress) | Points accrue (kills/gold/passive) but earn-rate is invisible mid-match | Small |
| **Replays** | InputLogger + deterministic lockstep exist; no record/playback | Medium (cheap win once determinism lands) |
| **AI uses powers/heroes, harasses, retreats, adapts** | None of the four | Large |
| **War-of-the-Ring-style meta with persistence** | War room shell, no saves, skeletal turn effects | Large (post-V1 candidate) |
| **Recorded audio** (music, unit barks, stings) | Procedural placeholder tones; 1 orphaned mp3; zero voice | Large (content, not code) |
| **Campaign, naval, diplomacy, 2v2+** | Absent | Explicitly out of V1 scope — correctly deferred |

**Deliberate divergences that are *not* gaps** (documented choices, keep them): worker-harvest economy instead of passive farms; freeform building instead of BFME1 castle plots; original factions/lore instead of licensed IP.

---

## 6. Doc-vs-code drift (fix the docs or the code, per item)

> **2026-06-11 correction:** items 3–6 below were re-verified directly and are **withdrawn** — the faction docs were accurate; the claims came from sub-audit paraphrases (pirust.md says "ignores", verdant.md says "vision/speed", sahanar's only builder is the Wayfarer, and `_apply_reaping_tithe` heals *all* nearby Ashen units). Item 1 (hero respawn) is implemented; item 7 resolved as lore-consistent (baseline economy). Item 2 (war room depth) remains open as P5-1.
1. `Game.md` §7: "heroes respawn at the keep" → not implemented (W2). **Code change** (it's V1 scope).
2. `Game.md` §7: war room "End Turn resolves treasury income and deterministic regional garrison pressure" → pressure is skeletal. Code or doc.
3. `docs/factions/sahanar.md`: "builders generate gold while moving" → Wayfarer-only in code. Doc fix.
4. `docs/factions/pirust.md`: "counter math is flatter" → it's fully **off** for Pirust (`faction_db.gd:456`), 0.5× only via Brass-Frame Vow. Doc fix.
5. `docs/factions/ashen.md`: reaping tithe "heals nearby forces" → single-nearest-unit heal in code. Doc fix or widen effect.
6. `docs/factions/verdant.md`: forest walk "units gain stealth and accuracy" → speed/vision for all, camouflage only Thornwoven, no accuracy concept. Doc fix.
7. Dardanor "mediocre economy" lore → no economic penalty exists in data (Mirgath 0.8×, Granmar 1.25×, Dardanor 1.0×). Balance decision needed.

---

## 7. Coverage gaps that matter most
- **No two-peer lockstep test.** Everything multiplayer is single-process contract checking. This is the #1 missing harness given W3.
- **No mid-combat save/load probe** (saves during attacks/status effects/powers in flight).
- **No probe for producer-upgrade and tower-tier upgrade flows.**
- **No `unit.gd` death-ordering/AOE-edge-case probe** (the §4.2 cluster).
- **No human-relevant balance signal** — soak is AI-vs-AI on one map (forest_crossing) only.
- **No 1920×1080 / non-16:9 layout check** — HUD is pixel-tuned for 2560×1440 (stretch mode `viewport` mitigates aspect-identical scaling; other aspect ratios unverified).

---

## 8. Bottom line

| Question | Answer |
|---|---|
| Can you play a full match today? | Yes — SP skirmish loop is complete and probed. |
| Does it feel like BFME? | Not yet — needs battalions, veterancy, siege, stances, hero respawn, and an AI that fights back with powers. |
| Is the architecture ready for that work? | Yes — catalogs + probes make every missing pillar an additive, testable feature. |
| What blocks LAN V1? | Determinism (RVO) + a real two-peer soak harness, before any new gameplay. |
| Biggest single quick win? | W1 — one wiring line makes three AI difficulties real. |

→ Execute via [`plans/bfme-gameplay-todo.md`](plans/bfme-gameplay-todo.md).
