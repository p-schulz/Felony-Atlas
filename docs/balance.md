# The balance editor

```bash
node tools/balance.mjs
```

Then <http://127.0.0.1:8777>. It needs Node 18 or newer and nothing else. A game started from the project (the Godot editor, or `godot --path godot`) takes over what is changed within a second. Released games never look.

The story has an editor of its own on the same server: [story-editor.md](story-editor.md).

## What it does

- **All numbers that decide how the game plays**, over 600 of them, plus the numbers of the 70 missions. They are in `godot/balance/*.json` and `godot/story/story.json`; the scripts keep no second copy.
- **Click a number**: what it does, its unit, what is sensible, what it was, a slider. Up and down change it, with Shift ten times as fast. It is saved at once; Ctrl+Z takes it back.
- A blue field differs from the last commit. A red one is outside of what is sensible: allowed, not recommended.
- **Seen as easy, normal, hard** shows under each number what the presets make of it.
- **Worked out**: seconds to 50 km/h, seconds until a car burns, stars per deed, hours to every level, dollars a minute, minutes of work for everything on sale, the purse over the story. With the formulas of the game (`tools/balance/calc.mjs`, with where each one is from) and guesses about the player that stand above each chart and can be changed.
- **Missions**: what needs what, rewards, standing, distances, guards, times. It says so when one cannot be reached any more.
- **Changes and variants**: everything that differs from the last commit, with a way back for each. All of it can be kept under a name and tried again later (`tools/balance/variants`, can be committed).

## Measuring

The charts are calculations. To see what really happens: run the game from the project with developer mode on and play. Every 20 seconds it writes to `tools/balance/measured` (not in git) what earned and cost money, how long jobs took and how they ended, seconds per star, shots and hits, points for skills. The editor shows it on a page of its own and as dots over the calculations.

Not in multiplayer and not in the sandbox.

## A new value

1. A line in `godot/balance/<file>.json`. `38.0` is a number with a point in GDScript, `38` a whole one; the editor keeps it that way.
2. A line in `godot/balance/schema.json`: name, unit, least, most, one sentence. The editor builds its pages from it. The test `only=balance` complains about values without one.
3. In the script `static var X: Dictionary = Balance.of("file/group")`, `Balance.num("file/group/name")` for a single number. Tables change in place, single numbers are set again when the file changes.

What takes effect when is written beside each value: at once, for new vehicles and people, with the next job, or with the next start of a world (missions, prices of houses).

## Good to know

- The server listens on this computer only and refuses requests from other web pages. It can change those numbers, the story and its German, nothing else.
- In multiplayer both need the same values: the version sent at the start carries a checksum of them.
- The numbers in it are those of before. Moving them changed none; whether they are any good is a question for somebody who plays.
