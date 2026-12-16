import { AREA_IDS, areaFromCategory, categoryFromArea, classifyArea, classifySubtopic, enforceCyberArea, isSubtopicOf, SUBTOPIC_NAMES, subtopicScore } from './areas.ts';
import { migrateCategory } from './categories.ts';
import { contentFromStory, lacksTurkishLetters, MARK, modeText, readingMinutes } from './content.ts';
import { findSource, GENERAL_SOURCE_IDS } from './sources/feeds.ts';
import type { AiModel, Area, ArticleContent, NewsItem, Paper, Repo, Story, Vulnerability } from './types.ts';
import { CATEGORIES, NEWS_WRITER_VERSION, SUBTOPIC_NAMES_VERSION } from './types.ts';

/**
 * Yayımlanacak her kaydın şemaya uyduğunu doğrular. Hatalı bir kayıt uygulamayı bozmasın diye
 * yayımlanmaz; önceki yayından okunan durum da aynı kontrolden geçer.
 */

type Check = (value: unknown) => boolean;

const isString: Check = (v) => typeof v === 'string';
const isNonEmpty: Check = (v) => typeof v === 'string' && v.trim().length > 0;
const isNullableString: Check = (v) => v === null || typeof v === 'string';
const isInt: Check = (v) => typeof v === 'number' && Number.isFinite(v);
const isNullableInt: Check = (v) => v === null || isInt(v);
const isBool: Check = (v) => typeof v === 'boolean';
const isIso: Check = (v) => typeof v === 'string' && !Number.isNaN(Date.parse(v));
const isNullableIso: Check = (v) => v === null || isIso(v);
const isHttps: Check = (v) => typeof v === 'string' && v.startsWith('https://');
const isStringArray: Check = (v) => Array.isArray(v) && v.every(isString);
const isDate: Check = (v) => typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v);
const isNullableDate: Check = (v) => v === null || isDate(v);

const isWriter: Check = (v) => v === null || v === 'ai' || v === 'mt';
const isNullableHttps: Check = (v) => v === null || isHttps(v);
const isNullableNumber: Check = (v) => v === null || isInt(v);

function isArticle(value: unknown): boolean {
  if (value === null) return true;
  if (!value || typeof value !== 'object') return false;
  const a = value as Record<string, unknown>;
  return (
    isNonEmpty(a['intro']) &&
    Array.isArray(a['primer']) &&
    (a['primer'] as unknown[]).every((p) => conforms(p, { term: isNonEmpty, explanation: isNonEmpty })) &&
    Array.isArray(a['sections']) &&
    (a['sections'] as unknown[]).length > 0 &&
    (a['sections'] as unknown[]).every((s) => conforms(s, { heading: isNonEmpty, body: isNonEmpty }))
  );
}

function isSections(value: unknown, allowEmpty: boolean): boolean {
  return (
    Array.isArray(value) &&
    (allowEmpty || value.length > 0) &&
    value.every((s) => conforms(s, { heading: isNonEmpty, body: isNonEmpty }))
  );
}

function isStoryVersion(value: unknown): boolean {
  return conforms(value, { intro: isNonEmpty }) && isSections((value as Record<string, unknown>)['sections'], false);
}

function isStory(value: unknown): boolean {
  if (value === null) return true;
  if (!value || typeof value !== 'object') return false;
  const s = value as Record<string, unknown>;
  return (
    isStringArray(s['tldr']) &&
    isNonEmpty(s['why']) &&
    isStoryVersion(s['simple']) &&
    (s['technical'] === null || isStoryVersion(s['technical'])) &&
    Array.isArray(s['glossary']) &&
    (s['glossary'] as unknown[]).every((g) =>
      conforms(g, { term: isNonEmpty, definition: isNonEmpty, analogy: isString, usage: isString, origin: isString }),
    ) &&
    (s['basis'] === 'full' || s['basis'] === 'excerpt')
  );
}

