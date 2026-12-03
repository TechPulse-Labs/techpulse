import { fetchJson } from './util.ts';

/**
 * Haber kartlarının görselleri. Öncelik yayıncının kendi kapak görselidir (og:image ya da akıştaki görsel).
 * Bulunamazsa bağlantının türünden bilinen bir görsel (GitHub projesinin kartı, YouTube videosunun kapağı),
 * o da yoksa editörün verdiği konu adıyla Wikipedia'daki serbest lisanslı sayfa görseli kullanılır.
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

interface WikiPage {
  title?: string;
  index?: number;
  thumbnail?: { source?: string; width?: number; height?: number };
}

interface WikiResponse {
  query?: { pages?: WikiPage[] };
}

/** Wikipedia isteklerinde kendini tanıtan kullanıcı aracısı (Wikimedia kuralı). */
const USER_AGENT = 'TechPulse/4.0 (https://github.com/esmanuryildizhan/techpulse; haber uygulamasi)';

/**
 * Konu adıyla İngilizce Wikipedia'da arar ve ilk uygun sayfanın serbest lisanslı görselini döndürür.
 * Çok küçük, aşırı uzun ya da dar görseller (simge, bayrak, şerit) kullanılmaz.
 */
export async function wikipediaImage(query: string, fetchImpl: typeof fetchJson = fetchJson): Promise<string | null> {
  const q = query.trim();
  if (!q) return null;
  const params = new URLSearchParams({
    action: 'query',
    format: 'json',
    formatversion: '2',
    generator: 'search',
    gsrsearch: q,
    gsrlimit: '3',
    gsrnamespace: '0',
    prop: 'pageimages',
    piprop: 'thumbnail',
    pithumbsize: '960',
    pilicense: 'free',
  });
  const data = await fetchImpl<WikiResponse>(`https://en.wikipedia.org/w/api.php?${params}`, {
    retries: 1,
    timeoutMs: 15_000,
    headers: { 'User-Agent': USER_AGENT },
  });
  const pages = [...(data.query?.pages ?? [])].sort((a, b) => (a.index ?? 99) - (b.index ?? 99));
  for (const page of pages) {
    const t = page.thumbnail;
    if (!t?.source || !t.width || !t.height) continue;
    const ratio = t.width / t.height;
    if (t.width < 320 || ratio < 0.6 || ratio > 2.6) continue;
    if (/flag_of|coat_of_arms|\.svg\//i.test(t.source) && ratio > 1.4) continue;
    return t.source;
  }
  return null;
}
