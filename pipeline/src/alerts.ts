import { finalizeContent } from './content.ts';
import { LlmFatalError, type LlmClient } from './llm.ts';
import { kevNameTr } from './translate.ts';
import type { Cve } from './sources/trackers.ts';
import type { ArticleContent, ContentSection, NewsItem, State, Term, Vulnerability } from './types.ts';
import { NEWS_WRITER_VERSION, SUBTOPIC_VERSION } from './types.ts';
import { cleanText, errorMessage, fetchJson, log, mapLimit, truncate } from './util.ts';

/**
 * Kritik güvenlik açığı uyarıları. Siber Güvenlik alanının "CVE ve Exploit" sekmesinde ve akışta haber kartı olarak
 * görünür; kartı açınca açığın künyesi, etkilenen teknoloji, yama durumu ve önerilen adımlar okunur.
 *
 * Kaynaklar:
 *  - CISA KEV (Known Exploited Vulnerabilities): saldırılarda kullanıldığı doğrulanan açıklar. Son 7 günde kataloğa
 *    eklenen her açık uyarı olur.
 *  - NVD: son 3 günde yayımlanan, CVSS 9.0 ve üstü (kritik) açıklar. Etkilenen ürün ve sürümler, başlık ve
 *    bağlantılar CVE.org'daki CVE kaydından (CNA'nın verdiği bilgiler) okunur. VulDB'nin numaralandırdığı kayıtlar
 *    (çoğu destek dışı ev tipi modemler ve öğrenci projeleri; haftada 20'ye yakın) KEV'de değilse uyarı olmaz.
 *
 * Türkçe başlık, özet, açıklama ve öneriler yapay zekâ editörüne tek toplu istekle yazdırılır; editör yoksa ya da
 * kota dolduysa uyarı kalıp metinle yayımlanır ve sonraki çalışmada yeniden denenir.
 */

export const ALERT_PREFIX = 'cve-';
export const ALERT_SUBTOPIC = 'CVE ve Exploit';
const KEV_DAYS = 7;
const NVD_DAYS = 3;
const MIN_SCORE = 9;
/** Bir çalışmada eklenecek en fazla yeni uyarı (akış bir anda dolmasın). */
const MAX_NEW_PER_RUN = 15;
/** Bir istekte yazdırılacak en fazla uyarı. */
const LLM_BATCH = 10;
const DAY_MS = 86_400_000;

/**
 * Yaygın kullanılan ürünlerin üreticileri (NVD'deki numaralandıran kurumun adresi). Bunların kritik açıkları, aynı
 * çalışmadaki daha yüksek puanlı ama az bilinen projelerin açıklarından önce gelir.
 */
const MAJOR_VENDORS =
  /microsoft|adobe|cisco|oracle|google|chrome|apple|sap\b|vmware|broadcom|fortinet|ivanti|paloalto|citrix|juniper|ibm|atlassian|f5\.com|sonicwall|apache|kernel\.org|mozilla|gitlab|redhat|samsung|siemens|hpe|dell|zoom|jetbrains|android|qualcomm|intel|nvidia|amd/i;

export function isAlert(item: Pick<NewsItem, 'id'>): boolean {
  return item.id.startsWith(ALERT_PREFIX);
}

// ---------------------------------------------------------------------------------------------
// CVE.org kaydı

export interface CveRecord {
  assigner: string | null;
  title: string | null;
  description: string | null;
  vendor: string | null;
  product: string | null;
  /** Etkilenen sürümler, okunur biçimde (ör. "12.0.0 – 12.10.0 öncesi"). */
  versions: string[];
  /** Düzeltilmiş sürüm (biliniyorsa). */
  fixedVersion: string | null;
  /** Üreticinin yama ya da güvenlik duyurusu bağlantısı. */
  advisoryUrl: string | null;
  patch: boolean;
}

interface CveOrgVersion {
  version?: string;
  status?: string;
  lessThan?: string;
  lessThanOrEqual?: string;
}

interface CveOrgJson {
  cveMetadata?: { assignerShortName?: string };
  containers?: {
    cna?: {
      title?: string;
      descriptions?: { lang?: string; value?: string }[];
      affected?: { vendor?: string; product?: string; versions?: CveOrgVersion[]; defaultStatus?: string }[];
      references?: { url?: string; tags?: string[] }[];
    };
  };
}

