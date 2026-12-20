# Controls

## Main menu, classes and appearance

- **NEW JOURNEY** - Leave the title screen for the class and appearance forge.
- **CONTINUE** - Resume the last saved run (shown when a save exists).
- **SETTINGS** / **QUIT** - Open the settings overlay or close the game.
- **Click a class row** - Preview WARRIOR, ARCHER, MAGE, ASSASSIN or KITSUNE
  (weapons: longsword, longbow, quarterstaff, dagger, kitsune relic).
- **Drag the stage** - Turn the live 3D hero preview; release to keep the angle.
- **Left / Right turn buttons** - Rotate the preview a step at a time.
- **AUTO-TURN** - Toggle the idle turntable.
- **TRUE NAME** - Type the hero's name (up to 16 characters); Enter begins.
- **Hairstyle / Face / Stature arrows** - Cycle options
  (Cropped, Flowing, Braided, Topknot; Clear, Battle Scar, War Paint, Bearded;
  Slight, Standard, Tall).
- **Hair colour / Skin tone / Eyes swatches** - Pick a colour live.
- **RANDOMISE LOOK** / **CLASS DEFAULT** - Roll a random look or restore the
  class's curated default.
- **BEGIN THE JOURNEY** or **Enter** - Start the run with the chosen look.
- **< BACK** - Return to the landing menu.

## Movement

- **WASD** or **Arrow Keys** - Move character
- **Shift** - Run
- Each class moves differently: the dagger turns and accelerates fastest, the
  staff is heaviest, the bow keeps more speed while attacking, and the kitsune
  glides through its stride. Every class also has its own walk, run, idle and
  weapon-hold animation: the sword marches wide and planted, the bow prowls on
  loaded knees, the staff glides with trailing toes, the dagger slinks in a
  deep tuck and the kitsune bounds in a high-knee prance.

## Combat

- **Left Click** or **Space** - Attack with the equipped weapon
- Attacks chain while the rhythm holds; the last blow of each class chain is a
  finisher with its own effect and extra impact.
- A press made a moment too early is remembered: it fires the instant the swing
  or cooldown clears instead of being dropped.
- **Q** - Class dodge. The knight steps, the hunter backsteps, the invoker
  blinks, the assassin rolls and the foxcaller glides on embers. Each dodge has
  its own distance, recovery and brief invulnerability. Once a strike has
  landed, a dodge can cancel the rest of the swing's recovery.
- **1** - **5** - Use the skill assigned to that slot. Each weapon school now
  offers ten or eleven talents (54 total, browsable with **K**), and each has
  its own cast pose, VFX and icon. Beyond the earlier kit, the newer techniques
  are **Rampart Bash / Skewer Lunge / Sunforged Crescent** (sword),
  **Hamstring Shot / Ricochet Shot / Hawk's Dive** (bow), **Rime Nova / Cinder
  Wall / Chain Tempest** (staff), **Venom Mist / Eviscerate / Coup de Grâce**
  (dagger) and **Fox Ward / Soul Lantern / Kitsune Hex** (kitsune). Each weapon
  school also includes one **Ultimate** talent (tagged `ULTIMATE` in the skill
  library) with a bespoke cast animation and a field-wide multi-stage effect:
  Sovereign's Verdict, Starfall, Arcane Cataclysm, Thousand Shadows and
  Nine-Tail Requiem.
- **Right Click** (hold) - Orbit the camera

## World and weather

- The weather runs on its own: clear skies roll into clouds, a sun shower, rain
  and a storm, then clear again. Rain, petals, mist and the lighting/fog/sky mood
  all follow the same cycle; no input is needed. Tests and screenshots can pin it
  with `WeatherDirector.weather_override` (`clear`, `cloudy`, `sun_shower`,
  `rain`, `storm`).
- The kitsune carries nine animated, fur-tufted tails that stream on a run and
  flare during Nine-Tail Requiem.

## Music and ambience

- Every region loads its own live-synthesised score and soundscape — no input
  is needed. Hearthmere has lute and flute over birds and a brook; Furrows
  bounces to banjo, fiddle and tambourine over rustling wheat; Tideglass rolls
  with surf and gulls under glass bells; each of the twelve realms has a
  different scale, tempo, instrumentation and wildlife mix (see
  `docs/REGIONAL_WORLD.md` for the full table).
- Weather drives the soundscape: when rain or storms arrive the rain bed rises
  and birds/wildlife hush; wind gusts swell with the wind level. Thunder only
  rolls in realms that allow it.
- Entering a dungeon ducks the score and hushes the outdoor ambience; climbing
  back to the region restores both with a short fade.
- The music and ambience use the `Music` and `Ambience` audio buses when they
  exist (otherwise `Master`) and are skipped safely on headless/no-audio
  systems.

## Interaction

- **E** - Interact: speak with a townsperson, light the shrine, touch the old
  well, open a door, enter a waygate's travel chart or claim a realm's ritual
  boon

## Waygate travel

- **E** at a realm's rune arch opens the **Waygates of Elder Sigil** chart.
- **Click a realm card** - Fade out and travel to that realm's arrival point
  (the hero arrives facing the waygate).
- **Esc** or **x** - Close the travel chart without travelling. The chart
  blocks combat/world input and closes other overlays while open.
- Every realm's waygate works from the start; no realm is hard-locked.
- Each realm has one ritual boon: press **E** nearby to claim gold, XP and
  healing; it dims while resting and relights when its cooldown ends.

## UI

- **I** - Open / close the satchel and armory
- **J** - Open the journal
- **K** - Open the skill library
- **M** - Open the world map
- **Esc** - Close the current overlay or open the pause menu
