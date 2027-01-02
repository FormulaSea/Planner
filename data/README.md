# Veri dosyaları

- `plan.json` — haftalık plan, IA durumu ve teslim takvimi. Sohbette planlanır, Claude yazar. Uygulama açılışta ve "Şimdi çek" ile buradan çeker.
- `progress.json` — uygulamanın yazdığı ilerleme: biten işler, soru sayıları, 20 dk tekrar, uygulamada yapılan düzenlemeler ve ayarlar. Elle değiştirme.
  - `taskEdits.<id>.date`: iş uygulamada başka güne taşındı. `focus.<gün>`: o gün öne alınan işin id'si. `days.<gün>.ticks`: nottaki günlük işlerden bitenler.
  - `school` (yalnız Okul → "Özeti plana gönder" açıksa): e-Okul'dan ders ortalamaları (`averages`), devamsızlık (`absence`) ve yaklaşan sınavlar (`exams`). Plan yazarken sınav haftalarını buna göre hafiflet. TC, ad ve ham sayfalar burada yoktur.

## plan.json kuralları

- `updated`: planın yazıldığı an (ISO 8601). Uygulamada yapılan bir düzenleme bu andan **önceyse** plan kazanır, sonraysa düzenleme kazanır. Planı yazmadan önce `progress.json`'daki düzenlemeleri okuyup plana işle.
- `days[].tasks[].id`: `TARİH#n`. Bir iş bitince `progress.json` → `done` altında bu id ile işaretlenir; id'yi değiştirme.
- `days[].note`: günün kısa notu (ör. "Yalnızca minimum"). "Her gün 20 dk integral (12 Ocak'a kadar)." biçiminde yazılan cümle Minimum kartında işaretlenen bir satır olur.
- `pieces[]`: IA/EE kartları. `parked: true` olanlar soluk görünür. Uygulamada `next` ve `state` düzenlenebilir.
- `deadlines[]`: `start`/`end` ISO tarih; tarihsizler `null`. `hot: true` vurgulu görünür. `label` verilirse tarih yerine o yazılır. Adında "yazılı" geçen tek günlük olanlar Bugün'deki sınav sayacına ve widget'a girer.

## timetable.json

Okulun ders programı (e-Okul'da yok, Claude elle yazar). Okul sekmesi, ders saatine göre ortalama ve kilit ekranındaki ders akışı (Now Bar) bunu kullanır.

```json
{
  "days": { "1": ["Matematik", "Matematik", "Fizik", "-", "Kimya"], "2": ["..."] },
  "bells": {
    "default": [["08:10", "08:50"], ["09:00", "09:40"], ["09:50", "10:30"]],
    "4": [["08:10", "08:50"]]
  },
  "hours": { "MATEMATİK": 6 }
}
```

- `days`: 1 = Pazartesi … 6 = Cumartesi; sıra = ders saati (1., 2., …). Boş saat `"-"`.
- `bells`: her ders saatinin başlangıç–bitişi. `default` bütün günler için; bir gün farklıysa (ör. Perşembe uzun gün) o günün numarasıyla ayrıca yazılır. Kilit ekranı akışı yalnız `bells` varsa çalışır.
- `hours` (isteğe bağlı): e-Okul ders adına göre haftalık saat; yoksa `days`'ten sayılır.

## Güncelleme gerektirmeyen değişiklikler

`timetable.json` ve `config.json`'u telefon kendisi de okur (raw.githubusercontent.com): açılışta, açılışta açılmasa bile her zil/gece yarısı/3 saatte bir ve telefon yeniden başlayınca. Ders saati, ders adı, zil değişikliği ya da `config.json`'daki bir ayar için APK çıkarma; dosyayı değiştirip `main`'e push'la. Yalnız `data/**` değişen commit'ler build tetiklemez.

## config.json

Kodu değiştirmeden ayarlanan küçük şeyler. Bilinmeyen anahtarlar yok sayılır.

- `promotionSettings`: "Canlı güncelleme ayarı" düğmesinin sırayla denediği Android ayar sayfası eylemleri (açılamayan atlanır, en sonda bildirim ayarları).
