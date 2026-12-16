<div align="center">

<img src="docs/icon.png" width="96" alt="TechPulse uygulama ikonu">

# TechPulse

**Teknoloji gündemi, küresel kaynaklardan Türkçe.**

Yapay zekâ, siber güvenlik, yazılım, mobil, donanım, bulut, veri ve oyun geliştirme dünyasındaki gelişmeleri kısa Türkçe özetlerle sunan Android uygulaması.

[**APK'yı indir**](https://github.com/TechPulse-Labs/techpulse/releases/latest) · [Kurulum rehberi](docs/KURULUM.md) · [Mimari ve geliştirme](docs/MIMARI.md)

<br>

<img src="docs/screenshots/hero.webp" width="820" alt="TechPulse akış, haber ve Keşfet ekranları">

</div>

## Nedir?

Teknolojideki önemli gelişmelerin çoğu İngilizce yayımlanıyor ve onlarca siteye dağılmış durumda. TechPulse saatte bir 180'den fazla kaynağı tarar, her haber için özgün bir Türkçe özet yazar ve telefonunuza getirir. Her haber yayıncısına bağlantı verir; asıl metne her zaman ulaşabilirsiniz.

## Özellikler

- **Kişisel akış:** Sekiz alan arasından ilgilendiklerinizi seçin. "Sizin İçin" yalnızca bunları, "Tümü" her şeyi gösterir.
- **İki derinlikte okuma:** Her haber kısa bir özetle açılır. Temel ve Teknik mod arasında tek dokunuşla geçilir, metindeki kavramlara dokununca açıklaması gelir.
- **Keşfet:** Uygulamanın tamamında arama, haftalık özet ve her alan için konu sekmeleri: her sekmede yalnızca o konuyu anlatan haberler; siber güvenlikte OWASP Top 10.
- **Kaydet ve not al:** Kaydedilen haberler internetsiz de açılır. Haberlere not ekleyebilir, notlarınızı PDF ya da yedek dosyası olarak dışa aktarabilirsiniz.
- **Bildirim ve paylaşım:** Seçtiğiniz alanlardaki yeni haberler bildirim olarak gelir. Paylaşılan bağlantı, uygulaması olan kişide haberi doğrudan açar; olmayan kişide haberin özetini ve uygulamayı indirme bağlantısını gösteren bir sayfa açılır.
- **Hesap yok, takip yok:** Tercihleriniz, kaydettikleriniz ve notlarınız yalnızca telefonunuzda saklanır. Açık ve koyu tema desteklenir.

<div align="center">
<img src="docs/screenshots/features.webp" width="820" alt="Kavram kartı, güvenlik açıkları ve çalışma notu ekranları">
</div>

## Haber paylaşımı

<img src="docs/screenshots/paylasim.webp" width="250" align="right" alt="Paylaşılan haber bağlantısı, uygulaması olmayan bir telefonda açıldığında">

Uygulamadaki **Paylaş** düğmesi, haberin bağlantısını oluşturur. Bağlantı WhatsApp gibi uygulamalarda haberin başlığı ve görseliyle görünür.

**Uygulaması olan kişi** bağlantıya dokununca haber doğrudan TechPulse'ta açılır.

**Uygulaması olmayan kişi** yandaki sayfayı görür: haberin başlığı, kapak görseli ve Türkçe özeti. Buradaki **Uygulamada aç** düğmesi uygulama yüklüyse haberi açar, yüklü değilse kurulum dosyasını indirir. **Uygulamayı indir** düğmesi de doğrudan kurulum dosyasını verir.

Sayfa GitHub Pages üzerinde, her haber için ayrı ayrı hazırlanır. Kaynağa bağlantı her zaman sayfanın altında yer alır.

<br clear="right">

## Kurulum

1. Android telefonunuzda [son sürüm sayfasını](https://github.com/TechPulse-Labs/techpulse/releases/latest) açın ve **`TechPulse.apk`** dosyasını indirin (yaklaşık 22 MB).
2. Dosyayı açın. Telefon izin isterse bu kaynaktan yüklemeye izin verin.
3. **Yükle**'ye dokunun. Google Play Protect uyarı gösterirse **Yine de yükle**'yi seçin.

Yeni sürümler eskisinin üzerine kurulur ve kaydettikleriniz silinmez. Eski 32 bit telefonlarda `TechPulse-32bit.apk` dosyasını kullanın. Ayrıntılı adımlar ve sorun giderme için: [docs/KURULUM.md](docs/KURULUM.md)

## Geliştiriciler için

Uygulama Flutter ile yazıldı. İçerik, GitHub Actions'ta saatte bir çalışan bir Node.js + TypeScript veri hattıyla hazırlanıp GitHub Pages'te statik JSON olarak yayımlanır; ayrı bir sunucu yoktur.

```bash
cd app
flutter pub get
flutter run
```

Veri hattı, kullanılan teknolojiler, proje yapısı ve testler: [docs/MIMARI.md](docs/MIMARI.md)

## Gizlilik ve güvenlik

Uygulamada hesap, reklam ya da analitik yoktur; kaydettikleriniz yalnızca telefonunuzda durur ve uygulama hiçbir bilgiyi dışarı göndermez. Ayrıntılar: [docs/GIZLILIK.md](docs/GIZLILIK.md). Güvenlik açığı bildirmek için: [SECURITY.md](SECURITY.md)

## Ekip

- **Esma Nur Yıldızhan** · [@esmanuryildizhan](https://github.com/esmanuryildizhan)
- **Zeynep Yaren Dalgıç** · [@ZeynepYarend](https://github.com/ZeynepYarend)

## Telif ve lisans

© 2026 Zeynep Yaren Dalgıç, Esma Nur Yıldızhan. Tüm hakları saklıdır.

Bu proje açık kaynak değildir. Kod yalnızca incelemek için görüntülenebilir; yazılı izin olmadan kopyalanamaz, değiştirilemez, dağıtılamaz veya kullanılamaz. Ayrıntılar: [LICENSE](LICENSE)

Yazı tipleri ve kullanılan açık kaynak kütüphaneler kendi lisanslarına tabidir. Haber içerikleri yayıncılarına aittir; TechPulse yalnızca özetler ve kaynağa bağlantı verir.
