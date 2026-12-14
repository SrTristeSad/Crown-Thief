# Stitch rename map

The canonical faction briefs mirrored into this directory use the renamed
faction filenames:

| Canonical id | Display name | Capital / landmark | Brief |
|--------------|--------------|--------------------|-------|
| `dardanor` | Dardanor | Ulpian | `dardanor.md` |
| `mirgath` | Mirgath | Daorson | `mirgath.md` |
| `verdant` | Verdant | Lothenor | `verdant.md` |
| `ashen` | Ashen | Velkun | `ashen.md` |
| `sahanar` | Sahanar | Idrisar | `sahanar.md` |
| `granmar` | Granmar | Edorath | `granmar.md` |
| `pirust` | Pirust | Skadar | `pirust.md` |
| `houndar` | Houndar | Maugrad | `houndar.md` |

Stitch visual-reference directories have been normalized to canonical slugs
where they mention factions directly, for example `faction_detail_dardanor`,
`mirgath_banner`, and `pirust_design_system`. Generated screenshots are still
kept as historical visual references, but their `screen.png.import` source
paths point at the renamed directories.
