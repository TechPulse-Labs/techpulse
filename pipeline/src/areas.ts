import type { Area, Category } from './types.ts';

/**
 * TechPulse'un sekiz alanı ve her alanın dört alt başlığı. Adlar ve açıklamalar uygulamadaki Keşfet
 * ekranıyla aynıdır (alan sayfasındaki sekmeler). Yapay zekâ editörü her haberi bir alana ve o alanın
 * bir alt başlığına yerleştirir; editör çalışmadığında anahtar kelimelerle tahmin edilir.
 */
export interface Subtopic {
  name: string;
  /** Alt başlığın kapsamı (uygulamadaki bilgi kutusu ve editör talimatı). */
  desc: string;
  /** Yapay zekâ kullanılamadığında başvurulan anahtar kelimeler (tam kelime, büyük/küçük harf duyarsız). */
  keywords: string[];
}

export interface AreaInfo {
  id: Area;
  label: string;
  scope: string;
  keywords: string[];
  subtopics: Subtopic[];
}

export const AREA_INFO: readonly AreaInfo[] = [
  {
    id: 'ai',
    label: 'Yapay Zekâ',
    scope: 'Yapay zekâ modelleri, büyük dil modelleri, kodlama asistanları, ajanlar, yapay zekâ araştırmaları ve laboratuvarları.',
    keywords: [
      'AI', 'artificial intelligence', 'machine learning', 'deep learning', 'LLM', 'LLMs', 'large language model',
      'language model', 'GPT', 'ChatGPT', 'OpenAI', 'Gemini', 'Claude', 'Anthropic', 'Llama', 'Mistral', 'DeepSeek', 'Qwen',
      'transformer', 'diffusion', 'neural network', 'generative', 'chatbot', 'agent', 'agents', 'agentic', 'inference',
      'fine-tuning', 'RAG', 'embedding', 'embeddings', 'multimodal', 'reasoning', 'Copilot', 'Hugging Face', 'AGI', 'prompt',
    ],
    subtopics: [
      {
        name: 'Modeller',
        desc: 'Yeni modeller; benchmark, bağlam penceresi, fiyat; açık ağırlıklı modeller ve yerelde çalıştırma (Ollama, vLLM).',
        keywords: ['model', 'models', 'open weights', 'open-weight', 'benchmark', 'context window', 'Ollama', 'vLLM', 'llama.cpp', 'GGUF', 'parameters', 'checkpoint', 'GPT-5', 'Gemini', 'Claude', 'Llama', 'Qwen', 'Mistral', 'DeepSeek'],
      },
      {
        name: 'Kod Asistanları',
        desc: 'Cursor, GitHub Copilot, Claude Code gibi kodlama ajanları ve IDE entegrasyonları.',
        keywords: ['Copilot', 'Cursor', 'Claude Code', 'Codex', 'coding agent', 'coding assistant', 'code assistant', 'Windsurf', 'vibe coding', 'code review', 'IDE'],
      },
      {
        name: 'Ajanlar',
        desc: 'Ajan framework’leri, MCP, bilgisayar ve tarayıcı kullanan ajanlar, çoklu ajan sistemleri.',
        keywords: ['agent', 'agents', 'agentic', 'MCP', 'Model Context Protocol', 'multi-agent', 'computer use', 'browser agent', 'tool use', 'LangChain', 'LangGraph', 'AutoGen'],
      },
      {
        name: 'Araştırma',
        desc: 'Alanın yönünü değiştiren makaleler, laboratuvar duyuruları, eğitimi ve çıkarımı hızlandıran teknikler.',
        keywords: ['research', 'paper', 'arXiv', 'study', 'researchers', 'training', 'attention', 'reinforcement learning', 'theorem', 'interpretability', 'alignment', 'DeepMind'],
      },
    ],
  },
  {
    id: 'security',
    label: 'Siber Güvenlik',
    scope: 'Güvenlik açıkları ve yamalar, siber saldırılar ve veri ihlalleri, tedarik zinciri saldırıları, savunma teknolojileri.',
    keywords: [
      'security', 'vulnerability', 'vulnerabilities', 'exploit', 'exploited', 'zero-day', '0-day', 'CVE', 'malware',
      'ransomware', 'phishing', 'breach', 'data breach', 'hacker', 'hackers', 'hacked', 'attack', 'attackers',
      'botnet', 'backdoor', 'spyware', 'trojan', 'patch', 'RCE', 'remote code execution', 'privilege escalation',
      'cyber', 'cyberattack', 'cybersecurity', 'infostealer', 'DDoS', 'APT', 'threat actor', 'threat actors', 'leak', 'leaked',
      'credentials', 'cryptography', 'post-quantum', 'encryption',
    ],
    subtopics: [
      {
        name: 'CVE & Exploit',
        desc: 'Kritik açıklar; CVSS skoru, exploit durumu, etkilenen sürüm → güvenli sürüm.',
        keywords: ['CVE', 'vulnerability', 'vulnerabilities', 'exploit', 'zero-day', '0-day', 'CVSS', 'RCE', 'patch', 'patched', 'flaw', 'bug bounty', 'KEV'],
      },
      {
        name: 'Aktif Saldırılar',
        desc: 'Fidye yazılımları, oltalama ve APT kampanyaları, DDoS, zararlı yazılımlar; saldırının teknik kök nedeni.',
        keywords: ['ransomware', 'phishing', 'breach', 'data breach', 'attack', 'attackers', 'campaign', 'APT', 'DDoS', 'malware', 'botnet', 'stolen', 'extortion', 'hackers'],
      },
      {
        name: 'Tedarik Zinciri',
        desc: 'npm, PyPI, Maven, Docker Hub ve IDE eklentilerindeki zararlı paketler; CI/CD saldırıları.',
        keywords: ['supply chain', 'npm', 'PyPI', 'Maven', 'Docker Hub', 'malicious package', 'malicious packages', 'typosquatting', 'GitHub Actions', 'extension', 'extensions', 'dependency'],
      },
      {
        name: 'Savunma',
        desc: 'Tespit ve müdahale, yeni savunma çözümleri, açıklara karşı hızlı önlemler, Zero Trust, passkey.',
        keywords: ['defense', 'detection', 'Zero Trust', 'passkey', 'passkeys', 'FIDO2', 'EDR', 'SIEM', 'post-quantum', 'encryption', 'cryptography', 'hardening', 'advisory', 'NSA', 'CISA'],
      },
    ],
  },
  {
    id: 'software',
    label: 'Web & Yazılım',
    scope: 'Web geliştirme (frontend ve backend), veritabanları, programlama dilleri ve araçları, yazılım mimarisi ve mühendislik pratikleri, işletim sistemleri ve tarayıcılar.',
    keywords: [
      'developer', 'developers', 'programming', 'code', 'coding', 'software', 'open source', 'open-source', 'GitHub', 'Git',
      'API', 'SDK', 'framework', 'library', 'compiler', 'Python', 'JavaScript', 'TypeScript', 'Rust', 'Golang', 'Go', 'Java',
      'C++', 'C#', '.NET', 'Node.js', 'React', 'Vue', 'Linux', 'Windows', 'macOS', 'kernel', 'browser', 'Chrome', 'Firefox',
      'WebAssembly', 'database', 'PostgreSQL', 'SQLite', 'Zig', 'web',
    ],
    subtopics: [
      {
        name: 'Frontend',
        desc: 'React, Next.js, Vue, Angular; yeni CSS özellikleri, tarayıcılar, WebAssembly, WebGPU.',
        keywords: ['React', 'Next.js', 'Vue', 'Angular', 'Svelte', 'CSS', 'HTML', 'browser', 'Chrome', 'Firefox', 'Safari', 'WebAssembly', 'WebGPU', 'frontend', 'front-end'],
      },
      {
        name: 'Backend & DB',
        desc: 'Node.js, Spring, .NET, Django, Laravel; PostgreSQL, Redis ve diğer veritabanları.',
        keywords: ['Node.js', 'Spring', '.NET', 'Django', 'Laravel', 'Rails', 'PostgreSQL', 'Postgres', 'MySQL', 'Redis', 'SQLite', 'MongoDB', 'database', 'backend', 'back-end', 'API'],
      },
      {
        name: 'Diller',
        desc: 'Python, TypeScript, Java, C#, Go ve Rust’ın yeni sürümleri; bu dillerin araçları (uv, pnpm, Cargo).',
        keywords: ['Python', 'TypeScript', 'JavaScript', 'Java', 'C#', 'Go', 'Golang', 'Rust', 'Zig', 'C++', 'Kotlin', 'Swift', 'compiler', 'uv', 'pnpm', 'Cargo', 'language'],
      },
      {
        name: 'Mimari',
        desc: 'Sistem tasarımı, ölçekleme hikâyeleri, mikroservis-monolit tartışmaları, mühendislik blogları.',
        keywords: ['architecture', 'system design', 'microservices', 'monolith', 'scaling', 'scalability', 'distributed', 'engineering', 'design patterns', 'technical debt'],
      },
    ],
  },
  {
    id: 'mobile',
    label: 'Mobil Geliştirme',
    scope: 'Android ve iOS platformları, mobil geliştirme araçları ve çatıları, uygulama mağazaları ve politikaları.',
    keywords: [
      'Android', 'iOS', 'iPadOS', 'iPhone', 'iPad', 'smartphone', 'Pixel', 'Galaxy', 'mobile', 'app', 'apps', 'App Store',
      'Play Store', 'Google Play', 'Flutter', 'SwiftUI', 'Jetpack Compose', 'Kotlin', 'Swift', 'React Native', 'Xcode',
    ],
    subtopics: [
      {
        name: 'Android',
        desc: 'Yeni Android sürümleri ve API değişiklikleri, Kotlin, Jetpack Compose, Android Studio.',
        keywords: ['Android', 'Kotlin', 'Jetpack Compose', 'Compose', 'Android Studio', 'Gradle', 'Pixel', 'Wear OS'],
      },
      {
        name: 'iOS',
        desc: 'Yeni iOS ve Xcode sürümleri, Swift, SwiftUI, cihaz içi yapay zekâ (Core ML).',
        keywords: ['iOS', 'iPadOS', 'iPhone', 'iPad', 'Xcode', 'Swift', 'SwiftUI', 'Core ML', 'visionOS', 'watchOS'],
      },
      {
        name: 'Cross-Platform',
        desc: 'Flutter, React Native, Kotlin Multiplatform, .NET MAUI; native uygulamalarla performans kıyasları.',
        keywords: ['Flutter', 'Dart', 'React Native', 'Kotlin Multiplatform', 'KMP', 'MAUI', 'cross-platform', 'Expo', 'Capacitor'],
      },
      {
        name: 'Mağaza',
        desc: 'App Store ve Google Play politikaları, ret sebepleri, komisyonlar, zorunlu SDK geçiş tarihleri.',
        keywords: ['App Store', 'Google Play', 'Play Store', 'commission', 'policy', 'review', 'sideloading', 'DMA', 'in-app purchase'],
      },
    ],
  },
  {
    id: 'embedded',
    label: 'Gömülü & Donanım',
    scope: 'İşlemciler, GPU ve yapay zekâ hızlandırıcıları, mikrodenetleyiciler ve geliştirme kartları, firmware ve gömülü yazılım, IoT.',
    keywords: [
      'chip', 'chips', 'semiconductor', 'CPU', 'GPU', 'GPUs', 'NPU', 'TPU', 'processor', 'Nvidia', 'AMD', 'Intel', 'Qualcomm',
      'TSMC', 'RISC-V', 'Arm', 'silicon', 'hardware', 'ESP32', 'STM32', 'Raspberry Pi', 'Arduino', 'microcontroller', 'MCU',
      'firmware', 'embedded', 'FPGA', 'IoT', 'RTOS', 'Zephyr', 'HBM', 'DRAM', 'SSD',
    ],
    subtopics: [
      {
        name: 'Çipler',
        desc: 'İşlemci mimarileri, GPU/NPU hızlandırıcılar, FPGA, bellek, RISC-V; çip tedariki.',
        keywords: ['chip', 'chips', 'CPU', 'GPU', 'NPU', 'TPU', 'processor', 'RISC-V', 'Arm', 'x86', 'FPGA', 'HBM', 'DRAM', 'memory', 'semiconductor', 'TSMC', 'Nvidia', 'AMD', 'Intel'],
      },
      {
        name: 'MCU & Kartlar',
        desc: 'ESP32, STM32, Raspberry Pi, Arduino, Deneyap Kart; yeni kart sürümleri ve modüller.',
        keywords: ['ESP32', 'STM32', 'Raspberry Pi', 'Arduino', 'microcontroller', 'MCU', 'board', 'dev board', 'Pico', 'Deneyap', 'module'],
      },
      {
        name: 'Firmware',
        desc: 'RTOS’lar (Zephyr, FreeRTOS), gömülü Linux, sürücüler, Rust’a geçiş, güvenli OTA güncelleme.',
        keywords: ['firmware', 'RTOS', 'Zephyr', 'FreeRTOS', 'embedded Linux', 'driver', 'drivers', 'bootloader', 'OTA', 'BIOS', 'UEFI', 'kernel'],
      },
      {
        name: 'IoT',
        desc: 'MQTT, BLE, Zigbee, Matter, LoRa; düşük güç teknikleri ve uç bilişim (edge).',
        keywords: ['IoT', 'MQTT', 'BLE', 'Bluetooth', 'Zigbee', 'Matter', 'Thread', 'LoRa', 'LoRaWAN', 'smart home', 'edge', 'sensor', 'sensors'],
      },
    ],
  },
  {
    id: 'cloud',
    label: 'Bulut & DevOps',
    scope: 'Bulut servisleri (AWS, Azure, Google Cloud, Cloudflare), konteynerler ve Kubernetes, CI/CD ve kod olarak altyapı, kesintiler ve gözlemlenebilirlik, veri merkezleri.',
    keywords: [
      'cloud', 'AWS', 'Amazon Web Services', 'Azure', 'Google Cloud', 'GCP', 'Kubernetes', 'K8s', 'Docker', 'container',
      'containers', 'serverless', 'DevOps', 'CI/CD', 'Terraform', 'OpenTofu', 'infrastructure', 'data center', 'datacenter',
      'datacenters', 'outage', 'Cloudflare', 'CDN', 'observability', 'SRE', 'deployment', 'edge computing',
    ],
    subtopics: [
      {
        name: 'Bulut Servisleri',
        desc: 'AWS, Azure, Google Cloud ve Cloudflare yeni servisleri; kapanacak servisler, fiyatlar, FinOps.',
        keywords: ['AWS', 'Azure', 'Google Cloud', 'GCP', 'Cloudflare', 'serverless', 'Lambda', 'pricing', 'FinOps', 'data center', 'datacenter', 'datacenters', 'region'],
      },
      {
        name: 'Docker & K8s',
        desc: 'Kubernetes sürüm geçişleri, Docker, Helm, service mesh, eBPF tabanlı araçlar.',
        keywords: ['Kubernetes', 'K8s', 'Docker', 'container', 'containers', 'Helm', 'service mesh', 'Istio', 'eBPF', 'Podman'],
      },
      {
        name: 'CI/CD & Altyapı',
        desc: 'GitHub Actions, GitLab CI, Argo CD; Terraform/OpenTofu ve Ansible ile altyapıyı kodla yönetme.',
        keywords: ['CI/CD', 'CI', 'GitHub Actions', 'GitLab', 'Argo CD', 'Jenkins', 'TeamCity', 'Terraform', 'OpenTofu', 'Ansible', 'Pulumi', 'infrastructure as code', 'build', 'pipeline'],
      },
      {
        name: 'Kesinti & İzleme',
        desc: 'Büyük kesintilerin olay sonrası raporları (postmortem); OpenTelemetry, Prometheus, Grafana.',
        keywords: ['outage', 'postmortem', 'incident', 'downtime', 'OpenTelemetry', 'Prometheus', 'Grafana', 'observability', 'monitoring', 'tracing', 'SRE'],
      },
    ],
  },
  {
    id: 'data',
    label: 'Veri Bilimi',
    scope: 'Klasik makine öğrenmesi ve MLOps, açık veri setleri, veri kütüphaneleri ve analitik araçları, veri mühendisliği (ETL, veri ambarları, lakehouse).',
    keywords: [
      'data science', 'data scientist', 'analytics', 'data engineering', 'data pipeline', 'ETL', 'data warehouse', 'lakehouse',
      'Spark', 'pandas', 'Polars', 'DuckDB', 'NumPy', 'Jupyter', 'statistics', 'dataset', 'datasets', 'visualization',
      'BigQuery', 'Snowflake', 'Databricks', 'SQL', 'scikit-learn', 'XGBoost', 'Kaggle', 'Kafka', 'Airflow', 'dbt', 'Iceberg',
    ],
    subtopics: [
      {
        name: 'ML',
        desc: 'Klasik makine öğrenmesi, zaman serisi, öneri sistemleri, MLOps (model kayması, dağıtım).',
        keywords: ['machine learning', 'MLOps', 'time series', 'forecasting', 'recommendation', 'recommender', 'classification', 'regression', 'drift', 'XGBoost', 'model'],
      },
      {
        name: 'Veri Setleri',
        desc: 'Yeni açık veri setleri: Hugging Face, Kaggle, kamu ve bilimsel veri portalları.',
        keywords: ['dataset', 'datasets', 'Kaggle', 'open data', 'corpus', 'benchmark dataset', 'Hugging Face'],
      },
      {
        name: 'Kütüphaneler',
        desc: 'pandas, Polars, DuckDB, scikit-learn, XGBoost ve görselleştirme araçlarındaki yenilikler.',
        keywords: ['pandas', 'Polars', 'DuckDB', 'scikit-learn', 'NumPy', 'Jupyter', 'Datasette', 'visualization', 'Matplotlib', 'Plotly', 'Arrow', 'library'],
      },
      {
        name: 'ETL',
        desc: 'Spark, Kafka, Airflow, dbt; veri ambarları, Iceberg ve lakehouse.',
        keywords: ['ETL', 'Spark', 'Kafka', 'Airflow', 'dbt', 'Iceberg', 'lakehouse', 'data warehouse', 'Snowflake', 'BigQuery', 'Databricks', 'pipeline', 'streaming'],
      },
    ],
  },
  {
    id: 'gamedev',
    label: 'Oyun Geliştirme',
    scope: 'Oyun motorları (Unity, Unreal, Godot), grafik ve render teknolojileri, PC ve konsol platformları ile mağazaları, mobil oyun geliştirme ve iş modelleri.',
    keywords: [
      'game', 'games', 'gaming', 'game engine', 'Unity', 'Unreal', 'Unreal Engine', 'Godot', 'GameMaker', 'Steam', 'Valve',
      'PlayStation', 'Xbox', 'Nintendo', 'Switch', 'Steam Deck', 'shader', 'ray tracing', 'DLSS', 'FSR', 'Vulkan', 'DirectX',
      'game developer', 'game developers', 'gamedev', 'indie', 'esports',
    ],
    subtopics: [
      {
        name: 'Motorlar',
        desc: 'Unity, Unreal ve Godot sürümleri; lisans ve gelir paylaşımı değişiklikleri.',
        keywords: ['Unity', 'Unreal', 'Unreal Engine', 'Godot', 'GameMaker', 'game engine', 'engine', 'Bevy', 'Defold'],
      },
      {
        name: 'Rendering',
        desc: 'Shader programlama, gerçek zamanlı ışın izleme, DLSS/FSR, Vulkan/DirectX/Metal.',
        keywords: ['shader', 'shaders', 'rendering', 'ray tracing', 'path tracing', 'DLSS', 'FSR', 'Vulkan', 'DirectX', 'Metal', 'graphics', 'GPU'],
      },
      {
        name: 'PC & Konsol',
        desc: 'Steam, Epic, PlayStation, Xbox ve Nintendo geliştirici programları ve mağaza kuralları.',
        keywords: ['Steam', 'Valve', 'Epic', 'PlayStation', 'Xbox', 'Nintendo', 'Switch', 'Steam Deck', 'console', 'PC'],
      },
      {
        name: 'Mobil Oyun',
        desc: 'Hibrit gelir modelleri, LiveOps, oyuncu kazanımı (UA); Türkiye’deki mobil oyun stüdyoları.',
        keywords: ['mobile game', 'mobile games', 'mobile gaming', 'LiveOps', 'user acquisition', 'hybrid-casual', 'hypercasual', 'in-app purchases', 'Peak Games', 'Dream Games'],
      },
    ],
  },
];

