import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { addSecurityAlerts, CVE_TRANSLATE_RESERVE, fetchCveRecord, isAlert, recordFromCve, translateCves, type CveRecord } from './alerts.ts';
import { mergeKev, mergeModels, mergeNews, mergePapers, mergeRepos } from './merge.ts';
import { FEEDS, findSource, HACKER_NEWS } from './sources/feeds.ts';
import { fetchTrendingRepos } from './sources/github.ts';
import { fetchHackerNews } from './sources/hackernews.ts';
import { enrichModel, fetchDailyPapers, fetchTrendingModels } from './sources/huggingface.ts';
import { fetchKev } from './sources/kev.ts';
import { fetchFeed } from './sources/rss.ts';
import type { TranslateFn } from './mt.ts';
import { isRelevant } from './classify.ts';
import { fetchArticle, type ArticlePage } from './article.ts';
import { reserveRequests, type LlmClient } from './llm.ts';
import { applyCategories, polishState, translatePending, type TranslateSummary } from './translate.ts';
import { cleanNewsImages, isOwnImage, knownImage } from './images.ts';
import { promoReason } from './promo.ts';
import { repairContent } from './content.ts';
import { buildWeekly, type Weekly } from './weekly.ts';
import { runEditor, type EditorSummary } from './writer.ts';
import type { AiModel, Envelope, FeedSource, Meta, Paper, RawNews, Repo, SourceStatus, State, Vulnerability } from './types.ts';
import { SCHEMA_VERSION } from './types.ts';
import { errorMessage, fetchJson, log, mapLimit, previousReadFailed } from './util.ts';
import { upgrade, validate } from './validate.ts';
import { collectHub, defaultHubFetchers, emptyHub, loadPreviousHub, writeExtras, writeHub, type ExtrasSummary, type HubFetchers } from './hub.ts';
import { loadArchive, updateArchive, writeArchive, writeCardPages } from './share.ts';
import { plainHub, plainMeta, plainNews, plainState, plainWeekly } from './plaintext.ts';
import { loadMonthCards, updateMonthCards, writeMonthCards } from './yearcards.ts';

export interface Fetchers {
  feed: (source: FeedSource) => Promise<RawNews[]>;
  hackerNews: () => Promise<RawNews[]>;
  trendingModels: () => Promise<AiModel[]>;
  enrichModel: (model: AiModel) => Promise<AiModel>;
  dailyPapers: () => Promise<Paper[]>;
  repos: () => Promise<Repo[]>;
  kev: () => Promise<Vulnerability[]>;
  /** Haber sayfası (kapak görseli ve metin). */
  page: (url: string) => Promise<ArticlePage>;
}

export interface PipelineOptions {
  outDir: string;
  previousBaseUrl?: string;
  previousDir?: string;
  token?: string;
  now?: Date;
  /** Makine çevirisi; null ise çeviri yapılmaz (kayıtlar özgün diliyle yayımlanır). */
  translate?: TranslateFn | null;
  maxTranslationTexts?: number;
  /** Yapay zekâ editörü (Claude). Varsa Türkçe metinleri o yazar; yoksa makine çevirisi kullanılır. */
  llm?: LlmClient | null;
  /** Bir çalışmada yapay zekâ editörünün yazacağı en fazla kayıt. */
  aiMaxItems?: number;
  aiConcurrency?: number;
  aiDeadlineMs?: number;
  fetchers?: Partial<Fetchers>;
  /** Veri dosyaları (sürümler, CVE, veri setleri, kesintiler, oyunlar); testlerde sahteleri verilir. */
  hubFetchers?: Partial<HubFetchers>;
  /**
   * Kritik açık uyarıları için CVE.org kaydı. Kaynak toplayıcıları dışarıdan verilen (test) çalışmalarda verilmezse
   * uyarı eklenmez.
   */
  cveRecord?: (cveId: string) => Promise<CveRecord>;
  /** Haberlerin alt başlık ve reklam denetimi için bir çalışmada en fazla istek. */
  extrasMaxRequests?: number;
  /** Paylaşım sayfalarının kök adresi ve Android kurulum dosyası. */
  siteUrl?: string;
  apkUrl?: string;
}

export interface PipelineResult {
  state: State;
  meta: Meta;
  weekly: Weekly;
}

const FILES = ['news', 'models', 'papers', 'repos', 'security'] as const;
type FileKey = (typeof FILES)[number];

