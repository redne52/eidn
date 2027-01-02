# Edin — Godot 4 geçişi (dal: godot4-migration)

Three.js sürümü (`game/`) **dokunulmadan** kalır ve kuralların referans uygulamasıdır. Godot projesi `godot/` altındadır (Godot 4.4.1 ile doğrulandı).

## 1. Mevcut kaynak envanteri (game/)
| Katman | Dosya | Satır | Görev | Godot karşılığı |
|---|---|---|---|---|
| Kural verisi | src/data/rules.json | 1830 | Bütün sayılar (8 yaratık: 4 ejderha + 4 eski; 27 bölüm) | `godot/data/rules.json` (birebir kopya) |
| Savaş | src/core/combat.js | 579 | Zincir kombo, Kan Ateşi puanı, bitirici, telgraf/karşı saldırı, durumlar, simülasyon | `scripts/core/combat.gd` — **tamamı taşındı**, olay olay parite testli |
| Dünya | src/core/world.js | 938 | Bölgeler, öz, seviye, ölüm/kayıp, dükkân, kamp, kaynak | `scripts/core/fight_result.gd` — startFight/finishFight/applyDeath/arriveAtGate taşındı; dükkân, kamp, kaynak, bekçi sonraki aşama |
| Ruh çekirdekleri | src/core/cores.js | 435 | Kil/Lacivert/Altın/Kader çekirdek, onlu çekiliş, mühür, depo | sonraki aşama |
| Kayıt | src/core/save.js, migrate.js | 132 | `edin.save.v1` anahtarı, sürüm 3, v1→v2→v3 idempotent geçiş | `scripts/core/save_store.gd` — aynı JSON biçimi, sürüm 3; migrate portu sonraki aşama |
| RNG | src/core/rng.js | 18 | Tohumlu RNG | `scripts/core/rng.gd` — mulberry32, bit düzeyinde aynı |
| Görsel | src/ui/* | ~3000 | Three.js sahne, model, efekt, ekran | Godot sahneleri ile yeniden yazılır |
| Modeller | assets/ejder_ates_{hi,lo}.glb | — | Ateş Ejderhası (1 mesh, iskeletli, animasyonsuz, ~3.2k köşe lo) | `assets/models/ejder_ates/ejder_ates.glb` (lo) |
| Test / araç | test/*.test.mjs, tools/*.mjs | — | 18+ test, denge simülasyonu | `tests/run_tests.gd` + parite fikstürü |

## 2. Geçiş mimarisi — kuralları koruma
- **Tek doğruluk kaynağı** `game/src/data/rules.json`. Godot kopyası `godot/tools/sync_rules.sh` ile eşitlenir; `game/test/godot_sync.test.mjs` kopya eskiyse `npm test`'i düşürür.
- **Parite testi:** `tools/gen_fixture.mjs` combat.js'i (değiştirmeden) çalıştırıp 4 ejderha × 4 derece × 4 seviye referans değeri üretir; Godot testi GDScript sonuçlarını bunlarla karşılaştırır. Her yeni taşınan fonksiyon (playTurn, öz formülü, çekirdek çekilişi) aynı yöntemle eklenecek → v2 savaş matematiği değişmeden taşınır.
- `scripts/core/` saf mantık (sahne/düğüm yok) — `game/src/core` kuralının karşılığı. `scripts/world/` görsel/oynanış.
- Kayıt biçimi JS ile aynı tutulur; böylece ileride tarayıcı kaydı Godot'ya aktarılabilir.

## 2b. Savaş dilimi (v2 motoru Godot'da)
- `combat.gd`: `make_combatant`, `start_battle`, `play_turn`, `auto_choice`, `combo_hints`, `can_use` — JS ile aynı adlar (snake_case), aynı olay sözlükleri.
- Parite: `tools/gen_battles.mjs` 400 rastgele savaş üretir (4 ejderha × derece × seviye 1–13, bütün canavarlar ve bekçiler, ayna yaratık, öğretici, eşya, kaçış, zorla bitirici). Godot her turun olaylarını, can/puan/niyet/telgraf/zincir ipuçlarını JS ile karşılaştırır. Bir kez 3000 savaşla da doğrulandı.
- `fight_result.gd`: savaş sonucu → v3 kayıt. Öz = (10+5×sv)×renk×bölge×test; şekel; eşya düşmesi; kemer eşitleme; güçlendirme sayacı; kaçışta 4 birim itme; ölümde korumalı sefer, öz kaybı, yaralı süresi, kapıya dönüş (öz yatırma + seviye atlama + can dolumu). İdempotent. `tools/gen_results.mjs` gerçek world.js oyunundan 400 önce/sonra kaydı üretir; Godot bunları alan alan eşler.
- **O aşamada taşınmayanlar, sonradan taşındı (bkz. §6)** (sonuçta `unsupported` olarak işaretlenir, sahnede tetiklenmez): bekçi ödülü (bölge açma/tablet), nadir canavar ve bekçi çekirdek düşmesi, çekirdek ölüm kaybı, eski yumurta çatlaması, yaralı sürenin oynanışa etkisi.
- Sahne: Kıyı (60×60), 2 Basmu + 1 Yabani Kulullu. Yaklaş → E ile savaş, 1–7 tuşları/düğmeler veya Boşluk (otomatik). Zaferde ruh yutma efekti (süre `absorbFx.durations`), canavar 45 sn sonra doğar. Kapıda G ile taşınan öz yatırılır, seviye atlanır. Kayıt `user://edin_save.json` (JS ile aynı biçim; `tools/check_save.mjs` Three.js'te açılabildiğini doğrular).

## 3. Model hattı (Ateş Ejderhası)
- Yol düzeni: `res://assets/models/<yaratık_id>/<yaratık_id>.glb`. `dragon_model.gd` modeli bulur, boyunu ölçekler, varsa ilk animasyonu oynatır; model yoksa kapsül gösterir.
- Yeni (ör. Tripo) model gelince: aynı adla üzerine koy → Godot otomatik içe aktarır. Animasyonlar (idle/walk/attack) GLB içinde gelirse otomatik oynar; adlandırma sonraki aşamada sabitlenecek.
- Mevcut GLB'de iskelet var ama animasyon yok → yürürken statik.

## 4. Tripo durumu
Bu oturumda Tripo MCP bağlayıcısı **yok** (claude.ai bağlayıcı dizininde bulunamadı). Ücretli üretim **başlatılmadı**, kredi harcanmadı. Bütçe sınırı: 2.000 kredi.

## Çalıştırma
```
godot --path godot                                  # oyun (WASD, tekerlek)
godot/tools/test.sh                                 # bütün Godot testleri + kayıt uyumu
godot/tools/sync_rules.sh                           # rules.json değişince
```

## 5. Premium Kıyı dilimi (dal: premium-gorsel)
- **Dünya:** 240×240 m Kıyı, `data/kiyi_layout.json`'dan kurulur. `tools/art/bake_kiyi.py` yükseklik, doku karışımı, yürünebilirlik, bitki ve yapı yerlerini `data/kiyi/` ve `assets/kiyi/` içine pişirir. Yerleşim değişirse yeniden çalıştır; test özet (sha256) uyuşmazlığını yakalar.
- **Sanat araçları:** `tools/art/*.py` (Python + numpy/scipy/pillow/soundfile/bpy). Doku, yapı, arayüz ve sesler bunlarla üretildi; dışarıdan yalnız OFL lisanslı iki yazı tipi alındı (`assets/fonts`, lisanslar yanında).
- **Çizim:** her yerde Mobile (Vulkan) çizici. `atmosphere.gd` üç kalite düzeyi ve FPS'e göre otomatik ayar yapar.
- **Oynanış kodu:** `core/camp.gd` (toplama, yemek, pişirme, dükkân, sandık, görev; saf) + `world/explore.gd` (sahne ve arayüz). Metinler `data/kesif.json`, sayılar `rules.json` → `field.world`. Savaş matematiği ve öz/düşme kuralları değişmedi.
- **Kayıt:** `save.kesif = {yer, tablet, sandik, anahtar, yatirdi, gorev}` eklendi; eski kayıtta yoksa boş kurulur, Three.js sürümü kaydı yine açar.
- **Testler:** `tools/test.sh` kural ve sahne bölümlerini aynı anda çalıştırır. Görüntü: `tools/shots.gd`, `tools/scenario_shot.gd`.

## 6. Bütün oyun (dal: tam-oyun)
- **Bölgeler:** Kıyı (Sv 1–4), Bozkır (5–9), Derin Edin (10–13). Her biri 240×240 m; yerleşim `data/<bölge>_layout.json`, pişirme `tools/art/bake_*.py`, bölgeye özgü renk/ışık `data/bolgeler.json`. Bölge değişimi sahneyi yeniden yükler.
- **Kurallar:** `core/cores.gd` (ruh çekirdeği, kadro, bekçi ödülü, bölge açma, ölüm kaybı) ve kayıt geçişi JS ile eşitlik testli. Savaş matematiği, öz ve düşme kuralları değişmedi.
- **Bekçiler ve ara patronlar:** Laḫmu, Anzû, Ušumgallu; Başmu Ana, Uridimmu Reisi, Mušḫuššu Kraliçe. Saldırı alanları `rules.json` → `field.patterns` (çizgi, koni, daire, hedef, halka); hasar v2 hamlesinin hasarıdır.
- **Modeller:** `tools/art/make_creatures.py` ve `make_variants.py` ile Blender'da kodla üretildi (Tripo kredisi harcanmadı). Hareketler `world/*_rig.gd`; biçim ve renkler `data/models.json`.
- **Ekranlar:** Ruh Kapısı (`gate_ui.gd`: çekirdek, kadro, seyahat, Edin Defteri), ekipman (`gear_ui.gd`), ejderha seçimi, final ve özet.
- **Testler:** `tools/test.sh` artık kural, sahne ve bolge bölümlerini aynı anda çalıştırır. `tools/paket_dene.sh` çıkan paketi üç bölgede açar (derlemede de çalışır). `tools/campaign_sim.gd` oyunu baştan sona oynayan bottur (ilerleme hızını ölçer).

## Aşama 1 (0.4): savaş okunurluğu ve kaçınmanın değeri
- `field.guardian` / `field.miniboss`: `telegraphAtkMult` (uyarılı vuruş) ve `finisherAtkMult` (bitirici) patronun saldırı özelliğini yalnız o vuruş süresince çarpar; v2 formülü ve normal canavarlar aynıdır. `mercyAfterLosses` / `mercyStep`: aynı patrona art arda yenilince çarpan 1'e doğru iner (sayaç `kesif.yenilgi`).
- Kanıt: `tools/campaign_sim.gd` (kaçınma %0: ~157 dk, 21–32 yenilgi; %60: ~129 dk, 0–4 yenilgi) ve `tests/test_field.gd` bölüm 9.
- `shaders/kontur.gdshader` + `bolgeler.json` `kontur` / `kontur_hedef`: bölgeye göre siluet çizgisi. Zincir ipucu: `EdinField.chain_hint()`.

## Aşama 2 (0.5): Sıradan ve Mistik eşyalar
- `rules.json` → `gear.powers`: 12 güç. `boss` alanı olanlar o patronun Mistik eşyasıdır, `slots` olanlar Efsanevi eşyalarda rastgele gelir. Mantık `core/powers.gd` (saf; rastgele sayı kullanmaz). Güç yoksa savaş eskisiyle aynıdır; `combat.gd` / `combat.js` değişmedi.
- Aynı anda en çok `gear.maxPowers` güç çalışır. Mistik düşme: `gear.mythic` (her boş yenişte artar, `guarantee`. yenişte kesin; sayaç `save.gear.mistik`).
- Güçlü eşyanın seviyesi `gear.raise` bedeliyle (şekel + bronz) ejderhanın seviyesine kadar yükselir; bronz sıradan eşyaları parçalayarak gelir.
- Eşya alanı `guc`. Eski kayıtlardaki Efsanevi eşyalara açılışta güç verilir (`EdinGear.upgrade_saved`, idempotent).
- Düzeltme: eşyanın verdiği can artık savaşa giriyor (dövüşçü çıplak canla kurulup kırpılıyordu). Bu yüzden patronların `telegraphAtkMult` / `finisherAtkMult` / `mercyStep` sayıları yeniden ayarlandı.
- Kanıt: `tests/test_gear.gd` → `powers()` (güç çiftleri patron savaşını Sıradan takıma göre en az %35 kısaltır) ve `tools/campaign_sim.gd`.

## Aşama 3 (0.6): Yedi Kat ve Me Levhaları
- **Yedi Kat** (`rules.json` → `inis`): Laḫmu yenilince Ruh Kapısı'nda açılan sonsuz iniş. Saf kurallar `core/descent.gd`; kat planı tohumdan üretilir (dalga, dayan, elit, 7'nin katlarında patron) ve altı kuraldan birini alabilir. Kapıda üç karttan biri seçilir: bir kut alınır, bir şey bırakılır. Bırakılan güç, levha ve iksirler kayıttan silinmez, iniş bitene kadar uyur.
- **Me Levhaları** (`rules.json` → `me`, `core/me.gd`): 13. seviyeden sonra kapıya yatırılan öz levhalara akar. 12 levha, 5 seviye; takma yuvaları iniş rekoruyla açılır.
- **Etkiler** `core/etki.gd`'de tek sözlükte toplanır; `powers.gd` ve `field_combat.gd` okur. Levha ve iniş yoksa savaş eskisiyle aynıdır; `combat.gd` / `combat.js` değişmedi.
- **Sahne:** `world/inis.gd`; harita `tools/art/bake_kat.py` (tek haritada beş arena), yedi renk `bolgeler.json` → `kat.katlar`. Katlar arasında sahne yeniden yüklenmez.
- **Kayıt:** `save.inis = {rekor, giris, basamak, run}` ve `save.me = {oz, sahip, takili}`; eski kayıtta yoksa boş kurulur. İniş sürerken `location` "gate" kalır, Three.js sürümü kaydı yine açar. Kat ortasında kapanan oyun o katı baştan başlatır.
- Kanıt: `tools/inis_sim.gd` ve `tests/test_descent.gd` (`run_tests.gd -- inis` sahne bölümü).

## Aşama 4 (0.7): Kan Davası ve Kâtibin Listesi
- **Kan Davası** (`rules.json` → `kan`, `core/feud.gd`): sahada seni yenen sıradan canavar ad alır, kaybettiğin özü taşır, seni her yenişinde kademe atlar (en çok 4). Bölge başına bir dava. `EdinField.tier` = "kan": uyarılı ağır vuruşu ve öfkesi vardır. Yeri haritada bellidir; gözden uzakken yer değiştirir. Kayıt `save.kan`.
- **Kâtibin Listesi** (`rules.json` → `liste`, `core/scribe.gd`): yerel takvime göre günde üç av, haftada bir güçlenmiş patron (öfkeli, sürü başı, yankılı). Ödül av bittiği an yazılır; günün sandığı Ruh Kapısı'nda açılır ve silinmez. Gün numarasını sahne verir (`main.day_number`; testlerde sabit). Kayıt `save.liste`.
- **Olaylar:** sahne `main.scribe(tur, hedef)` ile bildirir (av, kacin, zincir, nefes, topla, kat, patron).
- Düzeltme: hedefteki canavar savaştan çıkınca dövüşülen en yakın canavar hedef olur.
- `combat.gd` / `combat.js`, öz kaybı ve düşme kuralları değişmedi. Kanıt: `tools/kan_sim.gd`, `tests/test_feud.gd`.

## Aşama 5 (0.8): Tufan ve Çağlar, Kapı Şehri
- **Çağlar** (`rules.json` → `cag`, `core/age.gd`): Ušumgallu yenilince Son Kapı tufanı başlatır. Ejderha, eşya, levhalar, çekirdekler ve şehir kalır; patronlar uyanır, sandıklar dolar. Dört çağ sırayla döner: Kuraklık (nehir çekilir, batık mezar açılır), Kan Ayı (kalabalık sürüler), Fırtına (yıldırım dostu düşmanı vurur), Karanlık. Üç bekçinin mührü (`save.cag.muhur`) sonraki çağı açar. Güç `guc.enCokCag`'dan sonra artmaz. Yedi Kat çağdan etkilenmez.
- **Bekçilerin çağ saldırıları:** `field.patterns` içinde `cag` alanı (kaçıncı çağdan sonra), yeni biçim `kollar` (gövdeden yayılan şeritler) ve `devam` (ardından gelen ikinci saldırı). Çağ 0'da hiçbiri seçilmez.
- **Görünüş:** `data/caglar.json` + `world/cag_view.gd` bölgenin kendi ışığını çağın rengine çeker. Kuru yatağın yürüme ızgarası `data/<bölge>/kurak.bin` (`tools/art/bake_*.py` yazar). Yıldırım `world/yildirim.gd` Yedi Kat ile ortaktır.
- **Kapı Şehri** (`rules.json` → `sehir`, `core/city.gd`, `world/sehir.gd`): Laḫmu'dan sonra kapı avlusunun dört harabesi üçer seviye kurulur; 2. ve 3. seviye 1. ve 2. çağı ister. Kalıcı hasar ve can `core/etki.gd` üzerinden girer. Modeller `tools/art/make_sehir.py`.
- **Kayıt:** `save.cag = {n, muhur}` ve `save.sehir = {yapi, hasat, takas}`; eski kayıtta yoksa çağ 0 ve boş şehirdir, savaş eskisiyle aynıdır. `combat.gd` / `combat.js` değişmedi.
- Kanıt: `tools/cag_sim.gd`, `tests/test_age.gd` (`run_tests.gd -- cag` sahne bölümü).

## Cepler (0.9)
- Savaşta ekranda dört cep durur (`world/cepler.gd`): içindeki eşya, kalan adet, ortak bekleme süresi. Dokununca (klavyede 1–4) o cep kullanılır; `H` eskisi gibi uygun olanı seçer. Zehir, yanık, kanama ya da düşük canda uygun cep parlar. Can doluyken eşya harcanmaz.
- Cepler Ruh Kapısı, tezgâh ya da Çanta ekranından düzenlenir; değişiklik yalnız güvenli avluda yapılır (`world.js` `setPocket` kuralı). Seçim `save.cep = [id | ""]` alanında durur, `""` kendiliğinden dolar; eski kayıtta boş kurulur.
- Düzeltme: dördüncü cep hiç dolmuyordu ve canavardan düşen iksir alışveriş yapılana kadar cebe girmiyordu. `EdinCamp.fill_belt` artık kapıya her gelişte çalışır.
- Denge: eşya gücü, `pocketStack` ve bekleme süresi aynı. Bot ölçümünde (`fight_boss`, patron başına 24 savaş) 4 can iksiri, önceki ölçümlerin 3 iksirine göre beş patronda kazanma oranını değiştirmez; Ušumgallu'da %79'dan %88'e çıkarır (kaçınma %60).

## Canavar huyları (0.10)
- `rules.json` → `field.huy`, `world/huy.gd`, `world/huy_fx.gd`: dört sıradan canavarın kendine özgü hareketi. Kusarikku uzaktan koşarak saldırır, taşa çarparsa sersemler; Ugallu çevrede döner, arkaya geçince atılır; Kulullu uzaktan su fırlatır, yaklaşınca açılır; Girtablullu'nun zehri yerde göl olup kalır. Ağır vuruş dönmeyi ve geri çekilmeyi keser.
- Huy yalnız konum ve zamanlamadır; hamle ve hasar yine v2'dir (`combat.gd` / `combat.js` değişmedi). Patronlarda huy yoktur.
- Bozkır'daki üç boğa sürüsünün çevresine beşer dikili taş kondu (`bozkir_layout.json` → `taslar`).
- Kovalayan canavar bir taşa takılırsa çevresinden dolanır.
- Kanıt: `tools/huy_sim.gd` gerçek sahnede aynı botu huylu ve huysuz dövüştürür (tür başına 14 savaş, kaçınma %50): savaş süresi −0,2 ile +2,5 sn, can kaybı −5 ile +4 puan değişir. `tests/test_huy.gd`.

## İlk savaş rehberi (0.10)
- `world/rehber.gd`: gereken düğmeyi gerektiği an parlatır ve tek satır yazar (yürü, Saldır, Kaçın, Ağır, Nefes, cep). Yapılan ders bir daha çıkmaz (`save.flags.rehber`). Üç ve daha çok galibiyeti olan eski kayda kendiliğinden çıkmaz; Duraklat ekranından yeniden açılır.
- Oyuncu Kaçın'ı öğrenene kadar, içinde durduğu ilk üç kırmızı alanda son 0,65 saniye dörtte bir hızda akar. Savaş kuralları değişmedi.
- Duraklat ekranındaki ayarlar iki sütun oldu (ekrana sığmıyordu).

## Kayıt yedeği (0.10)
- `core/yedek.gd`: bütün kayıt tek satırlık yazıya sıkışır (`EDIN1.<base64(gzip(JSON))>.<denetim>`), yazıdan geri açılır. Bozuk, eksik ya da daha yeni sürümün yedeği kayda dokunmadan reddedilir; eski sürüm `migrate.gd` ile yükseltilir. Denetim hileyi değil, eksik kopyayı yakalar.
- `world/yedek_ui.gd`: açılış ve Duraklat ekranından kopyala / dosyaya kaydet / yazıdan ya da dosyadan yükle. Geri yüklemeden önce onay sorulur, şimdiki kayıt `edin_save_yedek.json` olur ve "Önceki kaydıma dön" ile açılır.
- Android'de dosya İndirilenler'e yazılır. Godot 4.4.1'in dosya seçicisi yalnız dosya yolu verir; oyunun kendi yazmadığı dosyayı Android 11+ açtırmayabilir. Bu yüzden dosyada da aynı yazı durur ve kopyalanarak yüklenebilir.
- APK: Android'in kendi yedeği açıldı (`user_data_backup/allow`), oyun silinirken "verileri koru" sorulur (`retain_data_on_uninstall`).
- `SaveStore.save` önce yan dosyaya yazar, sonra yerine geçirir: yazarken kapanan oyun kaydı bozmaz.

## Kan Kardeşi: iki kişilik Yedi Kat (0.11)
- **Kurallar** (`rules.json` → `birlik`; `core/field_combat.gd` sonu, `core/descent.gd` `begin(…, ek)`): canavarın canı ×1,7; canı biten düşer, arkadaşı yanında 3 sn durunca %35 canla kalkar; ikisi de düşerse iniş biter. Arkadaşın iki hızlı vuruşunu Ağır ile tamamlamak Kardeş Zinciri'dir. Katkısı çok olan katın tacını alır. `combat.gd` / `combat.js` değişmedi; tek kişilik oyunda bu kuralların hiçbiri çalışmaz.
- **Kim neye karar verir:** odayı kuran canavarları, dalgaları, kart seçimini ve tacı yönetir; herkes kendi ejderhasını, vuruşunu ve bir saldırının kendisine değip değmediğini kendi telefonunda hesaplar. Aynı tohum iki telefonda da aynı katları ve kartları verir. Canavarın canı pay (0–1) olarak gider gelir, herkes kendi seviyesindeki canavarla dövüşür.
- **Dosyalar:** `scripts/ag/` (bağlantı, oda kodu), `world/birlik.gd` (sahne), `world/arkadas.gd`, `world/birlik_panel.gd`, `world/birlik_ui.gd`. Ağ iletileri `var_to_bytes` sözlükleridir; nesne çözülmez.
- **Bağlantı:** aynı Wi-Fi'da sunucusuz (kod telefonun adresidir) ya da `data/online.json` → `adres` doluysa `sunucu/` üzerinden internetle. Bağlantı koparsa iniş kalanla sürer, canavarlar tek kişiye göre küçülür.
- **Kanıt:** `tests/test_birlik.gd`; `tools/birlik.sh` iki ayrı oyun sürecini bağlar (100 ms gecikme, aniden kapanan telefon, birlikte yenilgi, yerel sunucu). `sunucu/`: `npm test`.

## Haftanın İnişi: haftalık yarışma (0.12)
- **Kurallar** `scripts/core/hafta.gd` (saf), sayılar `rules.json → hafta`. Hafta UTC pazartesi başlar; tohum hafta numarasından gelir ve bütün bölgeler açık sayılır, böylece katlar ve kartlar herkeste aynıdır. Kişiye özel bedeller (güç, levha) çıkmaz, her zaman 1. kattan başlanır.
- **Skor:** temizlenen en derin kat, eşitlikte katlarda geçen süre. Tek ve iki kişilik ayrı tutulur (`save.hafta`). Oyunu kat ortasında kapatıp açmak tek kişilikte süreye 30 sn ekler; arkadaşı ayrılan iniş o noktadan sonra sayılmaz.
- **Ekran** `scripts/world/hafta_ui.gd`, **bağlantı** `scripts/ag/sira.gd`: `data/online.json → adres` boşsa istek yapılmaz, yalnız kendi en iyin görünür. İnternet yoksa skor kayıtta bekler.
- **Sunucu** `sunucu/src/sira.js`: her hafta ayrı bir Durable Object, 5 hafta sonra silinir. Oyuncu telefondaki gizli anahtarla (`save.kimlik`) bilinir. İki kişilik skor iki telefon da yollayınca görünür, düşük olan kat sayılır. İmkânsız skorlar reddedilir; savaş telefonda hesaplandığı için bu, hileyi bütünüyle önlemez.
- **Ödül:** geçen haftanın ilk üçü bu hafta başında altın, gümüş ya da bronz taç taşır. Güç vermez.
- **Sınama:** `tests/test_hafta.gd`, `sunucu/test/sira.test.mjs`, `tools/birlik.sh` (hafta: iki oyun, yerel sunucu).
