import assert from 'node:assert/strict';
import { mkdtemp, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { carryCve, translateCves } from '../src/alerts.ts';
import { classifyAreaExcept, enforceCyberArea, isCyberSecurity } from '../src/areas.ts';
import { collectHub, emptyHub, EXTRAS_SCHEMA, looksTurkish, writeExtras, type HubFetchers } from '../src/hub.ts';
import type { LlmClient, LlmRequest } from '../src/llm.ts';
import { FEEDS, GENERAL_SOURCE_IDS } from '../src/sources/feeds.ts';
import { cleanVersion, RELEASE_PROJECTS } from '../src/sources/releases.ts';
import { incidentStatus, type Cve } from '../src/sources/trackers.ts';
import { ARCHIVE_DAYS, escapeHtml, sharePage, shareUrl, stripMarks, updateArchive, writeArchive } from '../src/share.ts';
import type { NewsItem, SourceStatus, State } from '../src/types.ts';

const NOW = new Date('2026-12-04T10:00:00.000Z');

function news(id: string, overrides: Partial<NewsItem> = {}): NewsItem {
  return {
    id,
    url: `https://example.com/${id}`,
    sourceId: 'bleepingcomputer',
    sourceName: 'BleepingComputer',
    sourceKind: 'news',
    publishedAt: '2026-12-03T08:00:00.000Z',
    firstSeenAt: '2026-12-03T09:00:00.000Z',
    titleOriginal: 'Critical vulnerability in Example Server',
    excerptOriginal: 'Attackers exploit a flaw.',
    titleTr: 'Example Server’da kritik güvenlik açığı',
    summaryTr: 'Saldırganlar açığı kullanıyor.',
    category: 'security',
    area: 'security',
    subtopic: 'CVE & Exploit',
    subtopicVersion: 0,
    format: 'news',
    tags: [],
    translated: true,
    points: null,
    comments: null,
    discussionUrl: null,
    imageUrl: 'https://example.com/a.jpg',
    article: null,
    story: null,
    content: {
      basis: 'full',
      simple: { overview: 'Özet [[rce|uzaktan kod çalıştırma]] açığını anlatıyor <b>güvenle</b>.', sections: [] },
      technical: null,
      background: 'Arka plan.',
      terms: {},
    },
    topics: [],
    importance: 4,
    readingMinutes: 3,
    writer: 'ai',
    writerVersion: 4,
    hidden: false,
    ...overrides,
  } as NewsItem;
}

describe('siber güvenlik alanı', () => {
  it('yalnızca siber güvenliğe özgü ifadeleri kabul eder', () => {
    assert.equal(isCyberSecurity('Hackers exploit zero-day in VPN appliances'), true);
    assert.equal(isCyberSecurity('Fidye yazılımı çetesi hastaneyi hedef aldı'), true);
    assert.equal(isCyberSecurity("Here's what we know about China's recent test of a space weapon"), false);
    assert.equal(isCyberSecurity('Court forces Kalshi to stop offering underage sports gambling'), false);
    assert.equal(isCyberSecurity('iPhone 18 design leaked ahead of launch'), false);
  });

  it('siber olmayan haberi başka alana taşır ya da gösterilmez yapar', () => {
    const chip = { titleOriginal: 'Nvidia CEO faces Senate over China GPU chip sales', excerptOriginal: 'Export rules for AI chips.' };
    assert.notEqual(enforceCyberArea('security', chip), 'security');
    assert.equal(enforceCyberArea('security', { titleOriginal: 'Army detonation did not spread lead', excerptOriginal: '' }), null);
    assert.equal(enforceCyberArea('security', { titleOriginal: 'Ransomware hits retailer', excerptOriginal: '' }), 'security');
    assert.equal(enforceCyberArea('ai', { titleOriginal: 'Anything', excerptOriginal: '' }), 'ai');
    assert.equal(classifyAreaExcept('Kubernetes 1.36 released', 'Kubernetes release', 'security'), 'cloud');
  });
});

describe('kaynaklar ve sürümler', () => {
  it('kaynak ve proje kimlikleri benzersiz, her alanda yeterli kaynak var', () => {
    const ids = FEEDS.map((f) => f.id);
    assert.equal(new Set(ids).size, ids.length);
    const projects = RELEASE_PROJECTS.map((p) => p.id);
    assert.equal(new Set(projects).size, projects.length);
    for (const area of ['ai', 'security', 'software', 'mobile', 'embedded', 'cloud', 'data', 'gamedev', 'os', 'network', 'programming', 'business']) {
      const count = FEEDS.filter((f) => f.area === area && !GENERAL_SOURCE_IDS.has(f.id)).length;
      assert.ok(count >= 9, `${area} alanında yalnızca ${count} kaynak var`);
    }
    for (const p of RELEASE_PROJECTS) assert.ok(p.repo || p.eol || p.custom, `${p.id} için kaynak yok`);
  });

  it('sürüm etiketlerini sadeleştirir', () => {
    assert.equal(cleanVersion('v1.34.2'), '1.34.2');
    assert.equal(cleanVersion('py-1.33.1'), '1.33.1');
    assert.equal(cleanVersion('apache-arrow-21.0.0'), '21.0.0');
    assert.equal(cleanVersion('langgraph==1.0.2'), '1.0.2');
    assert.equal(cleanVersion('4.5-stable'), '4.5');
    assert.equal(cleanVersion('swift-6.2-RELEASE'), '6.2');
  });

  it('durum sayfası kaydının son durumunu okur', () => {
    assert.equal(incidentStatus('Incident with Actions', 'Dec 3, 18:05 UTC Resolved - This incident has been resolved.'), 'resolved');
    assert.equal(incidentStatus('Disruption with some services', 'Dec 3, 18:05 UTC Investigating - We are investigating.'), 'ongoing');
    assert.equal(incidentStatus('RESOLVED: Cloud SQL errors', ''), 'resolved');
    assert.equal(incidentStatus('Scheduled maintenance', 'Scheduled - Planned work.'), 'maintenance');
  });
});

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

function cve(id: string, extra: Partial<Cve> = {}): Cve {
  return {
    id,
    publishedAt: '2026-12-03T02:00:00.000Z',
    score: 9.8,
    severity: 'CRITICAL',
    vector: null,
    cwes: [],
    vendor: null,
    product: null,
    descriptionOriginal: 'Remote code execution in Example.',
    titleTr: null,
    summaryTr: null,
    url: `https://nvd.nist.gov/vuln/detail/${id}`,
    kev: false,
    actionsTr: [],
    kevDueDate: null,
    ransomware: false,
    source: null,
    title: null,
    versions: [],
    fixedVersion: null,
    advisoryUrl: null,
    patch: false,
    enriched: false,
    ...extra,
  };
}

const emptyState = (): State => ({ news: [], models: [], papers: [], repos: [], security: [] });

describe('bülten çevirisi', () => {
  it('7.0+ açıkların açıklamasını önem sırasıyla toplu çevirir, çevrilmişi yeniden istemez ve sonraki yayına taşır', async () => {
    const list = [
      cve('CVE-2026-10', { score: 7.5 }),
      cve('CVE-2026-11', { score: 9.8, kev: true }),
      cve('CVE-2026-12', { score: 5.0 }),
    ];
    const llm = fakeLlm((request) => ({
      items: [...request.user.matchAll(/<kayit id="(CVE-[^"]+)">/g)].map((m) => ({
        id: m[1]!.toLowerCase(),
        name: 'örnek ürün uzaktan kod çalıştırma açığı',
        description: 'Örnek üründe uzaktan kod çalıştırılmasına yol açan güvenlik açığı.',
      })),
    }));
    assert.equal(await translateCves(list, llm.client, { maxRequests: 2 }), 2);
    assert.equal(llm.requests.length, 1);
    assert.match(llm.requests[0]!.user, /^<kayit id="CVE-2026-11">[\s\S]*<kayit id="CVE-2026-10">/, 'KEV önce');
    assert.doesNotMatch(llm.requests[0]!.user, /CVE-2026-12/, '7.0 altı çevrilmez');
    assert.equal(list[0]!.descriptionTr, 'Örnek üründe uzaktan kod çalıştırılmasına yol açan güvenlik açığı.');
    assert.equal(list[0]!.titleTr, 'Örnek ürün uzaktan kod çalıştırma açığı');
    assert.equal(await translateCves(list, llm.client, { maxRequests: 2 }), 0);
    assert.equal(llm.requests.length, 1, 'çevrilmiş açık yeniden istenmez');
    const carried = carryCve(cve('CVE-2026-10', { score: 7.5 }), list[0]);
    assert.equal(carried.descriptionTr, list[0]!.descriptionTr);
    const changed = carryCve(cve('CVE-2026-10', { descriptionOriginal: 'Updated text.' }), list[0]);
    assert.equal(changed.descriptionTr, undefined, 'açıklama değişince yeniden çevrilir');
  });
});