const UNKNOWN = /^(n\/a|unknown|-|\*)?$/i;

function known(value: string | undefined): string | null {
  const v = cleanText((value ?? '').replace(/_/g, ' '));
  return UNKNOWN.test(v) ? null : truncate(v, 80);
}

export function parseCveRecord(json: CveOrgJson): CveRecord {
  const cna = json.containers?.cna ?? {};
  const affected = (cna.affected ?? []).find((a) => known(a.product)) ?? cna.affected?.[0];
  const versions: string[] = [];
  let fixedVersion: string | null = null;
  for (const v of affected?.versions ?? []) {
    const version = known(v.version);
    if (v.status === 'unaffected') {
      if (version && !fixedVersion) fixedVersion = version;
      continue;
    }
    if (v.status !== 'affected') continue;
    if (v.lessThan) {
      fixedVersion ??= known(v.lessThan);
      versions.push(version && version !== '0' ? `${version} – ${v.lessThan} öncesi` : `${v.lessThan} öncesi`);
    } else if (v.lessThanOrEqual) {
      versions.push(version && version !== '0' ? `${version} – ${v.lessThanOrEqual}` : `${v.lessThanOrEqual} ve öncesi`);
    } else if (version) {
      versions.push(version);
    }
  }
  const refs = (cna.references ?? []).filter((r) => typeof r.url === 'string' && r.url.startsWith('https://'));
  const tagged = (tag: string) => refs.find((r) => (r.tags ?? []).includes(tag));
  const patchRef = tagged('patch') ?? tagged('vendor-advisory') ?? tagged('release-notes');
  return {
    assigner: json.cveMetadata?.assignerShortName ?? null,
    title: cna.title ? truncate(cleanText(cna.title), 200) : null,
    description: truncate(cleanText(cna.descriptions?.find((d) => (d.lang ?? '').startsWith('en'))?.value ?? ''), 900) || null,
    vendor: known(affected?.vendor),
    product: known(affected?.product),
    versions: [...new Set(versions)].slice(0, 6),
    fixedVersion,
    advisoryUrl: patchRef?.url ?? null,
    patch: Boolean(patchRef) || fixedVersion !== null,
  };
}

export async function fetchCveRecord(cveId: string): Promise<CveRecord> {
  return parseCveRecord(await fetchJson<CveOrgJson>(`https://cveawg.mitre.org/api/cve/${cveId}`, { retries: 1, timeoutMs: 20_000 }));
}

// ---------------------------------------------------------------------------------------------
// Uyarı adayları

/** Bir uyarının dayandığı bilgiler (NVD, KEV ve CVE.org kaydı birleşik). */
export interface AlertFacts {
  cveId: string;
  publishedAt: string;
  score: number | null;
  vector: string | null;
  cwes: string[];
  vendor: string;
  product: string;
  /** CNA'nın verdiği İngilizce başlık ya da KEV'deki açık adı. */
  nameOriginal: string;
  descriptionOriginal: string;
  versions: string[];
  fixedVersion: string | null;
  advisoryUrl: string | null;
  patch: boolean;
  kev: { dateAdded: string; dueDate: string | null; ransomware: boolean; action: string; nameTr: string | null } | null;
}

export interface AlertTextTr {
  title: string;
  summary: string;
  explanation: string;
  actions: string[];
}

function kevPublishedAt(dateAdded: string, now: Date): string {
  const at = Date.parse(`${dateAdded}T12:00:00.000Z`);
  return new Date(Math.min(at, now.getTime())).toISOString();
}

/**
 * Yeni uyarıların bilgilerini toplar. KEV'e yeni eklenen açıklar önce gelir; ardından en yüksek CVSS puanlı NVD
 * kayıtları. Zaten uyarısı olan (ve KEV durumu değişmemiş) açıklar atlanır.
 */
