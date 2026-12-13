// Godot'nun yazdığı kaydı Three.js sürümü açabiliyor mu? Kullanım: node check_save.mjs <kayit.json>
import { readFileSync } from 'node:fs';
import { createGame } from '../../game/src/core/world.js';
import { migrateSave } from '../../game/src/core/migrate.js';
const s = JSON.parse(readFileSync(process.argv[2], 'utf8'));
const m = migrateSave(s); if (!m) { console.error('migrateSave reddetti'); process.exit(1); }
const g = createGame(s, { seed: 1 });
const c = g.creature;
if (!c || c.level !== s.creature.level || c.oz !== s.creature.oz || g.carriedOz !== s.carriedOz || g.sekel !== s.sekel) {
  console.error('alanlar eşleşmedi', c, g.carriedOz, g.sekel); process.exit(1);
}
const again = g.toSave(); delete again.savedAt;
console.log(`  ✓ Godot kaydı Three.js'te açıldı: ${c.id} sv${c.level} öz ${c.oz} taşınan ${g.carriedOz} şekel ${g.sekel} galibiyet ${g.stats.wins}`);
