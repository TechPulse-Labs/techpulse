import type { Area } from '../types.ts';
import { fetchJson } from '../util.ts';

/**
 * Alan sayfalarındaki "Son sürümler" listeleri: alt başlık sekmelerinde geliştiricilerin takip ettiği araç, dil ve
 * kütüphanelerin en son kararlı sürümü (sekme adı `subtopic`; bkz. areas.ts). Sürüm bilgisi GitHub Releases'tan
 * (resmî depo) ya da depoda sürüm yayımlamayan projelerde endoflife.date'ten okunur. `desc` uygulamada gösterilen
 * kısa Türkçe tanımdır.
 */
export interface ReleaseProject {
  id: string;
  name: string;
  area: Area;
  subtopic: string;
  desc: string;
  /** GitHub deposu (owner/name). */
  repo?: string;
  /** Depoda birden çok ürünün sürümü varsa yalnızca bu etiketlere uyanlar (ör. Polars'ın Python sürümleri). */
  tag?: RegExp;
  /** endoflife.date ürün kimliği. */
  eol?: string;
  /** Özel kaynak (ör. Flutter'ın resmî sürüm listesi). */
  custom?: 'flutter';
  homepage: string;
}

const P = (
  area: Area,
  subtopic: string,
  id: string,
  name: string,
  desc: string,
  source: { repo?: string; eol?: string; tag?: RegExp; custom?: 'flutter' },
  homepage: string,
): ReleaseProject => ({ id, name, area, subtopic, desc, homepage, ...source });