export async function collectAlertFacts(
  existing: Map<string, NewsItem>,
  cves: Cve[],
  kev: Vulnerability[],
  now: Date,
  fetchRecord: (cveId: string) => Promise<CveRecord>,
): Promise<AlertFacts[]> {
  const kevById = new Map(kev.map((v) => [v.cveId, v]));
  const cveById = new Map(cves.map((c) => [c.id, c]));
  const needs = (cveId: string) => {
    const old = existing.get(alertId(cveId));
    return !old || (kevById.has(cveId) && !old.tags.includes('KEV'));
  };
  const recentKev = kev
    .filter((v) => now.getTime() - Date.parse(`${v.dateAdded}T00:00:00Z`) < KEV_DAYS * DAY_MS)
    .filter((v) => needs(v.cveId))
    .sort((a, b) => b.dateAdded.localeCompare(a.dateAdded));
  const critical = cves
    .filter((c) => c.score >= MIN_SCORE && now.getTime() - Date.parse(c.publishedAt) < NVD_DAYS * DAY_MS && !kevById.has(c.id))
    // VulDB kayıtları CVE.org'a sorulmadan elenir (NVD'deki numaralandıran kurum).
    .filter((c) => !/vuldb/i.test(c.source ?? ''))
    .filter((c) => needs(c.id))
    .sort(
      (a, b) =>
        Number(MAJOR_VENDORS.test(b.source ?? '')) - Number(MAJOR_VENDORS.test(a.source ?? '')) ||
        Number(wormable(b.vector)) - Number(wormable(a.vector)) ||
        b.score - a.score ||
        Date.parse(b.publishedAt) - Date.parse(a.publishedAt),
    );

  const candidates = [...recentKev.map((v) => v.cveId), ...critical.map((c) => c.id)];
  const out: AlertFacts[] = [];
  const recentProducts = new Set(
    [...existing.values()]
      .filter((n) => now.getTime() - Date.parse(n.firstSeenAt) < NVD_DAYS * DAY_MS)
      .map((n) => (n.topics[2] ?? '').toLowerCase())
      .filter(Boolean),
  );
  // CVE.org kayıtları birkaç fazla okunur: VulDB kayıtları ve ürünü belirsiz olanlar elenecek.
  const records = await mapLimit(candidates.slice(0, MAX_NEW_PER_RUN * 3), 4, async (cveId) => {
    try {
      return await fetchRecord(cveId);
    } catch (error) {
      log.info(`CVE kaydı okunamadı (${cveId}): ${errorMessage(error)}`);
      return null;
    }
  });
  for (const [index, cveId] of candidates.slice(0, records.length).entries()) {
    if (out.length >= MAX_NEW_PER_RUN) break;
    const record = records[index];
    const k = kevById.get(cveId);
    const c = cveById.get(cveId);
    if (!k && (!record || record.assigner === 'VulDB')) continue;
    const vendor = record?.vendor ?? k?.vendor ?? c?.vendor ?? null;
    const product = record?.product ?? k?.product ?? c?.product ?? null;
    if (!product || !vendor) continue;
    const product3 = productName({ vendor, product }).toLowerCase();
    if (!k && recentProducts.has(product3)) continue;
    recentProducts.add(product3);
    const description = record?.description ?? c?.descriptionOriginal ?? k?.descriptionOriginal ?? '';
    if (!description) continue;
    const kevAction = k ? k.actionOriginal : '';
    out.push({
      cveId,
      publishedAt: k ? kevPublishedAt(k.dateAdded, now) : c!.publishedAt,
      score: c?.score ?? null,
      vector: c?.vector ?? null,
      cwes: c?.cwes.length ? c.cwes : (k?.cwes ?? []),
      vendor,
      product,
      nameOriginal: k?.nameOriginal || record?.title || `${vendor} ${product} vulnerability`,
      descriptionOriginal: description,
      versions: record?.versions ?? [],
      fixedVersion: record?.fixedVersion ?? null,
      advisoryUrl: record?.advisoryUrl ?? null,
      // KEV'deki "Apply mitigations per vendor instructions" üreticinin düzeltme yayımladığını gösterir.
      patch: (record?.patch ?? false) || /apply (updates|mitigations|patch)/i.test(kevAction),
      kev: k ? { dateAdded: k.dateAdded, dueDate: k.dueDate, ransomware: k.ransomware, action: kevAction, nameTr: k.nameTr } : null,
    });
  }
  return out;
}

/** Ağ üzerinden, hesap ve kullanıcı etkileşimi gerekmeden istismar edilebilir mi (AV:N/PR:N/UI:N)? */
function wormable(vector: string | null): boolean {
  return /AV:N/.test(vector ?? '') && /PR:N/.test(vector ?? '') && /UI:N/.test(vector ?? '');
}

export function alertId(cveId: string): string {
  return `${ALERT_PREFIX}${cveId.toLowerCase().replace(/^cve-/, '')}`;
}

