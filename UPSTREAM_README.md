# Banners of the Eight

**A real-time strategy game of banners, battalions, and one broken crown — built from scratch in Godot 4.**

![Godot 4.6](https://img.shields.io/badge/Godot-4.6-478cbf?logo=godotengine&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-green)
![Tests](https://img.shields.io/badge/probe_suite-80%2F81-brightgreen)
![Release](https://img.shields.io/github/v/release/base-games/banners-of-the-eight?color=orange)

![The War Room — the strategic map of Calenmark](docs/media/war_room.jpg)

Two hundred and fourteen years after the Old Crown fell, eight factions hold the
continent of Calenmark under an uneasy Compact. You take one banner, raise its
armies, and take the field — in classic base-building, army-massing RTS combat
inspired by *The Battle for Middle-earth*'s rhythm: gather, muster, clash,
raze the enemy keep.

**Everything here is code.** The units, the buildings, the UI, the eight
illustrated faction identities — all built procedurally or authored in-repo.
No asset packs. The whole game is GDScript on vanilla Godot, and the whole
repo is the source of truth.

---

## The Eight

| Banner | Who they are |
|---|---|
| **Dardanor** | The last succession-state of the Old Crown. Cobalt shields, drilled footguard lines, Banner Discipline. |
| **Mirgath** | Northern marsh raiders. Not a kingdom — a contract, paid in wages and kill-gold. |
| **Verdant** | Federated grove-villages. Antlered helms, tree-planting Grovekeepers, ambushes from the forest dark. |
| **Ashen** | Survivors of the southern eruptions, organized around shared grief. Their dead do not always stay down. |
| **Sahanar** | Desert merchant-cavalry. Fire while moving, never plant a standard, profit either way. |
| **Granmar** | Far-northern clan-jarls carved into glacial cirques. Patient, durable, hearth-bound. |
| **Pirust** | Mountain engineers of the Spine Range. Brass automata that ignore your counter-triangle math. |
| **Houndar** | Beastfolk-and-human pack confederation. Rapid breeding, raid culture, no capital to burn. |

Each faction has a full design brief in [`docs/factions/`](docs/factions/) —
rosters, heroes, power tracks, visual language — and all of it is implemented:
every faction fields a distinct roster, signature units behind producer
upgrades, five-slot faction power tracks (F1–F5), and doc-exact hero abilities
guarded by tests.

![Skirmish — squads, batch training, and the command HUD](docs/media/skirmish_hud.jpg)

## What's playable today

- **Skirmish vs AI** on eight authored maps, with AI difficulty levels,
  personalities, and seeded-deterministic behavior
- **The War Room** — a strategic layer over Calenmark: hold regions, collect
  treasury, launch tactical battles that resolve on real maps
- **Battalion foundations** — batch-trained squads that select, fight, and
  save/load as one unit (full BFME-style battalion economy is the next slice)
- **Heroes** that level, respawn at the Keep, and cast doc-exact powers;
  faction power tracks charged by your play
- **LAN 1v1** on a deterministic lockstep foundation — checksummed command
  streams, desync detection, reconnect-and-resume via snapshot
- **Match save/load** (three slots), match stats, results ceremony
- **A map editor** with placement palettes, previews, and JSON map format
- Explicit-harvesting economy, tower tiers, faction research, fog of war,
  minimap with terrain and objectives — the full RTS loop

## Running it

Requirements: **[Godot 4.6+](https://godotengine.org/download)** (standard build, no C#).

```sh
git clone git@github.com:base-games/banners-of-the-eight.git
cd banners-of-the-eight
godot --path . --editor    # open in editor
godot --path .             # or just run it
```

The main menu boots into skirmish setup, the War Room, the codex, and the map
editor. For a quick match: **Skirmish → pick a banner → Muster**.

## The probe suite

The project is verified by **80+ headless "probe" tests** — every gameplay
system ships with one. They run the real game code (scene-bound, autoloads and
all) and assert doc-exact numbers:

```sh
godot --headless --check-only --path . --quit                      # compile gate
godot --headless --path . --scene res://scenes/tests/hero_respawn_probe.tscn   # one probe
```

The full command list lives in [`docs/v1-release-checklist.md`](docs/v1-release-checklist.md).
There is also a sharded AI-vs-AI balance soak (`tools/run_balance_soak_sharded.sh`)
that plays all 56 faction matchups on neutral maps and reports the win-share
matrix — the balance numbers in the design docs are earned, not guessed.

## How it's built

- **GDScript only, code-built everything.** UI is constructed in code against a
  shared theme; unit and building visuals are procedural rigs, with optional
  rigged `.blend` models (see `tools/build_dardanor_units.py` — Blender-headless
  model generation, idle/walk/attack actions, importer-ready).
- **Deterministic simulation.** Fixed-step gameplay, seeded RNG routed through
  match-seed hashes, quantized command positions, checksummed lockstep — built
  for LAN today and replays tomorrow.
- **Data-driven factions.** One catalog (`scripts/data/faction_catalog.gd`)
  owns every stat; the docs in `docs/factions/` and the runtime agree because
  probes fail when they don't.
- **[`CONSTRUCT.md`](CONSTRUCT.md)** is the architecture handbook — systems,
  conventions, and the gotchas that cost us hours so they don't cost you any.

## Roadmap

The path to v1 is public and honest: [`docs/plans/bfme-gameplay-todo.md`](docs/plans/bfme-gameplay-todo.md)

- **v0.5 "Battalions"** — full squad economy, veterancy, banner-carriers, armor/damage matrix, siege, cavalry charges
- **v0.6 "The Field"** — fog shroud memory, capturable structures, walls and gates, garrisons, smarter AI
- **v0.7 "Two Players"** — deterministic avoidance, two-peer soak harness, resync, replays
- **v0.8 "The Long War"** — War Room persistence, objectives, keybinds, audio pipeline

## We're looking for you

The code plays. Now we want it to *sing*. Everything visual and audible in
the game today is procedural or placeholder-by-design — which means every
discipline below has a green field and full creative ownership waiting:

- **3D artists & animators** — unit and building models for seven more
  factions. The pipeline is proven: Dardanor's nine rigged units are
  Blender-generated `.blend` files with idle/walk/attack actions that
  Godot imports directly (see `tools/build_dardanor_units.py` for the
  conventions — rig, scale, naming). Hand-modeled work slots into the same
  path, and every faction has a complete visual-language brief in
  [`docs/factions/`](docs/factions/).
- **Composers** — the entire soundtrack is currently generated tone
  previews. The target list is spec'd and waiting: eight faction
  leitmotifs, sixteen event cues, win/loss stings, with per-faction
  BPM/meter/mood tables already in [`docs/Game.md`](docs/Game.md). Real
  recordings drop into `FactionAssetCatalog` slots without code changes.
- **SFX designers** — combat, construction, UI, and ambient beds; the
  `AudioDirector` event routing already fires every cue point.
- **Concept & 2D artists** — faction portraits, hero art, UI iconography,
  banner heraldry, map cartouches. The illustrated war-room map sets the bar.
- **VFX & shader artists** — hero powers, siege impacts, weather, water.
- **Balance designers & playtesters** — the AI-vs-AI soak harness outputs
  win-share matrices per matchup; we tune with data and want more hands
  (and eyes) on it.
- **Localization** — the text pipeline is UTF-8 GDScript; help us pick and
  wire the i18n approach early, in any language you speak.

If any of that is you: **open an issue introducing yourself** and the
faction or system you want to own. This is an MIT project — your work
ships in a real game, credited, from your first merged PR.

## Contributing

Issues and PRs welcome. Before writing code, read
[`CONSTRUCT.md`](CONSTRUCT.md) — the conventions are enforced by probes, and
every gameplay change is expected to ship with one. Run the compile gate and
the probes nearest your change before opening a PR.

## License

[MIT](LICENSE) — code, art pipeline, and in-repo assets alike. Take a banner
and march.
