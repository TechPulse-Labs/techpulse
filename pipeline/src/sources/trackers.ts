import type { FeedSource } from '../types.ts';
import { cleanText, fetchJson, fetchText, httpsUrl, stableId, truncate } from '../util.ts';
import { parseFeed } from './rss.ts';

// ---------------------------------------------------------------------------
// NVD: son günlerde yayımlanan kritik, yüksek ve orta seviyeli CVE kayıtları (kullanıcı uygulamada puan eşiği seçer)
// ---------------------------------------------------------------------------

export interface Cve {
  id: string;
  publishedAt: string;
  score: number;
  severity: string;
  vector: string | null;
  cwes: string[];
  /** Etkilenen üretici ve ürün: CVE.org kaydından (yoksa NVD'deki CPE'den). */
  vendor: string | null;
  product: string | null;
  descriptionOriginal: string;
  /** Türkçe başlık, giriş ve önerilen önlemler (yalnızca haber kartı olan uyarılarda; yapay zekâ editörü yazar). */
  titleTr: string | null;
  summaryTr: string | null;
  actionsTr: string[];
  url: string;
  /** CISA'nın aktif sömürülen açıklar listesinde (KEV) de varsa true. */
  kev: boolean;
  /** KEV'deki son tarih ve fidye yazılımı kullanımı. */
  kevDueDate: string | null;
  ransomware: boolean;
  /** Kaydı numaralandıran kurum (NVD sourceIdentifier, ör. "secure@microsoft.com", "cna@vuldb.com"). */
  source: string | null;
  /** CVE.org kaydından: CNA'nın İngilizce başlığı, etkilenen sürümler, düzeltilmiş sürüm ve üretici duyurusu. */
  title: string | null;
  versions: string[];
  fixedVersion: string | null;
  advisoryUrl: string | null;
  patch: boolean;
  /** CVE.org kaydı okundu mu? (Okunmamışsa sonraki çalışmalarda sırayla okunur.) */
  enriched: boolean;
  /** Kayıttaki açıklamanın Türkçesi (yapay zekâ çevirir; 7.0+ açıklar, haberlerden artan kotayla). */
  descriptionTr?: string | null;
  /** Uygulamadaki bülten sayfasının kalıp metni (her çalışmada bilgilerden yeniden kurulur). */
  bulletin?: CveBulletin | null;
}

/** Bülten sayfası: Açık Adı, giriş paragrafı, önerilen önlemler ve teknik ayrıntılar (Türkçe). */
export interface CveBulletin {
  name: string;
  intro: string;
  actions: string[];
  attackPath: string | null;
  weakness: string | null;
}

interface NvdResponse {
  totalResults?: number;
  vulnerabilities?: Array<{ cve?: NvdCve }>;
}

interface NvdCve {
  id?: string;
  sourceIdentifier?: string;
  published?: string;
  vulnStatus?: string;
  descriptions?: Array<{ lang?: string; value?: string }>;
  metrics?: Record<string, Array<{ cvssData?: { baseScore?: number; baseSeverity?: string; vectorString?: string } }>>;
  weaknesses?: Array<{ description?: Array<{ value?: string }> }>;
  configurations?: Array<{ nodes?: Array<{ cpeMatch?: Array<{ criteria?: string }> }> }>;
  references?: Array<{ url?: string; tags?: string[] }>;
}

function nvdDate(date: Date): string {
  return date.toISOString().replace('Z', '');
}

function cpeName(part: string | undefined): string | null {
  if (!part || part === '*' || part === '-') return null;
  return part
    .replace(/\\(.)/g, '$1')
    .split('_')
    .map((w) => (w.length > 0 ? w[0]!.toUpperCase() + w.slice(1) : w))
    .join(' ');
}

