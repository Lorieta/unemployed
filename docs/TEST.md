### QA

## Infinite Dungeon (Under-Reach)

The dungeon runs embedded inside Verdant Reach: a briar-sealed cave mouth in
the western rocks, set back from the wayshrine, leads down into the Under-Reach
in a dedicated layer ~120 m below the world. There is no menu button; the
standalone `scenes/dungeon/dungeon.tscn` remains as a developer harness.

### Automated checks

Run from the project root with Godot 4.7 headless:

```
godot --headless -s res://scripts/dungeon/debug_check.gd       # pure layout logic (connectivity, boss depth, room counts, style validity)
godot --headless -s res://scripts/dungeon/debug_escape.gd      # style rotation, Collapsing Vault, traps, full-clear gate/stair, restore, high-floor mobs
godot --headless -s res://scripts/dungeon/debug_sim.gd         # standalone harness: gating, room clears, boss, descend to depth 2
godot --headless -s res://scripts/dungeon/debug_world_sim.gd   # world integration: entrance gating, entry, ascend/exit, lighting, restore
godot --headless -s res://scripts/dungeon/debug_persistence.gd # continued save: lit shrine restored, entrance stays open without re-lighting
godot --headless -s res://scripts/dungeon/debug_boss_respawn.gd # named-boss return timing after mark_defeated
godot --headless -s res://scripts/dungeon/debug_chest.gd       # treasure cache loot, one-shot open, open state restored on revisit
godot --headless -s res://scripts/dungeon/debug_gear.gd        # class relic tokens, stat deltas, boss hoards, save idempotence
```

Each prints a result line and exits non-zero on failure. The layout and runtime
simulations use a random seed every run, so repeat launches to sample different
layouts. `debug_escape.gd` additionally pins its own seed so trap-type checks
stay deterministic.

### Floor shapes and the escape stage

- Five floor styles exist: **Twisting Warrens**, **Long Gauntlet**,
  **Crossroads**, **Ringed Halls** and **The Collapsing Vault**.
- The four normal styles rotate with depth, so consecutive floors never share a
  style. A seeded offset keeps separate runs from lining up.
- Styles change cell spacing, room sizes, growth rules and the number of maze
  loop corridors. Ringed Halls are the most tangled; the Gauntlet is the most
  linear.
- Every fifth depth is **The Collapsing Vault** (`escape`): a linear,
  monster-free run of trap chambers. Crossing each chamber's far-side exit
  clears it, and the exit stair rises only once every chamber is behind you.
  There is no warden on this stage.

### Traps and gating

- Six trap types share `scripts/dungeon/dungeon_trap.gd`: **spike**, **flame**,
  **darts**, **crusher**, **beam** and **sweeper**. Damage scales with depth.
- Corridors only use the compact floor traps (**spike**, **flame**) and offset
  them down the lane, clear of the gatehouse posts and the raised portcullis.
  The big rigs (crusher, beam, sweeper) are confined to combat halls and trap
  chambers.
- A gate starts shut when the room it leaves is an uncleared combat hall or
  trap chamber, or when it leads into the boss lair. Trap chambers seal when
  entered and reopen on both sides once their far exit is crossed.
- The boss gate (and the escape stair) opens **only** when every combat hall
  and trap chamber on the depth is cleared. The check counts room state rather
  than an incremental tally, so restoring a floor reopens it correctly.

### Enemy depth tiers

- Depth 1: mossling, briar wolf.
- Depths 2-3: briar wolf, wisp, ember hound.
- Depths 4-5: ember hound, cinder imp, barrow wight.
- Depths 6-8: cinder imp, barrow wight, grave knight.
- Depths 9-11: barrow wight, grave knight, obsidian stalker, hollow acolyte.
- Depths 12+: obsidian stalker, hollow acolyte, cinder colossus, ash revenant.
- Wardens: Briar Warden (1-2), Barrow King (3-5), Frost Wraith (6-8),
  Ember Tyrant (9-11), Ashen Sovereign (12+). Escape depths have no warden.

### Manual QA checklist

