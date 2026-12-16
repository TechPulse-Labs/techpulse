// TechPulse veri sözleşmesi. Mobil uygulamadaki Dart modelleri bu alan adlarını okur;
// bir alanı değiştirmeden önce app/lib/data/models klasöründeki karşılığını da değiştirin.

export const SCHEMA_VERSION = 1;

/** Model özeti çıkarma yöntemi değişince artırılır; eski özetler yeniden üretilir. */
export const MODEL_SUMMARY_VERSION = 2;

/** Yapay zekâ yazarının talimatı değişince artırılır; eski metinler sırayla yeniden yazılır. */
export const WRITER_VERSION = 1;

/**
 * Haber ve proje yazılarının biçim sürümleri. 2: haberlerde "30 saniyede", "neden önemli", sade ve teknik
 * anlatım ile kavram sözlüğü (story); projelerde README'ye dayanan kısa tanıtım yazısı.
 */
export const REPO_WRITER_VERSION = 3;

/**
 * Haber yazısının biçim sürümü. 4: uygulamanın yeni arayüzü için; her haber uygulamanın alanlarından birine ve o alanın
 * bir alt başlığına yerleşir. Temel ve Teknik anlatım "Özet" paragrafıyla başlar, ardından haberin ayrıntıları
 * bölümler hâlinde gelir. Metindeki kavramlar [[anahtar|metindeki hâli]] biçiminde işaretlenir; her anahtarın
 * açıklaması (etiket, başlık, tanım, pratik örnek) `terms` alanındadır. "Olayın arka planı" ayrı bir kutudur.
 */
export const NEWS_WRITER_VERSION = 4;

/**
 * Alt başlık kararının sürümü. 2: alt başlık yalnızca haber gerçekten o konuyu anlatıyorsa verilir (yapay zekâ
 * editörü ya da toplu alt başlık denetimi karar verir); uymuyorsa boş kalır ve haber yalnızca alanın "Tümü"
 * sekmesinde görünür. 3: alan sekmeleri yenilendi (ör. "CVE ve Exploit", "Breaking Changes", "Mağaza"); bütün
 * haberler yeni sekmelere göre yeniden denetlenir, bu sırada reklam ve tanıtım içerikleri de ayıklanır. 4: alt başlık
 * kuralı gevşetildi; haberin ana konusu bir sekmenin kapsamına giriyorsa o sekmeye konur (sürüm 3'te haberlerin
 * yarısından fazlası hiçbir sekmeye girmiyordu). Sekme adları değişmedi: sürüm 3 kararları yeniden denetlenene kadar
 * korunur (bkz. SUBTOPIC_NAMES_VERSION).
 */
export const SUBTOPIC_VERSION = 4;

/** Sekme adlarının en son değiştiği alt başlık sürümü. Bundan eski kararlar anahtar kelimelerle yeniden tahmin edilir. */
export const SUBTOPIC_NAMES_VERSION = 3;

/**
 * 3: haberler ve makaleler uzun biçimde yazılır. Sade anlatım olayın tamamını anlatır (700-1.200 kelime);
 * teknik derinlik ayrı bir istekle, bir mühendislik dergisi yazısı uzunluğunda (1.800-3.200 kelime) yazılır.
 * Makalelerde arXiv'deki tam metin okunur.
 */
export const PAPER_WRITER_VERSION = 3;

/** Uygulamadaki on iki alan. */
export type Area = 'ai' | 'security' | 'software' | 'mobile' | 'embedded' | 'cloud' | 'data' | 'gamedev' | 'os' | 'network' | 'programming' | 'business';

/** Eski uygulama sürümlerinin konu kimlikleri; yeni kayıtlarda alandan türetilir. */
export type Category = 'ai' | 'security' | 'dev' | 'data' | 'hardware' | 'cloud' | 'mobile' | 'science' | 'industry';
export const CATEGORIES: readonly Category[] = ['ai', 'security', 'dev', 'data', 'hardware', 'cloud', 'mobile', 'science', 'industry'];

