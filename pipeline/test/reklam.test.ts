import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { mergeNews } from '../src/merge.ts';
import { promoReason } from '../src/promo.ts';
import { updateArchive } from '../src/share.ts';
import { RELEASE_PROJECTS } from '../src/sources/releases.ts';
import { normalizeImageUrl } from '../src/sources/rss.ts';
import type { NewsItem, RawNews } from '../src/types.ts';
import { canonicalUrl } from '../src/util.ts';
import { applyWeekly, weeklyTopicKey } from '../src/weekly.ts';
import { AREA_INFO, isSubtopicOf } from '../src/areas.ts';

const ad = (titleOriginal: string, extra: Record<string, unknown> = {}) => promoReason({ titleOriginal, ...extra });

describe('reklam ve tanıtım ayıklama', () => {
  it('sponsorlu içerikleri, indirimleri ve satın alma rehberlerini yakalar', () => {
    assert.equal(ad('Sponsored: The progression of power'), 'sponsorlu içerik');
    assert.equal(ad('Thermal triage [Sponsored]'), 'sponsorlu içerik');
    assert.equal(ad('Partner content: why your data center needs liquid cooling'), 'sponsorlu içerik');
    assert.equal(ad('Sponsorlu: Yeni nesil bulut çözümleri'), 'sponsorlu içerik');
    assert.equal(ad('Score a 3D printer for as low as $199 before the holidays, thanks to these huge winter sales'), 'indirim');
    assert.equal(ad('Best Black Friday 2026 3D Printer deals live'), 'indirim');
    assert.equal(ad('Save $250 on the M5 MacBook Air'), 'indirim');
    assert.equal(ad('Deal: Pixel 11 Pro drops to its lowest price ever'), 'indirim');
    assert.equal(ad('The best laptops for programmers to buy in 2027'), 'satın alma rehberi');
    assert.equal(ad('Telefon Tavsiyeleri - Aralık 2026'), 'satın alma rehberi');
    assert.equal(ad('Volvo 2026 Aralık Fiyat Listesi'), 'fiyat listesi');
    assert.equal(ad('OPPO A7 Pro Türkiye fiyatı belli oldu'), 'fiyat listesi');
    assert.equal(ad('Steam Deck OLED indirime girdi'), 'indirim');
  });

  it('kurs, etkinlik, ajans pazarlaması, kumar ve topluluk bloglarındaki kendi ürün tanıtımlarını yakalar', () => {
    assert.equal(ad('Advanced Kubernetes free course on damn.academy: from junior to middle+'), 'kurs/etkinlik');
    assert.equal(ad('DevOps Engineer: a free, open-source program from zero to your first job'), 'kurs/etkinlik');
    assert.equal(ad('Who will you meet at PG Connects London 2027?'), 'kurs/etkinlik');
    assert.equal(ad('Choosing an App Development Partner in Dubai | Blink22'), 'firma tanıtımı');
    assert.equal(ad('Roblox Game Development Cost: Hiring a Studio in 2026'), 'firma tanıtımı');
    assert.equal(ad('A Practical Guide to Choosing Call Center Quality Assurance Software'), 'firma tanıtımı');
    assert.equal(ad('5 More Free PDF Tools Every Mortgage Processor Needs — No Signup, No Uploads'), 'firma tanıtımı');
    assert.equal(ad('KADO SPESIAL SLOT DEPOSIT 5000! Banjir Bonus & Hoki Akhir Tahun'), 'kumar');
    assert.equal(ad('What Makes Slot Game Music Work: A Guide to iGaming Sound Design'), 'kumar');
    const community = { sourceKind: 'community' };
    assert.equal(ad('I got tired of retyping the same AI prompts, so I built a prompt library with variables', community), 'kendi ürününü tanıtma');
    assert.equal(ad('I built a Nigerian trivia game because my family couldn’t play the global one', community), 'kendi ürününü tanıtma');
    assert.equal(ad('How I Built a $0/Month Static US Siding Cost Calculator with Astro 5', community), 'kendi ürününü tanıtma');
    // Haber sitelerinde "I built" kuralı uygulanmaz (ör. bir muhabirin deneyimi).
    assert.equal(ad('I built a gaming PC with the RTX 6090 and here is what happened', { sourceKind: 'news' }), null);
  });

  it('bağlantıdan ve sponsorluk bildiriminden yakalar', () => {
    assert.equal(ad('The progression of power', { url: 'https://example.com/sponsored/the-progression-of-power' }), 'sponsorlu içerik');
    assert.equal(ad('Ford Aralık 2026', { url: 'https://www.webtekno.com/ford-aralik-2026-fiyat-listesi-h230030.html' }), 'fiyat listesi');
    assert.equal(ad('Cooling the AI era', { excerptOriginal: 'This article is sponsored by Vertiv.' }), 'sponsorlu içerik');
  });

  it('reklam olmayan haberleri ayıklamaz', () => {
    for (const title of [
      'Nvidia signs $5 billion licensing deal with Intel',
      'Microsoft to buy security startup in $2B deal',
      'Trump calls off TikTok deal',
      'Black Friday phishing scams surge, researchers warn',
      'CTM360: Fake Google Play and App Store pages push casino scams',
      'AWS announces price cuts for S3 storage classes',
      'YouTube Reklamları Artık Sadece Google’dan Satılmayabilir',
      'Oltalama kampanyası Türk bankalarını hedef alıyor',
      'Yapay zekâ girişimlerine yeni fırsatlar',
      'Microsoft’tan güvenlik tavsiyeleri: parolasız girişe geçin',
      'Choosing the right software architecture for event-driven systems',
      'OpenAI launches GPT-6 with a one million token context window',
      'iPhone 18 production keeps getting delayed',
      'Reklam engelleyiciler Chrome’da çalışmayı bırakıyor',
    ]) {
      assert.equal(ad(title), null, title);
    }
  });
});