- [ ] The wayshrine is dark at the start; walking up to the briar-sealed cave mouth in the western rocks (`-20, -76`, facing the shrine path) targets the entrance and shows "The cave is sealed by briars - light the wayshrine". Pressing E explains that the shrine must wake first.
- [ ] After lighting the shrine, approaching the cave mouth shows "Descend into the Under-Reach"; pressing E drops the hero into the Moss Crypt entrance and the world darkens around the hero.
- [ ] The hero spawns just inside the entrance's first door; an ascent stairwell waits in the room center.
- [ ] Walking into a combat room slams the door shut behind you (portcullis bars) and the hall holds 2+ monsters.
- [ ] Clearing every monster in the hall reopens the gates with a toast.
- [ ] Deeper halls, side chambers and the warden's door stay shut until every combat hall and trap chamber is cleared.
- [ ] Each depth reads differently: room spacing, room sizes and maze shortcuts shift between the five floor styles.
- [ ] Depth 5 (and every fifth depth) is the Collapsing Vault: no monsters or warden, trap chambers instead, and a dense spread of traps.
- [ ] Corridor traps never clip the gatehouse or block the doorway; heavy rigs (crusher, beam, sweeper) appear only inside rooms.
- [ ] Entering a trap chamber seals it; crossing its far-side exit opens it again and advances the clear count.
- [ ] Clearing the last trap chamber on the Collapsing Vault raises the exit stair.
- [ ] Entering the boss room wakes the dormant warden (braziers ring the dais).
- [ ] Defeating the warden spawns the spiral descend stair on the far side of the dais with a toast.
- [ ] Monsters change with depth: wisps and ember hounds early, barrow dead and grave knights in the middle, obsidian stalkers, hollow acolytes, ash revenants and cinder colossi deepest. The Ashen Sovereign rules depths 12+.
- [ ] Pressing E at the descend stair drops you at the next depth (healing pause +25), with stronger monsters (≈ +18% per depth) and the next floor style.
- [ ] Ascending a floor preserves it: cleared halls and trap chambers stay cleared, the warden stays dead, the boss gate stays open, and the hero is placed at the descend stair that was used to leave.
- [ ] Using the ascent stairwell in the Depth 1 entrance returns the hero to the exact surface spot and restores daylight/fog.
- [ ] Voluntary exit resets the run: re-entering starts a fresh Depth 1.
- [ ] Dying in the dungeon (game-over) sends the hero back to the surface spawn with the run reset.
- [ ] No fall-rescue misfires while inside the dungeon; walking off the surface map still respawns the hero if the dungeon's gate logic allows.
- [ ] ESC pause, skill slots and inventory all behave inside the dungeon floors.
- [ ] Every treasure room holds a glowing **Grand Cache**; opening it shakes the chest, throws the lid, spills light and coins, and adds gold plus 3 item stacks to the satchel and purse.
- [ ] Some combat halls hide a smaller **Old Cache**; it uses the same opening animation and a smaller common haul.
- [ ] An opened cache cannot be opened again, and climbing down then back up restores it in its open pose without a second haul.
- [ ] Using a potion from the satchel removes one stack; the last use removes the empty stack from the grid instead of leaving a `0` entry.
- [ ] Continue restores the exact saved satchel, including an intentionally empty one, and dungeon loot is written to the save immediately.

### Persistence and overworld return

- [ ] Light the wayshrine, then quit to the title screen and choose Continue. The shrine is already lit (no re-lighting needed), the cave mouth shows "Descend into the Under-Reach", and E opens the dungeon normally.
- [ ] A save that has `story_stage >= 4`, `shrine_lit`, or `boss_defeated` keeps the cave open even if the shrine scene loads dark.
- [ ] After a save is reloaded, the shrine's crystal, light and rune ring are all restored without replaying the lighting pulse.
- [ ] Touch a lit shrine while wounded: the blessing refills health and mana, saves the run, and reports a 90-second cooldown on the next touch.
- [ ] Touch a lit shrine at full health and mana: it says the hero is already whole and does not start the cooldown.

### Overworld boss respawns

- [ ] Kill the Briar Warden: it stays down, the arena quiets, and it returns to the arena at full health after roughly 240 seconds.
- [ ] Kill the Barrow King: it returns after roughly 300 seconds.
- [ ] A boss saved as defeated starts down on Continue but still keeps its return clock.
- [ ] Dungeon bosses still stay dead for the floor's lifecycle (`boss_respawns` is off for dungeon-spawned elites).

