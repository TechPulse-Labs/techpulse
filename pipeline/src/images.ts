import { findSource } from './sources/feeds.ts';
import { normalizeImageUrl } from './sources/rss.ts';
import type { NewsItem } from './types.ts';

/**
 * Haber kartlarının görselleri. Yalnızca haberin KENDİ görseli kullanılır: yayıncının kapak görseli (og:image ya da
 * akıştaki görsel) veya bağlantının türünden bilinen görsel (GitHub projesinin kartı, YouTube videosunun kapağı).
 * Haberin görseli yoksa ya da aşağıdaki kurallara göre haberin görseli sayılamıyorsa görsel boş bırakılır; uygulama
 * o haber için alanının kendi kapak görselini gösterir. (Eski sürümler görseli olmayan haber için Wikipedia'da konu
 * adıyla görsel arıyordu; bu, haberle ilgisiz görsellere yol açtığı için kaldırıldı.)
 */

/** Bağlantının türünden bilinen görsel: GitHub projesinin paylaşım kartı veya YouTube videosunun kapağı. */
export function knownImage(url: string): string | null {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return null;
  }
  const host = parsed.hostname.replace(/^www\./, '');
  if (host === 'github.com') {
    const [owner, repo] = parsed.pathname.split('/').filter(Boolean);
    if (owner && repo && !['orgs', 'topics', 'sponsors', 'features', 'about', 'pricing', 'marketplace'].includes(owner)) {
      return `https://opengraph.githubassets.com/1/${owner}/${repo.replace(/\.git$/, '')}`;
    }
  }
  if (host === 'youtube.com' || host === 'm.youtube.com') {
    const id = parsed.searchParams.get('v');
    if (id && /^[\w-]{6,20}$/.test(id)) return `https://i.ytimg.com/vi/${id}/hqdefault.jpg`;
  }
  if (host === 'youtu.be') {
    const id = parsed.pathname.slice(1);
    if (/^[\w-]{6,20}$/.test(id)) return `https://i.ytimg.com/vi/${id}/hqdefault.jpg`;
  }
  return null;
}

/**
 * Sitenin her yazıda kullandığı ya da haberle ilgisi olmayan görseller: logo klasörleri, favicon, avatar ve profil
 * fotoğrafları, varsayılan paylaşım görselleri, yer tutucular, bülten ve haftalık özet kapakları, sponsor logoları.
 */
const SITE_IMAGE =
  /\/logos?\/|logomark|banner_library|(?:^|[/_.-])(?:favicon|apple-touch-icon|avatars?|gravatar|headshots?|placeholder|blank|spacer|profile[-_]?(?:photo|pic|picture|image)|default[-_]?(?:image|img|thumb|thumbnail|og|share|featured|cover|post)?|og[-_]?(?:default|image|share)|share[-_]?(?:image|default)|social[-_]?(?:share|card|image|default)|site[-_]?(?:image|logo|banner)|fallback[-_]?(?:image|img)?|no[-_]?image|news-?letter|week-?in-?review)(?=[/_.-]|$)/i;

/** WordPress gibi sistemlerin yükleme klasöründeki yıl ve ay (…/uploads/2023/01/…). */
const UPLOAD_DATE = /\/uploads\/(?:sites\/\d+\/)?(20\d\d)\/(0[1-9]|1[0-2])\//;

/** Bir haber için yıllar önce yüklenmiş görsel stok görseldir (ör. her saldırı haberinde kullanılan aynı bayrak). */
const STOCK_AGE_MONTHS = 12;

/**
 * Görsel haberin kendi görseli sayılamıyorsa nedenini, sayılabiliyorsa null döndürür.
 * - "wikipedia": Wikipedia aramasıyla konuya göre bulunmuş görsel (haberin değil).
 * - "profil ya da izleme görseli": profil fotoğrafı (ör. paylaşılan tweet'in yazarı), izleme pikseli, simge
 *   (akışlardaki görsellerle aynı kural, bkz. normalizeImageUrl).
 * - "site görseli": logo, avatar, varsayılan paylaşım görseli gibi sitenin genel görseli.
 * - "stok görsel": haberden yıllar önce yüklenmiş görsel.
 */
export function imageProblem(url: string, publishedAt?: string | null): string | null {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return 'geçersiz';
  }
  const host = parsed.hostname.toLowerCase();
  if (/(?:^|\.)(?:wikimedia|wikipedia)\.org$/.test(host) && parsed.searchParams.get('utm_campaign') === 'api') return 'wikipedia';
  if (normalizeImageUrl(url) === null) return 'profil ya da izleme görseli';
  let path = parsed.pathname;
  try {
    path = decodeURIComponent(path);
  } catch {
    // Bozuk kodlanmış adres olduğu gibi denetlenir.
  }
  // Görsel sunucusunun içine gömdüğü asıl adres de denetlenir (ör. media2.dev.to/dynamic/image/…/https%3A%2F%2F…).
  if (SITE_IMAGE.test(path)) return 'site görseli';
  const upload = path.match(UPLOAD_DATE);
  const published = publishedAt ? Date.parse(publishedAt) : NaN;
  if (upload && !Number.isNaN(published)) {
    const uploaded = Date.UTC(Number(upload[1]), Number(upload[2]) - 1, 1);
    const months = (published - uploaded) / (30.44 * 86_400_000);
    if (months > STOCK_AGE_MONTHS) return 'stok görsel';
  }
  return null;
}

/** Görsel haberin kendi görseli sayılabiliyorsa true. */
export function isOwnImage(url: string | null | undefined, publishedAt?: string | null): url is string {
  return typeof url === 'string' && url.length > 0 && imageProblem(url, publishedAt) === null;
}

/**
 * Haberlerin görsellerini denetler: haberin kendi görseli sayılamayanları ve aynı kaynağın farklı haberlerinde
 * tekrar eden (sitenin varsayılan) görselleri kaldırır. Kaldırılan görsel sayısını döndürür.
 */
export function cleanNewsImages(items: NewsItem[]): number {
  let removed = 0;
  for (const item of items) {
    if (item.imageUrl && (findSource(item.sourceId)?.noImage || !isOwnImage(item.imageUrl, item.publishedAt))) {
      item.imageUrl = null;
      removed++;
    }
  }
  // Aynı kaynağın iki farklı haberinde aynı görsel: sitenin varsayılan görseli, haberin kendi görseli değil.
  const bySource = new Map<string, Map<string, NewsItem[]>>();
  for (const item of items) {
    if (!item.imageUrl) continue;
    const images = bySource.get(item.sourceId) ?? new Map<string, NewsItem[]>();
    images.set(item.imageUrl, [...(images.get(item.imageUrl) ?? []), item]);
    bySource.set(item.sourceId, images);
  }
  for (const images of bySource.values()) {
    for (const group of images.values()) {
      const titles = new Set(group.map((n) => n.titleOriginal.trim().toLowerCase()));
      if (titles.size < 2) continue;
      for (const item of group) {
        item.imageUrl = null;
        removed++;
      }
    }
  }
  return removed;
}
