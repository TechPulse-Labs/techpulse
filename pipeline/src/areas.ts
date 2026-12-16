import type { Area, Category } from './types.ts';

/**
 * TechPulse'un on iki alanı ve her alanın alt başlıkları. Adlar uygulamadaki Keşfet ekranıyla aynıdır (alan
 * sayfasındaki sekmeler; bkz. app/lib/core/areas.dart). Yapay zekâ editörü her haberi bir alana ve o alanın bir alt
 * başlığına yerleştirir; editör çalışmadığında anahtar kelimelerle tahmin edilir. Aynı ad iki alanda bulunabilir
 * (ör. "Paketler" hem Web & Yazılım'da hem Mobil Geliştirme'de): alt başlık her zaman alanıyla birlikte değerlendirilir.
 */
export interface Subtopic {
  name: string;
  /** Alt başlığın kapsamı (editör talimatı; uygulamadaki kısa bilgi kartı metni ayrıdır). */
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
    label: 'Yapay Zeka',
    scope: 'Yapay zeka modelleri, büyük dil modelleri, kodlama asistanları, ajanlar, yapay zeka araştırmaları ve laboratuvarları.',
    keywords: [
      'AI', 'artificial intelligence', 'machine learning', 'deep learning', 'LLM', 'LLMs', 'large language model',
      'language model', 'GPT', 'ChatGPT', 'OpenAI', 'Gemini', 'Claude', 'Anthropic', 'Llama', 'Mistral', 'DeepSeek', 'Qwen',
      'transformer', 'diffusion', 'neural network', 'generative', 'chatbot', 'agent', 'agents', 'agentic', 'inference',
      'fine-tuning', 'RAG', 'embedding', 'embeddings', 'multimodal', 'reasoning', 'Copilot', 'Hugging Face', 'AGI', 'prompt',
    ],
    subtopics: [
      {
        name: 'Modeller',
        desc: 'Yeni ya da güncellenen yapay zeka modellerinin duyurusu ve tanıtımı: model sürümleri, açık ağırlıklı modeller, boyut, bağlam penceresi, fiyat ve erişim. Modeli kullanan ürünler, şirket yatırımları ve yalnızca ölçüm sonucu anlatan haberler buraya girmez.',
        keywords: ['open weights', 'open-weight', 'open-source model', 'new model', 'model release', 'releases model', 'launches model', 'checkpoint', 'context window', 'GPT-5', 'GPT-6', 'Gemini 3', 'Claude Opus', 'Claude Sonnet', 'Claude Haiku', 'Llama', 'Qwen', 'Mistral', 'DeepSeek', 'Kimi', 'GLM', 'Gemma', 'Phi-4', 'MiniMax', 'Grok'],
      },
      {
        name: "Benchmark'lar",
        desc: 'Modellerin ölçüldüğü benchmark’lar, değerlendirme (eval) yöntemleri ve liderlik tabloları; bir modelin benchmark sonuçlarını ve karşılaştırmasını ASIL konu edinen haberler.',
        keywords: ['benchmark', 'benchmarks', 'leaderboard', 'leaderboards', 'eval', 'evals', 'evaluation', 'SWE-bench', 'MMLU', 'ARC-AGI', 'GPQA', 'LMArena', 'Chatbot Arena', 'HumanEval', 'state-of-the-art', 'SOTA'],
      },
      {
        name: 'Veri Setleri',
        desc: 'Yapay zeka eğitimi ve değerlendirmesi için yayımlanan veri setleri, eğitim verisi, sentetik veri ve veri setlerinin lisansı; veri setinin kendisi ASIL konu olmalı.',
        keywords: ['dataset', 'datasets', 'training data', 'synthetic data', 'corpus', 'data set', 'pretraining data', 'Common Crawl', 'annotation', 'labeled data'],
      },
      {
        name: 'Araçlar',
        desc: 'Yapay zeka ile çalışan ve yapay zeka geliştirmeye yarayan araçlar: kod asistanları (Copilot, Cursor, Claude Code), ajanlar ve ajan çatıları, MCP, SDK ve API’ler, yerelde model çalıştırma araçları (Ollama, vLLM), yapay zeka uygulamaları ve eklentileri.',
        keywords: ['Copilot', 'Cursor', 'Claude Code', 'Codex', 'Gemini CLI', 'coding agent', 'coding assistant', 'code assistant', 'Windsurf', 'Ollama', 'vLLM', 'llama.cpp', 'LM Studio', 'ComfyUI', 'LangChain', 'LangGraph', 'MCP', 'Model Context Protocol', 'agent', 'agents', 'agentic', 'SDK', 'plugin', 'extension'],
      },
      {
        name: 'Araştırmalar',
        desc: 'Araştırma makaleleri ve laboratuvar çalışmaları: yeni yöntemler, eğitim ve çıkarım teknikleri, yorumlanabilirlik ve hizalama (alignment) araştırmaları, akademik bulgular.',
        keywords: ['research', 'researchers', 'paper', 'arXiv', 'study', 'interpretability', 'alignment', 'reinforcement learning', 'NeurIPS', 'ICML', 'ICLR', 'DeepMind', 'scientists', 'technique'],
      },
    ],
  },
  {
    id: 'security',
    label: 'Siber Güvenlik',
    scope:
      'YALNIZCA siber güvenlik: yazılım ve donanımdaki güvenlik açıkları (CVE) ve yamaları, siber saldırılar ve zararlı yazılımlar, veri ihlalleri ve sızıntıları, kimlik doğrulama ve şifreleme, yazılım tedarik zinciri saldırıları, tespit ve savunma teknolojileri. Askeri ya da ulusal güvenlik, silah ve uzay savunması, fiziksel güvenlik, iş güvenliği, ürün geri çağırma, kumar ve tüketici hukuku, siber boyutu olmayan dava, düzenleme ve siyaset haberleri bu alana GİRMEZ.',
    keywords: [
      'security', 'vulnerability', 'vulnerabilities', 'exploit', 'exploited', 'zero-day', '0-day', 'CVE', 'malware',
      'ransomware', 'phishing', 'breach', 'data breach', 'hacker', 'hackers', 'hacked', 'attackers',
      'botnet', 'backdoor', 'spyware', 'trojan', 'security patch', 'RCE', 'remote code execution', 'privilege escalation',
      'cyber', 'cyberattack', 'cybersecurity', 'infostealer', 'DDoS', 'APT', 'threat actor', 'threat actors', 'data leak',
      'credentials', 'cryptography', 'post-quantum', 'encryption',
    ],
    subtopics: [
      {
        name: 'CVE ve Exploit',
        desc: 'Belirli güvenlik açıkları (CVE), yamaları ve exploit’leri: etkilenen ürün ve sürümler, CVSS puanı, kavram kanıtı (PoC), sıfır gün açıkları ve güvenlik güncellemeleri.',
        keywords: ['CVE', 'CVEs', 'vulnerability', 'vulnerabilities', 'exploit', 'exploits', 'zero-day', '0-day', 'CVSS', 'RCE', 'remote code execution', 'patch', 'patched', 'patches', 'flaw', 'flaws', 'PoC', 'proof-of-concept', 'security update', 'Patch Tuesday'],
      },
      {
        name: 'Aktif Tehditler',
        desc: 'Şu anda süren saldırılar ve tehdit aktörleri: fidye yazılımı ve APT kampanyaları, oltalama, zararlı yazılımlar, botnet’ler, veri ihlalleri, dolandırıcılık ve aktif olarak istismar edilen açıklar.',
        keywords: ['ransomware', 'phishing', 'campaign', 'APT', 'threat actor', 'threat actors', 'malware', 'botnet', 'cyberattack', 'cyberattacks', 'breach', 'data breach', 'hackers', 'hacked', 'extortion', 'infostealer', 'spyware', 'DDoS', 'actively exploited', 'in the wild', 'scam', 'scams', 'attack', 'attacks'],
      },
      {
        name: 'Tespit Kuralları',
        desc: 'Saldırıları tespit etmeye yarayan kurallar ve teknikler: Sigma, YARA, Snort/Suricata kuralları, saldırı göstergeleri (IOC), tehdit avcılığı (threat hunting), SIEM ve EDR sorguları, MITRE ATT&CK eşlemeleri.',
        keywords: ['detection', 'detection rule', 'detection rules', 'detection engineering', 'Sigma', 'YARA', 'Snort', 'Suricata', 'IOC', 'IOCs', 'indicators of compromise', 'threat hunting', 'KQL', 'SIEM', 'EDR', 'MITRE ATT&CK', 'ATT&CK', 'IDS signatures', 'Splunk', 'Wazuh', 'Zeek'],
      },
      {
        name: 'Güvenlik Araçları',
        desc: 'Güvenlik araçlarının çıkışları, sürümleri ve yetenekleri: tarayıcılar, sızma testi ve analiz araçları, SAST/DAST, şifre yöneticileri, VPN ve güvenlik duvarları, açık kaynak güvenlik projeleri.',
        keywords: ['security tool', 'security tools', 'open-source tool', 'scanner', 'scanners', 'Burp Suite', 'Metasploit', 'Nmap', 'Wireshark', 'Kali Linux', 'ParrotOS', 'Trivy', 'Semgrep', 'Nuclei', 'Ghidra', 'CrowdSec', 'Falco', 'password manager', 'VPN', 'firewall', 'WAF', 'fuzzer', 'fuzzing', 'SAST', 'DAST'],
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
        name: "Framework'ler",
        desc: 'Web ve uygulama çatıları (framework): React, Next.js, Vue, Angular, Svelte, Astro, Django, FastAPI, Rails, Laravel, Spring ve ASP.NET gibi çatıların sürümleri, yenilikleri ve karşılaştırmaları.',
        keywords: ['framework', 'frameworks', 'React', 'Next.js', 'Vue', 'Nuxt', 'Angular', 'Svelte', 'SvelteKit', 'Astro', 'Remix', 'SolidJS', 'Django', 'FastAPI', 'Flask', 'Rails', 'Ruby on Rails', 'Laravel', 'Spring Boot', 'ASP.NET', 'NestJS', 'Express', 'Tailwind'],
      },
      {
        name: 'Paketler',
        desc: 'Paket ekosistemleri ve kütüphaneler: npm, PyPI, crates.io, Maven ve NuGet gibi depolar, paket yöneticileri (npm, pnpm, Yarn, uv, pip, Cargo), popüler kütüphanelerin sürümleri ve bağımlılık yönetimi.',
        keywords: ['npm', 'PyPI', 'pip', 'crates.io', 'Cargo', 'package', 'packages', 'package manager', 'library', 'libraries', 'dependency', 'dependencies', 'pnpm', 'Yarn', 'uv', 'Maven', 'NuGet', 'Composer', 'RubyGems', 'JSR'],
      },
      {
        name: 'Geliştirici Araçları',
        desc: 'Geliştirici araçları: IDE ve editörler, derleyiciler ve dil araç zincirleri, Git ve kod barındırma platformları, derleme, test ve hata ayıklama araçları, terminal ve komut satırı araçları.',
        keywords: ['IDE', 'VS Code', 'Visual Studio', 'JetBrains', 'IntelliJ', 'Neovim', 'Vim', 'Zed', 'Git', 'GitHub', 'GitLab', 'compiler', 'debugger', 'debugging', 'linter', 'formatter', 'build tool', 'Vite', 'webpack', 'esbuild', 'terminal emulator', 'CLI', 'test runner', 'Playwright', 'Vitest'],
      },
      {
        name: 'Breaking Changes',
        desc: 'Geriye dönük uyumsuz değişiklikler: kaldırılan ya da kullanımdan kalkan (deprecated) API’ler, destek sonu (EOL) tarihleri, büyük sürüm geçişleri, göç (migration) rehberleri ve kapanan geliştirici hizmetleri.',
        keywords: ['breaking change', 'breaking changes', 'deprecation', 'deprecated', 'deprecates', 'end of life', 'end-of-life', 'EOL', 'end of support', 'ends support', 'migration', 'migrate', 'sunset', 'shuts down', 'shutting down', 'discontinued', 'backward compatibility', 'incompatible', 'removal'],
      },
      {
        name: 'Web Standartları',
        desc: 'Web platformu standartları: W3C, WHATWG, TC39 (ECMAScript) ve IETF; yeni HTML, CSS ve JavaScript özellikleri, tarayıcı API’leri ve desteği (Baseline), WebAssembly, WebGPU ve erişilebilirlik standartları.',
        keywords: ['W3C', 'WHATWG', 'TC39', 'ECMAScript', 'HTML spec', 'HTML element', 'CSS', 'Baseline', 'web standard', 'web standards', 'web platform', 'Web API', 'WebAssembly', 'WebGPU', 'HTTP/3', 'QUIC', 'IETF', 'RFC', 'WCAG', 'Interop', 'browser support', 'Web Components'],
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
        name: "SDK'lar",
        desc: 'Mobil platform SDK’ları ve çatıları: Android SDK ve API seviyeleri, Android Studio, iOS SDK ve Xcode, Jetpack (Compose), SwiftUI, Kotlin ve Swift, Flutter, React Native ve Kotlin Multiplatform sürümleri ve yenilikleri.',
        keywords: ['SDK', 'SDKs', 'Android SDK', 'NDK', 'iOS SDK', 'Xcode', 'Android Studio', 'Jetpack', 'Jetpack Compose', 'SwiftUI', 'Swift', 'Kotlin', 'Flutter', 'React Native', 'Kotlin Multiplatform', 'Compose Multiplatform', '.NET MAUI', 'Expo', 'API level', 'beta'],
      },
      {
        name: 'Paketler',
        desc: 'Mobil paket ekosistemleri ve kütüphaneler: pub.dev, CocoaPods, Swift Package Manager, Gradle ve Maven bağımlılıkları; popüler mobil kütüphanelerin ve eklentilerin sürümleri.',
        keywords: ['pub.dev', 'package', 'packages', 'library', 'libraries', 'CocoaPods', 'Swift Package Manager', 'SPM', 'Gradle', 'Maven', 'dependency', 'dependencies', 'plugin', 'plugins'],
      },
      {
        name: 'Mağaza Kuralları',
        desc: 'App Store ve Google Play kuralları: inceleme yönergeleri, politika değişiklikleri, komisyonlar, hedef API seviyesi zorunlulukları, geliştirici doğrulaması, alternatif mağazalar ve düzenlemeler (DMA).',
        keywords: ['App Store', 'Google Play', 'Play Store', 'app review', 'review guidelines', 'guidelines', 'policy', 'policies', 'commission', 'sideloading', 'Digital Markets Act', 'DMA', 'alternative app store', 'rejected', 'rejection', 'target API level', 'developer verification', 'Play Console', 'App Store Connect', 'TestFlight'],
      },
      {
        name: 'Performans',
        desc: 'Mobil uygulama performansı: açılış süresi, bellek, pil tüketimi, kare hızı (jank), uygulama boyutu, çökme oranları; profil çıkarma ve optimizasyon teknikleri (Baseline Profiles, R8, Impeller).',
        keywords: ['performance', 'startup time', 'app size', 'memory', 'battery', 'battery life', 'jank', 'frame rate', 'FPS', 'profiling', 'profiler', 'Baseline Profiles', 'optimization', 'optimize', 'ANR', 'crash rate', 'Impeller', 'R8', 'Hermes'],
      },
      {
        name: 'Breaking Changes',
        desc: 'Mobil platformlarda geriye dönük uyumsuz değişiklikler: yeni Android ve iOS sürümlerindeki davranış değişiklikleri, kaldırılan ya da kullanımdan kalkan API’ler, zorunlu geçişler ve göç (migration) rehberleri.',
        keywords: ['breaking change', 'breaking changes', 'behavior changes', 'behaviour changes', 'deprecation', 'deprecated', 'deprecates', 'end of life', 'end of support', 'migration', 'migrate', 'removed', 'removal', 'mandatory', 'required by', 'deadline', 'sunset'],
      },
    ],
  },
  {
    id: 'embedded',
    label: 'Gömülü & Donanım',
    scope: 'İşlemciler, GPU ve yapay zeka hızlandırıcıları, bilgisayar donanımı (ekran kartı, RAM, SSD), mikrodenetleyiciler ve geliştirme kartları, firmware ve gömülü yazılım, IoT; savunma, havacılık, otomotiv ve robotikteki elektronik ve gömülü sistemler.',
    keywords: [
      'chip', 'chips', 'semiconductor', 'CPU', 'GPU', 'GPUs', 'NPU', 'TPU', 'processor', 'Nvidia', 'AMD', 'Intel', 'Qualcomm',
      'TSMC', 'RISC-V', 'Arm', 'silicon', 'hardware', 'ESP32', 'STM32', 'Raspberry Pi', 'Arduino', 'microcontroller', 'MCU',
      'firmware', 'embedded', 'FPGA', 'IoT', 'RTOS', 'Zephyr', 'HBM', 'DRAM', 'SSD', 'graphics card', 'GeForce', 'Radeon', 'RTX',
      'Ryzen', 'DDR5', 'NVMe', 'motherboard', 'robotics', 'robot', 'drone', 'drones', 'avionics', 'radar', 'automotive',
    ],
    subtopics: [
      {
        name: 'Mikrodenetleyiciler',
        desc: 'Mikrodenetleyiciler ve geliştirme kartları: ESP32, STM32, RP2040/RP2350 (Raspberry Pi Pico), Arduino, nRF, PIC ve AVR; yeni çipler, kartlar, SDK’lar ve bunları programlama.',
        keywords: ['microcontroller', 'microcontrollers', 'MCU', 'MCUs', 'ESP32', 'ESP8266', 'STM32', 'RP2040', 'RP2350', 'Raspberry Pi Pico', 'Arduino', 'nRF52', 'nRF54', 'PIC', 'AVR', 'ATmega', 'Cortex-M', 'MicroPython', 'CircuitPython', 'Teensy'],
      },
      {
        name: 'RTOS ve Firmware',
        desc: 'Gerçek zamanlı işletim sistemleri (Zephyr, FreeRTOS, NuttX, ThreadX), firmware ve önyükleyiciler (UEFI, BIOS, U-Boot), gömülü Linux (Yocto, Buildroot), aygıt sürücüleri ve OTA güncellemeleri.',
        keywords: ['RTOS', 'FreeRTOS', 'Zephyr', 'NuttX', 'RIOT', 'ThreadX', 'firmware', 'bootloader', 'UEFI', 'BIOS', 'U-Boot', 'embedded Linux', 'Yocto', 'Buildroot', 'OTA', 'device driver', 'drivers', 'ESPHome', 'Tasmota'],
      },
      {
        name: 'Protokoller',
        desc: 'Donanım ve bağlantı protokolleri: Matter, Thread, Zigbee, Z-Wave, Bluetooth/BLE, Wi-Fi, LoRaWAN, MQTT, CAN, Modbus, I2C, SPI, UART, USB, PCIe, Ethernet ve bu standartların yeni sürümleri.',
        keywords: ['protocol', 'protocols', 'Matter', 'Thread', 'Zigbee', 'Z-Wave', 'Bluetooth', 'BLE', 'Wi-Fi', 'Wi-Fi 7', 'Wi-Fi 8', 'LoRa', 'LoRaWAN', 'MQTT', 'CAN bus', 'Modbus', 'I2C', 'SPI', 'UART', 'USB4', 'Thunderbolt', 'PCIe', 'Ethernet', 'NFC', 'UWB'],
      },
      {
        name: 'Donanım Araçları',
        desc: 'Donanım geliştirme araçları: osiloskop, mantık analizörü, multimetre, hata ayıklayıcılar (JTAG/SWD), PCB tasarım yazılımları (KiCad, Altium), geliştirme kitleri, 3D yazıcı, CNC ve test ekipmanları.',
        keywords: ['oscilloscope', 'logic analyzer', 'multimeter', 'KiCad', 'Altium', 'EDA', 'PCB', 'PCBs', 'soldering', 'JTAG', 'SWD', 'OpenOCD', 'PlatformIO', 'Arduino IDE', 'dev board', 'development board', 'dev kit', 'evaluation board', '3D printer', '3D printing', 'CNC', 'test equipment', 'Flipper Zero'],
      },
      {
        name: 'Errata ve Güvenlik',
        desc: 'Donanım hataları ve donanım güvenliği: silikon hataları (errata), mikrokod güncellemeleri, yan kanal saldırıları, firmware açıkları, güvenli önyükleme ve TPM; kusur nedeniyle geri çağrılan ya da sevkiyatı durdurulan donanımlar.',
        keywords: ['errata', 'erratum', 'silicon bug', 'hardware bug', 'hardware vulnerability', 'side-channel', 'side channel', 'Spectre', 'Meltdown', 'Rowhammer', 'fault injection', 'glitching', 'secure boot', 'TrustZone', 'TPM', 'microcode', 'product recall', 'recalled', 'defect', 'defective', 'faulty'],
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
        name: 'Kubernetes',
        desc: 'Kubernetes ve konteyner ekosistemi: Kubernetes sürümleri, Docker ve containerd, Helm, service mesh (Istio, Cilium), yönetilen Kubernetes servisleri (EKS, AKS, GKE) ve CNCF projeleri.',
        keywords: ['Kubernetes', 'K8s', 'kubectl', 'Helm', 'container', 'containers', 'Docker', 'containerd', 'pods', 'EKS', 'AKS', 'GKE', 'OpenShift', 'Istio', 'Cilium', 'service mesh', 'K3s', 'CNCF', 'Kubernetes operator'],
      },
      {
        name: 'IaC ve Otomasyon',
        desc: 'Kod olarak altyapı ve otomasyon: Terraform, OpenTofu, Pulumi, Ansible, CloudFormation, Bicep, Crossplane; yapılandırma yönetimi ve GitOps ile altyapı otomasyonu.',
        keywords: ['Terraform', 'OpenTofu', 'Pulumi', 'Ansible', 'Chef', 'Puppet', 'CloudFormation', 'Bicep', 'AWS CDK', 'Crossplane', 'infrastructure as code', 'IaC', 'infrastructure automation', 'GitOps', 'configuration management', 'Packer'],
      },
      {
        name: 'CI/CD Araçları',
        desc: 'Sürekli entegrasyon ve teslim araçları: GitHub Actions, GitLab CI, Jenkins, CircleCI, Tekton, Argo CD ve Flux; derleme ve dağıtım hatları (pipeline), sürüm ve dağıtım yönetimi.',
        keywords: ['CI/CD', 'continuous integration', 'continuous delivery', 'continuous deployment', 'GitHub Actions', 'GitLab CI', 'Jenkins', 'CircleCI', 'Buildkite', 'Argo CD', 'Flux', 'Tekton', 'build pipeline', 'deployment pipeline', 'release pipeline', 'feature flags', 'canary', 'blue-green'],
      },
      {
        name: 'Bulut Servisleri',
        desc: 'Bulut sağlayıcılarının servisleri: AWS, Azure, Google Cloud, Cloudflare, Oracle Cloud ve diğerlerinin yeni hizmetleri, fiyat değişiklikleri, yeni bölgeler, kapanan hizmetler ve büyük bulut etkinliklerindeki duyurular; veri merkezi yatırımları.',
        keywords: ['AWS', 'Amazon Web Services', 'Azure', 'Google Cloud', 'GCP', 'Cloudflare', 'Oracle Cloud', 'DigitalOcean', 'Hetzner', 'Lambda', 'S3', 'EC2', 'serverless', 're:Invent', 'Ignite', 'Cloud Next', 'data center', 'data centers', 'cloud region'],
      },
      {
        name: 'Kesintiler ve Güvenlik',
        desc: 'Bulut kesintileri ve bulut güvenliği: platform kesintileri ve kök neden analizleri (postmortem), güvenilirlik ve izleme (SRE, gözlemlenebilirlik), yanlış yapılandırma, kimlik ve erişim yönetimi (IAM), sızan anahtarlar ve bulut ortamlarındaki ihlaller.',
        keywords: ['outage', 'outages', 'downtime', 'incident', 'disruption', 'postmortem', 'post-mortem', 'root cause', 'status page', 'SRE', 'reliability', 'observability', 'monitoring', 'Prometheus', 'Grafana', 'OpenTelemetry', 'cloud security', 'misconfiguration', 'IAM', 'leaked keys', 'exposed'],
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
        name: 'Veri Kaynakları',
        desc: 'Açık veri ve veri kaynakları: yeni yayımlanan veri setleri, açık veri portalları, resmi istatistikler, veri API’leri ve web kazıma (scraping) ile veri toplama.',
        keywords: ['dataset', 'datasets', 'open data', 'data source', 'data sources', 'public data', 'data portal', 'census', 'Kaggle', 'scraping', 'web scraping', 'data API', 'CSV', 'statistics office'],
      },
      {
        name: 'Veri Mühendisliği',
        desc: 'Veri mühendisliği: ETL/ELT ve veri hatları, Spark, Kafka, Flink, Airflow, dbt; veri ambarları ve lakehouse (Snowflake, Databricks, BigQuery, Iceberg, Delta Lake), veri modelleme ve veri kalitesi.',
        keywords: ['ETL', 'ELT', 'data pipeline', 'data pipelines', 'Spark', 'Kafka', 'Flink', 'Airflow', 'dbt', 'Dagster', 'Iceberg', 'Delta Lake', 'Hudi', 'lakehouse', 'data warehouse', 'Snowflake', 'Databricks', 'BigQuery', 'Redshift', 'streaming', 'CDC', 'data engineering', 'Parquet', 'data modeling'],
      },
      {
        name: 'Kütüphaneler',
        desc: 'Veri bilimi kütüphaneleri: pandas, Polars, NumPy, SciPy, scikit-learn, PyTorch, TensorFlow, XGBoost, DuckDB ve Arrow; yeni sürümler, özellikler ve karşılaştırmalar.',
        keywords: ['pandas', 'Polars', 'NumPy', 'SciPy', 'scikit-learn', 'sklearn', 'PyTorch', 'TensorFlow', 'JAX', 'XGBoost', 'LightGBM', 'DuckDB', 'Arrow', 'PyArrow', 'Dask', 'Python library', 'library', 'libraries'],
      },
      {
        name: 'İstatistik ve Deney',
        desc: 'İstatistik ve deney tasarımı: A/B testleri, hipotez testi, nedensel çıkarım, Bayesçi yöntemler, tahmin (forecasting) ve zaman serisi, örnekleme ve yanlılık; deney takibi ve model değerlendirme.',
        keywords: ['statistics', 'statistical', 'A/B test', 'A/B testing', 'experiment', 'experiments', 'experimentation', 'hypothesis', 'p-value', 'Bayesian', 'causal inference', 'regression', 'forecasting', 'time series', 'sampling', 'confidence interval', 'MLflow', 'Optuna', 'statsmodels', 'PCA', 'probability'],
      },
      {
        name: 'Görselleştirme',
        desc: 'Veri görselleştirme ve panolar: grafik kütüphaneleri (Matplotlib, Plotly, Seaborn, D3), iş zekası araçları (Power BI, Tableau, Looker, Superset), pano tasarımı ve veriyle hikaye anlatımı.',
        keywords: ['visualization', 'visualisation', 'data visualization', 'chart', 'charts', 'dashboard', 'dashboards', 'Matplotlib', 'Plotly', 'Seaborn', 'D3', 'D3.js', 'Tableau', 'Power BI', 'Looker', 'Superset', 'infographic', 'plot', 'plots'],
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
        name: 'Oyun Motorları',
        desc: 'Oyun motorları: Unity, Unreal Engine, Godot, Bevy, GameMaker ve diğer motorların sürümleri, özellikleri, lisans ve fiyat değişiklikleri; motorlarla oyun geliştirme.',
        keywords: ['game engine', 'game engines', 'Unity', 'Unreal', 'Unreal Engine', 'Godot', 'Bevy', 'GameMaker', 'Defold', 'O3DE', 'Stride', 'CryEngine', 'Source 2', 'MonoGame', 'Phaser'],
      },
      {
        name: 'Grafik ve Shader',
        desc: 'Oyun grafikleri: shader programlama, render teknikleri, ışın ve yol izleme, DLSS/FSR/XeSS gibi ölçekleme ve kare üretimi, Vulkan, DirectX ve Metal gibi grafik API’leri.',
        keywords: ['shader', 'shaders', 'rendering', 'renderer', 'ray tracing', 'path tracing', 'DLSS', 'FSR', 'XeSS', 'Vulkan', 'DirectX', 'Metal', 'OpenGL', 'graphics API', 'neural rendering', 'frame generation', 'upscaling', 'Nanite', 'Lumen'],
      },
      {
        name: 'Fizik ve AI',
        desc: 'Oyunlarda fizik ve yapay zeka: fizik motorları (Havok, PhysX, Jolt, Box2D), çarpışma ve simülasyon, NPC davranışları, yol bulma (pathfinding), prosedürel üretim ve oyunlarda üretken yapay zeka kullanımı.',
        keywords: ['physics', 'physics engine', 'Havok', 'PhysX', 'Jolt', 'Box2D', 'Rapier', 'collision', 'ragdoll', 'NPC', 'NPCs', 'game AI', 'pathfinding', 'navmesh', 'behavior tree', 'procedural generation', 'procedural', 'AI voices', 'AI-generated'],
      },
      {
        name: 'Asset ve Araçlar',
        desc: 'Oyun geliştirme araçları ve varlıklar (asset): Blender, Houdini, Substance, ZBrush, Aseprite gibi içerik üretim araçları, asset mağazaları ve paketleri, animasyon, ses (FMOD, Wwise), seviye düzenleyicileri ve modlama araçları.',
        keywords: ['asset', 'assets', 'Blender', 'Maya', 'Houdini', 'Substance', 'ZBrush', 'Aseprite', 'Tiled', 'LDtk', 'Asset Store', 'asset pack', 'sprite', 'sprites', 'animation', 'sound design', 'FMOD', 'Wwise', 'level editor', 'modding', 'mod tools'],
      },
      {
        name: 'Mağaza',
        desc: 'Oyun mağazaları ve platformların iş modeli: Steam, Epic Games Store, PlayStation Store, Xbox, Nintendo eShop ve mobil oyun mağazaları; satış ve çok satanlar listeleri, fiyatlandırma, mağaza kuralları, gelir payı ve yeni çıkan oyunların satış performansı.',
        keywords: ['Steam', 'Epic Games Store', 'PlayStation Store', 'Xbox Store', 'Nintendo eShop', 'eShop', 'Game Pass', 'storefront', 'store', 'sales', 'sold', 'copies', 'revenue', 'wishlist', 'wishlists', 'Steam Next Fest', 'pricing', 'best-selling', 'top sellers', 'refund'],
      },
    ],
  },
  {
    id: 'os',
    label: 'İşletim Sistemleri',
    scope: 'Masaüstü ve sunucu işletim sistemleri: Linux dağıtımları ve çekirdeği, Windows, macOS, BSD; sürümler, güncellemeler, sürücüler, dosya sistemleri ve destek sonu tarihleri. Telefon işletim sistemleri (Android, iOS) Mobil Geliştirme alanındadır.',
    keywords: [
      'Linux', 'Linux kernel', 'kernel', 'Windows', 'Windows 11', 'Windows 10', 'Windows Server', 'macOS', 'Ubuntu', 'Fedora',
      'Debian', 'Arch Linux', 'Red Hat', 'RHEL', 'openSUSE', 'Linux Mint', 'FreeBSD', 'OpenBSD', 'distro', 'distribution',
      'GNOME', 'KDE', 'Wayland', 'systemd', 'operating system', 'ChromeOS', 'Windows Update',
    ],
    subtopics: [
      {
        name: 'Linux',
        desc: 'Linux dağıtımları (Ubuntu, Fedora, Debian, Arch, Mint, RHEL) ve masaüstü ortamları (GNOME, KDE); yeni sürümler, paket yönetimi ve Linux kullanımı.',
        keywords: ['Ubuntu', 'Fedora', 'Debian', 'Arch Linux', 'Linux Mint', 'RHEL', 'Red Hat', 'openSUSE', 'Pop!_OS', 'elementary OS', 'distro', 'distros', 'GNOME', 'KDE', 'Plasma', 'Flatpak', 'Snap', 'Wayland', 'Linux desktop'],
      },
      {
        name: 'Windows',
        desc: 'Windows 10 ve 11, Windows Server; yeni özellikler, Insider sürümleri, aylık güncellemeler ve Windows ile ilgili sorunlar.',
        keywords: ['Windows', 'Windows 11', 'Windows 10', 'Windows Server', 'Windows Insider', 'Windows Update', 'Copilot+ PC', 'File Explorer', 'Start menu', 'Microsoft Store', 'WSL'],
      },
      {
        name: 'macOS',
        desc: 'Apple’ın masaüstü işletim sistemi macOS: yeni sürümler ve güncellemeler, özellikler, Apple Silicon ve Mac yazılımları.',
        keywords: ['macOS', 'Mac', 'Macs', 'MacBook', 'iMac', 'Mac mini', 'Apple Silicon', 'Finder', 'Sequoia', 'Tahoe', 'Xcode'],
      },
      {
        name: 'Çekirdek ve Sürücüler',
        desc: 'İşletim sistemi çekirdekleri (Linux, Windows NT, XNU, BSD), sürücüler, dosya sistemleri, zamanlayıcı ve bellek yönetimi gibi alt düzey konular.',
        keywords: ['kernel', 'Linux kernel', 'Linux 6', 'Linux 7', 'driver', 'drivers', 'filesystem', 'file system', 'Btrfs', 'ext4', 'XFS', 'ZFS', 'Bcachefs', 'scheduler', 'Mesa', 'Rust for Linux', 'FreeBSD', 'OpenBSD', 'NetBSD'],
      },
      {
        name: 'Sürümler ve Destek',
        desc: 'İşletim sistemlerinin yeni sürüm takvimleri, uzun süreli destek (LTS) sürümleri, destek sonu (EOL) tarihleri ve yükseltme rehberleri.',
        keywords: ['end of life', 'end-of-life', 'EOL', 'end of support', 'LTS', 'long-term support', 'release date', 'released', 'upgrade', 'support ends', 'extended security updates', 'ESU'],
      },
    ],
  },
  {
    id: 'network',
    label: 'Ağ ve İnternet',
    scope: 'Bilgisayar ağları ve internet altyapısı: ağ protokolleri (IP, BGP, DNS, TCP), yönlendirici ve anahtar gibi ağ donanımları, Wi-Fi, 5G ve fiber bağlantılar, internet kesintileri ve denizaltı kabloları, ağ yönetimi ve ağ güvenliği.',
    keywords: [
      'network', 'networks', 'networking', 'internet', 'router', 'routers', 'network switch', 'BGP', 'DNS', 'IPv6', 'IPv4',
      'TCP', 'QUIC', 'HTTP/3', 'Wi-Fi', 'WiFi', 'Wi-Fi 7', '5G', '6G', 'fiber', 'broadband', 'bandwidth', 'latency',
      'subsea cable', 'submarine cable', 'ISP', 'telecom', 'Cisco', 'Juniper', 'Arista', 'SD-WAN', 'VPN', 'outage',
    ],
    subtopics: [
      {
        name: 'Protokoller',
        desc: 'İnternet ve ağ protokolleri: IP, IPv6, BGP, DNS, TCP, QUIC, HTTP/3, TLS; IETF standartları ve yönlendirme.',
        keywords: ['BGP', 'DNS', 'DNSSEC', 'IPv6', 'IPv4', 'TCP', 'UDP', 'QUIC', 'HTTP/3', 'RFC', 'IETF', 'routing', 'RPKI', 'MPLS', 'OSPF', 'protocol', 'protocols'],
      },
      {
        name: 'Ağ Donanımı',
        desc: 'Yönlendiriciler, anahtarlar, güvenlik duvarları ve veri merkezi ağ donanımları; Cisco, Juniper, Arista, Nokia gibi üreticilerin ürünleri.',
        keywords: ['router', 'routers', 'switch', 'switches', 'Cisco', 'Juniper', 'Arista', 'Nokia', 'Ericsson', 'Huawei', 'HPE Aruba', 'Ubiquiti', 'MikroTik', 'Ethernet', '400G', '800G', 'optical', 'transceiver', 'data center network'],
      },
      {
        name: 'Kablosuz ve Mobil',
        desc: 'Wi-Fi 7, 5G, 6G ve uydu internet gibi kablosuz bağlantı teknolojileri, mobil operatörler ve spektrum.',
        keywords: ['Wi-Fi', 'WiFi', 'Wi-Fi 7', 'Wi-Fi 8', '5G', '6G', 'LTE', 'spectrum', 'Starlink', 'satellite', 'mobile operator', 'carrier', 'carriers', 'Open RAN', 'wireless'],
      },
      {
        name: 'İnternet Altyapısı',
        desc: 'İnternetin fiziksel ve küresel altyapısı: denizaltı kabloları, fiber, internet değişim noktaları, CDN’ler, internet kesintileri ve sansür ölçümleri.',
        keywords: ['subsea cable', 'submarine cable', 'undersea cable', 'fiber', 'fibre', 'broadband', 'IXP', 'internet exchange', 'CDN', 'outage', 'outages', 'shutdown', 'internet shutdown', 'connectivity', 'ISP', 'peering'],
      },
      {
        name: 'Ağ Yönetimi ve Güvenliği',
        desc: 'Ağ yönetimi, otomasyon ve izleme; SD-WAN, SASE, VPN, sıfır güven ağları ve ağ katmanındaki saldırılar (DDoS gibi).',
        keywords: ['SD-WAN', 'SASE', 'VPN', 'zero trust', 'firewall', 'firewalls', 'DDoS', 'network automation', 'network monitoring', 'observability', 'NetOps', 'SNMP', 'packet', 'packets'],
      },
    ],
  },
  {
    id: 'programming',
    label: 'Programlama Dilleri',
    scope: 'Programlama dilleri ve dillerin kendisi: Python, Java, C ve C++, C#, Go, Rust, JavaScript ve TypeScript, Kotlin, Swift gibi dillerin yeni sürümleri ve özellikleri, derleyiciler ve çalışma ortamları, algoritmalar ve kod yazma pratikleri. Web çatıları ve paket ekosistemleri Web & Yazılım alanındadır.',
    keywords: [
      'programming language', 'programming languages', 'programming', 'Python', 'Java', 'JDK', 'C++', 'C#', 'Golang',
      'Rust', 'TypeScript', 'JavaScript', 'Kotlin', 'Swift', 'Ruby', 'PHP', 'Zig', 'Haskell', 'compiler', 'compilers', 'LLVM',
      'GCC', 'interpreter', 'runtime', 'algorithm', 'algorithms', '.NET',
    ],
    subtopics: [
      {
        name: 'Dil Sürümleri',
        desc: 'Programlama dillerinin yeni sürümleri ve eklenen dil özellikleri: Python, Java, C++, C#, Go, Rust, TypeScript, Kotlin, Swift, Ruby ve PHP.',
        keywords: ['Python 3', 'Java 2', 'JDK', 'C++26', 'C++23', 'C# 14', 'Go 1', 'Rust 1', 'TypeScript 6', 'TypeScript 7', 'Kotlin 2', 'Swift 6', 'Ruby 3', 'Ruby 4', 'PHP 8', 'PHP 9', 'released', 'release', 'language feature', 'proposal', 'PEP', 'JEP'],
      },
      {
        name: 'Derleyiciler ve Çalışma Ortamları',
        desc: 'Derleyiciler (GCC, LLVM, Clang), yorumlayıcılar ve sanal makineler (CPython, JVM, .NET CLR, V8), çöp toplama ve performans.',
        keywords: ['compiler', 'compilers', 'GCC', 'LLVM', 'Clang', 'CPython', 'PyPy', 'JVM', 'GraalVM', 'CLR', 'V8', 'WebAssembly', 'Wasm', 'JIT', 'garbage collection', 'garbage collector', 'GC', 'interpreter', 'runtime'],
      },
      {
        name: 'Algoritmalar',
        desc: 'Algoritmalar ve veri yapıları, karmaşıklık, rekabetçi programlama ve kodlama mülakatları.',
        keywords: ['algorithm', 'algorithms', 'data structure', 'data structures', 'sorting', 'hash table', 'graph', 'dynamic programming', 'complexity', 'Big O', 'LeetCode', 'competitive programming', 'Advent of Code', 'coding interview'],
      },
      {
        name: 'Kod Kalitesi',
        desc: 'Temiz kod, test yazma, yeniden düzenleme (refactoring), tasarım desenleri, kod incelemesi ve yazılımcı verimliliği.',
        keywords: ['clean code', 'refactoring', 'refactor', 'unit test', 'unit tests', 'unit testing', 'TDD', 'design pattern', 'design patterns', 'code review', 'linter', 'type checking', 'technical debt', 'best practices'],
      },
      {
        name: 'Öğrenme',
        desc: 'Programlamaya başlangıç, eğitim kaynakları, dil öğrenme rehberleri, popüler dil sıralamaları ve yazılımcı kariyeri.',
        keywords: ['tutorial', 'tutorials', 'beginner', 'beginners', 'learn', 'learning', 'course', 'TIOBE', 'Stack Overflow survey', 'developer survey', 'career', 'bootcamp', 'roadmap'],
      },
    ],
  },
  {
    id: 'business',
    label: 'İş ve Kurumsal Teknoloji',
    scope: 'Şirketlerin teknolojiyi nasıl kullandığı: ERP ve CRM gibi kurumsal yazılımlar (SAP, Oracle, Microsoft Dynamics, Salesforce), iş zekası ve veri analitiği, dijital dönüşüm, süreç otomasyonu, tedarik zinciri ve akıllı üretim (Endüstri 4.0), BT yönetimi. Yönetim bilişim sistemleri ve endüstri mühendisliği okurlarına yöneliktir.',
    keywords: [
      'ERP', 'CRM', 'SAP', 'S/4HANA', 'Oracle', 'Dynamics 365', 'Salesforce', 'Workday', 'ServiceNow', 'enterprise', 'CIO',
      'CIOs', 'digital transformation', 'business intelligence', 'BI', 'Power BI', 'Tableau', 'analytics', 'supply chain',
      'manufacturing', 'Industry 4.0', 'automation', 'RPA', 'process mining', 'logistics', 'startup', 'startups',
    ],
    subtopics: [
      {
        name: 'ERP ve CRM',
        desc: 'Kurumsal kaynak planlama (ERP) ve müşteri ilişkileri yönetimi (CRM) yazılımları: SAP, Oracle, Microsoft Dynamics 365, Salesforce, Workday; yeni sürümler, geçiş projeleri ve lisans değişiklikleri.',
        keywords: ['ERP', 'CRM', 'SAP', 'S/4HANA', 'RISE with SAP', 'Oracle', 'NetSuite', 'Dynamics 365', 'Salesforce', 'Workday', 'HCM', 'Odoo', 'Infor', 'Epicor'],
      },
      {
        name: 'İş Zekası ve Analitik',
        desc: 'İş zekası (BI) ve veri analitiği: Power BI, Tableau, Looker, Qlik gibi araçlar, raporlama, karar destek ve kurumların veriyi kullanması.',
        keywords: ['business intelligence', 'BI', 'Power BI', 'Tableau', 'Looker', 'Qlik', 'analytics', 'dashboard', 'dashboards', 'reporting', 'KPI', 'KPIs', 'data-driven', 'Microsoft Fabric', 'Snowflake', 'Databricks'],
      },
      {
        name: 'Dijital Dönüşüm',
        desc: 'Şirketlerin dijital dönüşüm projeleri, kurumsal yapay zeka kullanımı, BT stratejisi, BT bütçeleri ve CIO’ların gündemi.',
        keywords: ['digital transformation', 'CIO', 'CIOs', 'IT leaders', 'IT strategy', 'IT budget', 'IT spending', 'enterprise AI', 'modernization', 'legacy', 'Gartner', 'IDC', 'Forrester', 'adoption'],
      },
      {
        name: 'Süreç ve Otomasyon',
        desc: 'İş süreçleri yönetimi ve otomasyonu: RPA, süreç madenciliği (process mining), iş akışı araçları, düşük kodlu (low-code) platformlar ve kurumsal ajanlar.',
        keywords: ['RPA', 'robotic process automation', 'process mining', 'workflow', 'workflows', 'BPM', 'low-code', 'no-code', 'UiPath', 'Celonis', 'ServiceNow', 'Power Automate', 'automation', 'Lean', 'Six Sigma'],
      },
      {
        name: 'Tedarik Zinciri ve Üretim',
        desc: 'Tedarik zinciri ve lojistik yazılımları, akıllı fabrikalar, Endüstri 4.0, MES, dijital ikiz, planlama ve stok yönetimi.',
        keywords: ['supply chain', 'logistics', 'warehouse', 'inventory', 'procurement', 'manufacturing', 'manufacturer', 'factory', 'factories', 'smart factory', 'Industry 4.0', 'MES', 'digital twin', 'demand planning', 'forecasting'],
      },
    ],
  },
];

