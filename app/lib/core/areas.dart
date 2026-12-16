import 'format.dart';

/// Uygulamanın on iki alanı ve her alanın alt başlıkları (Keşfet → alan sayfasındaki sekmeler).
/// Kimlikler veri hattıyla (pipeline/src/areas.ts) aynıdır.
enum Area {
  ai('Yapay Zeka'),
  security('Siber Güvenlik'),
  software('Web ve Yazılım'),
  mobile('Mobil Geliştirme'),
  embedded('Gömülü ve Donanım'),
  cloud('Bulut ve DevOps'),
  data('Veri Bilimi'),
  gamedev('Oyun Geliştirme'),
  os('İşletim Sistemleri'),
  network('Ağ ve İnternet'),
  programming('Programlama'),
  business('İş ve Kurumsal Teknoloji');

  const Area(this.label);

  final String label;

  static Area? fromId(Object? id) => Area.values.where((a) => a.name == id).firstOrNull;

  /// Yedek dosyalarındaki alan adından alan. Eski yedeklerde ad düzeltme işaretlidir ("Yapay Zekâ") ya da "&" ile
  /// yazılmıştır ("Web & Yazılım"); hepsi tanınır.
  static Area? fromLabel(Object? label) {
    if (label is! String) return null;
    final plain = plainTr(label.trim()).replaceAll(' & ', ' ve ');
    return Area.values.where((a) => a.label == plain).firstOrNull;
  }

  /// İlgi alanı seçimi, filtre ve bildirim sırası (prototipteki `allTopics`).
  static const List<Area> topicOrder = [
    ai,
    security,
    software,
    programming,
    mobile,
    os,
    network,
    embedded,
    cloud,
    data,
    business,
    gamedev,
  ];

  /// Keşfet'teki iki sütunlu alan ızgarasının sırası.
  static const List<Area> exploreOrder = [
    software,
    mobile,
    ai,
    data,
    security,
    cloud,
    programming,
    os,
    network,
    business,
    gamedev,
    embedded,
  ];

  /// İlk açılıştaki ilgi alanları.
  static const List<Area> defaultInterests = [ai, security, software];

  List<Subtopic> get subtopics => kSubtopics[this]!;
}

class Subtopic {
  const Subtopic(this.name, this.desc);

  final String name;
  final String desc;
}

