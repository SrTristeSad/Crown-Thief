# Banners of the Eight — Game Brief

> A real-time strategy game on the continent of **Calenmark**. Eight
> rival factions, one shared past, one fragile peace, one war that
> just broke it. Banners on the field decide the formation; the
> formation decides the day.
>
> **Status of this doc.** The world bible. Linked from every faction
> brief. Anyone reading a single faction file should read this first
> for context. Image / 3D / sound / writing pipelines all start here.

**Tagline:** *Eight peoples. One unbroken line.*

---

## 1. World maps

The continent of **Calenmark** is documented in five overlapping
views, all viewBox `0 0 1000 800` and sharing the same coastline +
capital coordinates so they overlay cleanly. Files live in
`maps/global/`. See `maps/global/README.md` for an index.

| View                                                    | Use case                                                                  |
|---------------------------------------------------------|---------------------------------------------------------------------------|
| [`political`](../../maps/global/political.svg)             | Faction territories, capitals, banner colors. The default look.           |
| [`geographical`](../../maps/global/geographical.svg)       | Coast detail, named rivers, mountain pictograms, forests, marshes. No politics. |
| [`terrain`](../../maps/global/terrain.svg)                 | Gameplay terrain classes (alpine, marsh, desert, ash, glacier, forest, lowland) with legend. |
| [`climate`](../../maps/global/climate.svg)                 | Climate zones (glacial, subarctic, oceanic, continental, alpine, mediterranean, arid, volcanic) with annual-mean isotherms. |
| [`trade`](../../maps/global/trade.svg)                     | Active trade routes, ruined Old Crown roads, ports, caravan waystations, the Y214 suspended Pirust mineral line. |

![Calenmark — political view](../../maps/global/political.svg)

The political view above shows the eight faction homelands, the seven
capitals plus Maugrad, the recently unsealed **Vault of the Old
Crown** in central Houndar territory (the trigger for the current
war), and Calenmark's coastline. Open the other four files for the
geographic, terrain, climate, and trade views of the same continent.

```
N
W   Granmar      Mirgath      Verdant
        |                |                |
       Salt River        |                |
        |                |             Spine Range
W   Dardanor  ─────────  Houndar (interior wilderness, Vault) ─── Pirust
        |                |                |
        |        Sahanar ← Horse Trade ← Dardanor
        |                |                |
S   ─── Ashen (south) ───
                 (the southern ash plains)
```

---

## 2. Setting in one minute

Calenmark is a single broad continent, ringed by ocean, sized roughly
the way a temperate-Mediterranean coast meets a continental interior.
Its **west coast** is wet and temperate, its **north** glacial and
ridge-broken, its **east** rises into a mineral mountain range
called the **Spine**, its **southeast** opens into a wide desert, and
its **south** is volcanic and ash-fall — the long shadow of an
extinct chain of volcanoes whose last eruptions ended an empire.

The continent has had one previous unifier: a kingdom now called only
**the Old Crown**. Its real name was struck from records by every
successor culture. It lasted three centuries, ruled most of Calenmark,
and collapsed in the **Hollow Years** — a confluence of plague,
agricultural failure, and civil revolt about 280 years before the
present.

Eight peoples emerged from the wreckage. Each one is a *different
answer* to the same question — *how do you organize a society without
the Old Crown?* — and the game is the war between those answers.

---

## 3. History

### Year ≈ −280: The Hollow Years begin

The Old Crown's last seven monarchs are remembered in surviving
private journals as competent but unlucky. A grain blight travelled
the trade roads west to east in the spring of the year now called
**−280**. The Crown's response was capable: rationing, requisitions,
a moratorium on grain exports. The response was ignored by the
provincial governors, who hoarded against their own cities.

In the next four winters Calenmark lost roughly **40% of its rural
population**. The capital fell in the fifth year — not to invasion,
but to a workers' rising. The Old Crown's records were burned in two
nights of looting; what little we have of them comes from copies kept
in Verdant's grove archives, which the Crown's tax collectors
had been too lazy to reach.

### Year −280 to −90: Hollow Years

Two hundred years of small-scale war. No central authority. The
climate continued to cool for the first sixty years and then
stabilized colder than before. Long-distance trade collapsed. Cities
that survived survived as fortified holdings.

