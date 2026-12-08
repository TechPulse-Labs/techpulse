<div align="center">

<img src="docs/icon.png" width="96" alt="TechPulse uygulama ikonu">

# TechPulse

**Teknoloji gündemi, küresel kaynaklardan Türkçe.**

Yapay zekâ, siber güvenlik, yazılım, mobil, donanım, bulut, veri ve oyun geliştirme dünyasındaki gelişmeleri takip eden, her haberi kısa bir Türkçe özet ve altında daha derin bir teknik anlatımla sunan Android uygulaması.

[**APK'yı indir**](https://github.com/TechPulse-Labs/techpulse/releases/latest) · [Kurulum rehberi](docs/KURULUM.md) · [Nasıl çalışır?](#nasıl-çalışır) · [Kaynaktan derleme](#kaynaktan-derleme)

[![Uygulama](https://github.com/TechPulse-Labs/techpulse/actions/workflows/app.yml/badge.svg)](https://github.com/TechPulse-Labs/techpulse/actions/workflows/app.yml)
[![Veri hattı](https://github.com/TechPulse-Labs/techpulse/actions/workflows/data.yml/badge.svg)](https://github.com/TechPulse-Labs/techpulse/actions/workflows/data.yml)

<br>

<img src="docs/screenshots/hero.webp" width="860" alt="TechPulse akış, haber ve Keşfet ekranları">

</div>

## Neden TechPulse?

Teknolojide önemli olan gelişmelerin çoğu İngilizce yayımlanıyor ve şirket blogları, güvenlik bültenleri, araştırma akışları ve haber siteleri arasında dağılmış durumda. Gündemi takip etmek, onlarca yere bakmayı ve uzun metinleri ikinci bir dilde okumayı gerektiriyor.

TechPulse bu okumayı sizin yerinize yapar. Saatte bir, 180'den fazla yayıncı akışından ve Hacker News, Hugging Face, GitHub, NVD ve CISA gibi kaynaklardan yeni haberleri toplar, her biri için özgün bir Türkçe özet yazar ve telefonunuza getirir. Her haber yayıncısına bağlantı verir; asıl metne her zaman ulaşabilirsiniz.

Uygulama yazılımcılar, mühendislik öğrencileri ve teknolojiyi Türkçe takip etmek isteyen herkes için geliştirildi.

## İndirme ve kurulum

TechPulse, GitHub Releases üzerinden APK olarak dağıtılır; Google Play'de yer almaz.

1. Android telefonunuzda [son sürüm sayfasını](https://github.com/TechPulse-Labs/techpulse/releases/latest) açın.
2. **Assets** bölümünden **`TechPulse.apk`** dosyasını indirin (yaklaşık 22 MB).
3. İnen dosyayı açın. Android bu kaynaktan uygulama yükleme izni isterse tarayıcınıza ya da dosya yöneticinize izin verin.
4. **Yükle**'ye dokunun. Uygulama Play Store'dan gelmediği için Google Play Protect uyarı gösterebilir; **Yine de yükle**'yi seçin.
5. TechPulse'u açın, takip etmek istediğiniz alanları seçin ve okumaya başlayın.

Yeni sürümler eskisinin üzerine kurulur; kaydettiğiniz haberler ve notlarınız silinmez. Eski 32 bit telefonlarda aynı sayfadaki **`TechPulse-32bit.apk`** dosyasını kullanın.

Sorun giderme dahil adım adım rehber: [docs/KURULUM.md](docs/KURULUM.md)

## Özellikler

### İlgi alanlarınıza göre şekillenen akış

- İlk açılışta sekiz alan arasından seçim yapın: Yapay Zekâ, Siber Güvenlik, Web & Yazılım, Mobil Geliştirme, Gömülü & Donanım, Bulut & DevOps, Veri Bilimi ve Oyun Geliştirme.
- **Sizin İçin** yalnızca seçtiğiniz alanları, **Tümü** ise yayımlanan her şeyi en yeniden eskiye gösterir.
- Zamana göre (son 1 saatten son 1 yıla kadar) filtreleyin; önerilen, yeniden eskiye ya da eskiden yeniye sıralayın. Önerilen sıralama haberin önemini, topluluk ilgisini ve yeniliğini birlikte değerlendirir.
- Aşağı çekerek yenileyin ya da logoya dokunarak sayfanın başına dönün.

### İki derinlikte okunabilen haberler

- Her haber çerçeveli bir **Özet** ve olayın nedenini anlatan **Olayın Arka Planı** bölümüyle açılır.
- Tek dokunuşla **Temel** (sade anlatım) ve **Teknik** (mühendislik ayrıntısı) okuma modları arasında geçiş yapın.
- Metindeki teknik kavramlara dokunulabilir. **Kavram Rehberi** kartı kavramı açıklar, Türkçe karşılığını verir ve pratikte ne işe yaradığını anlatır. Yerleşik sözlük, haberde işaretlenmemiş olsa bile TLS, API, ML‑KEM gibi yaygın kavramları tanır.
- Okuma ilerleme çubuğu, sonda benzer haberler ve isterseniz kaynağın İngilizce başlığı.

### Keşfet ve alan sayfaları

- Uygulamanın tamamında **arama**: haberler, yazılar, modeller, makaleler, güvenlik açıkları, yazılım sürümleri, veri setleri, oyunlar, bulut kesintileri ve OWASP riskleri.
- **Bu Hafta Ne Değişti?** kartı, seçtiğiniz alanlarda son yedi günü özetler.
- Şu an popüler haberler ve gündemdeki konular.
- Her alanın altı alt başlıklı kendi sayfası ve güncel veri bölümleri vardır, örneğin:
  - **Yapay Zekâ:** Hugging Face'te öne çıkan modeller ve günün en çok konuşulan araştırma makaleleri
  - **Siber Güvenlik:** CVSS eşiği ayarlanabilen yeni NVD açıkları, CISA'nın aktif olarak sömürülen açıklar listesi ve 2003'ten 2025'e OWASP Top 10'un bütün sürümleri
  - **Bulut & DevOps:** büyük bulut sağlayıcılarının durum sayfalarından son kesintiler
  - **Oyun Geliştirme:** Steam'in çok satanları ve en çok oynanan oyunları
  - Her alt başlığın takip ettiği dil, çatı ve araçların son kararlı sürümleri

### Kaydedilenler ve çalışma notları

- İstediğiniz haberi kaydedin; kaydedilen haberler internetsiz de açılır.
- Habere en fazla 100 kelimelik kişisel not ekleyin ya da okurken paragrafların yanına satır arası notlar bırakın.
- Kaydedilenlerde başlık ve not metninde arayın, filtreleyin, sola kaydırarak silin.
- Kaydedilenleri JSON yedeği (yeni telefona aktarmak için) ya da okunabilir bir PDF not arşivi olarak dışa aktarın, yedek dosyasından geri yükleyin.

### Bildirimler ve paylaşım

- Seçtiğiniz alanlardaki yeni haberler telefonunuza bildirim olarak gelir. Uygulama arka planda yaklaşık yarım saatte bir yeni haber olup olmadığına bakar; bildirimleri Android ayarlarından kapatabilirsiniz.
- Haberi doğrudan WhatsApp, Instagram, SMS ya da Telegram ile paylaşın. Paylaşılan bağlantı, uygulaması olan kişide haberi TechPulse'ta açar; olmayan kişide haberin özetini ve indirme düğmesini gösteren bir web sayfası açılır.

### Kişiselleştirme ve gizlilik

- Açık, koyu ya da sistem teması, üç yazı boyutu ve selamlamada kullanılan isteğe bağlı bir isim.
- **Hesap yok, takip yok.** İlgi alanlarınız, kaydettikleriniz, notlarınız ve okuma geçmişiniz yalnızca telefonunuzda saklanır. Uygulamada hiçbir API anahtarı bulunmaz ve sizinle ilgili hiçbir bilgi sunucuya gönderilmez.
- Uygulamanın ne kadar yer kapladığını Ayarlar'dan görebilir, telefondaki bütün verileri silebilirsiniz.

## Ekran görüntüleri

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/onboarding.webp" width="200" alt="Tanıtım ekranı"><br><sub>Tanıtım</sub></td>
    <td align="center"><img src="docs/screenshots/feed.webp" width="200" alt="Akış"><br><sub>Akış</sub></td>
    <td align="center"><img src="docs/screenshots/article.webp" width="200" alt="Özetiyle haber sayfası"><br><sub>Haber</sub></td>
    <td align="center"><img src="docs/screenshots/glossary.webp" width="200" alt="Kavram Rehberi kartı"><br><sub>Kavram Rehberi</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/explore.webp" width="200" alt="Keşfet"><br><sub>Keşfet ve haftalık özet</sub></td>
    <td align="center"><img src="docs/screenshots/search.webp" width="200" alt="Arama sonuçları"><br><sub>Arama</sub></td>
    <td align="center"><img src="docs/screenshots/models.webp" width="200" alt="Öne çıkan yapay zekâ modelleri"><br><sub>Yapay zekâ modelleri</sub></td>
    <td align="center"><img src="docs/screenshots/security.webp" width="200" alt="CVSS filtreli yeni güvenlik açıkları"><br><sub>Güvenlik açıkları</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/owasp.webp" width="200" alt="OWASP Top 10"><br><sub>OWASP Top 10</sub></td>
    <td align="center"><img src="docs/screenshots/saved-note.webp" width="200" alt="Çalışma notu ekleme"><br><sub>Çalışma notu</sub></td>
    <td align="center"><img src="docs/screenshots/share.webp" width="200" alt="Paylaşım penceresi"><br><sub>Paylaşım</sub></td>
    <td align="center"><img src="docs/screenshots/backup.webp" width="200" alt="Tutulan veri ve yedekleme"><br><sub>Yedekleme</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/dark-feed.webp" width="200" alt="Koyu temada akış"><br><sub>Koyu tema</sub></td>
    <td align="center"><img src="docs/screenshots/dark-article.webp" width="200" alt="Koyu temada haber"><br><sub>Özet ve arka plan</sub></td>
    <td align="center"><img src="docs/screenshots/dark-security.webp" width="200" alt="Koyu temada Siber Güvenlik sayfası"><br><sub>Siber Güvenlik</sub></td>
    <td align="center"><img src="docs/screenshots/dark-settings.webp" width="200" alt="Koyu temada Ayarlar"><br><sub>Ayarlar</sub></td>
  </tr>
</table>

<sub>Ekran görüntüleri her derlemede testler tarafından üretilir; bu yüzden uygulamanın güncel sürümüyle her zaman aynıdır.</sub>

## Nasıl çalışır?

TechPulse'un ayrı bir sunucusu yoktur. GitHub Actions'ta zamanlanmış bir veri hattı içeriği hazırlar ve GitHub Pages'te statik JSON olarak yayımlar; uygulama bu dosyaları okur.

```
Yayıncı akışları (RSS/Atom), Hacker News, Hugging Face, GitHub, NVD, CISA KEV,
Steam, bulut durum sayfaları, endoflife.date
        │  saatte bir
        ▼
Veri hattı · GitHub Actions · Node.js + TypeScript  (pipeline/)
  topla → temizle → tekilleştir → alanlara ayır → kaynak sayfayı oku
  → yapay zekâ editörü Türkçe başlık, özet ve ayrıntılı anlatımı yazar
  → şemaya göre doğrula → 21 günlük arşivi güncelle
        │
        ▼
GitHub Pages · statik JSON API  (v1/news.json, cves.json, releases.json, weekly.json, …)
  ve Open Graph önizlemeli paylaşım sayfaları (/h/<kimlik>)
        │  HTTPS
        ▼
Flutter uygulaması  (app/)
  önce önbellek, sonra ağ · internetsiz çalışma · kişisel veriler telefondaki SQLite'ta
```

**Yapay zekâ editörü.** Veri hattı her yeni haberde yayıncının sayfasını okur ve bir dil modelinden yapılandırılmış bir yanıt ister: Türkçe başlık, özet, metnin sade ve teknik sürümleri, olayın arka planı ve kavram kartları. Depoda hangi API anahtarı tanımlıysa ona göre Google Gemini ya da Anthropic Claude kullanılır. Anahtar yoksa akış durmaz; açık kaynaklı OPUS‑MT çeviri modeline geçilir. Her haber bir kez yazılır ve sonraki çalışmalarda yeniden kullanılır; doğrulamadan geçmeyen hiçbir kayıt uygulamaya ulaşmaz.

**Dayanıklılık.** Her kaynak ayrı ayrı okunur; bir akışın bozulması diğerlerini durdurmaz. Editör bir haberi yazamazsa haber kısa özetiyle yayımlanır ve bir sonraki saatlik çalışmada yeniden denenir. Telefonda son indirilen veriler bağlantı yokken de açılır.

**Telif.** TechPulse haberleri kopyalamaz. Kendi özetini yazar, yayıncıyı her zaman belirtir ve asıl habere bağlantı verir.

**Uygulama bağlantıları.** [TechPulse-Labs/techpulse-labs.github.io](https://github.com/TechPulse-Labs/techpulse-labs.github.io) deposu Android'in `assetlinks.json` dosyasını barındırır; böylece paylaşılan `techpulse-labs.github.io/techpulse/h/…` bağlantıları doğrudan uygulamada açılır.

## Kullanılan teknolojiler

| Katman | Teknolojiler |
|---|---|
| Mobil uygulama | Flutter 3.47, Dart, Riverpod 3 (durum yönetimi), dio (ağ), sqflite (yerel veritabanı), shared_preferences, cached_network_image |
| Cihaz özellikleri | WorkManager (arka plan denetimi), flutter_local_notifications, Android App Links, `pdf` ve `file_picker` (yedekleme) |
| Tasarım | Açık ve koyu paletleriyle özel tasarım sistemi; Inter, Newsreader ve JetBrains Mono yazı tipleri; özel çizgi simgeler |
| Veri hattı | Node.js 24, TypeScript, Mozilla Readability, fast-xml-parser, linkedom |
| Yapay zekâ ve çeviri | Google Gemini veya Anthropic Claude (yapılandırılmış çıktı), yedek olarak OPUS‑MT (Python, Hugging Face Transformers) |
| Barındırma ve CI | GitHub Actions (saatlik veri hattı, derleme, testler, emülatör denemesi, yayın), GitHub Pages (JSON API) |

## Proje yapısı

```
app/                  Flutter uygulaması
  lib/
    core/             tema, alanlar, kavram sözlüğü, ayarlar, biçimlendirme
    data/             modeller, depo (önce önbellek, sonra ağ), SQLite, yedekleme
    state/            Riverpod sağlayıcıları, akış sıralaması, arama
    ui/               ekranlar: akış, haber, keşfet, kaydedilenler, ayarlar, tanıtım
    background/       arka plan denetimi ve bildirimler
  test/               birim ve arayüz testleri, ekran görüntüsü testleri
pipeline/             veri hattı
  src/sources/        her kaynak türü için bir modül (RSS, Hacker News, Hugging Face, GitHub, NVD, …)
  src/                sınıflandırma, yapay zekâ editörü, doğrulama, haftalık özet, paylaşım sayfaları
  mt/                 OPUS-MT çeviri yedeği (Python)
  test/
tools/                platform ayarları, emülatör denemesi, CI betikleri
docs/                 kurulum rehberi ve ekran görüntüleri
.github/workflows/    data.yml (saatlik veri), app.yml (derleme ve yayın), sources-check.yml
```

## Kaynaktan derleme

### Gereksinimler

- Flutter 3.47 (stable), Android SDK ve Java 17
- Veri hattı için Node.js 22.18 veya üstü (CI'da Node.js 24 kullanılır)

### Uygulamayı çalıştırma

```bash
cd app
flutter pub get
flutter run
```

Uygulama varsayılan olarak `https://techpulse-labs.github.io/techpulse/v1/` adresindeki veriyi okur. Kendi veri hattınızı kullanmak için:

```bash
flutter run --dart-define=API_BASE_URL=https://<kullanici-adi>.github.io/<depo>/v1/
```

CI'daki gibi işlemci mimarisine göre ayrılmış yayın APK'sı derlemek için:

```bash
flutter build apk --release --split-per-abi
```

### Veri hattını yerelde çalıştırma

```bash
cd pipeline
npm ci
npm test
MT_DISABLED=1 OUT_DIR=dist npm start
```

API anahtarı olmadan da veri hattı veriyi toplar ve yayımlar; metinler bu durumda özgün İngilizce hâliyle kalır. Yapay zekâ editörünü açmak için `GEMINI_API_KEY` ya da `ANTHROPIC_API_KEY` tanımlayın. Bütün ortam değişkenleri [`pipeline/src/index.ts`](pipeline/src/index.ts) dosyasının başında açıklanmıştır.

### Testler

```bash
cd app && flutter analyze && flutter test --exclude-tags screenshots
cd pipeline && npm test && npm run typecheck
```

`main` dalına gelen her değişiklikte kod analizi ve bütün testler çalışır, iki temada ekran görüntüleri üretilir, APK'lar derlenir, yayın APK'sı bir Android emülatörüne kurulup ana ekranlar gezilerek çökme olup olmadığı kontrol edilir ve ancak bunlardan sonra [Releases](https://github.com/TechPulse-Labs/techpulse/releases/latest) sayfasına yüklenir.

## Ekip

TechPulse, **İstanbul Beykent Üniversitesi** **Mobil Uygulama Programlama** dersinin dönem projesi olarak geliştirildi.

- **Esma Nur Yıldızhan** · [@esmanuryildizhan](https://github.com/esmanuryildizhan)
- **Zeynep Yaren Dalgıç** · [@ZeynepYarend](https://github.com/ZeynepYarend)

Ders sorumlusu: Fuat Candan

## Lisans

<!-- TODO: Proje herkese açılmadan önce bir lisans seçilip (örneğin MIT) LICENSE dosyası eklenmeli. -->
Lisans henüz belirlenmedi. Haber içerikleri yayıncılarına aittir; TechPulse yalnızca özetler ve bağlantı verir. Yazı tipleri SIL Open Font License ile birlikte dağıtılır (bkz. `app/assets/fonts/`).
