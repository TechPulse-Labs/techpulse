import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { AREA_INFO, areaOfSubtopic, classifySubtopic, SUBTOPIC_NAMES } from '../src/areas.ts';
import { cleanTerm } from '../src/content.ts';
import { emptyHub, writeExtras } from '../src/hub.ts';
import type { LlmClient, LlmRequest } from '../src/llm.ts';
import { FEEDS } from '../src/sources/feeds.ts';
import { parseSteamDate } from '../src/sources/games.ts';
import { CVE_QUERIES, severityOf } from '../src/sources/trackers.ts';
import { SUBTOPIC_VERSION, type NewsItem, type State } from '../src/types.ts';
import { upgrade, validate } from '../src/validate.ts';
import { applyNews, NEWS_SCHEMA, type NewsOut } from '../src/writer.ts';

const NOW = new Date('2026-12-04T10:00:00.000Z');

function raw(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id: 'n1',
    url: 'https://example.com/n1',
    sourceId: 'the-decoder',
    sourceName: 'The Decoder',
    sourceKind: 'news',
    publishedAt: '2026-12-03T08:00:00.000Z',
    firstSeenAt: '2026-12-03T09:00:00.000Z',
    titleOriginal: 'Amazon removes unsafe AI toys from its store',
    excerptOriginal: 'The retailer tightened its rules for connected toys.',
    titleTr: 'Amazon güvensiz yapay zekâ oyuncaklarını kaldırdı',
    summaryTr: 'Perakendeci, bağlantılı oyuncak kurallarını sıkılaştırdı.',
    category: 'ai',
    area: 'ai',
    subtopic: 'Modeller',
    tags: [],
    translated: true,
    points: null,
    comments: null,
    discussionUrl: null,
    imageUrl: null,
    article: null,
    story: null,
    content: null,
    topics: [],
    importance: 3,
    readingMinutes: null,
    writer: 'ai',
    writerVersion: 4,
    hidden: false,
    ...overrides,
  };
}

function fakeLlm(reply: (request: LlmRequest) => unknown): { client: LlmClient; requests: LlmRequest[] } {
  const requests: LlmRequest[] = [];
  return {
    requests,
    client: {
      model: 'sahte',
      async complete<T>(request: LlmRequest) {
        requests.push(request);
        return { data: reply(request) as T, usage: { inputTokens: 10, outputTokens: 5 } };
      },
    },
  };
}

