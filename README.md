# Catharsis: dikey kesit (vertical slice)

Godot **4.7** (standart sürüm). **F5** ana menüyü açar: Yeni oyun → kısa giriş → kalp seçimi → Bölge 1 (Kül Koğuşu) → boss.
Hareket prototipindeki odalar hâlâ duruyor: ana menü > Bölüm seç > Antrenman (ya da sahneyi açıp F6).

Her şey geçici çizim (kutular) ve kodla üretilmiş geçici ses. Hareket değerleri senin test ettiğin değerler; duelist, düşman ve boss değerleri tahmin, elle oynanıp ayarlanması gerekiyor.

## Kontroller
| Klavye | Gamepad | İş |
|---|---|---|
| A / D | Sol çubuk, D-pad | Koş |
| W (veya yukarı ok) | A | Zıpla (basılı tut = yüksek). Duvara doğru basarken: duvar zıplaması |
| Shift (veya K) | X | Dash, 8 yön |
| Space (basılı) | RB | Duvara tutun, W/S ile tırman |
| J veya sol tık | B, sağ tetik | Vur. W ile yukarı, havada S ile aşağı (isabet edince seker) |
| **L veya sağ tık** | **sol tetik** | **Atılma (lunge)** |
| **F (veya I)** | **Y** | **Ye (feast)**, açıldıktan sonra |
| Esc (veya P) | Start | Duraklat |
| R | Back | Son checkpoint'e dön |
| F2 / F1 / F3 | | Bölümü baştan başlat / debug yazısı / debug uçuş |

Klavye tuşları Ayarlar > Kontroller'den değiştirilebilir.

## Duelist (kırmızı kalp, GDD 3.4)
- **İşaret**: vurduğun düşman işaretlenir (kırmızı elmas). En fazla 2 tane; 3.'yü işaretleyince en eskisi düşer. İşaret 5 sn sürer, her vuruş yeniler. İşaretli düşmana doğru koşarken %20 hızlı, ona doğru dash %30 uzun.
- **Atılma**: 120 px içindeki en iyi hedefe (önce işaretliler, sonra baktığın yön, sonra en yakın) atılıp vurur, 2 hasar. Temas edince biter ve geri seker. Hedef yoksa kısa boş atılma. 1.2 sn bekleme; **zaten işaretli düşmana isabet** ya da **herhangi bir öldürme** beklemeyi sıfırlar (vur, işaretle, atıl, bitir döngüsü). Atılırken düşman saldırısı işlemez. Hedeflenecek düşmanın etrafında köşeli çerçeve görünür.
- **Çılgınlık barı (frenzy)**: işaretliye vuruş +8, işaretli öldürme +35, işaretsiz öldürme +15, yeme +20. 1.5 sn vurmazsan azalır. Dolunca 6 sn kızıl sis: kırmızı ekran tonu, boynuzlu koyu kırmızı görünüm, %25 hız, %20 uzun dash, beklemesiz atılma. Bitince 3 sn dolmaz. Bar sol üstte ve karakterin etrafındaki parıltıda.
- **Yeme (feast)**: bölgedeki ilk sunakta açılır. Düşman öldükten sonra 1.6 sn içinde, 72 px yakındaysan F: cesede atılıp yersin. 0.8 sn dokunulmazlık, dash ve atılma geri gelir, +20 çılgınlık, 3 sn %15 hız.
- **Kan Dash'i** (ikinci açılan yetenek, elit arenadan sonra): işaretli düşmanın içinden dash atmak ona 1 hasar verir.

## Düşmanlar (GDD 3.3)
Hepsi saldırmadan önce sarıya döner, başında "!" çıkar, uyarı sesi gelir ve vuracağı alan soluk kırmızı gösterilir. Saldırmayan düşmana dokunmak öldürmez. Değerler `data/enemies.cfg` içinde.
- **Husk** (3 can): devriye, kovalar, tek kılıç savurur. Vuruş savurmayı kesmez: kaç, sonra toparlanırken vur.
- **Spitter** (2 can): yerinde durup yavaş ateş topu tükürür. Nişan çizgisi atıştan hemen önce kilitlenir. Ateş topuna vurursan kırılır (aşağı vurursan seker).
- **Charger** (4 can): aynı hizadaysan şarj eder, duvara çarpınca uzun süre sersemler.
- **Wisp** (2 can, uçan): kilitlenir, düz çizgide dalış yapar, sonra yavaşça döner. Çukurların üstünde, aşağı vurup sekmek ve dash'i yenilemek için.
- **Warden** (elit, 10 can): kilitli arenada, 3 vuruşluk kombo.
- **Boss: İskar, Kül Bekçisi** (3 evre, 10/10/12 can): koşarak saldırı (yolu gösterilir), sıçrayıp çakılma (iniş yeri işaretli, iki yöne alçak şok dalgası, üstünden zıpla), 2. evreden itibaren ateş yelpazesi ve geri dönüşlü koşu, 3. evrede bir wisp çağırır. Her evre bir checkpoint: ölürsen boss o evrenin başından devam eder.

## Bölge 1: Kül Koğuşu
`data/zone1.txt`, her karakter bir 16 px kare (lejant `scripts/world/zone.gd` başında). Metin editöründe değiştirip F2 ile yeniden kurabilirsin. Sırasıyla: koşma/zıplama/dash odası, ilk dövüşler ve yeme sunağı, tırmanma platosu, wisp'li diken çukuru, charger koridoru, elit arena + Kan Dash'i sunağı, duvardan duvara baca, diken üstü adalar, ateş çaprazı, boss arenası. 11 checkpoint, 7 modifiye.

