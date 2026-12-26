# The Regional World of Elder Sigil

The playable world is a portal-connected network of **ten realms** (level bands
0-10, 10-20 ... 90-100), each with **four sub-locations**: Main City, Normal
Field, Deep Field & Dungeons, and the Sigil Sanctuary. Everything is built from
`scenes/world/regional_map.tscn` by `scenes/world/regional_world.gd`; the main
menu's **NEW JOURNEY** and **CONTINUE** both launch this scene. The old Verdant
Reach scene remains in the repository for legacy debug scenes only.

## Realms, sub-locations and waygates

Each realm is a full ~176x176 map with its own landform, palette, sky/fog,
weather, town architecture, environment, ecology and loot. Each sub-location
reuses the realm terrain with its own profile (sky/fog tint, subtitle, summary)
while building only its own content:

- **Main City** - town, waystone, guild board, forge, NPCs, one local gate per
  sub route and the realm-to-realm waygates.
- **Normal Field** - 24 roaming monsters, landmarks, caches, gather nodes and
  rift surges; no dungeons.
- **Deep Field & Dungeons** - 18 roaming monsters, the regional elite and two
  dungeon entrances (plus gather nodes and rift surges).
- **Sigil Sanctuary** - the realm's Sigil monument, guardian arena and colossal
  guardian; no regular monsters.

Inside a realm the sub-location routes are symmetric: city <-> field;
field <-> depths, sanctuary; depths <-> field, sanctuary. The sanctuary opens
once the realm is prepared (waystone lit, elite defeated, three landmarks found,
a dungeon cleared) or the guardian is already defeated.

Realms are joined by physical waygate arches (`scenes/world/region_portal.gd`)
between Main Cities. Their route graph is symmetric (inter-realm travel only
happens between Main Cities):

- Hearthmere <-> Furrows, Whisperwood, Tideglass
- Furrows <-> Hearthmere, Greyspire, Cinder
- Tideglass <-> Hearthmere, Cinder
- Whisperwood <-> Hearthmere, Greyspire, Cinder
- Greyspire <-> Furrows, Whisperwood, Barrows, Frostspine
- Frostspine <-> Greyspire, Barrows, Skyhold
- Cinder <-> Furrows, Tideglass, Whisperwood, Barrows
- Barrows <-> Greyspire, Cinder, Frostspine, Skyhold, Crown
- Skyhold <-> Barrows, Frostspine, Crown
- Crown <-> Skyhold, Barrows

Realm 1 (Hearthmere) is always open. Every later realm unlocks only at its
band's starting level **and** with the previous realm's **Sigil item**. A
realm's Sigil is claimed in its Sigil Sanctuary: pass the maze, slay the realm's
colossal guardian, then touch the fallen guardian's soul in the arena. The soul
grants `sigil_<realm>` to the satchel and records it in `world_progress.sigils`;
the waygate to the next realm then opens and names the missing Sigil until it
does. Sigils are saved, so quitting and continuing keeps every realm opened.
The two legacy profiles (`vault`, `sunscar`) stay in `PROFILES` and the
bestiary for old saves but are not part of the active ten-realm order.

All region data, routes, landmarks, caches, dungeons, bosses and unlock needs
live in `scripts/world/region_atlas.gd`. `scripts/world/region_progression.gd`
is the autoload owning unlocks, travel, arrival gates, contracts, trials, keys,
gathering and the forge. Travel is validated on interact: the destination must
be adjacent in the route graph and unlocked (level, discoveries, boss kills and
similar requirements — see `is_unlocked` / `travel_requirement`). On travel the
save's `realms.current` and `world_progress.arrival` are written and the map
reloads; the hero arrives beside the matching return waygate and that spot
becomes their respawn point.

The ten-realm world is a portal-connected network of **ten realms**, each with
**four sub-locations** (Main City, Normal Field, Deep Field & Dungeons, Sigil
Sanctuary). Below, "region" means a realm; content listed for the town and
landmarks appears in every sub-location as appropriate, monsters/dungeons only
in the field and deep field, and the guardian only in the Sigil Sanctuary.

