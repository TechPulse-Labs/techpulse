import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { AREA_INFO, isSubtopicOf } from './areas.ts';
import { applyCveRecord, carryCve, cveBulletin, cvePriority, fetchCveRecord, isAlert, normalizeCve, type CveRecord } from './alerts.ts';
import { LlmFatalError, type LlmClient } from './llm.ts';
import { RELEASE_PROJECTS, fetchLatestRelease, type Release } from './sources/releases.ts';
import { fetchPopularGames, type Game } from './sources/games.ts';
import { fetchCves, fetchIncidents, fetchTrendingDatasets, type Cve, type Dataset, type Incident } from './sources/trackers.ts';
import { SCHEMA_VERSION, SUBTOPIC_VERSION, type Envelope, type SourceStatus, type State } from './types.ts';
import { errorMessage, fetchJson, log, mapLimit, PLAIN_TR_RULE, previousReadFailed } from './util.ts';

/**
 * Veri dosyaları: son sürümler (GitHub/endoflife.date), güvenlik açığı bülteni (NVD, CVE.org, CISA KEV), trend veri
 * setleri (Hugging Face), bulut platformlarının kesinti kayıtları (durum sayfaları) ve popüler oyunlar (Steam).
 * Uygulama 5.2'den beri yalnızca cves.json'u gösterir (Siber Güvenlik > CVE ve Exploit sekmesindeki bülten); diğer
 * dosyalar eski sürümler bozulmasın diye yayımlanmaya devam eder. Önceki yayındaki Türkçe metinler korunur.
 */
export interface HubState {
  releases: Release[];
  cves: Cve[];
  datasets: Dataset[];
  incidents: Incident[];
  games: Game[];
}

export const HUB_FILES = ['releases', 'cves', 'datasets', 'incidents', 'games'] as const;
type HubKey = (typeof HUB_FILES)[number];

export interface HubFetchers {
  release: (projectId: string) => Promise<Release | null>;
  cves: () => Promise<Cve[]>;
  /** CVE.org kaydı (etkilenen ürün ve sürümler, yama bağlantısı); verilmezse bülten NVD bilgileriyle kalır. */
  cveRecord?: (cveId: string) => Promise<CveRecord>;
  datasets: () => Promise<Dataset[]>;
  incidents: () => Promise<{ items: Incident[]; failed: string[] }>;
  games: () => Promise<Game[]>;
}

export function defaultHubFetchers(token: string | undefined, now: Date): HubFetchers {
  return {
    release: async (id) => {
      const project = RELEASE_PROJECTS.find((p) => p.id === id);
      return project ? fetchLatestRelease(project, token) : null;
    },
    cves: () => fetchCves(now),
    cveRecord: (id) => fetchCveRecord(id),
    datasets: () => fetchTrendingDatasets(),
    incidents: () => fetchIncidents(now),
    games: () => fetchPopularGames(),
  };
}

export const emptyHub = (): HubState => ({ releases: [], cves: [], datasets: [], incidents: [], games: [] });

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/** Önceki yayının veri dosyaları (biçimi bozuk kayıtlar atlanır). */
export async function loadPreviousHub(options: { previousBaseUrl?: string; previousDir?: string }): Promise<HubState> {
  const hub = emptyHub();
  await Promise.all(
    HUB_FILES.map(async (key) => {
      try {
        let envelope: Envelope<unknown>;
        if (options.previousDir) {
          envelope = JSON.parse(await readFile(join(options.previousDir, 'v1', `${key}.json`), 'utf8'));
        } else if (options.previousBaseUrl) {
          const base = options.previousBaseUrl.replace(/\/+$/, '');
          envelope = await fetchJson<Envelope<unknown>>(`${base}/v1/${key}.json?t=${Date.now()}`, { retries: 1, timeoutMs: 20_000 });
        } else {
          return;
        }
        if (envelope?.schemaVersion !== SCHEMA_VERSION || !Array.isArray(envelope.items)) return;
        const items = envelope.items.filter((i) => isObject(i) && typeof i['id'] === 'string');
        (hub as unknown as Record<HubKey, unknown[]>)[key] = items;
      } catch (error) {
        previousReadFailed(`${key}.json`, error);
      }
    }),
  );
  return hub;
}

