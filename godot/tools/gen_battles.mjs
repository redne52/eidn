// combat.js'i (DEĞİŞTİRMEDEN) çalıştırıp Godot portu için olay-olay referans savaşlar üretir.
import rules from '../../game/src/data/rules.json' with { type: 'json' };
import * as C from '../../game/src/core/combat.js';
import { createRng } from '../../game/src/core/rng.js';
C.setRules(rules);
const ids = C.playableIds(), grades = ['C', 'B', 'A', 'S'];
const enemies = [];
for (const z of rules.zones) {
  for (const m of z.monsters) enemies.push({ kind: 'monster', id: m.id, lv: m.levels });
  enemies.push({ kind: 'guardian', id: z.guardian.id, lv: [z.guardian.level, z.guardian.level] });
}
const items = ['can_iksiri', 'bandaj', 'panzehir', 'donus_tableti'];
const out = [];
const N = +(process.argv[2] || 400);
for (let i = 0; i < N; i++) {
  const pr = createRng(1000 + i);
  const id = pr.pick(ids), grade = pr.pick(grades), level = pr.int(1, 13);
  let enemyOpts;
  if (i % 10 === 9) enemyOpts = { kind: 'creature', id: pr.pick(ids), level: pr.int(1, 13), grade: pr.pick(grades) };
  else { const e = pr.pick(enemies); enemyOpts = { kind: e.kind, id: e.id, level: pr.int(e.lv[0], e.lv[1] + 2) }; }
  const playerOpts = { kind: 'creature', id, level, grade };
  if (i % 7 === 3) playerOpts.hp = pr.int(5, 60);
  if (i % 11 === 5) playerOpts.mods = { atk: 1.1 };
  const belt = { can_iksiri: pr.int(0, 2), bandaj: pr.int(0, 3), panzehir: pr.int(0, 2) };
  const tutorial = i % 13 === 0, seed = 5000 + i * 7;
  const b = C.startBattle(C.makeCombatant(playerOpts), C.makeCombatant(enemyOpts), { rng: createRng(seed), tutorial, belt });
  const turns = [];
  while (!b.over && b.turn < 120) {
    const r = pr.next(); let choice;
    if (r < 0.6) choice = {};                                  // otomatik (autoChoice)
    else if (r < 0.7) choice = { action: 'quick' };
    else if (r < 0.8) choice = { action: 'heavy' };
    else if (r < 0.87) choice = { action: 'guard' };
    else if (r < 0.93) choice = { action: 'finisher' };
    else if (r < 0.98) choice = { action: 'item', itemId: pr.pick(items) };
    else choice = { action: 'flee' };
    const events = C.playTurn(b, choice);
    turns.push({ choice, events, php: b.player.hp, ehp: b.enemy.hp, pp: b.player.points, ep: b.enemy.points,
      intent: b.enemy.intent, telegraph: b.enemy.telegraph, hints: C.comboHints(b) });
  }
  out.push({ seed, tutorial, belt, playerOpts, enemyOpts, player0: C.makeCombatant(playerOpts), enemy0: C.makeCombatant(enemyOpts), turns, winner: b.winner, beltAfter: b.belt });
}
console.log(JSON.stringify(out));