// ---------------------------------------------------------------------------------------------
// Türkçe metin

const MONTHS = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

export function trDate(iso: string): string {
  const d = new Date(iso.length === 10 ? `${iso}T12:00:00Z` : iso);
  return `${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]} ${d.getUTCFullYear()}`;
}

/** Sık görülen zayıflık türleri (CWE). */
const CWE_TR: Record<string, string> = {
  'CWE-20': 'hatalı girdi doğrulama',
  'CWE-22': 'dizin geçişi (path traversal)',
  'CWE-77': 'komut enjeksiyonu',
  'CWE-78': 'işletim sistemi komut enjeksiyonu',
  'CWE-79': 'siteler arası betik çalıştırma (XSS)',
  'CWE-89': 'SQL enjeksiyonu',
  'CWE-94': 'kod enjeksiyonu',
  'CWE-119': 'bellek taşması',
  'CWE-120': 'arabellek taşması',
  'CWE-121': 'yığın tabanlı arabellek taşması',
  'CWE-122': 'yığın (heap) taşması',
  'CWE-269': 'hatalı yetki yönetimi',
  'CWE-276': 'hatalı varsayılan izinler',
  'CWE-284': 'hatalı erişim denetimi',
  'CWE-287': 'hatalı kimlik doğrulama',
  'CWE-288': 'kimlik doğrulamanın atlatılması',
  'CWE-306': 'kritik işlevde kimlik doğrulama eksikliği',
  'CWE-345': 'veri doğruluğunun yetersiz denetimi',
  'CWE-352': 'siteler arası istek sahteciliği (CSRF)',
  'CWE-416': 'serbest bırakılmış belleğin kullanımı (use-after-free)',
  'CWE-434': 'tehlikeli dosya türünün yüklenmesi',
  'CWE-502': 'güvenilmeyen verinin serileştirmeden çıkarılması',
  'CWE-611': 'XML dış varlık (XXE) işleme',
  'CWE-732': 'kritik kaynakta hatalı izin ataması',
  'CWE-787': 'sınırların dışına yazma',
  'CWE-798': 'koda gömülü parola ya da anahtar',
  'CWE-862': 'yetkilendirme denetimi eksikliği',
  'CWE-863': 'hatalı yetkilendirme',
  'CWE-918': 'sunucu taraflı istek sahteciliği (SSRF)',
};

function vectorParts(vector: string | null): Record<string, string> {
  const parts: Record<string, string> = {};
  for (const p of (vector ?? '').split('/')) {
    const [k, v] = p.split(':');
    if (k && v) parts[k] = v;
  }
  return parts;
}

function attackPath(vector: string | null): string | null {
  const p = vectorParts(vector);
  const where = { N: 'ağ üzerinden, uzaktan', A: 'aynı yerel ağdan', L: 'cihaza yerel erişimle', P: 'cihaza fiziksel erişimle' }[p['AV'] ?? ''];
  if (!where) return null;
  const who = { N: 'hiçbir hesap gerekmeden', L: 'düşük yetkili bir hesapla', H: 'yönetici yetkisiyle' }[p['PR'] ?? ''];
  const user = { N: 'kullanıcının bir şey yapmasına gerek kalmadan', R: 'kullanıcının bir bağlantıya tıklaması ya da dosya açması gibi bir işlemle', P: 'kullanıcının bir işlem yapmasıyla', A: 'kullanıcının etkin bir işlem yapmasıyla' }[p['UI'] ?? ''];
  return [where, who, user].filter(Boolean).join(', ');
}

function severityTr(score: number | null): string {
  if (score === null) return '';
  if (score >= 9) return 'Kritik';
  if (score >= 7) return 'Yüksek';
  if (score >= 4) return 'Orta';
  return 'Düşük';
}