export function parseNvd(data: NvdResponse, minScore: number): Cve[] {
  const out: Cve[] = [];
  for (const entry of data.vulnerabilities ?? []) {
    const cve = entry.cve;
    // Kimlik bağlantılarda ve uyarı kimliğinde kullanıldığı için biçimi denetlenir.
    if (!cve?.id || !/^CVE-\d{4}-\d{4,}$/.test(cve.id) || !cve.published) continue;
    if (cve.vulnStatus === 'Rejected') continue;
    const description = cve.descriptions?.find((d) => d.lang === 'en')?.value ?? '';
    const metric =
      cve.metrics?.['cvssMetricV31']?.[0]?.cvssData ?? cve.metrics?.['cvssMetricV40']?.[0]?.cvssData ?? cve.metrics?.['cvssMetricV30']?.[0]?.cvssData;
    const score = Number(metric?.baseScore ?? 0);
    if (!description || !Number.isFinite(score) || score < minScore) continue;
    const cpe = cve.configurations?.flatMap((c) => c.nodes ?? []).flatMap((n) => n.cpeMatch ?? [])[0]?.criteria?.split(':');
    const patchRef = (cve.references ?? []).find((r) => (r.tags ?? []).some((t) => t === 'Patch' || t === 'Vendor Advisory'));
    out.push({
      id: cve.id,
      publishedAt: new Date(`${cve.published}Z`.replace(/Z+$/, 'Z')).toISOString(),
      score,
      severity: String(metric?.baseSeverity ?? severityOf(score)),
      vector: metric?.vectorString ?? null,
      cwes: [...new Set((cve.weaknesses ?? []).flatMap((w) => (w.description ?? []).map((d) => d.value ?? '')).filter((v) => /^CWE-\d+$/.test(v)))],
      vendor: cpeName(cpe?.[3]),
      product: cpeName(cpe?.[4]),
      descriptionOriginal: truncate(cleanText(description), 900),
      titleTr: null,
      summaryTr: null,
      actionsTr: [],
      url: `https://nvd.nist.gov/vuln/detail/${cve.id}`,
      kev: false,
      kevDueDate: null,
      ransomware: false,
      source: cve.sourceIdentifier ?? null,
      title: null,
      versions: [],
      fixedVersion: null,
      advisoryUrl: httpsUrl(patchRef?.url),
      patch: Boolean(patchRef),
      enriched: false,
    });
  }
  return out;
}

/** CVSS v3 puanına göre seviye. */
export function severityOf(score: number): string {
  if (score >= 9) return 'CRITICAL';
  if (score >= 7) return 'HIGH';
  if (score >= 4) return 'MEDIUM';
  return 'LOW';
}

/** Süzgeçsiz taramada en fazla okunacak sayfa (sayfa başına 2.000 kayıt; Patch Tuesday günlerinde ~3.500 kayıt). */
export const NVD_SCAN_PAGES = 4;

/**
 * Yayımlanan bülten: CVSS 7.0 ve üstü açıklar son 3 günden (en fazla HIGH_LIMIT), 4.0-6.9 arası orta seviyeli açıklar
 * son 2 günden (en yeni MEDIUM_LIMIT). Uygulamada kullanıcı 9.0 / 7.0 / 4.0 eşiğinden birini seçer (varsayılan 7.0).
 */
export const CVE_WINDOW = { highDays: 3, mediumDays: 2, highLimit: 1500, mediumLimit: 300 } as const;

/**
 * Son 3 günde yayımlanan bütün CVE kayıtlarını NVD'den sayfa sayfa okur ve puanı burada denetler. NVD'nin
 * cvssV3Severity süzgeci yeni yayımlanan kayıtların bir kısmını döndürmüyor (ör. 8 Aralık 2026'daki CVE-2026-142748
 * .NET/IIS uzaktan kod çalıştırma açığı, CVSS 9.8); bu yüzden süzgeç kullanılmaz. NVD anahtarsız erişimde 30 saniyede
 * 5 isteğe izin verir; sayfalar arasında beklenir. İlk sayfa okunamazsa hata fırlatılır.
 */
export async function fetchCves(now = new Date(), options: { delayMs?: number } = {}): Promise<Cve[]> {
  const delayMs = options.delayMs ?? 7000;
  const start = new Date(now.getTime() - CVE_WINDOW.highDays * 86_400_000);
  const base =
    `https://services.nvd.nist.gov/rest/json/cves/2.0?noRejected` +
    `&pubStartDate=${nvdDate(start)}&pubEndDate=${nvdDate(now)}&resultsPerPage=2000`;
  const found: Cve[] = [];
  for (let page = 0; page < NVD_SCAN_PAGES; page++) {
    if (page > 0 && delayMs > 0) await new Promise((resolve) => setTimeout(resolve, delayMs));
    let data: NvdResponse;
    try {
      data = await fetchJson<NvdResponse>(`${base}&startIndex=${page * 2000}`, { retries: 2, timeoutMs: 90_000 });
    } catch (error) {
      if (page === 0) throw error;
      break; // sonraki sayfalar okunamazsa okunanlarla devam edilir
    }
    found.push(...parseNvd(data, 4));
    if ((page + 1) * 2000 >= Number(data.totalResults ?? 0)) break;
  }
  return selectCves(found, now);
}