function isModeText(value: unknown): boolean {
  if (!conforms(value, { overview: isNonEmpty })) return false;
  const sections = (value as Record<string, unknown>)['sections'];
  return (
    Array.isArray(sections) &&
    sections.every(
      (s) =>
        conforms(s, { heading: isString }) &&
        Array.isArray((s as Record<string, unknown>)['paragraphs']) &&
        ((s as Record<string, unknown>)['paragraphs'] as unknown[]).length > 0 &&
        ((s as Record<string, unknown>)['paragraphs'] as unknown[]).every(isNonEmpty),
    )
  );
}

function modeStrings(value: unknown): string[] {
  if (!value || typeof value !== 'object') return [];
  const m = value as { overview: string; sections: { paragraphs: string[] }[] };
  return [m.overview, ...m.sections.flatMap((s) => s.paragraphs)];
}

/** Sürüm 4 metni: iki mod, arka plan ve işaretli her anahtarın kartı. */
function isContent(value: unknown): boolean {
  if (value === null) return true;
  if (!value || typeof value !== 'object') return false;
  const c = value as Record<string, unknown>;
  if (!(c['basis'] === 'full' || c['basis'] === 'excerpt')) return false;
  if (!isModeText(c['simple']) || !(c['technical'] === null || isModeText(c['technical']))) return false;
  if (!isString(c['background'])) return false;
  const terms = c['terms'];
  if (!terms || typeof terms !== 'object' || Array.isArray(terms)) return false;
  const termOk = Object.values(terms as Record<string, unknown>).every((t) =>
    conforms(t, { tag: isNonEmpty, title: isNonEmpty, desc: isNonEmpty, example: isString, tr: (v) => v === undefined || isString(v) }),
  );
  if (!termOk) return false;
  const text = [...modeStrings(c['simple']), ...modeStrings(c['technical'])].join('\n');
  return [...text.matchAll(MARK)].every((m) => Object.hasOwn(terms as object, m[1]));
}

function isRepoStory(value: unknown): boolean {
  if (value === null) return true;
  return (
    conforms(value, { what: isNonEmpty, why: isNonEmpty, useCases: isStringArray, audience: isString, caution: isString }) &&
    ['readme', 'description'].includes((value as Record<string, unknown>)['basis'] as string)
  );
}

function conforms(value: unknown, shape: Record<string, Check>): boolean {
  if (!value || typeof value !== 'object') return false;
  const obj = value as Record<string, unknown>;
  return Object.entries(shape).every(([key, check]) => check(obj[key]));
}

const NEWS_SHAPE: Record<string, Check> = {
  id: isNonEmpty,
  url: isHttps,
  sourceId: isNonEmpty,
  sourceName: isNonEmpty,
  sourceKind: (v) => v === 'official' || v === 'news' || v === 'community',
  publishedAt: isIso,
  firstSeenAt: isIso,
  titleOriginal: isNonEmpty,
  excerptOriginal: isString,
  titleTr: isNullableString,
  summaryTr: isNullableString,
  category: (v) => CATEGORIES.includes(v as never),
  area: (v) => v === null || AREA_IDS.includes(v as never),
  subtopic: (v) => v === null || SUBTOPIC_NAMES.includes(v as never),
  subtopicVersion: isInt,
  format: (v) => v === 'news' || v === 'article',
  tags: isStringArray,
  translated: isBool,
  points: isNullableInt,
  comments: isNullableInt,
  discussionUrl: (v) => v === null || isHttps(v),
  imageUrl: isNullableHttps,
  article: isArticle,
  story: isStory,
  content: isContent,
  topics: isStringArray,
  importance: isNullableNumber,
  readingMinutes: isNullableNumber,
  writer: isWriter,
  writerVersion: isInt,
  hidden: isBool,
};

const MODEL_SHAPE: Record<string, Check> = {
  id: isNonEmpty,
  author: isNonEmpty,
  name: isNonEmpty,
  url: isHttps,
  pipelineTag: isNullableString,
  task: isNonEmpty,
  modality: (v) => ['text', 'vision', 'audio', 'multimodal', 'other'].includes(v as string),
  likes: isInt,
  downloads: isInt,
  trendingScore: isInt,
  rank: isInt,
  createdAt: isNullableIso,
  library: isNullableString,
  license: isNullableString,
  parameters: isNullableInt,
  summaryTr: isNullableString,
  summaryVersion: (v) => v === undefined || isInt(v),
  translated: isBool,
  cardExcerpt: isString,
  highlights: isStringArray,
  writer: isWriter,
};