const TERMS: Record<string, Term> = {
  cvss: {
    tag: 'SİBER GÜVENLİK',
    title: 'CVSS (Common Vulnerability Scoring System)',
    desc: 'Bir güvenlik açığının ne kadar tehlikeli olduğunu 0-10 arasında puanlayan ortak ölçüt. Saldırının uzaktan yapılıp yapılamadığı, hesap gerekip gerekmediği ve verilecek zarar hesaba katılır; 9.0 ve üstü "kritik" sayılır.',
    example: 'Güvenlik ekipleri yama sırasını belirlerken önce yüksek CVSS puanlı açıklara bakar.',
  },
  kev: {
    tag: 'SİBER GÜVENLİK',
    title: 'CISA KEV (Bilinen İstismar Edilen Açıklar)',
    desc: 'ABD Siber Güvenlik ve Altyapı Güvenliği Ajansı CISA’nın, saldırılarda gerçekten kullanıldığı doğrulanan güvenlik açıkları kataloğu. ABD kamu kurumları bu listedeki açıkları verilen süre içinde kapatmak zorundadır.',
    example: 'Bir açığın KEV’e girmesi, yamanın ertelenmemesi gerektiği anlamına gelir.',
    tr: 'bilinen istismar edilen açıklar',
  },
};

/** "Microsoft" + "Microsoft Exchange Server" → "Microsoft Exchange Server"; "SAP SE" + "SAP HANA" → "SAP HANA". */
export function productName(f: Pick<AlertFacts, 'vendor' | 'product'>): string {
  const first = (s: string) => s.split(/\s+/)[0]!.toLowerCase();
  return first(f.product) === first(f.vendor) ? f.product : `${f.vendor} ${f.product}`;
}

/** CISA adlarındaki tekrarı atar ("Acronis Acronis Backup" → "Acronis Backup"). */
function dedupeWords(text: string): string {
  return text.replace(/(?<![\p{L}\p{N}])(\p{L}[\p{L}\p{N}.-]*) \1(?![\p{L}\p{N}])/gu, '$1');
}

/** Yapay zekâ editörü olmadan kullanılan kalıp metin. */
export function templateText(f: AlertFacts): AlertTextTr {
  const name = productName(f);
  const kevNameRaw = f.kev ? (f.kev.nameTr ?? kevNameTr(f.nameOriginal)) : null;
  const kevName = kevNameRaw ? dedupeWords(kevNameRaw) : null;
  const cwe = f.cwes.map((c) => CWE_TR[c]).find(Boolean);
  const kind = kevName ?? (cwe ? `${name} ürününde ${cwe} açığı` : `${name} ürününde kritik güvenlik açığı`);
  const title = f.kev ? `Aktif olarak istismar edilen açık: ${kevName ?? name} (${f.cveId})` : `Kritik açık: ${name} (${f.cveId})`;
  const score = f.score !== null ? `, CVSS ${f.score.toFixed(1)} puanlı` : '';
  const summary = f.kev
    ? `${f.cveId} kimlikli açığın saldırılarda kullanıldığı doğrulandı; CISA açığı istismar edilen açıklar kataloğuna ekledi.`
    : `${name} ürününde ${f.cveId} kimlikli${score} ${severityTr(f.score).toLowerCase() || 'ciddi'} bir güvenlik açığı yayımlandı.`;
  return { title: truncate(title, 120), summary, explanation: `${kind}.`, actions: [] };
}

function defaultActions(f: AlertFacts): string[] {
  const p = vectorParts(f.vector);
  const out: string[] = [];
  if (f.fixedVersion) out.push(`${productName(f)} ürününü ${f.fixedVersion} ya da daha yeni bir sürüme güncelleyin.`);
  else if (f.patch) out.push('Üreticinin yayımladığı yamayı ya da güncellemeyi en kısa sürede uygulayın.');
  else out.push('Üreticinin güvenlik duyurularını takip edin; yama çıkana kadar ürünü kullanımdan kaldırmayı ya da erişimini kısıtlamayı değerlendirin.');
  if (p['AV'] === 'N') out.push('Ürünün yönetim arayüzünü ve servislerini internete açık tutmayın; erişimi güvenlik duvarı ya da VPN ile sınırlandırın.');
  if (p['PR'] === 'N') out.push('Açık hesap gerektirmediği için kayıtları (log) olağan dışı isteklere karşı izleyin ve sistemde yetkisiz değişiklik olup olmadığını kontrol edin.');
  if (f.kev) out.push('Açık saldırılarda kullanıldığı için sistemlerinizde ihlal belirtisi olup olmadığını araştırın.');
  return out;
}

function paragraphsOf(lines: (string | null | false)[]): string[] {
  return lines.filter((l): l is string => typeof l === 'string' && l.trim().length > 0);
}

