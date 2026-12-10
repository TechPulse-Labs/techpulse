import { classifyArea, classifySubtopic } from './areas.ts';
import { findSource } from './sources/feeds.ts';
import type { AiModel, NewsItem, Paper, RawNews, Repo, Vulnerability } from './types.ts';
import { MODEL_SUMMARY_VERSION } from './types.ts';
import { canonicalUrl, daysAgo, truncate } from './util.ts';

export const NEWS_RETENTION_DAYS = 30;
/**
 * Yazılmış en fazla haber: uygulamada okunanlar. 400 haber yalnızca son 4-5 günü tutuyordu; alan sekmeleri bu kadar
 * kısa bir sürede dolmadığı için sınır yükseltildi (yaklaşık bir haftalık haber).
 */
export const NEWS_CAP = 600;
/** Editörün sırasını bekleyen (henüz yazılmamış) en fazla haber. */
export const NEWS_PENDING_CAP = 300;
/**
 * Editörün gizlediği (ilgisiz, reklam ya da tanıtım) en fazla kayıt. Bunlar yalnızca yeniden yazılmasınlar diye
 * saklanır; okunan haberlerin sınırını doldurup onları listeden itmezler.
 */
export const NEWS_HIDDEN_CAP = 300;
export const PAPER_RETENTION_DAYS = 21;
export const PAPER_CAP = 150;

/**
 * Yeni okunan haberleri önceki yayındaki kayıtlarla birleştirir. Daha önce çevrilmiş bir haber
 * yeniden çevrilmez (kota tasarrufu); yalnızca puan ve yorum sayısı güncellenir.
 */
export function mergeNews(previous: NewsItem[], fresh: RawNews[], now: Date): NewsItem[] {
  const nowIso = now.toISOString();
  const byId = new Map<string, NewsItem>();
  // Aynı bağlantı (ör. Medium'un farklı etiket akışlarından gelen aynı yazı) tek haber olarak tutulur; yazılmış olan
  // kayıt korunur.
  const byUrl = new Map<string, string>();
  const urlKey = (url: string) => canonicalUrl(url) ?? url;
  const better = (a: NewsItem, b: NewsItem) =>
    Number(b.content !== null && !b.hidden) - Number(a.content !== null && !a.hidden) || a.firstSeenAt.localeCompare(b.firstSeenAt);
  for (const item of previous) {
    const copy = { ...item, tags: [...item.tags], topics: [...item.topics] };
    const key = urlKey(item.url);
    const otherId = byUrl.get(key);
    const other = otherId ? byId.get(otherId) : undefined;
    if (other) {
      if (better(copy, other) < 0) {
        byId.delete(other.id);
        byId.set(copy.id, copy);
        byUrl.set(key, copy.id);
      }
      continue;
    }
    byId.set(copy.id, copy);
    byUrl.set(key, copy.id);
  }

  // Aynı başlık (en az beş kelime) farklı bağlantılarla bir daha gelirse yeni kayıt eklenmez: yazar aynı yazıyı
  // DEV'de ve Medium'da paylaşıyor, Medium'da da aynı başlıklı yazı onlarca hesaptan çoğaltılıyordu (içerik
  // çiftliği). Her tekrar yapay zekâ editöründen ayrıca istek harcıyordu.
  const titleKey = (title: string) => {
    const words = title.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
    return words.split(' ').length >= 5 ? words : null;
  };
  const titles = new Set<string>();
  for (const item of byId.values()) {
    const key = titleKey(item.titleOriginal);
    if (key) titles.add(key);
  }

  for (const raw of fresh) {
    const existing = byId.get(raw.id) ?? byId.get(byUrl.get(urlKey(raw.url)) ?? '');
    if (existing) {
      if (raw.points !== undefined) existing.points = raw.points;
      if (raw.comments !== undefined) existing.comments = raw.comments;
      if (!existing.imageUrl && raw.imageUrl) existing.imageUrl = raw.imageUrl;
      if (existing.titleOriginal !== raw.title) {
        // Kaynak başlığı değiştirdiyse haber yeniden yazılır.
        existing.titleOriginal = raw.title;
        existing.excerptOriginal = truncate(raw.excerpt, 600);
        existing.translated = false;
        existing.writer = null;
        existing.writerVersion = 0;
        existing.content = null;
      }
      continue;
    }
    const source = findSource(raw.sourceId);
    if (!source) continue;
    const key = titleKey(raw.title);
    if (key) {
      if (titles.has(key)) continue;
      titles.add(key);
    }
    const area = classifyArea(raw.title, raw.excerpt, source.area);
    byUrl.set(urlKey(raw.url), raw.id);
    byId.set(raw.id, {
      id: raw.id,
      url: raw.url,
      sourceId: source.id,
      sourceName: source.name,
      sourceKind: source.kind,
      publishedAt: raw.publishedAt ?? nowIso,
      firstSeenAt: nowIso,
      titleOriginal: raw.title,
      excerptOriginal: truncate(raw.excerpt, 600),
      titleTr: null,
      summaryTr: null,
      category: source.defaultCategory,
      area,
      subtopic: area ? classifySubtopic(area, raw.title, raw.excerpt) : null,
      subtopicVersion: 0,
      format: source.format ?? 'news',
      tags: [],
      translated: false,
      points: raw.points ?? null,
      comments: raw.comments ?? null,
      discussionUrl: raw.discussionUrl ?? null,
      imageUrl: raw.imageUrl ?? null,
      article: null,
      story: null,
      content: null,
      topics: [],
      importance: null,
      readingMinutes: null,
      writer: null,
      writerVersion: 0,
      hidden: false,
    });
  }

  const minTime = daysAgo(NEWS_RETENTION_DAYS, now.getTime());
  const byDate = (a: NewsItem, b: NewsItem) => Date.parse(b.publishedAt) - Date.parse(a.publishedAt) || a.id.localeCompare(b.id);
  const recent = [...byId.values()].filter((item) => Date.parse(item.publishedAt) >= minTime).sort(byDate);
  // Yazılmış, gizlenmiş ve sırada bekleyen haberler ayrı sınırlanır: kaynak sayısı arttıkça yeni gelen (henüz
  // yazılmamış) haberler ya da gizlenen reklamlar, uygulamada okunan haberleri listeden itmez. Gizlenen kayıtlar
  // yeniden yazılmasınlar diye saklanır.
  const hidden = recent.filter((item) => item.hidden);
  const written = recent.filter((item) => !item.hidden && item.content !== null);
  const pending = recent.filter((item) => !item.hidden && item.content === null);
  return [...written.slice(0, NEWS_CAP), ...hidden.slice(0, NEWS_HIDDEN_CAP), ...pending.slice(0, NEWS_PENDING_CAP)].sort(byDate);
}

