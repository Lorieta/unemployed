# The Regional World of Elder Sigil

The playable world is now a portal-connected network of **12 standalone region
maps** (`scenes/world/regional_map.tscn`, built by `scenes/world/regional_world.gd`).
The main menu's **NEW JOURNEY** and **CONTINUE** both launch this scene. The old
Verdant Reach scene remains in the repository for legacy debug scenes only.

## Regions and waygates

Each region is a full ~176×176 map with its own landform, palette, sky/fog,
weather, town architecture, ecology and loot. Regions are joined by physical
waygate arches (`scenes/world/region_portal.gd`). Their route graph is symmetric:

- Hearthmere ↔ Furrows, Whisperwood, Tideglass
- Furrows ↔ Hearthmere, Greyspire, Cinder
- Tideglass ↔ Hearthmere, Sunscar
- Whisperwood ↔ Hearthmere, Vault, Cinder
- Greyspire ↔ Furrows, Barrows, Vault, Frostspine
- Cinder ↔ Furrows, Whisperwood, Barrows, Sunscar
- Vault ↔ Whisperwood, Greyspire, Crown, Skyhold
- Barrows ↔ Greyspire, Cinder, Crown, Frostspine
- Frostspine ↔ Greyspire, Barrows, Skyhold
- Sunscar ↔ Cinder, Tideglass, Skyhold
- Skyhold ↔ Vault, Crown, Frostspine, Sunscar
- Crown ↔ Vault, Barrows, Skyhold

All region data, routes, landmarks, caches, dungeons, bosses and unlock needs
live in `scripts/world/region_atlas.gd`. `scripts/world/region_progression.gd`
is the autoload owning unlocks, travel, arrival gates, contracts, trials, keys,
gathering and the forge. Travel is validated on interact: the destination must
be adjacent in the route graph and unlocked (level, discoveries, boss kills and
similar requirements — see `is_unlocked` / `travel_requirement`). On travel the
save's `realms.current` and `world_progress.arrival` are written and the map
reloads; the hero arrives beside the matching return waygate and that spot
becomes their respawn point.

## What each region contains

- A regional **town** with style-specific houses, plaza/fountain, sign, six NPCs
  (guildmaster, merchant, smith, healer, guide, quartermaster), a guild board,
  forge and waystone. Town NPCs route through `RegionProgression.talk_to_npc`.
- Five named **landmarks** (discover by interacting; pay gold/XP; count toward
  boss readiness and `explore` contracts) and two **treasure caches**, some
  sealed behind level/material/key/boss requirements.
- 27 regional **gathering nodes** cycling through the region's three materials.
- Three **monster territories** (24 roaming monsters), one named **regional
  elite**, an arena and a dormant **regional boss**. The boss wakes only when
  `RegionProgression.is_boss_ready(region)` is true: waystone lit, elite
  defeated, three landmarks found and the main dungeon cleared. Boss and elite
  kills, materials and guards are recorded for contracts and trials.
- Two **dungeons** per region (`dungeon_id` in `RegionAtlas`): a main dungeon and
  a second, usually gated dungeon. Entering calls
  `DungeonManager.enter_dungeon(region_id, dungeon_id)`; the manager rolls a
  region-specific seed, monster pool, boss, scaling and a themed biome from
  `DungeonRoomBuilder.BIOMES` (moss, ember, frost, sun temple, storm
  observatory, void sanctum, drowned halls, rootbound warren, keep catacomb,
  lantern ossuary, granary cellar). Boss kills call
  `RegionProgression.record_dungeon_clear`; clearing the main dungeon of a region
  also satisfies the delve contract and trial step.
- A **roaming world event**: every ~170 seconds a Rift Surge opens with four
  scaled regional monsters. Clearing all four records the event (defense
  contract), grants regional materials plus gold/XP and a heal.