export const RELEASE_PROJECTS: ReleaseProject[] = [
  // Yapay zekâ
  P('ai', 'Araçlar', 'ollama', 'Ollama', 'Açık modelleri bilgisayarda tek komutla indirip çalıştırır.', { repo: 'ollama/ollama' }, 'https://ollama.com'),
  P('ai', 'Araçlar', 'vllm', 'vLLM', 'Büyük dil modellerini sunucuda yüksek hızla servis eden çıkarım motoru.', { repo: 'vllm-project/vllm' }, 'https://docs.vllm.ai'),
  P('ai', 'Araçlar', 'llama-cpp', 'llama.cpp', 'Modelleri CPU ve GPU üzerinde nicemlenmiş (GGUF) olarak çalıştıran C/C++ çıkarım kütüphanesi.', { repo: 'ggml-org/llama.cpp' }, 'https://github.com/ggml-org/llama.cpp'),
  P('ai', 'Araçlar', 'transformers', 'Transformers', 'Hugging Face’in model yükleme, ince ayar ve çıkarım kütüphanesi.', { repo: 'huggingface/transformers' }, 'https://huggingface.co/docs/transformers'),
  P('ai', 'Araçlar', 'claude-code', 'Claude Code', 'Anthropic’in terminalde çalışan kodlama ajanı.', { repo: 'anthropics/claude-code' }, 'https://github.com/anthropics/claude-code'),
  P('ai', 'Araçlar', 'openai-codex', 'OpenAI Codex CLI', 'OpenAI’ın terminal tabanlı kodlama ajanı.', { repo: 'openai/codex', tag: /^rust-v\d/ }, 'https://github.com/openai/codex'),
  P('ai', 'Araçlar', 'gemini-cli', 'Gemini CLI', 'Google’ın Gemini modelleriyle çalışan açık kaynak terminal ajanı.', { repo: 'google-gemini/gemini-cli' }, 'https://github.com/google-gemini/gemini-cli'),
  P('ai', 'Araçlar', 'cline', 'Cline', 'VS Code içinde dosya düzenleyip komut çalıştıran açık kaynak kodlama ajanı.', { repo: 'cline/cline' }, 'https://cline.bot'),
  P('ai', 'Araçlar', 'continue', 'Continue', 'VS Code ve JetBrains için açık kaynak yapay zeka kod asistanı.', { repo: 'continuedev/continue' }, 'https://continue.dev'),
  P('ai', 'Araçlar', 'aider', 'Aider', 'Git deposuyla birlikte çalışan, değişiklikleri commit eden terminal kod asistanı.', { repo: 'Aider-AI/aider' }, 'https://aider.chat'),
  P('ai', 'Araçlar', 'langgraph', 'LangGraph', 'Durum makinesi mantığıyla çok adımlı ve çok ajanlı akışlar kurmaya yarayan çatı.', { repo: 'langchain-ai/langgraph', tag: /^\d|^langgraph==/ }, 'https://langchain-ai.github.io/langgraph/'),
  P('ai', 'Araçlar', 'openai-agents', 'OpenAI Agents SDK', 'Araç kullanan, birbirine görev devreden ajanlar için OpenAI’ın Python kütüphanesi.', { repo: 'openai/openai-agents-python' }, 'https://openai.github.io/openai-agents-python/'),
  P('ai', 'Araçlar', 'google-adk', 'Google ADK', 'Google’ın ajan geliştirme kiti (Agent Development Kit).', { repo: 'google/adk-python' }, 'https://google.github.io/adk-docs/'),
  P('ai', 'Araçlar', 'crewai', 'CrewAI', 'Rol tabanlı ajan ekipleri kurmaya yarayan Python çatısı.', { repo: 'crewAIInc/crewAI' }, 'https://www.crewai.com'),
  P('ai', 'Araçlar', 'pydantic-ai', 'Pydantic AI', 'Tip güvenli ajanlar ve yapılandırılmış çıktılar için Python çatısı.', { repo: 'pydantic/pydantic-ai' }, 'https://ai.pydantic.dev'),
  P('ai', 'Araçlar', 'mcp-python', 'MCP Python SDK', 'Model Context Protocol sunucu ve istemcileri yazmak için resmi Python kütüphanesi.', { repo: 'modelcontextprotocol/python-sdk' }, 'https://modelcontextprotocol.io'),

  // Siber güvenlik
  P('security', 'Güvenlik Araçları', 'trivy', 'Trivy', 'Konteyner imajı, bağımlılık ve altyapı kodunda açık tarayıcısı.', { repo: 'aquasecurity/trivy' }, 'https://trivy.dev'),
  P('security', 'Güvenlik Araçları', 'osv-scanner', 'OSV-Scanner', 'Bağımlılıkları OSV açık veritabanıyla karşılaştıran Google aracı.', { repo: 'google/osv-scanner' }, 'https://google.github.io/osv-scanner/'),
  P('security', 'Güvenlik Araçları', 'cosign', 'Sigstore Cosign', 'Konteyner imajlarını ve yazılım çıktılarını imzalayıp doğrular.', { repo: 'sigstore/cosign' }, 'https://www.sigstore.dev'),
  P('security', 'Güvenlik Araçları', 'syft', 'Syft', 'Konteyner imajı ve dosya sisteminden SBOM (yazılım malzeme listesi) çıkarır.', { repo: 'anchore/syft' }, 'https://github.com/anchore/syft'),
  P('security', 'Güvenlik Araçları', 'scorecard', 'OpenSSF Scorecard', 'Açık kaynak projelerin güvenlik pratiklerini puanlar.', { repo: 'ossf/scorecard' }, 'https://scorecard.dev'),
  P('security', 'Tespit Kuralları', 'wazuh', 'Wazuh', 'Açık kaynak SIEM ve uç nokta tespit-müdahale platformu.', { repo: 'wazuh/wazuh' }, 'https://wazuh.com'),
  P('security', 'Tespit Kuralları', 'zeek', 'Zeek', 'Ağ trafiğini analiz edip güvenlik olaylarını kaydeden izleme aracı.', { repo: 'zeek/zeek' }, 'https://zeek.org'),
  P('security', 'Güvenlik Araçları', 'crowdsec', 'CrowdSec', 'Saldırgan IP’leri toplulukla paylaşarak engelleyen saldırı önleme sistemi.', { repo: 'crowdsecurity/crowdsec' }, 'https://www.crowdsec.net'),
  P('security', 'Tespit Kuralları', 'falco', 'Falco', 'Kubernetes ve Linux’ta çalışma anı tehditlerini tespit eden CNCF projesi.', { repo: 'falcosecurity/falco' }, 'https://falco.org'),
  P('security', 'Güvenlik Araçları', 'semgrep', 'Semgrep', 'Kaynak kodda güvenlik açığı arayan statik analiz aracı.', { repo: 'semgrep/semgrep' }, 'https://semgrep.dev'),
  P('security', 'Tespit Kuralları', 'sigma', 'Sigma kuralları', 'SIEM’lerde saldırı tespiti için ortak biçimde yazılmış topluluk kuralları.', { repo: 'SigmaHQ/sigma' }, 'https://sigmahq.io'),
  P('security', 'Tespit Kuralları', 'yara', 'YARA', 'Zararlı yazılımları desen kurallarıyla tanımlayıp sınıflandıran araç.', { repo: 'VirusTotal/yara' }, 'https://virustotal.github.io/yara/'),

  // Web ve Yazılım
  P('software', "Framework'ler", 'react', 'React', 'Meta’nın kullanıcı arayüzü kütüphanesi.', { repo: 'facebook/react' }, 'https://react.dev'),
  P('software', "Framework'ler", 'nextjs', 'Next.js', 'React tabanlı tam yığın web çatısı.', { repo: 'vercel/next.js', tag: /^v\d+\.\d+\.\d+$/ }, 'https://nextjs.org'),
  P('software', "Framework'ler", 'vue', 'Vue', 'Kademeli olarak benimsenebilen JavaScript arayüz çatısı.', { repo: 'vuejs/core' }, 'https://vuejs.org'),
  P('software', "Framework'ler", 'angular', 'Angular', 'Google’ın TypeScript tabanlı web uygulaması çatısı.', { repo: 'angular/angular' }, 'https://angular.dev'),
  P('software', "Framework'ler", 'svelte', 'Svelte', 'Derleme anında arayüz kodu üreten bileşen çatısı.', { repo: 'sveltejs/svelte', tag: /^svelte@\d/ }, 'https://svelte.dev'),
  P('software', 'Geliştirici Araçları', 'vite', 'Vite', 'Hızlı geliştirme sunucusu ve derleme aracı.', { repo: 'vitejs/vite', tag: /^v\d/ }, 'https://vite.dev'),
  P('software', "Framework'ler", 'tailwindcss', 'Tailwind CSS', 'Yardımcı sınıflara dayalı CSS çatısı.', { repo: 'tailwindlabs/tailwindcss' }, 'https://tailwindcss.com'),
  P('software', 'Geliştirici Araçları', 'nodejs', 'Node.js', 'Sunucu tarafı JavaScript çalışma ortamı.', { eol: 'nodejs' }, 'https://nodejs.org'),
  P('software', 'Geliştirici Araçları', 'deno', 'Deno', 'TypeScript’i doğrudan çalıştıran güvenli JavaScript ortamı.', { repo: 'denoland/deno' }, 'https://deno.com'),
  P('software', 'Geliştirici Araçları', 'bun', 'Bun', 'Paket yöneticisi ve test aracı da olan hızlı JavaScript ortamı.', { repo: 'oven-sh/bun' }, 'https://bun.sh'),
  P('software', "Framework'ler", 'django', 'Django', 'Python’un “piller dahil” web çatısı.', { eol: 'django' }, 'https://www.djangoproject.com'),
  P('software', "Framework'ler", 'fastapi', 'FastAPI', 'Tip ipuçlarıyla hızlı API yazmaya yarayan Python çatısı.', { repo: 'fastapi/fastapi' }, 'https://fastapi.tiangolo.com'),
  P('software', "Framework'ler", 'spring-boot', 'Spring Boot', 'Java ve Kotlin için üretime hazır uygulama çatısı.', { repo: 'spring-projects/spring-boot' }, 'https://spring.io/projects/spring-boot'),
  P('software', "Framework'ler", 'laravel', 'Laravel', 'PHP’nin en yaygın web uygulaması çatısı.', { repo: 'laravel/framework' }, 'https://laravel.com'),
  P('software', 'Geliştirici Araçları', 'python', 'Python', 'Genel amaçlı programlama dili (CPython).', { eol: 'python' }, 'https://www.python.org'),
  P('software', 'Geliştirici Araçları', 'typescript', 'TypeScript', 'JavaScript’e statik tip ekleyen dil.', { repo: 'microsoft/TypeScript' }, 'https://www.typescriptlang.org'),
  P('software', 'Geliştirici Araçları', 'go', 'Go', 'Google’ın derlenen, eşzamanlılığı güçlü dili.', { eol: 'go' }, 'https://go.dev'),
  P('software', 'Geliştirici Araçları', 'rust', 'Rust', 'Bellek güvenliğini derleme anında sağlayan sistem dili.', { repo: 'rust-lang/rust' }, 'https://www.rust-lang.org'),
  P('software', 'Geliştirici Araçları', 'java', 'Java (Temurin)', 'Eclipse Temurin OpenJDK dağıtımı.', { eol: 'eclipse-temurin' }, 'https://adoptium.net'),
  P('software', 'Geliştirici Araçları', 'kotlin', 'Kotlin', 'JetBrains’in JVM, Android ve çoklu platform dili.', { eol: 'kotlin' }, 'https://kotlinlang.org'),
  P('software', 'Geliştirici Araçları', 'dotnet', '.NET / C#', 'Microsoft’un çapraz platform geliştirme ortamı.', { eol: 'dotnet' }, 'https://dotnet.microsoft.com'),
  P('software', 'Geliştirici Araçları', 'php', 'PHP', 'Web için betik dili.', { eol: 'php' }, 'https://www.php.net'),
  P('software', 'Geliştirici Araçları', 'ruby', 'Ruby', 'Geliştirici mutluluğunu öne çıkaran dinamik dil.', { eol: 'ruby' }, 'https://www.ruby-lang.org'),
  P('software', 'Geliştirici Araçları', 'postgresql', 'PostgreSQL', 'Açık kaynak ilişkisel veritabanı.', { eol: 'postgresql' }, 'https://www.postgresql.org'),
  P('software', 'Geliştirici Araçları', 'redis', 'Redis', 'Bellek içi anahtar-değer veritabanı ve önbellek.', { repo: 'redis/redis' }, 'https://redis.io'),
  P('software', 'Geliştirici Araçları', 'mongodb', 'MongoDB', 'Belge tabanlı NoSQL veritabanı.', { eol: 'mongodb' }, 'https://www.mongodb.com'),
  P('software', 'Paketler', 'npm', 'npm', 'Node.js’in varsayılan paket yöneticisi ve komut satırı aracı.', { repo: 'npm/cli', tag: /^v\d/ }, 'https://docs.npmjs.com'),
  P('software', 'Paketler', 'pnpm', 'pnpm', 'Disk alanını paylaşan hızlı JavaScript paket yöneticisi.', { repo: 'pnpm/pnpm', tag: /^v\d/ }, 'https://pnpm.io'),
  P('software', 'Paketler', 'uv', 'uv', 'Rust ile yazılmış hızlı Python paket ve proje yöneticisi.', { repo: 'astral-sh/uv' }, 'https://docs.astral.sh/uv/'),

  // Mobil
  P('mobile', "SDK'lar", 'android', 'Android', 'Google’ın mobil işletim sistemi.', { eol: 'android' }, 'https://developer.android.com'),
  P('mobile', "SDK'lar", 'kotlin-android', 'Kotlin', 'Android’in birincil dili.', { eol: 'kotlin' }, 'https://kotlinlang.org'),
  P('mobile', "SDK'lar", 'ios', 'iOS', 'Apple’ın mobil işletim sistemi.', { eol: 'ios' }, 'https://developer.apple.com/ios/'),
  P('mobile', "SDK'lar", 'swift', 'Swift', 'Apple platformlarının programlama dili.', { repo: 'swiftlang/swift', tag: /^swift-\d+(\.\d+)*-RELEASE$/ }, 'https://www.swift.org'),
  P('mobile', "SDK'lar", 'flutter', 'Flutter', 'Google’ın tek kod tabanıyla çok platformlu arayüz çatısı.', { custom: 'flutter' }, 'https://flutter.dev'),
  P('mobile', "SDK'lar", 'react-native', 'React Native', 'React ile yerel mobil uygulama geliştirme çatısı.', { repo: 'facebook/react-native' }, 'https://reactnative.dev'),
  P('mobile', "SDK'lar", 'compose-multiplatform', 'Compose Multiplatform', 'JetBrains’in Kotlin ile ortak arayüz çatısı.', { repo: 'JetBrains/compose-multiplatform' }, 'https://www.jetbrains.com/compose-multiplatform/'),
  P('mobile', "SDK'lar", 'maui', '.NET MAUI', 'C# ile Android, iOS ve masaüstü uygulamaları.', { repo: 'dotnet/maui' }, 'https://dotnet.microsoft.com/apps/maui'),
  P('mobile', "SDK'lar", 'capacitor', 'Capacitor', 'Web uygulamalarını yerel mobil uygulamaya dönüştüren çalışma ortamı.', { repo: 'ionic-team/capacitor' }, 'https://capacitorjs.com'),

  // Gömülü ve Donanım
  P('embedded', 'Mikrodenetleyiciler', 'esp-idf', 'ESP-IDF', 'Espressif’in ESP32 ailesi için resmi geliştirme çatısı.', { repo: 'espressif/esp-idf' }, 'https://docs.espressif.com/projects/esp-idf/'),
  P('embedded', 'Mikrodenetleyiciler', 'pico-sdk', 'Raspberry Pi Pico SDK', 'RP2040 ve RP2350 mikrodenetleyicileri için C/C++ SDK.', { repo: 'raspberrypi/pico-sdk' }, 'https://www.raspberrypi.com/documentation/microcontrollers/'),
  P('embedded', 'Donanım Araçları', 'arduino-ide', 'Arduino IDE', 'Arduino kartları için resmi geliştirme ortamı.', { repo: 'arduino/arduino-ide' }, 'https://www.arduino.cc/en/software'),
  P('embedded', 'Donanım Araçları', 'platformio', 'PlatformIO Core', 'Yüzlerce kart ve çatıyı destekleyen gömülü derleme aracı.', { repo: 'platformio/platformio-core' }, 'https://platformio.org'),
  P('embedded', 'Donanım Araçları', 'openocd', 'OpenOCD', 'JTAG ve SWD üzerinden çip programlama ve hata ayıklama aracı.', { repo: 'openocd-org/openocd' }, 'https://openocd.org'),
  P('embedded', 'Mikrodenetleyiciler', 'micropython', 'MicroPython', 'Mikrodenetleyicilerde çalışan Python.', { repo: 'micropython/micropython' }, 'https://micropython.org'),
  P('embedded', 'Mikrodenetleyiciler', 'circuitpython', 'CircuitPython', 'Adafruit’in eğitim odaklı MicroPython dağıtımı.', { repo: 'adafruit/circuitpython' }, 'https://circuitpython.org'),
  P('embedded', 'RTOS ve Firmware', 'zephyr', 'Zephyr RTOS', 'Linux Vakfı’nın açık kaynak gerçek zamanlı işletim sistemi.', { repo: 'zephyrproject-rtos/zephyr' }, 'https://www.zephyrproject.org'),
  P('embedded', 'RTOS ve Firmware', 'freertos', 'FreeRTOS Kernel', 'Mikrodenetleyiciler için yaygın gerçek zamanlı çekirdek.', { repo: 'FreeRTOS/FreeRTOS-Kernel' }, 'https://www.freertos.org'),
  P('embedded', 'RTOS ve Firmware', 'linux', 'Linux çekirdeği', 'Gömülü Linux sistemlerinin de temeli olan çekirdek.', { eol: 'linux' }, 'https://kernel.org'),
  P('embedded', 'RTOS ve Firmware', 'nuttx', 'Apache NuttX', 'POSIX uyumlu küçük ayak izli gerçek zamanlı işletim sistemi.', { repo: 'apache/nuttx' }, 'https://nuttx.apache.org'),
  P('embedded', 'RTOS ve Firmware', 'riot', 'RIOT OS', 'Nesnelerin interneti cihazları için işletim sistemi.', { repo: 'RIOT-OS/RIOT' }, 'https://www.riot-os.org'),
  P('embedded', 'Protokoller', 'matter', 'Matter SDK', 'Akıllı ev cihazlarının ortak bağlantı standardının referans uygulaması.', { repo: 'project-chip/connectedhomeip' }, 'https://csa-iot.org/all-solutions/matter/'),
  P('embedded', 'Protokoller', 'home-assistant', 'Home Assistant', 'Yerelde çalışan açık kaynak ev otomasyonu platformu.', { repo: 'home-assistant/core' }, 'https://www.home-assistant.io'),
  P('embedded', 'RTOS ve Firmware', 'esphome', 'ESPHome', 'ESP32/ESP8266 cihazlarını YAML ile programlayan sistem.', { repo: 'esphome/esphome' }, 'https://esphome.io'),
  P('embedded', 'Protokoller', 'zigbee2mqtt', 'Zigbee2MQTT', 'Zigbee cihazlarını MQTT üzerinden kullanmayı sağlar.', { repo: 'Koenkk/zigbee2mqtt' }, 'https://www.zigbee2mqtt.io'),
  P('embedded', 'RTOS ve Firmware', 'tasmota', 'Tasmota', 'ESP tabanlı akıllı cihazlar için açık kaynak yazılım.', { repo: 'arendst/Tasmota' }, 'https://tasmota.github.io'),

  // Bulut ve DevOps
  P('cloud', 'Kubernetes', 'kubernetes', 'Kubernetes', 'Konteyner orkestrasyon platformu.', { repo: 'kubernetes/kubernetes' }, 'https://kubernetes.io'),
  P('cloud', 'Kubernetes', 'moby', 'Docker Engine', 'Docker’ın konteyner motoru (Moby).', { repo: 'moby/moby' }, 'https://docs.docker.com/engine/'),
  P('cloud', 'Kubernetes', 'helm', 'Helm', 'Kubernetes paket yöneticisi.', { repo: 'helm/helm' }, 'https://helm.sh'),
  P('cloud', 'Kubernetes', 'containerd', 'containerd', 'Kubernetes’in varsayılan konteyner çalışma ortamı.', { repo: 'containerd/containerd' }, 'https://containerd.io'),
  P('cloud', 'Kubernetes', 'istio', 'Istio', 'Mikroservisler arası trafik ve güvenlik için service mesh.', { repo: 'istio/istio' }, 'https://istio.io'),
  P('cloud', 'Kubernetes', 'cilium', 'Cilium', 'eBPF tabanlı ağ, güvenlik ve gözlemlenebilirlik katmanı.', { repo: 'cilium/cilium' }, 'https://cilium.io'),
  P('cloud', 'Kubernetes', 'k3s', 'K3s', 'Uç ve küçük ortamlar için hafif Kubernetes dağıtımı.', { repo: 'k3s-io/k3s' }, 'https://k3s.io'),
  P('cloud', 'IaC ve Otomasyon', 'terraform', 'Terraform', 'HashiCorp’un altyapıyı kodla yönetme aracı.', { repo: 'hashicorp/terraform' }, 'https://www.terraform.io'),
  P('cloud', 'IaC ve Otomasyon', 'opentofu', 'OpenTofu', 'Terraform’un Linux Vakfı bünyesindeki açık kaynak çatalı.', { repo: 'opentofu/opentofu' }, 'https://opentofu.org'),
  P('cloud', 'IaC ve Otomasyon', 'ansible', 'Ansible', 'Ajansız yapılandırma yönetimi ve otomasyon aracı.', { repo: 'ansible/ansible' }, 'https://www.ansible.com'),
  P('cloud', 'CI/CD Araçları', 'argo-cd', 'Argo CD', 'Kubernetes için GitOps sürekli dağıtım aracı.', { repo: 'argoproj/argo-cd' }, 'https://argo-cd.readthedocs.io'),
  P('cloud', 'CI/CD Araçları', 'flux', 'Flux', 'CNCF’nin GitOps aracı.', { repo: 'fluxcd/flux2' }, 'https://fluxcd.io'),
  P('cloud', 'CI/CD Araçları', 'tekton', 'Tekton Pipelines', 'Kubernetes üzerinde çalışan bulut yerlisi CI/CD çatısı.', { repo: 'tektoncd/pipeline' }, 'https://tekton.dev'),
  P('cloud', 'IaC ve Otomasyon', 'pulumi', 'Pulumi', 'Altyapıyı genel amaçlı dillerle kodlama aracı.', { repo: 'pulumi/pulumi' }, 'https://www.pulumi.com'),
  P('cloud', 'Kesintiler ve Güvenlik', 'prometheus', 'Prometheus', 'Metrik toplama ve uyarı sistemi.', { repo: 'prometheus/prometheus' }, 'https://prometheus.io'),
  P('cloud', 'Kesintiler ve Güvenlik', 'grafana', 'Grafana', 'Metrik, log ve izlerin görselleştirme platformu.', { repo: 'grafana/grafana' }, 'https://grafana.com'),
  P('cloud', 'Kesintiler ve Güvenlik', 'otel-collector', 'OpenTelemetry Collector', 'Telemetri verisini toplayıp işleyen ve ileten ajan.', { repo: 'open-telemetry/opentelemetry-collector-releases' }, 'https://opentelemetry.io'),
  P('cloud', 'Kesintiler ve Güvenlik', 'jaeger', 'Jaeger', 'Dağıtık izleme (tracing) sistemi.', { repo: 'jaegertracing/jaeger' }, 'https://www.jaegertracing.io'),

  // Veri bilimi
  P('data', 'Kütüphaneler', 'scikit-learn', 'scikit-learn', 'Klasik makine öğrenmesi algoritmaları için Python kütüphanesi.', { repo: 'scikit-learn/scikit-learn' }, 'https://scikit-learn.org'),
  P('data', 'Kütüphaneler', 'xgboost', 'XGBoost', 'Gradyan artırmalı karar ağaçları kütüphanesi.', { repo: 'dmlc/xgboost' }, 'https://xgboost.ai'),
  P('data', 'Kütüphaneler', 'lightgbm', 'LightGBM', 'Microsoft’un hızlı gradyan artırma kütüphanesi.', { repo: 'microsoft/LightGBM' }, 'https://lightgbm.readthedocs.io'),
  P('data', 'İstatistik ve Deney', 'mlflow', 'MLflow', 'Deney takibi, model kaydı ve dağıtımı için MLOps platformu.', { repo: 'mlflow/mlflow' }, 'https://mlflow.org'),
  P('data', 'İstatistik ve Deney', 'optuna', 'Optuna', 'Hiperparametre optimizasyonu çatısı.', { repo: 'optuna/optuna' }, 'https://optuna.org'),
  P('data', 'İstatistik ve Deney', 'scipy', 'SciPy', 'İstatistik, optimizasyon ve bilimsel hesaplama kütüphanesi.', { repo: 'scipy/scipy' }, 'https://scipy.org'),
  P('data', 'İstatistik ve Deney', 'statsmodels', 'statsmodels', 'İstatistiksel modeller, hipotez testleri ve zaman serisi analizi.', { repo: 'statsmodels/statsmodels' }, 'https://www.statsmodels.org'),
  P('data', 'Kütüphaneler', 'pytorch', 'PyTorch', 'Derin öğrenme çatısı.', { repo: 'pytorch/pytorch' }, 'https://pytorch.org'),
  P('data', 'Kütüphaneler', 'pandas', 'pandas', 'Python’un tablo verisi analiz kütüphanesi.', { repo: 'pandas-dev/pandas' }, 'https://pandas.pydata.org'),
  P('data', 'Kütüphaneler', 'polars', 'Polars', 'Rust ile yazılmış hızlı DataFrame kütüphanesi (Python sürümü).', { repo: 'pola-rs/polars', tag: /^py-\d/ }, 'https://pola.rs'),
  P('data', 'Kütüphaneler', 'numpy', 'NumPy', 'Python’da çok boyutlu diziler ve sayısal hesaplama.', { repo: 'numpy/numpy' }, 'https://numpy.org'),
  P('data', 'Kütüphaneler', 'duckdb', 'DuckDB', 'Bilgisayarda çalışan gömülü analitik veritabanı.', { repo: 'duckdb/duckdb' }, 'https://duckdb.org'),
  P('data', 'Kütüphaneler', 'pyarrow', 'Apache Arrow', 'Sütun tabanlı bellek içi veri biçimi ve kütüphaneleri.', { repo: 'apache/arrow' }, 'https://arrow.apache.org'),
  P('data', 'Görselleştirme', 'matplotlib', 'Matplotlib', 'Python’un temel grafik çizim kütüphanesi.', { repo: 'matplotlib/matplotlib' }, 'https://matplotlib.org'),
  P('data', 'Görselleştirme', 'plotly', 'Plotly', 'Etkileşimli grafik kütüphanesi (Python).', { repo: 'plotly/plotly.py' }, 'https://plotly.com/python/'),
  P('data', 'Görselleştirme', 'seaborn', 'Seaborn', 'Matplotlib üzerinde istatistiksel grafik kütüphanesi.', { repo: 'mwaskom/seaborn' }, 'https://seaborn.pydata.org'),
  P('data', 'Görselleştirme', 'superset', 'Apache Superset', 'Açık kaynak veri keşfi ve pano (dashboard) platformu.', { repo: 'apache/superset', tag: /^\d+\.\d+\.\d+$/ }, 'https://superset.apache.org'),
  P('data', 'Veri Mühendisliği', 'spark', 'Apache Spark', 'Büyük veriyi dağıtık işleyen analitik motoru.', { eol: 'apache-spark' }, 'https://spark.apache.org'),
  P('data', 'Veri Mühendisliği', 'kafka', 'Apache Kafka', 'Olay akışı (event streaming) platformu.', { eol: 'apache-kafka' }, 'https://kafka.apache.org'),
  P('data', 'Veri Mühendisliği', 'flink', 'Apache Flink', 'Durumlu akış işleme motoru.', { eol: 'apache-flink' }, 'https://flink.apache.org'),
  P('data', 'Veri Mühendisliği', 'airflow', 'Apache Airflow', 'Veri iş akışlarını planlayan ve izleyen orkestrasyon aracı.', { repo: 'apache/airflow' }, 'https://airflow.apache.org'),
  P('data', 'Veri Mühendisliği', 'dbt-core', 'dbt Core', 'Veri ambarında SQL ile dönüşüm katmanı kurma aracı.', { repo: 'dbt-labs/dbt-core' }, 'https://www.getdbt.com'),
  P('data', 'Veri Mühendisliği', 'iceberg', 'Apache Iceberg', 'Lakehouse için açık tablo biçimi.', { repo: 'apache/iceberg' }, 'https://iceberg.apache.org'),
  P('data', 'Veri Mühendisliği', 'dagster', 'Dagster', 'Veri varlıklarına odaklı orkestrasyon aracı.', { repo: 'dagster-io/dagster' }, 'https://dagster.io'),

  // Oyun geliştirme
  P('gamedev', 'Oyun Motorları', 'godot', 'Godot', 'Açık kaynak 2D ve 3D oyun motoru.', { repo: 'godotengine/godot' }, 'https://godotengine.org'),
  P('gamedev', 'Oyun Motorları', 'unity', 'Unity', 'Mobil ve çok platformlu oyunların en yaygın motoru.', { eol: 'unity' }, 'https://unity.com'),
  P('gamedev', 'Oyun Motorları', 'bevy', 'Bevy', 'Rust ile yazılmış veri odaklı (ECS) oyun motoru.', { repo: 'bevyengine/bevy' }, 'https://bevy.org'),
  P('gamedev', 'Oyun Motorları', 'o3de', 'O3DE', 'Linux Vakfı’nın açık kaynak 3D motoru.', { repo: 'o3de/o3de' }, 'https://o3de.org'),
  P('gamedev', 'Oyun Motorları', 'defold', 'Defold', 'Hafif, mobil odaklı ücretsiz oyun motoru.', { repo: 'defold/defold' }, 'https://defold.com'),
  P('gamedev', 'Oyun Motorları', 'stride', 'Stride', 'C# ile çalışan açık kaynak 3D motor.', { repo: 'stride3d/stride' }, 'https://www.stride3d.net'),
  P('gamedev', 'Asset ve Araçlar', 'blender', 'Blender', 'Açık kaynak 3D modelleme ve render yazılımı.', { eol: 'blender' }, 'https://www.blender.org'),
  P('gamedev', 'Grafik ve Shader', 'fidelityfx', 'AMD FidelityFX SDK', 'FSR gibi görüntü iyileştirme ve ölçekleme teknikleri.', { repo: 'GPUOpen-LibrariesAndSDKs/FidelityFX-SDK' }, 'https://gpuopen.com/fidelityfx-sdk/'),
  P('gamedev', 'Grafik ve Shader', 'streamline', 'NVIDIA Streamline', 'DLSS ve Reflex gibi NVIDIA teknolojilerini oyuna ekleme çatısı.', { repo: 'NVIDIA-RTX/Streamline' }, 'https://developer.nvidia.com/rtx/streamline'),
  P('gamedev', 'Fizik ve AI', 'jolt', 'Jolt Physics', 'Horizon Forbidden West’te de kullanılan çok iş parçacıklı fizik motoru.', { repo: 'jrouwe/JoltPhysics' }, 'https://jrouwe.github.io/JoltPhysics/'),
  P('gamedev', 'Fizik ve AI', 'box2d', 'Box2D', '2D oyunlar için yaygın fizik motoru.', { repo: 'erincatto/box2d' }, 'https://box2d.org'),
  P('gamedev', 'Fizik ve AI', 'recast', 'Recast & Detour', 'Oyun karakterleri için navigasyon ağı (navmesh) üretimi ve yol bulma.', { repo: 'recastnavigation/recastnavigation' }, 'https://recastnav.com'),
  P('gamedev', 'Asset ve Araçlar', 'tiled', 'Tiled', 'Karo (tile) tabanlı oyun haritaları için ücretsiz seviye düzenleyici.', { repo: 'mapeditor/tiled' }, 'https://www.mapeditor.org'),
  P('gamedev', 'Asset ve Araçlar', 'ldtk', 'LDtk', '2D oyunlar için modern seviye düzenleyici.', { repo: 'deepnight/ldtk' }, 'https://ldtk.io'),
];

