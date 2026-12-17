# TechPulse: Mimari ve geliştirme

Bu belge uygulamanın arka planda nasıl çalıştığını, kullanılan teknolojileri ve projenin nasıl derlenip test edildiğini anlatır. Uygulamayı kullanmak için [README](../README.md) yeterlidir.

## Genel bakış

TechPulse'un ayrı bir sunucusu yoktur. GitHub Actions'ta zamanlanmış bir veri hattı içeriği hazırlar ve GitHub Pages'te statik JSON olarak yayımlar; uygulama bu dosyaları okur.

```
Yayıncı akışları (RSS/Atom), Hacker News, Hugging Face, GitHub, NVD, CISA KEV, CVE.org,
Steam, bulut durum sayfaları, endoflife.date
        │  saatte bir
        ▼
Veri hattı · GitHub Actions · Node.js + TypeScript  (pipeline/)
  topla → temizle → tekilleştir → alanlara ayır → kaynak sayfayı oku
  → yapay zekâ editörü Türkçe başlık, özet ve ayrıntılı anlatımı yazar
  → şemaya göre doğrula → 30 günlük arşivi ve bir yıllık kart arşivini (aylık dosyalar) güncelle
        │
        ▼
GitHub Pages · statik JSON API  (v1/news.json, cves.json, releases.json, weekly.json, …)
  ve Open Graph önizlemeli paylaşım sayfaları (/h/<kimlik>)
        │  HTTPS
        ▼
Flutter uygulaması  (app/)
  önce önbellek, sonra ağ · internetsiz çalışma · kişisel veriler telefondaki SQLite'ta
```

**Yapay zekâ editörü.** Veri hattı her yeni haberde yayıncının sayfasını okur ve bir dil modelinden yapılandırılmış bir yanıt ister: Türkçe başlık, özet, metnin sade ve teknik sürümleri, olayın arka planı ve kavram kartları. Depoda hangi API anahtarı tanımlıysa ona göre Google Gemini ya da Anthropic Claude kullanılır. Gemini'de sırayla Gemini 3.5 Flash-Lite ve Gemini 3.1 Flash-Lite çalışır; bu iki modelin günlük kotası dar olduğu için her çalışma, payları bitince Google'ın açık modeli Gemma 4 ile sürer. Gemma'nın dakikalık belirteç sınırı düşük olduğundan istekler bu sınıra göre aralıklanır (`pipeline/src/llm.ts`). Anahtar yoksa akış durmaz; açık kaynaklı OPUS‑MT çeviri modeline geçilir. Her haber bir kez yazılır ve sonraki çalışmalarda yeniden kullanılır; doğrulamadan geçmeyen hiçbir kayıt uygulamaya ulaşmaz.

**Kritik açık uyarıları.** Siber Güvenlik alanının "CVE ve Exploit" sekmesinde, son 7 günde CISA KEV kataloğuna eklenen (saldırılarda kullanıldığı doğrulanan) açıklar ve son 3 günde NVD'de yayımlanan CVSS 9.0+ açıklar haber kartı olarak yer alır. Etkilenen ürün, sürümler ve yama bilgisi CVE.org kaydından okunur; kart açığın künyesini, etkilenen teknolojiyi, yama durumunu ve önerilen adımları gösterir. Türkçe metni yapay zekâ editörü tek toplu istekle yazar; kota yoksa kalıp metin kullanılır (`pipeline/src/alerts.ts`). Uyarı kartı maildeki bülten biçimindedir: giriş paragrafı, Açık Bilgileri (CVE Kodu, Açık Adı, Risk Seviyesi, Etkilenen Teknolojiler, Güvenlik Yaması), Önerilen Önlemler ve Teknik Ayrıntılar.

**Güvenlik açığı bülteni.** Aynı sekmenin üstünde, son 3 günde yayımlanan CVSS 7.0+ ve son 2 günde yayımlanan 4.0-6.9 açıkların listesi vardır (`cves.json`). Kullanıcı 9.0+ / 7.0+ / 4.0+ eşiklerinden birini seçer (varsayılan 7.0+, telefonda saklanır). NVD süzgeçsiz taranır; her çalışmada en önemli 150 kaydın CVE.org bilgileri okunur ve sonraki yayınlara taşınır. Her açığın Türkçe bülten metni veri hattında kurulur (`cveBulletin`); haber kartı olan uyarılarda yapay zekânın yazdığı metin kullanılır.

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

API anahtarı olmadan da veri hattı veriyi toplar ve yayımlar; metinler bu durumda özgün İngilizce hâliyle kalır. Yapay zekâ editörünü açmak için `GEMINI_API_KEY` ya da `ANTHROPIC_API_KEY` tanımlayın. Bütün ortam değişkenleri [`pipeline/src/index.ts`](../pipeline/src/index.ts) dosyasının başında açıklanmıştır.

### Testler

```bash
cd app && flutter analyze && flutter test --exclude-tags screenshots
cd pipeline && npm test && npm run typecheck
```

`main` dalına gelen her değişiklikte kod analizi ve bütün testler çalışır, iki temada ekran görüntüleri üretilir, APK'lar derlenir, yayın APK'sı bir Android emülatörüne kurulup ana ekranlar gezilerek çökme olup olmadığı kontrol edilir ve ancak bunlardan sonra [Releases](https://github.com/TechPulse-Labs/techpulse/releases/latest) sayfasına yüklenir.

Yazı tipleri (Inter, Newsreader, JetBrains Mono) SIL Open Font License ile dağıtılır; lisans metinleri `app/assets/fonts/` klasöründedir.
