/// Uygulamanın sekiz alanı ve her alanın dört alt başlığı (Keşfet → alan sayfasındaki sekmeler).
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
  ],
  Area.security: [
    Subtopic(
      'CVE & Exploit',
      'Son yedi günde yayımlanan kritik açıklar (CVSS 9 ve üzeri), CISA’nın aktif olarak sömürüldüğünü doğruladığı açıklar ve bu açıklara dair haberler bir arada.',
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
  ],
};

/// Alan sayfasındaki sekme: "Tümü", alt başlıklar ve Siber Güvenlik'te "OWASP Top 10".
class HubTab {
  const HubTab._(this.name, this.desc, this.subtopic, {this.owasp = false});

  final String name;
  final String desc;

  /// Alt başlık sekmesinde alt başlığın adı; "Tümü" ve "OWASP Top 10"da null.
  final String? subtopic;
  final bool owasp;

  bool get all => subtopic == null && !owasp;
}

/// Bir alanın sekmeleri: önce "Tümü", sonra alt başlıklar.
List<HubTab> hubTabs(Area area) => [
  HubTab._('Tümü', '${area.label} alanındaki bütün haberler, en yeni en üstte olacak şekilde sıralanır.', null),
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
