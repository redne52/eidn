# Edin — Godot 4 geçişi (dal: godot4-migration)

Three.js sürümü (`game/`) **dokunulmadan** kalır ve kuralların referans uygulamasıdır. Godot projesi `godot/` altındadır (Godot 4.4.1 ile doğrulandı).

## 1. Mevcut kaynak envanteri (game/)
| Katman | Dosya | Satır | Görev | Godot karşılığı |
|---|---|---|---|---|
| Kural verisi | src/data/rules.json | 1830 | Bütün sayılar (8 yaratık: 4 ejderha + 4 eski; 27 bölüm) | `godot/data/rules.json` (birebir kopya) |
| Savaş | src/core/combat.js | 579 | Zincir kombo, Kan Ateşi puanı, bitirici, telgraf/karşı saldırı, durumlar, simülasyon | `scripts/core/rules.gd` — **stat/şans/hasar formülleri taşındı**; tur akışı (playTurn) sonraki aşama |
| Dünya | src/core/world.js | 938 | Bölgeler, öz, seviye, ölüm/kayıp, dükkân, kamp, kaynak | sonraki aşama |
| Ruh çekirdekleri | src/core/cores.js | 435 | Kil/Lacivert/Altın/Kader çekirdek, onlu çekiliş, mühür, depo | sonraki aşama |
| Kayıt | src/core/save.js, migrate.js | 132 | `edin.save.v1` anahtarı, sürüm 3, v1→v2→v3 idempotent geçiş | `scripts/core/save_store.gd` — aynı JSON biçimi, sürüm 3; migrate portu sonraki aşama |
| RNG | src/core/rng.js | 18 | Tohumlu RNG | savaş portuyla birlikte (parite için aynı algoritma şart) |
| Görsel | src/ui/* | ~3000 | Three.js sahne, model, efekt, ekran | Godot sahneleri ile yeniden yazılır |
| Modeller | assets/ejder_ates_{hi,lo}.glb | — | Ateş Ejderhası (1 mesh, iskeletli, animasyonsuz, ~3.2k köşe lo) | `assets/models/ejder_ates/ejder_ates.glb` (lo) |
| Test / araç | test/*.test.mjs, tools/*.mjs | — | 18+ test, denge simülasyonu | `tests/run_tests.gd` + parite fikstürü |

## 2. Geçiş mimarisi — kuralları koruma
- **Tek doğruluk kaynağı** `game/src/data/rules.json`. Godot kopyası `godot/tools/sync_rules.sh` ile eşitlenir; `game/test/godot_sync.test.mjs` kopya eskiyse `npm test`'i düşürür.
- **Parite testi:** `tools/gen_fixture.mjs` combat.js'i (değiştirmeden) çalıştırıp 4 ejderha × 4 derece × 4 seviye referans değeri üretir; Godot testi GDScript sonuçlarını bunlarla karşılaştırır. Her yeni taşınan fonksiyon (playTurn, öz formülü, çekirdek çekilişi) aynı yöntemle eklenecek → v2 savaş matematiği değişmeden taşınır.
- `scripts/core/` saf mantık (sahne/düğüm yok) — `game/src/core` kuralının karşılığı. `scripts/world/` görsel/oynanış.
- Kayıt biçimi JS ile aynı tutulur; böylece ileride tarayıcı kaydı Godot'ya aktarılabilir.

## 3. Model hattı (Ateş Ejderhası)
- Yol düzeni: `res://assets/models/<yaratık_id>/<yaratık_id>.glb`. `dragon_model.gd` modeli bulur, boyunu ölçekler, varsa ilk animasyonu oynatır; model yoksa kapsül gösterir.
- Yeni (ör. Tripo) model gelince: aynı adla üzerine koy → Godot otomatik içe aktarır. Animasyonlar (idle/walk/attack) GLB içinde gelirse otomatik oynar; adlandırma sonraki aşamada sabitlenecek.
- Mevcut GLB'de iskelet var ama animasyon yok → yürürken statik.

## 4. Tripo durumu
Bu oturumda Tripo MCP bağlayıcısı **yok** (claude.ai bağlayıcı dizininde bulunamadı). Ücretli üretim **başlatılmadı**, kredi harcanmadı. Bütçe sınırı: 2.000 kredi.

## Çalıştırma
```
godot --path godot                                  # oyun (WASD, tekerlek)
godot --headless --path godot -s res://tests/run_tests.gd   # testler
godot/tools/sync_rules.sh                           # rules.json değişince
```