describe('veri sekmeleri', () => {
  it('okunamayan kaynakta önceki kayıtları korur, CVE çevirisini taşır ve KEV işaretler', async () => {
    const previous = emptyHub();
    previous.releases = [{ id: 'react', name: 'React', area: 'software', subtopic: 'Frontend', desc: 'x', version: '19.0.0', title: null, publishedAt: '2026-11-01T00:00:00.000Z', url: 'u', source: 'github' }];
    previous.cves = [cve('CVE-2026-1', { titleTr: 'Örnek: uzaktan kod çalıştırma', summaryTr: 'Açıklama.' })];
    const fetchers: HubFetchers = {
      release: async (id) => {
        if (id === 'react') throw new Error('HTTP 502');
        return null;
      },
      cves: async () => [cve('CVE-2026-1'), cve('CVE-2026-2')],
      datasets: async () => {
        throw new Error('HTTP 500');
      },
      incidents: async () => ({ items: [], failed: [] }),
      games: async () => {
        throw new Error('HTTP 503');
      },
    };
    const state = emptyState();
    state.security = [{ cveId: 'CVE-2026-2' } as State['security'][number]];
    const statuses: SourceStatus[] = [];
    const hub = await collectHub(fetchers, previous, state, NOW, statuses);
    assert.equal(hub.releases.find((r) => r.id === 'react')?.version, '19.0.0', 'okunamayan proje önceki sürümüyle kalır');
    assert.equal(hub.cves.find((c) => c.id === 'CVE-2026-1')?.titleTr, 'Örnek: uzaktan kod çalıştırma');
    assert.equal(hub.cves.find((c) => c.id === 'CVE-2026-2')?.kev, true);
    assert.equal(statuses.find((s) => s.id === 'hf-datasets')?.ok, false);
  });

  it('bülten kayıtlarını CVE.org bilgileriyle zenginleştirir, okunmuşları yeniden sormaz', async () => {
    const previous = emptyHub();
    previous.cves = [cve('CVE-2026-1', { enriched: true, vendor: 'Microsoft', product: 'IIS', fixedVersion: '10.0.1', patch: true })];
    const asked: string[] = [];
    const fetchers: HubFetchers = {
      release: async () => null,
      cves: async () => [cve('CVE-2026-1'), cve('CVE-2026-2', { score: 7.5, source: 'secure@microsoft.com' })],
      cveRecord: async (id) => {
        asked.push(id);
        return { assigner: 'microsoft', title: 'ASP.NET RCE', description: 'x', vendor: 'Microsoft', product: 'ASP.NET', versions: ['8.0 – 8.0.11 öncesi'], fixedVersion: '8.0.11', advisoryUrl: 'https://msrc.microsoft.com/x', patch: true };
      },
      datasets: async () => [],
      incidents: async () => ({ items: [], failed: [] }),
      games: async () => [],
    };
    const state = emptyState();
    state.security = [{ cveId: 'CVE-2026-2', dueDate: '2026-12-20', ransomware: true, actionOriginal: 'Apply mitigations per vendor instructions.' } as State['security'][number]];
    const hub = await collectHub(fetchers, previous, state, NOW, []);
    assert.deepEqual(asked, ['CVE-2026-2'], 'önceki yayında okunmuş kayıt yeniden sorulmaz');
    const one = hub.cves.find((c) => c.id === 'CVE-2026-1')!;
    assert.equal(one.product, 'IIS');
    assert.equal(one.fixedVersion, '10.0.1');
    const two = hub.cves.find((c) => c.id === 'CVE-2026-2')!;
    assert.equal(two.enriched, true);
    assert.equal(two.product, 'ASP.NET');
    assert.equal(two.kevDueDate, '2026-12-20');
    assert.equal(two.ransomware, true);
    assert.equal(two.patch, true);
    // Bülten metni: üretici bilinen kayıtta mail üslubunda giriş, bilinmeyende genel giriş.
    assert.match(two.bulletin!.intro, /^Microsoft tarafından .* tarihinde, Microsoft ASP\.NET ürününü etkileyen CVE-2026-2 kimlikli yüksek bir güvenlik açığı duyurulmuştur\./);
    assert.match(two.bulletin!.intro, /aktif olarak kullanıldığını doğrulamış/);
    assert.ok(two.bulletin!.actions.some((a) => a.includes('8.0.11')));
    assert.ok(two.bulletin!.actions.every((a) => !/[,.]$/.test(a)));
    const bare = hub.cves.find((c) => c.id === 'CVE-2026-1')!;
    assert.ok(bare.bulletin!.name.length > 0);
  });

  it('yapay zekâ yalnızca haberler için çalışır: veri kayıtlarına metin yazılmaz, istek sınırında durulur', async () => {
    const hub = emptyHub();
    hub.cves = [cve('CVE-2026-1'), cve('CVE-2026-2')];
    hub.incidents = [{ id: 'i1', provider: 'GitHub', title: 'Incident with Actions', titleTr: null, status: 'resolved', startedAt: NOW.toISOString(), url: 'u' }];
    const state = emptyState();
    state.security = [{ id: 'kev-1', cveId: 'CVE-2026-9', translated: false, nameTr: null, descriptionTr: null } as unknown as State['security'][number]];
    const quiet = fakeLlm(() => ({ items: [] }));
    const summary = await writeExtras(state, quiet.client, { maxRequests: 5 });
    assert.equal(quiet.requests.length, 0, 'denetlenecek haber yoksa istek yapılmaz');
    assert.equal(summary.pending, 0);
    assert.equal(hub.cves[0]!.summaryTr, null);
    assert.equal(hub.incidents[0]!.titleTr, null);

    const limited = fakeLlm((request) => {
      assert.equal(request.schema, EXTRAS_SCHEMA);
      assert.doesNotMatch(request.user, /CVE-2026|Incident with Actions/);
      return { items: [] };
    });
    const many = emptyState();
    many.news = Array.from({ length: 70 }, (_, i) => news(`n${i}`, { subtopicVersion: 0 }));
    await writeExtras(many, limited.client, { maxRequests: 2 });
    assert.equal(limited.requests.length, 2);
    assert.equal(looksTurkish('Çok kısa'), true);
  });
});