- Main City: a **unique kingdom** per realm, assembled from
  `scenes/world/realm_city.gd` (`BLUEPRINTS`: kingdom title, seat name/kind,
  centerpiece, gate name, four districts, wall/roof/house/trim palette). Each
  kingdom has paved roads, a plaza and centerpiece, curtain walls with four
  gated arches and `KingdomWallColliders`, a named seat (`Seat_<kind>`), a
  dedicated forge, inn, market stall and healer tent, district signs, houses,
  the waystone, the guild board, one local gate per sub route and the realm
  waygates. Ten **wandering townsfolk** live there: the seven role NPCs
  (guildmaster, quartermaster, merchant, smith, healer, innkeeper, guide) and
  three named villagers. Townsfolk are `scenes/world/townsfolk.tscn` bodies that
  wander within their own radius, probe walls/stalls so they never clip, and
  route every interaction through `RegionProgression.talk_to_npc` into the
  speaker-correct `HUD.show_realm_dialogue`.
- Five named **landmarks** in the Normal Field, discovered by interacting (they
  give no XP; they count toward boss readiness and `explore` contracts), and two
  **treasure caches**, some sealed behind level/material/key/boss requirements.
- Regional **gathering nodes** in the field and deep field, cycling through the
  region's materials.
- Normal Field: three **monster territories** (24 roaming monsters). Deep Field:
  18 roaming monsters plus one named **regional elite** and the two dungeon
  entrances. The **colossal guardian** waits in the **Sigil Sanctuary** behind a
  7x5 walled maze (`MAZE_COLS`/`MAZE_ROWS`, `SanctuaryMaze`,
  `SanctuaryMazeColliders`, the `SIGIL SANCTUARY` sign and the Sigil monument).
  Its arena opens beside the maze exit and the realm-scaled colossus guards it
  (new variant per realm; the old regional boss variants remain for dungeons
  and legacy scenes). Slaying it wakes the monument and leaves the guardian's
  soul (`scenes/world/guardian_soul.gd`); touching the soul grants the realm
  Sigil item and releases the soul. Boss and elite kills, materials and guards
  are recorded for contracts and trials.
- Two **dungeons** per region in the Deep Field (`dungeon_id` in `RegionAtlas`):
  a main dungeon and a second, usually gated dungeon. Entering calls
  `DungeonManager.enter_dungeon(region_id, dungeon_id)`; the manager rolls a
  region-specific seed, monster pool, boss, scaling and a themed biome from
  `DungeonRoomBuilder.BIOMES` (moss, ember, frost, sun temple, storm
  observatory, void sanctum, drowned halls, rootbound warren, keep catacomb,
  lantern ossuary, granary cellar). Boss kills call
  `RegionProgression.record_dungeon_clear`; clearing the main dungeon of a region
  also satisfies the delve contract and trial step.
- A **roaming world event** (field and deep field only): every ~170 seconds a
  Rift Surge opens with four scaled regional monsters. Clearing all four records
  the event for a defense contract and grants regional materials; it never
  grants XP.

- A **living environment** built in every sub-location ("RegionEnvironment",
  `scenes/world/region_environment.gd`): natural set-pieces plus a playable,
  cooldown-gated environmental mechanic tied into buffs, boons, healing and
  regional materials. Sites show floating labels, appear in the HUD zone
  banner via `zone_info_at`, and are described in the atlas (`environment`
  metadata in `RegionAtlas.PROFILES`, tinted per sub-location by
  `RegionAtlas.sub_profile`). See the table below.

### Experience rules

Experience comes **only** from confirmed monster kills (never summoned adds or
mirror decoys) and from completed quests, contracts, trials and questline steps
that carry an XP reward. Damage, hits, skills, landmarks, waystones, caches,
rift surges, potions, items and environment boons never grant XP;
`HUD.grant_realm_boon(..., allow_xp)` only pays XP when called by quest/contract/
trial rewards. The level cap is 100.

