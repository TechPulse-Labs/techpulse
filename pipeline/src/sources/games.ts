import { cleanText, fetchJson, mapLimit, truncate } from '../util.ts';

/**
 * Oyun Geliştirme → "Popüler Oyunlar": Steam'in çok satanlar listesi ve en çok oynanan oyunları. Oyun geliştiriciler
 * neyin sevildiğini takip ederek benzerini ya da bambaşkasını yapar; liste bu yüzden alan sayfasında yer alır.
 * Açıklamalar Steam'in Türkçe mağaza metinlerinden gelir (oyunun Türkçe metni yoksa İngilizcesi; yapay zekâ editörü
 * kısa Türkçe özet yazar).
 */
export interface Game {
  /** Steam uygulama kimliği. */
  id: string;
  name: string;
  url: string;
  imageUrl: string | null;
  /** Hangi listede: çok satanlar ya da en çok oynananlar. */
  list: 'topseller' | 'mostplayed';
  /** Listedeki sıra (1'den başlar). */
  rank: number;
  /** En çok oynananlarda son günün en yüksek eş zamanlı oyuncu sayısı. */
  peakPlayers: number | null;
  genres: string[];
  developers: string[];
  /** Çıkış tarihi (biliniyorsa, ISO). */
  releasedAt: string | null;
  free: boolean;
  /** Steam'in mağaza açıklaması (Türkçe ya da İngilizce). */
  descriptionOriginal: string;
  /** Kısa Türkçe özet (mağaza metni Türkçe değilse yapay zekâ editörü yazar). */
  summaryTr: string | null;
}

interface FeaturedResponse {
  top_sellers?: { items?: Array<{ id?: number; name?: string; type?: number; header_image?: string }> };
}

interface MostPlayedResponse {
  response?: { ranks?: Array<{ rank?: number; appid?: number; peak_in_game?: number }> };
}

interface AppDetails {
  success?: boolean;
  data?: {
    type?: string;
    name?: string;
    short_description?: string;
    header_image?: string;
    is_free?: boolean;
    developers?: string[];
    genres?: Array<{ description?: string }>;
    release_date?: { coming_soon?: boolean; date?: string };
  };
}

const MONTHS: Record<string, number> = {
  oca: 0, şub: 1, sub: 1, mar: 2, nis: 3, may: 4, haz: 5, tem: 6, ağu: 7, agu: 7, eyl: 8, eki: 9, kas: 10, ara: 11,
  jan: 0, feb: 1, apr: 3, jun: 5, jul: 6, aug: 7, sep: 8, oct: 9, nov: 10, dec: 11,
};

/** Steam'in tarih metni ("21 Ağu 2012", "Aug 21, 2012", "21 Aug, 2012") → ISO; çözülemezse null. */
export function parseSteamDate(text: string | undefined): string | null {
  if (!text) return null;
  const parts = text.toLocaleLowerCase('tr').replace(/[.,]/g, ' ').split(/\s+/).filter(Boolean);
  let day: number | null = null;
  let month: number | null = null;
  let year: number | null = null;
  for (const part of parts) {
    if (/^\d{4}$/.test(part)) year = Number(part);
    else if (/^\d{1,2}$/.test(part)) day = Number(part);
    else {
      const m = MONTHS[part.slice(0, 3)];
      if (m !== undefined) month = m;
    }
  }
  if (year === null || month === null) return null;
  return new Date(Date.UTC(year, month, day ?? 1)).toISOString();
}

const STORE = 'https://store.steampowered.com';

async function appDetails(id: string): Promise<AppDetails['data'] | null> {
  const data = await fetchJson<Record<string, AppDetails>>(`${STORE}/api/appdetails?appids=${id}&cc=tr&l=turkish`, {
    retries: 1,
    timeoutMs: 20_000,
  });
  const entry = data[id];
  return entry?.success && entry.data ? entry.data : null;
}

/** Çok satanlar (en fazla 10) ve en çok oynananlar (en fazla 10). Ayrıntısı okunamayan oyun atlanır. */
export async function fetchPopularGames(options: { topSellers?: number; mostPlayed?: number } = {}): Promise<Game[]> {
  const [featured, played] = await Promise.all([
    fetchJson<FeaturedResponse>(`${STORE}/api/featuredcategories?cc=tr&l=turkish`, { retries: 1, timeoutMs: 20_000 }),
    fetchJson<MostPlayedResponse>('https://api.steampowered.com/ISteamChartsService/GetMostPlayedGames/v1/', {
      retries: 1,
      timeoutMs: 20_000,
    }).catch(() => ({}) as MostPlayedResponse),
  ]);
  const wanted: Array<{ id: string; list: Game['list']; rank: number; peak: number | null }> = [];
  let rank = 0;
  for (const item of featured.top_sellers?.items ?? []) {
    // type 0: oyun; 1: paket/abonelik (listelenmez).
    if (item.type !== 0 || !item.id) continue;
    wanted.push({ id: String(item.id), list: 'topseller', rank: ++rank, peak: null });
    if (rank === (options.topSellers ?? 10)) break;
  }
  rank = 0;
  for (const item of played.response?.ranks ?? []) {
    if (!item.appid) continue;
    wanted.push({ id: String(item.appid), list: 'mostplayed', rank: ++rank, peak: item.peak_in_game ?? null });
    if (rank === (options.mostPlayed ?? 10)) break;
  }
  if (wanted.length === 0) throw new Error('Steam listeleri boş döndü');

  const details = new Map<string, AppDetails['data'] | null>();
  await mapLimit([...new Set(wanted.map((w) => w.id))], 3, async (id) => {
    try {
      details.set(id, await appDetails(id));
    } catch {
      details.set(id, null);
    }
  });

  const out: Game[] = [];
  const seen = new Set<string>();
  for (const w of wanted) {
    const d = details.get(w.id);
    if (!d?.name || (d.type && d.type !== 'game')) continue;
    // Aynı oyunun farklı sürümleri (ör. paket kimlikleri) listede bir kez görünür.
    const key = `${w.list}:${cleanText(d.name).toLocaleLowerCase('tr')}`;
    if (seen.has(key)) continue;
    seen.add(key);
    out.push({
      id: w.id,
      name: cleanText(d.name),
      url: `${STORE}/app/${w.id}/`,
      imageUrl: d.header_image?.startsWith('https://') ? d.header_image : null,
      list: w.list,
      rank: w.rank,
      peakPlayers: w.peak,
      genres: (d.genres ?? []).map((g) => cleanText(g.description ?? '')).filter(Boolean).slice(0, 3),
      developers: (d.developers ?? []).map((x) => cleanText(x)).filter(Boolean).slice(0, 2),
      releasedAt: d.release_date?.coming_soon ? null : parseSteamDate(d.release_date?.date),
      free: d.is_free === true,
      descriptionOriginal: truncate(cleanText(d.short_description ?? ''), 500),
      summaryTr: null,
    });
  }
  for (const list of ['topseller', 'mostplayed'] as const) {
    out.filter((g) => g.list === list).forEach((g, i) => (g.rank = i + 1));
  }
  if (out.length === 0) throw new Error('Steam oyun ayrıntıları okunamadı');
  return out;
}