/** Önceki yayının haftalık özeti (yoksa null). */
async function loadPreviousWeekly(options: PipelineOptions): Promise<Weekly | null> {
  try {
    let weekly: Weekly;
    if (options.previousDir) {
      weekly = JSON.parse(await readFile(join(options.previousDir, 'v1', 'weekly.json'), 'utf8'));
    } else if (options.previousBaseUrl) {
      const base = options.previousBaseUrl.replace(/\/+$/, '');
      weekly = await fetchJson<Weekly>(`${base}/v1/weekly.json?t=${Date.now()}`, { retries: 1, timeoutMs: 20_000 });
    } else {
      return null;
    }
    return weekly && typeof weekly.generatedAt === 'string' && weekly.areas && weekly.topics ? weekly : null;
  } catch (error) {
    previousReadFailed('weekly.json', error);
    return null;
  }
}

async function loadPrevious(options: PipelineOptions): Promise<State> {
  const state: State = { news: [], models: [], papers: [], repos: [], security: [] };
  if (!options.previousBaseUrl && !options.previousDir) return state;
  await Promise.all(
    FILES.map(async (key) => {
      try {
        let envelope: Envelope<unknown>;
        if (options.previousDir) {
          envelope = JSON.parse(await readFile(join(options.previousDir, 'v1', `${key}.json`), 'utf8'));
        } else {
          const base = options.previousBaseUrl!.replace(/\/+$/, '');
          envelope = await fetchJson<Envelope<unknown>>(`${base}/v1/${key}.json?t=${Date.now()}`, { retries: 1, timeoutMs: 20_000 });
        }
        if (envelope?.schemaVersion !== SCHEMA_VERSION) return;
        const warn = (msg: string) => log.warn(`Önceki yayın: ${msg}`);
        const items = Array.isArray(envelope.items) ? envelope.items.map((item) => upgrade[key](item)) : [];
        (state as unknown as Record<FileKey, unknown[]>)[key] = validate[key](items, warn);
      } catch (error) {
        previousReadFailed(`${key}.json`, error);
      }
    }),
  );
  return state;
}

function defaultFetchers(token: string | undefined): Fetchers {
  return {
    feed: (source) => fetchFeed(source),
    hackerNews: () => fetchHackerNews(),
    trendingModels: () => fetchTrendingModels(),
    enrichModel: (model) => enrichModel(model),
    dailyPapers: () => fetchDailyPapers(),
    repos: () => fetchTrendingRepos(token),
    kev: () => fetchKev(),
    page: (url) => fetchArticle(url),
  };
}

async function track<T>(
  statuses: SourceStatus[],
  info: Omit<SourceStatus, 'ok' | 'count' | 'error' | 'checkedAt'>,
  run: () => Promise<T[]>,
): Promise<T[] | null> {
  const checkedAt = new Date().toISOString();
  try {
    const items = await run();
    statuses.push({ ...info, ok: true, count: items.length, error: null, checkedAt });
    return items;
  } catch (error) {
    log.warn(`${info.name}: ${errorMessage(error)}`);
    statuses.push({ ...info, ok: false, count: 0, error: errorMessage(error), checkedAt });
    return null;
  }
}