### Hearthmere and Thorned Field dressing

- [ ] Hearthmere shows the communal bread oven and bread cart near the north road/market, the chapel bell frame, and three bee skeps beside the chapel wall.
- [ ] The north road has its own lamps, a granary signpost and a chapel bench; the plaza, practice field, gate road and shop fronts stay clear.
- [ ] The Thorned Field shows the poacher's camp in the western briars, the memorial below the ruined arch, the old orchard and grave row to the east, and the prayer posts at the shrine's edge.
- [ ] All new props stay clear of the field road, shrine ring, cave approach, Warden arena and fixed monster spawns.

### The Hollow Crown (third surface land)

- [ ] The Ashen Barrows still run south from the field's burnt gateposts to the crown-gate at `z = -157`; ember hounds, cinder imps, grave-frost wights and the Barrow King hold it.
- [ ] The crown-gate is a wall of black glass and gold seams. It yields only after the Barrow King has been broken; before that, pressing E explains that the barrow king must fall first.
- [ ] Past the gate, the Hollow Crown runs from `z = -157` to a hidden far boundary near `z = -215`, dressed with obsidian pillars, crown banners, broken statuary and cinder braziers.
- [ ] Obsidian stalkers, hollow acolytes and cinder colossi patrol the new land; they hit harder and move faster than the barrows' dead.
- [ ] The Ashen Sovereign waits on the throne dais at the far end; waking it starts the boss bar and a unique crown-gold arena.
- [ ] Defeating the Ashen Sovereign awards its guaranteed boss hoard (gold, greater potions, soulstone and a class relic) and leaves the throne quiet.
- [ ] The zone banner, minimap and large map all read **THE HOLLOW CROWN** south of `z = -157`.
- [ ] The far boundary at `z = -215` is a hidden wall: the hero cannot walk off the edge, and no wall or hill clips the road, dais or monster spawns.
- [ ] Existing town walls, gate, trap lanes, doorways, shrine and cave approach are unchanged by the new land; no geometry overlaps or z-fights.

### Class relics and boss hoards

- [ ] Each of the five heroes has one relic weapon and four relic armour pieces (head, body, hands, feet), bound to that class only.
- [ ] Chests may roll a class relic as an extra reward on top of their normal haul; the same cache always resolves to the hero who opens it.
- [ ] Opening a relic from a cache or satchel binds it immediately: the paper-doll shows the piece, the stat line updates, and a toast names the relic and its stats.
- [ ] A relic weapon renames the Main Hand row and its tooltip; the armory still owns the moveset choice.
- [ ] Relics are permanent: they cannot be used twice, do not take a satchel slot, and survive saving/continue.
- [ ] Every boss kill (Barrow King, Frost Wraith, Ember Tyrant, Ashen Sovereign) always grants the next missing relic plus a hoard; once the set is complete, the boss pays a gold fallback instead.
- [ ] Continuing a save restores the owned relics and the final totals exactly once — reopening the same save does not stack power, ward, health or mana a second time.
- [ ] A foreign-class relic id in a save is ignored rather than equipped.
- [ ] Each relic slot offers four tiers (hero levels 1 / 5 / 10 / 16). A cache or boss hoard opened at a higher level binds the stronger tier and replaces the lower one in that slot instead of adding a sixth relic.
- [ ] Only the best owned tier per slot counts toward power, ward, health and mana; the paper-doll and satchel still show the relic's tier label.
- [ ] Reaching a new relic tier (5, 10, 16) adds a "new relic tier" line to the level-up toast.

### Inventory, drag-and-drop and hover

- [ ] The satchel is a fixed 20-slot grid with holes; items keep the exact slot they were placed in instead of collapsing to the left.
- [ ] Dragging an item shows a native drag preview with its icon and name, and the source slot dims while it is held.
- [ ] Dropping an item on an occupied slot swaps the two stacks; dropping on an empty slot moves it; dropping outside the grid cancels cleanly.
- [ ] Emptying a stack (using the last potion) leaves a hole rather than shifting the rest of the pack.
- [ ] Hovering a satchel item, an equipped relic, an armory weapon or an off-hand updates the right-hand DETAILS card with name, tier and stats; leaving the slot restores the default detail.
- [ ] Manual layout survives quit/continue: `item_order` is written to the save, and an older save without it still loads in the default order.
- [ ] Clicking a grid slot still uses the item; drag and click do not double-fire.