const WEEK_MS = 7 * 86_400_000;
/** Bir çalışmada CVE.org'dan okunacak en fazla kayıt. */
export const CVE_ENRICH_PER_RUN = 500;

/** Veri dosyalarını toplar. Bir kaynak okunamazsa önceki yayındaki kayıtlar korunur. */
export async function collectHub(
  fetchers: HubFetchers,
  previous: HubState,
  state: State,
  now: Date,
  statuses: SourceStatus[],
): Promise<HubState> {
  const checkedAt = now.toISOString();
  const status = (id: string, name: string, homepage: string, ok: boolean, count: number, error: string | null) =>
    statuses.push({ id, name, kind: 'data', homepage, ok, count, error, checkedAt });

  // Son sürümler
  const oldReleases = new Map(previous.releases.map((r) => [r.id, r]));
  const failed: string[] = [];
  const releases = (
    await mapLimit(RELEASE_PROJECTS, 6, async (project) => {
      // Önceki yayındaki kayıt kullanılırsa sekmesi ve tanımı güncel proje listesinden alınır (sekmeler değişebilir).
      const previousRelease = (): Release | null => {
        const old = oldReleases.get(project.id);
        return old ? { ...old, name: project.name, area: project.area, subtopic: project.subtopic, desc: project.desc } : null;
      };
      try {
        return (await fetchers.release(project.id)) ?? previousRelease();
      } catch {
        failed.push(project.name);
        return previousRelease();
      }
    })
  ).filter((r): r is Release => r !== null);
  if (failed.length > 0) log.warn(`Sürüm bilgisi okunamadı (${failed.length}): ${failed.slice(0, 20).join(', ')}`);
  status('releases', 'Son sürümler (GitHub, endoflife.date)', 'https://endoflife.date', failed.length < RELEASE_PROJECTS.length, releases.length, failed.length ? `${failed.length} proje okunamadı` : null);

  // Güvenlik açığı bülteni (NVD); CVE.org bilgileri ve Türkçe metinler önceki yayından taşınır.
  const kevById = new Map(state.security.map((v) => [v.cveId, v]));
  const oldCves = new Map(previous.cves.map((c) => [c.id, normalizeCve(c)]));
  let cves: Cve[];
  try {
    cves = (await fetchers.cves()).map((cve) => carryCve(normalizeCve(cve), oldCves.get(cve.id)));
    status('nvd', 'NVD (CVE)', 'https://nvd.nist.gov', true, cves.length, null);
  } catch (error) {
    log.warn(`NVD: ${errorMessage(error)}`);
    status('nvd', 'NVD (CVE)', 'https://nvd.nist.gov', false, 0, errorMessage(error));
    cves = [...oldCves.values()].filter((c) => now.getTime() - Date.parse(c.publishedAt) < 3 * 86_400_000);
  }
  for (const cve of cves) {
    const k = kevById.get(cve.id);
    cve.kev = Boolean(k);
    cve.kevDueDate = k?.dueDate ?? null;
    cve.ransomware = k?.ransomware ?? false;
    if (k && /apply (updates|mitigations|patch)/i.test(k.actionOriginal)) cve.patch = true;
  }
  // Etkilenen ürün ve sürümler CVE.org'dan; her çalışmada en önemli okunmamış kayıtlar (KEV, büyük üreticiler,
  // hesapsız uzaktan açıklar, puan sırasıyla). Patch Tuesday gibi yoğun günlerde kalanlar sonraki çalışmalara kalır.
  if (fetchers.cveRecord) {
    const todo = cves.filter((c) => !c.enriched).sort(cvePriority).slice(0, CVE_ENRICH_PER_RUN);
    let failedRecords = 0;
    await mapLimit(todo, 6, async (cve) => {
      try {
        applyCveRecord(cve, await fetchers.cveRecord!(cve.id));
      } catch {
        failedRecords++;
      }
    });
    if (todo.length > 0) log.info(`CVE.org: ${todo.length - failedRecords}/${todo.length} kayıt okundu, ${cves.filter((c) => !c.enriched).length} sırada.`);
  }
  for (const cve of cves) cve.bulletin = cveBulletin(cve, kevById.get(cve.id)?.nameTr ?? null);

  // Trend veri setleri
  const oldDatasets = new Map(previous.datasets.map((d) => [d.id, d]));
  let datasets: Dataset[];
  try {
    datasets = (await fetchers.datasets()).map((d) => {
      const before = oldDatasets.get(d.id);
      return before && before.descriptionOriginal === d.descriptionOriginal ? { ...d, summaryTr: before.summaryTr } : d;
    });
    status('hf-datasets', 'Hugging Face (trend veri setleri)', 'https://huggingface.co/datasets', true, datasets.length, null);
  } catch (error) {
    log.warn(`Hugging Face veri setleri: ${errorMessage(error)}`);
    status('hf-datasets', 'Hugging Face (trend veri setleri)', 'https://huggingface.co/datasets', false, 0, errorMessage(error));
    datasets = previous.datasets;
  }

  // Kesintiler
  const oldIncidents = new Map(previous.incidents.map((i) => [i.id, i]));
  let incidents: Incident[];
  try {
    const result = await fetchers.incidents();
    if (result.failed.length > 0) log.warn(`Durum sayfası okunamadı: ${result.failed.join(', ')}`);
    incidents = result.items.map((i) => {
      const before = oldIncidents.get(i.id);
      return before && before.title === i.title ? { ...i, titleTr: before.titleTr } : i;
    });
    status('status-pages', 'Bulut durum sayfaları', 'https://www.githubstatus.com', true, incidents.length, result.failed.length ? result.failed.join(', ') : null);
  } catch (error) {
    log.warn(`Durum sayfaları: ${errorMessage(error)}`);
    status('status-pages', 'Bulut durum sayfaları', 'https://www.githubstatus.com', false, 0, errorMessage(error));
    incidents = previous.incidents.filter((i) => now.getTime() - Date.parse(i.startedAt) < WEEK_MS);
  }

  // Popüler oyunlar (Steam)
  const oldGames = new Map(previous.games.map((g) => [`${g.list}:${g.id}`, g]));
  let games: Game[];
  try {
    games = (await fetchers.games()).map((g) => {
      const before = oldGames.get(`${g.list}:${g.id}`);
      if (before && before.descriptionOriginal === g.descriptionOriginal && before.summaryTr) return { ...g, summaryTr: before.summaryTr };
      // Steam'in Türkçe mağaza metni varsa doğrudan kullanılır.
      return hasTurkishLetters(g.descriptionOriginal) ? { ...g, summaryTr: g.descriptionOriginal } : g;
    });
    status('steam', 'Steam (popüler oyunlar)', 'https://store.steampowered.com', true, games.length, null);
  } catch (error) {
    log.warn(`Steam: ${errorMessage(error)}`);
    status('steam', 'Steam (popüler oyunlar)', 'https://store.steampowered.com', false, 0, errorMessage(error));
    games = previous.games;
  }

  return { releases, cves, datasets, incidents, games };
}