export async function runPipeline(options: PipelineOptions): Promise<PipelineResult> {
  const now = options.now ?? new Date();
  const fetchers: Fetchers = { ...defaultFetchers(options.token), ...(options.fetchers ?? {}) };
  const previous = await loadPrevious(options);
  const previousWeekly = await loadPreviousWeekly(options);
  const previousHub = options.previousBaseUrl || options.previousDir ? await loadPreviousHub(options) : emptyHub();
  const previousArchive = await loadArchive(options, now);
  const previousMonthCards = await loadMonthCards(options);
  // Kaldırılan kaynakların eski haberleri yayımlanmaz.
  previous.news = previous.news.filter((n) => findSource(n.sourceId));
  // Arşivde duran ama akışta olmayan okunabilir haberler akışa geri alınır: yazılmış haber sınırı eskiden gizlenen
  // kayıtlarla paylaşıldığı için okunan haberler akıştan düşmüştü ve alan sekmeleri yalnızca birkaç günün haberiyle
  // kalıyordu. Sınırlar ve yeniden denetimler (alt başlık, reklam) bu haberlere de uygulanır.
  const inFeed = new Set(previous.news.map((n) => n.id));
  const restored = validate.news(
    [...previousArchive.values()].filter((n) => !inFeed.has(n.id) && findSource(n.sourceId)).map((n) => upgrade.news(n)),
    (msg) => log.warn(`Arşiv: ${msg}`),
  );
  if (restored.length > 0) {
    previous.news.push(...restored);
    log.info(`Arşivden akışa geri alınan haber: ${restored.length}`);
  }
  log.info(
    `Önceki yayın: ${previous.news.length} haber, ${previous.models.length} model, ${previous.papers.length} makale, ` +
      `${previous.repos.length} proje, ${previous.security.length} güvenlik kaydı`,
  );

  // 1) Kaynakları topla. Bir kaynağın çökmesi diğerlerini etkilemez.
  const statuses: SourceStatus[] = [];
  const feedResults = await mapLimit(FEEDS, 10, (source) =>
    track(statuses, { id: source.id, name: source.name, kind: source.kind, homepage: source.homepage }, () => fetchers.feed(source)),
  );
  const hn = await track(
    statuses,
    { id: HACKER_NEWS.id, name: HACKER_NEWS.name, kind: HACKER_NEWS.kind, homepage: HACKER_NEWS.homepage },
    () => fetchers.hackerNews(),
  );
  const [models, papers, repos, kev] = await Promise.all([
    track(statuses, { id: 'hf-models', name: 'Hugging Face (trend modeller)', kind: 'data', homepage: 'https://huggingface.co/models' }, () =>
      fetchers.trendingModels(),
    ),
    track(statuses, { id: 'hf-papers', name: 'Hugging Face Daily Papers', kind: 'data', homepage: 'https://huggingface.co/papers' }, () =>
      fetchers.dailyPapers(),
    ),
    track(statuses, { id: 'github-trending', name: 'GitHub (yükselen projeler)', kind: 'data', homepage: 'https://github.com/' }, () =>
      fetchers.repos(),
    ),
    track(statuses, { id: 'cisa-kev', name: 'CISA KEV', kind: 'data', homepage: 'https://www.cisa.gov/known-exploited-vulnerabilities-catalog' }, () =>
      fetchers.kev(),
    ),
  ]);

  const freshNews = [...feedResults.flatMap((r) => r ?? []), ...(hn ?? [])];

  // 2) Önceki yayınla birleştir. Bir kaynak bu çalışmada okunamadıysa eski kayıtlar korunur.
  const state: State = {
    news: mergeNews(previous.news, freshNews, now),
    models: models ? mergeModels(previous.models, models) : previous.models,
    papers: mergePapers(previous.papers, papers ?? [], now),
    repos: repos ? mergeRepos(previous.repos, repos) : previous.repos,
    security: kev ? mergeKev(previous.security, kev) : previous.security,
  };

  // Veri dosyaları (son sürümler, kritik CVE'ler, trend veri setleri, kesintiler, oyunlar): uygulama artık göstermez;
  // eski sürümler bozulmasın diye yayımlanmaya devam eder.
  // Kaynak toplayıcıları dışarıdan verilen (test) çalışmalarda veri dosyaları da ağa çıkmaz.
  const offlineHub: HubFetchers = {
    release: async () => null,
    cves: async () => [],
    datasets: async () => [],
    incidents: async () => ({ items: [], failed: [] }),
    games: async () => [],
  };
  const hubFetchers: HubFetchers = {
    ...(options.fetchers ? offlineHub : defaultHubFetchers(options.token, now)),
    ...(options.hubFetchers ?? {}),
  };
  const hub = await collectHub(hubFetchers, previousHub, state, now, statuses);

  // Reklam ve tanıtım içerikleri her durumda, önceden yazılmış olsalar da yayından çıkarılır. Yapay zekâ editörü
  // yoksa teknolojiyle ilgisiz genel haberler de anahtar kelimelerle ayıklanır; editör varsa ilgisizliği (ve kuralların
  // yakalayamadığı tanıtımları) o belirler (hidden).
  const before = state.news.length;
  removePromotions(state);
  if (!options.llm) state.news = state.news.filter((n) => isAlert(n) || isRelevant(n.titleOriginal, n.excerptOriginal, findSource(n.sourceId)));
  if (state.news.length !== before) log.info(`Reklam, tanıtım ya da ilgisiz bulunan ${before - state.news.length} haber ayıklandı.`);

  // 3) Yeni modellerin kartını oku (parametre sayısı, lisans, kısa açıklama).
  const toEnrich = state.models.filter((m) => m.writer !== 'ai' && m.cardExcerpt === '').slice(0, 15);
  if (toEnrich.length > 0) {
    const enriched = await mapLimit(toEnrich, 4, async (model) => {
      try {
        return await fetchers.enrichModel(model);
      } catch {
        return model;
      }
    });
    const byId = new Map(enriched.map((m) => [m.id, m]));
    state.models = state.models.map((m) => byId.get(m.id) ?? m);
  }

  // 4) Türkçe metinler. Yapay zekâ editörü varsa kaynakları okuyup özgün metin yazar; yoksa (veya editör
  //    durursa) açık kaynak OPUS-MT ile başlık ve kısa açıklama çevrilir.
  applyCategories(state);
  // Editörden önceki işler çalışmanın istek sınırının en fazla yarısını kullanır; diğer yarısı editöre kalır
  // (yoğunlukta yeniden denemeler de istek sayıldığından ön işler bütçenin tamamını tüketebiliyordu).
  const left = options.llm?.requestsLeft;
  const early =
    options.llm && left !== undefined
      ? reserveRequests(
          options.llm,
          Math.ceil(left / 2),
          (n) => `Kalan ${n} Gemini isteği yapay zeka editörüne ayrıldı; kalan kayıtlar sonraki çalışmada yazılacak.`,
        )
      : options.llm;
  // Haftalık özet editörden önce yazılır: editör isteği sınırını doldursa da günde bir kez güncellenir.
  const weekly = await buildWeekly(state.news, previousWeekly, early, now);
  let editor: EditorSummary | null = null;
  let extras: ExtrasSummary | null = null;
  // Kritik güvenlik açığı uyarıları (NVD, CISA KEV, CVE.org): editörden önce, en fazla birkaç toplu istekle.
  const cveRecord = options.cveRecord ?? (options.fetchers ? null : fetchCveRecord);
  if (cveRecord) {
    try {
      const bulletin = new Map(hub.cves.map((c) => [c.id, c]));
      // Bültende CVE.org'dan okunmuş kayıt yeniden sorulmaz.
      const fetchRecord = async (id: string) => {
        const known = bulletin.get(id);
        return known?.enriched ? recordFromCve(known) : cveRecord(id);
      };
      await addSecurityAlerts(state, { cves: hub.cves, kev: state.security, now, llm: early ?? null, fetchRecord });
    } catch (error) {
      log.warn(`Güvenlik uyarıları: ${errorMessage(error)}`);
    }
  }
  if (options.llm && early) {
    // Haberlerin alt başlık ve reklam denetimi editörden önce yapılır (az sayıda toplu istek).
    extras = await writeExtras(state, early, { maxRequests: options.extrasMaxRequests ?? 12 });
    const feedContent = new Map(freshNews.filter((n) => n.content).map((n) => [n.id, n.content!]));
    // Editör her çalışmada istek sınırına ulaştığı için bülten çevirisine CVE_TRANSLATE_RESERVE istek ayrılır;
    // ayrılan paya inen editör, çalışmanın istek sınırına ulaşmış gibi durur (aynı not).
    editor = await runEditor(state, reserveRequests(options.llm, CVE_TRANSLATE_RESERVE), {
      maxItems: options.aiMaxItems,
      concurrency: options.aiConcurrency,
      deadlineMs: options.aiDeadlineMs,
      feedContent,
      fetchPage: fetchers.page,
    });
    // Bülten açıklamalarının çevirisi haberlerden sonra, ayrılan istekle (haber kuyruğu boşsa daha çok). Editörün
    // çalışmanın istek sınırında durması çeviriyi durdurmaz; günlük kota, anahtar ya da bakiye hatası durdurur.
    if (!editor.providerStop && hub.cves.length > 0) {
      const wanted = editor.pending === 0 ? 6 : CVE_TRANSLATE_RESERVE;
      const left = options.llm.requestsLeft;
      const maxRequests = left === undefined ? wanted : Math.min(wanted, left);
      if (maxRequests > 0) await translateCves(hub.cves, options.llm, { maxRequests });
    }
  } else {
    await fetchNewImages(state, fetchers, now);
  }
  let translation: TranslateSummary = { model: null, texts: 0, translatedItems: 0, pendingItems: 0, note: null };
  if (options.translate) {
    translation = await translatePending(state, options.translate, { maxTexts: options.maxTranslationTexts });
  }
  // Terim düzeltmeleri (ör. "kırılganlık" → "güvenlik açığı") ve CISA açık adlarının sözlükle çevirisi.
  polishState(state);
  // Cümle ortasından bölünmüş paragraflar birleştirilir (önceden yayımlanmış haberler de düzelir; bkz. repairParagraphs).
  for (const item of state.news) if (item.content) item.content = repairContent(item.content);
  // Özeti yazılmış modellerin kart metnini yayımlamaya gerek yok.
  for (const model of state.models) if (model.translated) model.cardExcerpt = '';
  // Editörün Türkçe başlıklarıyla reklam denetimi bir kez daha; ardından görseller: yalnızca haberin kendi görseli
  // kalır (Wikipedia'dan bulunmuş, site geneli ya da stok görseller kaldırılır; uygulama alanın kapağını gösterir).
  removePromotions(state);
  const removedImages = cleanNewsImages(state.news);
  if (removedImages > 0) log.info(`Haberin kendi görseli olmayan ${removedImages} görsel kaldırıldı (alan kapağı gösterilecek).`);

  // 5) Doğrula ve yaz.
  const warn = (msg: string) => log.warn(`Yayın öncesi doğrulama: ${msg}`);
  // Türkçe metinlerde şapkalı harf ve uzun çizgi kalmaz (önceki yayından taşınan kayıtlar dahil).
  const output: State = plainState({
    news: validate.news(state.news, warn),
    models: validate.models(state.models, warn),
    papers: validate.papers(state.papers, warn),
    repos: validate.repos(state.repos, warn),
    security: validate.security(state.security, warn),
  });

  const generatedAt = now.toISOString();
  const meta: Meta = {
    schemaVersion: SCHEMA_VERSION,
    generatedAt,
    translator: {
      model: translation.model,
      requests: translation.texts,
      translatedItems: translation.translatedItems,
      pendingItems: translation.pendingItems,
      note: translation.note,
    },
    editor: {
      model: editor?.model ?? null,
      written: editor?.written ?? 0,
      failed: editor?.failed ?? 0,
      pending: editor?.pending ?? 0,
      inputTokens: editor?.inputTokens ?? 0,
      outputTokens: editor?.outputTokens ?? 0,
      note: editor ? editor.note : 'Yapay zeka editörü kapalı (GEMINI_API_KEY veya ANTHROPIC_API_KEY tanımlı değil)',
    },
    counts: {
      news: output.news.length,
      models: output.models.length,
      papers: output.papers.length,
      repos: output.repos.length,
      security: output.security.length,
      releases: hub.releases.length,
      cves: hub.cves.length,
      datasets: hub.datasets.length,
      incidents: hub.incidents.length,
      games: hub.games.length,
    },
    extras: extras ?? undefined,
    sources: statuses.sort((a, b) => a.name.localeCompare(b.name, 'tr')),
  };

  // Paylaşım sayfaları ve 30 günlük arşiv (akıştan düşen haberler de bağlantıyla açılabilsin).
  const archive = updateArchive(previousArchive, output.news, now).map(plainNews);
  meta.counts.archive = archive.length;
  const siteUrl = (options.siteUrl ?? options.previousBaseUrl ?? 'https://techpulse-labs.github.io/techpulse').replace(/\/+$/, '');
  const apkUrl = options.apkUrl ?? 'https://github.com/TechPulse-Labs/techpulse/releases/latest/download/TechPulse.apk';

  const published = { meta: plainMeta(meta), weekly: plainWeekly(weekly) };
  await writeOutput(options.outDir, output, published.meta, published.weekly);
  await writeHub(options.outDir, plainHub(hub), generatedAt);
  const shownIds = new Set(output.news.filter((n) => !n.hidden && n.area !== null && n.content !== null).map((n) => n.id));
  await writeArchive(options.outDir, archive, generatedAt, { siteUrl, apkUrl, inFeed: shownIds });
  // "1 yıl" filtresi için bir yıllık metinsiz kartlar (aylık dosyalar).
  const monthCards = updateMonthCards(previousMonthCards, archive, output.news, now).map(plainNews);
  await writeMonthCards(options.outDir, monthCards, generatedAt);
  // Arşivden düşen haberlerin paylaşım bağlantıları da bir yıl boyunca açılsın (metinsiz, kaynağa bağlantılı sayfa).
  const cardPages = await writeCardPages(options.outDir, monthCards, new Set(archive.map((n) => n.id)), { siteUrl, apkUrl });
  if (cardPages > 0) log.info(`Arşivden düşmüş haberler için paylaşım sayfası: ${cardPages}`);
  return { state: output, ...published };
}