export const AREA_IDS: readonly Area[] = AREA_INFO.map((a) => a.id);

export const SUBTOPIC_NAMES: readonly string[] = AREA_INFO.flatMap((a) => a.subtopics.map((s) => s.name));

export function areaInfo(id: Area): AreaInfo {
  return AREA_INFO.find((a) => a.id === id)!;
}

export function areaLabel(id: Area): string {
  return areaInfo(id).label;
}

/** Alt başlığın bağlı olduğu alan (alt başlık adları alanlar arasında benzersizdir). */
export function areaOfSubtopic(name: string): Area | null {
  return AREA_INFO.find((a) => a.subtopics.some((s) => s.name === name))?.id ?? null;
}

/** Eski konu kimliklerinden alana (editörün yazmadığı kayıtlar ve yedek tahmin için). */
export function areaFromCategory(category: Category | string | null | undefined): Area | null {
  switch (category) {
    case 'ai':
      return 'ai';
    case 'security':
      return 'security';
    case 'dev':
    case 'software':
      return 'software';
    case 'data':
      return 'data';
    case 'hardware':
      return 'embedded';
    case 'cloud':
      return 'cloud';
    case 'mobile':
      return 'mobile';
    default:
      return null;
  }
}

/** Eski uygulama sürümlerinin okuduğu konu kimliği (alan → konu). */
export function categoryFromArea(area: Area): Category {
  switch (area) {
    case 'ai':
      return 'ai';
    case 'security':
      return 'security';
    case 'software':
    case 'gamedev':
      return 'dev';
    case 'data':
      return 'data';
    case 'embedded':
      return 'hardware';
    case 'cloud':
      return 'cloud';
    case 'mobile':
      return 'mobile';
  }
}