const Map<Area, List<Subtopic>> kSubtopics = {
  Area.ai: [
    Subtopic(
      'Modeller',
      'Yeni yapay zeka modellerinin duyuruları, sürümleri, yetenekleri, fiyatları ve erişim koşulları.',
    ),
    Subtopic(
      "Benchmark'lar",
      'Modellerin ölçüldüğü benchmark testleri, liderlik tabloları ve modellerin karşılaştırma sonuçları.',
    ),
    Subtopic(
      'Veri Setleri',
      'Yapay zeka eğitimi ve değerlendirmesi için yayımlanan veri setleri ve eğitim verisi tartışmaları.',
    ),
    Subtopic(
      'Araçlar',
      'Kod asistanları, ajanlar, SDK’lar, yapay zeka uygulamaları ve yerelde model çalıştırma araçları.',
    ),
    Subtopic(
      'Araştırmalar',
      'Araştırma makaleleri, laboratuvarlardan yeni yöntemler ve yapay zeka alanındaki akademik bulgular.',
    ),
  ],
  Area.security: [
    Subtopic(
      'CVE ve Exploit',
      'Yeni güvenlik açıkları, yamaları, sıfır gün açıkları ve yayımlanan exploit’ler hakkındaki haberler.',
    ),
    Subtopic(
      'Aktif Tehditler',
      'Süren saldırılar, fidye yazılımı ve APT kampanyaları, veri ihlalleri ve aktif olarak istismar edilen açıklar.',
    ),
    Subtopic(
      'Tespit Kuralları',
      'Sigma, YARA ve Snort/Suricata kuralları, saldırı göstergeleri (IOC) ve tehdit avcılığı teknikleri.',
    ),
    Subtopic(
      'Güvenlik Araçları',
      'Güvenlik tarayıcıları, analiz ve sızma testi araçları ile açık kaynak güvenlik projelerindeki yenilikler.',
    ),
  ],
  Area.software: [
    Subtopic(
      "Framework'ler",
      'React, Next.js, Vue, Angular, Django, Laravel ve Spring gibi çatıların yenilikleri ve karşılaştırmaları.',
    ),
    Subtopic(
      'Paketler',
      'npm, PyPI ve crates.io gibi paket ekosistemleri, paket yöneticileri ve popüler kütüphaneler.',
    ),
    Subtopic(
      'Geliştirici Araçları',
      'Editörler ve IDE’ler, derleyiciler, Git, test ve hata ayıklama araçları ile komut satırı araçları.',
    ),
    Subtopic(
      'Breaking Changes',
      'Uyumsuz değişiklikler, kaldırılan API’ler, destek sonu tarihleri ve geçiş rehberleri.',
    ),
    Subtopic('Web Standartları', 'W3C, WHATWG ve TC39’dan yeni HTML, CSS ve JavaScript özellikleri; tarayıcı desteği.'),
  ],
  Area.mobile: [
    Subtopic(
      "SDK'lar",
      'Android ve iOS SDK’ları, Jetpack, SwiftUI, Flutter ve React Native gibi çatılardaki yenilikler.',
    ),
    Subtopic('Paketler', 'pub.dev, CocoaPods, Swift Package Manager ve Gradle ekosistemindeki kütüphaneler.'),
    Subtopic(
      'Mağaza Kuralları',
      'App Store ve Google Play politikaları, inceleme kuralları, komisyonlar ve zorunlu geçiş tarihleri.',
    ),
    Subtopic('Performans', 'Açılış süresi, bellek, pil ve kare hızı; mobil uygulamaları hızlandırma teknikleri.'),
    Subtopic(
      'Breaking Changes',
      'Yeni Android ve iOS sürümlerindeki davranış değişiklikleri, kaldırılan API’ler ve geçiş rehberleri.',
    ),
  ],
  Area.embedded: [
    Subtopic(
      'Mikrodenetleyiciler',
      'ESP32, STM32, RP2040, Arduino ve nRF gibi mikrodenetleyiciler, geliştirme kartları ve SDK’ları.',
    ),
    Subtopic(
      'RTOS ve Firmware',
      'Zephyr ve FreeRTOS gibi gerçek zamanlı işletim sistemleri, gömülü Linux, firmware ve OTA güncellemeleri.',
    ),
    Subtopic('Protokoller', 'Matter, Zigbee, BLE, LoRaWAN, MQTT, CAN ve USB gibi bağlantı ve iletişim protokolleri.'),
    Subtopic(
      'Donanım Araçları',
      'Osiloskop, mantık analizörü, JTAG hata ayıklayıcı, KiCad gibi PCB araçları ve geliştirme kitleri.',
    ),
    Subtopic(
      'Errata ve Güvenlik',
      'Silikon hataları (errata), yan kanal saldırıları, firmware açıkları ve kusur nedeniyle geri çağrılan donanımlar.',
    ),
  ],
  Area.cloud: [
    Subtopic('Kubernetes', 'Kubernetes, Docker, Helm ve service mesh ekosistemi ile yönetilen Kubernetes servisleri.'),
    Subtopic('IaC ve Otomasyon', 'Terraform, OpenTofu, Pulumi ve Ansible ile kod olarak altyapı ve otomasyon.'),
    Subtopic('CI/CD Araçları', 'GitHub Actions, GitLab CI, Jenkins, Argo CD ve Flux gibi derleme ve dağıtım araçları.'),
    Subtopic(
      'Bulut Servisleri',
      'AWS, Azure, Google Cloud ve Cloudflare’in yeni servisleri, fiyat değişiklikleri ve kapanan hizmetler.',
    ),
    Subtopic(
      'Kesintiler ve Güvenlik',
      'Bulut ve platform kesintileri, kök neden analizleri, izleme ve gözlemlenebilirlik, bulut güvenliği.',
    ),
  ],
  Area.data: [
    Subtopic(
      'Veri Kaynakları',
      'Yeni yayımlanan açık veri setleri, açık veri portalları, resmi istatistikler ve veri API’leri.',
    ),
    Subtopic(
      'Veri Mühendisliği',
      'Spark, Kafka, Airflow, dbt ve lakehouse; veri hatları, veri ambarları ve veri modelleme.',
    ),
    Subtopic(
      'Kütüphaneler',
      'pandas, Polars, NumPy, scikit-learn, PyTorch ve DuckDB gibi veri bilimi kütüphanelerindeki yenilikler.',
    ),
    Subtopic(
      'İstatistik ve Deney',
      'A/B testleri, hipotez testi, nedensel çıkarım ve tahmin yöntemleri; deney takibi.',
    ),
    Subtopic('Görselleştirme', 'Matplotlib, Plotly ve D3 ile Power BI ve Tableau gibi araçlarla veri görselleştirme.'),
  ],
  Area.gamedev: [
    Subtopic(
      'Oyun Motorları',
      'Unity, Unreal, Godot ve Bevy gibi oyun motorlarının yenilikleri, lisans ve fiyat değişiklikleri.',
    ),
    Subtopic(
      'Grafik ve Shader',
      'Shader programlama, ışın izleme, DLSS ve FSR ile Vulkan ve DirectX gibi grafik API’leri.',
    ),
    Subtopic(
      'Fizik ve AI',
      'Fizik motorları, çarpışma ve simülasyon; NPC davranışı, yol bulma ve oyunlarda yapay zeka.',
    ),
    Subtopic(
      'Asset ve Araçlar',
      'Blender ve Houdini gibi içerik araçları, asset mağazaları, animasyon, ses ve seviye editörleri.',
    ),
    Subtopic(
      'Mağaza',
      'Steam, konsol ve mobil oyun mağazaları; satış listeleri, mağaza kuralları ve gelir payı haberleri.',
    ),
  ],
  Area.os: [
    Subtopic('Linux', 'Ubuntu, Fedora, Debian ve Arch gibi Linux dağıtımları, GNOME ve KDE masaüstleri, yeni sürümler.'),
    Subtopic('Windows', 'Windows 10 ve 11, Windows Server; yeni özellikler, Insider sürümleri ve aylık güncellemeler.'),
    Subtopic('macOS', 'Apple’ın masaüstü işletim sistemi macOS: yeni sürümler, özellikler ve Apple Silicon.'),
    Subtopic('Çekirdek ve Sürücüler', 'Linux ve diğer işletim sistemi çekirdekleri, sürücüler, dosya sistemleri ve bellek yönetimi.'),
    Subtopic('Sürümler ve Destek', 'Sürüm takvimleri, uzun süreli destek (LTS) sürümleri, destek sonu tarihleri ve yükseltmeler.'),
  ],
  Area.network: [
    Subtopic('Protokoller', 'IP, IPv6, BGP, DNS, TCP ve QUIC gibi internet protokolleri, IETF standartları ve yönlendirme.'),
    Subtopic('Ağ Donanımı', 'Yönlendiriciler, anahtarlar ve veri merkezi ağları; Cisco, Juniper ve Arista gibi üreticiler.'),
    Subtopic('Kablosuz ve Mobil', 'Wi-Fi 7, 5G, 6G ve uydu internet gibi kablosuz bağlantılar, operatörler ve spektrum.'),
    Subtopic('İnternet Altyapısı', 'Denizaltı kabloları, fiber, internet değişim noktaları, CDN’ler ve internet kesintileri.'),
    Subtopic('Ağ Yönetimi ve Güvenliği', 'Ağ otomasyonu ve izleme, SD-WAN, VPN, sıfır güven ağları ve DDoS saldırıları.'),
  ],
  Area.programming: [
    Subtopic('Dil Sürümleri', 'Python, Java, C++, C#, Go, Rust, TypeScript, Kotlin ve Swift gibi dillerin yeni sürümleri ve özellikleri.'),
    Subtopic('Derleyiciler ve Çalışma Ortamları', 'GCC, LLVM ve Clang gibi derleyiciler; CPython, JVM, .NET ve V8 gibi çalışma ortamları.'),
    Subtopic('Algoritmalar', 'Algoritmalar ve veri yapıları, karmaşıklık, rekabetçi programlama ve kodlama mülakatları.'),
    Subtopic('Kod Kalitesi', 'Temiz kod, test yazma, yeniden düzenleme (refactoring), tasarım desenleri ve kod incelemesi.'),
    Subtopic('Öğrenme', 'Programlamaya başlangıç, eğitim kaynakları, dil sıralamaları ve yazılımcı kariyeri.'),
  ],
  Area.business: [
    Subtopic('ERP ve CRM', 'SAP, Oracle, Microsoft Dynamics 365 ve Salesforce gibi kurumsal kaynak planlama ve müşteri ilişkileri yazılımları.'),
    Subtopic('İş Zekası ve Analitik', 'Power BI, Tableau ve Looker gibi iş zekası araçları, raporlama ve şirketlerde veri analitiği.'),
    Subtopic('Dijital Dönüşüm', 'Şirketlerin dijital dönüşüm projeleri, kurumsal yapay zeka kullanımı ve BT stratejisi.'),
    Subtopic('Süreç ve Otomasyon', 'RPA, süreç madenciliği, iş akışı araçları ve düşük kodlu (low-code) platformlar.'),
    Subtopic('Tedarik Zinciri ve Üretim', 'Tedarik zinciri ve lojistik yazılımları, akıllı fabrikalar, Endüstri 4.0 ve dijital ikiz.'),
  ],
};