/** Reklam, tanıtım ve konu dışı içerikleri (bkz. promo.ts) yayından çıkarır. */
function removePromotions(state: State): void {
  const removed: string[] = [];
  state.news = state.news.filter((n) => {
    const reason = promoReason(n);
    if (reason) removed.push(`${reason}: ${n.titleOriginal.slice(0, 80)}`);
    return reason === null;
  });
  if (removed.length > 0) log.info(`Reklam, tanıtım ya da konu dışı (film, dizi) olarak ayıklanan ${removed.length} haber:\n  ${removed.slice(0, 40).join('\n  ')}`);
}

/** Editör yokken: bu çalışmada ilk kez görülen ve görseli olmayan haberlerin sayfasından kapak görselini okur. */
async function fetchNewImages(state: State, fetchers: Fetchers, now: Date): Promise<void> {
  const nowIso = now.toISOString();
  for (const item of state.news) item.imageUrl ??= knownImage(item.url);
  const targets = state.news.filter((n) => !isOwnImage(n.imageUrl, n.publishedAt) && n.firstSeenAt === nowIso).slice(0, 80);
  if (targets.length === 0) return;
  let found = 0;
  await mapLimit(targets, 6, async (item) => {
    try {
      const page = await fetchers.page(item.url);
      if (isOwnImage(page.imageUrl, item.publishedAt)) {
        item.imageUrl = page.imageUrl;
        found++;
      }
    } catch {
      // Sayfa okunamazsa uygulama konuya özel bir kapak çizer.
    }
  });
  log.info(`Kapak görseli: ${targets.length} haberden ${found} tanesinde bulundu.`);
}

