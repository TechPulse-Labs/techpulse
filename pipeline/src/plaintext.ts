import type { HubState } from './hub.ts';
import type { Cve } from './sources/trackers.ts';
import type { Meta, State } from './types.ts';
import { plainTr } from './util.ts';
import type { Weekly } from './weekly.ts';

/**
 * Yayımlanan JSON'daki Türkçe metinlerin son temizliği (bkz. plainTr): şapkalı harf ve uzun çizgi kalmaz. Yayın
 * anında uygulanır; böylece önceki yayından taşınan eski kayıtlar da temizlenir. Özgün dildeki alanlar
 * (titleOriginal, excerptOriginal, descriptionOriginal ...), bağlantılar, kimlikler ve kavram anahtarları değişmez.
 */

const opt = (v: string | null | undefined): string | null | undefined => (typeof v === 'string' ? plainTr(v) : v);
const list = (v: unknown): unknown => (Array.isArray(v) ? v.map((s) => (typeof s === 'string' ? plainTr(s) : s)) : v);

/** Tamamı Türkçe olan iç içe yapılar (content, story, article): bütün metin değerleri; nesne anahtarları değişmez. */
function deep<T>(value: T, skip: ReadonlySet<string> = new Set()): T {
  if (typeof value === 'string') return plainTr(value) as T;
  if (Array.isArray(value)) return value.map((v) => deep(v, skip)) as T;
  if (value && typeof value === 'object') {
    return Object.fromEntries(
      Object.entries(value as Record<string, unknown>).map(([k, v]) => [k, skip.has(k) ? v : deep(v, skip)]),
    ) as T;
  }
  return value;
}

const STRUCTURE_SKIP = new Set(['basis']);

/** Haber (akış, arşiv ve güvenlik uyarısı haberleri) ya da arşiv kartı. */
export function plainNews<T extends object>(item: T): T {
  const out = { ...item } as Record<string, unknown>;
  for (const key of ['titleTr', 'summaryTr', 'sourceName'] as const) if (key in out) out[key] = opt(out[key] as string | null);
  if ('topics' in out) out['topics'] = list(out['topics']);
  for (const key of ['content', 'story', 'article'] as const) {
    if (out[key]) out[key] = deep(out[key], STRUCTURE_SKIP);
  }
  return out as T;
}

export function plainState(state: State): State {
  return {
    news: state.news.map(plainNews),
    models: state.models.map((m) => ({ ...m, summaryTr: opt(m.summaryTr) ?? null, highlights: list(m.highlights) as string[] })),
    papers: state.papers.map(plainNews),
    repos: state.repos.map((r) => ({
      ...r,
      descriptionTr: opt(r.descriptionTr) ?? null,
      story: r.story ? deep(r.story, STRUCTURE_SKIP) : null,
    })),
    security: state.security.map((v) => ({
      ...v,
      nameTr: opt(v.nameTr) ?? null,
      descriptionTr: opt(v.descriptionTr) ?? null,
      actionTr: opt(v.actionTr) ?? null,
      explanationTr: opt(v.explanationTr) ?? null,
    })),
  };
}

export function plainCve(cve: Cve): Cve {
  return {
    ...cve,
    titleTr: opt(cve.titleTr) ?? null,
    summaryTr: opt(cve.summaryTr) ?? null,
    actionsTr: list(cve.actionsTr) as string[],
    versions: list(cve.versions) as string[],
    ...(cve.descriptionTr !== undefined ? { descriptionTr: opt(cve.descriptionTr) } : {}),
    ...(cve.bulletin ? { bulletin: deep(cve.bulletin) } : {}),
  };
}

/** Veri dosyaları: CVE bülteni ve diğer kayıtların Türkçe özeti (summaryTr). */
export function plainHub(hub: HubState): HubState {
  const summary = <T extends { summaryTr?: string | null }>(x: T): T => ('summaryTr' in x ? { ...x, summaryTr: opt(x.summaryTr) } : x);
  return {
    releases: hub.releases,
    cves: hub.cves.map(plainCve),
    datasets: hub.datasets.map(summary),
    incidents: hub.incidents,
    games: hub.games.map(summary),
  };
}

/** Haftalık özet: alan kutuları ve gündem konuları (anahtarlar "alan/alt başlık" kimliğidir, değişmez). */
export function plainWeekly(weekly: Weekly): Weekly {
  return {
    ...weekly,
    areas: Object.fromEntries(
      Object.entries(weekly.areas).map(([k, b]) => [k, b ? { ...b, badge: plainTr(b.badge), detail: plainTr(b.detail) } : b]),
    ) as Weekly['areas'],
    topics: Object.fromEntries(Object.entries(weekly.topics).map(([k, v]) => [k, typeof v === 'string' ? plainTr(v) : v])),
  };
}

export function plainMeta(meta: Meta): Meta {
  return {
    ...meta,
    translator: { ...meta.translator, note: opt(meta.translator.note) ?? null },
    editor: { ...meta.editor, note: opt(meta.editor.note) ?? null },
    ...(meta.extras ? { extras: { ...meta.extras, note: opt(meta.extras.note) ?? null } } : {}),
  };
}
