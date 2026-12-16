import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { AREA_INFO, classifySubtopic, isSubtopicOf, SUBTOPIC_NAMES, subtopicScore } from '../src/areas.ts';
import { cleanTerm } from '../src/content.ts';
import { writeExtras } from '../src/hub.ts';
import type { LlmClient, LlmRequest } from '../src/llm.ts';
import { FEEDS } from '../src/sources/feeds.ts';
import { parseSteamDate } from '../src/sources/games.ts';
import { CVE_WINDOW, severityOf } from '../src/sources/trackers.ts';
import { SUBTOPIC_NAMES_VERSION, SUBTOPIC_VERSION, type NewsItem, type State } from '../src/types.ts';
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

/** Alan sekmeleri: kullanıcının istediği sıra ve adlar ("Tümü" ve Siber Güvenlik'teki "OWASP" uygulamada eklenir). */
export const EXPECTED_SUBTOPICS: Record<string, string[]> = {
  ai: ['Modeller', "Benchmark'lar", 'Veri Setleri', 'Araçlar', 'Araştırmalar'],
  security: ['CVE ve Exploit', 'Aktif Tehditler', 'Tespit Kuralları', 'Güvenlik Araçları'],
  software: ["Framework'ler", 'Paketler', 'Geliştirici Araçları', 'Breaking Changes', 'Web Standartları'],
  mobile: ["SDK'lar", 'Paketler', 'Mağaza Kuralları', 'Performans', 'Breaking Changes'],
  embedded: ['Mikrodenetleyiciler', 'RTOS ve Firmware', 'Protokoller', 'Donanım Araçları', 'Errata ve Güvenlik'],
  cloud: ['Kubernetes', 'IaC ve Otomasyon', 'CI/CD Araçları', 'Bulut Servisleri', 'Kesintiler ve Güvenlik'],
  data: ['Veri Kaynakları', 'Veri Mühendisliği', 'Kütüphaneler', 'İstatistik ve Deney', 'Görselleştirme'],
  gamedev: ['Oyun Motorları', 'Grafik ve Shader', 'Fizik ve AI', 'Asset ve Araçlar', 'Mağaza'],
  os: ['Linux', 'Windows', 'macOS', 'Çekirdek ve Sürücüler', 'Sürümler ve Destek'],
  network: ['Protokoller', 'Ağ Donanımı', 'Kablosuz ve Mobil', 'İnternet Altyapısı', 'Ağ Yönetimi ve Güvenliği'],
  programming: ['Dil Sürümleri', 'Derleyiciler ve Çalışma Ortamları', 'Algoritmalar', 'Kod Kalitesi', 'Öğrenme'],
  business: ['ERP ve CRM', 'İş Zekası ve Analitik', 'Dijital Dönüşüm', 'Süreç ve Otomasyon', 'Tedarik Zinciri ve Üretim'],
};

