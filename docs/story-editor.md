# The story editor

```bash
node tools/balance.mjs
```

Then <http://127.0.0.1:8777/story>. The same server as the [balance editor](balance.md), with a link from one to the other. A game run from the project has new texts and pages within a second.

## What is where

| Page | What one changes there |
|---|---|
| Missions | title, giver, needs, reward, standing; the call, every step with its fields, answers, the end, what is said when it goes wrong; new missions, copies |
| under each talk: Comic pages | the cutscene: how the talk is told as a comic |
| Prologue and acts | the prologue page by page, and the title page of each act |
| People | names, cards, where somebody is usually found; factions |
| Translations | all German texts, with filters for what is missing or does not fit |
| Problems | missions nobody can reach, missing German, missing pictures, lines that are on no page |

## Cutscenes

- By default the game lays out the pages by itself, from who speaks and where. A few knobs are above them: the place, torn or not, faces, what the last panel shows.
- **Lay out by hand** writes that layout down, and from there everything can be changed: which line is said in which panel, order, places, how much of a place one sees, who stands there, faces and moods, their size, extra thoughts, torn pages, lights out.
- Click a panel to choose it. Drag a face or the picture, the wheel makes it larger or smaller.
- **Play here** shows it panel by panel as the game would, without rain and lightning. **Show in the game** opens the real thing in the running game. **Automatic again** throws the handwork away.
- If a line of the talk is on no page, the game takes the automatic layout until it is. The editor says so. Nothing of the story gets lost.
- Upright screens cut pages to three panels each.

## Texts and German

- English and German stand side by side. The English text is the key of the translation, so rewording it takes the German along and marks it as belonging to the old text, until it is changed or "Still fits" is pressed.
- Texts nobody says any more lose their German too, unless a script uses them.
- `{at}`, `{car}`, `%s` and so on are filled in while playing. In German a vehicle is `{der}`, `{den}`, `{dem}`, `{ein}` or `{einen}`. The editor complains when they do not match.
- Texts in scripts can be translated here, not changed.
- "Only if": a mission or flag that has to be done, `!flag` that must not, `n>5` or `n<6` for how often Mika refused. Several with commas.

## Missions

- **Play it in the game** begins a mission in the running world. Everything it needs counts as done there from then on, so take a world you do not care about.
- Ids cannot be changed: saved worlds and some scripts know missions by them.
- The balance editor has the same missions as numbers, with the graph of what needs what.
- Not here: films (the setting "Story scenes: film" makes them from the same lines), the trailers and the intro flight. Their cameras are code.

## How it is built

- `godot/story/story.json` (what happens and what is said), `godot/story/comic.json` (how it is drawn), `godot/story/stage.json` (shapes of panels, where people stand), `godot/lang/de.json`.
- Saving keeps every line that did not change, character by character. If a file has changed on disk meanwhile, nothing is overwritten.
- `tools/balance/pages.mjs` is the layout of `scripts/ui/pages.gd` in JavaScript, compared once for all 161 sequences: the same. Whoever changes one changes the other.
- Pages by hand: `missions > id > laid > in | at0 | at1 … | out`, a list of `{ torn, panels: [{ in, far, figs: [{ who, x, y, k, flip }], mid: [x, y, width], dark, nar, line, thought }] }`. `line` counts from 0.
- `scripts/game/rehearsal.gd` is the game's side. Released games do not have it switched on.
- Tests: `only=pages,rehearsal,german`.