### Realm environments

| Realm | Environment | Mechanic | What it does |
| --- | --- | --- | --- |
| Hearthmere | Lantern Roads | Hearth-Lantern Warmth | Nine roadside lanterns along the three roads mend wounds and grant a warding buff. |
| Furrows | Golden Wheatfields | Harvest Tailwind | Wind-swept wheat multimesh, turning windmills, scarecrows, four windrow rings and a roaming golden gust ribbon grant haste and grain. |
| Tideglass | Moon-Tide Shore | Moon-Tide Pearls | The sea breathes with the moon; glowing tide pools and pearls grant speed, a ward, healing and tide pearls, watched by a sweeping lighthouse beam. |
| Whisperwood | Lantern Glades | Spore Blooms | Towering ancient trees, glowing mushroom groves and floating lantern orbs grant a Spore Veil, a Fae Step and spores/dew. |
| Greyspire | The Old Causeway | Signal Braziers | Light the four causeway braziers for power; three burning at once summons the Northwatch Muster (gold, XP, ward). |
| Cinder | Ember Caldera | Ember Vents | Basalt, obsidian and lava fissures surround four vents; entering one erupts an ember pillar, granting power and slag/bloom. |
| Vault | Rootbound Ruins | Reliquary Glyphs | Rune daises among colonnades, arches and reflecting pools wake to grant a Reliquary Ward/Edge and shards, amber or copper. |
| Barrows | Cairn Fields | Barrow Wisps | Burial mounds, cairns, dead trees and drifting fog surround five shrines; circling wisps grant speed, a ward and grave materials. |
| Frostspine | Glacier Pass | Thermal Springs & Glacier Ice | Warm springs restore and ward; glossy ice patches grant a short Glacier Glide speed surge (springs are the primary sites). |
| Sunscar | Glass Dunes | Oasis & Sunstrider | Two palm oases restore the traveller; four sun-ringed dune crests grant the fleet Sunstrider boon. |
| Skyhold | Floating Isles | Wind Currents | Floating isles, cloud banks and lightning surround four wind rings that grant Skybound speed and launch the hero upward on a gale. |
| Crown | Blackglass Reach | Void Rifts | Tilted obsidian monoliths, void crystals and ground cracks guard four rifts granting Void-Touched power, a ward and rare Crown materials. |

All environment buffs are applied silently (`apply_buff(..., silent=true)`) so
each mechanic controls its own status message, and repeated triggers never
stack the same buff kind. Decorative visuals are unshaded/translucent
materials, `MultiMeshInstance3D` wheat, and `VFXKit`-guarded particles so the
world still builds cleanly headless.

## Contracts, trials and the forge

Every region's guild board offers three daily randomized contracts (seeded by
date, region and slot) drawn from hunt, gather, explore, delve, elite, portal,
treasure and defense. Accept them at the board, progress them through the
matching world action, then claim gold/XP/heal for each completed contract.
Each region also tracks a **regional trial** (visit/light waystone, clear a
dungeon, defeat the regional guardian) that pays a large completion boon with
XP; both are explicit XP-allowed quest rewards.

The HUD quest box is split into a compact **main quest** section and a **side
quest** section. Each of the ten realms has its own main questline (five rites:
wake the waystone, chart three landmarks, clear a dungeon, defeat the regional
elite, slay the sanctuary's colossal guardian) and side questline (six
on-target kills plus three realm-material gathers), written per realm in
`scripts/world/realm_lore.gd` and given by the realm's guildmaster and
quartermaster. Both sections show title, progress bar and gold/XP reward, and
their NPCs carry `!` (offer), `?` (ready) or no marker; merchant and smith carry
`$`. Quest state (`accepted`, `claimed`, `ready_notified`) and counters live in
`world_progress.realm_quests` / `quest_progress`. Completing either track marks
the quest `ready`, shows `REWARD READY`, toasts the giver's name and plays the
quest cue; claiming pays gold (and only on claim, the listed EXP) through
`grant_realm_boon(..., allow_xp=true)`.