export interface Release {
  id: string;
  name: string;
  area: Area;
  subtopic: string;
  desc: string;
  version: string;
  /** Sürümün adı (GitHub'da verilmişse). */
  title: string | null;
  publishedAt: string;
  url: string;
  source: 'github' | 'endoflife' | 'official';
}

interface GithubRelease {
  tag_name?: string;
  name?: string | null;
  html_url?: string;
  draft?: boolean;
  prerelease?: boolean;
  published_at?: string | null;
}

interface EolCycle {
  cycle?: string | number;
  latest?: string | number | null;
  latestReleaseDate?: string | null;
  releaseDate?: string | null;
  link?: string | null;
}

export function cleanVersion(tag: string): string {
  return tag
    .trim()
    .replace(/^(?:py-|rust-|svelte@|release-|swift-|docker-|apache-[a-z]+-|[a-z][a-z-]*==)/i, '')
    .replace(/-(?:RELEASE|stable)$/i, '')
    .replace(/^v(?=\d)/i, '')
    .trim();
}

interface FlutterReleases {
  current_release?: { stable?: string };
  releases?: Array<{ hash?: string; channel?: string; version?: string; release_date?: string }>;
}

/** Flutter GitHub'da sürüm nesnesi yayımlamıyor; resmî sürüm listesinden kararlı kanal okunur. */
async function flutterStable(): Promise<{ version: string; date: string } | null> {
  const data = await fetchJson<FlutterReleases>('https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json', {
    retries: 1,
    timeoutMs: 20_000,
  });
  const hash = data.current_release?.stable;
  const release = (data.releases ?? []).find((r) => r.hash === hash && r.channel === 'stable');
  return release?.version && release.release_date ? { version: release.version, date: release.release_date } : null;
}

