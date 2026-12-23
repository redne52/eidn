# EDİN — kaynak kod (README / BENİ OKU)

Mezopotamya temalı 3B yaratık RPG'si. Tek kişilik; mobil yatay ekran.

**Motor: Godot 4.4 (`godot/`).** 13 Aralık 2026'da "Edin Premium" planıyla Godot'ya geçildi. Aşağıdaki Three.js prototipi (`game/`) yedek ve kural referansı olarak kalır.

## Godot projesi (`godot/`)
- `scripts/core/` — saf mantık: `combat.gd` (v2 savaş, JS ile birebir), `fight_result.gd` (savaş sonucu → kayıt), `rules.gd`, `rng.gd`, `save_store.gd`
- `scripts/core/field_combat.gd` — saha savaşı (gerçek zamanlı): v2 fonksiyonlarıyla vuruş/zincir/nefes/karşı saldırı, ödül ve ölüm v2 ile aynı; `field_bot.gd` denge botu; `tools/field_sim.gd` simülasyon, rapor `docs/saha_denge.md`
- `scripts/world/field_controller.gd` — saha kontrolleri, hedef kilidi, vuruş hissi, arayüz; canavar davranışı `enemy.gd`
- `scripts/core/gear.gd` — ekipman ve ganimet (8 yuva, 6 kalite, setler, güçlendirme, parçalama, dayanıklılık); bonuslar v2 dövüşçüsüne eklenir; ekran `scripts/world/gear_ui.gd`, yerdeki ganimet ve demirci kapıda
- `scripts/world/` — oynanış ve görsel: oyuncu, kamera, canavar, savaş arayüzü, dokunmatik joystick (`touch_stick.gd`) ve eylem düğmesi (`touch_button.gd`)
- `scripts/core/cores.gd` — ruh çekirdekleri, kadro, bekçi ödülü, bölge açma (JS ile eşitlik testli); ekranı `scripts/world/gate_ui.gd`
- Üç bölge: Kıyı, Bozkır, Derin Edin (`data/*_layout.json`, görünüm `data/bolgeler.json`); ayrıntı `MIGRATION.md` §6
- `data/kiyi_layout.json` — Kıyı haritasının yerleşimi; `docs/kiyi_harita.png` bu dosyadan çizilir (`tools/render_map.py`)
- `assets/TRIPO-URETIM.md` — Tripo model üretim listesi ve kuralları
- `tests/` + `tools/test.sh` — parite testleri (400 savaş, 400 kayıt) ve sahne testi
- `tools/screenshot.gd` — ekransız sunucuda ekran görüntüsü (görsel kontrol)
- `export_presets.cfg` + `.github/workflows/godot-apk.yml` — Android APK (debug, arm64) ve Windows sürümü (tek Edin.exe, zip içinde). `android/debug.keystore` yalnız test imzası içindir (şifre: android); mağaza sürümü ayrı anahtarla imzalanacak.

## Three.js prototipi (`game/`)

## Önce bunları oku (dosya yolları zip'in köküne göredir)
1. `game/CONTRACT.md` — modüllerin görevleri ve API sözleşmesi
2. `game/CONTRACT-v2-savas.md` — güncel savaş sistemi (zincir kombo, Kan Ateşi puanı, bitirici, telgraf/karşı saldırı). Bölge seçimi KALDIRILDI.
3. `game/src/data/rules.json` — bütün sayılar (yaratıklar, canavarlar, bölgeler, formüller). Tek doğruluk kaynağı.
4. `game/NOTES-savas.md`, `game/NOTES-dunya.md` — programcı notları

## Klasörler
- `game/src/core/` — oyun mantığı, DOM yok: `combat.js` (savaş), `world.js` (harita, öz, yumurta, dükkân), `save.js` (kayıt), `rng.js`
- `game/src/ui/` — Three.js görsel katman: `models.js` (yaratık modelleri, `getModel(id, stage)`), `worldView.js`, `battleView.js`, `screens.js`, `env/` (harita dokuları, yapılar, efektler)
- `game/src/main.js` — her şeyi bağlar
- `game/test/` — testler; `game/tools/` — denge simülasyonları
- `docs/meshy_prompts.md` — Meshy / Hy 3D model üretim talimatları
- `sim/` — ilk denge simülasyonu (Python)

## Çalıştırma
```
cd game
npm install
npm test
npm run build   # → game/dist/index.html (tek dosya oyun)
```

## Kurallar
- Sayıları koda gömme; `rules.json`'dan oku.
- `src/core` içinde DOM kullanma.
- Değişiklikten sonra `npm test` geçmeli.
