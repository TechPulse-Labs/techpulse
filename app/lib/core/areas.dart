/// Uygulamanın sekiz alanı ve her alanın alt başlıkları (Keşfet → alan sayfasındaki sekmeler).
/// Kimlikler veri hattıyla (pipeline/src/areas.ts) aynıdır.
enum Area {
  ai('Yapay Zekâ'),
  security('Siber Güvenlik'),
  software('Web & Yazılım'),
  mobile('Mobil Geliştirme'),
  embedded('Gömülü & Donanım'),
  cloud('Bulut & DevOps'),
  data('Veri Bilimi'),
  gamedev('Oyun Geliştirme');

  const Area(this.label);

  final String label;

  static Area? fromId(Object? id) => Area.values.where((a) => a.name == id).firstOrNull;

  static Area? fromLabel(Object? label) => Area.values.where((a) => a.label == label).firstOrNull;

  /// İlgi alanı seçimi, filtre ve bildirim sırası (prototipteki `allTopics`).
  static const List<Area> topicOrder = [ai, security, software, mobile, embedded, cloud, data, gamedev];

  /// Keşfet'teki iki sütunlu alan ızgarasının sırası.
  static const List<Area> exploreOrder = [software, mobile, ai, data, security, cloud, gamedev, embedded];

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
      'Hugging Face’te öne çıkan yeni modeller, modelleri yerelde çalıştıran araçların son sürümleri ve model duyuruları bu sekmede.',
    ),
    Subtopic(
      'Kod Asistanları',
      'Claude Code, Copilot ve Cursor gibi kodlama ajanlarındaki yenilikleri ve açık kaynak kod asistanlarının son sürümlerini takip edebilirsiniz.',
    ),
    Subtopic(
      'Ajanlar',
      'Araç kullanan ve görev devreden yapay zekâ ajanları, MCP ve ajan çatılarındaki gelişmeler ile bu çatıların son sürümleri yer alır.',
    ),
    Subtopic(
      'Araştırma',
      'Günün en çok ilgi gören araştırma makaleleri Türkçe özetleriyle, laboratuvarların araştırma duyuruları ise haber olarak listelenir.',
    ),
    Subtopic(
      'Üretken Medya',
      'Görsel, video, ses ve müzik üreten yapay zekâ modelleri ve araçları (Sora, Veo, Midjourney, FLUX, ElevenLabs gibi) bu sekmede.',
    ),
    Subtopic(
      'Sektör & Politika',
      'Yapay zekâ şirketlerinin yatırımları ve iş birlikleri, AB Yapay Zekâ Yasası gibi düzenlemeler, telif davaları ve etik tartışmalar yer alır.',
    ),
  ],
  Area.security: [
    Subtopic(
      'CVE & Exploit',
      'Son günlerde yayımlanan kritik, yüksek ve orta seviyeli açıklar (CVSS puan eşiğini siz seçersiniz), CISA’nın aktif olarak sömürüldüğünü doğruladığı açıklar ve bu açıklara dair haberler bir arada.',
    ),
    Subtopic(
      'Aktif Saldırılar',
      'Fidye yazılımı, oltalama ve APT kampanyaları gibi süren saldırılar; saldırganın kullandığı teknik ve saldırının kök nedeniyle anlatılır.',
    ),
    Subtopic(
      'Tedarik Zinciri',
      'npm ve PyPI gibi paket depolarına ve CI/CD süreçlerine yönelik saldırılar ile tedarik zincirini koruyan araçların son sürümleri yer alır.',
    ),
    Subtopic(
      'Savunma',
      'Tespit ve müdahale yöntemleri, yeni savunma teknolojileri ve açık kaynak güvenlik araçlarının son sürümleri bu sekmede.',
    ),
    Subtopic(
      'Kriptografi',
      'Şifreleme algoritmaları ve protokolleri, kuantum sonrası kriptografi (ML-KEM, ML-DSA), TLS, sertifikalar ve anahtar yönetimi anlatılır.',
    ),
    Subtopic(
      'OT & Kritik Altyapı',
      'Endüstriyel kontrol sistemlerine (ICS/SCADA), enerji, su, sağlık ve ulaşım altyapılarına yönelik açıkları ve saldırıları takip edebilirsiniz.',
    ),
  ],
  Area.software: [
    Subtopic(
      'Frontend',
      'React, Vue ve Angular gibi arayüz çatılarındaki, tarayıcılardaki ve CSS’teki yenilikler ile bu araçların son sürümleri yer alır.',
    ),
    Subtopic(
      'Backend & DB',
      'Sunucu tarafı çatılar, JavaScript çalışma ortamları ve veritabanlarındaki gelişmeleri ve bunların son sürümlerini takip edebilirsiniz.',
    ),
    Subtopic(
      'Diller',
      'Python, TypeScript, Go, Rust, Java ve diğer dillerin yeni sürümleri, gelen dil özellikleri ve geliştirme araçları anlatılır.',
    ),
    Subtopic(
      'Mimari',
      'Sistem tasarımı, ölçekleme deneyimleri ve büyük şirketlerin mühendislik bloglarından çıkan dersler bu sekmede.',
    ),
    Subtopic(
      'İşletim Sistemleri',
      'Linux çekirdeği ve dağıtımları, Windows ve macOS güncellemeleri, sistem programlama ve sürücülerdeki gelişmeler bu sekmede.',
    ),
    Subtopic(
      'Geliştirici Araçları',
      'IDE’ler ve editörler, Git ve kod barındırma platformları, derleme, test ve hata ayıklama araçlarındaki yenilikler yer alır.',
    ),
  ],
  Area.mobile: [
    Subtopic(
      'Android',
      'Yeni Android sürümleri ve API değişiklikleri ile Kotlin ve Jetpack Compose gelişmeleri, son sürümleriyle birlikte yer alır.',
    ),
    Subtopic(
      'iOS',
      'iOS ve Xcode yeniliklerini, Swift ve SwiftUI gelişmelerini ve Apple platformlarının son sürümlerini takip edebilirsiniz.',
    ),
    Subtopic(
      'Cross-Platform',
      'Flutter, React Native, Kotlin Multiplatform ve .NET MAUI gibi çok platformlu çatıların haberleri ve son sürümleri bu sekmede.',
    ),
    Subtopic(
      'Mağaza',
      'App Store ve Google Play politikaları, inceleme ve ret süreçleri, komisyonlar ve zorunlu SDK geçiş tarihleri anlatılır.',
    ),
    Subtopic(
      'Cihazlar & Giyilebilir',
      'Yeni telefonlar, tabletler, akıllı saatler ve giyilebilir cihazlar; geliştiricileri ilgilendiren donanım özellikleriyle birlikte anlatılır.',
    ),
    Subtopic(
      'Tasarım & UX',
      'Mobil arayüz tasarımı, Material Design ve Apple’ın tasarım yönergeleri, erişilebilirlik ve kullanıcı deneyimi bu sekmede.',
    ),
  ],
  Area.embedded: [
    Subtopic(
      'Çipler',
      'İşlemci mimarileri, GPU ve NPU hızlandırıcılar, RISC-V ve çip tedarikindeki gelişmeler bu sekmede.',
    ),
    Subtopic(
      'MCU & Kartlar',
      'ESP32, STM32, Raspberry Pi ve Arduino gibi kartların ve geliştirme ortamlarının haberleri ile son sürümleri yer alır.',
    ),
    Subtopic(
      'Firmware',
      'Zephyr ve FreeRTOS gibi gerçek zamanlı işletim sistemleri, gömülü Linux ve güvenli güncelleme konuları son sürümlerle birlikte anlatılır.',
    ),
    Subtopic(
      'IoT',
      'Matter, Zigbee, BLE ve MQTT gibi bağlantı teknolojileri, akıllı ev platformları ve uç bilişimdeki gelişmeleri takip edebilirsiniz.',
    ),
    Subtopic(
      'Bilgisayar Donanımı',
      'Ekran kartları (GPU), işlemciler (CPU), RAM, SSD ve anakartlar; yeni ürünler, performans testleri ve fiyatlar bu sekmede.',
    ),
    Subtopic(
      'Savunma & Havacılık',
      'Savunma sanayii, havacılık ve uzay sistemlerindeki elektronik ve gömülü yazılım: insansız hava araçları, radar, uydu ve aviyonik.',
    ),
    Subtopic(
      'Otomotiv & Robotik',
      'Araç elektroniği ve yazılım tanımlı araçlar, otonom sürüş, robotlar ve endüstriyel otomasyondaki gelişmeleri takip edebilirsiniz.',
    ),
  ],
  Area.cloud: [
    Subtopic(
      'Bulut Servisleri',
      'AWS, Azure, Google Cloud ve Cloudflare’in yeni servisleri, fiyat değişiklikleri ve kapanan hizmetler bu sekmede.',
    ),
    Subtopic(
      'Docker & K8s',
      'Kubernetes, Docker ve konteyner ekosistemindeki gelişmeler ile bu araçların son sürümleri yer alır.',
    ),
    Subtopic(
      'CI/CD & Altyapı',
      'GitHub Actions ve GitLab gibi CI/CD sistemlerindeki, Terraform ve Ansible gibi altyapı kodu araçlarındaki yenilikleri takip edebilirsiniz.',
    ),
    Subtopic(
      'Kesinti & İzleme',
      'Büyük bulut ve geliştirici platformlarının son bir haftadaki kesintileri ile izleme ve gözlemlenebilirlik araçlarının son sürümleri bir arada.',
    ),
    Subtopic(
      'Ağ & Veri Merkezi',
      'Veri merkezi yatırımları ve enerji kullanımı, ağ altyapısı, CDN, DNS ve yeni bulut bölgeleri bu sekmede.',
    ),
    Subtopic(
      'Serverless & Platformlar',
      'Serverless ve edge çalıştırma ortamları, Vercel, Netlify ve Fly.io gibi geliştirici platformları ile platform mühendisliği yer alır.',
    ),
  ],
  Area.data: [
    Subtopic(
      'ML',
      'Klasik makine öğrenmesi, zaman serisi ve MLOps gelişmeleri ile ML kütüphanelerinin son sürümleri bu sekmede.',
    ),
    Subtopic(
      'Veri Setleri',
      'Hugging Face’te öne çıkan yeni veri setleri, neyi içerdikleri ve hangi işe yaradıklarıyla birlikte listelenir.',
    ),
    Subtopic(
      'Kütüphaneler',
      'pandas, Polars, NumPy ve DuckDB gibi veri kütüphanelerinin son sürümlerini ve yeniliklerini takip edebilirsiniz.',
    ),
    Subtopic(
      'ETL',
      'Spark, Kafka, Airflow, dbt ve Iceberg gibi veri mühendisliği araçlarının haberleri ve son sürümleri yer alır.',
    ),
    Subtopic(
      'Analitik & BI',
      'Veri analizi, iş zekâsı ve görselleştirme araçları (Power BI, Tableau, Looker), raporlama ve ürün analitiği anlatılır.',
    ),
    Subtopic(
      'Veri Platformları',
      'Snowflake, Databricks ve BigQuery gibi veri platformlarını, lakehouse mimarisini, veri kataloğu ve yönetişimini takip edebilirsiniz.',
    ),
  ],
  Area.gamedev: [
    Subtopic(
      'Motorlar',
      'Godot, Unity ve Unreal gibi oyun motorlarındaki yenilikler, lisans değişiklikleri ve son sürümler bu sekmede.',
    ),
    Subtopic(
      'Rendering',
      'Shader programlama, ışın izleme, DLSS ve FSR gibi görüntü teknolojileri ile grafik araçlarının son sürümleri anlatılır.',
    ),
    Subtopic(
      'PC & Konsol',
      'Steam, PlayStation, Xbox ve Nintendo platformlarının geliştirici programlarını ve mağaza kurallarındaki değişiklikleri takip edebilirsiniz.',
    ),
    Subtopic(
      'Mobil Oyun',
      'Mobil oyun pazarı, gelir modelleri, LiveOps ve oyuncu kazanımı ile Türkiye’deki mobil oyun stüdyoları yer alır.',
    ),
    Subtopic(
      'Popüler Oyunlar',
      'Steam’de çok satan ve en çok oynanan oyunlar ile yeni çıkan popüler oyunların haberleri: oyuncuların neyi sevdiğini buradan takip edebilirsiniz.',
    ),
    Subtopic(
      'Oyun Tasarımı',
      'Oyun ve seviye tasarımı, anlatı, bağımsız (indie) oyun geliştirme ve stüdyoların geliştirme hikâyeleri bu sekmede.',
    ),
  ],
};

