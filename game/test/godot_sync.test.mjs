// Godot geçiş projesindeki rules.json kopyası tek kaynakla aynı olmalı (godot/tools/sync_rules.sh).
import { readFileSync, existsSync } from 'node:fs';
const src = new URL('../src/data/rules.json', import.meta.url);
const gd = new URL('../../godot/data/rules.json', import.meta.url);
if (!existsSync(gd)) { console.log('godot/ yok, atlandı.'); process.exit(0); }
if (readFileSync(src, 'utf8') !== readFileSync(gd, 'utf8')) {
  console.error('  ✗ godot/data/rules.json eski — godot/tools/sync_rules.sh çalıştır'); process.exit(1);
}
console.log('  ✓ godot/data/rules.json eşit\n\n1 test geçti.');