/** Uyarı kartının metnini (Temel anlatım) kurar. */
export function alertContent(f: AlertFacts, text: AlertTextTr): ArticleContent {
  const name = productName(f);
  const path = attackPath(f.vector);
  const cwe = f.cwes.map((c) => (CWE_TR[c] ? `${c} (${CWE_TR[c]})` : c)).join(', ');
  const score = f.score !== null ? `[[cvss|CVSS]] puanı: ${f.score.toFixed(1)} / 10 (${severityTr(f.score)}).` : null;

  const sections: ContentSection[] = [];
  sections.push({
    heading: 'Açığın künyesi',
    paragraphs: paragraphsOf([
      `CVE kimliği: ${f.cveId}. Yayın tarihi: ${trDate(f.publishedAt)}.`,
      score,
      path ? `Saldırı yolu: ${path}.` : null,
      cwe ? `Zayıflık türü: ${cwe}.` : null,
      f.kev
        ? `Durum: saldırılarda aktif olarak istismar ediliyor. [[kev|CISA KEV]] kataloğuna ${trDate(f.kev.dateAdded)} tarihinde eklendi${f.kev.ransomware ? '; fidye yazılımı saldırılarında kullanıldığı biliniyor' : ''}.`
        : null,
    ]),
  });
  sections.push({
    heading: 'Etkilenen teknoloji',
    paragraphs: paragraphsOf([
      `Üretici: ${f.vendor}. Ürün: ${f.product}.`,
      f.versions.length > 0 ? `Etkilenen sürümler: ${f.versions.join('; ')}.` : 'Etkilenen sürümler kayıtta belirtilmemiş; üreticinin duyurusuna bakın.',
    ]),
  });
  const host = f.advisoryUrl ? new URL(f.advisoryUrl).hostname.replace(/^www\./, '') : null;
  sections.push({
    heading: 'Yama durumu',
    paragraphs: paragraphsOf([
      f.fixedVersion
        ? `Yama yayımlandı: açık ${f.fixedVersion} sürümünde kapatıldı.`
        : f.patch
          ? 'Yama yayımlandı: üretici düzeltmeyi ya da güvenlik duyurusunu paylaştı.'
          : 'Henüz resmî bir yama duyurusu yok.',
      host ? `Üreticinin duyurusu: ${host} (bağlantı NVD sayfasında).` : null,
      f.kev?.dueDate ? `CISA, ABD kamu kurumlarının açığı ${trDate(f.kev.dueDate)} tarihine kadar kapatmasını istiyor.` : null,
    ]),
  });
  const actions = text.actions.length > 0 ? text.actions : defaultActions(f);
  sections.push({ heading: 'Önerilen adımlar', paragraphs: actions.map((a, i) => `${i + 1}. ${a}`) });
  if (!text.actions.length && f.descriptionOriginal) {
    // Türkçe açıklama yazılamadıysa kaydın özgün açıklaması gösterilir (sonraki çalışmada Türkçesi yazılır).
    sections.push({ heading: 'Özgün açıklama (İngilizce)', paragraphs: [f.descriptionOriginal] });
  }

  const background = f.kev
    ? 'CISA’nın Bilinen İstismar Edilen Açıklar kataloğu yalnızca saldırılarda gerçekten kullanıldığı doğrulanan açıkları listeler. Bu listeye giren açıklar, puanı ne olursa olsun önce kapatılmalıdır.'
    : `Bu uyarı NIST’in Ulusal Güvenlik Açığı Veritabanı (NVD) kaydına ve ${name} için CVE kaydındaki bilgilere dayanıyor. CVSS puanı 9.0 ve üstü olan açıklar kritik sayılır: çoğu zaman uzaktan ve az çabayla istismar edilebilirler.`;

  return finalizeContent({
    basis: 'excerpt',
    simple: { overview: [text.summary, text.explanation].filter(Boolean).join(' '), sections },
    technical: null,
    background,
    terms: { ...TERMS },
  });
}