### Shops and forges

Every realm has a dedicated shop and forge identity in
`scripts/world/realm_services.gd`: unique title, subtitle, keeper, theme,
layout, description, flavor and stock/gear presentation, priced from
`shop_meta(rid).price_scale`. `merchant` opens `RealmShopUI` and `smith` opens
`RealmForgeUI` through `scripts/world/realm_ui_factory.gd`, which binds one of
the twenty bespoke scripts in `scenes/hud/realm_ui/shop_<realm>.gd` /
`forge_<realm>.gd`. Shop stock has per-item purchase caps, a per-realm ledger
(`_purchases[rid]`) and is saved to the satchel and save file; forge crafting
(`RegionProgression.craft_gear`) validates unlock, recipe and gold, consumes
materials, equips the slot, refreshes bonuses and saves, but never grants XP.
Gear never downgrades; re-forging the same or lower tier is refused.

Regional materials are stored in `world_progress.materials`, and each realm's
gear list comes from `scenes/world/world_loot.gd` (`WorldLoot.GEAR` /
`gear_for_region`); `WorldLoot` covers every region (including `drowned_amber`
for the Vault and extra Furrows/Greyspire/Vault/Barrows pieces). HUD stats
include `RegionProgression.equipped_gear_bonus()` through `_recompute_run_stats`.

## Map UI

`scenes/hud/map_panel.gd` is now a **world atlas + live regional map**: a
10-realm grid with level bands showing lock/current/boss state, the current
realm's four sub-locations and selected-region details (waygates, dungeons,
boss, unlock reason, environment name/mechanic/summary) plus a top-down
orthographic viewport following the hero in the current region/sub-location.
The HUD zone banner reads the live region/landmark or environment site via
`RegionalWorld.zone_info_at`, and death messages name the current realm's town.

## Textures, living sky and ground cover

The world ships authored tileable textures in `assets/textures/world/`
(regenerate with `python tools/gen_world_textures.py`, then
`godot --headless --path . --import`; requires Pillow + NumPy):

- `ground_<region>.png` — one 12-file biome albedo set sampled by
  `scenes/world/regional_terrain.gdshader`, which blends near/mid/far tiled
  copies for macro variation, adds earth patches, and projects
  `detail_rock.png` onto steep slopes and ridges (`rock_amount`), plus a
  luminance bump and optional cinder vein emission.
- `detail_*.png` — one tileable grain texture per `SurfaceKit` kind (masonry,
  planks, shingles, cloth, fur, metal, rock, earth, foliage, leather, skin,
  crystal, scales, brick, hay, water, rune stone, plus `bark`). `SurfaceKit.make`
  resolves the kind automatically, or an `opts["texture"]` override (`"bark"`,
  a `detail_*` name or a `Texture2D`). `surface_detail.gdshader` samples it
  triplanar and blends it over the procedural pattern; foliage/hay sway in the
  wind and water textures drift.
- `grass_blades.png`, `wheat_stalks.png`, `wildflower.png`, `fern_frond.png` —
  alpha-cut foliage cards drawn with `scenes/world/foliage_card.gdshader`
  (up-facing normals, alpha cutoff, root shading and world-space wind sway).
  Each realm scatters its own density/tint of grass, ferns and clustered
  wildflowers as `MultiMeshInstance3D` cover (`GroundCover`), and the Furrows
  wheatfield uses 900 wheat card instances.