/** Türkçe metni kim üretti: 'ai' = yapay zekâ editörü, 'mt' = makine çevirisi, null = henüz yok. */
export type Writer = 'ai' | 'mt' | null;

/** "Önce bunu bil" kutusundaki terim açıklaması. */
export interface Primer {
  term: string;
  explanation: string;
}

export interface ArticleSection {
  heading: string;
  body: string;
}

/** Yapay zekâ editörünün kaynak haberden yazdığı özgün Türkçe anlatım. */
export interface Article {
  intro: string;
  primer: Primer[];
  sections: ArticleSection[];
}

/** Metindeki altı çizili kavrama dokununca açılan sade açıklama. Boş alanlar uygulamada gösterilmez. */
export interface GlossaryEntry {
  /** Kavramın metinde geçtiği biçim (ör. "Clojure"). */
  term: string;
  /** Nedir? */
  definition: string;
  /** Günlük hayattan benzetme. */
  analogy: string;
  /** Nerede, ne için kullanılır? */
  usage: string;
  /** Kim geliştirdi, nereden çıktı? */
  origin: string;
}

/** Metindeki işaretli bir kavrama dokununca açılan kart. */
export interface Term {
  /** Kavramın alt alanı, büyük harfle (ör. "KRİPTOGRAFİ"). */
  tag: string;
  /** Kavramın tam adı (ör. "Lean 4 Teorem İspatlayıcı"). */
  title: string;
  /** Nedir, nasıl çalışır? 2-3 cümle. */
  desc: string;
  /** "Pratikte Ne İşe Yarar?" 1-2 cümle. */
  example: string;
  /** Kavram İngilizce kullanılıyorsa yerleşik Türkçe karşılığı (ör. hardening → "sıkılaştırma"); yoksa boş. */
  tr?: string;
}

export interface ContentSection {
  /** Bölüm başlığı; boşsa paragraflar başlıksız gösterilir. */
  heading: string;
  paragraphs: string[];
}

/** Bir okuma modunun (Temel veya Teknik) metni. Paragraflarda [[anahtar|terim]] işaretleri bulunur. */
export interface ModeText {
  /** "Özet" başlığının altındaki paragraf. */
  overview: string;
  /** Haberin ayrıntıları. */
  sections: ContentSection[];
}

/** Haberin uygulamada okunan metni (biçim sürümü 4). */
export interface ArticleContent {
  /** Anlatım haberin tam metnine mi, yalnızca kısa açıklamasına mı dayanıyor? */
  basis: 'full' | 'excerpt';
  simple: ModeText;
  /** Haberin anlatılabilecek teknik boyutu yoksa null. */
  technical: ModeText | null;
  /** "Olayın Arka Planı": bu noktaya nasıl gelindi? 2-3 cümle. */
  background: string;
  /** İşaretli kavramların açıklamaları; anahtar → kart. */
  terms: Record<string, Term>;
}

export interface StoryVersion {
  intro: string;
  sections: ArticleSection[];
}

/** Haberin iki seviyeli anlatımı (biçim sürümü 2). */
export interface Story {
  /** "30 saniyede": en önemli 3 bilgi. */
  tldr: string[];
  /** "Bu gelişme neden önemli?" */
  why: string;
  /** Sade anlatım: konuya yabancı okur için. */
  simple: StoryVersion;
  /** Teknik derinlik: konuyu bilen geliştirici için; kaynak yeterli ayrıntı vermiyorsa null. */
  technical: StoryVersion | null;
  glossary: GlossaryEntry[];
  /** Anlatım haberin tam metnine mi, yalnızca kısa açıklamasına mı dayanıyor? */
  basis: 'full' | 'excerpt';
}