describe('aynı haberin tekrarları ve görsel adresleri', () => {
  it('Medium etiket akışlarının "source" parametresi kaldırılır; aynı yazı tek haber kalır', () => {
    assert.equal(
      canonicalUrl('https://medium.com/@a/the-asylum-and-backwards-3d92?source=rss------devops-5'),
      'https://medium.com/@a/the-asylum-and-backwards-3d92',
    );
    assert.equal(canonicalUrl('https://example.com/a?source=newsletter'), 'https://example.com/a?source=newsletter', 'başka sitelerde korunur');
    const now = new Date('2026-12-08T10:00:00Z');
    const written = {
      id: 'eski1',
      url: 'https://medium.com/@a/post-1?source=rss------devops-5',
      sourceId: 'medium-devops',
      titleOriginal: 'Feature flags are debt',
      publishedAt: '2026-12-07T10:00:00Z',
      firstSeenAt: '2026-12-07T10:00:00Z',
      content: { lead: 'x' },
      hidden: false,
      tags: [],
      topics: [],
    } as unknown as NewsItem;
    const duplicate = { ...written, id: 'eski2', url: 'https://medium.com/@a/post-1?source=rss------programming-5', sourceId: 'medium-programming', content: null, firstSeenAt: '2026-12-07T11:00:00Z' } as unknown as NewsItem;
    const fresh: RawNews[] = [{ id: 'yeni', url: 'https://medium.com/@a/post-1', sourceId: 'medium-devops', title: 'Feature flags are debt', excerpt: '', publishedAt: '2026-12-07T10:00:00Z' }];
    const merged = mergeNews([duplicate, written], fresh, now);
    assert.deepEqual(merged.map((n) => n.id), ['eski1'], 'yazılmış kayıt kalır, tekrar ve yeni kimlik eklenmez');
  });

  it('aynı başlık farklı bağlantılarla (DEV + Medium, çoğaltılmış Medium hesapları) bir kez eklenir', () => {
    const now = new Date('2026-12-10T10:00:00Z');
    const post = (id: string, url: string, sourceId: string, title: string): RawNews => ({ id, url, sourceId, title, excerpt: '', publishedAt: '2026-12-10T09:00:00Z' });
    const title = 'Authentication and Compliance: What Every Team Should Know';
    const merged = mergeNews(
      [],
      [
        post('m1', 'https://medium.com/@a/auth-1', 'medium-devops', title),
        post('m2', 'https://medium.com/@b/auth-2', 'medium-programming', `${title}!`),
        post('d1', 'https://dev.to/c/auth-3', 'medium-devops', title.toUpperCase()),
        post('kisa', 'https://medium.com/@d/x', 'medium-devops', 'Weekly update'),
        post('kisa2', 'https://medium.com/@e/y', 'medium-devops', 'Weekly update'),
      ],
      now,
    );
    assert.deepEqual(merged.map((n) => n.id).sort(), ['kisa', 'kisa2', 'm1'], 'kısa başlıklar tekrar sayılmaz');
  });

  it('Google Pixel ya da takip cihazı görsellerini izleme pikseli sanmaz', () => {
    assert.equal(normalizeImageUrl('https://9to5google.com/wp-content/uploads/2026/12/pixel-11-pro.jpg'), 'https://9to5google.com/wp-content/uploads/2026/12/pixel-11-pro.jpg');
    assert.equal(normalizeImageUrl('https://cdn.example.com/airtag-tracking.jpg'), 'https://cdn.example.com/airtag-tracking.jpg');
    assert.equal(normalizeImageUrl('https://example.com/pixel.gif?id=1'), null);
    assert.equal(normalizeImageUrl('https://example.com/img/1x1.png'), null);
    assert.equal(normalizeImageUrl('https://feeds.feedburner.com/~r/x/~4/abc'), null);
  });

  it('arşivden reklamlar ve haberin kendisine ait olmayan görseller çıkarılır', () => {
    const base = {
      area: 'cloud',
      hidden: false,
      content: { lead: 'x' },
      publishedAt: '2026-12-07T10:00:00Z',
      sourceKind: 'news',
    };
    const previous = new Map<string, NewsItem>([
      ['a', { ...base, id: 'a', titleOriginal: 'Sponsored: The progression of power', imageUrl: null } as unknown as NewsItem],
      ['b', { ...base, id: 'b', titleOriginal: 'Linux kernel 7.4 released', imageUrl: 'https://upload.wikimedia.org/x.png?utm_source=en.wikipedia.org&utm_campaign=api' } as unknown as NewsItem],
    ]);
    const archive = updateArchive(previous, [], new Date('2026-12-08T10:00:00Z'));
    assert.deepEqual(archive.map((n) => [n.id, n.imageUrl]), [['b', null]]);
  });
});