Three of the Eight emerged in this period:

- The **Granmar** consolidated from the Old Crown's far
  northern garrisons, who simply went on doing their job for two
  centuries with no one to report to.
- The **Verdant** formed when several of the surviving rural
  monastic communities federated for mutual defence against the
  Crown's collapsing tax roads.
- The **Ashen** began as a grief movement among the
  southernmost survivors of the volcanic eruptions of −210, which
  buried two cities under a metre of ash in a single night.

### Year −90 to 0: The Eight Wars

Roughly a century of consolidation. The other five peoples emerged or
crystallized into their current forms:

- **Mirgath** is the youngest. It started as raiding bands
  exploiting the Crown's collapse and didn't formalize a leadership
  council until year −60.
- **Sahanar** is the oldest of the new five — its
  dunes were never fully under the Old Crown, and its merchant clans
  used the post-collapse vacuum to take open political control of
  what they had effectively run for centuries.
- **Pirust** began as the Crown's mineral cartel and
  retreated into the Spine Range when central authority collapsed.
  They are the only faction with continuous institutional memory back
  into the Crown era — they kept their guild rolls.
- **Dardanor** was founded latest, in **year −18**, when
  seven coastal cities federated their militias under a charter
  that explicitly forbade hereditary kingship. The "Year One"
  marker used in modern Dardanor records is the year the Council
  ratified the charter.
- The **Houndar** are not a faction in the Dardanor sense —
  they are a confederation of related family-clans who have always
  lived in the central wilderness. They count their own years from
  oral tradition and do not recognize Dardanor's calendar; in this
  document we use Dardanor dates for cross-faction clarity.

The Eight Wars are nine major battles spread over about ninety
years. They did not establish supremacy of any one faction; they
established the **borders** that exist today. By Year One of the
Compact, the lines on the map were essentially settled.

### Year 0 to 214: The Compact

The **Compact of Calenmark** is not a peace treaty. It is a set of
**informal understandings** between the Eight that the borders
established by the Eight Wars are not worth re-litigating in major
war. It does not forbid border skirmishes — every border has them.
It forbids *general* war.

Held for **214 years**. The longest peace in continental memory.

### Year 214: The Year of Disquiet (the present)

In the spring of Year 214, a Houndar family-band hunting in the
Spine Range's western foothills uncovered a **sealed vault** — basalt
construction, deeper than any post-Crown work, with a door no one
present could read. Houndar custom is to leave such finds alone.
Houndar custom did not survive the news leaving Maugrad.

By midsummer, all Eight had sent emissaries to the Vault. Each
faction's emissary force was small (under 50 soldiers) and **none
returned.** No bodies, no banners. The Vault is now visibly open.

What is in the Vault is the central mystery of the campaign. What is
*outside* the Vault is the war: every faction has now declared a
plausible-sounding pretext to mobilize, and every border that has
been quiet for 214 years is suddenly a front.

The game begins here.

---

## 4. Geography

### 4.1 Continent shape

Calenmark is a single broad landmass roughly **1,100 leagues
east-to-west** and **800 leagues north-to-south**. Surrounded entirely
by ocean. No major archipelagos within 200 leagues of the coast.

### 4.2 Climate zones

| Zone           | Latitude band   | Climate                                  | Faction(s)            |
|----------------|-----------------|------------------------------------------|-----------------------|
| **Far North**  | top 15%         | Glacier-tundra, sea-ice in winter        | Granmar        |
| **Marshlands** | upper-north 20% | Brackish wetlands, cold springs, hot summers | Mirgath         |
| **Eastern forest** | upper-east  | Old-growth temperate forest              | Verdant          |
| **Spine Range**| central-east    | Alpine — peaks above 4,000 m             | Pirust     |
| **West coast** | west            | Temperate-oceanic. Mediterranean inland. | Dardanor       |
| **Interior**   | center          | Mixed — temperate hills, broken forest, river valleys | Houndar |
| **Southeast desert** | southeast | Hot, arid, dunes; oases at known sites   | Sahanar |
| **Southern ash plains** | south  | Volcanic, low fertility, perpetual ash haze | Ashen         |

