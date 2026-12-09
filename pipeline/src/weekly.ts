import { AREA_IDS, AREA_INFO, isSubtopicOf, SUBTOPIC_NAMES } from './areas.ts';
import { stripMarks } from './content.ts';
import { LlmFatalError, type LlmClient } from './llm.ts';
import type { Area, NewsItem } from './types.ts';
import { daysAgo, errorMessage, log, PLAIN_TR_RULE } from './util.ts';
import { plain } from './writer.ts';

/**
 * Keşfet ekranındaki "Bu Hafta Ne Değişti?" kartı ve "Gündemdeki Konular" listesinin özetleri.
 * Günde bir kez, son yedi günün haberlerinden yazılır (tek istek).
 */
export interface AreaBrief {
  /** Cümle içinde kullanılan kısa ifade (ör. "2 kritik güvenlik yaması"). */
  badge: string;
  /** Alanın haftadaki en önemli gelişmesi, tek cümle. */
  detail: string;
}

export interface Weekly {
  schemaVersion: number;
  generatedAt: string;
  /** Hangi yöntemle yazıldı: 'ai' veya 'auto' (yapay zekâ yokken haber başlıklarından). */
  writer: 'ai' | 'auto';
  areas: Partial<Record<Area, AreaBrief>>;
  /**
   * "alan/alt başlık" → gündemdeki konuların kısa özeti (ör. "gamedev/Oyun Motorları" → "Godot 4.5, Unity ve Unreal
   * Engine güncellemeleri"). Anahtar alanı da içerir: aynı alt başlık adı iki alanda bulunabilir ("Paketler").
   */
  topics: Record<string, string>;
}

export const WEEKLY_SYSTEM = `Sen TechPulse'un editörüsün. Uygulamanın Keşfet ekranındaki iki kutuyu, son yedi günün haber listesine bakarak yazacaksın.

1) areas: Listede haberi olan her alan için:
- badge: O alanda bu haftanın öne çıkan gelişmesini SAYIYLA anlatan kısa ifade; en fazla 40 karakter, küçük harfle başlar ve şu cümlenin içine oturur: "Bu hafta X, Y ve Z öne çıktı." Örnekler: "1 yeni açık ağırlıklı model", "2 kritik güvenlik yaması", "1 majör dil sürümü", "2 SDK güncellemesi", "1 oyun motoru güncellemesi". Sayı listedeki haberlerle doğrulanabilmeli.
- detail: Alanın haftadaki en önemli gelişmesi; tek cümle, en fazla 120 karakter, somut (ürün, sürüm ya da kurum adıyla). Örnek: "TypeScript 6.0 sürüm notlarındaki kırıcı değişiklikler kesinleşti."
2) topics: Listede haberi olan her alt başlık için (area: alt başlığın bulunduğu alanın kimliği, name: alt başlığın listedeki adı) gündemdeki konuları anlatan kısa bir isim öbeği; en fazla 55 karakter, nokta yok. Cümle ya da haber başlığı değil; öne çıkan 2-3 ürün, teknoloji ya da konuyu virgülle sıralayan bir öbek. Örnekler: "Açık ağırlıklı modeller, benchmark ve yerel çalıştırma", "Godot 4.5, Unity ve Unreal Engine güncellemeleri", "npm, PyPI ve CI/CD paket güvenliği uyarıları".

Yalnızca listedeki haberlere dayan; olgu uydurma. Doğal ve doğru bir Türkçe kullan. ${PLAIN_TR_RULE}`;

export const WEEKLY_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: {
    areas: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        properties: { area: { type: 'string', enum: [...AREA_IDS] }, badge: { type: 'string' }, detail: { type: 'string' } },
        required: ['area', 'badge', 'detail'],
      },
    },
    topics: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        properties: { area: { type: 'string', enum: [...AREA_IDS] }, name: { type: 'string', enum: [...SUBTOPIC_NAMES] }, summary: { type: 'string' } },
        required: ['area', 'name', 'summary'],
      },
    },
  },
  required: ['areas', 'topics'],
};

interface WeeklyOut {
  areas: { area: string; badge: string; detail: string }[];
  topics: { area?: string; name: string; summary: string }[];
}

/** Haftalık özette alt başlığın anahtarı: "alan/alt başlık" (ör. "software/Paketler"). */
export function weeklyTopicKey(area: Area, name: string): string {
  return `${area}/${name}`;
}

/** Yeni özet gerekli mi? Günde bir kez yazılır. */
export const WEEKLY_REFRESH_HOURS = 20;

/** Son yedi günün gösterilen haberleri, alan alan önem ve tarihe göre. */
export function weekItems(news: NewsItem[], now: Date): Map<Area, NewsItem[]> {
  const min = daysAgo(7, now.getTime());
  const byArea = new Map<Area, NewsItem[]>();
  for (const item of news) {
    if (item.hidden || !item.area || !item.content || Date.parse(item.publishedAt) < min) continue;
    const list = byArea.get(item.area) ?? [];
    list.push(item);
    byArea.set(item.area, list);
  }
  for (const list of byArea.values()) {
    list.sort((a, b) => (b.importance ?? 0) - (a.importance ?? 0) || Date.parse(b.publishedAt) - Date.parse(a.publishedAt));
  }
  return byArea;
}