/** Bülten penceresini ve sınırlarını uygular; puana, sonra tarihe göre sıralar. */
export function selectCves(found: Cve[], now: Date): Cve[] {
  const unique = [...new Map(found.map((c) => [c.id, c])).values()];
  const newest = (a: Cve, b: Cve) => Date.parse(b.publishedAt) - Date.parse(a.publishedAt);
  const age = (c: Cve) => now.getTime() - Date.parse(c.publishedAt);
  const high = unique.filter((c) => c.score >= 7 && age(c) < CVE_WINDOW.highDays * 86_400_000).sort(newest).slice(0, CVE_WINDOW.highLimit);
  const medium = unique
    .filter((c) => c.score < 7 && age(c) < CVE_WINDOW.mediumDays * 86_400_000)
    .sort(newest)
    .slice(0, CVE_WINDOW.mediumLimit);
  return [...high, ...medium].sort((a, b) => b.score - a.score || newest(a, b));
}

// ---------------------------------------------------------------------------
// Hugging Face: trend veri setleri
// ---------------------------------------------------------------------------

export interface Dataset {
  id: string;
  author: string;
  name: string;
  url: string;
  likes: number;
  downloads: number;
  trendingScore: number;
  /** Görev türleri (ör. text-generation). */
  tasks: string[];
  modalities: string[];
  languages: string[];
  size: string | null;
  license: string | null;
  createdAt: string | null;
  updatedAt: string | null;
  descriptionOriginal: string;
  summaryTr: string | null;
}

interface HfDataset {
  id?: string;
  author?: string;
  likes?: number;
  downloads?: number;
  trendingScore?: number;
  tags?: string[];
  createdAt?: string;
  lastModified?: string;
  description?: string;
  private?: boolean;
  disabled?: boolean;
}

function tagValues(tags: string[], prefix: string): string[] {
  return tags.filter((t) => t.startsWith(`${prefix}:`)).map((t) => t.slice(prefix.length + 1));
}

export async function fetchTrendingDatasets(limit = 30): Promise<Dataset[]> {
  const list = await fetchJson<HfDataset[]>(`https://huggingface.co/api/datasets?sort=trendingScore&direction=-1&limit=${limit}`, {
    retries: 1,
    timeoutMs: 30_000,
  });
  return (Array.isArray(list) ? list : [])
    .filter((d) => d.id && !d.private && !d.disabled)
    .map((d) => {
      const tags = d.tags ?? [];
      const [author, ...rest] = d.id!.split('/');
      return {
        id: d.id!,
        author: d.author ?? author ?? '',
        name: rest.join('/') || d.id!,
        url: `https://huggingface.co/datasets/${d.id}`,
        likes: Number(d.likes ?? 0),
        downloads: Number(d.downloads ?? 0),
        trendingScore: Number(d.trendingScore ?? 0),
        tasks: tagValues(tags, 'task_categories').slice(0, 4),
        modalities: tagValues(tags, 'modality').slice(0, 4),
        languages: tagValues(tags, 'language').slice(0, 6),
        size: tagValues(tags, 'size_categories')[0] ?? null,
        license: tagValues(tags, 'license')[0] ?? null,
        createdAt: d.createdAt ?? null,
        updatedAt: d.lastModified ?? null,
        descriptionOriginal: truncate(cleanText(d.description ?? '').replace(/See the full description on the dataset page:.*$/i, ''), 700),
        summaryTr: null,
      };
    });
}

// ---------------------------------------------------------------------------
// Bulut ve geliştirici platformlarının durum sayfaları: kesinti ve bakım kayıtları
// ---------------------------------------------------------------------------

export type IncidentStatus = 'resolved' | 'ongoing' | 'maintenance';


export interface Incident {
  id: string;
  provider: string;
  title: string;
  titleTr: string | null;
  status: IncidentStatus;
  startedAt: string;
  url: string;
}