export const AREA_IDS: readonly Area[] = AREA_INFO.map((a) => a.id);

/** Bütün alt başlık adları (tekrarsız; aynı ad birden çok alanda olabilir). */
export const SUBTOPIC_NAMES: readonly string[] = [...new Set(AREA_INFO.flatMap((a) => a.subtopics.map((s) => s.name)))];

export function areaInfo(id: Area): AreaInfo {
  return AREA_INFO.find((a) => a.id === id)!;
}

export function areaLabel(id: Area): string {
  return areaInfo(id).label;
}

/** Ad, verilen alanın alt başlıklarından biri mi? (Aynı ad başka bir alanda da olabilir.) */
export function isSubtopicOf(area: Area | null | undefined, name: string | null | undefined): boolean {
  if (!area || !name) return false;
  return AREA_INFO.find((a) => a.id === area)?.subtopics.some((s) => s.name === name) ?? false;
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
    case 'os':
    case 'programming':
      return 'dev';
    case 'data':
      return 'data';
    case 'embedded':
      return 'hardware';
    case 'cloud':
    case 'network':
      return 'cloud';
    case 'mobile':
      return 'mobile';
    case 'business':
      return 'industry';
  }
}

function escapeRegExp(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

const compile = (words: string[]) =>
  words.map((word) => new RegExp(`(?<![\\p{L}\\p{N}])${escapeRegExp(word)}(?![\\p{L}\\p{N}])`, 'iu'));

const AREA_RULES = new Map(AREA_INFO.map((a) => [a.id, compile(a.keywords)]));
const subtopicKey = (area: Area, name: string) => `${area}/${name}`;
const SUBTOPIC_RULES = new Map(AREA_INFO.flatMap((a) => a.subtopics.map((s) => [subtopicKey(a.id, s.name), compile(s.keywords)] as const)));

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
    const s = subtopicScore(area, sub.name, title, excerpt);
    if (s > bestScore) {
      best = sub.name;
      bestScore = s;
    }
  }
  return bestScore >= 3 ? best : null;
}

/** Alanın alt başlığına ait anahtar kelimelerin başlık (3 puan) ve açıklamadaki (1 puan) eşleşme puanı. */
export function subtopicScore(area: Area, name: string, title: string, excerpt: string): number {
  return score(SUBTOPIC_RULES.get(subtopicKey(area, name)) ?? [], title, excerpt);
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