async function writeOutput(outDir: string, state: State, meta: Meta, weekly: Weekly): Promise<void> {
  const dir = join(outDir, 'v1');
  await mkdir(dir, { recursive: true });
  for (const key of FILES) {
    const envelope: Envelope<unknown> = {
      schemaVersion: SCHEMA_VERSION,
      generatedAt: meta.generatedAt,
      items: (state as unknown as Record<FileKey, unknown[]>)[key],
    };
    await writeFile(join(dir, `${key}.json`), JSON.stringify(envelope));
  }
  await writeFile(join(dir, 'meta.json'), JSON.stringify(meta, null, 2));
  await writeFile(join(dir, 'weekly.json'), JSON.stringify(weekly));
  await writeFile(join(outDir, '.nojekyll'), '');
  await writeFile(join(outDir, 'index.html'), landingPage(meta));
}

function landingPage(meta: Meta): string {
  const rows = meta.sources
    .map((s) => `<tr><td>${escapeHtml(s.name)}</td><td>${s.ok ? '✓' : '✗'}</td><td>${s.count}</td></tr>`)
    .join('');
  return `<!doctype html><html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TechPulse Veri API</title><style>body{font:16px/1.5 system-ui,sans-serif;max-width:720px;margin:40px auto;padding:0 16px;color:#1b1b1f}
code{background:#eef;padding:2px 6px;border-radius:4px}table{border-collapse:collapse;width:100%}td{border-bottom:1px solid #ddd;padding:6px 4px}</style></head>
<body><h1>TechPulse Veri API</h1><p>TechPulse mobil uygulamasının okuduğu statik JSON uçları. Son güncelleme: <b>${escapeHtml(meta.generatedAt)}</b></p>
<ul><li><code>v1/news.json</code>: haberler (${meta.counts.news})</li><li><code>v1/models.json</code>: trend modeller (${meta.counts.models})</li>
<li><code>v1/papers.json</code>: makaleler (${meta.counts.papers})</li><li><code>v1/repos.json</code>: yükselen projeler (${meta.counts.repos})</li>
<li><code>v1/security.json</code>: CISA KEV (${meta.counts.security})</li><li><code>v1/weekly.json</code>: haftalık özet ve gündemdeki konular</li><li><code>v1/meta.json</code>: kaynak durumu</li></ul>
<h2>Kaynaklar</h2><table>${rows}</table><p>İçeriklerin tüm hakları kaynaklarına aittir; TechPulse yalnızca başlık, kısa Türkçe özet ve bağlantı yayımlar.</p></body></html>`;
}

function escapeHtml(text: string): string {
  return text.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);
}
