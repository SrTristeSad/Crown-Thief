# Eight Factions + Maps Hardening Plan

## Goal

Move the project from the old two-roster placeholder model to a catalog-driven
Eight Factions implementation, with built-in maps and asset references treated
as first-class data. The target is not an MVP: every code path that picks,
loads, validates, trains, displays, or spawns faction/map data should consume a
single source of truth and have probe coverage.

## Constraints

- Do not run the game or test suite until explicitly approved.
- Keep legacy `kingdom` / `horde` and old unit ids working as compatibility
  aliases while new code uses canonical doc ids.
- Do not generate raster images unless an asset audit finds a genuinely missing
  image source or an unserved art requirement.
- Keep commits out of scope unless requested; if requested, author as
  `flakerimi` with no co-author trailer.

## Findings From Audit

- `docs/stitch_godot_tactical_rts` mirrors the root faction docs and includes
  the expected reference screens/images; no missing `screen.png` sources were
  found for existing stitch imports.
- The design brief expects eight playable factions and one built-in map per
  faction/climate zone.
- Runtime code still has several two-roster assumptions:
  - selection screens map eight banners to `kingdom` / `horde`;
  - `MapSession` stores separate design/gameplay ids for the old skinning model;
  - skirmish setup falls back missing maps to `forest_crossing`;
  - map world registration only overrides players, not the units spawned from
    map JSON;
  - AI waves hardcode Mirgath unit ids;
  - HUD tech tree hardcodes the old Argent/Iron unit ids;
  - hero powers only cover the old Captain/Warlord pair.
- The docs define canonical faction unit ids that differ from the old prototype
  ids for Argent and Iron.

## Implementation Plan

1. Faction catalog
   - Make `scripts/data/faction_catalog.gd` the canonical source for faction
     presentation, colors, stats, core playable units, full documented roster,
     and compatibility aliases.
   - Preserve old `kingdom` / `horde` faction ids and old prototype unit ids as
     aliases only.
   - Add probe coverage for canonical ids, roster completeness, aliases, and
     producer contracts.

2. Map catalog and assets
   - Make `scripts/data/map_catalog.gd` the curated source for built-in maps,
     climate/faction coverage, map paths, preview assets, and global map layers.
   - Keep the eight built-in map JSON files valid through `MapData.validate`.
   - Add probe coverage for map metadata, path uniqueness, asset import
     presence, and faction coverage.

3. Session/runtime wiring
   - Replace old design/gameplay split with canonical selected human/AI faction
     ids, keeping the old properties as compatibility mirrors.
   - Update faction selection, banners deploy, skirmish setup, loading/results,
     world building, and war room code to use canonical faction ids.
   - Translate team unit spawns by archetype when a selected faction overrides
     a map's baked default faction.

4. Gameplay consumers
   - Update `FactionDB` to normalize faction/unit aliases, expose core roster
     helpers, and keep producers data-driven.
   - Update AI to train builders/heroes/waves from its faction catalog data.
   - Update HUD train buttons and tech panel to derive units from the active
     player's faction rather than hardcoded Argent/Iron ids.

5. Visual and hero hardening
   - Give all catalog units a minimum readable visual by archetype and faction,
     and keep legacy visual probes passing through aliases.
   - Add hero power coverage for every core playable hero.

6. Documentation
   - Update `CONSTRUCT.md` after code changes so architecture notes match the
     catalog-driven implementation.

## Verification To Run Later

When allowed, run the focused probes first:

```sh
.bin/godot --headless --path . --script scripts/tests/faction_catalog_integrity_probe.gd
.bin/godot --headless --path . --script scripts/tests/eight_factions_data_probe.gd
.bin/godot --headless --path . --script scripts/tests/map_catalog_asset_probe.gd
.bin/godot --headless --path . --script scripts/tests/map_session_world_builder_faction_probe.gd
.bin/godot --headless --path . --script scripts/tests/stitch_reference_asset_probe.gd
```

Then run existing gameplay/visual probes and the broader Godot verification
commands already used by the project.
