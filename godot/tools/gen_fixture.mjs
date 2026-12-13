// combat.js'ten referans değerler üretir (Godot parite testi için). Kod değişmez, sadece okur.
import rules from '../../game/src/data/rules.json' with { type: 'json' };
import { setRules, makeCombatant, playableIds, critChance, blockChance, dodgeChance, baseDamage, unlockedChains } from '../../game/src/core/combat.js';
setRules(rules);
const out = [];
for (const id of playableIds()) for (const grade of ['C', 'B', 'A', 'S']) for (const level of [1, 5, 10, 13]) {
  const f = makeCombatant({ kind: 'creature', id, level, grade });
  out.push({ id, grade, level, stats: f.stats, maxHp: f.maxHp,
    crit: critChance(f), block: blockChance(f), dodgeVsSelf: dodgeChance(f, f), dmgVs10: baseDamage(f.stats.atk, 10),
    chains: unlockedChains(id, level, grade).map((c) => c.id) });
}
console.log(JSON.stringify(out, null, 1));
