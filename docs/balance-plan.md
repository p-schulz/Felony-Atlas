# Balance editor: the plan

An external editor for every number that decides how the game plays, with changes visible in the running game.
All six stages are built; how to use it: [balance.md](balance.md).

## What is there today

| Where | What | Outside of Godot's own files? |
|---|---|---|
| `godot/story/story.json` | 70 missions: rewards, standing, order, steps, radii, times | yes |
| `scripts/game`, `scripts/player` | 498 constants, by estimate 150 of them balance: vehicles, weapons, police, prices, skills, upgrades, rivals, medals | no, GDScript |
| the middle of functions | bare numbers: $300 for a vest, $200 for paint, $250 for a defended business | no, and without a name |
| `settings.gd` | limits of the difficulty; the presets are in `start_menu.gd` | no |
| `godot/core` | traffic simulation | no, C++; stays there |

An editor for what is in data files today would be an editor for missions. So the numbers move first.

## Decisions

1. **One source.** Values move to `godot/balance/*.json`. Code keeps no second copy that could disagree.
2. **The scripts keep their names.** `const HP := {...}` becomes `static var HP: Dictionary = Balance.of("vehicles", "hp")`. Everything that reads `HP[...]` stays as it is.
3. **A description beside every value**: unit, sensible limits, one sentence, in `godot/balance/schema.json`. The editor builds its pages from it: a new value needs no editor code.
4. **The editor is a web page with a small local server**: `node tools/balance.mjs`, no packages. A page alone cannot write files in every browser. The server listens on this computer only and writes nothing but the balance files and `story.json`.
5. **Saving changes only the numbers touched.** Order, layout and line breaks stay, so a commit shows what was tuned and nothing else.
6. **Live.** The game started from the project looks at the files once a second and takes over what changed, without a restart. Released games never look.
7. **Texts stay out at first.** Every English line needs its German one; the mission editor in the game writes missions. *Changed: the story has an editor of its own now, [story-editor.md](story-editor.md).*

## The files

| File | Holds |
|---|---|
| `vehicles.json` | speed, power, grip, health, dents, fuel, upgrades |
| `weapons.json` | damage, range, spread, rate, rounds, prices, parts |
| `police.json` | crimes and what they weigh, heat, witnesses, cameras, fines |
| `player.json` | running, swimming, health, falls, skills and their steps |
| `money.json` | shops, businesses, goods, heists, hold-ups, crew, districts, taxis |
| `work.json` | phone jobs, duty, patrol, endless missions, races, daily tasks, city challenges |
| `people.json` | gangs, turf wars, rivals |
| `difficulty.json` | limits and presets |

## The editor

- **Tables**, side by side: all vehicles, all weapons, all prices. Search over everything. Limits warn, they do not forbid.
- **What has changed** against the last commit, with a way back per value, and undo.
- **Missions**: the 70 as a graph and as a table: act, reward, standing given and needed, steps, times. Warns of missions nobody can reach.
- **Worked out from the values**, redrawn while a number is dragged:
  - weapons: shots and seconds to bring someone down, money per hit
  - vehicles: top speed, seconds to 50 km/h, hits until it burns, with each stage of upgrades
  - skills: hours to each level
  - money: income a minute by kind of work, how long one works for each thing on sale, money over the course of the story
  - police: which crimes in which order make how many stars
- **Difficulty**: every page can be seen as easy, normal or hard.
- **Variants**: sets of changes with a name, to try one against another in the running game.
- **Measured against worked out**, last: in developer mode the game writes down what earned, cost and killed; the editor lays it over the curves. It stays on this computer.

## Stages

1. **Proof**: `Balance`, `vehicles.json`, skills and upgrades; server, table, live reload. One number goes from the browser to the wheels.
2. **Move the rest**, file by file, the bare numbers in functions included. A test compares every value with the one before: moving must not change how the game plays.
3. **Editor**: all pages, changes, undo, variants, difficulty.
4. **Missions**: graph, table, warnings.
5. **Worked out**: the charts.
6. **Measured**: the record of real play.

After stage 3 it is useful for daily work. Stages 4 to 6 each stand alone.

## Risks

- A constant can be used where a variable cannot (defaults of other constants, `match`). Found by the parser, not by players.
- What the game copies at the start (a vehicle's health when it is made) changes only for new vehicles. The editor says so per value.
- Players in a shared session need the same values: a checksum joins the greeting.
- Saved worlds hold results, not values, so tuning reaches old worlds as well.
- Exports must ship `balance/*.json`: four lines in `export_presets.cfg`, or the released game starts without numbers. The build checks for them.
- What is worked out assumes a player who hits and drives as calculated. Nobody does. Hence stage 6.