function escapeRegExp(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

const compile = (words: string[]) =>
  words.map((word) => new RegExp(`(?<![\\p{L}\\p{N}])${escapeRegExp(word)}(?![\\p{L}\\p{N}])`, 'iu'));

const AREA_RULES = new Map(AREA_INFO.map((a) => [a.id, compile(a.keywords)]));
const SUBTOPIC_RULES = new Map(AREA_INFO.flatMap((a) => a.subtopics.map((s) => [s.name, compile(s.keywords)] as const)));

function score(patterns: RegExp[], title: string, excerpt: string): number {
  let total = 0;
  for (const pattern of patterns) {
    if (pattern.test(title)) total += 3;
    if (pattern.test(excerpt)) total += 1;
  }
  return total;
}

/**
 * Anahtar kelimelerle alan tahmini: başlıktaki kelime 3, açıklamadaki 1 puan. En yüksek puan 3 veya
 * üzerindeyse o alan, değilse verilen yedek seçilir. Eşitlikte yedek kazanır.
 */
export function classifyArea(title: string, excerpt: string, fallback: Area | null): Area | null {
  let best = fallback;
  let bestScore = 0;
  for (const [area, patterns] of AREA_RULES) {
    const s = score(patterns, title, excerpt);
    if (s > bestScore || (s === bestScore && s > 0 && area === fallback)) {
      best = area;
      bestScore = s;
    }
  }
  return bestScore >= 3 ? best : fallback;
}

/** Alanın alt başlıkları arasından anahtar kelimelerle tahmin; hiçbiri tutmazsa null. */
export function classifySubtopic(area: Area, title: string, excerpt: string): string | null {
  let best: string | null = null;
  let bestScore = 0;
  for (const sub of areaInfo(area).subtopics) {
    const s = score(SUBTOPIC_RULES.get(sub.name) ?? [], title, excerpt);
    if (s > bestScore) {
      best = sub.name;
      bestScore = s;
    }
  }
  return best;
}
