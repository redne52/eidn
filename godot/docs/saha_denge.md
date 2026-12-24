# Saha savaşı denge raporu (Adım 3)

Araç: `godot --headless --path godot -s res://tools/field_sim.gd -- 1000 <beceri>` (bot: `scripts/core/field_bot.gd`).
Bot oyundaki çekirdeği (EdinField) kullanır: zincirleri tamamlar, Kan Ateşi dolunca nefes kullanır, telgraflı
saldırılardan "beceri" oranında kaçınır. Hareket sabit gecikmelerle basitleştirilmiştir (yaklaşma 1 sn, kaçınma sonrası 0,3 sn).

Seçilen değerler (rules.json `field`): canavar canı ×3 (`monster.hpMult`), canavar saldırı aralığı 2,4 sn,
hızlı vuruş aralığı 0,55 sn. Hasar, zincir, Kan Ateşi, bitirici ve karşı saldırı v2 kurallarıyla aynıdır.

## Hedefler
- Aynı seviyede tek Başmu: zafer ≥ %95 → **%100** (≈ 9 sn)
- 3'lü sürü: zafer %70–85 → **%72–83** (≈ 18 sn)
- Savaş süresi 10–25 sn → sürülerde 14–18 sn; tek Başmu ≈ 9 sn (hedefin biraz altında, kasıtlı: tek canavar çabuk biter)

## Beceri %75 (ortalama oyuncu)
| Senaryo | Zafer | Süre ort. (10.–90. yüzdelik) | Kalan can | Öz/dk saha | Öz/dk v2 |
|---|---|---|---|---|---|
| Sv1 ejderha vs 1× Başmu Sv1 | 100% | 8.9 sn ( 8.1– 9.8) | 81% | 37.6 | 30.2 |
| Sv1 ejderha vs 2× Başmu Sv1 | 100% | 14.3 sn (13.2–15.5) | 51% | 61.5 | 30.2 |
| Sv1 ejderha vs 3× Başmu Sv1 | 72% | 17.8 sn (14.9–19.8) | 19% | 59.5 | 30.2 |
| Sv2 ejderha vs 1× Başmu Sv2 | 100% | 8.7 sn ( 7.7– 9.8) | 82% | 50.6 | 40.9 |
| Sv2 ejderha vs 2× Başmu Sv2 | 100% | 14.0 sn (13.2–15.2) | 52% | 82.7 | 40.9 |
| Sv2 ejderha vs 3× Başmu Sv2 | 74% | 17.7 sn (15.0–19.5) | 20% | 81.9 | 40.9 |
| Sv3 ejderha vs 1× Başmu Sv3 | 100% | 8.6 sn ( 7.7– 9.7) | 83% | 63.5 | 51.1 |
| Sv3 ejderha vs 2× Başmu Sv3 | 100% | 13.9 sn (13.2–15.2) | 54% | 103.7 | 51.1 |
| Sv3 ejderha vs 3× Başmu Sv3 | 83% | 17.9 sn (15.6–19.4) | 22% | 113.4 | 51.1 |
| Sv2 ejderha vs 1× Yabani Kulullu Sv3 | 100% | 9.6 sn ( 9.2–10.4) | 81% | 73.2 | 52.0 |
| Sv1 ejderha vs 2× Başmu Sv2 (zor) | 92% | 17.0 sn (15.1–18.6) | 29% | 82.8 | 43.6 |

## Beceri %50 (kaçınmayı az kullanan oyuncu)
| Senaryo | Zafer | Süre ort. (10.–90. yüzdelik) | Kalan can | Öz/dk saha | Öz/dk v2 |
|---|---|---|---|---|---|
| Sv1 ejderha vs 1× Başmu Sv1 | 100% | 8.9 sn ( 7.7– 9.7) | 80% | 37.7 | 30.2 |
| Sv1 ejderha vs 2× Başmu Sv1 | 100% | 14.1 sn (13.2–15.3) | 47% | 61.9 | 30.2 |
| Sv1 ejderha vs 3× Başmu Sv1 | 54% | 16.8 sn (13.4–19.1) | 16% | 45.7 | 30.2 |
| Sv2 ejderha vs 1× Başmu Sv2 | 100% | 8.6 sn ( 7.7– 9.6) | 81% | 50.8 | 40.9 |
| Sv2 ejderha vs 2× Başmu Sv2 | 100% | 13.8 sn (13.2–14.9) | 48% | 83.4 | 40.9 |
| Sv2 ejderha vs 3× Başmu Sv2 | 58% | 16.8 sn (13.7–18.8) | 18% | 65.9 | 40.9 |
| Sv3 ejderha vs 1× Başmu Sv3 | 100% | 8.5 sn ( 7.7– 9.5) | 82% | 63.7 | 51.1 |
| Sv3 ejderha vs 2× Başmu Sv3 | 100% | 13.7 sn (13.2–14.6) | 51% | 104.6 | 51.1 |
| Sv3 ejderha vs 3× Başmu Sv3 | 67% | 17.0 sn (14.4–18.8) | 19% | 94.1 | 51.1 |
| Sv2 ejderha vs 1× Yabani Kulullu Sv3 | 100% | 9.5 sn ( 9.2–10.3) | 79% | 73.5 | 52.0 |
| Sv1 ejderha vs 2× Başmu Sv2 (zor) | 79% | 16.4 sn (14.5–18.2) | 26% | 72.6 | 43.6 |

## Dikkat: ilerleme hızı
"Öz/dk v2", sıra tabanlı savaşta tur başına 3 sn ve savaşlar arası 15 sn yürüme varsayımıyla hesaplandı.
Sahada tek canavarda dakikada öz v2'nin ~1,2 katı, 2–3'lü sürülerde ~2 katı. Ödül sayıları DEĞİŞTİRİLMEDİ
(plan gereği kullanıcı onayı gerekir). Seçenekler: (a) olduğu gibi bırak, (b) sürüde canavar başına ödülü azalt,
(c) canavarların yeniden doğma süresini uzat. Karar kullanıcıda.

Gerileme koruması: `tests/test_field.gd` her test çalışmasında 200'er savaşla tek Başmu ≥ %95 ve 3'lü sürü %60–92 sınırlarını denetler.


## Ekipmanın etkisi (Adım 4)

8 yuvanın hepsi ejderhanın seviyesinde (Kıyı eşyaları), beceri %75, 1000 savaş. Ekipmansız aynı senaryo: %83 zafer, 17,9 sn.

| Senaryo | Zafer | Süre ort. (10.–90. yüzdelik) | Kalan can | Öz/dk saha | Öz/dk v2 |
|---|---|---|---|---|---|
| Sv3 + tam gri takım vs 3× Başmu Sv3 | 99% | 15.2 sn (13.5–17.3) | 30% | 147.0 | 51.1 |
| Sv3 + tam mavi takım vs 3× Başmu Sv3 | 100% | 14.5 sn (13.2–16.2) | 29% | 152.4 | 51.1 |
| Sv3 + tam altin takım vs 3× Başmu Sv3 | 100% | 13.3 sn (12.2–14.5) | 31% | 158.8 | 51.1 |

Tam Gri takım (≈ %20 saldırı ve can) 3'lü sürüyü neredeyse kesin kazanılır yapıyor; savaş ~3 sn kısalıyor. Sürü savaşları
ekipmansız oyuncu için sınırda olduğundan küçük güç farkı sonucu çok değiştiriyor. Tam takım toplamak için gereken av
sayısı (düşme %25, canavar başına 4 farklı eşya) bu hızı bir ölçüde dengeler. Gerekirse `gear.slots.*.main` kesirleri
düşürülerek ayarlanır.
