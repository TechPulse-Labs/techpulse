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
      {
        name: 'Üretken Medya',
        desc: 'Görsel, video, ses ve müzik üreten modeller ve araçlar (Sora, Veo, Midjourney, FLUX, ElevenLabs).',
        keywords: ['image generation', 'video generation', 'text-to-image', 'text-to-video', 'text-to-speech', 'TTS', 'speech synthesis', 'voice cloning', 'Sora', 'Veo', 'Midjourney', 'Stable Diffusion', 'FLUX', 'Runway', 'ElevenLabs', 'music generation', 'deepfake', 'deepfakes'],
      },
      {
        name: 'Sektör & Politika',
        desc: 'Yapay zekâ şirketlerinin yatırımları ve iş birlikleri, düzenlemeler (AB Yapay Zekâ Yasası), telif davaları ve etik tartışmalar.',
        keywords: ['funding', 'raises', 'valuation', 'acquisition', 'acquires', 'regulation', 'regulators', 'AI Act', 'lawsuit', 'copyright', 'policy', 'ethics', 'AI safety', 'executive order', 'investment', 'partnership'],
      },
    ],
  },
  {
    id: 'security',
    label: 'Siber Güvenlik',
    scope:
      'YALNIZCA siber güvenlik: yazılım ve donanımdaki güvenlik açıkları (CVE) ve yamaları, siber saldırılar ve zararlı yazılımlar, veri ihlalleri ve sızıntıları, kimlik doğrulama ve şifreleme, yazılım tedarik zinciri saldırıları, tespit ve savunma teknolojileri. Askerî ya da ulusal güvenlik, silah ve uzay savunması, fiziksel güvenlik, iş güvenliği, ürün geri çağırma, kumar ve tüketici hukuku, siber boyutu olmayan dava, düzenleme ve siyaset haberleri bu alana GİRMEZ.',
    keywords: [
      'security', 'vulnerability', 'vulnerabilities', 'exploit', 'exploited', 'zero-day', '0-day', 'CVE', 'malware',
      'ransomware', 'phishing', 'breach', 'data breach', 'hacker', 'hackers', 'hacked', 'attackers',
      'botnet', 'backdoor', 'spyware', 'trojan', 'security patch', 'RCE', 'remote code execution', 'privilege escalation',
      'cyber', 'cyberattack', 'cybersecurity', 'infostealer', 'DDoS', 'APT', 'threat actor', 'threat actors', 'data leak',
      'credentials', 'cryptography', 'post-quantum', 'encryption',
    ],
    subtopics: [
      {
        name: 'CVE & Exploit',
        desc: 'Yeni güvenlik açıkları (kritik, yüksek ve orta seviye); CVSS puanı, exploit durumu, etkilenen sürüm → güvenli sürüm.',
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
      {
        name: 'Kriptografi',
        desc: 'Şifreleme algoritmaları ve protokolleri, kuantum sonrası kriptografi (ML-KEM, ML-DSA), TLS, sertifikalar ve anahtar yönetimi.',
        keywords: ['cryptography', 'cryptographic', 'encryption', 'post-quantum', 'PQC', 'ML-KEM', 'ML-DSA', 'SLH-DSA', 'Kyber', 'Dilithium', 'TLS', 'certificate', 'certificates', 'PKI', 'quantum-safe', 'key exchange', 'AES', 'RSA', 'end-to-end encryption', 'E2EE', 'signature scheme'],
      },
      {
        name: 'OT & Kritik Altyapı',
        desc: 'Endüstriyel kontrol sistemleri (ICS/SCADA), enerji, su, sağlık ve ulaşım altyapılarına yönelik açıklar ve saldırılar.',
        keywords: ['ICS', 'SCADA', 'OT', 'PLC', 'PLCs', 'industrial', 'critical infrastructure', 'power grid', 'utility', 'utilities', 'water utility', 'hospital', 'hospitals', 'Siemens', 'Schneider Electric', 'Rockwell', 'CODESYS', 'Modbus'],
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
      {
        name: 'İşletim Sistemleri',
        desc: 'Linux çekirdeği ve dağıtımları, Windows ve macOS güncellemeleri, sistem programlama ve sürücüler.',
        keywords: ['Linux', 'Linux kernel', 'kernel', 'Windows', 'Windows 11', 'macOS', 'Ubuntu', 'Debian', 'Fedora', 'Arch Linux', 'distro', 'systemd', 'FreeBSD', 'Wayland', 'operating system'],
      },
      {
        name: 'Geliştirici Araçları',
        desc: 'IDE’ler ve editörler, Git ve kod barındırma platformları, derleme, test ve hata ayıklama araçları.',
        keywords: ['IDE', 'VS Code', 'Visual Studio Code', 'Visual Studio', 'JetBrains', 'IntelliJ', 'Git', 'GitHub', 'GitLab', 'debugger', 'linter', 'testing', 'test framework', 'build tool', 'terminal', 'Neovim', 'Vim', 'Zed', 'devtools', 'developer tools'],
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
      {
        name: 'Cihazlar & Giyilebilir',
        desc: 'Yeni telefonlar, tabletler, akıllı saatler ve giyilebilir cihazlar; geliştiricileri ilgilendiren donanım özellikleri.',
        keywords: ['iPhone', 'Pixel', 'Galaxy', 'Samsung', 'smartphone', 'smartphones', 'tablet', 'iPad', 'smartwatch', 'Apple Watch', 'Wear OS', 'wearable', 'wearables', 'foldable', 'Snapdragon', 'Tensor', 'Dimensity'],
      },
      {
        name: 'Tasarım & UX',
        desc: 'Mobil arayüz tasarımı, Material Design ve Apple’ın tasarım yönergeleri, erişilebilirlik ve kullanıcı deneyimi.',
        keywords: ['Material Design', 'Material 3', 'Material You', 'Liquid Glass', 'Human Interface Guidelines', 'design system', 'UX', 'UI design', 'accessibility', 'animation', 'animations', 'typography'],
      },
    ],
  },
  {
    id: 'embedded',
    label: 'Gömülü & Donanım',
    scope: 'İşlemciler, GPU ve yapay zekâ hızlandırıcıları, bilgisayar donanımı (ekran kartı, RAM, SSD), mikrodenetleyiciler ve geliştirme kartları, firmware ve gömülü yazılım, IoT; savunma, havacılık, otomotiv ve robotikteki elektronik ve gömülü sistemler.',
    keywords: [
      'chip', 'chips', 'semiconductor', 'CPU', 'GPU', 'GPUs', 'NPU', 'TPU', 'processor', 'Nvidia', 'AMD', 'Intel', 'Qualcomm',
      'TSMC', 'RISC-V', 'Arm', 'silicon', 'hardware', 'ESP32', 'STM32', 'Raspberry Pi', 'Arduino', 'microcontroller', 'MCU',
      'firmware', 'embedded', 'FPGA', 'IoT', 'RTOS', 'Zephyr', 'HBM', 'DRAM', 'SSD', 'graphics card', 'GeForce', 'Radeon', 'RTX',
      'Ryzen', 'DDR5', 'NVMe', 'motherboard', 'robotics', 'robot', 'drone', 'drones', 'avionics', 'radar', 'automotive',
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
      {
        name: 'Bilgisayar Donanımı',
        desc: 'Ekran kartları (GPU), işlemciler (CPU), RAM, SSD ve anakartlar; yeni ürünler, performans testleri ve fiyatlar.',
        keywords: ['GPU', 'GPUs', 'graphics card', 'graphics cards', 'GeForce', 'Radeon', 'RTX', 'CPU', 'CPUs', 'Ryzen', 'Core Ultra', 'RAM', 'DDR5', 'DDR6', 'LPDDR5X', 'SSD', 'SSDs', 'NVMe', 'motherboard', 'PCIe', 'benchmark', 'benchmarks'],
      },
      {
        name: 'Savunma & Havacılık',
        desc: 'Savunma sanayii, havacılık ve uzay sistemlerindeki elektronik ve gömülü yazılım: insansız hava araçları, radar, uydu ve aviyonik.',
        keywords: ['defense', 'defence', 'military', 'drone', 'drones', 'UAV', 'UAVs', 'radar', 'avionics', 'satellite', 'satellites', 'aerospace', 'missile', 'Baykar', 'ASELSAN', 'TUSAŞ', 'Lockheed Martin', 'Raytheon', 'DARPA', 'electronic warfare'],
      },
      {
        name: 'Otomotiv & Robotik',
        desc: 'Araç elektroniği ve yazılım tanımlı araçlar, otonom sürüş, robotlar ve endüstriyel otomasyon.',
        keywords: ['automotive', 'vehicle', 'vehicles', 'software-defined vehicle', 'autonomous driving', 'self-driving', 'ADAS', 'AUTOSAR', 'robot', 'robots', 'robotics', 'humanoid', 'ROS', 'industrial automation', 'lidar'],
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
      {
        name: 'Ağ & Veri Merkezi',
        desc: 'Veri merkezi yatırımları ve enerji kullanımı, ağ altyapısı, CDN, DNS ve yeni bulut bölgeleri.',
        keywords: ['data center', 'data centers', 'datacenter', 'datacenters', 'network', 'networking', 'CDN', 'DNS', 'BGP', 'load balancer', 'fiber', 'subsea cable', 'hyperscaler', 'hyperscalers', 'cooling'],
      },
      {
        name: 'Serverless & Platformlar',
        desc: 'Serverless ve edge çalıştırma ortamları, Vercel, Netlify ve Fly.io gibi geliştirici platformları, platform mühendisliği.',
        keywords: ['serverless', 'Lambda', 'Cloud Functions', 'Cloudflare Workers', 'edge functions', 'PaaS', 'Vercel', 'Netlify', 'Fly.io', 'Render', 'Heroku', 'Railway', 'platform engineering', 'internal developer platform'],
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
      {
        name: 'Analitik & BI',
        desc: 'Veri analizi, iş zekâsı ve görselleştirme araçları (Power BI, Tableau, Looker), raporlama ve ürün analitiği.',
        keywords: ['analytics', 'BI', 'business intelligence', 'Power BI', 'Tableau', 'Looker', 'dashboard', 'dashboards', 'data visualization', 'Metabase', 'Superset', 'reporting', 'A/B testing'],
      },
      {
        name: 'Veri Platformları',
        desc: 'Snowflake, Databricks ve BigQuery gibi veri platformları, lakehouse mimarisi, veri kataloğu ve yönetişimi.',
        keywords: ['Snowflake', 'Databricks', 'BigQuery', 'Redshift', 'data platform', 'data lake', 'lakehouse', 'Delta Lake', 'Unity Catalog', 'data catalog', 'data governance', 'Microsoft Fabric'],
      },
    ],
  },
  {
    id: 'gamedev',
    label: 'Oyun Geliştirme',
    scope: 'Oyun motorları (Unity, Unreal, Godot), grafik ve render teknolojileri, PC ve konsol platformları ile mağazaları, mobil oyun geliştirme ve iş modelleri, oyun tasarımı; yeni çıkan ve popüler oyunlar (çıkış, satış ve oyuncu ilgisi).',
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
      {
        name: 'Popüler Oyunlar',
        desc: 'Yeni çıkan ve çok satan oyunlar, oyuncu sayıları ve satış başarıları; bu oyunların arkasındaki teknik ve tasarım kararları.',
        keywords: ['best-selling', 'bestseller', 'top seller', 'sales', 'sold', 'copies', 'concurrent players', 'player count', 'Game of the Year', 'GOTY', 'The Game Awards', 'launch', 'early access', 'Steam charts', 'most played'],
      },
      {
        name: 'Oyun Tasarımı',
        desc: 'Oyun ve seviye tasarımı, anlatı, bağımsız (indie) oyun geliştirme, stüdyoların geliştirme hikâyeleri ve postmortem yazıları.',
        keywords: ['game design', 'level design', 'narrative', 'indie', 'indie game', 'postmortem', 'prototype', 'gameplay', 'game mechanics', 'GDC', 'game jam'],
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

/**
 * Alanın alt başlıkları arasından anahtar kelimelerle tahmin. Alt başlık sekmesinde yalnızca o konunun haberleri
 * görünsün diye eşik yüksektir: anahtar kelime başlıkta geçmeli ya da açıklamada en az üç kez tutmalı (3 puan).
 * Hiçbiri tutmazsa null (haber yalnızca alanın "Tümü" sekmesinde görünür).
 */
export function classifySubtopic(area: Area, title: string, excerpt: string): string | null {
  let best: string | null = null;
  let bestScore = 0;
  for (const sub of areaInfo(area).subtopics) {
    const s = subtopicScore(sub.name, title, excerpt);
    if (s > bestScore) {
      best = sub.name;
      bestScore = s;
    }
  }
  return bestScore >= 3 ? best : null;
}

/** Alt başlığın anahtar kelimelerinin başlık (3 puan) ve açıklamadaki (1 puan) eşleşme puanı. */
export function subtopicScore(name: string, title: string, excerpt: string): number {
  return score(SUBTOPIC_RULES.get(name) ?? [], title, excerpt);
}

/**
 * Siber güvenliğe özgü ifadeler. "security", "attack", "leak" gibi genel kelimeler bilerek yok: "ulusal güvenlik",
 * "kalp krizi (heart attack)" ya da "tasarım sızıntısı" gibi siber olmayan haberleri ayırmak için güçlü terimler aranır.
 */
const CYBER_PATTERNS: RegExp[] = [
  /\bvulnerabilit/i, /\bCVE-\d{4}-\d+/i, /\bCVEs?\b/, /\bexploit(?:s|ed|ing|ation)?\b/i, /\bzero[- ]day\b/i, /\b0-day\b/i,
  /\bmalware\b/i, /\bransomware\b/i, /\bphish/i, /\bsmishing\b/i, /\bspyware\b/i, /\bstalkerware\b/i, /\binfostealer/i,
  /\bstealer\b/i, /\btrojan/i, /\bbotnet/i, /\bbackdoor/i, /\brootkit/i, /\bkeylogger/i, /\bwiper\b/i, /\bbreach(?:es|ed)?\b/i,
  /\bhack(?:ed|er|ers|ing)\b/i, /\bcyber/i, /\bDDoS\b/i, /\bAPT ?\d+\b/, /\bthreat actors?\b/i, /\bthreat intelligence\b/i,
  /\bextortion\b/i, /\bcredential/i, /\bpasswords?\b/i, /\bpasskeys?\b/i, /\b(?:MFA|2FA)\b/, /\btwo-factor\b/i,
  /\bauthentication\b/i, /\bauth bypass\b/i, /\bprivilege escalation\b/i, /\bremote code execution\b/i, /\bRCE\b/,
  /\bSQL injection\b/i, /\bcommand injection\b/i, /\bXSS\b/, /\bcross-site\b/i, /\b(?:CSRF|SSRF)\b/, /\bdeserialization\b/i,
  /\bbuffer overflow\b/i, /\bmemory corruption\b/i, /\buse-after-free\b/i, /\bsandbox escape\b/i,
  /\bsupply[- ]chain (?:attack|compromise|security)\b/i, /\bmalicious (?:package|code|extension|app|npm|PyPI)/i, /\btyposquat/i,
  /\bcompromised?\b/i, /\bintrusion\b/i, /\bincident response\b/i, /\b(?:EDR|XDR|SIEM)\b/, /\bfirewall/i, /\bzero trust\b/i,
  /\bpen(?:etration )?test/i, /\bred team/i, /\bbug bounty\b/i, /\bCISA\b/, /\bKEV\b/, /\bOWASP\b/,
  /\bsecurity (?:flaw|update|patch|advisory|advisories|bug|hole|fix|researchers?|team|firm|vendor|tool|feature)s?\b/i,
  /\bpatch tuesday\b/i, /\bencrypt/i, /\bcryptograph/i, /\bpost-quantum\b/i, /\bTLS\b/, /\bspoof/i, /\bscam/i,
  /\bdark ?web\b/i, /\bdarknet\b/i, /\bespionage\b/i, /\bdata (?:leak|exposure|theft)\b/i, /\bleaked (?:data|database|records)\b/i,
  /\bexposed (?:data|database|records|credentials)\b/i, /\baccount takeover\b/i, /\bhijack/i, /\bclickjack/i, /\bjailbreak/i,
  /\battackers?\b/i, /\battack (?:chain|surface|vector|campaign|technique)s?\b/i, /\bClickFix\b/i, /\blaptop farms?\b/i,
  /\bprompt injection\b/i, /\bsecurity (?:of|for) (?:AI|LLM|agents?)\b/i, /\bTyphoon\b/, /\bLazarus\b/,
  /güvenlik açı/i, /\bzafiyet/i, /\bistismar/i, /sömürül/i, /\bsiber\b/i, /\bsiber /i, /\bfidye/i, /kimlik avı/i, /\boltalama/i,
  /zararlı yazılım/i, /kötü amaçlı/i, /casus yazılım/i, /arka kapı/i, /veri ihlal/i, /veri sızıntı/i, /\bsızdırıl/i, /\bhacklen/i,
  /bilgisayar korsan/i, /kimlik doğrulama/i, /\bparola/i, /\bşifrele/i, /\bkriptograf/i, /güvenlik yaması/i, /tehdit aktör/i,
  /siber suç/i, /\bsaldırgan/i, /\bDDoS\b/,
];

/** Metinlerden biri siber güvenliğe özgü bir ifade içeriyorsa true. */
export function isCyberSecurity(...texts: Array<string | null | undefined>): boolean {
  const text = texts.filter(Boolean).join('\n');
  return text.length > 0 && CYBER_PATTERNS.some((pattern) => pattern.test(text));
}

/** classifyArea gibi, ama verilen alan hesaba katılmaz; hiçbir alan 3 puana ulaşmazsa null. */
export function classifyAreaExcept(title: string, excerpt: string, excluded: Area): Area | null {
  let best: Area | null = null;
  let bestScore = 0;
  for (const [area, patterns] of AREA_RULES) {
    if (area === excluded) continue;
    const s = score(patterns, title, excerpt);
    if (s > bestScore) {
      best = area;
      bestScore = s;
    }
  }
  return bestScore >= 3 ? best : null;
}

/**
 * Siber Güvenlik alanına yalnızca siber güvenlik haberleri girer. Alan "security" ama metinde siber güvenliğe özgü
 * hiçbir ifade yoksa haber anahtar kelimelerle başka bir alana taşınır; uygun alan yoksa null döner (gösterilmez).
 */
export function enforceCyberArea(
  area: Area | null,
  item: { titleOriginal: string; excerptOriginal: string; titleTr?: string | null; summaryTr?: string | null },
): Area | null {
  if (area !== 'security') return area;
  if (isCyberSecurity(item.titleOriginal, item.excerptOriginal, item.titleTr, item.summaryTr)) return area;
  return classifyAreaExcept(item.titleOriginal, item.excerptOriginal, 'security');
}
