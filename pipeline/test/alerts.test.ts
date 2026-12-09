import assert from 'node:assert/strict';
import { mkdtemp, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { addSecurityAlerts, ALERT_SCHEMA, alertId, CVE_TRANSLATE_SCHEMA, isAlert, parseCveRecord, type CveRecord } from '../src/alerts.ts';
import type { LlmClient, LlmRequest } from '../src/llm.ts';
import { runPipeline } from '../src/pipeline.ts';
import { parseKev } from '../src/sources/kev.ts';
import type { Cve } from '../src/sources/trackers.ts';
import type { Envelope, NewsItem, State } from '../src/types.ts';
import { validate } from '../src/validate.ts';
import { needsNews } from '../src/writer.ts';
import { fakeEditor, fetchers, fixture, NOW } from './support.ts';

const exchangeRecord = {
  cveMetadata: { assignerShortName: 'microsoft' },
  containers: {
    cna: {
      title: 'Microsoft Exchange Server Remote Code Execution Vulnerability',
      descriptions: [{ lang: 'en', value: 'Deserialization of untrusted data in Microsoft Exchange Server allows an unauthorized attacker to execute code over a network.' }],
      affected: [
        {
          vendor: 'Microsoft',
          product: 'Microsoft Exchange Server 2019 Cumulative Update 15',
          versions: [{ version: '15.02.0', lessThan: '15.02.1748.039', status: 'affected' }],
        },
      ],
      references: [
        { url: 'https://example.org/writeup', tags: ['technical-description'] },
        { url: 'https://msrc.microsoft.com/update-guide/vulnerability/CVE-2026-30001', tags: ['vendor-advisory'] },
      ],
    },
  },
};

const routerRecord = {
  cveMetadata: { assignerShortName: 'VulDB' },
  containers: {
    cna: {
      title: 'Edimax BR-6208AC formDNSProxyrules stack-based overflow',
      descriptions: [{ lang: 'en', value: 'A vulnerability has been found in Edimax BR-6208AC 1.03.' }],
      affected: [{ vendor: 'Edimax', product: 'BR-6208AC', versions: [{ version: '1.03', status: 'affected' }] }],
      references: [{ url: 'https://vuldb.com/vuln/1', tags: ['vdb-entry'] }],
    },
  },
};

const records: Record<string, unknown> = { 'CVE-2026-30001': exchangeRecord, 'CVE-2026-30002': routerRecord };
const fetchRecord = async (id: string): Promise<CveRecord> => {
  const json = records[id];
  if (!json) throw new Error('HTTP 404');
  return parseCveRecord(json as never);
};

function cve(id: string, score: number, hoursAgo: number): Cve {
  return {
    id,
    publishedAt: new Date(NOW.getTime() - hoursAgo * 3_600_000).toISOString(),
    score,
    severity: score >= 9 ? 'CRITICAL' : 'HIGH',
    vector: 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H',
    cwes: ['CWE-502'],
    vendor: null,
    product: null,
    descriptionOriginal: 'Original NVD description.',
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
  };
}

const CVES = [
  cve('CVE-2026-30001', 9.8, 5), // Exchange: uyarı olur
  cve('CVE-2026-30002', 9.9, 4), // VulDB: elenir
  cve('CVE-2026-30003', 7.5, 3), // kritik değil
  cve('CVE-2026-30004', 9.1, 24 * 5), // eski
];

function emptyState(): State {
  return { news: [], models: [], papers: [], repos: [], security: parseKev(JSON.parse(fixture('kev.json'))) };
}

function fakeAlertWriter() {
  const requests: LlmRequest[] = [];
  const client: LlmClient = {
    model: 'test/alerts',
    async complete<T>(request: LlmRequest) {
      requests.push(request);
      assert.equal(request.schema, ALERT_SCHEMA);
      const ids = [...request.user.matchAll(/^### (CVE-\S+)/gm)].map((m) => m[1]);
      const items = ids.map((id) => ({
        id: id.toLowerCase(),
        name: 'exchange Server uzaktan kod çalıştırma açığı',
        summary: 'Microsoft tarafından duyurulan açık, saldırganın sunucuda kod çalıştırmasına olanak tanıyabilmektedir.',
        explanation: 'Güvenilmeyen veri işlenirken denetim yapılmıyor.',
        actions: ['- İlgili güvenlik güncellemelerinin gecikmeden uygulanması', '2. İnternete açık sunuculara öncelik verilmesi'],
      }));
      return { data: { items } as T, usage: { inputTokens: 100, outputTokens: 100 } };
    },
  };
  return { client, requests };
}

describe('güvenlik açığı uyarıları', () => {
  it('CVE.org kaydından etkilenen sürümleri, düzeltilmiş sürümü ve üretici duyurusunu okur', () => {
    const r = parseCveRecord(exchangeRecord as never);
    assert.equal(r.vendor, 'Microsoft');
    assert.deepEqual(r.versions, ['15.02.0 – 15.02.1748.039 öncesi']);
    assert.equal(r.fixedVersion, '15.02.1748.039');
    assert.equal(r.advisoryUrl, 'https://msrc.microsoft.com/update-guide/vulnerability/CVE-2026-30001');
    assert.equal(r.patch, true);
    assert.equal(parseCveRecord(routerRecord as never).patch, false);
  });

  it('yapay zekâ olmadan kalıp metinle KEV ve kritik NVD uyarılarını ekler', async () => {
    const state = emptyState();
    const added = await addSecurityAlerts(state, { cves: CVES, kev: state.security, now: NOW, llm: null, fetchRecord });
    const ids = state.news.map((n) => n.id).sort();
    // KEV fixture: CVE-2026-11111 (20 Kasım) ve CVE-2026-22222 (24 Kasım) son 7 günde; NVD'den yalnızca Exchange.
    assert.deepEqual(ids, [alertId('CVE-2026-11111'), alertId('CVE-2026-22222'), alertId('CVE-2026-30001')].sort());
    assert.equal(added, 3);
    assert.ok(state.news.every(isAlert));
    assert.ok(state.news.every((n) => !needsNews(n)), 'editör uyarıları yazmaz');
    assert.equal(validate.news(state.news).length, 3, 'şemaya uyar');

    const exchange = state.news.find((n) => n.id === alertId('CVE-2026-30001'))!;
    assert.equal(exchange.area, 'security');
    assert.equal(exchange.subtopic, 'CVE ve Exploit');
    assert.equal(exchange.sourceName, 'NVD');
    assert.equal(exchange.url, 'https://nvd.nist.gov/vuln/detail/CVE-2026-30001');
    assert.equal(
      exchange.titleTr,
      'Kritik Güvenlik Uyarısı | Microsoft Exchange Server 2019 Cumulative Update 15 uzaktan kod çalıştırma açığı (CVE-2026-30001)',
    );
    assert.ok(exchange.tags.includes('kalıp'));
    // Giriş paragrafı bülten üslubunda.
    assert.match(
      exchange.content!.simple.overview,
      /^Microsoft tarafından 25 Kasım 2026 tarihinde, Microsoft Exchange Server 2019 Cumulative Update 15 ürününü etkileyen CVE-2026-30001 kimlikli kritik bir güvenlik açığı duyurulmuştur\. CVSS 9\.8\/10 risk puanına sahip bu açık, saldırganların ağ üzerinden, uzaktan, kimlik doğrulaması gerekmeden, kullanıcı etkileşimi olmadan uzaktan kod çalıştırmasına olanak tanıyabilmektedir\.$/,
    );
    const sections = Object.fromEntries(exchange.content!.simple.sections.map((s) => [s.heading, s.paragraphs.join('\n')]));
    assert.deepEqual(Object.keys(sections), ['Açık Bilgileri', 'Önerilen Önlemler', 'Teknik Ayrıntılar']);
    assert.match(sections['Açık Bilgileri'], /^CVE Kodu: CVE-2026-30001\nAçık Adı: Microsoft Exchange/);
    assert.match(sections['Açık Bilgileri'], /Risk Seviyesi: Kritik \(\[\[cvss\|CVSS\]\] 9\.8\/10\)/);
    assert.match(sections['Açık Bilgileri'], /Etkilenen Sürümler: 15\.02\.0 – 15\.02\.1748\.039 öncesi/);
    assert.match(sections['Açık Bilgileri'], /Güvenlik Yaması: Yayımlandı \(düzeltilmiş sürüm: 15\.02\.1748\.039\)/);
    assert.match(sections['Önerilen Önlemler'], /• Ürünün gecikmeden 15\.02\.1748\.039 ya da daha yeni bir sürüme güncellenmesi,/);
    assert.match(sections['Önerilen Önlemler'], /İnternet erişimine açık sunuculara öncelik verilmesi/);
    assert.match(sections['Önerilen Önlemler'], /Sistem ve güvenlik kayıtlarının olası saldırı girişimlerine karşı incelenmesi\.$/);
    assert.match(sections['Teknik Ayrıntılar'], /CWE-502 \(güvenilmeyen verinin serileştirmeden çıkarılması\)/);
    assert.match(sections['Teknik Ayrıntılar'], /msrc\.microsoft\.com/);
    assert.match(sections['Teknik Ayrıntılar'], /özgün açıklama \(İngilizce\): Deserialization/);
    assert.ok(exchange.content!.terms['cvss']);

    const fortinet = state.news.find((n) => n.id === alertId('CVE-2026-22222'))!;
    assert.equal(fortinet.sourceName, 'CISA KEV');
    assert.match(fortinet.titleTr!, /^Aktif İstismar Uyarısı \| Fortinet FortiOS/);
    assert.match(fortinet.content!.simple.overview, /aktif olarak kullanıldığını doğrulamış/);
    const kevText = fortinet.content!.simple.sections.map((s) => s.paragraphs.join(' ')).join(' ');
    assert.match(kevText, /Aktif İstismar: Evet \(\[\[kev\|CISA KEV\]\], 24 Kasım 2026\)/);
    assert.match(kevText, /fidye yazılımı/);
    assert.match(kevText, /15 Aralık 2026 tarihine kadar/);
  });

  it('Türkçe metni toplu istekle yazdırır, yazılmış uyarıyı tekrar istemez, KEV’e giren açığı yeniler', async () => {
    const state = emptyState();
    const writer = fakeAlertWriter();
    await addSecurityAlerts(state, { cves: CVES, kev: state.security, now: NOW, llm: writer.client, fetchRecord });
    assert.equal(writer.requests.length, 1, 'tek toplu istek');
    const exchange = state.news.find((n) => n.id === alertId('CVE-2026-30001'))!;
    assert.equal(exchange.writer, 'ai');
    assert.equal(exchange.titleTr, 'Kritik Güvenlik Uyarısı | Exchange Server uzaktan kod çalıştırma açığı (CVE-2026-30001)');
    const steps = exchange.content!.simple.sections.find((s) => s.heading === 'Önerilen Önlemler')!.paragraphs;
    assert.deepEqual(steps, ['• İlgili güvenlik güncellemelerinin gecikmeden uygulanması', '• İnternete açık sunuculara öncelik verilmesi']);
    assert.doesNotMatch(JSON.stringify(exchange.content), /özgün açıklama/);
    // Yazılan metin bülten kaydına da işlenir.
    const bulletin = CVES.find((c) => c.id === 'CVE-2026-30001')!;
    assert.equal(bulletin.titleTr, 'Exchange Server uzaktan kod çalıştırma açığı');
    assert.equal(bulletin.actionsTr.length, 2);

    const again = fakeAlertWriter();
    assert.equal(await addSecurityAlerts(state, { cves: CVES, kev: state.security, now: NOW, llm: again.client, fetchRecord }), 0);
    assert.equal(again.requests.length, 0);

    // Exchange açığı KEV'e girdi: uyarı aktif istismar uyarısına dönüşür, ilk görülme zamanı korunur.
    const firstSeen = exchange.firstSeenAt;
    const kev = [
      ...state.security,
      { ...state.security[0], id: 'CVE-2026-30001', cveId: 'CVE-2026-30001', vendor: 'Microsoft', product: 'Exchange Server', nameOriginal: 'Microsoft Exchange Server Deserialization Vulnerability', dateAdded: '2026-11-25' },
    ];
    const later = new Date(NOW.getTime() + 3_600_000);
    await addSecurityAlerts(state, { cves: CVES, kev, now: later, llm: null, fetchRecord });
    const upgraded = state.news.filter((n) => n.id === alertId('CVE-2026-30001'));
    assert.equal(upgraded.length, 1);
    assert.equal(upgraded[0].sourceName, 'CISA KEV');
    assert.ok(upgraded[0].tags.includes('KEV'));
    assert.equal(upgraded[0].firstSeenAt, firstSeen);
  });

  it('büyük üreticilerin hesapsız uzaktan açıklarını önce alır, VulDB kayıtlarını CVE.org’a sormadan eler', async () => {
    const asked: string[] = [];
    const record = (vendor: string, product: string) => ({
      cveMetadata: { assignerShortName: vendor.toLowerCase() },
      containers: { cna: { descriptions: [{ lang: 'en', value: `${product} flaw.` }], affected: [{ vendor, product }] } },
    });
    const many: Record<string, unknown> = {};
    const list: Cve[] = [];
    for (let i = 0; i < 20; i++) {
      const id = `CVE-2026-4${String(i).padStart(4, '0')}`;
      many[id] = record('Small', `Tool ${i}`);
      list.push({ ...cve(id, 10, 2), source: 'security-advisories@github.com' });
    }
    many['CVE-2026-50001'] = record('Microsoft', '.NET Framework');
    list.push({ ...cve('CVE-2026-50001', 9.8, 3), source: 'secure@microsoft.com' });
    list.push({ ...cve('CVE-2026-50002', 9.8, 3), source: 'secure@microsoft.com', vector: 'CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H' });
    many['CVE-2026-50002'] = record('Microsoft', 'SharePoint');
    list.push({ ...cve('CVE-2026-50003', 10, 1), source: 'cna@vuldb.com' });
    const state: State = { news: [], models: [], papers: [], repos: [], security: [] };
    await addSecurityAlerts(state, {
      cves: list,
      kev: [],
      now: NOW,
      llm: null,
      fetchRecord: async (id) => {
        asked.push(id);
        return parseCveRecord(many[id] as never);
      },
    });
    assert.deepEqual(asked.slice(0, 2), ['CVE-2026-50001', 'CVE-2026-50002'], 'hesapsız uzaktan açık önce');
    assert.ok(!asked.includes('CVE-2026-50003'));
    assert.ok(state.news.some((n) => n.id === alertId('CVE-2026-50001')));
  });

  it('veri hattında uyarılar news.json’a girer, editör onlar için istek göndermez', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-alert-'));
    const { client, requests } = fakeEditor();
    await runPipeline({
      outDir: out,
      now: NOW,
      fetchers: fetchers(),
      hubFetchers: { cves: async () => CVES },
      cveRecord: fetchRecord,
      extrasMaxRequests: 0,
      llm: client,
    });
    const news: Envelope<NewsItem> = JSON.parse(await readFile(join(out, 'v1', 'news.json'), 'utf8'));
    const alerts = news.items.filter(isAlert);
    assert.equal(alerts.length, 3);
    // Uyarıları yalnızca uyarı yazarı ve bülten çevirisi ister; haber editörü istemez.
    assert.ok(requests.every((r) => !r.user.includes('CVE-2026-30001') || r.schema === ALERT_SCHEMA || r.schema === CVE_TRANSLATE_SCHEMA));
  });
});
