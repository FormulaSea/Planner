# Planner

Kerem'in haftalık planı: günün işi, günlük minimumlar (soru hedefleri, konu tekrarı, nottaki günlük işler), sınavlara kalan gün, IA/EE durumu ve teslim takvimi. Flutter, yalnızca Android 14+ arm64 (Galaxy S24 FE).

- **Plan:** `data/plan.json` — sohbette planlanır, Claude yazar. Uygulama açılışta çeker.
- **Okul (e-Okul):** e-Okul uygulamanın içindeki tarayıcıda açılır; giriş senin, açtığın tablolu sayfalar telefona kaydedilir. Notlar, devamsızlık, ders programı ve sınav tarihleri ayıklanır; ders programı ve 7 gün içindeki sınavlar Bugün'de, sınavlar Ödevler'de görünür. TC ve okul no Android Keystore'da durur ve yalnız meb.gov.tr giriş formuna yazılır; güvenlik kodu her seferinde elle girilir. Veriler telefondan çıkmaz; yalnız istersen özet `progress.json`'a gider.
- **İlerleme:** `data/progress.json` — uygulama yazar (GitHub token gerekir).
- **Kurulum:** [Planner.apk (en yeni)](https://github.com/FormulaSea/Planner/releases/latest/download/Planner.apk)
- **Sürüm çıkarma:** `pubspec.yaml` sürümünü artır, `main`i `release` dalına push et (ya da Actions → Release → Run workflow).
- **Derleme raporu:** `ci-status` dalındaki `status.md`; ekran görüntüleri aynı dalda `smoke/34` ve `smoke/36`.

## Güncelleme

Uygulama açılışta (en çok 6 saatte bir) GitHub Releases'e bakar, yeni sürümü indirir ve Bugün'de kurmayı önerir. İlk kurulumda Android bir kez onay ister; sonrakiler uygulama arka plandayken kendiliğinden kurulur. Ayarlar → Güncelleme'den kapatılır. İnen dosya, GitHub'ın verdiği SHA-256 ile karşılaştırılır.

## Now Bar ve widget'lar

- **Now Bar** (Android 16 Live Update): derste ve teneffüste geri sayım, okuldan sonra günün işi (Bitti / Yarına at), akşam kalan minimum (+5 / +10), hepsi bitince 5 dakika "Bugün bitti". "Programı aç" ders programını kilit açılmadan gösterir.
- **Widget'lar:** Bugün (4×2, Bitti düğmeli), Sınava kalan (2×2), Soru halkası (2×2), Hafta fenerleri (4×1), Şimdi ve sonra (4×1). Uygulamanın temasını kullanırlar.
- Now Bar'dan ya da widget'tan yapılan işaretler telefonda bekler, uygulama açılınca ilerlemeye işlenir.

İmza anahtarı `tool/planner.jks` repoda duruyor (tek telefon için kişisel uygulama). İstersen `PL_KEYSTORE_BASE64`, `PL_KEYSTORE_PASSWORD`, `PL_KEY_ALIAS` secret'larını ekleyerek kendi anahtarını kullanabilirsin; o zaman bir kez kaldırıp yeniden kurman gerekir.