**Living sky** (`scenes/world/regional_sky.gdshader`): each realm configures a
sky `ShaderMaterial` (`RegionalWorld._sky_config`) with a deep top/horizon
gradient, horizon glow, sun disc + halo, two parallax cloud decks with lit tops
and shadowed cores, star field, cratered moon and aurora curtains. The sky
palette is tuned per region (clear Hearthmere day, amber Furrows, teal
Whisperwood night, ember Cinder, violet Crown, blazing Sunscar, etc.).
`AmbientDirector` recognises the shader and blends its sky top/horizon, cloud
cover/colour and star/aurora/glow strengths with `WeatherDirector` cover and
rain. `RegionalWorld._build_cloud_layer` adds slow-drifting billboard cloud
sprites, and `_build_distant_scenery` rings each map with layered mountain
massifs (snow-capped in Frostspine/Skyhold), a low skyline ridge and a distant
conifer tree line for forested realms. Fog uses `fog_sky_affect ≈ 0.055` so the
sky stays saturated; the camera defaults (`regional_map.tscn`) sit low with a
−4° start pitch so the sky and horizon are visible in normal play.

## Save additions

`SaveManager._default_run` adds:
- `realms`: `{"current": "hearthmere", "visited": ["hearthmere"]}`
- `world_progress`: discoveries, materials, equipped, keys, kills, bosses,
  elites, dungeons, contracts, trials (plus transient `arrival`).

## Terrain collision

`RegionalWorld._build_land` builds the heightfield mesh with **clockwise
(up-facing) winding** — Godot's front-face order — so both the rendered surface
and the generated `ConcavePolygonShape3D` face upward. The collision shape also
enables `backface_collision` as a safety net, so the hero can never slip through
the terrain. Every region's town spawn and every directed portal arrival
(`gate_position * 0.88`, `y = _height + 0.15`) lands on solid ground; the
character's existing fall rescue (`y < -5` → `_spawn_position`) remains as a
last-resort guard for dungeons/edge cases.

## Hero silhouette, skill icons and movement

`scenes/player/tiny_human.tscn` and `scenes/player/hero_look.gd` now build a
taller, slimmer humanoid hero (smaller head, longer legs and arms, fitted
torso, collisions 1.5 m tall) across all five outfits. `hero_look.gd` refits
each outfit's chest, sleeves, bracers, boots, collar, cape and robes to those
proportions, so the knight, hunter, wizard, rogue and kitsune read as distinct
people rather than stacked blobs.

Every one of the 54 talents has a bespoke icon under
`assets/ui/icons/skills/<skill_id>.svg` (regenerate with
`python tools/gen_skill_icons.py`, then `godot --headless --path . --import`).
`SkillLibrary.SKILL_ICONS` maps each id to its picture, so the Skill Library
cards, the HUD quick bar and the assignment screens all show a unique
silhouette matching the effect (dash boot, shield ward, volley arrows, fireball,
ice lance, lightning bolt, shadow step, knife fan, nine-tail mask, etc.).

`tiny_human.gd` layers extra movement feel on top of the procedural rig:
- Idle flourishes (`_animate_idle_stance`): every ~8 s each class performs an
  attitude beat (sword high guard, bow string-check, staff lift, knife
  flourish, kitsune sleeve spread) and a watch beat (glance over the shoulder,
  tree-line sweep, head tilt) while a slow weight shift runs underneath.
- Sprint banking: the whole body tips into hard running turns and the head
  counter-rolls to stay level.
- Landing absorb: drops from ledges or gates bend both knees into a short
  squash-and-recover, layered with the existing landing dust kick.

### Expanded class skills

Every weapon school now has ten or eleven talents (54 total: sword 11, bow 10,
staff 11, dagger 11, kitsune 11). The fifteen new skills each ship with their
own pose, VFX routine, icon, tone colour and HUD/stat wording:

- **Warrior (sword):** Rampart Bash (shield-shoulder charge, stagger + slow),
  Skewer Lunge (narrow lane pierce + bleed) and Sunforged Crescent (three
  burning arc waves).
- **Archer (bow):** Hamstring Shot (snaring low shot), Ricochet Shot (arrow
  caroming through up to four marks) and Hawk's Dive (aimed spectral hawk
  stoop).
- **Mage (staff):** Rime Nova (radial frost burst + slow), Cinder Wall (lingering
  burning zone line) and Chain Tempest (chained lightning strikes).
