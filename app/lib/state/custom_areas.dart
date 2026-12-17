import 'package:flutter/foundation.dart';

import '../core/areas.dart';
import '../core/format.dart';

/// Kullanıcının kendi eklediği alan ("Node.js", "NoSQL" gibi). İlk açılıştaki tercih ekranında ve Ayarlar →
/// İlgilendiğiniz Alanlar'da "+ Kendi alanını ekle" ile eklenir; telefonda saklanır. Haberleri sunucuda ayrı bir alan
/// olarak hazırlanmaz: uygulama, indirdiği haberlerin başlık, konu etiketi, kavram, spot ve özetlerinde alanın
/// terimlerini arar (bkz. topic_match.dart). Yazılan kelime telefondan dışarı gönderilmez.
@immutable
class CustomArea {
  const CustomArea({required this.label, required this.terms, this.broad = false});

  /// Öneriden eklenen alan: önerinin bütün yazılışları (ör. NoSQL için MongoDB, Cassandra) aranır.
  factory CustomArea.fromSuggestion(TopicSuggestion s) => CustomArea(label: s.label, terms: s.terms, broad: s.broad);

  /// Kullanıcının yazdığı alan: yazdığı kelime (ya da kelime grubu) aranır; aynı adlı bir öneri varsa onun yazılışları
  /// kullanılır.
  factory CustomArea.typed(String text) {
    final label = cleanTopicLabel(text);
    final suggestion = suggestionFor(label);
    return suggestion != null ? CustomArea.fromSuggestion(suggestion) : CustomArea(label: label, terms: [label]);
  }

  static CustomArea? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final label = json['label'];
    if (label is! String || cleanTopicLabel(label).isEmpty) return null;
    // Öneriden eklenmiş alan, önerinin güncel yazılışlarıyla okunur (uygulama güncellenince öneriler iyileşebilir).
    final suggestion = suggestionFor(label);
    if (suggestion != null) return CustomArea.fromSuggestion(suggestion);
    final rawTerms = json['terms'];
    final terms = rawTerms is List<dynamic>
        ? rawTerms.whereType<String>().where((t) => t.trim().isNotEmpty).toList()
        : <String>[];
    return CustomArea(
      label: cleanTopicLabel(label),
      terms: terms.isEmpty ? [cleanTopicLabel(label)] : terms,
      broad: json['broad'] == true,
    );
  }

  /// Ekranda görünen ad.
  final String label;

  /// Haberlerde aranan yazılışlar; başında "!" olan büyük/küçük harfe duyarlı aranır.
  final List<String> terms;

  /// Genel bir konu ("Algoritmalar", "Google"): yalnızca başlık, konu etiketi, kavram ve spotta aranır; haberin özet
  /// paragrafında geçmesi yetmez.
  final bool broad;

  /// Aynı alanı iki kez eklememek için kimlik (büyük/küçük harf ve Türkçe harf farkı gözetilmez).
  String get id => topicId(label);

  Map<String, dynamic> toJson() => {'label': label, 'terms': terms, if (broad) 'broad': true};

  @override
  bool operator ==(Object other) =>
      other is CustomArea && other.label == label && listEquals(other.terms, terms) && other.broad == broad;

  @override
  int get hashCode => Object.hash(label, Object.hashAll(terms), broad);

  @override
  String toString() => 'CustomArea($label)';
}

/// En fazla kaç kendi alanı eklenebilir.
const int kMaxCustomAreas = 15;

/// Yazılan alan adı: fazla boşluklar atılır, en fazla 40 karakter.
String cleanTopicLabel(String text) {
  final label = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return label.length > 40 ? label.substring(0, 40).trim() : label;
}

/// Karşılaştırma kimliği: küçük harf, Türkçe harfler Latin karşılıklarıyla.
String topicId(String label) => foldTr(cleanTopicLabel(label));