const PAPER_SHAPE: Record<string, Check> = {
  id: isNonEmpty,
  url: isHttps,
  arxivUrl: isHttps,
  titleOriginal: isNonEmpty,
  abstractOriginal: isString,
  titleTr: isNullableString,
  summaryTr: isNullableString,
  upvotes: isInt,
  comments: isInt,
  publishedAt: isIso,
  authors: isStringArray,
  githubUrl: (v) => v === null || isHttps(v),
  tags: isStringArray,
  translated: isBool,
  imageUrl: isNullableHttps,
  article: isArticle,
  story: isStory,
  topics: isStringArray,
  readingMinutes: isNullableNumber,
  writer: isWriter,
  writerVersion: isInt,
};

const REPO_SHAPE: Record<string, Check> = {
  id: isNonEmpty,
  owner: isNonEmpty,
  name: isNonEmpty,
  url: isHttps,
  descriptionOriginal: isString,
  descriptionTr: isNullableString,
  language: isNullableString,
  stars: isInt,
  forks: isInt,
  createdAt: isIso,
  topics: isStringArray,
  isAi: isBool,
  translated: isBool,
  imageUrl: isNullableHttps,
  writer: isWriter,
  writerVersion: isInt,
  story: isRepoStory,
};

const KEV_SHAPE: Record<string, Check> = {
  id: isNonEmpty,
  cveId: (v) => typeof v === 'string' && /^CVE-\d{4}-\d{4,}$/.test(v),
  vendor: isNonEmpty,
  product: isNonEmpty,
  nameOriginal: isString,
  descriptionOriginal: isString,
  actionOriginal: isString,
  nameTr: isNullableString,
  descriptionTr: isNullableString,
  actionTr: isNullableString,
  dateAdded: isDate,
  dueDate: isNullableDate,
  ransomware: isBool,
  cwes: isStringArray,
  nvdUrl: isHttps,
  translated: isBool,
  explanationTr: isNullableString,
  writer: isWriter,
};

function keepValid<T>(label: string, items: unknown, shape: Record<string, Check>, warn: (msg: string) => void): T[] {
  if (!Array.isArray(items)) return [];
  const valid = items.filter((item) => conforms(item, shape)) as T[];
  if (valid.length !== items.length) warn(`${label}: ${items.length - valid.length} geçersiz kayıt atıldı`);
  return valid;
}

export const validate = {
  news: (items: unknown, warn: (m: string) => void = () => {}) => keepValid<NewsItem>('haberler', items, NEWS_SHAPE, warn),
  models: (items: unknown, warn: (m: string) => void = () => {}) => keepValid<AiModel>('modeller', items, MODEL_SHAPE, warn),
  papers: (items: unknown, warn: (m: string) => void = () => {}) => keepValid<Paper>('makaleler', items, PAPER_SHAPE, warn),
  repos: (items: unknown, warn: (m: string) => void = () => {}) => keepValid<Repo>('projeler', items, REPO_SHAPE, warn),
  security: (items: unknown, warn: (m: string) => void = () => {}) =>
    keepValid<Vulnerability>('güvenlik', items, KEV_SHAPE, warn),
};

// ---------------------------------------------------------------------------------------------
// Önceki sürümlerin yayımladığı kayıtlar yeni alanlardan yoksundur; doğrulamadan önce varsayılanlarla tamamlanır.

type Raw = Record<string, unknown>;

function obj(value: unknown): Raw | null {
  return value && typeof value === 'object' && !Array.isArray(value) ? { ...(value as Raw) } : null;
}

function writerOf(item: Raw): 'ai' | 'mt' | null {
  if (item['writer'] === 'ai' || item['writer'] === 'mt') return item['writer'];
  return item['translated'] === true ? 'mt' : null;
}

