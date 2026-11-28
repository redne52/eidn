// Yeni oyun kayıt şablonları (v3) — world.js'in startNewGame + chooseStarter çıktısı. Godot aynı biçimle başlar.
import { createGame } from '../../game/src/core/world.js';
import * as combat from '../../game/src/core/combat.js';
const out = {};
for (const id of combat.playableIds()) {
  const g = createGame(null, { seed: 1 }); g.startNewGame(); g.chooseStarter(id);
  const s = g.toSave(); delete s.savedAt; out[id] = s;
}
console.log(JSON.stringify(out, null, 1));
