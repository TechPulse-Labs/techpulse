import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { AREA_INFO, areaOfSubtopic } from './areas.ts';
import { LlmFatalError, type LlmClient } from './llm.ts';
import { RELEASE_PROJECTS, fetchLatestRelease, type Release } from './sources/releases.ts';
import { fetchPopularGames, type Game } from './sources/games.ts';
import { fetchCves, fetchIncidents, fetchTrendingDatasets, type Cve, type Dataset, type Incident } from './sources/trackers.ts';
import { MODEL_SUMMARY_VERSION, SCHEMA_VERSION, SUBTOPIC_VERSION, type Envelope, type SourceStatus, type State } from './types.ts';
import { errorMessage, fetchJson, log, mapLimit } from './util.ts';

/**
 * Alan sayfalarındaki veri sekmeleri: son sürümler (GitHub/endoflife.date), yeni kritik CVE'ler (NVD), trend veri
 * setleri (Hugging Face) ve bulut platformlarının kesinti kayıtları (durum sayfaları). Önceki yayındaki Türkçe
 * metinler korunur; yeni kayıtların Türkçe özetini yapay zekâ editörü toplu isteklerle yazar.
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
    datasets: () => fetchTrendingDatasets(),
    incidents: () => fetchIncidents(now),
    games: () => fetchPopularGames(),
  };
}

export const emptyHub = (): HubState => ({ releases: [], cves: [], datasets: [], incidents: [], games: [] });

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/** Önceki yayının veri sekmeleri (biçimi bozuk kayıtlar atlanır). */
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
      } catch {
        // İlk çalışmada dosya yoktur.
      }
    }),
  );
  return hub;
}

const WEEK_MS = 7 * 86_400_000;

/** Veri sekmelerini toplar. Bir kaynak okunamazsa önceki yayındaki kayıtlar korunur. */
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
      try {
        return (await fetchers.release(project.id)) ?? oldReleases.get(project.id) ?? null;
      } catch {
        failed.push(project.name);
        return oldReleases.get(project.id) ?? null;
      }
    })
  ).filter((r): r is Release => r !== null);
  if (failed.length > 0) log.warn(`Sürüm bilgisi okunamadı (${failed.length}): ${failed.slice(0, 20).join(', ')}`);
  status('releases', 'Son sürümler (GitHub, endoflife.date)', 'https://endoflife.date', failed.length < RELEASE_PROJECTS.length, releases.length, failed.length ? `${failed.length} proje okunamadı` : null);

  // Kritik CVE'ler (NVD)
  const kevIds = new Set(state.security.map((v) => v.cveId));
  const oldCves = new Map(previous.cves.map((c) => [c.id, c]));
  let cves: Cve[];
  try {
    cves = (await fetchers.cves()).map((cve) => {
      const before = oldCves.get(cve.id);
      return before && before.descriptionOriginal === cve.descriptionOriginal
        ? { ...cve, titleTr: before.titleTr ?? null, summaryTr: before.summaryTr }
        : cve;
    });
    status('nvd', 'NVD (CVE)', 'https://nvd.nist.gov', true, cves.length, null);
  } catch (error) {
    log.warn(`NVD: ${errorMessage(error)}`);
    status('nvd', 'NVD (CVE)', 'https://nvd.nist.gov', false, 0, errorMessage(error));
    cves = previous.cves.filter((c) => now.getTime() - Date.parse(c.publishedAt) < WEEK_MS);
  }
  for (const cve of cves) cve.kev = kevIds.has(cve.id);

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
// Türkçe kısa metinler (toplu istekler)
// ---------------------------------------------------------------------------