export const STATUS_PAGES: Array<{ id: string; name: string; url: string; homepage: string }> = [
  { id: 'aws', name: 'AWS', url: 'https://status.aws.amazon.com/rss/all.rss', homepage: 'https://health.aws.amazon.com/health/status' },
  { id: 'google-cloud', name: 'Google Cloud', url: 'https://status.cloud.google.com/en/feed.atom', homepage: 'https://status.cloud.google.com/' },
  { id: 'azure', name: 'Microsoft Azure', url: 'https://azure.status.microsoft/en-us/status/feed/', homepage: 'https://azure.status.microsoft/' },
  { id: 'cloudflare', name: 'Cloudflare', url: 'https://www.cloudflarestatus.com/history.rss', homepage: 'https://www.cloudflarestatus.com/' },
  { id: 'github', name: 'GitHub', url: 'https://www.githubstatus.com/history.rss', homepage: 'https://www.githubstatus.com/' },
  { id: 'vercel', name: 'Vercel', url: 'https://www.vercel-status.com/history.rss', homepage: 'https://www.vercel-status.com/' },
  { id: 'netlify', name: 'Netlify', url: 'https://www.netlifystatus.com/history.rss', homepage: 'https://www.netlifystatus.com/' },
  { id: 'digitalocean', name: 'DigitalOcean', url: 'https://status.digitalocean.com/history.rss', homepage: 'https://status.digitalocean.com/' },
  { id: 'docker', name: 'Docker', url: 'https://www.dockerstatus.com/history.rss', homepage: 'https://www.dockerstatus.com/' },
  { id: 'npm', name: 'npm', url: 'https://status.npmjs.org/history.rss', homepage: 'https://status.npmjs.org/' },
  { id: 'atlassian-bitbucket', name: 'Bitbucket', url: 'https://bitbucket.status.atlassian.com/history.rss', homepage: 'https://bitbucket.status.atlassian.com/' },
];

/** Durum sayfası kaydının en son durumu (Statuspage'de en yeni güncelleme en üsttedir). */
export function incidentStatus(title: string, text: string): IncidentStatus {
  const head = `${title}\n${text}`.slice(0, 600);
  if (/\b(?:scheduled|maintenance|in progress)\b/i.test(title)) return /\bcompleted\b/i.test(head) ? 'resolved' : 'maintenance';
  const first = /\b(Resolved|Completed|Postmortem|Monitoring|Identified|Investigating|Update|Verifying|Scheduled|In progress)\b/i.exec(text);
  const word = (first?.[1] ?? '').toLowerCase();
  if (/^\[?resolved\]?|^resolved:/i.test(title) || word === 'resolved' || word === 'completed' || word === 'postmortem') return 'resolved';
  if (/operating normally|service is operating normally/i.test(head)) return 'resolved';
  if (word === 'scheduled' || word === 'in progress') return 'maintenance';
  return 'ongoing';
}

export async function fetchIncidents(now = new Date(), days = 7): Promise<{ items: Incident[]; failed: string[] }> {
  const items: Incident[] = [];
  const failed: string[] = [];
  await Promise.all(
    STATUS_PAGES.map(async (page) => {
      try {
        const xml = await fetchText(page.url, { retries: 1, timeoutMs: 20_000 });
        const source: FeedSource = {
          id: `status-${page.id}`,
          name: page.name,
          kind: 'official',
          url: page.url,
          homepage: page.homepage,
          defaultCategory: 'cloud',
          area: 'cloud',
          maxItems: 15,
        };
        for (const raw of parseFeed(xml, source, { now: now.getTime(), maxAgeDays: days })) {
          const title = truncate(cleanText(raw.title).replace(/^\[?(?:RESOLVED|UPDATE|UPDATED)\]?:?\s*/i, ''), 160);
          if (!title || !raw.publishedAt) continue;
          const status = incidentStatus(raw.title, `${raw.excerpt}\n${raw.content ?? ''}`);
          // Planlı bakım duyuruları (ör. Cloudflare'in veri merkezi bakımları) kesinti değildir; listeyi boğmasın.
          if (status === 'maintenance') continue;
          items.push({
            id: stableId(`${page.id}|${raw.url}|${raw.title}`),
            provider: page.name,
            title,
            titleTr: null,
            status,
            startedAt: raw.publishedAt,
            url: raw.url || page.homepage,
          });
        }
      } catch {
        failed.push(page.name);
      }
    }),
  );
  items.sort((a, b) => Date.parse(b.startedAt) - Date.parse(a.startedAt));
  return { items: items.slice(0, 60), failed };
}