/** Uyarıyı haber kaydı olarak kurar. Önceki kayıt varsa ilk görülme zamanı korunur. */
export function alertItem(f: AlertFacts, text: AlertTextTr, ai: boolean, now: Date, previous?: NewsItem): NewsItem {
  const content = alertContent(f, text);
  const tags = ['CVE', ...(f.score !== null ? [`CVSS ${f.score.toFixed(1)}`] : []), ...(f.kev ? ['KEV'] : []), ...(ai ? [] : ['kalıp'])];
  return {
    id: alertId(f.cveId),
    url: `https://nvd.nist.gov/vuln/detail/${f.cveId}`,
    sourceId: f.kev ? 'cisa-kev' : 'nvd',
    sourceName: f.kev ? 'CISA KEV' : 'NVD',
    sourceKind: 'official',
    publishedAt: f.publishedAt,
    firstSeenAt: previous?.firstSeenAt ?? now.toISOString(),
    titleOriginal: `${f.cveId}: ${f.nameOriginal}`,
    excerptOriginal: truncate(f.descriptionOriginal, 600),
    titleTr: text.title,
    summaryTr: text.summary,
    category: 'security',
    area: 'security',
    subtopic: ALERT_SUBTOPIC,
    subtopicVersion: SUBTOPIC_VERSION,
    format: 'news',
    tags,
    translated: true,
    points: null,
    comments: null,
    discussionUrl: null,
    imageUrl: null,
    article: null,
    story: null,
    content,
    topics: ['Güvenlik açıkları', f.kev ? 'Aktif istismar' : 'Kritik açık', productName(f)].map((t) => truncate(t, 40)),
    importance: f.kev ? 4 : 3,
    readingMinutes: 1,
    writer: ai ? 'ai' : null,
    writerVersion: NEWS_WRITER_VERSION,
    hidden: false,
  };
}

// ---------------------------------------------------------------------------------------------
// Yapay zekâ editörü (toplu istek)

export const ALERT_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: {
    items: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        properties: {
          id: { type: 'string' },
          title: { type: 'string' },
          summary: { type: 'string' },
          explanation: { type: 'string' },
          actions: { type: 'array', items: { type: 'string' } },
        },
        required: ['id', 'title', 'summary', 'explanation', 'actions'],
      },
    },
  },
  required: ['items'],
};

export const ALERT_SYSTEM = `Sen TechPulse'un siber güvenlik editörüsün. Sana yeni yayımlanmış güvenlik açıklarının (CVE) kayıtları verilir. Her kayıt için Türkçe, sade ve doğru bir uyarı metni yaz. Yalnızca kayıtta yazanları kullan; sürüm, tarih, etki ya da yama bilgisi uydurma.
- id: kaydın kimliğini aynen yaz.
- title: en fazla 90 karakter; etkilenen ürünün adıyla ve açığın türüyle başlasın (ör. "Microsoft Exchange Server'da uzaktan kod çalıştırma açığı"). CVE numarasını ve puanı yazma.
- summary: en fazla 2 cümle; açık neyi etkiliyor ve saldırgan ne yapabiliyor. Kayıtta "KEV" varsa saldırılarda aktif olarak kullanıldığını belirt.
- explanation: 2-3 cümle; açığın nasıl çalıştığını konuya yabancı bir okurun anlayacağı dille anlat.
- actions: 2-4 madde; sistem yöneticisinin hemen yapması gereken somut adımlar (güncelleme, yapılandırma, erişim kısıtlama, izleme). Düzeltilmiş sürüm verildiyse ilk madde o sürüme güncellemek olsun. Madde işareti ya da numara koyma.
Yerleşmiş Türkçe terimleri kullan: vulnerability → güvenlik açığı, exploit → istismar, remote code execution → uzaktan kod çalıştırma, privilege escalation → yetki yükseltme, authentication bypass → kimlik doğrulamanın atlatılması. Türkçe karakterleri (ç, ğ, ı, İ, ö, ş, ü) doğru kullan.`;

function alertPrompt(facts: AlertFacts[]): string {
  return facts
    .map((f) =>
      [
        `### ${f.cveId}`,
        `Ürün: ${f.vendor} ${f.product}`,
        f.versions.length ? `Etkilenen sürümler: ${f.versions.join('; ')}` : '',
        f.fixedVersion ? `Düzeltilmiş sürüm: ${f.fixedVersion}` : '',
        f.score !== null ? `CVSS: ${f.score} ${f.vector ?? ''}` : '',
        f.cwes.length ? `CWE: ${f.cwes.join(', ')}` : '',
        `Başlık: ${f.nameOriginal}`,
        `Açıklama: ${f.descriptionOriginal}`,
        f.kev ? `KEV: saldırılarda aktif olarak istismar ediliyor. CISA'nın istediği: ${f.kev.action}` : '',
        `Yama: ${f.patch ? 'üretici düzeltme ya da duyuru yayımladı' : 'yama bilgisi yok'}`,
      ]
        .filter(Boolean)
        .join('\n'),
    )
    .join('\n\n');
}

