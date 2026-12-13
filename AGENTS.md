# Edin — çalışma kuralları (Codex, Claude ve diğer ajanlar için)

Önce README.md, sonra godot/MIGRATION.md, godot/assets/TRIPO-URETIM.md, game/CONTRACT*.md, game/NOTES-*.md dosyalarını oku.
Tasarım kararlarının kaynağı: "Edin Premium: Oyun Tasarım Planı" (kararlar 13 Aralık 2026'da onaylandı).

- Oyun motoru: **Godot 4.4** (`godot/`). Three.js sürümü (`game/`) yedek ve kural referansıdır; yeni özellik almaz, testleri geçmeye devam etmeli.
- Bütün oyun sayıları `game/src/data/rules.json`'da; koda sayı gömme. `data/rules.json` ve `godot/data/rules.json` kopyadır: değiştirince `godot/tools/sync_rules.sh` çalıştır ve `data/rules.json`'u da güncelle.
- `godot/scripts/core` ve `game/src/core` saf oyun mantığıdır: sahne/düğüm, DOM veya Three.js kullanma.
- v2 savaş matematiğini (`combat.js` / `combat.gd`) izinsiz değiştirme. Denge değişikliği simülasyonla (`game/tools`) kanıtlanmalı; Godot portu parite testleriyle (`godot/tests`) JS ile birebir kalmalı.
- Kayıt uyumu: eski kayıtlar açılmalı (`game/src/core/migrate.js`); Godot kaydı aynı JSON biçimindedir (`godot/tools/check_save.mjs`). İşlemler idempotent kalmalı.
- Harita yerleşimi veridir: `godot/data/kiyi_layout.json`. Onay çizimi `python3 godot/tools/render_map.py` ile bu dosyadan üretilir (`godot/docs/kiyi_harita.png`); sahne de aynı dosyadan kurulur.
- 3B modeller Tripo ile üretilir: `godot/assets/TRIPO-URETIM.md` (kredi harcamadan önce kullanıcıdan onay).
- Arayüz dili Türkçe. Telefon önceliklidir: yatay ekran, dokunmatik kontroller, orta seviye Android'de 30 FPS.
- Her değişiklikten sonra:
  - `cd game && npm install && npm test && npm run build`
  - `godot/tools/test.sh` (Godot 4.4.1 gerekir)
  Testler geçmeden birleştirme yapma. GitHub Actions "Godot APK" iş akışı aynı testleri çalıştırıp APK üretir.
- Ana dala (main) doğrudan itme; her iş için ayrı dal + pull request aç; açıklamaya ne değiştiğini ve test sonuçlarını yaz.