These zones drive **what your faction can fight on without looking
wrong.** A Granmar army on a desert map looks visually wrong; an
Ashen army on a glacier reads as a deliberate invasion narrative,
not a home match. Map design honors this. See each faction file's
"Map / terrain that fits" section.

### 4.3 Named features

- **Salt River.** Headwaters in Granmar's glaciers, drains
  southwest into Dardanor's coastal estuary at Ulpian. The river
  is brackish (the meltwater picks up salt-pan deposits) and has
  defined the political border between Granmar and Dardanor for
  centuries; one bank is one faction, the other bank is the other.
- **Spine Range.** Mineral-rich alpine chain that splits eastern
  Calenmark in two. Pirust lives on the eastern flank and
  controls all known mineral veins. The western foothills are
  Houndar-held — and contain the Vault.
- **Maugrad.** Largest Houndar permanent settlement. Not a
  capital — Houndar reject the concept — but a recognized
  neutral meeting-point. Used as the closest landmark to the Vault
  in maps and journalism.
- **Ulpian.** Dardanor capital. Walled estuary city on a basalt
  outcrop. (Detailed in `factions/dardanor.md`.)
- **Velkun.** Ashen capital. A city built into the partly
  collapsed cone of an extinct volcano.
- **Daorson.** Mirgath capital. A wood-and-bone fortress on
  the inland edge of the marshlands; Mirgath rebuilds it after
  every flood season, on principle.
- **Lothenor.** Verdant capital. Not a single settlement —
  a chain of grove-villages connected by the inner forest's
  walking-paths. Heart-grove at the center has a council ring.
- **Skadar.** Pirust capital. A vertical city carved into
  the eastern face of a Spine peak; nine levels of foundry, vault,
  and workshop.
- **Idrisar.** Sahanar capital. A walled oasis-city at the
  desert's largest perennial spring.
- **Edorath.** Granmar capital. A standing-stone citadel
  inside a glacial cirque; the buildings are carved into the
  mountain wall, not built up from the ground.

### 4.4 Trade

- **Horse trade route**, Dardanor ↔ Sahanar (dashed on the map).
  Dardanor buys destriers; Sahanar buys finished steel. This
  trade survives even in the Year of Disquiet — both factions
  consider it a separate matter from the war.
- **Mineral trade**, Pirust → everyone. Suspended in Year 214.

---

## 5. The Eight, in one paragraph each

### Dardanor
Civic federation of seven coastal cities on the temperate west.
Mediocre economy, professional infantry, signature heavy templars.
Defensive and disciplined; the Compact's most loyal upholder. Ruled
by a Council of seven Marshals, no king. Banner: silver chevron on
cobalt. → [`factions/dardanor.md`](dardanor.md)

### Mirgath
Northern marsh raiders, rust-and-bone aesthetic, cheapest units in
the field, slowest training in the field. Wealth-redistributive
internally; warlike externally. Ruled by a council of war-chiefs
that meet only when at war (which is most of the time). Banner: a
rust-red sun above crossed bones.

### Verdant
Forest-dwellers from the eastern old-growth. Druidic-monastic, but
**not** elves — humans living a different way. Map-control faction;
their hook is forest cover. Banner: a green oak against a yellow
field.

### Ashen
Death-worshipping zealots from the southern volcanic plains. Heal
on nearby deaths; reanimate corpses. **Not** a necromantic empire —
a small society held together by shared grief. Banner: violet field,
single bone-white circle.

### Sahanar
Desert merchant-cavalry from the southeastern dunes. Mobile economy
(builders generate gold while moving); horse-archers that fire at
full speed. Ruled by a council of merchant-houses with rotating
chairmanship. Banner: bronze sun-disc on indigo.

### Granmar
Far-northern peoples. Slow, durable, expensive. Cold endurance
regen, knockback hammers, runic shields. Ruled by hereditary
clan-jarls; smallest population of the Eight. Banner: white field,
single black antler-mark.

### Pirust
Mountain artisans from the Spine. Engineers, not dwarves —
short-stature is **not** their racial trait, **mechanical units
and brass craftsmanship** is. Flat counter-triangle math; turret
deployment. Ruled by a Guild Council of master-craftsmen. Banner:
brass cog on soot-grey.

