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
      'Yeni modeller; benchmark, bağlam penceresi, fiyat; açık ağırlıklı modeller ve yerelde çalıştırma (Ollama, vLLM).',
    ),
    Subtopic('Kod Asistanları', 'Cursor, GitHub Copilot, Claude Code gibi kodlama ajanları ve IDE entegrasyonları.'),
    Subtopic('Ajanlar', 'Ajan framework’leri, MCP, bilgisayar ve tarayıcı kullanan ajanlar, çoklu ajan sistemleri.'),
    Subtopic(
      'Araştırma',
      'Alanın yönünü değiştiren makaleler, laboratuvar duyuruları, eğitimi ve çıkarımı hızlandıran teknikler.',
    ),
  ],
  Area.security: [
    Subtopic('CVE & Exploit', 'Kritik açıklar; CVSS skoru, exploit durumu, etkilenen sürüm → güvenli sürüm.'),
    Subtopic(
      'Aktif Saldırılar',
      'Fidye yazılımları, oltalama ve APT kampanyaları, DDoS, zararlı yazılımlar; saldırının teknik kök nedeni.',
    ),
    Subtopic(
      'Tedarik Zinciri',
      'npm, PyPI, Maven, Docker Hub ve IDE eklentilerindeki zararlı paketler; CI/CD saldırıları.',
    ),
    Subtopic(
      'Savunma',
      'Tespit ve müdahale, yeni savunma çözümleri, açıklara karşı hızlı önlemler, Zero Trust, passkey.',
    ),
  ],
  Area.software: [
    Subtopic('Frontend', 'React, Next.js, Vue, Angular; yeni CSS özellikleri, tarayıcılar, WebAssembly, WebGPU.'),
    Subtopic('Backend & DB', 'Node.js, Spring, .NET, Django, Laravel; PostgreSQL, Redis ve diğer veritabanları.'),
    Subtopic(
      'Diller',
      'Python, TypeScript, Java, C#, Go ve Rust’ın yeni sürümleri; bu dillerin araçları (uv, pnpm, Cargo).',
    ),
    Subtopic(
      'Mimari',
      'Sistem tasarımı, ölçekleme hikâyeleri, mikroservis-monolit tartışmaları, mühendislik blogları.',
    ),
  ],
  Area.mobile: [
    Subtopic('Android', 'Yeni Android sürümleri ve API değişiklikleri, Kotlin, Jetpack Compose, Android Studio.'),
    Subtopic('iOS', 'Yeni iOS ve Xcode sürümleri, Swift, SwiftUI, cihaz içi yapay zekâ (Core ML).'),
    Subtopic(
      'Cross-Platform',
      'Flutter, React Native, Kotlin Multiplatform, .NET MAUI; native uygulamalarla performans kıyasları.',
    ),
    Subtopic(
      'Mağaza',
      'App Store ve Google Play politikaları, ret sebepleri, komisyonlar, zorunlu SDK geçiş tarihleri.',
    ),
  ],
  Area.embedded: [
    Subtopic('Çipler', 'İşlemci mimarileri, GPU/NPU hızlandırıcılar, FPGA, bellek, RISC-V; çip tedariki.'),
    Subtopic('MCU & Kartlar', 'ESP32, STM32, Raspberry Pi, Arduino, Deneyap Kart; yeni kart sürümleri ve modüller.'),
    Subtopic('Firmware', 'RTOS’lar (Zephyr, FreeRTOS), gömülü Linux, sürücüler, Rust’a geçiş, güvenli OTA güncelleme.'),
    Subtopic('IoT', 'MQTT, BLE, Zigbee, Matter, LoRa; düşük güç teknikleri ve uç bilişim (edge).'),
  ],
  Area.cloud: [
    Subtopic(
      'Bulut Servisleri',
      'AWS, Azure, Google Cloud ve Cloudflare yeni servisleri; kapanacak servisler, fiyatlar, FinOps.',
    ),
    Subtopic('Docker & K8s', 'Kubernetes sürüm geçişleri, Docker, Helm, service mesh, eBPF tabanlı araçlar.'),
    Subtopic(
      'CI/CD & Altyapı',
      'GitHub Actions, GitLab CI, Argo CD; Terraform/OpenTofu ve Ansible ile altyapıyı kodla yönetme.',
    ),
    Subtopic(
      'Kesinti & İzleme',
      'Büyük kesintilerin olay sonrası raporları (postmortem); OpenTelemetry, Prometheus, Grafana.',
    ),
  ],
  Area.data: [
    Subtopic('ML', 'Klasik makine öğrenmesi, zaman serisi, öneri sistemleri, MLOps (model kayması, dağıtım).'),
    Subtopic('Veri Setleri', 'Yeni açık veri setleri: Hugging Face, Kaggle, kamu ve bilimsel veri portalları.'),
    Subtopic(
      'Kütüphaneler',
      'pandas, Polars, DuckDB, scikit-learn, XGBoost ve görselleştirme araçlarındaki yenilikler.',
    ),
    Subtopic('ETL', 'Spark, Kafka, Airflow, dbt; veri ambarları, Iceberg ve lakehouse.'),
  ],
  Area.gamedev: [
    Subtopic('Motorlar', 'Unity, Unreal ve Godot sürümleri; lisans ve gelir paylaşımı değişiklikleri.'),
    Subtopic('Rendering', 'Shader programlama, gerçek zamanlı ışın izleme, DLSS/FSR, Vulkan/DirectX/Metal.'),
    Subtopic('PC & Konsol', 'Steam, Epic, PlayStation, Xbox ve Nintendo geliştirici programları ve mağaza kuralları.'),
    Subtopic(
      'Mobil Oyun',
      'Hibrit gelir modelleri, LiveOps, oyuncu kazanımı (UA); Türkiye’deki mobil oyun stüdyoları.',
    ),
  ],
};

/// Alt başlığın bağlı olduğu alan (adlar alanlar arasında benzersizdir).
Area? areaOfSubtopic(String? name) {
  if (name == null) return null;
  for (final entry in kSubtopics.entries) {
    if (entry.value.any((s) => s.name == name)) return entry.key;
  }
  return null;
}
