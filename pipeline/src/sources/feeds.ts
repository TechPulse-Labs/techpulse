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

  { id: 'mozilla-hacks', name: 'Mozilla Hacks', kind: 'official', url: 'https://hacks.mozilla.org/feed/', homepage: 'https://hacks.mozilla.org/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'chrome-developers', name: 'Chrome for Developers', kind: 'official', url: 'https://developer.chrome.com/static/blog/feed.xml', homepage: 'https://developer.chrome.com/blog', defaultCategory: 'dev', area: 'software', maxItems: 2 },
  { id: 'web-dev', name: 'web.dev', kind: 'official', url: 'https://web.dev/static/blog/feed.xml', homepage: 'https://web.dev/blog', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'nodejs', name: 'Node.js Blog', kind: 'official', url: 'https://nodejs.org/en/feed/blog.xml', homepage: 'https://nodejs.org/en/blog', defaultCategory: 'dev', area: 'software', maxItems: 2 },
  { id: 'python-insider', name: 'Python Insider', kind: 'official', url: 'https://blog.python.org/feeds/posts/default?alt=rss', homepage: 'https://blog.python.org/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'go-blog', name: 'The Go Blog', kind: 'official', url: 'https://go.dev/blog/feed.atom', homepage: 'https://go.dev/blog/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'rust-blog', name: 'Rust Blog', kind: 'official', url: 'https://blog.rust-lang.org/feed.xml', homepage: 'https://blog.rust-lang.org/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'typescript', name: 'TypeScript Blog', kind: 'official', url: 'https://devblogs.microsoft.com/typescript/feed/', homepage: 'https://devblogs.microsoft.com/typescript/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'dotnet', name: '.NET Blog', kind: 'official', url: 'https://devblogs.microsoft.com/dotnet/feed/', homepage: 'https://devblogs.microsoft.com/dotnet/', defaultCategory: 'dev', area: 'software', maxItems: 2 },
  { id: 'inside-java', name: 'Inside Java', kind: 'official', url: 'https://inside.java/feed.xml', homepage: 'https://inside.java/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'react', name: 'React Blog', kind: 'official', url: 'https://react.dev/rss.xml', homepage: 'https://react.dev/blog', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'nextjs', name: 'Next.js Blog', kind: 'official', url: 'https://nextjs.org/feed.xml', homepage: 'https://nextjs.org/blog', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'vercel', name: 'Vercel', kind: 'official', url: 'https://vercel.com/atom', homepage: 'https://vercel.com/blog', defaultCategory: 'dev', area: 'software', maxItems: 2 },
  { id: 'postgresql', name: 'PostgreSQL News', kind: 'official', url: 'https://www.postgresql.org/news.rss', homepage: 'https://www.postgresql.org/', defaultCategory: 'dev', area: 'software', maxItems: 2 },
  { id: 'martin-fowler', name: 'Martin Fowler', kind: 'community', url: 'https://martinfowler.com/feed.atom', homepage: 'https://martinfowler.com/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'pragmatic-engineer', name: 'The Pragmatic Engineer', kind: 'news', url: 'https://newsletter.pragmaticengineer.com/feed', homepage: 'https://newsletter.pragmaticengineer.com/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'bytebytego', name: 'ByteByteGo', kind: 'community', url: 'https://blog.bytebytego.com/feed', homepage: 'https://blog.bytebytego.com/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'smashing', name: 'Smashing Magazine', kind: 'news', url: 'https://www.smashingmagazine.com/feed/', homepage: 'https://www.smashingmagazine.com/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'css-tricks', name: 'CSS-Tricks', kind: 'community', url: 'https://css-tricks.com/feed/', homepage: 'https://css-tricks.com/', defaultCategory: 'dev', area: 'software', maxItems: 1 },
  { id: 'lwn', name: 'LWN.net', kind: 'news', url: 'https://lwn.net/headlines/rss', homepage: 'https://lwn.net/', defaultCategory: 'dev', area: 'software', maxItems: 2 },
  // Mobil
  { id: 'android-developers', name: 'Android Developers', kind: 'official', url: 'https://android-developers.googleblog.com/feeds/posts/default', homepage: 'https://android-developers.googleblog.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 4 },
  { id: 'flutter', name: 'Flutter Blog', kind: 'official', url: 'https://medium.com/feed/flutter', homepage: 'https://blog.flutter.dev/', defaultCategory: 'mobile', area: 'mobile', maxItems: 3 },
  { id: 'apple-developer', name: 'Apple Developer', kind: 'official', url: 'https://developer.apple.com/news/rss/news.rss', homepage: 'https://developer.apple.com/news/', defaultCategory: 'mobile', area: 'mobile', maxItems: 3 },
  { id: '9to5google', name: '9to5Google', kind: 'news', url: 'https://9to5google.com/feed/', homepage: 'https://9to5google.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 3 },

  { id: 'swift', name: 'Swift.org', kind: 'official', url: 'https://www.swift.org/atom.xml', homepage: 'https://www.swift.org/blog/', defaultCategory: 'mobile', area: 'mobile', maxItems: 2 },
  { id: 'kotlin', name: 'Kotlin Blog', kind: 'official', url: 'https://blog.jetbrains.com/kotlin/feed/', homepage: 'https://blog.jetbrains.com/kotlin/', defaultCategory: 'mobile', area: 'mobile', maxItems: 2 },

  { id: 'react-native', name: 'React Native Blog', kind: 'official', url: 'https://reactnative.dev/blog/rss.xml', homepage: 'https://reactnative.dev/blog', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: 'expo', name: 'Expo Changelog', kind: 'official', url: 'https://expo.dev/changelog/rss.xml', homepage: 'https://expo.dev/changelog', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: 'firebase', name: 'Firebase Blog', kind: 'official', url: 'https://firebase.blog/rss.xml', homepage: 'https://firebase.blog/', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: '9to5mac', name: '9to5Mac', kind: 'news', url: 'https://9to5mac.com/feed/', homepage: 'https://9to5mac.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 2 },
  { id: 'swiftlee', name: 'SwiftLee', kind: 'community', url: 'https://www.avanderlee.com/feed/', homepage: 'https://www.avanderlee.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: 'hacking-with-swift', name: 'Hacking with Swift', kind: 'community', url: 'https://www.hackingwithswift.com/articles/rss', homepage: 'https://www.hackingwithswift.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: 'ios-dev-weekly', name: 'iOS Dev Weekly', kind: 'community', url: 'https://iosdevweekly.com/issues.rss', homepage: 'https://iosdevweekly.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: 'android-weekly', name: 'Android Weekly', kind: 'community', url: 'https://androidweekly.net/rss.xml', homepage: 'https://androidweekly.net/', defaultCategory: 'mobile', area: 'mobile', maxItems: 1 },
  { id: 'proandroiddev', name: 'ProAndroidDev', kind: 'community', url: 'https://proandroiddev.com/feed', homepage: 'https://proandroiddev.com/', defaultCategory: 'mobile', area: 'mobile', maxItems: 2 },
  // Bulut ve DevOps
  { id: 'aws-news', name: 'AWS News Blog', kind: 'official', url: 'https://aws.amazon.com/blogs/aws/feed/', homepage: 'https://aws.amazon.com/blogs/aws/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'google-cloud', name: 'Google Cloud Blog', kind: 'official', url: 'https://cloudblog.withgoogle.com/rss/', homepage: 'https://cloud.google.com/blog', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'kubernetes', name: 'Kubernetes Blog', kind: 'official', url: 'https://kubernetes.io/feed.xml', homepage: 'https://kubernetes.io/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'cloudflare', name: 'Cloudflare Blog', kind: 'official', url: 'https://blog.cloudflare.com/rss/', homepage: 'https://blog.cloudflare.com/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },

  { id: 'azure-blog', name: 'Microsoft Azure Blog', kind: 'official', url: 'https://azure.microsoft.com/en-us/blog/feed/', homepage: 'https://azure.microsoft.com/en-us/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'aws-devops', name: 'AWS DevOps Blog', kind: 'official', url: 'https://aws.amazon.com/blogs/devops/feed/', homepage: 'https://aws.amazon.com/blogs/devops/', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'aws-containers', name: 'AWS Containers Blog', kind: 'official', url: 'https://aws.amazon.com/blogs/containers/feed/', homepage: 'https://aws.amazon.com/blogs/containers/', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'gcp-containers', name: 'Google Cloud: Kubernetes', kind: 'official', url: 'https://cloudblog.withgoogle.com/products/containers-kubernetes/rss/', homepage: 'https://cloud.google.com/blog/products/containers-kubernetes', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'cncf', name: 'CNCF Blog', kind: 'official', url: 'https://www.cncf.io/feed/', homepage: 'https://www.cncf.io/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'docker', name: 'Docker Blog', kind: 'official', url: 'https://www.docker.com/blog/feed/', homepage: 'https://www.docker.com/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'hashicorp', name: 'HashiCorp Blog', kind: 'official', url: 'https://www.hashicorp.com/blog/feed.xml', homepage: 'https://www.hashicorp.com/blog', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'github-changelog', name: 'GitHub Changelog', kind: 'official', url: 'https://github.blog/changelog/feed/', homepage: 'https://github.blog/changelog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'gitlab', name: 'GitLab Blog', kind: 'official', url: 'https://about.gitlab.com/atom.xml', homepage: 'https://about.gitlab.com/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'grafana', name: 'Grafana Labs Blog', kind: 'official', url: 'https://grafana.com/blog/index.xml', homepage: 'https://grafana.com/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'opentelemetry', name: 'OpenTelemetry Blog', kind: 'official', url: 'https://opentelemetry.io/blog/index.xml', homepage: 'https://opentelemetry.io/blog/', defaultCategory: 'cloud', area: 'cloud', maxItems: 1 },
  { id: 'redhat', name: 'Red Hat Blog', kind: 'official', url: 'https://www.redhat.com/en/rss/blog', homepage: 'https://www.redhat.com/en/blog', defaultCategory: 'cloud', area: 'cloud', maxItems: 2 },
  { id: 'the-new-stack', name: 'The New Stack', kind: 'news', url: 'https://thenewstack.io/feed/', homepage: 'https://thenewstack.io/', defaultCategory: 'cloud', area: 'cloud', maxItems: 3 },
  { id: 'sre-weekly', name: 'SRE Weekly', kind: 'community', url: 'https://sreweekly.com/feed/', homepage: 'https://sreweekly.com/', defaultCategory: 'cloud', area: 'cloud', maxItems: 1 },
  // Veri bilimi
  { id: 'kdnuggets', name: 'KDnuggets', kind: 'news', url: 'https://www.kdnuggets.com/feed', homepage: 'https://www.kdnuggets.com/', defaultCategory: 'data', area: 'data', maxItems: 3 },
  { id: 'databricks', name: 'Databricks Blog', kind: 'official', url: 'https://www.databricks.com/feed', homepage: 'https://www.databricks.com/blog', defaultCategory: 'data', area: 'data', maxItems: 3 },

  { id: 'duckdb', name: 'DuckDB', kind: 'official', url: 'https://duckdb.org/feed.xml', homepage: 'https://duckdb.org/news/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'aws-big-data', name: 'AWS Big Data Blog', kind: 'official', url: 'https://aws.amazon.com/blogs/big-data/feed/', homepage: 'https://aws.amazon.com/blogs/big-data/', defaultCategory: 'data', area: 'data', maxItems: 3 },
  { id: 'clickhouse', name: 'ClickHouse Blog', kind: 'official', url: 'https://clickhouse.com/rss.xml', homepage: 'https://clickhouse.com/blog', defaultCategory: 'data', area: 'data', maxItems: 2 },

  { id: 'towards-data-science', name: 'Towards Data Science', kind: 'community', url: 'https://towardsdatascience.com/feed/', homepage: 'https://towardsdatascience.com/', defaultCategory: 'data', area: 'data', maxItems: 3 },
  { id: 'snowflake', name: 'Snowflake Blog', kind: 'official', url: 'https://www.snowflake.com/feed/', homepage: 'https://www.snowflake.com/en/blog/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'confluent', name: 'Confluent Blog', kind: 'official', url: 'https://www.confluent.io/rss.xml', homepage: 'https://www.confluent.io/blog/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'dbt-labs', name: 'dbt Labs Blog', kind: 'official', url: 'https://www.getdbt.com/blog/rss.xml', homepage: 'https://www.getdbt.com/blog', defaultCategory: 'data', area: 'data', maxItems: 1 },
  { id: 'gcp-data-analytics', name: 'Google Cloud: Veri Analitiği', kind: 'official', url: 'https://cloudblog.withgoogle.com/products/data-analytics/rss/', homepage: 'https://cloud.google.com/blog/products/data-analytics', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'microsoft-fabric', name: 'Microsoft Fabric Blog', kind: 'official', url: 'https://blog.fabric.microsoft.com/en-us/blog/feed/', homepage: 'https://blog.fabric.microsoft.com/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'motherduck', name: 'MotherDuck Blog', kind: 'official', url: 'https://motherduck.com/rss.xml', homepage: 'https://motherduck.com/blog/', defaultCategory: 'data', area: 'data', maxItems: 1 },
  { id: 'analytics-vidhya', name: 'Analytics Vidhya', kind: 'community', url: 'https://www.analyticsvidhya.com/feed/', homepage: 'https://www.analyticsvidhya.com/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'ml-mastery', name: 'Machine Learning Mastery', kind: 'community', url: 'https://machinelearningmastery.com/feed/', homepage: 'https://machinelearningmastery.com/', defaultCategory: 'data', area: 'data', maxItems: 2 },
  { id: 'data-engineering-weekly', name: 'Data Engineering Weekly', kind: 'community', url: 'https://www.dataengineeringweekly.com/feed', homepage: 'https://www.dataengineeringweekly.com/', defaultCategory: 'data', area: 'data', maxItems: 1 },
  { id: 'netflix-tech', name: 'Netflix TechBlog', kind: 'official', url: 'https://netflixtechblog.com/feed', homepage: 'https://netflixtechblog.com/', defaultCategory: 'data', area: 'data', maxItems: 1 },
  // Gömülü sistemler ve donanım
  { id: 'hackaday', name: 'Hackaday', kind: 'community', url: 'https://hackaday.com/blog/feed/', homepage: 'https://hackaday.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 3 },
  { id: 'raspberry-pi', name: 'Raspberry Pi', kind: 'official', url: 'https://www.raspberrypi.com/news/feed/', homepage: 'https://www.raspberrypi.com/news/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'arduino', name: 'Arduino Blog', kind: 'official', url: 'https://blog.arduino.cc/feed/', homepage: 'https://blog.arduino.cc/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'embedded-com', name: 'Embedded.com', kind: 'news', url: 'https://www.embedded.com/feed/', homepage: 'https://www.embedded.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },

  { id: 'hackster', name: 'Hackster.io', kind: 'community', url: 'https://www.hackster.io/news.atom', homepage: 'https://www.hackster.io/news', defaultCategory: 'hardware', area: 'embedded', maxItems: 3 },
  { id: 'adafruit', name: 'Adafruit Blog', kind: 'community', url: 'https://blog.adafruit.com/feed/', homepage: 'https://blog.adafruit.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'espressif', name: 'Espressif Developer Blog', kind: 'official', url: 'https://developer.espressif.com/blog/index.xml', homepage: 'https://developer.espressif.com/blog/', defaultCategory: 'hardware', area: 'embedded', maxItems: 1 },
  { id: 'zephyr', name: 'Zephyr Project', kind: 'official', url: 'https://www.zephyrproject.org/feed/', homepage: 'https://www.zephyrproject.org/blog/', defaultCategory: 'hardware', area: 'embedded', maxItems: 1 },
  { id: 'memfault-interrupt', name: 'Interrupt (Memfault)', kind: 'community', url: 'https://interrupt.memfault.com/feed.xml', homepage: 'https://interrupt.memfault.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 1 },
  { id: 'electronics-weekly', name: 'Electronics Weekly', kind: 'news', url: 'https://www.electronicsweekly.com/feed/', homepage: 'https://www.electronicsweekly.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'ee-times', name: 'EE Times', kind: 'news', url: 'https://www.eetimes.com/feed/', homepage: 'https://www.eetimes.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'eenews-europe', name: 'eeNews Europe', kind: 'news', url: 'https://www.eenewseurope.com/en/feed/', homepage: 'https://www.eenewseurope.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'semiengineering', name: 'Semiconductor Engineering', kind: 'news', url: 'https://semiengineering.com/feed/', homepage: 'https://semiengineering.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 2 },
  { id: 'servethehome', name: 'ServeTheHome', kind: 'news', url: 'https://www.servethehome.com/feed/', homepage: 'https://www.servethehome.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 1 },
  // Oyun geliştirme
  { id: 'game-developer', name: 'Game Developer', kind: 'news', url: 'https://www.gamedeveloper.com/rss.xml', homepage: 'https://www.gamedeveloper.com/', defaultCategory: 'dev', area: 'gamedev', maxItems: 4 },
  { id: 'godot', name: 'Godot Engine', kind: 'official', url: 'https://godotengine.org/rss.xml', homepage: 'https://godotengine.org/blog/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'unity', name: 'Unity Blog', kind: 'official', url: 'https://unity.com/blog/rss', homepage: 'https://unity.com/blog', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'unreal-engine', name: 'Unreal Engine', kind: 'official', url: 'https://www.unrealengine.com/rss?lang=en-US', homepage: 'https://www.unrealengine.com/en-US/feed', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: '80-level', name: '80 Level', kind: 'news', url: 'https://80.lv/feed', homepage: 'https://80.lv/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'gamesindustry', name: 'GamesIndustry.biz', kind: 'news', url: 'https://www.gamesindustry.biz/feed', homepage: 'https://www.gamesindustry.biz/', defaultCategory: 'industry', area: 'gamedev', maxItems: 3 },
  { id: 'gamefromscratch', name: 'GameFromScratch', kind: 'community', url: 'https://gamefromscratch.com/feed/', homepage: 'https://gamefromscratch.com/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },

  { id: 'gpuopen', name: 'AMD GPUOpen', kind: 'official', url: 'https://gpuopen.com/feed/', homepage: 'https://gpuopen.com/', defaultCategory: 'dev', area: 'gamedev', maxItems: 1 },
  { id: 'mobilegamer', name: 'MobileGamer.biz', kind: 'news', url: 'https://mobilegamer.biz/feed/', homepage: 'https://mobilegamer.biz/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  { id: 'pocketgamer-biz', name: 'PocketGamer.biz', kind: 'news', url: 'https://www.pocketgamer.biz/rss/', homepage: 'https://www.pocketgamer.biz/', defaultCategory: 'dev', area: 'gamedev', maxItems: 2 },
  // Bilim ve teknoloji (editör yalnızca sekiz alana uyanları yayımlar)
  { id: 'new-scientist', name: 'New Scientist', kind: 'news', url: 'https://www.newscientist.com/subject/technology/feed/', homepage: 'https://www.newscientist.com/subject/technology/', defaultCategory: 'science', area: 'embedded', maxItems: 3 },

  // Teknoloji haber siteleri
  { id: 'the-verge', name: 'The Verge', kind: 'news', url: 'https://www.theverge.com/rss/index.xml', homepage: 'https://www.theverge.com/', defaultCategory: 'industry', area: 'software', maxItems: 6 },
  { id: 'techcrunch', name: 'TechCrunch', kind: 'news', url: 'https://techcrunch.com/feed/', homepage: 'https://techcrunch.com/', defaultCategory: 'industry', area: 'software', maxItems: 6 },
  { id: 'ars-technica', name: 'Ars Technica', kind: 'news', url: 'https://feeds.arstechnica.com/arstechnica/index', homepage: 'https://arstechnica.com/', defaultCategory: 'industry', area: 'software', maxItems: 6 },
  { id: 'mit-tech-review', name: 'MIT Technology Review', kind: 'news', url: 'https://www.technologyreview.com/topic/artificial-intelligence/feed', homepage: 'https://www.technologyreview.com/', defaultCategory: 'ai', area: 'ai', maxItems: 4 },
  { id: 'toms-hardware', name: "Tom's Hardware", kind: 'news', url: 'https://www.tomshardware.com/feeds/all', homepage: 'https://www.tomshardware.com/', defaultCategory: 'hardware', area: 'embedded', maxItems: 5 },

  { id: 'the-register', name: 'The Register', kind: 'news', url: 'https://www.theregister.com/headlines.atom', homepage: 'https://www.theregister.com/', defaultCategory: 'industry', area: 'software', maxItems: 3 },
  // Siber güvenlik
  { id: 'bleepingcomputer', name: 'BleepingComputer', kind: 'news', url: 'https://www.bleepingcomputer.com/feed/', homepage: 'https://www.bleepingcomputer.com/', defaultCategory: 'security', area: 'security', maxItems: 6 },
  { id: 'the-hacker-news', name: 'The Hacker News', kind: 'news', url: 'https://feeds.feedburner.com/TheHackersNews', homepage: 'https://thehackernews.com/', defaultCategory: 'security', area: 'security', maxItems: 5 },

  { id: 'krebs', name: 'Krebs on Security', kind: 'news', url: 'https://krebsonsecurity.com/feed/', homepage: 'https://krebsonsecurity.com/', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'securityweek', name: 'SecurityWeek', kind: 'news', url: 'https://www.securityweek.com/feed/', homepage: 'https://www.securityweek.com/', defaultCategory: 'security', area: 'security', maxItems: 4 },
  { id: 'dark-reading', name: 'Dark Reading', kind: 'news', url: 'https://www.darkreading.com/rss.xml', homepage: 'https://www.darkreading.com/', defaultCategory: 'security', area: 'security', maxItems: 3 },
  { id: 'the-record', name: 'The Record', kind: 'news', url: 'https://therecord.media/feed', homepage: 'https://therecord.media/', defaultCategory: 'security', area: 'security', maxItems: 3 },
  { id: 'help-net-security', name: 'Help Net Security', kind: 'news', url: 'https://www.helpnetsecurity.com/feed/', homepage: 'https://www.helpnetsecurity.com/', defaultCategory: 'security', area: 'security', maxItems: 3 },
  { id: 'cisa-advisories', name: 'CISA Güvenlik Bildirimleri', kind: 'official', url: 'https://www.cisa.gov/cybersecurity-advisories/all.xml', homepage: 'https://www.cisa.gov/news-events/cybersecurity-advisories', defaultCategory: 'security', area: 'security', maxItems: 3 },
  { id: 'microsoft-security', name: 'Microsoft Security Blog', kind: 'official', url: 'https://www.microsoft.com/en-us/security/blog/feed/', homepage: 'https://www.microsoft.com/en-us/security/blog/', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'google-security', name: 'Google Security Blog', kind: 'official', url: 'https://security.googleblog.com/feeds/posts/default', homepage: 'https://security.googleblog.com/', defaultCategory: 'security', area: 'security', maxItems: 1 },
  { id: 'project-zero', name: 'Google Project Zero', kind: 'official', url: 'https://googleprojectzero.blogspot.com/feeds/posts/default', homepage: 'https://googleprojectzero.blogspot.com/', defaultCategory: 'security', area: 'security', maxItems: 1 },
  { id: 'cisco-talos', name: 'Cisco Talos', kind: 'official', url: 'https://blog.talosintelligence.com/rss/', homepage: 'https://blog.talosintelligence.com/', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'unit42', name: 'Unit 42 (Palo Alto Networks)', kind: 'official', url: 'https://unit42.paloaltonetworks.com/feed/', homepage: 'https://unit42.paloaltonetworks.com/', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'securelist', name: 'Securelist (Kaspersky)', kind: 'official', url: 'https://securelist.com/feed/', homepage: 'https://securelist.com/', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'welivesecurity', name: 'ESET WeLiveSecurity', kind: 'official', url: 'https://www.welivesecurity.com/en/rss/feed/', homepage: 'https://www.welivesecurity.com/', defaultCategory: 'security', area: 'security', maxItems: 1 },
  { id: 'sans-isc', name: 'SANS Internet Storm Center', kind: 'community', url: 'https://isc.sans.edu/rssfeed_full.xml', homepage: 'https://isc.sans.edu/', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'trail-of-bits', name: 'Trail of Bits', kind: 'official', url: 'https://blog.trailofbits.com/feed/', homepage: 'https://blog.trailofbits.com/', defaultCategory: 'security', area: 'security', maxItems: 1 },
  { id: 'portswigger-research', name: 'PortSwigger Research', kind: 'official', url: 'https://portswigger.net/research/rss', homepage: 'https://portswigger.net/research', defaultCategory: 'security', area: 'security', maxItems: 1 },
  { id: 'socket', name: 'Socket (tedarik zinciri)', kind: 'official', url: 'https://socket.dev/api/blog/feed.atom', homepage: 'https://socket.dev/blog', defaultCategory: 'security', area: 'security', maxItems: 2 },
  { id: 'wiz', name: 'Wiz Blog', kind: 'official', url: 'https://www.wiz.io/feed/rss.xml', homepage: 'https://www.wiz.io/blog', defaultCategory: 'security', area: 'security', maxItems: 2 },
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
  'the-register',
]);

export function findSource(id: string): FeedSource | undefined {
  if (id === HACKER_NEWS.id) return HACKER_NEWS;
  return FEEDS.find((source) => source.id === id);
}
