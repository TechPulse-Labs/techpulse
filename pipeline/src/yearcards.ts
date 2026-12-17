import { createHash } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { knownArea } from './areas.ts';
import { archiveCards, readable } from './share.ts';
import type { NewsItem } from './types.ts';
import { SCHEMA_VERSION } from './types.ts';
import { fetchJson, log, mapLimit, previousReadFailed } from './util.ts';

/**
 * Bir yıllık kart arşivi ("1 yıl" filtresi). Okunabilir haberlerin metinsiz kartları (haber başına ~1 KB) aylık
 * dosyalarda tutulur: v1/archive/months/<YYYY-MM>.json. Dizin (months/index.json) her ayın içerik özetini verir;
 * uygulama yalnızca "1 yıl" seçilince dizini okur, özeti değişmemiş ayları telefondaki önbellekten kullanır ve
 * yalnızca değişen ayları (çoğunlukla içinde bulunulan ay) indirir. Haberin metni 30 günden eskiyse yoktur; kart
 * kaynağın sitesine yönlendirir.
 */
export const YEAR_DAYS = 366;

export interface MonthIndex {
  schemaVersion: number;
  generatedAt: string;
  /** Ay (YYYY-MM) → içeriğin kısa özeti (değişmediyse aynı kalır). */
  months: Record<string, string>;
}

type Card = Record<string, unknown> & { id: string; publishedAt: string };

/** Önceki yayının aylık kartları (kimlik → kart). */
export async function loadMonthCards(options: { previousBaseUrl?: string; previousDir?: string }): Promise<Map<string, Card>> {
  const cards = new Map<string, Card>();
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
  const index = await read<MonthIndex>('v1/archive/months/index.json');
  if (!index || index.schemaVersion !== SCHEMA_VERSION || typeof index.months !== 'object') return cards;
  const months = Object.keys(index.months).filter((m) => /^\d{4}-\d{2}$/.test(m));
  await mapLimit(months, 4, async (m) => {
    const file = await read<{ items?: Card[] }>(`v1/archive/months/${m}.json`);
    for (const card of file?.items ?? []) {
      if (card && typeof card.id === 'string' && typeof card.publishedAt === 'string') cards.set(card.id, card);
    }
  });
  log.info(`Yıllık kart arşivi: ${cards.size} haber (${months.length} ay).`);
  return cards;
}

/**
 * Kartları günceller: 30 günlük arşivdeki haberler eklenir ya da yenilenir; akışta duran ama artık okunamayan
 * (gizlenen, alanı kalkan) haberler çıkarılır; bir yıldan eskiler düşer.
 */
export function updateMonthCards(previous: Map<string, Card>, archive: NewsItem[], current: NewsItem[], now: Date): Card[] {
  const merged = new Map<string, Card>();
  // Kaldırılmış bir alanın kartı bilinen alana taşınır; uygun alan yoksa düşer (bkz. knownArea).
  for (const [id, card] of previous) {
    const area = knownArea(card['area'], String(card['titleOriginal'] ?? ''), String(card['excerptOriginal'] ?? ''));
    if (area === null && card['area'] !== null && card['area'] !== undefined) continue;
    merged.set(id, area === card['area'] || area === null ? card : { ...card, area, subtopic: null });
  }
  for (const card of archiveCards(archive)) merged.set(String(card['id']), card as Card);
  for (const item of current) if (!readable(item)) merged.delete(item.id);
  const minTime = now.getTime() - YEAR_DAYS * 86_400_000;
  return [...merged.values()]
    .filter((c) => Date.parse(c.publishedAt) >= minTime)
    .sort((a, b) => b.publishedAt.localeCompare(a.publishedAt) || a.id.localeCompare(b.id));
}

export async function writeMonthCards(outDir: string, cards: Card[], generatedAt: string): Promise<void> {
  const dir = join(outDir, 'v1', 'archive', 'months');
  await mkdir(dir, { recursive: true });
  const byMonth = new Map<string, Card[]>();
  for (const card of cards) {
    const m = card.publishedAt.slice(0, 7);
    byMonth.set(m, [...(byMonth.get(m) ?? []), card]);
  }
  const index: MonthIndex = { schemaVersion: SCHEMA_VERSION, generatedAt, months: {} };
  for (const [m, list] of [...byMonth].sort(([a], [b]) => b.localeCompare(a))) {
    const items = JSON.stringify(list);
    const hash = createHash('sha1').update(items).digest('hex').slice(0, 12);
    // Özet dizindekiyle aynıysa uygulama ayı telefondaki önbellekten kullanır.
    await writeFile(join(dir, `${m}.json`), `{"schemaVersion":${SCHEMA_VERSION},"generatedAt":"${generatedAt}","hash":"${hash}","items":${items}}`);
    index.months[m] = hash;
  }
  await writeFile(join(dir, 'index.json'), JSON.stringify(index));
}