### Quick item slots (6-0)

- [ ] Item slots 6-0 start empty on a new game and on any older save that has no `item_slots` entry.
- [ ] Opening the satchel shows a **QUICK BAR · 6-0** strip; dragging a consumable from the grid onto a socket assigns it and shows its icon plus live stack count.
- [ ] Assigning an item that already sits in another socket vacates the first one, so each consumable has one home.
- [ ] Right-clicking a quick socket clears it and restores the empty-slot hint.
- [ ] Clicking a socket (or pressing 6-0) uses the item; a full bar, an empty socket or a zero stack does not start the cooldown.
- [ ] The satchel mirror and the HUD quick bar stay in sync; a stack that drops to zero shows ×0 instead of clearing the assignment.
- [ ] Quick assignments persist through quit/continue via `item_slots`, and reloading keeps the same five sockets.

### Combat feel and effects

- [ ] Melee swings, Earth Splitter's furrow and projectile hits throw a brief spray of coloured sparks at the point of impact.
- [ ] Walking and sprinting kick small dust puffs at the planted foot; landing from a jump or ledge throws a radial burst scaled by fall speed.
- [ ] Taking a blow shakes the camera (harder hits shake more) and blooms a red rim at the screen edges that fades back into the normal vignette.
- [ ] Toasts fade and slide into place, and overlays (inventory, journal, skills, map, settings) scale and fade in and out.
- [ ] The hero blinks at irregular intervals, and drawing a weapon or off-hand springs it into the hand instead of popping.

### Ambiance and the hero

- [ ] The overworld sun drifts slowly, the ambient light breathes, and every lamp, brazier and forge flickers on its own phase.
- [ ] A field of dust motes follows the camera in the Reach and in the dungeon; motes wrap around the lens instead of popping at the edge of the shot.
- [ ] Entering the Under-Reach darkens the surface sun and fog without the ambiance director undimming the crypt; climbing out restores the daylight.
- [ ] Dungeon torches, sconces and braziers spawned after the floor is built still flicker, and freed lights are dropped without errors.
- [ ] Scripted lights keep their own animation: opening a cache flares its glow, a spent rune pulses and fades, and an arming trap lights up without the ambiance flicker fighting it.
- [ ] Extra fireflies/pollen drift over the town, gate road, barrows and crown; butterflies and falling leaves read around the field's dead trees.
- [ ] The hero has a soft contact shadow, a filled neck seam, a collar with brass trim and shoulder studs, and metal/leather catch a subtle clearcoat highlight.
- [ ] Rim lighting keeps the hero legible against the new fog in all five outfits; no outfit clips through the collar or shadow.
- [ ] The world remains deterministic: reloading the same save lays out the same town, monsters and loot.

### Camera, settings and optional sound

- [ ] Moving the mouse up looks up and moving it down looks down; horizontal look is not inverted.
- [ ] The rig starts slightly above the hero looking down, mouse look eases rather than snapping, and the pitch clamps short of flipping over.
- [ ] Sprinting eases the field of view wider and the camera leads the hero; stopping settles both back without a snap.
- [ ] The camera pulls in when a wall, gate jamb, hill or pillar would come between the lens and the hero, and never sinks through the floor.
- [ ] Settings → Display: fullscreen toggles immediately and is remembered across restarts.
- [ ] Settings → Audio: master volume moves in 1% steps and mutes cleanly at 0%.
- [ ] Settings → Camera: look sensitivity scales mouse look and is remembered.
- [ ] Settings → Interface: the control-hint card and cinematic vignette toggle immediately and persist.
- [ ] Preferences are written to `user://settings.cfg` and are separate from the run save, so a new game keeps them.
- [ ] Optional sound cues play for UI buttons, looting, binding a relic, level-up, a normal kill, a boss kill and death; they respect master volume and require no external audio files.
- [ ] Muting master volume silences every cue without errors.

### Map and minimap