/** GitHub projesinin README'ye dayanan kısa tanıtımı. */
export interface RepoStory {
  /** Ne işe yarıyor? */
  what: string;
  /** Neden ilgi görüyor? (yalnızca açılış tarihi, yıldız ve README'deki iddialara dayanır) */
  why: string;
  /** Neler yapılabilir? */
  useCases: string[];
  /** Kimin işine yarar? (boş olabilir) */
  audience: string;
  /** Güvenlik veya telif açısından dikkat notu (boş olabilir). */
  caution: string;
  basis: 'readme' | 'description';
}

export type SourceKind = 'official' | 'news' | 'community';

export interface FeedSource {
  id: string;
  name: string;
  kind: SourceKind;
  /** RSS veya Atom adresi */
  url: string;
  homepage: string;
  defaultCategory: Category;
  /** Editör çalışmadığında kullanılan alan. */
  area: Area;
  /** Bir çalışmada bu kaynaktan alınacak en fazla haber */
  maxItems: number;
  /** Kaynak haber değil yazı (blog, inceleme, rehber) yayımlıyorsa "article" (uygulamada "Yazı" etiketi). */
  format?: NewsFormat;
  /** Akıştaki görsel haberin değil sponsorun ya da bültenin görseli: bu kaynağın haberlerinde alan kapağı gösterilir. */
  noImage?: true;
}

/** Haber mi, yazı mı (blog yazısı, inceleme, rehber, mühendislik yazısı)? */
export type NewsFormat = 'news' | 'article';

/** Kaynaktan yeni okunmuş, henüz çevrilmemiş haber */
export interface RawNews {
  id: string;
  url: string;
  sourceId: string;
  title: string;
  excerpt: string;
  publishedAt: string | null;
  points?: number;
  comments?: number;
  discussionUrl?: string;
  /** Akışta haberle birlikte verilen görsel (varsa). */
  imageUrl?: string | null;
  /** Akışın verdiği tam metin (varsa); yalnızca yapay zekâ yazarına girdi olur, yayımlanmaz. */
  content?: string;
}

export interface NewsItem {
  id: string;
  url: string;
  sourceId: string;
  sourceName: string;
  sourceKind: SourceKind;
  publishedAt: string;
  firstSeenAt: string;
  titleOriginal: string;
  excerptOriginal: string;
  titleTr: string | null;
  summaryTr: string | null;
  category: Category;
  /** On iki alandan biri; editör veya anahtar kelimeler belirler. Uygun alan yoksa null (uygulamada gösterilmez). */
  area: Area | null;
  /** Alanın alt başlıklarından biri (ör. "Modeller"); belirlenemediyse null. */
  subtopic: string | null;
  /** Alt başlık kararının sürümü (bkz. SUBTOPIC_VERSION); 0: henüz denetlenmedi. */
  subtopicVersion: number;
  /** Haber mi, yazı mı? */
  format: NewsFormat;
  tags: string[];
  translated: boolean;
  points: number | null;
  comments: number | null;
  discussionUrl: string | null;
  /** Haberin kapak görseli (yayıncının og:image'i veya akıştaki görsel). */
  imageUrl: string | null;
  /** Yapay zekâ editörünün yazdığı ayrıntılı anlatım; makine çevirisinde null. Eski uygulama sürümleri bunu okur. */
  article: Article | null;
  /** İki seviyeli anlatım (biçim sürümü 2-3); 3.x uygulama sürümleri okur. */
  story: Story | null;
  /** Uygulamanın okuduğu metin (biçim sürümü 4): Özet + ayrıntılar, terimler ve arka plan. */
  content: ArticleContent | null;
  /** 2-4 kısa Türkçe konu etiketi (Keşfet'teki trend konular bunlardan çıkar). */
  topics: string[];
  /** 1 (niş) - 5 (sektörü etkileyen) önem puanı; öne çıkan haberler bununla seçilir. */
  importance: number | null;
  readingMinutes: number | null;
  writer: Writer;
  writerVersion: number;
  /** Yapay zekâ editörü teknolojiyle ilgisiz bulduysa true; uygulamada gösterilmez, yeniden yazılmaz. */
  hidden: boolean;
}