### Houndar
Beastfolk-and-human confederation of the interior wilderness. Pack
tactics: damage scales with friendly density. Live mostly in
small bands; the closest thing to a capital is Maugrad, a
neutral waystone. Banner: each clan has its own — most show a
single animal silhouette on an umber field.

---

## 6. Faction relationship matrix

| ↓ vs →       | Dardanor | Mirgath | Verdant | Ashen | Sahanar | Granmar | Pirust | Houndar |
|--------------|:--------:|:-------:|:-------:|:-----:|:-------:|:-------:|:------:|:-------:|
| **Dardanor** |    —     |   hot   |  cool   | cold  |  warm   |  cold   |  cool  |  cool   |
| **Mirgath**  |   hot    |    —    |   hot   | warm  |  warm   |   hot   |  cool  |   hot   |
| **Verdant**  |   cool   |   hot   |    —    | cool  |  cool   |  cool   |  cool  |  warm   |
| **Ashen**    |   cold   |  warm   |  cool   |   —   |  cool   |  cold   |  cool  |  cool   |
| **Sahanar**  |   warm   |  warm   |  cool   | cool  |    —    |  cold   |  warm  |  cool   |
| **Granmar**  |   cold   |   hot   |  cool   | cold  |  cold   |    —    |  cool  |   hot   |
| **Pirust**   |   cool   |  cool   |  cool   | cool  |  warm   |  cool   |   —    |  cool   |
| **Houndar**  |   cool   |   hot   |  warm   | cool  |  cool   |   hot   |  cool  |    —    |

**Key.** *hot* = active border raiding through the Compact. *warm* =
trade and diplomatic friction, occasional border incidents. *cool* =
no recent military contact. *cold* = ideological hostility but
geographic distance prevents regular contact.

