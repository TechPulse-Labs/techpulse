import assert from 'node:assert/strict';
import { mkdtemp, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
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
    for (const area of ['ai', 'security', 'software', 'mobile', 'embedded', 'cloud', 'data', 'gamedev']) {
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
    ...extra,
  };
}

const emptyState = (): State => ({ news: [], models: [], papers: [], repos: [], security: [] });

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

  it('kısa Türkçe metinleri toplu yazar, Türkçe harfsiz yanıtı almaz ve sınırda durur', async () => {
    const hub = emptyHub();
    hub.cves = [cve('CVE-2026-1'), cve('CVE-2026-2')];
    hub.incidents = [{ id: 'i1', provider: 'GitHub', title: 'Incident with Actions', titleTr: null, status: 'resolved', startedAt: NOW.toISOString(), url: 'u' }];
    const { client, requests } = fakeLlm((request) => {
      assert.equal(request.schema, EXTRAS_SCHEMA);
      if (request.user.includes('CVE-2026-1')) {
        return {
          items: [
            { id: 'CVE-2026-1', title: 'Example: uzaktan kod çalıştırma', summary: 'Kimlik doğrulaması olmadan sunucuda kod çalıştırılabiliyor.' },
            { id: 'CVE-2026-2', title: 'Example remote code', summary: 'An attacker can run arbitrary code on the server without authentication.' },
            { id: 'baska', title: 'x', summary: 'y' },
          ],
        };
      }
      return { items: [{ id: 'i1', title: 'GitHub Actions’ta kesinti', summary: '' }] };
    });
    const summary = await writeExtras(emptyState(), hub, client, { maxRequests: 5, now: NOW });
    assert.equal(hub.cves[0]!.titleTr, 'Example: uzaktan kod çalıştırma');
    assert.equal(hub.cves[1]!.summaryTr, null, 'Türkçe harfsiz yanıt alınmaz');
    assert.equal(hub.incidents[0]!.titleTr, 'GitHub Actions’ta kesinti');
    assert.equal(summary.written, 2);
    assert.equal(requests.length, 2);

    const limited = fakeLlm(() => ({ items: [] }));
    const hub2 = emptyHub();
    hub2.cves = Array.from({ length: 30 }, (_, i) => cve(`CVE-2026-${i}`));
    await writeExtras(emptyState(), hub2, limited.client, { maxRequests: 2, now: NOW });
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
  });
});
