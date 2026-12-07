# Veri dosyaları

- `plan.json` — haftalık plan, IA durumu ve teslim takvimi. Sohbette planlanır, Claude yazar. Uygulama açılışta ve "Şimdi çek" ile buradan çeker.
- `progress.json` — uygulamanın yazdığı ilerleme: biten işler, soru sayıları, 20 dk tekrar, uygulamada yapılan düzenlemeler ve ayarlar. Elle değiştirme.
  - `school` (yalnız Okul → "Özeti plana gönder" açıksa): e-Okul'dan ders ortalamaları (`averages`), devamsızlık (`absence`) ve yaklaşan sınavlar (`exams`). Plan yazarken sınav haftalarını buna göre hafiflet. TC, ad ve ham sayfalar burada yoktur.

## plan.json kuralları

- `updated`: planın yazıldığı an (ISO 8601). Uygulamada yapılan bir düzenleme bu andan **önceyse** plan kazanır, sonraysa düzenleme kazanır. Planı yazmadan önce `progress.json`'daki düzenlemeleri okuyup plana işle.
- `days[].tasks[].id`: `TARİH#n`. Bir iş bitince `progress.json` → `done` altında bu id ile işaretlenir; id'yi değiştirme.
- `days[].note`: iş olmayan günün kısa notu (ör. "Yalnızca minimum").
- `pieces[]`: IA/EE kartları. `parked: true` olanlar soluk görünür. Uygulamada `next` ve `state` düzenlenebilir.
- `deadlines[]`: `start`/`end` ISO tarih; tarihsizler `null`. `hot: true` vurgulu görünür. `label` verilirse tarih yerine o yazılır.