function hasTurkishLetters(text: string): boolean {
  return /[çğıöşüÇĞİÖŞÜ]/.test(text);
}

// ---------------------------------------------------------------------------
// Haberlerin alt başlık ve reklam denetimi (toplu istekler)
// ---------------------------------------------------------------------------

export const EXTRAS_SYSTEM = `Sen TechPulse adlı Türkçe teknoloji uygulamasının editörüsün. Sana verilen kayıtların her biri için yalnızca verilen bilgiye dayanarak kısa Türkçe metin yazarsın.

Kurallar:
- Kusursuz Türkçe yaz; ç, ğ, ı, İ, ö, ş, ü harflerini mutlaka doğru kullan.
- ${PLAIN_TR_RULE}
- Ürün, şirket, model, kütüphane ve CVE adlarını çevirme. Yerleşik teknik terimlerin Türkçesini kullan; gerekirse özgün terimi parantez içinde bir kez ver.
- Verilmeyen bilgiyi uydurma, tahmin yürütme, pazarlama dili kullanma.
- Her kaydın kimliğini (id) aynen döndür; istenmeyen alanı boş metin ("") bırak.`;

export const EXTRAS_SCHEMA = {
  type: 'object',
  properties: {
    items: {
      type: 'array',
      items: {
        type: 'object',
        properties: { id: { type: 'string' }, title: { type: 'string' }, summary: { type: 'string' } },
        required: ['id', 'title', 'summary'],
      },
    },
  },
  required: ['items'],
} as const;

