# Faction Source Assets

Generated source-vector assets for the canonical Eight. Runtime meshes still
use deterministic code-built geometry, while these SVGs are the source art
record for UI import, docs, and later production replacement.

Each faction directory is named with the canonical faction id and contains a
`banner.svg` plus matching `banner.svg.import` metadata with these stable
groups:

- `banner`
- `sigil`
- `unit-silhouette`
- `producer-marker`

The asset metadata that connects these files to factions, capitals, maps,
materials, and generated visual markers lives in
`scripts/data/faction_asset_catalog.gd`.

| Faction id | Capital | Banner source | Capital map | Capital preview |
| --- | --- | --- | --- | --- |
| `dardanor` | Ulpian | `assets/factions/dardanor/banner.svg` | `maps/ulpian_capital.json` | `maps/previews/ulpian_capital.svg` |
| `mirgath` | Daorson | `assets/factions/mirgath/banner.svg` | `maps/daorson_warseat.json` | `maps/previews/daorson_warseat.svg` |
| `verdant` | Lothenor | `assets/factions/verdant/banner.svg` | `maps/lothenor_groveheart.json` | `maps/previews/lothenor_groveheart.svg` |
| `ashen` | Velkun | `assets/factions/ashen/banner.svg` | `maps/velkun_ash_spires.json` | `maps/previews/velkun_ash_spires.svg` |
| `sahanar` | Idrisar | `assets/factions/sahanar/banner.svg` | `maps/idrisar_sun_terraces.json` | `maps/previews/idrisar_sun_terraces.svg` |
| `granmar` | Edorath | `assets/factions/granmar/banner.svg` | `maps/edorath_holdfast.json` | `maps/previews/edorath_holdfast.svg` |
| `pirust` | Skadar | `assets/factions/pirust/banner.svg` | `maps/skadar_foundry.json` | `maps/previews/skadar_foundry.svg` |
| `houndar` | Maugrad | `assets/factions/houndar/banner.svg` | `maps/maugrad_waystone.json` | `maps/previews/maugrad_waystone.svg` |
