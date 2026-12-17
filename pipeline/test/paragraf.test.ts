import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { cleanSections, repairParagraphs } from '../src/content.ts';
import { promoReason } from '../src/promo.ts';
import { parseFeed } from '../src/sources/rss.ts';
import type { FeedSource } from '../src/types.ts';
import { upgrade } from '../src/validate.ts';
import { updateArchive } from '../src/share.ts';
import { updateMonthCards } from '../src/yearcards.ts';
import { areaLabel } from '../src/areas.ts';
import type { NewsItem } from '../src/types.ts';

describe('cümle ortasından bölünmüş paragraflar', () => {
  it('tırnaklı ifadenin çevresinden bölünen cümle tek paragraf olur (canlı veriden örnek)', () => {
    const broken = [
      'Eğer bir kod parçası, güvenilir olmayan bir kaynaktan çekilmişse veya bilinen bir açık kaynak projesinin',
      'shadow copy',
      'türeviyse, otomatik güvenlik kapıları bunu yakalamalıydı.',
      'Modern yazılım geliştirme ortamlarında sandbox mimarileri kodun erişimini kısıtlar.',
    ];
    assert.deepEqual(repairParagraphs(broken), [
      "Eğer bir kod parçası, güvenilir olmayan bir kaynaktan çekilmişse veya bilinen bir açık kaynak projesinin 'shadow copy' türeviyse, otomatik güvenlik kapıları bunu yakalamalıydı.",
      'Modern yazılım geliştirme ortamlarında sandbox mimarileri kodun erişimini kısıtlar.',
    ]);
    assert.deepEqual(repairParagraphs(['Bu örnek, oyun dünyasında', 'bugünü feda ederek geleceği planlama', 'stratejisinin ne kadar riskli olduğunu gösteriyor.']), [
      "Bu örnek, oyun dünyasında 'bugünü feda ederek geleceği planlama' stratejisinin ne kadar riskli olduğunu gösteriyor.",
    ]);
    assert.deepEqual(repairParagraphs(['Örneğin,', 'LIE TO GOD', 'gibi topluluk yapıları öne çıktı.']), ["Örneğin, 'LIE TO GOD' gibi topluluk yapıları öne çıktı."]);
  });

  it('küçük harfle süren paragraf öncekine eklenir; liste satırlarına ve yeni cümleye dokunulmaz', () => {
    assert.deepEqual(repairParagraphs(['Bu ayar varsayılan olarak', 'kapalı geliyor ve elle açılmalı.']), ['Bu ayar varsayılan olarak kapalı geliyor ve elle açılmalı.']);
    const list = ['CVE Kodu: CVE-2026-142119', 'Risk Seviyesi: Yüksek', '• Güncellemenin uygulanması', '• Kayıtların incelenmesi'];
    assert.deepEqual(repairParagraphs(list), list);
    // Kelimenin ortasında kesilmiş metin büyük harfle başlayan yeni cümleye eklenmez.
    const cut = ['Sistemlerin bu güncellemeyi elle yapması gerekiyo', 'TLS bağlantı yönetimi de bu sürümde değişti.'];
    assert.deepEqual(repairParagraphs(cut), cut);
    assert.deepEqual(repairParagraphs(['Birinci paragraf.', 'npm yeni kuralı duyurdu.']), ['Birinci paragraf.', 'npm yeni kuralı duyurdu.']);
  });

  it('yanıta sızan şema adlarını atar ve bölümleri temizlerken birleştirir', () => {
    assert.deepEqual(repairParagraphs(['heading_alt', 'Asıl paragraf.']), ['Asıl paragraf.']);
    const sections = cleanSections([{ heading: 'Kod bütünlüğü', paragraphs: ['Kodun kökeni', 'doğrulanmalı.'] }]);
    assert.deepEqual(sections[0].paragraphs, ['Kodun kökeni doğrulanmalı.']);
  });
});