interface ExtrasOut {
  items: Array<{ id: string; title: string; summary: string }>;
}

interface ExtrasJob {
  name: string;
  instruction: string;
  batch: number;
  items: Array<{ id: string; input: string }>;
  apply: (id: string, title: string, summary: string) => boolean;
}

/** Kısa metnin Türkçe harflerle yazıldığından emin olur (40 harften uzun metinde en az bir Türkçe harf). */
export function looksTurkish(text: string): boolean {
  const letters = text.match(/\p{L}/gu)?.length ?? 0;
  return letters < 40 || /[çğıöşüÇĞİÖŞÜ]/.test(text);
}

function clean(text: unknown, max: number): string {
  if (typeof text !== 'string') return '';
  const value = text.replace(/\s+/g, ' ').trim();
  if (value.length <= max) return value;
  const cut = value.slice(0, max);
  const end = Math.max(cut.lastIndexOf('. '), cut.lastIndexOf('.'));
  return (end > max * 0.6 ? cut.slice(0, end + 1) : cut).trim();
}

export interface ExtrasSummary {
  requests: number;
  written: number;
  pending: number;
  note: string | null;
}

/**
 * Haberlerin alt başlık ve reklam denetimi (toplu isteklerle). Uygulama yalnızca haberleri gösterdiği için yapay zekâ
 * yalnızca haberler için çalışır; veri dosyalarındaki kayıtlara (sürümler, açıklar, modeller vb.) Türkçe metin yazılmaz.
 * İstek sınırı dolunca kalanlar sonraki çalışmaya kalır.
 */
