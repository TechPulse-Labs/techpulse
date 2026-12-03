import type { FeedSource } from '../types.ts';

/**
 * Haber kaynakları. Hepsi kendi sitelerinde RSS/Atom akışı yayımlıyor. TechPulse her haberi
 * kaynağına bağlantı vererek, kendi cümleleriyle yazılmış Türkçe bir anlatımla sunar; haberin
 * tamamı kaynağın sitesinde okunur. Akışların erişilebilirliği "Kaynak denetimi" iş akışıyla
 * (tools/probe_sources.mjs) denetlenir.
 *
 * `defaultCategory` ve `area`, yapay zekâ editörü çalışmadığında kullanılan varsayılan konu ve alandır.
 * `maxItems`, bir çalışmada bu kaynaktan alınacak en yeni haber sayısıdır (yoğun akışlarda düşük tutulur).
 */
export const FEEDS: FeedSource[] = [
  // Yapay zekâ şirketleri ve araştırma laboratuvarları
  { id: 'openai', name: 'OpenAI', kind: 'official', url: 'https://openai.com/news/rss.xml', homepage: 'https://openai.com/news', defaultCategory: 'ai', area: 'ai', maxItems: 5 },
  { id: 'google-ai', name: 'Google AI', kind: 'official', url: 'https://blog.google/technology/ai/rss/', homepage: 'https://blog.google/technology/ai/', defaultCategory: 'ai', area: 'ai', maxItems: 5 },
  { id: 'deepmind', name: 'Google DeepMind', kind: 'official', url: 'https://deepmind.google/blog/rss.xml', homepage: 'https://deepmind.google/discover/blog/', defaultCategory: 'ai', area: 'ai', maxItems: 5 },
  { id: 'google-research', name: 'Google Research', kind: 'official', url: 'https://research.google/blog/rss/', homepage: 'https://research.google/blog/', defaultCategory: 'ai', area: 'ai', maxItems: 3 },
  { id: 'microsoft-research', name: 'Microsoft Research', kind: 'official', url: 'https://www.microsoft.com/en-us/research/feed/', homepage: 'https://www.microsoft.com/en-us/research/blog/', defaultCategory: 'ai', area: 'ai', maxItems: 4 },
  { id: 'huggingface-blog', name: 'Hugging Face Blog', kind: 'official', url: 'https://huggingface.co/blog/feed.xml', homepage: 'https://huggingface.co/blog', defaultCategory: 'ai', area: 'ai', maxItems: 5 },
  { id: 'nvidia-developer', name: 'NVIDIA Developer', kind: 'official', url: 'https://developer.nvidia.com/blog/feed', homepage: 'https://developer.nvidia.com/blog/', defaultCategory: 'ai', area: 'ai', maxItems: 4 },
  { id: 'apple-ml', name: 'Apple Machine Learning', kind: 'official', url: 'https://machinelearning.apple.com/rss.xml', homepage: 'https://machinelearning.apple.com/', defaultCategory: 'ai', area: 'ai', maxItems: 3 },
  { id: 'aws-ml', name: 'AWS Machine Learning', kind: 'official', url: 'https://aws.amazon.com/blogs/machine-learning/feed/', homepage: 'https://aws.amazon.com/blogs/machine-learning/', defaultCategory: 'ai', area: 'ai', maxItems: 3 },

  // Yazılım geliştirme
  { id: 'github-blog', name: 'GitHub Blog', kind: 'official', url: 'https://github.blog/feed/', homepage: 'https://github.blog/', defaultCategory: 'dev', area: 'software', maxItems: 5 },
  { id: 'meta-engineering', name: 'Engineering at Meta', kind: 'official', url: 'https://engineering.fb.com/feed/', homepage: 'https://engineering.fb.com/', defaultCategory: 'dev', area: 'software', maxItems: 3 },
  { id: 'stackoverflow-blog', name: 'Stack Overflow Blog', kind: 'official', url: 'https://stackoverflow.blog/feed/', homepage: 'https://stackoverflow.blog/', defaultCategory: 'dev', area: 'software', maxItems: 3 },
  { id: 'jetbrains', name: 'JetBrains Blog', kind: 'official', url: 'https://blog.jetbrains.com/feed/', homepage: 'https://blog.jetbrains.com/', defaultCategory: 'dev', area: 'software', maxItems: 3 },
  { id: 'infoq', name: 'InfoQ', kind: 'news', url: 'https://feed.infoq.com/', homepage: 'https://www.infoq.com/', defaultCategory: 'dev', area: 'software', maxItems: 4 },

  // Mobil
  { id: 'android-developers', name: 'Android Developers', kind: 'official', url: 'https://android-developers.googleblog.com/feeds/posts/default', homepage: 'https://android-developers.googleblog.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 4 },
  { id: 'flutter', name: 'Flutter Blog', kind: 'official', url: 'https://medium.com/feed/flutter', homepage: 'https://blog.flutter.dev/', defaultCategory: 'mobile', area: 'mobile', maxItems: 3 },
  { id: 'apple-developer', name: 'Apple Developer', kind: 'official', url: 'https://developer.apple.com/news/rss/news.rss', homepage: 'https://developer.apple.com/news/', defaultCategory: 'mobile', area: 'mobile', maxItems: 3 },
  { id: '9to5google', name: '9to5Google', kind: 'news', url: 'https://9to5google.com/feed/', homepage: 'https://9to5google.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 3 },

  { id: 'swift', name: 'Swift.org', kind: 'official', url: 'https://www.swift.org/atom.xml', homepage: 'https://www.swift.org/blog/', defaultCategory: 'mobile', area: 'mobile', maxItems: 2 },
  { id: 'kotlin', name: 'Kotlin Blog', kind: 'official', url: 'https://blog.jetbrains.com/kotlin/feed/', homepage: 'https://blog.jetbrains.com/kotlin/', defaultCategory: 'mobile', area: 'mobile', maxItems: 2 },

  // Bulut ve DevOps
  { id: 'aws-news', name: 'AWS News Blog', kind: 'official', url: 'https://aws.amazon.com/blogs/aws/feed/', homepage: 'https://aws.amazon.com/blogs/aws/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'google-cloud', name: 'Google Cloud Blog', kind: 'official', url: 'https://cloudblog.withgoogle.com/rss/', homepage: 'https://cloud.google.com/blog', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'kubernetes', name: 'Kubernetes Blog', kind: 'official', url: 'https://kubernetes.io/feed.xml', homepage: 'https://kubernetes.io/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'cloudflare', name: 'Cloudflare Blog', kind: 'official', url: 'https://blog.cloudflare.com/rss/', homepage: 'https://blog.cloudflare.com/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },

  // Veri bilimi
  { id: 'kdnuggets', name: 'KDnuggets', kind: 'news', url: 'https://www.kdnuggets.com/feed', homepage: 'https://www.kdnuggets.com/', defaultCategory: 'data', area: 'data', maxItems: 3 },
  { id: 'databricks', name: 'Databricks Blog', kind: 'official', url: 'https://www.databricks.com/feed', homepage: 'https://www.databricks.com/blog', defaultCategory: 'data', area: 'data', maxItems: 3 },

  { id: 'duckdb', name: 'DuckDB', kind: 'official', url: 'https://duckdb.org/feed.xml', homepage: 'https://duckdb.org/news/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'aws-big-data', name: 'AWS Big Data Blog', kind: 'official', url: 'https://aws.amazon.com/blogs/big-data/feed/', homepage: 'https://aws.amazon.com/blogs/big-data/', defaultCategory: 'data', area: 'data', maxItems: 3 },
  { id: 'clickhouse', name: 'ClickHouse Blog', kind: 'official', url: 'https://clickhouse.com/rss.xml', homepage: 'https://clickhouse.com/blog', defaultCategory: 'data', area: 'data', maxItems: 2 },

  // Gömülü sistemler ve donanım
  { id: 'hackaday', name: 'Hackaday', kind: 'community', url: 'https://hackaday.com/blog/feed/', homepage: 'https://hackaday.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 3 },
  { id: 'raspberry-pi', name: 'Raspberry Pi', kind: 'official', url: 'https://www.raspberrypi.com/news/feed/', homepage: 'https://www.raspberrypi.com/news/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'arduino', name: 'Arduino Blog', kind: 'official', url: 'https://blog.arduino.cc/feed/', homepage: 'https://blog.arduino.cc/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'embedded-com', name: 'Embedded.com', kind: 'news', url: 'https://www.embedded.com/feed/', homepage: 'https://www.embedded.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },

  // Oyun geliştirme
  { id: 'game-developer', name: 'Game Developer', kind: 'news', url: 'https://www.gamedeveloper.com/rss.xml', homepage: 'https://www.gamedeveloper.com/', defaultCategory: 'dev', area: 'gamedev', maxItems: 4 },
  { id: 'godot', name: 'Godot Engine', kind: 'official', url: 'https://godotengine.org/rss.xml', homepage: 'https://godotengine.org/blog/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'unity', name: 'Unity Blog', kind: 'official', url: 'https://unity.com/blog/rss', homepage: 'https://unity.com/blog', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'unreal-engine', name: 'Unreal Engine', kind: 'official', url: 'https://www.unrealengine.com/rss?lang=en-US', homepage: 'https://www.unrealengine.com/en-US/feed', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: '80-level', name: '80 Level', kind: 'news', url: 'https://80.lv/feed', homepage: 'https://80.lv/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'gamesindustry', name: 'GamesIndustry.biz', kind: 'news', url: 'https://www.gamesindustry.biz/feed', homepage: 'https://www.gamesindustry.biz/', defaultCategory: 'industry', area: 'gamedev', maxItems: 3 },
  { id: 'gamefromscratch', name: 'GameFromScratch', kind: 'community', url: 'https://gamefromscratch.com/feed/', homepage: 'https://gamefromscratch.com/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },

  // Bilim ve teknoloji (editör yalnızca sekiz alana uyanları yayımlar)
  { id: 'new-scientist', name: 'New Scientist', kind: 'news', url: 'https://www.newscientist.com/subject/technology/feed/', homepage: 'https://www.newscientist.com/subject/technology/', defaultCategory: 'science', area: 'embedded', maxItems: 3 },

  // Teknoloji haber siteleri
  { id: 'the-verge', name: 'The Verge', kind: 'news', url: 'https://www.theverge.com/rss/index.xml', homepage: 'https://www.theverge.com/', defaultCategory: 'industry', area: 'software', maxItems: 6 },
  { id: 'techcrunch', name: 'TechCrunch', kind: 'news', url: 'https://techcrunch.com/feed/', homepage: 'https://techcrunch.com/', defaultCategory: 'industry', area: 'software', maxItems: 6 },
  { id: 'ars-technica', name: 'Ars Technica', kind: 'news', url: 'https://feeds.arstechnica.com/arstechnica/index', homepage: 'https://arstechnica.com/', defaultCategory: 'industry', area: 'software', maxItems: 6 },
  { id: 'mit-tech-review', name: 'MIT Technology Review', kind: 'news', url: 'https://www.technologyreview.com/topic/artificial-intelligence/feed', homepage: 'https://www.technologyreview.com/', defaultCategory: 'ai', area: 'ai', maxItems: 4 },
  { id: 'toms-hardware', name: "Tom's Hardware", kind: 'news', url: 'https://www.tomshardware.com/feeds/all', homepage: 'https://www.tomshardware.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 5 },

  // Siber güvenlik
  { id: 'bleepingcomputer', name: 'BleepingComputer', kind: 'news', url: 'https://www.bleepingcomputer.com/feed/', homepage: 'https://www.bleepingcomputer.com/', defaultCategory: 'security', area: 'security', maxItems: 6 },
  { id: 'the-hacker-news', name: 'The Hacker News', kind: 'news', url: 'https://feeds.feedburner.com/TheHackersNews', homepage: 'https://thehackernews.com/', defaultCategory: 'security', area: 'security', maxItems: 5 },

  // Topluluk
  { id: 'simon-willison', name: 'Simon Willison', kind: 'community', url: 'https://simonwillison.net/atom/everything/', homepage: 'https://simonwillison.net/', defaultCategory: 'ai', area: 'ai', maxItems: 4 },
];

/** Hacker News da bir kaynak; RSS değil, Algolia arama API'si üzerinden okunur. */
export const HACKER_NEWS: Omit<FeedSource, 'url'> & { url: string } = {
  id: 'hacker-news',
  name: 'Hacker News',
  kind: 'community',
  url: 'https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=40',
  homepage: 'https://news.ycombinator.com/',
  defaultCategory: 'dev',
  area: 'software',
  maxItems: 15,
};

/** Her alandan haber yayımlayan genel kaynaklar: haberin alanı kaynağa bakılarak tahmin edilemez. */
export const GENERAL_SOURCE_IDS: ReadonlySet<string> = new Set([
  'hacker-news',
  'the-verge',
  'techcrunch',
  'ars-technica',
  'mit-tech-review',
  'new-scientist',
]);

export function findSource(id: string): FeedSource | undefined {
  if (id === HACKER_NEWS.id) return HACKER_NEWS;
  return FEEDS.find((source) => source.id === id);
}