describe('konu dışı film ve dizi haberleri', () => {
  const film = (url: string) => promoReason({ titleOriginal: 'The Russos confirm Avengers: Doomsday actors got fake scripts', url });

  it("oyun sitelerinin film ve dizi bölümleri ayıklanır, oyun haberleri kalır", () => {
    assert.equal(film('https://www.gamesradar.com/entertainment/marvel-movies/the-russos-confirm-fake-scripts'), 'film ve dizi');
    assert.equal(film('https://www.pcgamer.com/movies-tv/fallout-season-3-teaser/'), 'film ve dizi');
    assert.equal(film('https://www.gamesradar.com/games/rpg/the-witcher-4-gameplay/'), null);
    assert.equal(film('https://www.theverge.com/entertainment/1061/the-game-awards-2026-news-trailers'), null);
  });

  it('akıştan okunurken film bölümü haberleri kaynağın haber sınırını doldurmaz', () => {
    const source: FeedSource = {
      id: 'gamesradar', name: 'GamesRadar+', kind: 'news', url: 'https://www.gamesradar.com/feeds/all', homepage: 'https://www.gamesradar.com/',
      defaultCategory: 'dev', area: 'gamedev', maxItems: 2,
    };
    const item = (title: string, path: string, minutes: number) =>
      `<item><title>${title}</title><link>https://www.gamesradar.com/${path}</link><pubDate>${new Date(Date.UTC(2026, 11, 16, 12, minutes)).toUTCString()}</pubDate></item>`;
    const xml = `<?xml version="1.0"?><rss version="2.0"><channel><title>GR</title>${[
      item('Avengers: Doomsday first reactions', 'entertainment/marvel-movies/reactions', 50),
      item('Fallout season 3 sneak peek', 'entertainment/sci-fi-shows/fallout', 40),
      item('The Witcher 4 gameplay looks as good as its trailer', 'games/rpg/witcher-4', 30),
      item('Judas is coming in 2027', 'games/fps/judas', 20),
    ].join('')}</channel></rss>`;
    const items = parseFeed(xml, source, { now: Date.UTC(2026, 11, 16, 13) });
    assert.deepEqual(items.map((i) => i.title), ['The Witcher 4 gameplay looks as good as its trailer', 'Judas is coming in 2027']);
  });
});

describe('kaldırılan alanlar', () => {
  const old = (area: string, titleOriginal: string) =>
    upgrade.news({
      id: 'x', url: 'https://example.com/x', sourceId: 'rust-blog', sourceName: 'Rust Blog', sourceKind: 'official',
      publishedAt: '2026-12-16T10:00:00.000Z', firstSeenAt: '2026-12-16T10:00:00.000Z', titleOriginal, excerptOriginal: '',
      titleTr: null, summaryTr: null, category: 'dev', area, subtopic: 'Dil Sürümleri', subtopicVersion: 3, format: 'news',
      tags: [], translated: true, points: null, comments: null, discussionUrl: null, imageUrl: null, content: null,
      topics: [], importance: 3, readingMinutes: null, writer: 'ai', writerVersion: 4, hidden: false,
    }) as Record<string, unknown>;

  it('"Programlama Dilleri" haberi Web & Yazılım\'a döner, eski alt başlığı kalkar', () => {
    const item = old('programming', 'Announcing Rust 1.95.0');
    assert.equal(item['area'], 'software');
    assert.notEqual(item['subtopic'], 'Dil Sürümleri');
  });

  it('"İş ve Kurumsal Teknoloji" haberi anahtar kelimeyle başka alana taşınır ya da gösterilmez', () => {
    const moved = old('business', 'Kubernetes 1.36 adds new scheduling features');
    assert.equal(moved['area'], 'cloud');
    const dropped = old('business', 'SAP reports quarterly revenue growth');
    assert.equal(dropped['area'], null);
  });

  it('arşivde ve yıllık kartlarda kalan eski alanlar taşınır ya da düşer; paylaşım sayfası çökmez', () => {
    const now = new Date('2026-12-16T18:00:00.000Z');
    const base = old('software', 'x') as unknown as NewsItem;
    const item = (id: string, area: string, titleOriginal: string): NewsItem =>
      ({
        ...base,
        id,
        area,
        titleOriginal,
        content: { basis: 'full', simple: { overview: 'Özet.', sections: [] }, technical: null, background: '', terms: {} },
      }) as unknown as NewsItem;
    const previous = new Map([
      ['p', item('p', 'programming', 'Announcing Rust 1.95.0')],
      ['b', item('b', 'business', 'SAP reports quarterly revenue growth')],
    ]);
    const archive = updateArchive(previous, [], now);
    assert.deepEqual(archive.map((n) => [n.id, n.area]), [['p', 'software']]);
    assert.equal(areaLabel('business' as never), '');
    const cards = updateMonthCards(
      new Map([
        ['p', { id: 'p', publishedAt: '2026-12-16T10:00:00.000Z', area: 'programming', titleOriginal: 'Rust 1.95' }],
        ['b', { id: 'b', publishedAt: '2026-12-16T10:00:00.000Z', area: 'business', titleOriginal: 'SAP revenue' }],
      ]),
      [],
      [],
      now,
    );
    assert.deepEqual(cards.map((c) => [c.id, c['area']]), [['p', 'software']]);
  });
});