describe('alanlar ve alt başlıklar', () => {
  it('sekmeler istenen ad ve sırada; aynı ad iki alanda olabilir ve alanıyla birlikte değerlendirilir', () => {
    assert.deepEqual(Object.fromEntries(AREA_INFO.map((a) => [a.id, a.subtopics.map((s) => s.name)])), EXPECTED_SUBTOPICS);
    for (const area of AREA_INFO) {
      for (const sub of area.subtopics) {
        assert.ok(sub.desc.length > 60, `${area.id}/${sub.name} açıklaması`);
        assert.ok(sub.keywords.length >= 10, `${area.id}/${sub.name} anahtar kelimeleri`);
      }
    }
    assert.equal(new Set(SUBTOPIC_NAMES).size, SUBTOPIC_NAMES.length, 'ad listesi tekrarsız');
    assert.ok(isSubtopicOf('software', 'Paketler'));
    assert.ok(isSubtopicOf('mobile', 'Paketler'));
    assert.ok(isSubtopicOf('mobile', 'Breaking Changes'));
    assert.ok(!isSubtopicOf('ai', 'Paketler'));
    assert.ok(!isSubtopicOf('security', 'CVE & Exploit'), 'eski ad artık yok');
    assert.ok(!isSubtopicOf(null, 'Modeller'));
  });

  it('anahtar kelimeyle alt başlık yalnızca güçlü eşleşmede ve haberin alanında verilir', () => {
    assert.equal(classifySubtopic('ai', 'Amazon removes unsafe AI toys', 'The models of the toys were...'), null);
    assert.equal(classifySubtopic('ai', 'Qwen 4 arrives with a one million token context window', ''), 'Modeller');
    assert.equal(classifySubtopic('ai', 'New leaderboard ranks coding models on SWE-bench', ''), "Benchmark'lar");
    assert.equal(classifySubtopic('security', 'New YARA and Sigma detection rules for the ClickFix campaign', ''), 'Tespit Kuralları');
    assert.equal(classifySubtopic('software', 'CSS anchor positioning reaches Baseline in every browser', ''), 'Web Standartları');
    assert.equal(classifySubtopic('mobile', 'Google Play tightens review guidelines for AI apps', ''), 'Mağaza Kuralları');
    assert.equal(classifySubtopic('mobile', 'Android 18 behavior changes and deprecated APIs', ''), 'Breaking Changes');
    assert.equal(classifySubtopic('software', 'Python 2 removal: Ubuntu marks it deprecated', ''), 'Breaking Changes');
    assert.equal(classifySubtopic('embedded', 'Espressif announces ESP32-C7 microcontroller', ''), 'Mikrodenetleyiciler');
    assert.equal(classifySubtopic('cloud', 'Terraform 2.0 changes how infrastructure as code is planned', ''), 'IaC ve Otomasyon');
    assert.equal(classifySubtopic('gamedev', 'GTA 6 sold 30 million copies on Steam in its first week', ''), 'Mağaza');
    assert.equal(subtopicScore('mobile', 'Paketler', 'New pub.dev package for maps', ''), 3 + 3);
    assert.equal(subtopicScore('ai', 'Paketler', 'New pub.dev package for maps', ''), 0, 'alanında olmayan alt başlık puan almaz');
  });

  it('eski sekme adları denetlenmemiş haberlerde yenilerine çevrilir; denetlenmiş olan korunur; biçim kaynaktan gelir', () => {
    const weak = validate.news([upgrade.news(raw({ subtopicVersion: 2 }))])[0]!;
    assert.equal(weak.subtopic, null, 'zayıf eşleşen ad kaldırılır');
    assert.equal(weak.subtopicVersion, 2);
    assert.equal(weak.format, 'news');
    const renamed = validate.news([
      upgrade.news(raw({ id: 'n5', area: 'security', category: 'security', subtopic: 'CVE & Exploit', subtopicVersion: 2, titleOriginal: 'Critical Fortinet vulnerability gets a patch', titleTr: 'Fortinet açığı yamalandı' })),
    ])[0]!;
    assert.equal(renamed.subtopic, 'CVE ve Exploit', 'eski "CVE & Exploit" yeni sekmeye taşınır');
    const gone = validate.news([upgrade.news(raw({ id: 'n6', subtopic: 'Üretken Medya', subtopicVersion: 2 }))])[0]!;
    assert.equal(gone.subtopic, null, 'artık olmayan sekme kaldırılır');
    const reviewed = validate.news([upgrade.news(raw({ subtopicVersion: SUBTOPIC_VERSION }))])[0]!;
    assert.equal(reviewed.subtopic, 'Modeller');
    const sameNames = validate.news([upgrade.news(raw({ subtopicVersion: SUBTOPIC_NAMES_VERSION }))])[0]!;
    assert.equal(sameNames.subtopic, 'Modeller', 'sekme adları değişmediyse önceki karar yeniden denetlenene kadar korunur');
    assert.ok(sameNames.subtopicVersion < SUBTOPIC_VERSION, 'yapay zekâ yeniden denetler');
    const strong = validate.news([upgrade.news(raw({ titleOriginal: 'Qwen 4 open-weight model released', id: 'n2' }))])[0]!;
    assert.equal(strong.subtopic, 'Modeller');
    const blog = validate.news([upgrade.news(raw({ sourceId: 'martin-fowler', id: 'n3' }))])[0]!;
    assert.equal(blog.format, 'article');
    assert.equal(validate.news([{ ...raw(), subtopicVersion: 0, format: 'blog' }]).length, 0, 'geçersiz biçim yayımlanmaz');
  });

  it('editör alt başlık seçmezse haber yalnızca Tümü’de; reklamı gizler; yazı biçimi editörden gelir', () => {
    assert.ok((NEWS_SCHEMA.properties.subtopic.enum as readonly string[]).includes(''));
    assert.ok((NEWS_SCHEMA.required as readonly string[]).includes('promotional'));
    assert.ok(!('imageQuery' in NEWS_SCHEMA.properties), 'Wikipedia görsel araması yok');
    const item = validate.news([upgrade.news(raw())])[0]! as NewsItem;
    const out: NewsOut = {
      relevant: true,
      promotional: false,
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
    };
    assert.equal(applyNews(item, out), true);
    assert.equal(item.subtopic, null);
    assert.equal(item.subtopicVersion, SUBTOPIC_VERSION);
    assert.equal(item.format, 'article');
    assert.equal(item.hidden, false);
    const other = validate.news([upgrade.news(raw({ id: 'n4' }))])[0]! as NewsItem;
    assert.equal(applyNews(other, { ...out, subtopic: 'Tespit Kuralları', format: 'news' }), true);
    assert.equal(other.subtopic, null, 'başka alanın alt başlığı kabul edilmez');
    assert.equal(other.format, 'news');
    const mobile = validate.news([upgrade.news(raw({ id: 'n7', area: 'mobile', category: 'mobile' }))])[0]! as NewsItem;
    assert.equal(applyNews(mobile, { ...out, area: 'mobile', subtopic: 'Paketler' }), true);
    assert.equal(mobile.subtopic, 'Paketler', 'iki alanda bulunan ad haberin alanında geçerli');
    const ad = validate.news([upgrade.news(raw({ id: 'n8', content: null, writer: null, writerVersion: 0 }))])[0]! as NewsItem;
    assert.equal(applyNews(ad, { ...out, promotional: true }), true);
    assert.equal(ad.hidden, true, 'reklam ya da tanıtım gizlenir');
    assert.equal(ad.content, null);
  });

  it('toplu alt başlık denetimi haberi yalnızca anlattığı konuya yerleştirir ve reklamı gizler', async () => {
    const state: State = { news: [], models: [], papers: [], repos: [], security: [] };
    state.news = validate.news([
      upgrade.news(raw({ id: 'a', subtopicVersion: 0 })),
      upgrade.news(raw({ id: 'b', titleOriginal: 'Qwen 4 open-weight model released', titleTr: 'Qwen 4 açık ağırlıklı model olarak yayımlandı' })),
      upgrade.news(raw({ id: 'c', area: 'security', category: 'security', titleOriginal: 'Critical flaw exploited', titleTr: 'Kritik açık istismar ediliyor', subtopicVersion: SUBTOPIC_VERSION, subtopic: 'CVE ve Exploit' })),
      upgrade.news(raw({ id: 'd', titleOriginal: 'Try our new AI writing assistant today', titleTr: 'Yeni yapay zekâ yazma asistanımızı deneyin' })),
    ]);
    const { client, requests } = fakeLlm((request) => {
      assert.match(request.user, /Alt başlıklar:/);
      assert.match(request.user, /REKLAM/);
      return {
        items: [
          { id: 'a', title: '', summary: '' },
          { id: 'b', title: 'Modeller', summary: '' },
          { id: 'd', title: 'Araçlar', summary: 'REKLAM' },
        ],
      };
    });
    await writeExtras(state, client, { maxRequests: 3 });
    assert.equal(requests.length, 1, 'yalnızca denetlenmemiş haberi olan alan istenir');
    const [a, b, c, d] = state.news;
    assert.equal(a!.subtopic, null);
    assert.equal(a!.subtopicVersion, SUBTOPIC_VERSION);
    assert.equal(b!.subtopic, 'Modeller');
    assert.equal(c!.subtopic, 'CVE ve Exploit');
    assert.equal(d!.hidden, true, 'denetimde reklam bulunan haber gizlenir');
    assert.equal(b!.hidden, false);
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
    assert.deepEqual([CVE_WINDOW.highDays, CVE_WINDOW.mediumDays], [3, 2]);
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