describe('alanlar ve alt başlıklar', () => {
  it('alt başlık adları benzersiz; her alan herkesi kapsayacak kadar geniş', () => {
    assert.equal(new Set(SUBTOPIC_NAMES).size, SUBTOPIC_NAMES.length);
    for (const area of AREA_INFO) assert.ok(area.subtopics.length >= 5, area.id);
    assert.equal(areaOfSubtopic('Bilgisayar Donanımı'), 'embedded');
    assert.equal(areaOfSubtopic('Savunma & Havacılık'), 'embedded');
    assert.equal(areaOfSubtopic('Popüler Oyunlar'), 'gamedev');
    assert.equal(areaOfSubtopic('Kriptografi'), 'security');
  });

  it('anahtar kelimeyle alt başlık yalnızca güçlü eşleşmede verilir', () => {
    assert.equal(classifySubtopic('ai', 'Amazon removes unsafe AI toys', 'The models of the toys were...'), null);
    assert.equal(classifySubtopic('ai', 'Qwen 4 arrives with a one million token context window', ''), 'Modeller');
    assert.equal(classifySubtopic('embedded', 'Nvidia GeForce RTX 6090 benchmark leaks', ''), 'Bilgisayar Donanımı');
    assert.equal(classifySubtopic('embedded', 'Baykar unveils new UAV avionics suite', ''), 'Savunma & Havacılık');
  });

  it('denetlenmemiş zayıf alt başlık kaldırılır; denetlenmiş olan korunur; biçim kaynaktan gelir', () => {
    const weak = validate.news([upgrade.news(raw())])[0]!;
    assert.equal(weak.subtopic, null);
    assert.equal(weak.subtopicVersion, 0);
    assert.equal(weak.format, 'news');
    const reviewed = validate.news([upgrade.news(raw({ subtopicVersion: SUBTOPIC_VERSION }))])[0]!;
    assert.equal(reviewed.subtopic, 'Modeller');
    const strong = validate.news([upgrade.news(raw({ titleOriginal: 'Qwen 4 open-weight model released', id: 'n2' }))])[0]!;
    assert.equal(strong.subtopic, 'Modeller');
    const blog = validate.news([upgrade.news(raw({ sourceId: 'martin-fowler', id: 'n3' }))])[0]!;
    assert.equal(blog.format, 'article');
    assert.equal(validate.news([{ ...raw(), subtopicVersion: 0, format: 'blog' }]).length, 0, 'geçersiz biçim yayımlanmaz');
  });

  it('editör alt başlık seçmezse haber yalnızca Tümü’de; yazı biçimi editörden gelir', () => {
    assert.ok((NEWS_SCHEMA.properties.subtopic.enum as readonly string[]).includes(''));
    const item = validate.news([upgrade.news(raw())])[0]! as NewsItem;
    const out: NewsOut = {
      relevant: true,
      area: 'ai',
      subtopic: '',
      format: 'article',
      title: 'Amazon yapay zekâ oyuncaklarını kaldırdı',
      summary: 'Perakendeci güvenlik kurallarını sıkılaştırdı.',
      overview: 'Amazon, güvenlik önlemi olmayan yapay zekâ oyuncaklarını mağazasından kaldırdı.',
      sections: [{ heading: 'Ne değişti', paragraphs: ['Yeni kurallar bağlantılı oyuncakları kapsıyor ve satıcılardan güvenlik belgesi istiyor.'] }],
      background: 'Bağlantılı oyuncaklar uzun süredir gizlilik tartışmalarının konusu.',
      terms: [],
      topics: ['Yapay zekâ'],
      importance: 3,
      imageQuery: 'Amazon',
    };
    assert.equal(applyNews(item, out), true);
    assert.equal(item.subtopic, null);
    assert.equal(item.subtopicVersion, SUBTOPIC_VERSION);
    assert.equal(item.format, 'article');
    const other = validate.news([upgrade.news(raw({ id: 'n4' }))])[0]! as NewsItem;
    assert.equal(applyNews(other, { ...out, subtopic: 'Kriptografi', format: 'news' }), true);
    assert.equal(other.subtopic, null, 'başka alanın alt başlığı kabul edilmez');
    assert.equal(other.format, 'news');
  });

  it('toplu alt başlık denetimi haberi yalnızca anlattığı konuya yerleştirir', async () => {
    const state: State = { news: [], models: [], papers: [], repos: [], security: [] };
    state.news = validate.news([
      upgrade.news(raw({ id: 'a', subtopicVersion: 0 })),
      upgrade.news(raw({ id: 'b', titleOriginal: 'Qwen 4 open-weight model released', titleTr: 'Qwen 4 açık ağırlıklı model olarak yayımlandı' })),
      upgrade.news(raw({ id: 'c', area: 'security', category: 'security', titleOriginal: 'Critical flaw exploited', titleTr: 'Kritik açık istismar ediliyor', subtopicVersion: SUBTOPIC_VERSION, subtopic: 'CVE & Exploit' })),
    ]);
    const { client, requests } = fakeLlm((request) => {
      assert.match(request.user, /Alt başlıklar:/);
      return { items: [{ id: 'a', title: '', summary: '' }, { id: 'b', title: 'Modeller', summary: '' }] };
    });
    await writeExtras(state, emptyHub(), client, { maxRequests: 3, now: NOW });
    assert.equal(requests.length, 1, 'yalnızca denetlenmemiş haberi olan alan istenir');
    const [a, b, c] = state.news;
    assert.equal(a!.subtopic, null);
    assert.equal(a!.subtopicVersion, SUBTOPIC_VERSION);
    assert.equal(b!.subtopic, 'Modeller');
    assert.equal(c!.subtopic, 'CVE & Exploit');
  });
});