## Modifiyeler (GDD 3.5)
7 tane, `data/modifiers.cfg`. En fazla 3 kuşanılır; alınca boş yuva varsa otomatik kuşanılır, değiştirmek için Duraklat > Modifiyeler. Sadece sayı değiştiren yeni bir modifiye için kod gerekmez: dosyaya bölüm ekle, haritaya `m` ve `@mod <id>` koy.

## Menüler, kayıt, ayarlar
- **Ana menü**: Devam et, Yeni oyun, Bölüm seç, Ayarlar, Emeği geçenler, Çıkış. Bir bölüm yarıdaysa sadece Devam et açık.
- **Duraklat**: Devam, Ayarlar, Modifiyeler, Checkpoint'ten başla, Ana menü (uyarı verir, bölüm sıfırlanır).
- **Ayarlar**: dil (English / Türkçe), ses (genel, müzik, efekt), tam ekran, ekran sarsıntısı, parlamaları azalt, yazı boyutu, yardım modu (ek dash, oyun hızı, hoşgörülü düşman uyarıları, ölümsüzlük), klavye tuşları.
- **Kayıt** `user://save.cfg`, ayarlar `user://settings.cfg` (Windows: `%APPDATA%\Godot\app_userdata\Catharsis Prototype`). Sıfırdan başlamak için bu dosyaları sil.

## GDD'deki boşluklar için verdiğim kararlar
1. **Atılma ve yeme tuşları** GDD'de yoktu: atılma L / sağ tık / sol tetik (GDD'deki "sınıf yeteneği" yeri), yeme F / I / Y.
2. **Düşman dayanıklılığı**: normal düşmanlar 2-4 vuruş, elit 10, boss evre başına 10-12. Saldırmayan düşmana dokunmak öldürmez; sadece saldırılar, şarj eden charger, dalan wisp ve mermiler öldürür.
3. **Duelist kaynaklarının üst üste binmesi**: atılma sadece işaretliye isabet veya öldürmede yenilenir (her isabette değil), yoksa tek düşmana sonsuz atılma olurdu. İşaret en fazla 2. Çılgınlık bitince 3 sn dolmuyor. Yeme dash'i ve atılmayı yeniler ama çılgınlığın sadece beşte birini verir.
4. **Kayıt kuralı çelişkisi**: yetenekler, modifiyeler ve en iyi süreler alındığı an kaydedilir ve hiçbir şekilde kaybolmaz. Oyunu kapatırsan bölüm durumu (checkpoint, süre, ölüm, öldürülen düşmanlar) kalır ve Devam et oradan sürdürür. Duraklat > Ana menü ile çıkarsan sadece bölüm durumu sıfırlanır.
5. **Checkpoint'ten önce öldürülen düşmanlar** ölü kalır, sonrakiler ölünce geri gelir.
6. **Kalp seçimi**: üç kalp de gösteriliyor, sadece kırmızı seçilebiliyor. İsimler (Karath, Ysmel, Odrun) geçici tanrı adları.
7. **Açılan iki yetenek**: Yeme ve Kan Dash'i. İşaret, atılma ve çılgınlık baştan açık (GDD Must listesi).
8. **Yazılar** İngilizce yazıldı (GDD "önce İngilizce"), Türkçe çeviri tablosu `scripts/core/translations.gd` içinde.

## Yapılmayanlar
- B-side, süre yarışı ekranı ve tank sınıfı (GDD'de "Could").
- Gamepad tuşlarını değiştirme (klavye değişiyor).
- Gerçek çizim, animasyon ve ses. Bölüm uzunluğu muhtemelen 6-10 dakika, GDD'deki 10-15'ten kısa.
- Bölüm bir insan tarafından baştan sona oynanmadı; otomatik testler ve ekran görüntüleriyle kontrol edildi. Atlamalar hesapla tasarlandı, baca bir bot tarafından tırmanıldı. Takıldığın yerde F3 uçuş modu var.

## Ayar dosyaları
- `tuning.cfg`: hareket, savaş ve duelist sayıları, oyun açıkken kaydedince yarım saniyede uygulanır.
- `data/enemies.cfg`, `data/modifiers.cfg`, `data/zone1.txt`: F2 ile bölüm yeniden kurulunca okunur.

## Kod yapısı
- `scripts/player.gd`: oyuncu, sensörler, izinli durum geçişleri (`TRANSITIONS`). Durumlar `scripts/player/states/` içinde, LUNGE ve FEAST dahil.
- `scripts/player/duelist_kit.gd`: işaret, atılma, çılgınlık, yeme kuralları. `scripts/core/buildup_bar.gd`: her sınıfın kullanacağı tekrar kullanılabilir bar.
- `scripts/enemies/`: ortak `enemy.gd` ve her düşman, boss, mermi, şok dalgası.
- `scripts/world/`: level (checkpoint, kayıt, respawn), zone (metin haritadan bölüm kurar), arena, pickup, tabela, HUD.
- `scripts/core/`: Settings, Progress (kayıt), Sfx (üretilmiş ses), Game (sahne akışı), çeviriler.
- `scripts/ui/`: ana menü, giriş ve kalp seçimi, duraklatma, ayarlar, bölge sonu.

## Testleri çalıştırma
```
Godot_v4.7.2-stable_win64.exe --headless --fixed-fps 60 --path catharsis-prototype res://tests/test_runner.tscn
```
53 test (eski 24 hareket testi + duelist, düşmanlar, boss evreleri, arena, kayıt/devam, menüler). Sonuç `tests/last_results.txt` dosyasına da yazılır.