- A **living environment** unique to each realm ("RegionEnvironment",
  `scenes/world/region_environment.gd`): natural set-pieces plus a playable,
  cooldown-gated environmental mechanic tied into buffs, boons, XP, healing and
  regional materials. Sites show floating labels, appear in the HUD zone
  banner via `zone_info_at`, and are described in the atlas (`environment`
  metadata in `RegionAtlas.PROFILES`). See the table below.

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
Each region also tracks a **regional trial** (visit/light waystone → clear a
dungeon → defeat the regional boss) that pays a large completion boon.

Regional materials are stored in `world_progress.materials`. Each region's
forge (`RegionProgression.open_forge`) lists its regional gear patterns from
`scenes/world/world_loot.gd`; `craft_gear` checks the region is unlocked, the
recipe and gold are available, consumes materials and equips the piece if it is
better than the current one in that slot. `WorldLoot` now covers every region
(including `drowned_amber` for the Vault and extra Furrows/Greyspire/Vault/
Barrows pieces), and HUD stats include `RegionProgression.equipped_gear_bonus()`
through `_recompute_run_stats`.

## Map UI

`scenes/hud/map_panel.gd` is now a **world atlas + live regional map**: a
12-region grid showing lock/current/boss state, selected-region details
(waygates, dungeons, boss, unlock reason, environment name/mechanic/summary)
and a top-down orthographic viewport following the hero in the current region.
The HUD zone banner reads the live region/landmark or environment site via
`RegionalWorld.zone_info_at`, and death messages name the current region's
town.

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

## Bestiary: sixty unique creatures

`scenes/world/bestiary.gd` (`Bestiary`) defines the full roster: 12 regions ×
(3 roaming mobs + 1 elite + 1 boss) = 60 creatures with **262 attack presets**
between them. Each creature is sculpted from scratch at runtime by
`scenes/world/creature_rig.gd` and driven by `scenes/world/creature.gd`
(`creature.tscn`, extending the legacy `monster.gd` with bespoke idle, walk,
wind-up, attack, hit and death motion). No model is shared between species, and
every attack preset has its own telegraph, shape, timing and special effect
(charged cones, rotating sweeps, ground eruptions, projectile fans, leaps,
summons, healing pulses and more). Bestiary base stats are already scaled per
region tier; `RegionalWorld` only applies elite/rift multipliers on top.

| Region | Roaming mobs | Regional elite | Regional boss |
| --- | --- | --- | --- |
| Hearthmere | Wick Moth, Bramblehog, Hollow Scarecrow | The Lantern Revenant | The Briar Warden |
| The Golden Furrows | Golden Shrike, Harvest Effigy, Granary Gnawer | The Threshing Reaper | The Harvest Tyrant |
| Tideglass Coast | Saltglass Crab, Moon-Tide Jelly, Tideglass Siren | The Wrecker's Gale | The Moon-Tide Wraith |
| The Whisperwood | Foxglove Trickster, Lantern Owl, Mossback Tortoise | The Rootbound Knight | The Elder Briar |
| Greyspire March | Causeway Raven, Causeway Sentry, Tattered Banner | The Oathless Captain | The Keep's Dead King |
| The Cinder Wastes | Cinderhound, Ash Imp, Slag Beetle | The Cinder Colossus | The Ember Tyrant |
| The Moss-Crowned Vault | Reliquary Golem, Drowned Acolyte, Root Crawler | The Rootbound Acolyte | The Rimebound Reliquary |
| The Ashen Barrows | Cairn Wight, Grave Moth, Moor Hound | The Cairn Champion | The Barrow King |
| Frostspine Range | Snowback Yeti, Rime Wisp, Glacier Wolf | The Glacier Wraith | The Blueglass Leviathan |
| The Sunscar Expanse | Glass Scarab, Dune Asp, Mirage Djinn | The Dune Tyrant | The Glass Pharaoh |
| The Aether Steps | Storm Harpy, Aether Serpent, Cloud Sprite | The Storm Acolyte | The Stormward Colossus |
| The Hollow Crown | Null Stalker, Hollow Herald, Obsidian Sentinel | The Crown Herald | The Ashen Sovereign |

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