export type Modality = 'text' | 'vision' | 'audio' | 'multimodal' | 'other';

export interface AiModel {
  id: string;
  author: string;
  name: string;
  url: string;
  pipelineTag: string | null;
  task: string;
  modality: Modality;
  likes: number;
  downloads: number;
  trendingScore: number;
  rank: number;
  createdAt: string | null;
  library: string | null;
  license: string | null;
  parameters: number | null;
  summaryTr: string | null;
  summaryVersion: number;
  translated: boolean;
  /** Model kartından çıkarılan kısa metin; yalnızca çeviri için tutulur */
  cardExcerpt: string;
  /** Modelin öne çıkan özellikleri (yapay zekâ editörü yazar, en fazla 3 madde). */
  highlights: string[];
  writer: Writer;
}

export interface Paper {
  id: string;
  url: string;
  arxivUrl: string;
  titleOriginal: string;
  abstractOriginal: string;
  titleTr: string | null;
  summaryTr: string | null;
  upvotes: number;
  comments: number;
  publishedAt: string;
  authors: string[];
  githubUrl: string | null;
  tags: string[];
  translated: boolean;
  imageUrl: string | null;
  article: Article | null;
  /** Haberlerle aynı biçimde uzun anlatım (3. sürüm). */
  story: Story | null;
  topics: string[];
  readingMinutes: number | null;
  writer: Writer;
  writerVersion: number;
}

export interface Repo {
  id: string;
  owner: string;
  name: string;
  url: string;
  descriptionOriginal: string;
  descriptionTr: string | null;
  language: string | null;
  stars: number;
  forks: number;
  createdAt: string;
  topics: string[];
  isAi: boolean;
  translated: boolean;
  imageUrl: string | null;
  writer: Writer;
  writerVersion: number;
  /** README'ye dayanan kısa tanıtım yazısı; henüz yazılmadıysa null. */
  story: RepoStory | null;
}

export interface Vulnerability {
  id: string;
  cveId: string;
  vendor: string;
  product: string;
  nameOriginal: string;
  descriptionOriginal: string;
  actionOriginal: string;
  nameTr: string | null;
  descriptionTr: string | null;
  actionTr: string | null;
  dateAdded: string;
  dueDate: string | null;
  ransomware: boolean;
  cwes: string[];
  nvdUrl: string;
  translated: boolean;
  /** Açığın sade dille anlatımı: ne işe yarar, kimleri etkiler (yapay zekâ editörü yazar). */
  explanationTr: string | null;
  writer: Writer;
}

export interface Envelope<T> {
  schemaVersion: number;
  generatedAt: string;
  items: T[];
}

export interface SourceStatus {
  id: string;
  name: string;
  kind: SourceKind | 'data';
  homepage: string;
  ok: boolean;
  count: number;
  error: string | null;
  checkedAt: string;
}

export interface Meta {
  schemaVersion: number;
  generatedAt: string;
  translator: {
    model: string | null;
    requests: number;
    translatedItems: number;
    pendingItems: number;
    note: string | null;
  };
  /** Yapay zekâ editörünün bu çalışmadaki özeti. */
  editor: {
    model: string | null;
    written: number;
    failed: number;
    pending: number;
    inputTokens: number;
    outputTokens: number;
    note: string | null;
  };
  counts: Record<'news' | 'models' | 'papers' | 'repos' | 'security', number> & Partial<Record<'releases' | 'cves' | 'datasets' | 'incidents' | 'games' | 'archive', number>>;
  /** Haberlerin alt başlık ve reklam denetimi (toplu istekler). */
  extras?: { requests: number; written: number; pending: number; note: string | null };
  sources: SourceStatus[];
}

export interface State {
  news: NewsItem[];
  models: AiModel[];
  papers: Paper[];
  repos: Repo[];
  security: Vulnerability[];
}
