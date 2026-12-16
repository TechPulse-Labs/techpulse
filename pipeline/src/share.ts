import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { NewsItem } from './types.ts';
import { SCHEMA_VERSION } from './types.ts';
import { areaLabel, knownArea } from './areas.ts';
import { isOwnImage } from './images.ts';
import { isPromo } from './promo.ts';
import { repairContent } from './content.ts';
import { fetchJson, log, mapLimit, previousReadFailed } from './util.ts';

/**
 * Paylaşılan haberler. Uygulamadaki "Paylaş" bağlantısı `<site>/h/<kimlik>` sayfasını açar: sayfada haberin başlığı,
 * görseli ve Türkçe özeti, "Uygulamada aç" ve "Uygulamayı indir" düğmeleri vardır (WhatsApp ve Telegram önizlemesi
 * için Open Graph etiketleri de). Haberler akıştan düştükten sonra da açılabilsin diye okunabilir haberler 30 gün
 * boyunca günlük arşiv dosyalarında (v1/archive/<gün>.json) tutulur; uygulama da eski bir bağlantıyı buradan açar.
 * Akıştan düşmüş haberlerin kart bilgileri (metinleri olmadan) ayrıca v1/archive/cards.json'da yayımlanır: uygulama
 * bir alan sayfası açılınca ya da "1 ay" filtresi seçilince bu küçük dosyayı indirir, haber açılınca metnini o günün
 * arşiv dosyasından okur. Böylece ana akış (news.json) bir haftalık kalır, telefon yalnızca baktığı şeyi indirir.
 */
export const ARCHIVE_DAYS = 30;
export const APP_PACKAGE = 'com.techpulse.techpulse';

export interface ArchiveIndex {
  schemaVersion: number;
  generatedAt: string;
  /** Haber kimliği → arşiv günü (YYYY-MM-DD). */
  ids: Record<string, string>;
}

export interface ShareOptions {
  /** Yayının kök adresi, ör. https://kullanici.github.io/techpulse */
  siteUrl: string;
  /** Android kurulum dosyasının adresi. */
  apkUrl: string;
}

export function readable(item: NewsItem): boolean {
  return !item.hidden && item.area !== null && item.content !== null;
}

function day(iso: string): string {
  return iso.slice(0, 10);
}

/** Önceki yayının arşivi (kimlik → haber). */
export async function loadArchive(options: { previousBaseUrl?: string; previousDir?: string }, now: Date): Promise<Map<string, NewsItem>> {
  const items = new Map<string, NewsItem>();
  const read = async <T>(path: string): Promise<T | null> => {
    try {
      if (options.previousDir) return JSON.parse(await readFile(join(options.previousDir, path), 'utf8')) as T;
      if (options.previousBaseUrl) {
        return await fetchJson<T>(`${options.previousBaseUrl.replace(/\/+$/, '')}/${path}?t=${Date.now()}`, { retries: 1, timeoutMs: 30_000 });
      }
    } catch (error) {
      previousReadFailed(path, error);
    }
    return null;
  };
  const index = await read<ArchiveIndex>('v1/archive/index.json');
  if (!index || index.schemaVersion !== SCHEMA_VERSION || typeof index.ids !== 'object') return items;
  const minDay = day(new Date(now.getTime() - ARCHIVE_DAYS * 86_400_000).toISOString());
  const days = [...new Set(Object.values(index.ids))].filter((d) => /^\d{4}-\d{2}-\d{2}$/.test(d) && d >= minDay);
  await mapLimit(days, 4, async (d) => {
    const shard = await read<{ schemaVersion: number; items: NewsItem[] }>(`v1/archive/${d}.json`);
    for (const item of shard?.items ?? []) if (item && typeof item.id === 'string') items.set(item.id, item);
  });
  log.info(`Arşiv: ${items.size} haber (${days.length} gün).`);
  return items;
}

/**
 * Arşivi günceller: okunabilir haberler eklenir ya da yenilenir; akışta hâlâ duran ama artık okunamayan (gizlenen,
 * alanı kalkan) haberler çıkarılır; 30 günden eski haberler düşer.
 */
