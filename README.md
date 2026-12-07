# Planner

Kerem'in haftalık planı: günün tek işi, günlük minimumlar (soru hedefleri + konu tekrarı), IA/EE durumu ve teslim takvimi. Flutter, yalnızca Android 14+ arm64 (Galaxy S24 FE).

- **Plan:** `data/plan.json` — sohbette planlanır, Claude yazar. Uygulama açılışta çeker.
- **Okul (e-Okul):** e-Okul uygulamanın içindeki tarayıcıda açılır; giriş senin, açtığın tablolu sayfalar telefona kaydedilir. Notlar, devamsızlık, ders programı ve sınav tarihleri ayıklanır; ders programı ve 7 gün içindeki sınavlar Bugün'de, sınavlar Ödevler'de görünür. TC ve okul no Android Keystore'da durur ve yalnız meb.gov.tr giriş formuna yazılır; güvenlik kodu her seferinde elle girilir. Veriler telefondan çıkmaz; yalnız istersen özet `progress.json`'a gider.
- **İlerleme:** `data/progress.json` — uygulama yazar (GitHub token gerekir).
- **Kurulum:** [Planner.apk (en yeni)](https://github.com/FormulaSea/Planner/releases/latest/download/Planner.apk)
- **Sürüm çıkarma:** `pubspec.yaml` sürümünü artır, `main`i `release` dalına push et (ya da Actions → Release → Run workflow).
- **Derleme raporu:** `ci-status` dalındaki `status.md`.

Ana ekran widget'ları: Bugün (4×2, cam), Geri sayım (2×2, cam), Soru halkası (2×2, koyu), Hafta şeridi (4×1, cam), Sıradaki (4×1, kâğıt).

İmza anahtarı `tool/planner.jks` repoda duruyor (tek telefon için kişisel uygulama). İstersen `PL_KEYSTORE_BASE64`, `PL_KEYSTORE_PASSWORD`, `PL_KEY_ALIAS` secret'larını ekleyerek kendi anahtarını kullanabilirsin; o zaman bir kez kaldırıp yeniden kurman gerekir.