- [ ] The large map lists Hearthmere, the Thorned Field, the Under-Reach, the Ashen Barrows and the Hollow Crown, and its zone readout follows the hero into the crown.
- [ ] The live map camera follows the hero smoothly and shows the new land without clipping the panel.
- [ ] The minimap draws a compass ring, intercardinal ticks, a north marker and a centred hero arrow.

### Anime art pass and combat juice

- [ ] The hero, villagers and named elites read as cel-shaded: banded diffuse, a soft rim, and a crisp ink contour around garments, skin, hair and boss silhouettes.
- [ ] Rank-and-file monsters share the toon shading and rim without an outline, keeping a full field cheap on the mobile renderer.
- [ ] The Reach is brighter and more saturated with a warmer sky, softer aerial haze and stronger magic bloom; the Under-Reach keeps its gloom but purple-blue torchlight and spell glow bloom harder.
- [ ] Breaking a monster's poise shoves the body away from the blow for a beat, on top of the white flash and floating damage number.
- [ ] Heavy swings pause the attack clock for a few frames on contact (staff longest, dagger shortest) so hits land with weight without slowing the whole game.
- [ ] Weapon trails are additive ribbons with a brighter core; a swing leaves a visible arc instead of a thin thread.
- [ ] Consecutive hits within the window stack the bottom-centre combo counter ("3 HIT · CLEAN" upward); taking damage or waiting clears it.
- [ ] Weapon idle language differs by class: the knight's blade settles, the rogue's knife bounces, the wizard's staff drifts, the hunter's bow stays quiet and the fox relic floats.
- [ ] Killing a field beast pops a small green ring; felling a named elite throws a wide gold ring and a heavier camera jolt.
- [ ] Casting a spell (not a plain arrow) briefly spills its colour onto the ground and nearby foes, then the light fades.

### Class identity, movement and combos

- [ ] Each class drives differently: the dagger turns and accelerates fastest, the staff is heaviest, the bow keeps 58% speed while attacking, the kitsune glides and the sword brakes while planted.
- [ ] `Q` dodges in the movement direction, or backsteps when standing still. Distance, recovery and i-frames differ by class, and a hit during the dodge shows "Evaded." instead of a one-point scratch.
- [ ] Dodge silhouettes differ: the knight steps with a steel ring, the hunter backsteps with dust and speed lines, the invoker blinks through motes, the assassin rolls and the foxcaller glides on embers.
- [ ] Attacks chain while the rhythm holds, and the last step of each chain is a finisher: a wide gold sword shockwave, an extra dagger lunge stab, a wider staff shockwave, a piercing gold arrow, or a five-wisp kitsune fan.
- [ ] Idle body language differs out of combat: the knight settles his weight and glances, the hunter scans the tree line, the invoker leans on the staff, the rogue bounces on his toes and flicks the knife, the foxcaller floats and sways.
- [ ] Sword combos draw three distinct arcs (horizontal opener, rising backhand, overhead finisher), and each hit throws a matching crescent slash.
- [ ] The archer's off-hand visibly nocks an arrow, draws it with the string, and releases it as the shot flies; the bow stays upright through the whole stance.
- [ ] The invoker leads the run with an open hand, and every staff attack or spell blooms a spinning rune circle at the caster's feet.
- [ ] The assassin moves in a low, closed ninja run with a reverse-grip knife, while the foxcaller bounds on out-held forepaws with streaming tail and twitching ears.
- [ ] The illusion clone copies the dressed hero rig (outfit, weapon, cape, tail) as a ghost, with its own ground rune, instead of a floating capsule.
- [ ] The journal's WEAPONS OF THE ROAD section lists each class's stance name and passive, and the HUD hint card and journal notes mention `Q`.
- [ ] Swapping weapons resets the combo chain and dodge state without leaving an active hitbox or weapon trail behind.

### Known limitations

- No ceilings (third-person camera stays unobstructed); corridors read as open shafts.
- Room footprints stay square-ish; floor styles vary their spacing, size and loop count rather than their outline.
- Treasure room grants one heal blessing on entry; skill rewards arrive with Sprint 3 integration.
- The surface ground is a finite slab (220 × 390, centred at `z = -42`) so the dungeon can sit below it and the eye can carry past the Hollow Crown; walking off the map edge inside the town boundary walls is still blocked by invisible fences.