/** Bir projenin en son kararlı sürümü (yoksa null). */
export async function fetchLatestRelease(project: ReleaseProject, token?: string): Promise<Release | null> {
  const base = { id: project.id, name: project.name, area: project.area, subtopic: project.subtopic, desc: project.desc };
  if (project.custom === 'flutter') {
    const stable = await flutterStable();
    if (!stable) return null;
    return {
      ...base,
      version: stable.version,
      title: null,
      publishedAt: new Date(stable.date).toISOString(),
      url: 'https://docs.flutter.dev/release/release-notes',
      source: 'official',
    };
  }
  if (project.repo) {
    const headers: Record<string, string> = { Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28' };
    if (token) headers.Authorization = `Bearer ${token}`;
    const list = await fetchJson<GithubRelease[]>(`https://api.github.com/repos/${project.repo}/releases?per_page=20`, {
      headers,
      retries: 1,
      timeoutMs: 20_000,
    });
    const release = (Array.isArray(list) ? list : []).find(
      (r) => !r.draft && !r.prerelease && r.tag_name && r.published_at && (!project.tag || project.tag.test(r.tag_name)),
    );
    if (!release) return null;
    const version = cleanVersion(release.tag_name!);
    const title = (release.name ?? '').trim();
    return {
      ...base,
      version,
      title: title && title !== release.tag_name && !title.endsWith(version) ? title.slice(0, 120) : null,
      publishedAt: new Date(release.published_at!).toISOString(),
      url: release.html_url ?? `https://github.com/${project.repo}/releases`,
      source: 'github',
    };
  }
  if (project.eol) {
    const cycles = await fetchJson<EolCycle[]>(`https://endoflife.date/api/${project.eol}.json`, { retries: 1, timeoutMs: 20_000 });
    // endoflife.date döngüleri en yeniden eskiye sıralar; eski bir dalın bakım sürümü daha yeni tarihli olsa da
    // "son sürüm" en yeni döngünün son sürümüdür (ör. Linux 5.15.x değil 7.3.x).
    const top = (Array.isArray(cycles) ? cycles : [])
      .map((c) => ({ c, date: c.latestReleaseDate ?? c.releaseDate ?? null }))
      .find((x): x is { c: EolCycle; date: string } => typeof x.date === 'string' && !Number.isNaN(Date.parse(x.date)));
    if (!top) return null;
    const version = String(top.c.latest ?? top.c.cycle ?? '').trim();
    if (!version) return null;
    return {
      ...base,
      version,
      title: null,
      publishedAt: new Date(top.date).toISOString(),
      url: top.c.link || project.homepage,
      source: 'endoflife',
    };
  }
  return null;
}
