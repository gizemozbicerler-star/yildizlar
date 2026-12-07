# Yıldızlar – iPad/iPhone uygulaması

Aile uygulamasının tamamı (şifreli web sürümü) uygulama içinde açılır; **boyama** ve **yapboz** yerli (SwiftUI + PencilKit) ekranlardır.
Yıldızlar, mesajlar, ödevler web sürümüyle aynı yerden (Firebase) eşitlenir; günlük içerik internetten gelir.

## Mac'te derleme (ücretsiz Apple hesabıyla)

1. App Store'dan **Xcode**'u kur, bir kez aç. Xcode > Settings > Accounts > `+` ile Apple hesabını ekle.
2. Terminal: `brew install xcodegen && cd ios && xcodegen` → `Yildizlar.xcodeproj` oluşur.
3. Projeyi aç, Yildizlar hedefi > Signing & Capabilities > Team: kendi adın (Personal Team).
4. iPad'i kabloyla bağla, "Bu bilgisayara güven". iPad'de Ayarlar > Gizlilik ve Güvenlik > **Geliştirici Modu**'nu aç (yeniden başlar).
5. Xcode'da üstten iPad'i seç, ▶︎ ile çalıştır.
6. İlk seferde iPad'de Ayarlar > Genel > VPN ve Aygıt Yönetimi > geliştirici uygulaması > **Güven**.

Ücretsiz hesapta uygulama 7 gün sonra açılmaz; iPad'i Mac'e bağlayıp ▶︎'ye basmak yeter (veriler silinmez).
Apple Developer Program (yıllık 99 $) alınırsa TestFlight ile kablosuz kurulur ve süre derdi kalmaz.

## Yapı

- `App/Web` – web görünümü ve köprü (`ry` mesajı ↔ `window.__nativeDone`)
- `App/Paint` – dokun-boya (sınırlar çizgi resminden), pastel/keçeli/kalem/silgi, simli renkler, geri al, Fotoğraflar'a kaydet
- `App/Puzzle` – gerçek yapboz parçaları (6/12/24), sürükle-otur, ipucu, karıştır
- Web tarafındaki köprü: `/mnt/project-files/aile-app/ios/web-bridge.js` (Yıldızlar kaynağına eklendi)