describe('paylaşım sayfaları ve arşiv', () => {
  it('arşive okunabilir haberleri ekler, gizleneni çıkarır, eskileri düşürür', () => {
    const previous = new Map<string, NewsItem>([
      ['eski', news('eski', { publishedAt: new Date(NOW.getTime() - (ARCHIVE_DAYS + 1) * 86_400_000).toISOString() })],
      ['dusen', news('dusen', { publishedAt: '2026-11-28T08:00:00.000Z' })],
      ['gizlenen', news('gizlenen')],
    ]);
    const current = [news('yeni'), news('gizlenen', { hidden: true }), news('yazilmamis', { content: null })];
    const ids = updateArchive(previous, current, NOW).map((n) => n.id).sort();
    assert.deepEqual(ids, ['dusen', 'yeni'], 'akıştan düşen haber arşivde kalır; gizlenen, yazılmamış ve eski haber çıkar');
  });

  it('sayfada özet, uygulama düğmeleri ve Open Graph etiketleri var; metin kaçışlanır', async () => {
    const options = { siteUrl: 'https://kullanici.github.io/techpulse/', apkUrl: 'https://example.com/TechPulse.apk' };
    const html = sharePage(news('abc', { titleTr: 'Başlık <script>' }), options);
    assert.match(html, /<meta property="og:title" content="Başlık &lt;script&gt;">/);
    assert.match(html, /og:image" content="https:\/\/example.com\/a.jpg"/);
    assert.match(html, /uzaktan kod çalıştırma açığını anlatıyor &lt;b&gt;güvenle&lt;\/b&gt;/);
    assert.match(html, /intent:\/\/h\/abc#Intent;scheme=techpulse;package=com\.techpulse\.techpulse;S\.browser_fallback_url=https%3A%2F%2Fexample\.com%2FTechPulse\.apk;end/);
    assert.match(html, /Uygulamayı indir \(Android\)/);
    assert.equal(shareUrl(options.siteUrl, 'abc'), 'https://kullanici.github.io/techpulse/h/abc');
    assert.equal(stripMarks('a [[k|b]] c'), 'a b c');
    assert.equal(escapeHtml(`"'&`), '&quot;&#39;&amp;');

    const out = await mkdtemp(join(tmpdir(), 'tp-share-'));
    await writeArchive(out, [news('abc')], NOW.toISOString(), options);
    const index = JSON.parse(await readFile(join(out, 'v1', 'archive', 'index.json'), 'utf8'));
    assert.equal(index.ids.abc, '2026-12-03');
    const shard = JSON.parse(await readFile(join(out, 'v1', 'archive', '2026-12-03.json'), 'utf8'));
    assert.equal(shard.items[0].id, 'abc');
    assert.match(await readFile(join(out, 'h', 'abc.html'), 'utf8'), /TechPulse/);

    // Akışta olmayan arşiv haberlerinin kartları metinsiz yayımlanır.
    const cardsOut = await mkdtemp(join(tmpdir(), 'tp-cards-'));
    await writeArchive(cardsOut, [news('abc'), news('def', { subtopic: 'CVE ve Exploit' })], NOW.toISOString(), { ...options, inFeed: new Set(['abc']) });
    const cards = JSON.parse(await readFile(join(cardsOut, 'v1', 'archive', 'cards.json'), 'utf8'));
    assert.deepEqual(cards.items.map((c: { id: string }) => c.id), ['def'], 'akıştaki haber kartlara girmez');
    assert.equal(cards.items[0].content, null);
    assert.equal(cards.items[0].archived, true);
    assert.equal(cards.items[0].subtopic, 'CVE ve Exploit');
    assert.equal(cards.items[0].titleTr, 'Example Server’da kritik güvenlik açığı');
    assert.equal(cards.items[0].excerptOriginal, undefined);
  });
});
