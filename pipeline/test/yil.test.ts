import assert from 'node:assert/strict';
import { mkdtemp, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import type { NewsItem } from '../src/types.ts';
import { loadMonthCards, updateMonthCards, writeMonthCards, YEAR_DAYS } from '../src/yearcards.ts';

const NOW = new Date('2026-12-08T10:00:00.000Z');

function news(id: string, publishedAt: string, overrides: Partial<NewsItem> = {}): NewsItem {
  return {
    id, url: `https://example.com/${id}`, sourceId: 'bleepingcomputer', sourceName: 'BleepingComputer', sourceKind: 'news',
    publishedAt, firstSeenAt: publishedAt, titleOriginal: 'Title', excerptOriginal: 'Excerpt', titleTr: 'Başlık', summaryTr: 'Özet',
    category: 'security', area: 'security', subtopic: 'CVE ve Exploit', subtopicVersion: 4, format: 'news', tags: [], translated: true,
    points: null, comments: null, discussionUrl: null, imageUrl: null, article: null, story: null,
    content: { basis: 'full', simple: { overview: 'Özet.', sections: [] }, technical: null, background: '', terms: {} },
    topics: [], importance: 3, readingMinutes: null, writer: 'ai', writerVersion: 4, hidden: false,
    ...overrides,
  } as NewsItem;
}

describe('yıllık kart arşivi', () => {
  it('aylık dosyalara metinsiz yazılır, sonraki çalışmada korunur; gizlenen ve bir yıldan eski haber düşer', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-yil-'));
    const first = updateMonthCards(new Map(), [news('a', '2026-12-05T08:00:00.000Z'), news('b', '2026-11-12T08:00:00.000Z')], [], NOW);
    await writeMonthCards(out, first, NOW.toISOString());
    const index = JSON.parse(await readFile(join(out, 'v1', 'archive', 'months', 'index.json'), 'utf8'));
    assert.deepEqual(Object.keys(index.months), ['2026-12', '2026-11']);
    const dec = JSON.parse(await readFile(join(out, 'v1', 'archive', 'months', '2026-12.json'), 'utf8'));
    assert.equal(dec.hash, index.months['2026-12']);
    assert.deepEqual(dec.items.map((c: { id: string }) => c.id), ['a']);
    assert.equal(dec.items[0].content, null);
    assert.equal(dec.items[0].archived, true);

    // 30 günlük arşivden düşmüş "b" kartı korunur; akışta gizlenen "a" çıkar.
    const previous = await loadMonthCards({ previousDir: out });
    const later = new Date(NOW.getTime() + 40 * 86_400_000);
    const next = updateMonthCards(previous, [news('c', '2027-01-10T08:00:00.000Z')], [news('a', '2026-12-05T08:00:00.000Z', { hidden: true })], later);
    assert.deepEqual(next.map((c) => c.id), ['c', 'b']);
    const old = updateMonthCards(previous, [], [], new Date(Date.parse('2026-11-12T08:00:00.000Z') + (YEAR_DAYS + 1) * 86_400_000));
    assert.deepEqual(old.map((c) => c.id), ['a'], 'bir yıldan eski kart (b) düşer');

    // Değişmeyen ayın özeti aynı kalır (uygulama önbelleği geçerli).
    const again = await mkdtemp(join(tmpdir(), 'tp-yil-'));
    await writeMonthCards(again, updateMonthCards(previous, [], [], NOW), new Date(NOW.getTime() + 3_600_000).toISOString());
    const index2 = JSON.parse(await readFile(join(again, 'v1', 'archive', 'months', 'index.json'), 'utf8'));
    assert.deepEqual(index2.months, index.months);
  });
});