function withDefaults(item: Raw, defaults: Raw): Raw {
  for (const [key, value] of Object.entries(defaults)) {
    if (item[key] === undefined) item[key] = value;
  }
  return item;
}

export const upgrade = {
  news(value: unknown): unknown {
    const item = obj(value);
    if (!item) return value;
    item['category'] = migrateCategory(item['category']) ?? 'industry';
    withDefaults(item, {
      imageUrl: null,
      article: null,
      story: null,
      content: null,
      topics: [],
      importance: null,
      readingMinutes: null,
      writer: writerOf(item),
      writerVersion: 0,
      hidden: false,
    });
    // Eski uygulama sürümlerinin okuduğu ilk biçim artık yayımlanmıyor.
    item['article'] = null;
    if (item['area'] === undefined) {
      const title = String(item['titleOriginal'] ?? '');
      const excerpt = String(item['excerptOriginal'] ?? '');
      // Eski "sektör" ve "bilim" kayıtları sekiz alandan birine ancak anahtar kelimeleri tutarsa girer
      // (ör. bir yatırımcının vefatı Hacker News'te paylaşıldı diye "Web & Yazılım" sayılmaz).
      const legacyGeneral = item['category'] === 'industry' || item['category'] === 'science';
      const fallback = areaFromCategory(item['category'] as string) ?? (legacyGeneral ? null : (findSource(String(item['sourceId']))?.area ?? null));
      const area: Area | null = classifyArea(title, excerpt, fallback);
      item['area'] = area;
      item['subtopic'] = area ? classifySubtopic(area, title, excerpt) : null;
      if (area && (item['category'] === 'industry' || item['category'] === 'science')) item['category'] = categoryFromArea(area);
    }
    // Kaldırılan alanlar (16 Aralık 2026): "Programlama Dilleri" haberleri yeniden "Web & Yazılım"a döner; "İş ve
    // Kurumsal Teknoloji" haberleri anahtar kelimelerle uygun alana taşınır, uygun alan yoksa gösterilmez.
    if (typeof item['area'] === 'string' && !(AREA_IDS as readonly string[]).includes(item['area'])) {
      const removed = item['area'];
      const title = String(item['titleOriginal'] ?? '');
      const excerpt = String(item['excerptOriginal'] ?? '');
      const area: Area | null = removed === 'programming' ? 'software' : classifyArea(title, excerpt, null);
      item['area'] = area;
      item['subtopic'] = area ? classifySubtopic(area, title, excerpt) : null;
      if (area) item['category'] = categoryFromArea(area);
    }
    if (item['subtopic'] === undefined) item['subtopic'] = null;
    if (!Number.isInteger(item['subtopicVersion'])) item['subtopicVersion'] = 0;
    if (item['format'] !== 'news' && item['format'] !== 'article') item['format'] = findSource(String(item['sourceId']))?.format ?? 'news';
    // Sekme adları değiştiğinde (SUBTOPIC_NAMES_VERSION) eski adlarla verilmiş alt başlık yeniden tahmin edilir:
    // alanında artık bulunmayan ad anahtar kelimelerle yenisine çevrilir, bulunan ad ise anahtar kelimeleri haberde
    // güçlü biçimde geçmiyorsa kaldırılır. Toplu alt başlık denetimi (yapay zekâ) karar verene kadar alt başlığı
    // olmayan haber yalnızca alanın "Tümü" sekmesinde görünür. Adlar aynı kalıp yalnızca kural değiştiyse
    // (SUBTOPIC_VERSION) önceki karar, yeniden denetlenene kadar korunur; sekmeler bu arada boşalmaz.
    if (Number(item['subtopicVersion']) < SUBTOPIC_NAMES_VERSION) {
      const title = String(item['titleOriginal'] ?? '');
      const excerpt = String(item['excerptOriginal'] ?? '');
      const area = (AREA_IDS as readonly unknown[]).includes(item['area']) ? (item['area'] as Area) : null;
      const current = typeof item['subtopic'] === 'string' ? item['subtopic'] : null;
      if (!area) item['subtopic'] = null;
      else if (current && isSubtopicOf(area, current)) {
        if (subtopicScore(area, current, title, excerpt) < 3) item['subtopic'] = null;
      } else item['subtopic'] = classifySubtopic(area, title, excerpt);
    } else if (typeof item['subtopic'] === 'string' && !isSubtopicOf(item['area'] as Area, item['subtopic'])) {
      item['subtopic'] = null;
    }
    // Genel kaynakların (Hacker News, The Verge …) henüz yeni editörün yazmadığı haberleri yalnızca anahtar
    // kelimeleri tutarsa bir alana girer; tutmazsa editör karar verene kadar gösterilmez.
    if (GENERAL_SOURCE_IDS.has(String(item['sourceId'])) && Number(item['writerVersion'] ?? 0) < NEWS_WRITER_VERSION) {
      const title = String(item['titleOriginal'] ?? '');
      const excerpt = String(item['excerptOriginal'] ?? '');
      const area: Area | null = classifyArea(title, excerpt, null);
      if (area !== item['area']) {
        item['area'] = area;
        item['subtopic'] = area ? classifySubtopic(area, title, excerpt) : null;
      }
    }
    // Siber Güvenlik alanı yalnızca siber güvenlik haberlerini içerir; diğerleri anahtar kelimeyle başka alana
    // taşınır ya da (uygun alan yoksa) gösterilmez.
    if (item['area'] === 'security') {
      const title = String(item['titleOriginal'] ?? '');
      const excerpt = String(item['excerptOriginal'] ?? '');
      const area = enforceCyberArea('security', {
        titleOriginal: title,
        excerptOriginal: excerpt,
        titleTr: typeof item['titleTr'] === 'string' ? item['titleTr'] : null,
        summaryTr: typeof item['summaryTr'] === 'string' ? item['summaryTr'] : null,
      });
      if (area !== 'security') {
        item['area'] = area;
        item['subtopic'] = area ? classifySubtopic(area, title, excerpt) : null;
        if (area) item['category'] = categoryFromArea(area);
      }
    }
    // Sürüm 2-3 anlatımı yeni editör yeniden yazana kadar sürüm 4 biçimine aktarılır.
    // Türkçe harfleri olmadan yazılmış (bozuk) metinler yayımlanmaz; yeni editör yeniden yazar.
    if (item['content'] === null && item['story'] && isStory(item['story'])) {
      const content: ArticleContent | null = contentFromStory(item['story'] as Story);
      if (content) {
        item['content'] = content;
        item['readingMinutes'] = readingMinutes(content.simple);
      }
    }
    const current = item['content'] as ArticleContent | null;
    if (current && isContent(current)) {
      if (lacksTurkishLetters(modeText(current.simple))) {
        item['content'] = null;
        if (item['writerVersion'] === NEWS_WRITER_VERSION) item['writerVersion'] = NEWS_WRITER_VERSION - 1;
      } else if (current.technical && lacksTurkishLetters(modeText(current.technical))) {
        item['content'] = { ...current, technical: null };
      }
    }
    // Aktarılan eski anlatım ikinci kez yayımlanmaz (dosya boyutu).
    item['story'] = null;
    return item;
  },
  models(value: unknown): unknown {
    const item = obj(value);
    if (!item) return value;
    return withDefaults(item, { highlights: [], writer: writerOf(item) });
  },
  papers(value: unknown): unknown {
    const item = obj(value);
    if (!item) return value;
    return withDefaults(item, {
      imageUrl: null,
      article: null,
      story: null,
      topics: [],
      readingMinutes: null,
      writer: writerOf(item),
      writerVersion: 0,
    });
  },
  repos(value: unknown): unknown {
    const item = obj(value);
    if (!item) return value;
    return withDefaults(item, { imageUrl: null, writer: writerOf(item), writerVersion: 0, story: null });
  },
  security(value: unknown): unknown {
    const item = obj(value);
    if (!item) return value;
    return withDefaults(item, { explanationTr: null, writer: writerOf(item) });
  },
};