export const EXTRAS_SYSTEM = `Sen TechPulse adlı Türkçe teknoloji uygulamasının editörüsün. Sana verilen kayıtların her biri için yalnızca verilen bilgiye dayanarak kısa Türkçe metin yazarsın.

Kurallar:
- Kusursuz Türkçe yaz; ç, ğ, ı, İ, ö, ş, ü harflerini mutlaka doğru kullan.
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
 * Yeni kayıtların Türkçe başlık ve özetlerini toplu isteklerle yazar. Öncelik güvenlik kayıtlarındadır; istek sınırı
 * dolunca kalanlar sonraki çalışmaya kalır.
 */
export async function writeExtras(state: State, hub: HubState, llm: LlmClient, options: { maxRequests?: number; now?: Date } = {}): Promise<ExtrasSummary> {
  const maxRequests = options.maxRequests ?? 12;
  const now = options.now ?? new Date();
  const jobs: ExtrasJob[] = [
    {
      name: 'CISA KEV',
      instruction:
        'Her kayıt CISA\'nın aktif olarak sömürüldüğünü doğruladığı bir güvenlik açığı. title: açığın kısa Türkçe adı (en fazla 90 karakter; ürün adı ve açık türü, ör. "Rejetto HFS\'de zayıf rastgele sayı üretimi açığı"). summary: 2 cümle; açığın ne olduğu ve saldırgana ne yaptırdığı.',
      batch: 10,
      items: state.security
        .filter((v) => !v.translated || !v.nameTr || !v.descriptionTr)
        .map((v) => ({ id: v.id, input: `${v.cveId} — ${v.vendor} ${v.product}\nAd: ${v.nameOriginal}\nAçıklama: ${v.descriptionOriginal}` })),
      apply: (id, title, summary) => {
        const v = state.security.find((x) => x.id === id);
        if (!v || !title || !summary) return false;
        v.nameTr = title;
        v.descriptionTr = summary;
        v.translated = true;
        v.writer = 'ai';
        return true;
      },
    },
    // Alt başlık denetimi: henüz denetlenmemiş haberler, alanlarının alt başlıklarından yalnızca gerçekten
    // anlattıkları konuya yerleştirilir; hiçbirine uymayan haber yalnızca "Tümü" sekmesinde görünür.
    ...AREA_INFO.map(
      (area): ExtrasJob => ({
        name: `alt başlık (${area.label})`,
        instruction: `Her kayıt "${area.label}" alanında bir haber. title: haberin ASIL konusu olan alt başlığın adını aşağıdaki listeden birebir yaz. Haber bu alt başlıklardan hiçbirinin konusunu doğrudan anlatmıyorsa (yalnızca dolaylı ilgiliyse) boş metin ("") yaz; zorlama yapma. summary: "".\nAlt başlıklar:\n${area.subtopics.map((sub) => `- ${sub.name}: ${sub.desc}`).join('\n')}`,
        batch: 30,
        items: state.news
          .filter((n) => n.area === area.id && !n.hidden && n.titleTr && n.subtopicVersion < SUBTOPIC_VERSION)
          .sort((a, b) => Date.parse(b.publishedAt) - Date.parse(a.publishedAt))
          .map((n) => ({ id: n.id, input: `${n.titleTr}\n${n.summaryTr ?? ''}\n(Özgün başlık: ${n.titleOriginal})` })),
        apply: (id, title) => {
          const n = state.news.find((x) => x.id === id);
          if (!n) return false;
          n.subtopic = title && areaOfSubtopic(title) === n.area ? title : null;
          n.subtopicVersion = SUBTOPIC_VERSION;
          return true;
        },
      }),
    ),
    {
      name: 'CVE',
      instruction:
        'Her kayıt NVD\'de yeni yayımlanmış bir güvenlik açığı (CVSS puanı verildi). title: "Ürün: açık türü" biçiminde kısa Türkçe başlık (en fazla 80 karakter, ör. "Synology MailPlus Server: yetkisiz dosya okuma ve yazma"). summary: 1-2 cümle; etkilenen ürün ve sürümler, açığın türü ve saldırgana etkisi.',
      batch: 15,
      items: hub.cves
        .filter((c) => !c.summaryTr)
        .sort((a, b) => b.score - a.score)
        .map((c) => ({ id: c.id, input: `${c.id} (CVSS ${c.score})\n${c.descriptionOriginal}` })),
      apply: (id, title, summary) => {
        const c = hub.cves.find((x) => x.id === id);
        if (!c || !summary) return false;
        c.titleTr = title || null;
        c.summaryTr = summary;
        return true;
      },
    },
    {
      name: 'model',
      instruction:
        'Her kayıt Hugging Face\'te öne çıkan bir yapay zekâ modeli. title: "". summary: 2 cümle; modelin ne yaptığı ve kartta belirtilen öne çıkan özelliği (boyut, bağlam penceresi, lisans, kullanım alanı gibi).',
      batch: 8,
      items: state.models
        .filter((m) => !m.summaryTr)
        .map((m) => ({
          id: m.id,
          input: `${m.id} — görev: ${m.task}${m.parameters ? `, ${(m.parameters / 1e9).toFixed(1)} milyar parametre` : ''}${m.license ? `, lisans: ${m.license}` : ''}\n${m.cardExcerpt || '(model kartı metni yok)'}`,
        })),
      apply: (id, _title, summary) => {
        const m = state.models.find((x) => x.id === id);
        if (!m || !summary) return false;
        m.summaryTr = summary;
        m.summaryVersion = MODEL_SUMMARY_VERSION;
        m.translated = true;
        m.writer = 'ai';
        return true;
      },
    },
    {
      name: 'makale',
      instruction:
        'Her kayıt yeni bir yapay zekâ araştırma makalesi. title: makale başlığının akıcı Türkçe karşılığı (özel adlar korunur). summary: 2-3 cümle; çözülen problem, önerilen yöntem ve ana sonuç.',
      batch: 6,
      items: state.papers
        .filter((p) => !p.titleTr && now.getTime() - Date.parse(p.publishedAt) < 5 * 86_400_000)
        .sort((a, b) => b.upvotes - a.upvotes)
        .slice(0, 36)
        .map((p) => ({ id: p.id, input: `Başlık: ${p.titleOriginal}\nÖzet: ${p.abstractOriginal.slice(0, 1400)}` })),
      apply: (id, title, summary) => {
        const p = state.papers.find((x) => x.id === id);
        if (!p || !title || !summary) return false;
        p.titleTr = title;
        p.summaryTr = summary;
        p.translated = true;
        return true;
      },
    },
    {
      name: 'veri seti',
      instruction: 'Her kayıt Hugging Face\'te öne çıkan bir veri seti. title: "". summary: 1-2 cümle; veri setinin içeriği ve ne için kullanılacağı.',
      batch: 12,
      items: hub.datasets
        .filter((d) => !d.summaryTr)
        .map((d) => ({
          id: d.id,
          input: `${d.id}${d.tasks.length ? ` — görevler: ${d.tasks.join(', ')}` : ''}${d.size ? `, boyut: ${d.size}` : ''}\n${d.descriptionOriginal || '(açıklama yok)'}`,
        })),
      apply: (id, _title, summary) => {
        const d = hub.datasets.find((x) => x.id === id);
        if (!d || !summary) return false;
        d.summaryTr = summary;
        return true;
      },
    },
    {
      name: 'oyun',
      instruction: 'Her kayıt Steam\'de popüler bir oyun; açıklama mağaza metnidir. title: "". summary: 1-2 cümle; oyunun türü ve oyuncuya ne vaat ettiği (pazarlama dili ve abartı olmadan).',
      batch: 10,
      items: hub.games
        .filter((g) => !g.summaryTr && g.descriptionOriginal)
        .map((g) => ({ id: `${g.list}:${g.id}`, input: `${g.name}${g.genres.length ? ` — tür: ${g.genres.join(', ')}` : ''}\n${g.descriptionOriginal}` })),
      apply: (id, _title, summary) => {
        const g = hub.games.find((x) => `${x.list}:${x.id}` === id);
        if (!g || !summary) return false;
        g.summaryTr = summary;
        return true;
      },
    },
    {
      name: 'kesinti',
      instruction: 'Her kayıt bir bulut platformunun durum sayfasındaki kesinti başlığı. title: başlığın kısa ve doğal Türkçe karşılığı (servis adları korunur). summary: "".',
      batch: 25,
      items: hub.incidents.filter((i) => !i.titleTr).map((i) => ({ id: i.id, input: `${i.provider}: ${i.title}` })),
      apply: (id, title) => {
        const i = hub.incidents.find((x) => x.id === id);
        if (!i || !title) return false;
        i.titleTr = title;
        return true;
      },
    },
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
