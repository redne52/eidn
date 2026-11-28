// Gerçek world.js oyununda savaş öncesi/sonrası kayıtları üretir: Godot'nun savaş sonucu → kayıt işlemesini doğrulamak için.
import { createGame } from '../../game/src/core/world.js';
import * as combat from '../../game/src/core/combat.js';
const out = [];
const strip = (s) => { const c = JSON.parse(JSON.stringify(s)); delete c.savedAt; return c; };
for (let seed = 1; seed <= 40; seed++) {
  const g = createGame(null, { seed });
  g.startNewGame(); g.chooseStarter(combat.playableIds()[seed % 4]);
  if (seed % 5 === 0) g.setTestOz(true);
  for (let f = 0; f < 10; f++) {
    if (g.screen === 'dead') g.dismissDeath();
    if (g.screen !== 'world') g.enterZone('kiyi');
    const ms = g.monsters.filter((x) => x.alive && !x.isGuardian && !x.rare);
    if (!ms.length) break;
    const m = ms[(seed + f) % ms.length];
    g.pos = { x: m.pos.x + 1, z: m.pos.z }; g.tick(0.016, { x: 0, z: 0 });
    const before = strip(g.toSave());
    const b = g.startFight(m.uid); if (!b) continue;
    const mode = (seed * 3 + f) % 9;
    if (mode === 0) { b.over = true; b.winner = 'enemy'; b.player.hp = 0; }
    else if (mode === 1) { b.over = true; b.winner = 'fled'; }
    let k = 0; while (!b.over && k++ < 200) combat.playTurn(b, combat.smartPolicy(b));
    const battle = { winner: b.winner, playerHp: b.player.hp, belt: { ...b.belt }, tutorial: b.tutorial, playerMaxHp: b.player.maxHp, playerAtk: b.player.stats.atk };
    const res = g.finishFight(b);
    out.push({ seed, monster: { typeId: m.typeId, level: m.level, rare: !!m.rare, isGuardian: m.isGuardian, pos: { x: m.pos.x, z: m.pos.z } }, zoneId: 'kiyi', before, battle,
      result: { winner: res.winner, oz: res.oz, sekel: res.sekel, drops: res.drops, color: res.color, absorb: res.absorb && { kind: res.absorb.kind, oz: res.absorb.oz, dur: res.absorb.dur }, lost: res.lost ?? null },
      after: strip(g.toSave()) });
  }
}
console.log(JSON.stringify(out));
