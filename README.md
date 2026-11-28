# Catharsis: hareket prototipi, gray box aşaması

Godot **4.7** (standart sürüm). F5 gray box bölümünü açar. Serbest deneme için `scenes/test_room.tscn` açıp F6.

## Kontroller
| Klavye | Gamepad | İş |
|---|---|---|
| A / D | Sol çubuk, D-pad | Koş |
| W (veya yukarı ok) | A / Çarpı | Zıpla (basılı tut = yüksek). Duvara doğru basarken: duvar zıplaması |
| Shift (veya K) | X / Kare | Dash, 8 yön (A/D + W/S), yön yoksa baktığın yöne |
| Space (basılı) | Sağ omuz (RB) | Duvara tutun. W/S ile tırman; stamina biter |
| J veya sol tık | B / Daire, sağ tetik | Vur. W ile yukarı, havada S ile aşağı (isabet edince seker) |
| R | Back | Son checkpoint'e dön |
| F2 | | Bölümü baştan başlat |
| F1 | | Debug yazısı |
| F3 | | Debug uçuş: WASD ile uç, yer çekimi yok, duvarlardan geçersin, ölmezsin. Aynı yöne 2 sn basılı tutunca hız 3 katına çıkar |

Karakterin rengi durumu gösterir: beyaz idle, açık mavi run, turuncu jump, kırmızı fall, mor wall slide, yeşil tutunma/kenar çıkma, sarı saldırı. Dash hakkın yoksa koyu mavi olur. Başının üstünde dash hakkı noktası ve (kullanılırken) stamina çubuğu var.

## Hareket kuralları (GDD 3.1)
- **Dash** yere değince, duvara tutununca, kenara çıkınca ve düşman öldürünce dolar. Zıplama ve duvar zıplaması dash'i keser; saldırı dash'i kesemez.
- **Duvar zıplaması** sonrası 0.12 sn yatay kontrol kilitli. Aynı duvardan art arda ikinci kez zıplanamaz; yere basmak, tutunmak ya da kenara çıkmak bunu sıfırlar. İki duvar arasında zıplayarak çıkmak serbest.
- **Nişan**: zıplarken W basılı kalsa bile W+D+dash düz sağa gider. Sadece W + dash yukarı. S her zaman W'den önceliklidir (havada aşağı vuruş için).
- **Kenar tutunma** otomatik: duvarın üstüne 20 px kadar yetişemediysen duvara doğru basarken kendiliğinden çıkarsın.
- **Saldırı** bağlayıcı: kısa toparlanma, havada kısmi kontrol. Sadece dash keser.
- **Tek vuruşta ölüm**, 0.25 sn sonra son checkpoint'te.

## Ayarlar
Tüm sayılar `tuning.cfg` içinde, oyun açıkken kaydedince yarım saniyede uygulanır.

## Kod yapısı
- `scripts/player.gd`: paylaşılan veri, sensörler (duvar, kenar), hareket yardımcıları ve izinli durum geçişleri (`TRANSITIONS`).
- `scripts/player/states/`: her davranış ayrı dosya (ground, air, dash, wall_slide, wall_grab, mantle, attack, dead).
- `scripts/player/player_input.gd`: tüm girdi tek yerde; testler klavyesiz sürebilsin diye.
- `scripts/world/`: level, checkpoint, dikenler, bitiş, antrenman mankeni, hurtbox.
- `tests/test_runner.gd`: otomatik testler.

## Testleri çalıştırma
```
Godot_v4.7.2-stable_win64.exe --headless --fixed-fps 60 --path catharsis-prototype res://tests/test_runner.tscn
```
Sonuç `tests/last_results.txt` dosyasına da yazılır.