**Reading.** The matrix is symmetric (Dardanor's read of Mirgath
matches Mirgath's read of Dardanor). The two **hottest** borders
are Mirgath ↔ Dardanor (north-marsh raids) and Mirgath ↔
Granmar (perpetual ice-line skirmishing). The **coldest**
distant relationship is Dardanor ↔ Ashen — geographically far apart,
ideologically opposed, and the Sunward Templar's literal +50%
damage rule is the textual expression of it.

---

## 7. Game scope

**Genre.** Real-time strategy, single-player skirmish + (eventually)
multiplayer.

**Standard match.** 1 vs. 1, ~15–25 minutes, two factions on a
faction-appropriate map. The player picks the human faction; the
opponent is one of the eight (AI offline; LAN human through the
multiplayer session layer).

**Match objective.** Destroy the enemy keep. Same condition for all
matchups. There is no points-based victory in V1.

**Not in V1:**

- Campaign mode (per-faction story missions).
- 2v2 / 3v3.
- Diplomatic actions during a match (truce, alliance, betrayal).
- Naval / amphibious play.
- Hero permadeath (heroes respawn at the keep).

**In V1:**

- All eight factions playable.
- One built-in map per faction climate zone (8 maps).
- Generated source-vector faction banners under `assets/factions/`, plus
  per-map preview SVGs and cataloged code-built asset sets for the eight
  skirmish maps and authored capital tactical variants.
- War Room strategic map over the same region catalog: capitals and the
  Vault launch matching tactical maps; authored capital variants are used
  where present, while End Turn resolves treasury income and deterministic
  regional garrison pressure.
- Custom maps via the in-game editor. (See `Factions.md` and the
  editor docs in `CONSTRUCT.md`.)
- AI personalities tuned per faction — Dardanor plays as Dardanor, not
  as a generic build-order machine.
- Worker-driven Farm/Mine harvesting with builder cargo return to Keeps.
- Manual in-match save/load through three match slots. LAN saves are local
  snapshots; LAN loads use a reliable request/ack remote-resume path so both
  peers validate, localize, and reload the same snapshot body, including
  match-stat counters and dynamic regrown tree props.
- End-of-match results read real counters for resources gathered, unit
  trades, buildings/keeps razed, hero kills/deaths, and peak army size.
- LAN host/join session setup for 1v1, with save/load setup presets,
  ready checks, matching map/seed/faction digest, UDP host discovery,
  primary player commands replicated through reliable command dictionaries,
  a tick-indexed lockstep command order envelope, and checksum/order/tick
  heartbeats for desync detection. Presets persist map, player/foe factions,
  seed, mode, address, and port, and normalize legacy faction aliases on
  load. Desyncs lock command input and show a copyable report with a clean
  return-to-menu path. Shared match, unit, and building timers are
  fixed-step, combat chance rolls are deterministic, and checksums include
  unit runtime state. Dropped or not-ready LAN peers pause shared simulation
  ticks instead of letting clients drift. Joiners automatically reconnect
  after server disconnects, and returning peers resync through the same
  synchronized remote snapshot request/ack flow used by LAN saved-match
  resume. Long-run lockstep coverage is represented by the LAN deterministic
  soak probe; real LAN soak execution remains a release gate outside static
  code work.

---

## 8. Tone & visual direction

**Tone.** Grounded medieval-fantasy. Closer to historical-fiction
serious than to high-magic spectacle. Magic exists (hero powers,
Ashen reanimation, Verdant entanglement) but is **rare and
expensive** — not every fight has a fireball.

**Visual rules.**

- **Each faction's silhouette is its first read.** A unit at minimap
  zoom must be identifiable by the rectangle of pixels it occupies.
  Dardanor is boxy-upright; Mirgath is jagged-triangular; Granmar
  is wide-stocky; Houndar is narrow-loping; Pirust is
  geometric-mechanical; etc.
- **Color is sacrosanct.** Each faction has a primary, a secondary,
  and an accent (`docs/factions/*.md`). Builds, units, and effects
  inside that faction must respect those three colors. Cross-faction
  visuals (the global UI, neutral-map dressing) use a fourth
  shared palette: **bone white, weathered oak, hammered iron**.
- **Assets are named by faction, not screen.** `assets/factions/<id>/banner.svg`
  is the generated source-vector banner record. `FactionAssetCatalog`
  ties that source file to the renamed capital, the faction tactical map,
  material tags, map dressing, unit silhouette marker, producer marker,
  and audio preview status.
- **No cliché magic glow.** Hero power VFX use **flat color shapes,
  short durations, single feature** (a ring, a pulse, a column of
  ash). No particle-storm chaos.
- **No copyrighted visual cues.** No white-tree-of-anything, no
  red-eye-of-anything, no twin-suns-of-anything. The visual style
  guide rejects any cue traceable to a specific existing IP.

**Camera.** Top-down RTS, 35–60° tilt, fixed yaw with optional MMB-
drag rotation (existing in engine).

**Animation.** Functional more than balletic. Builders bob while
working; soldiers swing on attack; heroes have a single signature
gesture. We are not aiming for choreographed combat.

---

## 9. Music direction

The score has **eight leitmotifs** — one per faction — plus a
**main theme** for the global menu and credits.

- **Dardanor:** slow march in 4/4, lower-brass led, ~80 BPM, rising-fourth phrase end. *Stoic continuation.*
- **Mirgath:** hand-drum + low percussion, ~120 BPM, no melody — chant. *Aggression.*
- **Verdant:** wooden-flute melody over sustained low strings, ~70 BPM, modal. *Patience.*
- **Ashen:** sustained strings + tuned bell, ~50 BPM, single repeated three-note phrase. *Grief.*
- **Sahanar:** ud-like plucked strings + frame-drum, ~140 BPM, syncopated. *Movement.*
- **Granmar:** male voice in low register + horn calls + wind,
  ~60 BPM, non-melodic. *Endurance.*
- **Pirust:** mechanical-rhythm percussion (anvil, hammer-strike) + brass, ~100 BPM, marching. *Industry.*
- **Houndar:** drums + animal-call samples + howling chorus,
  ~110 BPM, layered. *Pack.*

Each leitmotif plays in:
- The faction's selection screen.
- Briefly when the faction is encountered on a fog-revealed enemy
  base.
- During the faction's signature unit train completion.

The **main theme** is a four-bar phrase that **quotes a single
distinctive interval from each of the eight leitmotifs** in
sequence. Used at the title screen and the campaign credits roll.
This is a stretch goal; it requires writing all eight leitmotifs
first.

Runtime routing lives in `scripts/globals/audio_director.gd`.
Until final recorded music and SFX assets exist, the director builds
short deterministic `code_built_preview` tones from the profiles
above; `FactionAssetCatalog` carries the same explicit audio asset
status so art/audio production cannot silently fall back to an unnamed
generic asset. It plays the main-theme preview on the title screen, the
selected faction's motif on faction select, a one-time encounter cue
when an enemy keep is first fog-revealed, and the matching leitmotif
when a signature unit finishes training. Match start/end, building
completion, producer upgrades, research, hero powers, unit deaths,
and building destruction also route through named SFX cues.

---

## 10. The Compact's text (in-world)

The Compact is intentionally *not written down anywhere as a single
document.* Each faction holds its own copy, each copy reads slightly
differently, and the differences are the source of much of the
border friction.

The shared core, paraphrased:

> *Borders shall be the borders of Year One.*
>
> *Mineral, salt, grain, and timber move freely between the Eight.*
>
> *No people of the Eight shall hold a citizen of the Eight in
> bonded labour.*
>
> *Disputes are heard at Maugrad. The hearing is binding.*

The clauses are almost universally violated. Mirgath keeps thralls
(hot border with Dardanor over this). Pirust suspended free
mineral trade in Year 214 (cool friction with everyone). Houndar
have not heard a Maugrad dispute in forty years; their elders
say the institution died with their grandfathers' generation.

The Year of Disquiet is, formally, the Compact's *first general*
collapse, even though no faction has yet rejected it in writing.
What's broken is not the Compact's text. What's broken is everyone's
willingness to pretend it still describes what is happening.

---

## 11. Open questions / parking lot

- **What is in the Vault?** Designer's call. Three plausible answers,
  each gives a different campaign arc:
  1. *A surviving Old Crown ruler, alive and lucid.* Reveals Y1
     legitimacy crisis. Most political.
  2. *A pre-Crown technological apparatus.* Reveals Y2 arms-race.
     Most kinetic.
  3. *Nothing. The vault was a decoy.* Reveals the Eight's
     paranoia. Most thematic.
   We should pick one before campaign-mode work starts. V1 doesn't
   need it.
- **The ninth faction.** "Banners of the Eight" locks in the count.
  If we ever want a ninth, the in-world frame is "the Old Crown
  itself returned" — a rebuilt faction emerging from the Vault. That
  remains lore-coherent and the title can stretch to it without
  rewriting.
- **Religion.** Dardanor has a non-theistic civic creed. Ashen has a
  death-cult that is not theistic in the personal-deity sense.
  None of the Eight has a personal-god religion in the Christian /
  Norse / Aztec sense. Decision: keep it that way. Avoids any
  single-faction-as-allegory-for-real-religion problem.
- **Slavery.** Mirgath practices it; Dardanor forbids it. This is
  a real ethical asymmetry in the world. We do not depict it on-
  screen in matches; it lives in lore and influences voice lines
  during Dardanor-vs-Mirgath matches. ("They will not bind us
  again.")
- **Map for V1.** V1 now catalogs one built-in tactical map per climate
  zone. Future production work adds final authored map art, additional
  variants, and more bespoke landmarks.

---

## 12. Quick-reference card

```
BANNERS OF THE EIGHT
  Setting:    Continent of Calenmark, post-collapse
  Eras:       Old Crown → Hollow Years (~280yr) → Eight Wars → Compact (214yr) → Disquiet
  Trigger:    Vault unsealed in Houndar territory, Year 214
  Factions:   Dardanor · Mirgath · Verdant · Ashen ·
              Sahanar · Granmar · Pirust · Houndar
  Capitals:   Ulpian · Daorson · Lothenor · Velkun ·
              Idrisar · Edorath · Skadar · (Maugrad)
  Geography:  glaciers N · marsh NE · forest E · spine NE-SE ·
              desert SE · ash S · interior wild center · coast W
  Tone:       Grounded medieval. Magic rare. Civic over royal.
  Visual:     Faction-specific palettes, source-vector banners, silhouette-first, no IP echo.
  Game scope: 1v1 RTS, 8 factions, AI per-faction, custom maps via editor.
  Maps:       maps/global/{political,geographical,terrain,climate,trade}.svg
              plus maps/previews/*.svg and MapCatalog asset sets for 8 built-in tactical maps
```