export function updateArchive(previous: Map<string, NewsItem>, current: NewsItem[], now: Date): NewsItem[] {
  const merged = new Map<string, NewsItem>();
  // Arşiv dosyaları doğrulanmadan okunur: kaldırılmış bir alanın haberi (ör. "programming") bilinen alana taşınır ya
  // da (uygun alan yoksa) arşivden düşer; paylaşım sayfası tanınmayan alanın adını yazamazdı.
  for (const [id, item] of previous) {
    const area = knownArea(item.area, item.titleOriginal, item.excerptOriginal);
    merged.set(id, area === item.area ? item : { ...item, area, subtopic: null });
  }
  for (const item of current) {
    if (readable(item)) merged.set(item.id, item);
    else merged.delete(item.id);
  }
  const minTime = now.getTime() - ARCHIVE_DAYS * 86_400_000;
  return [...merged.values()]
    // Reklam, tanıtım ve konu dışı (film, dizi) içerikler arşivden de çıkarılır; haberin kendi görseli olmayan görseller kaldırılır.
    .filter((n) => readable(n) && !isPromo(n) && Date.parse(n.publishedAt) >= minTime)
    .map((n) => (n.imageUrl && !isOwnImage(n.imageUrl, n.publishedAt) ? { ...n, imageUrl: null } : n))
    // Cümle ortasından bölünmüş paragraflar arşivdeki eski haberlerde de birleştirilir.
    .map((n) => (n.content ? { ...n, content: repairContent(n.content) } : n))
    .sort((a, b) => b.publishedAt.localeCompare(a.publishedAt));
}

/** Kartta gösterilen alanlar; metin (content) ve özgün metinler arşiv kartlarına girmez. */
const CARD_KEYS = [
  'id', 'url', 'sourceId', 'sourceName', 'sourceKind', 'publishedAt', 'titleOriginal', 'titleTr', 'summaryTr', 'category',
  'area', 'subtopic', 'format', 'imageUrl', 'importance', 'points', 'comments', 'topics',
] as const;

/** Akışta (news.json) olmayan arşiv haberlerinin kart bilgileri, en yeni en üstte. */
export function archiveCards(items: NewsItem[], inFeed: ReadonlySet<string> = new Set()): Record<string, unknown>[] {
  return items
    .filter((n) => !inFeed.has(n.id))
    .map((n) => ({ ...Object.fromEntries(CARD_KEYS.map((k) => [k, n[k]])), content: null, archived: true }));
}

export async function writeArchive(
  outDir: string,
  items: NewsItem[],
  generatedAt: string,
  options: ShareOptions & { inFeed?: ReadonlySet<string> },
): Promise<void> {
  const dir = join(outDir, 'v1', 'archive');
  await mkdir(dir, { recursive: true });
  const byDay = new Map<string, NewsItem[]>();
  for (const item of items) {
    const d = day(item.publishedAt);
    byDay.set(d, [...(byDay.get(d) ?? []), item]);
  }
  const index: ArchiveIndex = { schemaVersion: SCHEMA_VERSION, generatedAt, ids: {} };
  for (const [d, list] of byDay) {
    await writeFile(join(dir, `${d}.json`), JSON.stringify({ schemaVersion: SCHEMA_VERSION, generatedAt, items: list }));
    for (const item of list) index.ids[item.id] = d;
  }
  await writeFile(join(dir, 'index.json'), JSON.stringify(index));
  await writeFile(join(dir, 'cards.json'), JSON.stringify({ schemaVersion: SCHEMA_VERSION, generatedAt, items: archiveCards(items, options.inFeed) }));

  const pages = join(outDir, 'h');
  await mkdir(pages, { recursive: true });
  for (const item of items) await writeFile(join(pages, `${item.id}.html`), sharePage(item, options));
}

/**
 * 30 günlük arşivden düşmüş ama bir yıllık kartlarda (yearcards.ts) duran haberlerin paylaşım sayfaları. Bu sayfalarda
 * haberin metni yoktur; başlık, özet, görsel ve kaynağın bağlantısı vardır. Böylece paylaşılan bir bağlantı (ör.
 * LinkedIn gönderisindeki) haber arşivden düşünce kırılmaz, bir yıl boyunca açılır. Yazılan sayfa sayısını döndürür.
 */
export async function writeCardPages(
  outDir: string,
  cards: ReadonlyArray<Record<string, unknown>>,
  skip: ReadonlySet<string>,
  options: ShareOptions,
): Promise<number> {
  const pages = join(outDir, 'h');
  await mkdir(pages, { recursive: true });
  let written = 0;
  for (const card of cards) {
    const id = card['id'];
    if (typeof id !== 'string' || !/^[0-9a-f]{12,40}$/.test(id) || skip.has(id)) continue;
    if (typeof card['url'] !== 'string' || typeof card['publishedAt'] !== 'string') continue;
    const item = { ...card, content: null } as unknown as NewsItem;
    await writeFile(join(pages, `${id}.html`), sharePage(item, options));
    written++;
  }
  return written;
}