/** Trend sıralaması her çalışmada yenilenir; özet ve model kartı bilgileri korunur. */
export function mergeModels(previous: AiModel[], fresh: AiModel[]): AiModel[] {
  const old = new Map(previous.map((m) => [m.id, m]));
  return fresh.map((model, index) => {
    const before = old.get(model.id);
    const merged: AiModel = { ...model, rank: index + 1 };
    if (before && (before.writer === 'ai' || (before.summaryVersion ?? 0) === MODEL_SUMMARY_VERSION)) {
      merged.summaryTr = before.summaryTr;
      merged.summaryVersion = before.summaryVersion;
      merged.translated = before.translated;
      merged.cardExcerpt = before.cardExcerpt;
      merged.highlights = [...before.highlights];
      merged.writer = before.writer;
      merged.parameters = before.parameters ?? model.parameters;
      merged.license = model.license ?? before.license;
    }
    return merged;
  });
}

export function mergePapers(previous: Paper[], fresh: Paper[], now: Date): Paper[] {
  const byId = new Map<string, Paper>();
  for (const paper of previous) byId.set(paper.id, { ...paper });
  for (const paper of fresh) {
    const existing = byId.get(paper.id);
    if (existing) {
      existing.upvotes = paper.upvotes;
      existing.comments = paper.comments;
      existing.githubUrl = paper.githubUrl ?? existing.githubUrl;
      existing.imageUrl = existing.imageUrl ?? paper.imageUrl;
    } else {
      byId.set(paper.id, paper);
    }
  }
  const minTime = daysAgo(PAPER_RETENTION_DAYS, now.getTime());
  return [...byId.values()]
    .filter((p) => Date.parse(p.publishedAt) >= minTime)
    .sort((a, b) => b.publishedAt.slice(0, 10).localeCompare(a.publishedAt.slice(0, 10)) || b.upvotes - a.upvotes)
    .slice(0, PAPER_CAP);
}

export function mergeRepos(previous: Repo[], fresh: Repo[]): Repo[] {
  const old = new Map(previous.map((r) => [r.id, r]));
  return fresh.map((repo) => {
    const before = old.get(repo.id);
    if (before && before.descriptionOriginal === repo.descriptionOriginal) {
      return {
        ...repo,
        descriptionTr: before.descriptionTr,
        translated: before.translated,
        writer: before.writer,
        writerVersion: before.writerVersion,
        story: before.story,
      };
    }
    return repo;
  });
}

export function mergeKev(previous: Vulnerability[], fresh: Vulnerability[]): Vulnerability[] {
  const old = new Map(previous.map((v) => [v.id, v]));
  return fresh.map((vuln) => {
    const before = old.get(vuln.id);
    if (before && before.translated && before.descriptionOriginal === vuln.descriptionOriginal) {
      return {
        ...vuln,
        nameTr: before.nameTr,
        descriptionTr: before.descriptionTr,
        actionTr: before.actionTr,
        explanationTr: before.explanationTr,
        translated: true,
        writer: before.writer,
      };
    }
    return vuln;
  });
}