- **Assassin (dagger):** Venom Mist (thrown flask poison cloud), Eviscerate
  (rending cone + heavy bleed) and Coup de Grâce (execute strike with bonus
  damage against wounded targets).
- **Foxcaller (kitsune):** Fox Ward (ward + heal), Soul Lantern (restore heal
  and mana) and Kitsune Hex (curse strike that marks and weakens).

`tests/skills_smoke_test.tscn` (run with `--fixed-fps 60`) casts all 54 skills
through the real `tiny_human.tscn` against training dummies and checks icons,
school counts, poses, hit/poison/slow/ward/heal outcomes.

## Sigil Sanctuaries and the ten colossals

Every realm has a dedicated **Sigil Sanctuary** sub-location at the central arena
`(0, -30)` holding the realm's Sigil monument, a walled 7x5 labyrinth
(`scenes/world/regional_world.gd` `_build_sanctuary_maze`) leading to the
guardian arena, and a colossal guardian that exists only there. The maze is a
seeded spanning-tree labyrinth with four extra loop pairs, 5.2 m cells, 5.7 m
walls, a `SanctuaryMazeColliders` body and gatehouse pillars; the western
opening leads into the arena and the eastern opening meets the forecourt
between the sanctuary's local waygates. Each guardian is a new realm-specific
creature variant (not the realm's old elite or dungeon/regional boss), scaled
by realm index (`scale_multiplier = 1 + 0.04*i`, health `+7%*i`, damage
`+3.5%*i`). When it falls, its Sigil monument wakes, the soul appears at the
arena centre, and touching the soul grants the realm's Sigil inventory item
(`sigil_<realm>`), which is required to open the next realm's waygate.

| Realm | Kingdom | Colossal guardian | Variant |
| --- | --- | --- | --- |
| Hearthmere | The Lantern Kingdom of Hearthmere | The Briar Colossus | `briar_colossus` |
| Furrows | The Harvest Kingdom of Millcross | The Harvest Colossus | `harvest_colossus` |
| Tideglass | The Moon-Tide Kingdom of Saltmere | The Tide Colossus | `tide_colossus` |
| Whisperwood | The Rootcourt of Mosslight | The Root Colossus | `root_colossus` |
| Greyspire | The Watch Kingdom of Northwatch | The Watch Colossus | `watch_colossus` |
| Frostspine | The Winter Kingdom of Coldharbor | The Frost Colossus | `frost_colossus` |
| Cinder | The Ember Kingdom of Ashen Rest | The Inferno Colossus | `inferno_colossus` |
| Barrows | The Ninefold Kingdom of Lantern's End | The Barrow Colossus | `barrow_colossus` |
| Skyhold | The Windward Kingdom of Cloudrest | The Storm Colossus | `storm_colossus` |
| Crown | The Last Vigil of the Hollow Crown | The Crown Colossus | `crown_colossus` |

## Bestiary: seventy unique creatures

`scenes/world/bestiary.gd` (`Bestiary`) defines the full roster: the ten active
realms × (3 roaming mobs + 1 elite + 1 dungeon/regional boss + 1 sanctuary
colossal) = 60 creatures, plus the two legacy profiles (`vault`, `sunscar`) ×
5 = 10, for **70 creatures** with bespoke attack presets between them. Each
creature is sculpted from scratch at runtime by `scenes/world/creature_rig.gd`
and driven by `scenes/world/creature.gd` (`creature.tscn`, extending the legacy
`monster.gd` with bespoke idle, walk, wind-up, attack, hit and death motion).
No model is shared between species, and every attack preset has its own
telegraph, shape, timing and special effect (charged cones, rotating sweeps,
ground eruptions, projectile fans, leaps, summons, healing pulses and more).
Bestiary base stats are already scaled per region tier; `RegionalWorld` only
applies elite/rift multipliers and the sanctuary guardian scaling on top.

| Region | Roaming mobs | Regional elite | Dungeon/regional boss | Sanctuary colossal |
| --- | --- | --- | --- | --- |
| Hearthmere | Wick Moth, Bramblehog, Hollow Scarecrow | The Lantern Revenant | The Briar Warden | The Briar Colossus |
| The Golden Furrows | Golden Shrike, Harvest Effigy, Granary Gnawer | The Threshing Reaper | The Harvest Tyrant | The Harvest Colossus |
| Tideglass Coast | Saltglass Crab, Moon-Tide Jelly, Tideglass Siren | The Wrecker's Gale | The Moon-Tide Wraith | The Tide Colossus |
| The Whisperwood | Foxglove Trickster, Lantern Owl, Mossback Tortoise | The Rootbound Knight | The Elder Briar | The Root Colossus |
| Greyspire March | Causeway Raven, Causeway Sentry, Tattered Banner | The Oathless Captain | The Keep's Dead King | The Watch Colossus |
| The Cinder Wastes | Cinderhound, Ash Imp, Slag Beetle | The Cinder Colossus | The Ember Tyrant | The Inferno Colossus |
| The Ashen Barrows | Cairn Wight, Grave Moth, Moor Hound | The Cairn Champion | The Barrow King | The Barrow Colossus |
| Frostspine Range | Snowback Yeti, Rime Wisp, Glacier Wolf | The Glacier Wraith | The Blueglass Leviathan | The Frost Colossus |
| The Aether Steps | Storm Harpy, Aether Serpent, Cloud Sprite | The Storm Acolyte | The Stormward Colossus | The Storm Colossus |
| The Hollow Crown | Null Stalker, Hollow Herald, Obsidian Sentinel | The Crown Herald | The Ashen Sovereign | The Crown Colossus |
| The Moss-Crowned Vault *(legacy)* | Reliquary Golem, Drowned Acolyte, Root Crawler | The Rootbound Acolyte | The Rimebound Reliquary | — |
| The Sunscar Expanse *(legacy)* | Glass Scarab, Dune Asp, Mirage Djinn | The Dune Tyrant | The Glass Pharaoh | — |

Dungeon pools and bosses pull from the same roster (`RegionAtlas.profile(region).monsters`),
and the roaming Rift Surge event summons that region's own creatures. The
legacy `monster.tscn`/`monster.gd` remains only as a fallback path.

## Per-region score and soundscape

There are no audio files: every realm's music and ambience are synthesised live
on the audio thread's playback buffers.

- `scenes/world/procedural_music.gd` (`ProceduralMusic`) is a small generative
  score engine. A 16-step sequencer drives a four-bar chord progression, an
  arpeggio, a bass line, a 32-step lead motif and a percussion pattern using a
  bank of hand-written voices: sine/triangle/soft-saw/warm-square waves, flute,
  crystal bell, Karplus-Strong plucked strings, organ, choir, low-passed horn,
  theremin, reed/ney and fiddle, plus a kick/frame drum/rim/shaker/tambourine/
  gong kit. A feedback comb adds space. Each region has its own root, scale,
  tempo, progression, motifs, instrument palette and reverb, seeded so its
  opening phrase is stable.
- `scenes/world/procedural_ambience.gd` (`ProceduralAmbience`) mixes continuous
  filtered-noise layers (gusting wind, rustling leaves/wheat, rain hiss, surf
  swell, stream, insect shimmer, ember hiss, void sub-drone) with scheduled
  one-shot voices: songbirds, gulls, crows, ravens, hawks, owls, frogs, wolves,
  moon-whales, water drips/bubbles, wind chimes, thunder and fire crackle. The
  mix follows `WeatherDirector` live: storm rain thickens and brightens the bed
  while birds and wildlife fall silent, and wind gusts track `wind_level`.
- `scenes/world/audio_director.gd` (node `AudioDirector` in
  `scenes/world/regional_map.tscn`) streams both generators through
  `AudioStreamPlayer`/`AudioStreamGenerator` at 22.05 kHz (score) and 16 kHz
  (ambience), fades each region in over ~1.8 s, feeds the weather state, and
  ducks under both music and ambience (plus indoor hush on the ambience) while
  `DungeonManager.is_inside_dungeon()` is true. On headless/CI runs or machines
  without an audio device it skips playback but still builds the generators.

| Region | Score identity | Soundscape character |
| --- | --- | --- |
| Hearthmere | D major, 84 bpm — plucked lute arpeggio, soft organ, pastoral flute | Mild wind, stream, songbirds, distant owl |
| The Golden Furrows | G major, 108 bpm — bouncing banjo plucks, fiddle lead, tambourine | Strong wheat rustle, insects, occasional hawk, windmill chimes |
| Tideglass Coast | A dorian, 74 bpm — choir pad, glass bells, slow crystal melody | Surf swells, gulls, bubbles, far moon-whale moan, thunder |
| The Whisperwood | E dorian, 68 bpm — bell motif, harp plucks, breathy choir | Hushed wind, stream, songbirds, owl calls |
| Greyspire March | D minor, 90 bpm — low horn pad, snare/rim march, brazen horn lead | Keening wind, crows, distant wolf, banner chimes |
| The Cinder Wastes | C phrygian, 114 bpm — saw drone, gritty fiddle, driving war drums | Hot gusts, ember hiss and crackle, void rumble, thunder |
| The Moss-Crowned Vault | F# minor, 60 bpm — organ pad, chanting lead, deep gong/bell | Hollow draft, water drips, ravens, drowned moan, low void tone |
| The Ashen Barrows | B harmonic minor, 64 bpm — theremin lead, choir pad, tolling bell | Moaning wind, ravens, owls, void drone, thunder |
| Frostspine Range | E lydian, 72 bpm — glassy crystal arps, bell melody, airy choir | Cold gale, ice chimes, sparse hawks, distant wolf howls |
| The Sunscar Expanse | D phrygian dominant, 96 bpm — oud plucks, ney reed lead, frame drums | Dry wind, oasis trickle, hawks, hot insect shimmer |
| The Aether Steps | A lydian, 98 bpm — fast harp arpeggios, crystal bells, choir | High-altitude gale, aether chimes, hawks, frequent thunder |
| The Hollow Crown | Bb dark minor, 76 bpm — organ drone, wide-vibrato theremin, gong | Beating void drone and whispers, ravens, dark chimes, thunder |

`tests/audio_smoke_test.tscn` renders every region's score and ambience
offline, checks unique plans/fingerprints, levels, stereo motion, storm and
indoor responses, and realtime headroom.

## Tests

- `tests/boot_smoke_test.tscn` boots into the new regional map.
- `tests/regional_world_smoke_test.tscn` validates all 12 region profiles and
  symmetric routes, materials/gear coverage, contracts (accept/progress/claim),
  boss readiness, dungeon enter/exit, portal travel with arrival position,
  regional forge stats and per-region portals/points. It also runs a
  ground-contact regression sweep: all 12 town spawns and all 40 directed
  portal arrivals must settle on the ground (`is_on_floor()`, `y > -1.6`,
  within 1.2 m of `surface_height`). It also verifies that every realm's
  `RegionEnvironment` builds its sites and features, exposes zone info, and
  triggers its primary environmental mechanic when the hero steps onto the
  primary site. It also checks that `AudioDirector` is present, follows the
  loaded region, has built its score/ambience generators, and skips playback on
  the headless driver.
- `tests/audio_smoke_test.tscn` validates the procedural audio engine: 12
  distinct music and ambience plans/fingerprints, valid patterns, no NaN/Inf,
  healthy levels, stereo motion, storm thickening, indoor hushing and realtime
  render headroom.
- `tests/bestiary_smoke_test.tscn` validates the 60-creature bestiary roster,
  rigs, attack presets and region integration.
- `tests/skills_smoke_test.tscn` (run with `--fixed-fps 60`) casts all 54 class
  skills against dummies and validates icons, poses, damage, statuses, wards and
  heals.
