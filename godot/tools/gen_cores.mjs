// Ruh çekirdeği, kadro, bekçi ödülü, ölüm kaybı, eski yumurta ve kayıt geçişi için JS referansı → tests/fixture_cores.json
import { createGame } from '../../game/src/core/world.js';
import { createRng } from '../../game/src/core/rng.js';
import { migrateSave } from '../../game/src/core/migrate.js';
import * as combat from '../../game/src/core/combat.js';
const strip = (s) => { const c = JSON.parse(JSON.stringify(s)); delete c.savedAt; return c; };
const out = { ops: [], fights: [], migrate: [] };
const T = ['kil', 'lacivert', 'altin', 'kader'];
for (let seed = 1; seed <= 30; seed++) {   // işlem dizileri
  const g = createGame(null, { seed }); g.startNewGame(); g.chooseStarter(combat.playableIds()[seed % 4]);
  const r = createRng(seed * 77); g.creature.level = r.int(1, 13); g.creature.hp = 10; g.sekel = r.int(0, 3000); g.kaderMuhru = r.int(0, 2); g.pulls.pity = r.int(0, 79);
  for (const t of T) { g.cores.bag[t] = r.int(0, 4); g.cores.depot[t] = r.int(0, 25); }
  const start = strip(g.toSave()), steps = [];
  for (let i = 0; i < 26; i++) {
    const k = r.int(0, 7), op = r.chance(0.3) ? 'op' + r.int(0, 5) : null; let a, res;
    const pend = g.pendingPulls();
    if (k <= 2) { a = ['open', r.pick(T), r.chance(0.4) ? 10 : 1]; res = g.openCores(a[1], a[2], op); }
    else if (k === 3 && pend.length) { a = ['resolve', r.pick(pend).id, 'feed', null]; res = g.resolvePull(a[1], 'feed', {}, op); }
    else if (k === 4 && pend.length) { const o = g.roster.find((c) => c.uid !== g.activeUid); a = ['resolve', r.pick(pend).id, 'keep', o && r.chance(0.8) ? o.uid : null]; res = g.resolvePull(a[1], 'keep', a[3] ? { replaceUid: a[3] } : {}, op); }
    else if (k === 5) { a = ['active', r.pick(g.roster).uid]; res = g.setActive(a[1], op); }
    else if (k === 6) { a = [r.pick(['deposit', 'upgrade'])]; res = a[0] === 'deposit' ? g.depositCores(op) : g.upgradeCoreBag(op); }
    else { a = [r.pick(['seal', 'feedAll'])]; res = a[0] === 'seal' ? g.useKaderMuhru(op) : g.feedAllPending(null, op); }
    steps.push({ a, op, res: JSON.parse(JSON.stringify(res)) });
  }
  out.ops.push({ seed, start, steps, end: strip(g.toSave()) });
}
const ZG = { kiyi: 'lahmu', bozkir: 'anzu', derin: 'usumgallu' };
for (let n = 0; n < 90; n++) {   // bekçi, nadir canavar, ölüm, yumurta
  const zone = ['kiyi', 'bozkir', 'derin'][n % 3], r = createRng(n + 900);
  const g = createGame(null, { seed: n + 1, rng: null }); const live = { r: createRng(5) };
  g.startNewGame(); g.chooseStarter(combat.playableIds()[n % 4]); g.creature.level = r.int(4, 13); g.unlockedZones = ['kiyi', 'bozkir', 'derin'].slice(0, (n % 3) + 1); g.runsCompleted = r.int(0, 6); g.carriedOz = r.int(0, 900);
  for (const t of T) g.cores.bag[t] = r.int(0, n % 7 === 0 ? 5 : 3);
  if (n % 7 === 0) g.cores.bag.kil += Math.max(0, g.cores.bagCap - T.reduce((a, t) => a + g.cores.bag[t], 0));
  if (n % 4 === 1) { g.addEgg('ejder_su', 'C', 'x'); g.addEgg('ejder_tas', 'B', 'x'); g.eggs[0].heat = 99; }
  if (r.chance(0.4)) g.guardians[ZG[zone]] = { defeated: true, respawnAt: 0 };
  g.enterZone(zone);
  const kind = n % 5, m = kind < 3 ? g.monsters.find((x) => x.isGuardian) : (g.monsters.find((x) => x.rare) || g.monsters.find((x) => !x.isGuardian));
  m.alive = true; g.pos = { x: m.pos.x + 1, z: m.pos.z }; const before = strip(g.toSave()); const b = g.startFight(m.uid); if (!b) { console.error('savaş yok', n); continue; }
  b.over = true; b.winner = n % 5 === 2 || n % 5 === 4 ? 'enemy' : 'player'; if (b.winner === 'enemy') b.player.hp = 0;
  const rs = createRng(n + 5000); g.rng.next = rs.next; g.rng.chance = rs.chance; g.rng.int = rs.int; g.rng.pick = rs.pick;
  const battle = { winner: b.winner, playerHp: b.player.hp, belt: { ...b.belt } }; const res = g.finishFight(b);
  out.fights.push({ n, zoneId: zone, monster: { typeId: m.typeId, level: m.level, rare: !!m.rare, isGuardian: !!m.isGuardian, pos: { ...m.pos } }, before, battle, rngSeed: n + 5000, res: { oz: res.oz, sekel: res.sekel, drops: res.drops, cores: (res.cores || []).map((c) => ({ type: c.type, toBag: c.toBag })) }, after: strip(g.toSave()) });
}
const g = createGame(null, { seed: 3 }); g.startNewGame(); g.chooseStarter('ejder_su'); const v3 = strip(g.toSave());
for (let i = 0; i < 24; i++) {
  const r = createRng(i + 40), s = JSON.parse(JSON.stringify(v3)); s.savedAt = 1700000000000 + i * 977;
  for (const k of ['roster', 'activeUid', 'charSeq', 'cores', 'pulls', 'opLog', 'kaderMuhru', 'seed']) delete s[k];
  s.creature = { id: i % 2 ? r.pick(['ugallu', 'kulullu', 'girtablullu', 'kusarikku']) : 'ejder_tas', grade: r.pick(['C', 'B', 'A']), level: r.int(1, 13), oz: r.int(0, 200), hp: 50, woundedLeft: 0 };
  s.version = i % 2 ? 1 : 2; if (i % 4 === 1) delete s.version; if (i % 3 === 0) { delete s.food; delete s.buffs; }
  s.kaderPuani = r.int(0, 27); s.eggs = Array.from({ length: r.int(0, 3) }, (_, j) => ({ uid: 'e' + (j + 1), species: r.pick(['ugallu', 'ejder_su', 'kulullu']), grade: r.pick(['C', 'B']), heat: r.int(0, 2), hatched: r.chance(0.4) })); s.incubatingEggId = s.eggs[0] ? s.eggs[0].uid : null; s.eggSeq = 5;
  if (i === 20) s.creature.id = 'yok'; if (i === 21) s.version = 9;
  out.migrate.push({ in: s, out: migrateSave(s) });
}
console.log(JSON.stringify(out));