export function weeklyPrompt(byArea: Map<Area, NewsItem[]>): string {
  const lines: string[] = ['Son yedi günün haberleri (alan / alt başlık / önem):', ''];
  for (const area of AREA_INFO) {
    const items = (byArea.get(area.id) ?? []).slice(0, 12);
    if (items.length === 0) continue;
    lines.push(`## ${area.id} (${area.label}): ${byArea.get(area.id)!.length} haber`);
    for (const item of items) {
      const title = item.titleTr ?? item.titleOriginal;
      const summary = stripMarks(item.summaryTr ?? '');
      lines.push(`- [${item.subtopic ?? '-'}] (önem ${item.importance ?? 3}) ${title}${summary ? `. ${summary}` : ''}`);
    }
    lines.push('');
  }
  return lines.join('\n');
}

/** Yapay zekâ yokken: alanın haber sayısı ve en önemli haberin başlığı. */
export function autoWeekly(byArea: Map<Area, NewsItem[]>, now: Date): Weekly {
  const areas: Partial<Record<Area, AreaBrief>> = {};
  for (const [area, items] of byArea) {
    const top = items[0];
    areas[area] = { badge: `${items.length} yeni gelişme`, detail: plain(top.titleTr ?? top.titleOriginal, 140) };
  }
  return { schemaVersion: 1, generatedAt: now.toISOString(), writer: 'auto', areas, topics: {} };
}

export function applyWeekly(out: WeeklyOut, byArea: Map<Area, NewsItem[]>, now: Date): Weekly {
  const weekly = autoWeekly(byArea, now);
  weekly.writer = 'ai';
  for (const a of Array.isArray(out.areas) ? out.areas : []) {
    if (!(AREA_IDS as readonly string[]).includes(a.area) || !byArea.has(a.area as Area)) continue;
    const badge = plain(a.badge, 48).replace(/[.]+$/, '');
    const detail = plain(a.detail, 160);
    if (!badge || !detail) continue;
    // Cümle içine oturur: baştaki büyük harfli sıradan kelime küçültülür ("1 Yeni model" → "1 yeni model"; "GPT" korunur).
    const inSentence = badge.replace(/^(\d+[.,]?\d*\s+)?(\p{Lu})(\p{Ll})/u, (_m, num: string | undefined, a: string, b: string) => `${num ?? ''}${a.toLocaleLowerCase('tr')}${b}`);
    weekly.areas[a.area as Area] = { badge: inSentence, detail };
  }
  for (const t of Array.isArray(out.topics) ? out.topics : []) {
    if (!isSubtopicOf(t.area as Area, t.name)) continue;
    // Uzun yanıt kesilip "…" ile gösterilmez; özet yoksa uygulama konunun son haberini gösterir.
    const summary = plain(t.summary, 400).replace(/[.]+$/, '');
    if (summary && summary.length <= 80) weekly.topics[weeklyTopicKey(t.area as Area, t.name)] = summary;
  }
  return weekly;
}

/**
 * Haftalık özeti günceller. Önceki özet yeterince yeniyse aynen korunur. Yapay zekâ istemcisi varsa tek
 * istekle yazılır; yoksa ya da istek başarısız olursa önceki özet korunur, hiç yoksa haber başlıklarından
 * kurulur.
 */
export async function buildWeekly(
  news: NewsItem[],
  previous: Weekly | null,
  llm: LlmClient | null | undefined,
  now: Date,
): Promise<Weekly> {
  const ageHours = previous ? (now.getTime() - Date.parse(previous.generatedAt)) / 3_600_000 : Infinity;
  const byArea = weekItems(news, now);
  // Eski biçimdeki (yalnızca alt başlık adıyla anahtarlanmış) ya da artık var olmayan alt başlıkları içeren özet yenilenir.
  const current = previous ? Object.keys(previous.topics).every((key) => {
    const [area, ...name] = key.split('/');
    return isSubtopicOf(area as Area, name.join('/'));
  }) : false;
  const fresh = ageHours < WEEKLY_REFRESH_HOURS && current && (previous?.writer === 'ai' || !llm);
  if (previous && fresh) return previous;
  if (llm && byArea.size > 0) {
    try {
      const res = await llm.complete<WeeklyOut>({ system: WEEKLY_SYSTEM, user: weeklyPrompt(byArea), schema: WEEKLY_SCHEMA, maxTokens: 4000 });
      const weekly = applyWeekly(res.data, byArea, now);
      log.info(`Haftalık özet yazıldı: ${Object.keys(weekly.areas).length} alan, ${Object.keys(weekly.topics).length} konu.`);
      return weekly;
    } catch (error) {
      const message = error instanceof LlmFatalError ? error.message : errorMessage(error);
      log.warn(`Haftalık özet yazılamadı: ${message}`);
      if (previous && ageHours < 72) return previous;
    }
  }
  return autoWeekly(byArea, now);
}
