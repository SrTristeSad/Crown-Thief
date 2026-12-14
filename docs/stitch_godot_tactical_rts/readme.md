# Calenmark — Global Map Set

World-overview cartography for **Banners of the Eight**. Each map is a
different *view* of the same continent at the same point in time
(Year 214 of the Compact, the present). They share coastline,
capital positions, and the Vault marker so they overlay cleanly when
opened side-by-side.

| File              | View                | Use case                                                     |
|-------------------|---------------------|--------------------------------------------------------------|
| `world.png`       | Illustrated canon   | Hand-painted parchment world map. The art-of-record shown in UI (Codex, faction-select backdrop). |
| `political.svg`   | Political           | Faction territories + capitals + banner colors. Default schematic. |
| `geographical.svg`| Physical features   | Coast, rivers, mountains, forests. No politics.              |
| `terrain.svg`     | Gameplay terrain    | Lowland / marsh / desert / alpine / glacier / forest / ash. Legend included. |
| `climate.svg`     | Climate zones       | Glacial / oceanic / continental / arid / mediterranean / volcanic. |
| `trade.svg`       | Trade & roads       | Active routes, ruined Old Crown roads, ports, suspended lines. |

These are **world-level** overview maps. They are not the same thing
as the in-engine match maps (`maps/forest_crossing.json` and friends)
which represent specific battle locations within Calenmark.
Dedicated tactical thumbnails for those match maps live in
`maps/previews/` and are referenced by `scripts/data/map_catalog.gd`.

## Conventions

- viewBox is **`0 0 1000 800`** for every map.
- North is up.
- The continent outline is the same path across files. If you change
  it in one, change it in all five.
- 1 league ≈ 0.7 SVG units (so the continent is roughly 1,400 leagues
  east-west and 1,140 north-south, after coastline jitter).
- Year shown on each cartouche is **214 of the Compact**, the present.

## Screenshot mirrors

Every visual-reference directory with `code.html` must keep a local `screen.png`
mirror beside it, so renamed-faction sweeps and asset probes can diff the
rendered reference without re-exporting from Stitch.