describe('yeni veri kaynakları', () => {
  it('her alanda yazı (blog) kaynağı var; biçimler geçerli', () => {
    for (const area of AREA_INFO) {
      assert.ok(FEEDS.some((f) => f.area === area.id && f.format === 'article'), area.id);
    }
    assert.ok(FEEDS.every((f) => f.format === undefined || f.format === 'article' || f.format === 'news'));
    assert.ok(FEEDS.filter((f) => f.area === 'embedded').length >= 25, 'donanım, savunma ve robotik kaynakları');
    assert.ok(FEEDS.filter((f) => f.area === 'gamedev').length >= 15, 'popüler oyun kaynakları');
  });

  it('CVE seviyeleri ve sorguları: kritik, yüksek ve orta', () => {
    assert.deepEqual(CVE_QUERIES.map((q) => q.severity), ['CRITICAL', 'HIGH', 'MEDIUM']);
    assert.equal(severityOf(9), 'CRITICAL');
    assert.equal(severityOf(8.9), 'HIGH');
    assert.equal(severityOf(4), 'MEDIUM');
    assert.equal(severityOf(3.9), 'LOW');
  });

  it('Steam tarihleri Türkçe ve İngilizce okunur', () => {
    assert.equal(parseSteamDate('21 Ağu 2012'), '2012-08-21T00:00:00.000Z');
    assert.equal(parseSteamDate('Aug 21, 2012'), '2012-08-21T00:00:00.000Z');
    assert.equal(parseSteamDate('3 Ara 2026'), '2026-12-03T00:00:00.000Z');
    assert.equal(parseSteamDate('Yakında'), null);
    assert.equal(parseSteamDate(undefined), null);
  });

  it('kavram kartında Türkçe karşılık yalnızca farklıysa saklanır', () => {
    const withTr = cleanTerm({ key: 'hardening', tag: 'güvenlik', title: 'Hardening', desc: 'Sistemi sıkılaştırma.', example: '', tr: 'sıkılaştırma' });
    assert.equal(withTr?.term.tr, 'sıkılaştırma');
    const same = cleanTerm({ key: 'x', tag: 'a', title: 'Sıkılaştırma', desc: 'Açıklama.', example: '', tr: 'sıkılaştırma' });
    assert.equal(same?.term.tr, undefined);
  });
});

describe('Haber sınırı', () => {
  it('yeni kaynakların yazılmamış haberleri okunan haberleri listeden itmez', async () => {
    const { mergeNews, NEWS_CAP, NEWS_PENDING_CAP } = await import('../src/merge.ts');
    const written = upgrade.news(raw({ id: 'yazili', publishedAt: '2026-12-01T08:00:00.000Z', content: { lead: 'x', sections: [] } })) as NewsItem;
    const fresh = Array.from({ length: NEWS_CAP + NEWS_PENDING_CAP + 20 }, (_, k) => ({
      id: `ham${k}`,
      url: `https://example.com/ham${k}`,
      sourceId: 'the-decoder',
      title: `Yeni haber ${k}`,
      excerpt: 'Kısa özet.',
      publishedAt: new Date(NOW.getTime() - k * 60_000).toISOString(),
    }));
    const merged = mergeNews([written], fresh as never, NOW);
    assert.ok(merged.some((n) => n.id === 'yazili'), 'yazılmış haber korunmalı');
    assert.equal(merged.filter((n) => n.content === null && !n.hidden).length, NEWS_PENDING_CAP);
    for (let k = 1; k < merged.length; k++) assert.ok(Date.parse(merged[k - 1]!.publishedAt) >= Date.parse(merged[k]!.publishedAt));
  });
});