function cleanLine(text: unknown, max: number): string {
  return truncate(cleanText(String(text ?? '')).replace(/^[-*•\d.)\s]+/, ''), max);
}

/** Uyarıların Türkçe metnini toplu isteklerle yazdırır. Ölümcül hatada (kota) kalanlar kalıp metinle kalır. */
export async function writeAlertTexts(facts: AlertFacts[], llm: LlmClient): Promise<Map<string, AlertTextTr>> {
  const out = new Map<string, AlertTextTr>();
  for (let i = 0; i < facts.length; i += LLM_BATCH) {
    const batch = facts.slice(i, i + LLM_BATCH);
    try {
      const res = await llm.complete<{ items?: Partial<AlertTextTr & { id: string }>[] }>({
        system: ALERT_SYSTEM,
        user: alertPrompt(batch),
        schema: ALERT_SCHEMA,
        maxTokens: 1200 * batch.length,
      });
      for (const item of res.data.items ?? []) {
        const id = String(item.id ?? '').trim().toUpperCase();
        if (!batch.some((f) => f.cveId === id)) continue;
        const text: AlertTextTr = {
          title: cleanLine(item.title, 110),
          summary: cleanLine(item.summary, 320),
          explanation: cleanLine(item.explanation, 700),
          actions: (Array.isArray(item.actions) ? item.actions : []).map((a) => cleanLine(a, 300)).filter(Boolean).slice(0, 4),
        };
        if (text.title && text.summary && text.actions.length > 0 && /[çğıöşüİ]/i.test(text.summary + text.title)) out.set(id, text);
      }
    } catch (error) {
      log.warn(`Güvenlik uyarıları yazılamadı: ${error instanceof LlmFatalError ? error.message : errorMessage(error)}`);
      break;
    }
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// Veri hattı adımı

export interface AlertOptions {
  cves: Cve[];
  kev: Vulnerability[];
  now: Date;
  llm: LlmClient | null;
  fetchRecord: (cveId: string) => Promise<CveRecord>;
}

/**
 * Yeni uyarıları haberlere ekler, KEV'e giren açıkların uyarısını yeniler ve kalıp metinle yayımlanmış uyarıları
 * (bilgileri yeniden okunarak) yapay zekâya yazdırır. Döndürdüğü sayı: eklenen ya da yenilenen uyarı.
 */
export async function addSecurityAlerts(state: State, options: AlertOptions): Promise<number> {
  const { now, llm } = options;
  const existing = new Map(state.news.filter(isAlert).map((n) => [n.id, n]));
  const facts = await collectAlertFacts(existing, options.cves, options.kev, now, options.fetchRecord);
  // Kalıp metinle yayımlanmış uyarılar: Türkçe metni yazılsın diye bilgileri yeniden toplanır (en fazla 5).
  const retry: AlertFacts[] = [];
  if (llm) {
    const stale = [...existing.values()].filter((n) => n.tags.includes('kalıp') && !facts.some((f) => alertId(f.cveId) === n.id)).slice(0, 5);
    const cveIds = stale.map((n) => n.titleOriginal.split(':')[0]!);
    const again = await collectAlertFacts(new Map(), options.cves.filter((c) => cveIds.includes(c.id)), options.kev.filter((v) => cveIds.includes(v.cveId)), now, options.fetchRecord);
    retry.push(...again);
  }
  const all = [...facts, ...retry];
  if (all.length === 0) return 0;
  const texts = llm ? await writeAlertTexts(all, llm) : new Map<string, AlertTextTr>();
  let changed = 0;
  for (const f of all) {
    const text = texts.get(f.cveId);
    const previous = existing.get(alertId(f.cveId));
    if (!text && previous && !facts.includes(f)) continue; // yeniden deneme başarısız: kayıt olduğu gibi kalır
    const item = alertItem(f, text ?? templateText(f), Boolean(text), now, previous);
    state.news = [...state.news.filter((n) => n.id !== item.id), item];
    changed++;
  }
  log.info(`Güvenlik uyarıları: ${facts.length} yeni ya da güncellenen, ${texts.size} Türkçe metin yazıldı.`);
  return changed;
}
