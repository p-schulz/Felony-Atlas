// Writes docs/story.md, the readable script, from godot/story/story.json: node tools/story-doc.mjs
import { readFileSync, writeFileSync } from 'node:fs';
const at = f => new URL('../' + f, import.meta.url);
const s = JSON.parse(readFileSync(at('godot/story/story.json'), 'utf8'));
const who = k => s.characters[k].full?.split(',')[0] ?? s.characters[k].name;
const face = k => `<img src="../godot/assets/faces/${k}.png" width="72" align="middle" alt="">`;
const title = id => s.missions.find(m => m.id === id)?.title;
const lines = (l, q = '') => (l ?? []).map(([w, t]) => `${q}> **${who(w)}:** ${t}  `).join('\n');
const FLAG = { badge: 'took the deal with Brandt', clean: 'hung up on Brandt', brandt_done: '"Paid in Full" or "Internal Affairs"' };
const WHAT = { go: 'Go', steal: 'Steal', deliver: 'Deliver', wreck: 'Destroy', chase: 'Chase', take_out: 'Fight', survive: 'Hold out', lose_heat: 'Escape', hold: 'Break in', do: 'Do', choice: 'Decide', smash: 'Smash' };
const rep = r => Object.entries(r ?? {}).map(([f, n]) => `${s.factions[f].name} ${n > 0 ? '+' : ''}${n}`).join(', ');
const gate = m => [...Object.entries(m.min ?? {}).map(([f, n]) => `${s.factions[f].name} at ${n} or more`), ...Object.entries(m.max ?? {}).map(([f, n]) => `${s.factions[f].name} at ${n} or less`)].join(', ');
const KEY = { use: 'E', fire: 'the left mouse button', map: 'M', work: 'Caps Lock', arms: 'the middle mouse button', walk: 'W, A, S and D', run: 'Shift', jump: 'Space' };
const steps = (list, p = '') => list.map((q, i) => {
  const extra = [q.n && ['take_out', 'survive'].includes(q.type) && `${q.n} opponents`, q.secs && `${q.secs} s`, q.pace && 'against the clock', q.heat && `heat ${Math.floor(q.heat)}`, q.min && `heat ${Math.floor(q.min)}`, q.guards && `${q.guards} guards`].filter(Boolean).join(', ');
  let o = `${p}${i + 1}. **${WHAT[q.type]}:** ${q.label ?? q.text}${extra ? ` (${extra})` : ''}\n`;
  for (const l of [q.say, q.done]) if (l) o += '\n' + lines(l, p + '   ') + '\n\n';
  for (const c of q.options ?? []) o += `\n${p}   **"${c.text}"** (${rep(c.rep)})\n\n${lines(c.say, p + '   ')}\n\n${steps(c.steps, p + '   ')}\n${lines(c.outro, p + '   ')}\n`;
  return o;
}).join('');
let o = `# ${s.title}: the script\n\nWritten by \`tools/story-doc.mjs\` from \`godot/story/story.json\`, which the game plays. Edit the JSON, then run the tool again.\n\n${s.premise}\n\n`;
o += `Places are not fixed: \`{at}\` becomes a street or a distance from the booth in whatever city is loaded, \`{car}\` the colour and kind of the vehicle.\n\n## Standing\n\nEvery faction has an opinion of Mika, from -10 to 10. Missions change it, and so do odd jobs: courier runs for the Couriers, car deliveries for Kessler, checkpoint runs for the Ring, +1 when done, -1 when failed. A failed story mission costs nothing. Some missions only come with enough standing, or with little enough. When standing is all that is missing, the phone offers the odd job that helps.\n\n## Factions\n\n`;
for (const f of Object.values(s.factions)) o += `- **${f.name}.** ${f.about}\n`;
o += `\n## Characters\n\n- ${face('self')} **${s.player.name}** (the player). ${s.player.about}\n`;
for (const [k, c] of Object.entries(s.characters)) if (c.about && k !== 'mira') o += `- ${face(k)} **${c.full}**${c.faction ? ` (${s.factions[c.faction].name})` : ''}. ${c.about}\n`;
s.acts.forEach((a, i) => {
  o += `\n## Act ${i + 1}: ${a}\n`;
  for (const m of s.missions.filter(m => m.act === i + 1)) {
    const needs = m.needs.map(n => title(n) ? `"${title(n)}"` : FLAG[n] ?? n).join(', ');
    o += `\n### ${m.title}${m.map ? ' (lesson, only in the tutorial town)' : m.lesson ? ' (lesson)' : m.optional ? ' (optional)' : ''}\n\n${m.summary}\n\nFrom ${who(m.giver)}. ${needs ? `After: ${needs}. ` : ''}${gate(m) ? `Standing: ${gate(m)}. ` : ''}Pays $${m.reward}. ${rep(m.rep) || (m.lesson ? 'No standing' : 'Standing depends on the decision')}.${m.give ? ` Also: ${Object.keys(m.give).join(', ')}.` : ''}\n\n${lines(m.intro)}\n\n${steps(m.steps)}\n${m.outro ? 'Done:\n\n' + lines(m.outro) + '\n\n' : ''}Failed:\n\n${lines(m.gripe)}\n`;
  }
});
o += `\n## Endings\n\n- **Published.** The city gets its streets back; Mira's name is in print; Rosa's street is misspelled for good.\n- **Kept.** More money, colder voices on the phone. Mika is the new Surveyor.\n`;
writeFileSync(at('docs/story.md'), o.replace(/\{(\w+)\}/g, (a, k) => KEY[k] ?? a));
