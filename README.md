# Get-WinEvent sorgu yöntemleri ölçümü

Windows olay günlüğünü PowerShell ile sorgulamanın altı yolunu (Where-Object, FilterHashtable, FilterXPath, FilterXml, Get-EventLog ve doğrudan EventLogReader) aynı sorularla karşılaştıran betikler. Ölçümlerin anlatımı ve yorumları YapayKod'daki makalede:
Makale: https://yapaykod.com/t/82

Bu depo, makaledeki sayıları kendi bilgisayarında yeniden üretebilmen için var. Betikler yalnızca okur; hiçbir sistem ayarını değiştirmez, olay günlüğüne yazmaz.

## Sonuçlar (System günlüğü, yaklaşık 24.800 olay, 7 tekrar, medyan)

| Senaryo | Yöntem | Dönen olay | Medyan |
|---|---|---|---|
| A: Son 7 gün, Kritik + Hata | Where-Object | 85 | 22.205 ms |
| A | FilterHashtable | 85 | 68,7 ms |
| A | FilterXPath | 85 | 68,4 ms |
| A | Get-EventLog (yalnızca Error) | 84 | 2.191 ms |
| B: 41, 1074, 6008, tüm geçmiş | Where-Object | 48 | 22.284 ms |
| B | FilterHashtable | 48 | 52,1 ms |
| B | FilterXPath | 48 | 52,6 ms |
| B | FilterXml | 48 | 47,0 ms |
| C: 113 ve 114 (7.547 olay) | FilterHashtable | 7.547 | 14.526 ms |
| C | EventLogReader, mesajsız | 7.547 | 174,9 ms |
| C | EventLogReader, mesajlı | 7.547 | 14.746 ms |

Tüm System günlüğünü EventLogReader ile okumak (24.835 olay, 3 tekrar): mesajsız 161 ms, mesajlı (`FormatDescription()`) 21.236 ms. Where-Object yolunun süresinin büyük kısmı, her olay için mesaj metninin oluşturulmasından geliyor.

Senaryo bazında süreler (medyan, en az, en çok): `sonuclar/olcum.csv` ve `sonuclar/olcum.json`.

Get-EventLog'un bir olay eksik döndürmesinin sebebi: Kernel-Power 41 olayı "Kritik" (Level 1) seviyede ve Get-EventLog bunu `EntryType` 0 olarak gösteriyor, `-EntryType Error` filtresine takılmıyor.

## Veri

Ayrı bir veri seti yok: betikler, çalıştırıldığı bilgisayarın kendi olay günlüklerini okur. Bu yüzden dönen olay sayıları ve süreler senin makinende farklı çıkar; yöntemler arasındaki oranlar karşılaştırılabilir. C senaryosundaki 113/114 numaralı olaylar (Microsoft-Windows-HttpService) bizim makinede çok sık yazılıyordu; senin günlüğünde başka bir sık olay numarası seçmen gerekebilir (`olcum.ps1` içinde değiştir).

## Çalıştırma

Windows PowerShell 5.1 ile, normal (yönetici olmayan) bir pencerede:

```powershell
# Betikler imzasız olduğu için yalnızca bu işlem için yürütme ilkesini atla
powershell -NoProfile -ExecutionPolicy Bypass -File .\olcum.ps1 -Tekrar 7 -Cikti .\sonuclar-yerel
powershell -NoProfile -ExecutionPolicy Bypass -File .\olcum_tum.ps1 -Cikti .\sonuclar-yerel
powershell -NoProfile -ExecutionPolicy Bypass -File .\turkce.ps1   | Out-File -Encoding utf8 .\sonuclar-yerel\turkce.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\sinirlar.ps1 | Out-File -Encoding utf8 .\sonuclar-yerel\sinirlar.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\ek_dogrulama.ps1 | Out-File -Encoding utf8 .\sonuclar-yerel\ek_dogrulama.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\ek_dogrulama2.ps1 | Out-File -Encoding utf8 .\sonuclar-yerel\ek_dogrulama2.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\receteler.ps1
```

- `olcum.ps1`: üç senaryoyu altı yöntemle ölçer. Her yöntemde bir ısınma turu atılır (sayılmaz), sonra `-Tekrar` kadar çalıştırılıp medyan alınır. Bizim makinede 10 dakikadan biraz uzun sürdü; sürenin çoğu Where-Object turlarından ve C senaryosunun mesajlı turlarından geliyor.
- `olcum_tum.ps1`: tüm System günlüğünü mesajlı ve mesajsız okur.
- `turkce.ps1`: Türkçe Windows'ta `LevelDisplayName` ve `Message` alanlarının yerelleştirilmiş gelmesini gösterir.
- `sinirlar.ps1`: FilterHashtable'ın Id sınırı (24 ve üstü değerde sessizce boş sonuç), yönetici değilken Security günlüğündeki yanıltıcı hata ve 6008 olayındaki görünmez U+200E karakterleri.
- `ek_dogrulama.ps1`: 23 Id'nin başka bir anahtarla birlikte de kesildiği (güvenli üst sınır 22), yanlış yazılmış anahtarın sessizce boş dönmesi, sağlayıcı filtreli aralık sorgusu, 6008'deki ikili SYSTEMTIME alanından tarih okuma ve parametredeki saatin olayın yazılmasından ne kadar önce olduğu, çökmeden önceki son olaylar.
- `ek_dogrulama2.ps1`: yanlış yazılmış anahtarın (`Levle`) 5.1'de hangi sorguya çevrildiği (`-Verbose`), `Get-OlayHizli` ile bütün System günlüğünü gruplama süresi ve çöken oturumdaki Hata/Kritik olaylar.
- `receteler.ps1`: makaledeki sorun giderme sorguları (1074, 41, 6005/6006/6008, uygulama çökmeleri, servis hataları, `wevtutil epl` ile geçici klasöre dışa aktarma). Çıktısı bilgisayar adı, kullanıcı adı ve kurulu programları içerdiği için depoya konmadı.

Ek paket gerekmez; yalnızca Windows ile gelen PowerShell 5.1 ve .NET Framework sınıfları kullanılır.

## Ölçüm ortamı

- Windows 11 Pro (sürüm 10.0.26300), sistem dili Türkçe (tr-TR)
- Windows PowerShell 5.1.26100
- AMD Ryzen 9 7950X, NVMe SSD
- System günlüğü: yaklaşık 24.830 olay, 20 MB sınır, dairesel kayıt
- Ayrıntı: `sonuclar/ortam.txt`

## Sınırlar

- Tek makine, tek günlük, tek dil. Mesaj oluşturma maliyeti sağlayıcıya ve mesaj uzunluğuna göre değişir.
- PowerShell 7 denenmedi. 7'deki Get-WinEvent'in mesaj oluşturma davranışı farklıysa C senaryosu farklı sonuç verebilir; denersen sonucu paylaş.
- Süreler `Stopwatch` ile, sonuçlar bir diziye toplanarak ölçüldü; ekrana yazdırma süresi dahil değil.
- Id sınırı bu makinede gözlemlendi (tek başına 23, başka anahtarla birlikte 22); Microsoft belgelerinde bu sınır için bir sayı geçmiyor.
- Security günlüğü testi yönetici olmayan oturumda yapıldı; yönetici olarak çalıştırırsan farklı (doğru) sonuç alırsın.

## Lisans

Kod MIT lisansı ile paylaşılıyor (`LICENSE`). Kaynak gösterirsen seviniriz.
