# Tests

Headless Godot smoke suites for the project. Run them from the repository root
with the Godot 4 console executable:

```
godot --headless --path . --fixed-fps 60 res://tests/<suite>.tscn
```

| Suite | Scene | What it covers |
| --- | --- | --- |
| Boot | `boot_smoke_test.tscn` | New journey boot, weapon/school locks, level-up and save |
| Continue | `continue_smoke_test.tscn` | Continuing a saved run restores story, gear and world state |
| Skills | `skills_smoke_test.tscn` | All 54 skills/poses cast against dummies; five-slot library picker |
| Bestiary | `bestiary_smoke_test.tscn` | All 60 bestiary creatures across the 12 data profiles |
| Audio | `audio_smoke_test.tscn` | Procedural scores/ambience for the 10 active realms |
| Regional world | `regional_world_smoke_test.tscn` | 10 realms x 4 sub-locations, travel/unlock gates, EXP rules, quest box, Sigil awakening, summon/mirror caps, guardian grounding, forge, environment mechanics |

All suites exit with code 0 on success and print `... PASS/OK` or
`... FAILED` lines. `regional_world_smoke_test.tscn` takes roughly a minute
because it walks every realm/sub-location and travel timer.

Save data written by tests lives under Godot's `user://` directory and is
cleared by the suites when they finish.