final RegExp _trLetters = RegExp('[çğıöşüâîû]');
const Map<String, String> _trFold = {
  'ç': 'c',
  'ğ': 'g',
  'ı': 'i',
  'ö': 'o',
  'ş': 's',
  'ü': 'u',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

/// Sadeleştirilmiş metin: Türkçe kurallarla küçük harf, Türkçe harfler Latin karşılıklarıyla ("Güvenlik" →
/// "guvenlik"). Keşfet aramasındaki sadeleştirmeyle aynı sonucu verir; uzun metinlerde daha hızlıdır.
String foldTr(String text) => Fmt.lower(text).replaceAllMapped(_trLetters, (m) => _trFold[m[0]]!);

/// Adı verilen önerinin kendisi (büyük/küçük harf ve Türkçe harf farkı gözetilmez); yoksa null.
TopicSuggestion? suggestionFor(String label) {
  final id = topicId(label);
  if (id.isEmpty) return null;
  return _suggestionsById[id];
}

final Map<String, TopicSuggestion> _suggestionsById = {for (final s in kTopicSuggestions) topicId(s.label): s};

/// "+ Kendi alanını ekle" penceresindeki hazır öneri. LinkedIn'deki yetenek önerileri gibi: kullanıcı yazmadan önce
/// gruplara ayrılmış önerileri kaydırarak görür, gözüne çarpanı ekler.
@immutable
class TopicSuggestion {
  const TopicSuggestion(this.group, this.label, this.terms, {this.area, this.broad = false});

  /// Grup adı (bkz. [kTopicGroups]).
  final String group;
  final String label;

  /// Haberlerde aranan yazılışlar (bkz. [CustomArea.terms]).
  final List<String> terms;

  /// Önerinin yakın olduğu sabit alan: ilgi alanı seçilmişse öneri "Seçtiğiniz alanlara göre" bölümünde öne çıkar.
  final Area? area;
  final bool broad;
}

/// Önerilerin grupları, ekrandaki sırayla.
const List<String> kTopicGroups = [
  'Programlama dilleri',
  'Web ve yazılım geliştirme',
  'Mobil',
  'Yapay zekâ',
  'Veri ve veritabanları',
  'Bulut ve DevOps',
  'Siber güvenlik',
  'Donanım ve çipler',
  'Yeni teknolojiler',
  'Oyun',
  'İşletim sistemleri',
  'Ağ ve internet',
  'Yazılım mühendisliği ve kariyer',
  'Şirketler',
  'Türkiye',
];

/// Kendi alanı önerileri (bkz. [TopicSuggestion]). Terimlerin başındaki "!" büyük/küçük harfe duyarlı aramadır
/// ("!Meta": şirket adı, "meta veri" değil). `broad`: genel bir konu; yalnızca başlık, konu etiketi, kavram ve spotta
/// aranır.
const List<TopicSuggestion> kTopicSuggestions = [
  TopicSuggestion('Programlama dilleri', 'Python', ['python', 'pypi', 'cpython'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'JavaScript', ['javascript', 'ecmascript', 'js'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'TypeScript', ['typescript'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Java', ['java', 'jdk', 'openjdk', 'jvm'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Kotlin', ['kotlin'], area: Area.mobile),
  TopicSuggestion('Programlama dilleri', 'Swift', ['!Swift', 'swift dili', 'swift 6'], area: Area.mobile),
  TopicSuggestion('Programlama dilleri', 'Dart', ['!Dart', 'dart dili', 'dart 3'], area: Area.mobile),
  TopicSuggestion('Programlama dilleri', 'Go', ['golang', 'go dili', 'go programlama', '!Go 1'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Rust', ['!Rust', 'rust dili', 'rustc', 'crates.io'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'C++', ['c++', 'cpp'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'C#', ['c#', 'csharp'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'C', ['c dili', 'c programlama'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'PHP', ['php'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Ruby', ['!Ruby', 'ruby dili'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'R', ['r dili', 'r programlama', 'rstudio'], area: Area.data),
  TopicSuggestion('Programlama dilleri', 'WebAssembly', ['webassembly', 'wasm'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Zig', ['!Zig', 'zig dili'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Scala', ['scala'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Elixir', ['elixir', 'erlang'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Haskell', ['haskell'], area: Area.software),
  TopicSuggestion('Programlama dilleri', 'Julia', ['julia dili', '!Julia'], area: Area.data),
  TopicSuggestion('Web ve yazılım geliştirme', 'React', ['react', 'reactjs', 'react.js'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Node.js', ['node.js', 'nodejs', 'npm'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Next.js', ['next.js', 'nextjs'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Vue.js', ['vue.js', 'vuejs', '!Vue', 'nuxt'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Angular', ['angular'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Svelte', ['svelte', 'sveltekit'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Vite', ['vite', 'vitest'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Astro', ['!Astro'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Deno ve Bun', ['deno', '!Bun'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Django', ['django'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'FastAPI ve Flask', ['fastapi', '!Flask'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Spring Boot', ['spring boot', 'spring framework'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', '.NET', ['.net', 'asp.net', 'dotnet', 'blazor'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Laravel', ['laravel'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'Ruby on Rails', ['ruby on rails', '!Rails'], area: Area.software),
  TopicSuggestion('Web ve yazılım geliştirme', 'WordPress', ['wordpress'], area: Area.software),
  TopicSuggestion(
    'Web ve yazılım geliştirme',
    'HTML ve CSS',
    ['html', 'css', 'tailwind'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion('Web ve yazılım geliştirme', 'GraphQL', ['graphql'], area: Area.software),
  TopicSuggestion(
    'Web ve yazılım geliştirme',
    'Web tarayıcıları',
    ['tarayıcı', 'chrome', 'firefox', 'safari', '!Edge'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion(
    'Web ve yazılım geliştirme',
    'Açık kaynak',
    ['açık kaynak', 'open source'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion('Mobil', 'Android', ['android'], area: Area.mobile, broad: true),
  TopicSuggestion('Mobil', 'iOS', ['ios', 'ipados'], area: Area.mobile, broad: true),
  TopicSuggestion('Mobil', 'iPhone', ['iphone'], area: Area.mobile),
  TopicSuggestion('Mobil', 'Samsung Galaxy', [
    'samsung galaxy',
    'galaxy s',
    'galaxy z',
    'galaxy a',
    'one ui',
  ], area: Area.mobile),
  TopicSuggestion('Mobil', 'Google Pixel', ['!Pixel'], area: Area.mobile),
  TopicSuggestion('Mobil', 'Flutter', ['flutter'], area: Area.mobile),
  TopicSuggestion('Mobil', 'React Native', ['react native'], area: Area.mobile),
  TopicSuggestion('Mobil', 'Jetpack Compose', ['jetpack compose', 'compose multiplatform'], area: Area.mobile),
  TopicSuggestion('Mobil', 'SwiftUI', ['swiftui'], area: Area.mobile),
  TopicSuggestion('Mobil', 'Kotlin Multiplatform', ['kotlin multiplatform', 'kmp'], area: Area.mobile),
  TopicSuggestion(
    'Mobil',
    'Uygulama mağazaları',
    ['app store', 'google play', 'play store', 'uygulama mağaza'],
    area: Area.mobile,
    broad: true,
  ),
  TopicSuggestion('Mobil', 'Giyilebilir teknoloji', [
    'giyilebilir',
    'akıllı saat',
    'wear os',
    'apple watch',
    'galaxy watch',
  ], area: Area.mobile),
  TopicSuggestion('Yapay zekâ', 'ChatGPT', ['chatgpt'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'OpenAI', ['openai', 'gpt'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Gemini', ['gemini'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Claude', ['claude', 'anthropic'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Llama', ['llama'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'DeepSeek', ['deepseek'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Mistral', ['mistral'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Grok', ['grok', 'xai'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Copilot', ['copilot'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Büyük dil modelleri', ['büyük dil model', 'llm'], area: Area.ai, broad: true),
  TopicSuggestion(
    'Yapay zekâ',
    'Yapay zekâ ajanları',
    ['yapay zeka ajan', 'yz ajan', 'ajan', 'agentic', 'ai agent', 'kodlama ajan'],
    area: Area.ai,
    broad: true,
  ),
  TopicSuggestion(
    'Yapay zekâ',
    'Üretken yapay zekâ',
    ['üretken yapay zeka', 'üretken yz', 'generative ai', 'genai'],
    area: Area.ai,
    broad: true,
  ),
  TopicSuggestion('Yapay zekâ', 'Görüntü ve video üretimi', [
    'görüntü üretim',
    'video üretim',
    'görsel üretim',
    'midjourney',
    'stable diffusion',
    '!Sora',
    '!Veo',
    'nano banana',
    'dall-e',
  ], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Bilgisayarlı görü', [
    'bilgisayarlı görü',
    'computer vision',
    'görüntü işleme',
    'nesne tanıma',
    'yüz tanıma',
  ], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Doğal dil işleme', ['doğal dil işleme', 'nlp'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Sesli asistanlar', [
    'sesli asistan',
    'siri',
    'alexa',
    'google asistan',
    'konuşma tanıma',
    'ses tanıma',
    'metinden sese',
  ], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'RAG', ['rag', 'retrieval-augmented'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'MCP', ['mcp', 'model context protocol'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Hugging Face', ['hugging face'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'PyTorch ve TensorFlow', ['pytorch', 'tensorflow', 'keras', '!JAX'], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Yapay zekâ güvenliği', [
    'yapay zeka güvenlik',
    'yz güvenlik',
    'prompt injection',
    'istem enjeksiyon',
    'ai safety',
    'model hizalama',
  ], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Açık ağırlıklı modeller', [
    'açık ağırlık',
    'open-weight',
    'open weight',
    'açık kaynak model',
    'açık kaynaklı model',
  ], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Yerel yapay zekâ', [
    'yerel model',
    'yerel yapay zeka',
    'yerel llm',
    'ollama',
    'llama.cpp',
    'lm studio',
    'cihaz üzerinde yapay zeka',
    'on-device',
  ], area: Area.ai),
  TopicSuggestion('Yapay zekâ', 'Yapay zekâ düzenlemeleri', [
    'yapay zeka yasa',
    'yapay zeka düzenleme',
    'yapay zeka regülasyon',
    'ai act',
  ], area: Area.ai),
  TopicSuggestion('Veri ve veritabanları', 'SQL', ['sql'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'NoSQL', [
    'nosql',
    'mongodb',
    'cassandra',
    'dynamodb',
    'couchbase',
  ], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'PostgreSQL', ['postgresql', 'postgres'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'MySQL', ['mysql', 'mariadb'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'Redis', ['redis', 'valkey'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'SQLite', ['sqlite'], area: Area.data),
  TopicSuggestion(
    'Veri ve veritabanları',
    'Veritabanları',
    ['veritaban', 'veri taban', 'database', 'dbms'],
    area: Area.data,
    broad: true,
  ),
  TopicSuggestion('Veri ve veritabanları', 'Vektör veritabanları', [
    'vektör veritaban',
    'vektör veri taban',
    'vector database',
    'pinecone',
    'pgvector',
    'weaviate',
    'qdrant',
    'milvus',
  ], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'Elasticsearch', ['elasticsearch', 'opensearch'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'DuckDB', ['duckdb'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'ClickHouse', ['clickhouse'], area: Area.data),
  TopicSuggestion(
    'Veri ve veritabanları',
    'Büyük veri',
    ['büyük veri', 'big data', 'spark', 'hadoop'],
    area: Area.data,
    broad: true,
  ),
  TopicSuggestion('Veri ve veritabanları', 'Veri mühendisliği', [
    'veri mühendis',
    'data engineering',
    'etl',
  ], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'Veri görselleştirme', [
    'veri görselleştirme',
    'tableau',
    'power bi',
  ], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'Apache Kafka', ['kafka'], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'Snowflake ve Databricks', [
    'snowflake',
    'databricks',
    'lakehouse',
  ], area: Area.data),
  TopicSuggestion('Veri ve veritabanları', 'Pandas ve Jupyter', [
    'pandas',
    'jupyter',
    'numpy',
    'polars',
  ], area: Area.data),
  TopicSuggestion('Bulut ve DevOps', 'AWS', ['aws', 'amazon web services'], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Microsoft Azure', ['azure'], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Google Cloud', ['google cloud', 'gcp'], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Kubernetes', ['kubernetes', 'k8s'], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Docker', ['docker'], area: Area.cloud),
  TopicSuggestion(
    'Bulut ve DevOps',
    'Konteynerler',
    ['konteyner', 'container', 'podman'],
    area: Area.cloud,
    broad: true,
  ),
  TopicSuggestion('Bulut ve DevOps', 'Terraform', [
    'terraform',
    'opentofu',
    'altyapı kod olarak',
    'infrastructure as code',
  ], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Sunucusuz mimari', [
    'sunucusuz',
    'serverless',
    'aws lambda',
    'cloudflare workers',
  ], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'CI/CD', [
    'ci/cd',
    'github actions',
    'jenkins',
    'gitlab ci',
    'sürekli entegrasyon',
  ], area: Area.cloud),
  TopicSuggestion(
    'Bulut ve DevOps',
    'Git ve GitHub',
    ['!Git', 'github', 'gitlab', 'pull request'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion(
    'Bulut ve DevOps',
    'DevOps',
    ['devops', 'sre', 'platform mühendisliği'],
    area: Area.cloud,
    broad: true,
  ),
  TopicSuggestion('Bulut ve DevOps', 'Mikroservisler', [
    'mikroservis',
    'microservice',
    'service mesh',
  ], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Gözlemlenebilirlik', [
    'gözlemlenebilirlik',
    'observability',
    'opentelemetry',
    'prometheus',
    'grafana',
    'datadog',
  ], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Cloudflare', ['cloudflare'], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Uç bilişim', ['uç bilişim', 'edge computing', 'edge ai'], area: Area.cloud),
  TopicSuggestion('Bulut ve DevOps', 'Kendi sunucunu barındırma', [
    'self-host',
    'self-hosted',
    'kendi sunucunuz',
    'homelab',
    '!VPS',
  ], area: Area.cloud),
  TopicSuggestion(
    'Bulut ve DevOps',
    'Veri merkezleri',
    ['veri merkez', 'data center', 'datacenter'],
    area: Area.cloud,
    broad: true,
  ),
  TopicSuggestion('Siber güvenlik', 'Fidye yazılımları', ['fidye yazılım', 'ransomware'], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'Kimlik avı', ['kimlik avı', 'oltalama', 'phishing'], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'Sıfır gün açıkları', ['sıfır gün', 'zero-day', '0-day'], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'Veri ihlalleri', [
    'veri ihlal',
    'veri sızıntı',
    'data breach',
  ], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'Kötü amaçlı yazılım', [
    'kötü amaçlı yazılım',
    'zararlı yazılım',
    'malware',
    'truva atı',
    'trojan',
    'infostealer',
    'bilgi hırsızı',
  ], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'Sızma testi', [
    'sızma test',
    'penetrasyon test',
    'pentest',
    'etik hacker',
    'bug bounty',
    'hata ödül',
  ], area: Area.security),
  TopicSuggestion(
    'Siber güvenlik',
    'Kriptografi',
    ['kriptografi', 'şifreleme', 'encryption', 'kuantum sonrası', 'post-quantum', 'pqc'],
    area: Area.security,
    broad: true,
  ),
  TopicSuggestion(
    'Siber güvenlik',
    'Parolalar ve kimlik doğrulama',
    ['parola', 'passkey', 'geçiş anahtar', 'iki faktörlü', '2fa', 'mfa', 'kimlik doğrulama'],
    area: Area.security,
    broad: true,
  ),
  TopicSuggestion('Siber güvenlik', 'Tedarik zinciri saldırıları', [
    'tedarik zinciri saldırı',
    'tedarik zinciri güvenliğ',
    'supply chain attack',
    'supply chain',
  ], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'DDoS', ['ddos', 'hizmet reddi'], area: Area.security),
  TopicSuggestion(
    'Siber güvenlik',
    'Gizlilik ve KVKK',
    ['gizlilik', 'mahremiyet', 'kvkk', 'gdpr', 'kişisel veri'],
    area: Area.security,
    broad: true,
  ),
  TopicSuggestion('Siber güvenlik', 'Devlet destekli saldırılar', [
    'devlet destekli',
    'siber savaş',
    'siber casusluk',
    'casus yazılım',
    'spyware',
    'apt',
  ], area: Area.security),
  TopicSuggestion(
    'Siber güvenlik',
    'Güvenlik açıkları (CVE)',
    ['cve', 'güvenlik açığ', 'zafiyet'],
    area: Area.security,
    broad: true,
  ),
  TopicSuggestion('Siber güvenlik', 'VPN', ['vpn'], area: Area.security),
  TopicSuggestion('Siber güvenlik', 'Web güvenliği (OWASP)', [
    'owasp',
    'xss',
    'sql injection',
    'sql enjeksiyon',
    'csrf',
    'siteler arası',
  ], area: Area.security),
  TopicSuggestion('Donanım ve çipler', 'NVIDIA', ['nvidia', 'geforce', 'cuda', 'rtx'], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'AMD', ['amd', 'ryzen', 'radeon', 'epyc'], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Intel', ['intel'], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Apple Silicon', [
    'apple silicon',
    'm5 çip',
    'm4 çip',
    'm6 çip',
    'm5 işlemci',
    'm4 işlemci',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Qualcomm Snapdragon', ['qualcomm', 'snapdragon'], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'ARM mimarisi', [
    'arm mimari',
    'arm tabanlı',
    'arm işlemci',
    'armv9',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'RISC-V', ['risc-v', 'riscv'], area: Area.embedded),
  TopicSuggestion(
    'Donanım ve çipler',
    'Ekran kartları',
    ['ekran kart', 'gpu', 'grafik işlemci'],
    area: Area.embedded,
    broad: true,
  ),
  TopicSuggestion('Donanım ve çipler', 'İşlemciler', ['işlemci', 'cpu'], area: Area.embedded, broad: true),
  TopicSuggestion(
    'Donanım ve çipler',
    'Yarı iletkenler',
    ['yarı iletken', 'semiconductor', 'tsmc', 'asml', 'litografi', 'çip üretim'],
    area: Area.embedded,
    broad: true,
  ),
  TopicSuggestion('Donanım ve çipler', 'Raspberry Pi', ['raspberry pi'], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Arduino ve ESP32', [
    'arduino',
    'esp32',
    'esp8266',
    'mikrodenetleyici',
    'microcontroller',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Nesnelerin interneti (IoT)', [
    'nesnelerin interneti',
    'iot',
    'akıllı ev',
    'zigbee',
    '!Matter',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'FPGA', ['fpga'], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Bellek ve depolama donanımı', [
    'dram',
    'hbm',
    'nand',
    'ssd',
    'nvme',
    '!RAM',
    'bellek çip',
    'bellek yonga',
    'depolama birim',
    'sabit disk',
    'micron',
    'sk hynix',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Yapay zekâ çipleri', [
    'npu',
    'tpu',
    'yapay zeka çip',
    'yapay zeka hızlandırıcı',
    'ai accelerator',
    'trainium',
    'gaudi',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', 'Süper bilgisayarlar', [
    'süper bilgisayar',
    'supercomputer',
    'top500',
    'exascale',
    'hpc',
  ], area: Area.embedded),
  TopicSuggestion('Donanım ve çipler', '3D yazıcılar', [
    '3d yazıcı',
    '3d baskı',
    'eklemeli üretim',
  ], area: Area.embedded),
  TopicSuggestion('Yeni teknolojiler', 'Kuantum bilişim', [
    'kuantum',
    'quantum',
    'kübit',
    'qubit',
  ], area: Area.embedded),
  TopicSuggestion('Yeni teknolojiler', 'Robotik', ['robot', 'robotik', '!ROS'], area: Area.embedded),
  TopicSuggestion('Yeni teknolojiler', 'İnsansı robotlar', [
    'insansı robot',
    'humanoid',
    'optimus',
    'figure ai',
    'boston dynamics',
  ], area: Area.embedded),
  TopicSuggestion('Yeni teknolojiler', 'Otonom araçlar', [
    'otonom sürüş',
    'otonom taşıt',
    'otonom otomobil',
    'otonom kamyon',
    'sürücüsüz',
    'self-driving',
    'waymo',
    'robotaksi',
    'fsd',
  ], area: Area.embedded),
  TopicSuggestion('Yeni teknolojiler', 'Dronlar', [
    'dron',
    'drone',
    'insansız hava araç',
    'iha',
    'uav',
  ], area: Area.embedded),
  TopicSuggestion('Yeni teknolojiler', 'AR ve VR', [
    'artırılmış gerçeklik',
    'sanal gerçeklik',
    'karma gerçeklik',
    'genişletilmiş gerçeklik',
    'vision pro',
    'meta quest',
    'android xr',
    'akıllı gözlük',
    '!VR',
    '!XR',
  ], area: Area.mobile),
  TopicSuggestion('Yeni teknolojiler', 'Blokzincir', [
    'blokzincir',
    'blok zincir',
    'blockchain',
    'web3',
    'akıllı sözleşme',
  ], area: Area.security),
  TopicSuggestion('Yeni teknolojiler', 'Kripto paralar', [
    'kripto para',
    'kripto varlık',
    'kripto borsa',
    'kripto cüzdan',
    'kripto piyasa',
    'bitcoin',
    'ethereum',
    'stablecoin',
    'solana',
  ], area: Area.security),
  TopicSuggestion(
    'Yeni teknolojiler',
    'Uzay ve uydu teknolojileri',
    ['uydu', 'starlink', 'spacex', 'roket', 'uzay'],
    area: Area.network,
    broad: true,
  ),
  TopicSuggestion('Oyun', 'Unity', ['!Unity', 'unity motoru', 'unity 6'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Unreal Engine', [
    'unreal engine',
    'unreal motoru',
    'ue5',
    'ue6',
    'epic games',
  ], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Godot', ['godot'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Steam', ['steam', 'valve'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'PlayStation', ['playstation', 'ps5', 'ps6'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Xbox', ['xbox', 'game pass'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Nintendo', ['nintendo', 'switch 2'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Mobil oyunlar', ['mobil oyun'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Bağımsız oyunlar', ['bağımsız oyun', 'indie'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'E-spor', ['e-spor', 'espor', 'esports'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Oyun motorları', ['oyun motor', 'game engine'], area: Area.gamedev, broad: true),
  TopicSuggestion('Oyun', 'Bulut oyun', ['bulut oyun', 'cloud gaming', 'geforce now'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'GTA 6', [
    'gta 6',
    'gta vi',
    'grand theft auto vi',
    'grand theft auto 6',
  ], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Minecraft', ['minecraft'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Roblox', ['roblox'], area: Area.gamedev),
  TopicSuggestion('Oyun', 'Fortnite', ['fortnite'], area: Area.gamedev),
  TopicSuggestion('İşletim sistemleri', 'Linux', ['linux'], area: Area.os, broad: true),
  TopicSuggestion('İşletim sistemleri', 'Linux dağıtımları', [
    'ubuntu',
    'debian',
    'fedora',
    'arch linux',
    'linux mint',
    'red hat',
    'rhel',
    'opensuse',
  ], area: Area.os),
  TopicSuggestion('İşletim sistemleri', 'Windows', ['windows'], area: Area.os, broad: true),
  TopicSuggestion('İşletim sistemleri', 'macOS', ['macos'], area: Area.os),
  TopicSuggestion('İşletim sistemleri', 'ChromeOS', ['chromeos', 'chrome os', 'chromebook'], area: Area.os),
  TopicSuggestion('Ağ ve internet', '5G ve 6G', ['5g', '6g'], area: Area.network),
  TopicSuggestion('Ağ ve internet', 'Wi-Fi', ['wi-fi', 'wifi', 'kablosuz ağ'], area: Area.network),
  TopicSuggestion('Ağ ve internet', 'İnternet kesintileri', [
    'internet kesinti',
    'erişim kesinti',
    'servis kesinti',
    'outage',
  ], area: Area.network),
  TopicSuggestion('Ağ ve internet', 'DNS ve BGP', ['dns', 'bgp'], area: Area.network),
  TopicSuggestion('Ağ ve internet', 'Uydu interneti', ['uydu internet', 'starlink', 'kuiper'], area: Area.network),
  TopicSuggestion('Ağ ve internet', 'Cisco', ['cisco'], area: Area.network),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'Yazılım mimarisi',
    ['yazılım mimari', 'software architecture', 'tasarım desen', 'design pattern', 'monolit'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'Yazılım testi',
    ['yazılım test', 'birim test', 'unit test', 'test otomasyon', 'tdd'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'Temiz kod ve kod incelemesi',
    ['temiz kod', 'clean code', 'refactoring', 'teknik borç', 'kod inceleme', 'code review'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'Algoritmalar',
    ['algoritma', 'veri yapı', 'leetcode'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'Yazılımcı kariyeri',
    ['kariyer', 'işe alım', 'mülakat', 'işten çıkarma', 'uzaktan çalışma'],
    area: Area.software,
    broad: true,
  ),
  TopicSuggestion('Yazılım mühendisliği ve kariyer', 'Yapay zekâ ile kodlama', [
    'yapay zeka ile kodlama',
    'kodlama asistan',
    'kodlama ajan',
    'vibe coding',
    'claude code',
    'codex',
    '!Cursor',
  ], area: Area.software),
  TopicSuggestion('Yazılım mühendisliği ve kariyer', 'Geliştirici araçları', [
    'vs code',
    'visual studio',
    'jetbrains',
    'intellij',
    'xcode',
    'android studio',
    'ide',
  ], area: Area.software),
  TopicSuggestion('Yazılım mühendisliği ve kariyer', 'Düşük kod ve kodsuz', [
    'low-code',
    'no-code',
    'düşük kod',
    'kodsuz',
  ], area: Area.software),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'UI/UX tasarım',
    ['kullanıcı deneyim', 'arayüz tasarım', '!UX', 'figma', 'tasarım sistem', 'material design', 'liquid glass'],
    area: Area.mobile,
    broad: true,
  ),
  TopicSuggestion(
    'Yazılım mühendisliği ve kariyer',
    'Erişilebilirlik',
    ['erişilebilirlik', 'accessibility', 'ekran okuyucu'],
    area: Area.mobile,
    broad: true,
  ),
  TopicSuggestion('Şirketler', 'Apple', ['apple'], broad: true),
  TopicSuggestion('Şirketler', 'Google', ['google', 'alphabet'], broad: true),
  TopicSuggestion('Şirketler', 'Microsoft', ['microsoft'], broad: true),
  TopicSuggestion('Şirketler', 'Meta', ['!Meta', 'facebook', 'instagram', 'whatsapp', 'zuckerberg'], broad: true),
  TopicSuggestion('Şirketler', 'Amazon', ['amazon'], broad: true),
  TopicSuggestion('Şirketler', 'Samsung', ['samsung'], broad: true),
  TopicSuggestion('Şirketler', 'Tesla', ['tesla']),
  TopicSuggestion('Şirketler', 'Huawei', ['huawei', 'harmonyos']),
  TopicSuggestion('Şirketler', 'Xiaomi', ['xiaomi', 'hyperos']),
  TopicSuggestion('Şirketler', 'IBM', ['ibm']),
  TopicSuggestion('Şirketler', 'Oracle', ['oracle']),
  TopicSuggestion('Şirketler', 'Netflix', ['netflix']),
  TopicSuggestion('Şirketler', 'Adobe', ['adobe', 'photoshop', 'firefly']),
  TopicSuggestion('Türkiye', 'Türkiye', [
    'türkiye',
    'yerli üretim',
    'teknofest',
    'btk',
    'turkcell',
    'türk telekom',
    'aselsan',
    'baykar',
  ], broad: true),
];