export async function writeExtras(state: State, llm: LlmClient, options: { maxRequests?: number } = {}): Promise<ExtrasSummary> {
  const maxRequests = options.maxRequests ?? 12;
  const jobs: ExtrasJob[] = [
    // Alt başlık ve reklam denetimi: henüz denetlenmemiş haberler, alanlarının alt başlıklarından yalnızca gerçekten
    // anlattıkları konuya yerleştirilir; hiçbirine uymayan haber yalnızca "Tümü" sekmesinde görünür. Reklam ya da
    // tanıtım olduğu anlaşılan haber gizlenir.
    ...AREA_INFO.map(
      (area): ExtrasJob => ({
        name: `alt başlık (${area.label})`,
        instruction: `Her kayıt "${area.label}" alanında bir haber. title: haberin konusunun girdiği alt başlığın adını aşağıdaki listeden birebir yaz. Haberin ana konusu bir alt başlığın kapsamına giriyorsa (o sekmeyi takip eden okurun ilgisini çekecekse) o alt başlığı seç; birden çoğuna uyuyorsa en yakın olanı seç. Yalnızca haber hiçbir alt başlığın kapsamına girmiyorsa (ör. bir oyunun bölüm rehberi, bir şirketin yatırım turu, bir telefonun satış haberi) boş metin ("") yaz. summary: kayıt bir reklam ya da tanıtımsa "REKLAM", değilse "". Reklam ve tanıtım: sponsorlu içerik; indirim, fiyat listesi ve satın alma rehberi; yazarın kendi uygulamasını, aracını, oyununu, hizmetini ya da şirketini tanıttığı yazı; ajans ve yazılım firması pazarlaması; kurs, webinar ve etkinlik duyurusu; kumar. Bağımsız bir yayıncının önemli bir ürün ya da sürüm duyurusunu haber olarak aktarması reklam değildir.\nAlt başlıklar:\n${area.subtopics.map((sub) => `- ${sub.name}: ${sub.desc}`).join('\n')}`,
        batch: 30,
        items: state.news
          // Güvenlik açığı uyarılarının alt başlığı sabittir (CVE ve Exploit); sürüm artışında yeniden sorulmaz.
          .filter((n) => n.area === area.id && !isAlert(n) && !n.hidden && n.titleTr && n.subtopicVersion < SUBTOPIC_VERSION)
          .sort((a, b) => Date.parse(b.publishedAt) - Date.parse(a.publishedAt))
          .map((n) => ({ id: n.id, input: `${n.titleTr}\n${n.summaryTr ?? ''}\n(Özgün başlık: ${n.titleOriginal}; kaynak: ${n.sourceName})` })),
        apply: (id, title, summary) => {
          const n = state.news.find((x) => x.id === id);
          if (!n) return false;
          n.subtopic = title && isSubtopicOf(n.area, title) ? title : null;
          n.subtopicVersion = SUBTOPIC_VERSION;
          if (/^\s*REKLAM\b/i.test(summary)) n.hidden = true;
          return true;
        },
      }),
    ),
  ];

  let requests = 0;
  let written = 0;
  let note: string | null = null;
  outer: for (const job of jobs) {
    for (let start = 0; start < job.items.length; start += job.batch) {
      if (requests >= maxRequests) break outer;
      const batch = job.items.slice(start, start + job.batch);
      requests++;
      try {
        const user = `${job.instruction}\n\nKayıtlar:\n${batch.map((b) => `[id: ${b.id}]\n${b.input}`).join('\n\n')}`;
        const res = await llm.complete<ExtrasOut>({ system: EXTRAS_SYSTEM, user, schema: EXTRAS_SCHEMA as unknown as Record<string, unknown>, maxTokens: 6000 });
        const wanted = new Set(batch.map((b) => b.id));
        for (const out of Array.isArray(res.data?.items) ? res.data.items : []) {
          if (!out || !wanted.has(out.id)) continue;
          const title = clean(out.title, 120);
          const summary = clean(out.summary, 600);
          if (!looksTurkish(`${title} ${summary}`)) continue;
          if (job.apply(out.id, title, summary)) {
            written++;
            wanted.delete(out.id);
          }
        }
      } catch (error) {
        if (error instanceof LlmFatalError) {
          note = error.message;
          break outer;
        }
        log.warn(`Kısa Türkçe metin (${job.name}): ${errorMessage(error)}`);
      }
    }
  }
  const pending = jobs.reduce((sum, job) => sum + job.items.length, 0) - written;
  log.info(`Kısa Türkçe metinler: ${requests} istek, ${written} kayıt yazıldı, ${Math.max(0, pending)} bekliyor.`);
  return { requests, written, pending: Math.max(0, pending), note };
}

export async function writeHub(outDir: string, hub: HubState, generatedAt: string): Promise<void> {
  const dir = join(outDir, 'v1');
  await mkdir(dir, { recursive: true });
  for (const key of HUB_FILES) {
    const envelope: Envelope<unknown> = { schemaVersion: SCHEMA_VERSION, generatedAt, items: hub[key] };
    await writeFile(join(dir, `${key}.json`), JSON.stringify(envelope));
  }
}