const ESC: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };

export function escapeHtml(text: string): string {
  return text.replace(/[&<>"']/g, (c) => ESC[c]!);
}

/** `[[anahtar|metin]]` işaretlerini düz metne çevirir. */
export function stripMarks(text: string): string {
  return text.replace(/\[\[[^\[\]|\n]{1,80}\|([^\[\]|\n]{1,120})\]\]/g, '$1');
}

const AREA_COLORS: Record<string, string> = {
  ai: '#23479E',
  security: '#9C2A6E',
  software: '#E0631E',
  mobile: '#DB4D88',
  embedded: '#8E5B3E',
  cloud: '#2488C2',
  data: '#248C56',
  gamedev: '#7942BA',
  os: '#1F8A8A',
  network: '#B07D0E',
};

const MONTHS = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

function trDate(iso: string): string {
  const d = new Date(iso);
  return `${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]} ${d.getUTCFullYear()}`;
}

export function shareUrl(siteUrl: string, id: string): string {
  return `${siteUrl.replace(/\/+$/, '')}/h/${id}`;
}

const MARK = `<svg viewBox="-5.11 -4.01 47.10 47.10" width="34" height="34" fill="none" aria-hidden="true"><rect x="-5.11" y="-4.01" width="47.10" height="47.10" rx="10.38" fill="#000000"/><rect x="-4.900" y="-3.800" width="46.680" height="46.680" rx="10.170" fill="none" stroke="#252733" stroke-width="0.42"/><rect x="-4.605" y="-3.505" width="46.090" height="46.090" rx="9.875" fill="none" stroke="#3B3E49" stroke-width="0.17"/><defs><radialGradient id="tpg" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#FFCEB4" stop-opacity="0.51"/><stop offset="0.27" stop-color="#FFCFB7" stop-opacity="0.459"/><stop offset="0.324" stop-color="#FFD8CB" stop-opacity="0.384"/><stop offset="0.378" stop-color="#FFDFDB" stop-opacity="0.31"/><stop offset="0.432" stop-color="#FFE7F7" stop-opacity="0.247"/><stop offset="0.486" stop-color="#ECDEFF" stop-opacity="0.212"/><stop offset="0.54" stop-color="#BDBDFF" stop-opacity="0.196"/><stop offset="0.595" stop-color="#96A6FF" stop-opacity="0.18"/><stop offset="0.649" stop-color="#769BFF" stop-opacity="0.161"/><stop offset="0.703" stop-color="#7C99FF" stop-opacity="0.137"/><stop offset="0.757" stop-color="#7B95FF" stop-opacity="0.114"/><stop offset="0.811" stop-color="#7497FF" stop-opacity="0.086"/><stop offset="0.865" stop-color="#809FFF" stop-opacity="0.063"/><stop offset="0.919" stop-color="#8BA2FF" stop-opacity="0.043"/><stop offset="0.973" stop-color="#6060FF" stop-opacity="0.031"/><stop offset="1" stop-color="#2A3552" stop-opacity="0"/></radialGradient><radialGradient id="tpd" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#F3E2D6" stop-opacity="1"/><stop offset="0.8" stop-color="#F1DED0" stop-opacity="1"/><stop offset="1" stop-color="#D9BFA9" stop-opacity="1"/></radialGradient></defs><circle cx="26.5" cy="23.8" r="9.4" fill="url(#tpg)"/><circle cx="26.5" cy="23.8" r="2.3" fill="url(#tpd)"/><path d="M5.5 17H11.5L15.2 8.2L18.2 23.5V31.5" fill="none" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/><path d="M18.2 24.5L22 17H30.5" fill="none" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>`;

/** Paylaşılan haberin sayfası: başlık, görsel, Türkçe özet ve uygulamaya yönlendiren düğmeler. */
export function sharePage(item: NewsItem, options: ShareOptions): string {
  const title = item.titleTr || item.titleOriginal;
  const summary = item.summaryTr || '';
  const overview = stripMarks(item.content?.simple.overview ?? summary);
  const url = shareUrl(options.siteUrl, item.id);
  const area = item.area ? areaLabel(item.area) : '';
  const color = AREA_COLORS[item.area ?? ''] ?? '#121833';
  const intent = `intent://h/${item.id}#Intent;scheme=techpulse;package=${APP_PACKAGE};S.browser_fallback_url=${encodeURIComponent(options.apkUrl)};end`;
  const image = item.imageUrl && /^https:\/\//.test(item.imageUrl) ? item.imageUrl : null;
  return `<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escapeHtml(title)} | TechPulse</title>
<meta name="description" content="${escapeHtml(summary)}">
<meta name="theme-color" content="#121833">
<link rel="canonical" href="${escapeHtml(url)}">
<meta property="og:type" content="article">
<meta property="og:site_name" content="TechPulse">
<meta property="og:locale" content="tr_TR">
<meta property="og:title" content="${escapeHtml(title)}">
<meta property="og:description" content="${escapeHtml(summary)}">
<meta property="og:url" content="${escapeHtml(url)}">
${image ? `<meta property="og:image" content="${escapeHtml(image)}">\n<meta name="twitter:card" content="summary_large_image">` : '<meta name="twitter:card" content="summary">'}
<style>
*{box-sizing:border-box}body{margin:0;background:#FBF9F7;color:#121833;font:16px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Inter,sans-serif}
main{max-width:640px;margin:0 auto;padding:20px 18px 40px}
header{display:flex;align-items:center;gap:10px;margin-bottom:18px}
.brand{font-weight:800;font-size:20px;letter-spacing:-.02em}.brand span{color:#8C766B}
.tag{font-size:12px;color:#4A4341;margin-top:-2px}
.badge{display:inline-block;color:#fff;font-size:11px;font-weight:700;text-transform:uppercase;letter-spacing:.06em;padding:4px 9px;border-radius:7px}
h1{font-family:Georgia,"Times New Roman",serif;font-size:27px;line-height:1.25;margin:12px 0 6px}
.meta{font:12px/1.5 ui-monospace,Menlo,Consolas,monospace;color:#4A4341}
.cover{width:100%;aspect-ratio:16/9;object-fit:cover;border-radius:16px;margin:16px 0 4px;background:#171717}
.box{background:#fff;border:1px solid #E7DDD6;border-radius:16px;padding:16px 18px;margin-top:16px}
.box h2{margin:0 0 8px;font-size:13px;letter-spacing:.08em;text-transform:uppercase;color:#121833}
.box p{margin:0;text-align:justify;hyphens:auto;color:#2B2624;line-height:1.75}
.cta{background:#121833;color:#F2E1D7;border:none}.cta p{color:#F2E1D7;text-align:left}
.btn{display:block;text-align:center;text-decoration:none;font-weight:700;border-radius:12px;padding:13px;margin-top:12px}
.primary{background:#F2E1D7;color:#121833}.secondary{border:1px solid #F2E1D7;color:#F2E1D7}
.hint{font-size:12px;opacity:.8;margin-top:10px}
footer{margin-top:22px;font-size:12px;color:#4A4341}footer a{color:#121833}
</style>
</head>
<body>
<main>
<header>${MARK}<div><div class="brand">Tech<span>Pulse</span></div><div class="tag">Teknoloji Dünyasının Nabzı Burada</div></div></header>
${area ? `<span class="badge" style="background:${color}">${escapeHtml(area)}</span>` : ''}
<h1>${escapeHtml(title)}</h1>
<div class="meta">${escapeHtml(item.sourceName)} · ${trDate(item.publishedAt)}</div>
${image ? `<img class="cover" src="${escapeHtml(image)}" alt="" loading="lazy" referrerpolicy="no-referrer">` : ''}
<section class="box"><h2>Özet</h2><p>${escapeHtml(overview)}</p></section>
<section class="box cta">
<p><b>Devamı TechPulse uygulamasında.</b> Haberin Temel ve Teknik anlatımı, kavram kartları, olayın arka planı ve benzer haberler uygulamada.</p>
<a class="btn primary" id="open" href="${escapeHtml(intent)}" hidden>Uygulamada aç</a>
<a class="btn secondary" href="${escapeHtml(options.apkUrl)}">Uygulamayı indir (Android)</a>
<p class="hint" id="hint" hidden>TechPulse yüklüyse “Uygulamada aç” haberi doğrudan uygulamada açar; yüklü değilse kurulum dosyası iner.</p>
</section>
<footer>Kaynak: <a href="${escapeHtml(item.url)}" rel="nofollow noopener">${escapeHtml(item.sourceName)}</a> · Haberin hakları kaynağına aittir; TechPulse Türkçe özet ve bağlantı sunar.</footer>
</main>
<script>if(/Android/i.test(navigator.userAgent)){document.getElementById('open').hidden=false;document.getElementById('hint').hidden=false;}</script>
</body>
</html>
`;
}