/// Alan sayfasındaki sekme: "Tümü", alt başlıklar ve Siber Güvenlik'te "OWASP".
class HubTab {
  const HubTab._(this.name, this.desc, this.subtopic, {this.owasp = false});

  final String name;

  /// Sekmenin altındaki küçük bilgi kartının metni.
  final String desc;

  /// Alt başlık sekmesinde alt başlığın adı; "Tümü" ve "OWASP"ta null.
  final String? subtopic;
  final bool owasp;

  bool get all => subtopic == null && !owasp;
}

/// Bir alanın sekmeleri: önce "Tümü", sonra alt başlıklar (Siber Güvenlik'te en sonda "OWASP").
List<HubTab> hubTabs(Area area) => [
  HubTab._(
    'Tümü',
    '${area.label} alanındaki bütün haberler ve yazılar, en yeni en üstte olacak şekilde sıralanır.',
    null,
  ),
  for (final s in area.subtopics) HubTab._(s.name, s.desc, s.name),
  if (area == Area.security)
    const HubTab._(
      'OWASP',
      'Web uygulamalarındaki en kritik on güvenlik riskini sıralayan OWASP Top 10’un 2003’ten 2025’e kadar bütün sürümleri, her riskin kısa açıklamasıyla.',
      null,
      owasp: true,
    ),
];

/// [name] verilen alanın alt başlıklarından biri mi? Aynı ad iki alanda bulunabilir (ör. "Paketler" hem Web &
/// Yazılım'da hem Mobil Geliştirme'de): alt başlık her zaman alanıyla birlikte değerlendirilir.
bool isSubtopicOf(Area? area, String? name) =>
    area != null && name != null && kSubtopics[area]!.any((s) => s.name == name);