describe('haber sınırları', () => {
  it('gizlenen reklamlar okunan haberleri listeden itmez', async () => {
    const { NEWS_CAP } = await import('../src/merge.ts');
    const now = new Date('2026-12-08T10:00:00Z');
    const make = (k: number, hidden: boolean) =>
      ({
        id: `${hidden ? 'g' : 'y'}${k}`,
        url: `https://example.com/${hidden ? 'g' : 'y'}${k}`,
        sourceId: 'the-decoder',
        titleOriginal: `Haber ${k}`,
        publishedAt: new Date(now.getTime() - (hidden ? k : 1000 + k) * 60_000).toISOString(),
        firstSeenAt: now.toISOString(),
        content: hidden ? null : { lead: 'x' },
        hidden,
        tags: [],
        topics: [],
      }) as unknown as NewsItem;
    const written = Array.from({ length: NEWS_CAP }, (_, k) => make(k, false));
    const ads = Array.from({ length: 60 }, (_, k) => make(k, true));
    const merged = mergeNews([...written, ...ads], [], now);
    assert.equal(merged.filter((n) => !n.hidden).length, NEWS_CAP, 'yazılmış haberlerin hepsi kalır');
    assert.equal(merged.filter((n) => n.hidden).length, 60);
  });
});

describe('sekmelere bağlı veriler', () => {
  it('her sürüm kaydı alanının geçerli bir sekmesine bağlı; kimlikler benzersiz', () => {
    for (const project of RELEASE_PROJECTS) assert.ok(isSubtopicOf(project.area, project.subtopic), `${project.id}: ${project.area}/${project.subtopic}`);
    assert.equal(new Set(RELEASE_PROJECTS.map((p) => p.id)).size, RELEASE_PROJECTS.length);
    const tabs = new Set(RELEASE_PROJECTS.map((p) => `${p.area}/${p.subtopic}`));
    for (const key of ['ai/Araçlar', "software/Framework'ler", 'software/Paketler', "mobile/SDK'lar", 'security/Tespit Kuralları', 'gamedev/Fizik ve AI', 'data/Görselleştirme']) {
      assert.ok(tabs.has(key), key);
    }
  });

  it('haftalık özette alt başlık alanıyla birlikte anahtarlanır ("Paketler" iki alanda)', () => {
    const items = new Map([['software', [{} as NewsItem]], ['mobile', [{} as NewsItem]]]) as never;
    const weekly = applyWeekly(
      {
        areas: [],
        topics: [
          { area: 'software', name: 'Paketler', summary: 'npm ve PyPI güncellemeleri' },
          { area: 'mobile', name: 'Paketler', summary: 'pub.dev ve CocoaPods kütüphaneleri' },
          { area: 'ai', name: 'Paketler', summary: 'Alanında olmayan ad atılır' },
          { area: 'cloud', name: 'CI/CD Araçları', summary: 'GitHub Actions ve Argo CD' },
        ],
      },
      items,
      new Date('2026-12-08T10:00:00Z'),
    );
    assert.deepEqual(weekly.topics, {
      'software/Paketler': 'npm ve PyPI güncellemeleri',
      'mobile/Paketler': 'pub.dev ve CocoaPods kütüphaneleri',
      'cloud/CI/CD Araçları': 'GitHub Actions ve Argo CD',
    });
    assert.equal(weeklyTopicKey('cloud', 'CI/CD Araçları'), 'cloud/CI/CD Araçları');
    assert.ok(AREA_INFO.every((a) => a.subtopics.every((s) => !s.name.startsWith('/'))));
  });
});
