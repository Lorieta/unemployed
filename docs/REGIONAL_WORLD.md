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

Every one of the 39 talents has a bespoke icon under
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
  primary site.