/// Alan sayfasındaki sekme: "Tümü", alt başlıklar ve Siber Güvenlik'te "OWASP Top 10".
class HubTab {
  const HubTab._(this.name, this.desc, this.subtopic, {this.owasp = false, this.articles = false});

  final String name;
  final String desc;

  /// Alt başlık sekmesinde alt başlığın adı; "Tümü", "Yazılar" ve "OWASP Top 10"da null.
  final String? subtopic;
  final bool owasp;

  /// "Yazılar": alandaki blog yazıları, rehberler, incelemeler ve mühendislik yazıları.
  final bool articles;

  bool get all => subtopic == null && !owasp && !articles;
}

/// Bir alanın sekmeleri: önce "Tümü" ve "Yazılar", sonra alt başlıklar.
List<HubTab> hubTabs(Area area) => [
  HubTab._(
    'Tümü',
    '${area.label} alanındaki bütün haberler ve yazılar, en yeni en üstte olacak şekilde sıralanır.',
    null,
  ),
  HubTab._(
    'Yazılar',
    '${area.label} alanında yazılmış blog yazıları, rehberler, incelemeler ve mühendislik yazıları; uzman yazarlardan ve geliştirici topluluklarından (DEV, Medium ve şirket blogları).',
    null,
    articles: true,
  ),
  for (final s in area.subtopics) HubTab._(s.name, s.desc, s.name),
  if (area == Area.security)
    const HubTab._(
      'OWASP Top 10',
      'Web uygulamalarındaki en kritik on güvenlik riskini sıralayan OWASP Top 10’un 2003’ten 2025’e kadar bütün sürümleri, her riskin kısa açıklamasıyla.',
      null,
      owasp: true,
    ),
];

/// Alt başlığın bağlı olduğu alan (adlar alanlar arasında benzersizdir).
Area? areaOfSubtopic(String? name) {
  if (name == null) return null;
  for (final entry in kSubtopics.entries) {
    if (entry.value.any((s) => s.name == name)) return entry.key;
  }
  return null;
}
