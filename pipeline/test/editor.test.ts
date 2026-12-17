import assert from 'node:assert/strict';
import { mkdtemp, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { extractArticle } from '../src/article.ts';
import { anthropicClient, geminiClient, geminiSchema, LlmFatalError, parseJsonText, reserveRequests, type LlmClient, type LlmRequest } from '../src/llm.ts';
import { runPipeline, type Fetchers } from '../src/pipeline.ts';
import { FEEDS } from '../src/sources/feeds.ts';
import { cleanReadme } from '../src/sources/github.ts';
import { normalizeImageUrl, parseFeed } from '../src/sources/rss.ts';
import type { Envelope, NewsItem, State } from '../src/types.ts';
import { NEWS_WRITER_VERSION } from '../src/types.ts';
import { WEEKLY_SCHEMA, type Weekly } from '../src/weekly.ts';
import { applyNews, danglingMarks, DEEP_SCHEMA, editorQueue, NEWS_SCHEMA, newsPrompt, paragraphs, plain, runEditor } from '../src/writer.ts';
import { cleanMarks, contentFromStory, lacksTurkishLetters, markFirst, stripMarks, termKey } from '../src/content.ts';
import { cleanNewsImages, imageProblem, knownImage } from '../src/images.ts';
import { fakeEditor, fetchers, fixture, NOW } from './support.ts';

async function readEnvelope<T>(dir: string, name: string): Promise<Envelope<T>> {
  return JSON.parse(await readFile(join(dir, 'v1', `${name}.json`), 'utf8'));
}

describe('haber sayfası', () => {
  it('kapak görselini ve okunabilir metni çıkarır', () => {
    const page = extractArticle(fixture('article.html'), 'https://research.example.com/blog/phi-5');
    assert.equal(page.imageUrl, 'https://cdn.example.com/images/phi-5-cover.jpg');
    assert.match(page.text, /seven billion parameter language model/);
    assert.match(page.text, /MIT license/);
    assert.doesNotMatch(page.text, /window\.tracking/);
    assert.equal(page.description, 'A small model that reasons and codes.');
  });
});

describe('akış görselleri', () => {
  it('media:content, media:thumbnail, içerikteki img ve enclosure görsellerini bulur', () => {
    const items = parseFeed(fixture('media-rss.xml'), { ...FEEDS[0], maxItems: 10 }, { now: NOW.getTime() });
    const byTitle = new Map(items.map((i) => [i.title, i]));
    assert.equal(byTitle.get('Chipmaker unveils new GPU')?.imageUrl, 'https://cdn.example.com/gpu.jpg');
    assert.equal(byTitle.get('Thumbnail only')?.imageUrl, 'https://cdn.example.com/thumb.png');
    assert.equal(byTitle.get('Inline image in content')?.imageUrl, 'https://news.example.com/uploads/inline.webp');
    assert.equal(byTitle.get('Enclosure image')?.imageUrl, 'https://cdn.example.com/enc.jpg');
    assert.equal(
      normalizeImageUrl('https://cdn.example.com/a.jpg?quality=90&amp;#038;strip=all'),
      'https://cdn.example.com/a.jpg?quality=90&strip=all',
    );
    // Profil fotoğrafları haber görseli sayılmaz.
    assert.equal(normalizeImageUrl('https://pbs.twimg.com/profile_images/1/abc_400x400.jpg'), null);
    assert.equal(normalizeImageUrl('https://avatars.githubusercontent.com/u/1?v=4'), null);
    assert.match(byTitle.get('Inline image in content')?.content ?? '', /full article body/);
    assert.equal(byTitle.get('Thumbnail only')?.content, '');
  });
});

describe('README', () => {
  it('rozetleri, görselleri, HTML ve kod bloklarını atar, metni korur', () => {
    const text = cleanReadme(
      '# Ajan Kiti\n\n[![CI](https://x/b.svg)](https://x)\n![logo](logo.png)\n<p align="center">Yerel <b>ajanlar</b></p>\n\n```bash\npip install kit\n```\n\nAyrıntı için [belgeler](https://docs).',
    );
    assert.equal(text, '# Ajan Kiti\n\n \n \n Yerel ajanlar \n\n [kod örneği] \n\nAyrıntı için belgeler.');
  });
});

describe('editör çıktısının temizliği', () => {
  it('markdown işaretlerini ve tırnakları atar, yazımı düzeltir', () => {
    assert.equal(plain('**Başlık:** "yapay zeka" haberi', 100), 'Başlık: "yapay zeka" haberi');
    assert.equal(paragraphs('# Bir\n\n- iki\nüç', 100), 'Bir\n\niki\n\nüç');
    assert.equal(plain('Spot [[rce|uzaktan kod]] yürütme', 100), 'Spot uzaktan kod yürütme');
  });

  it('kavram anahtarlarını sadeleştirir', () => {
    assert.equal(termKey('Biçimsel Doğrulama'), 'bicimsel-dogrulama');
    assert.equal(termKey('Lean 4'), 'lean-4');
    assert.equal(termKey('  KV-Önbelleği! '), 'kv-onbellegi');
  });

  it('açıklaması olmayan, tekrar eden ve herkesin bildiği işaretleri düz metne çevirir', () => {
    const terms = { rce: { tag: 'SALDIRI', title: 'RCE', desc: 'Uzaktan kod yürütme.', example: '' }, veri: { tag: 'X', title: 'Veri', desc: 'Veri.', example: '' } };
    const seen = new Set<string>();
    const first = cleanMarks('[[RCE|RCE]] açığı ve [[yok|tanımsız]] kavram; [[veri|veri]] sızdı.', terms, seen);
    assert.equal(first, '[[rce|RCE]] açığı ve tanımsız kavram; veri sızdı.');
    assert.equal(cleanMarks('Yine [[rce|RCE]], bozuk [[işaret]] ve [[ kalıntı', terms, seen), 'Yine RCE, bozuk işaret ve  kalıntı');
    assert.equal(stripMarks('[[rce|RCE]] açığı'), 'RCE açığı');
  });

  it('kavramı ilk geçtiği yerde ekleriyle işaretler', () => {
    assert.equal(markFirst("Kubernetes'in yeni sürümü Kubernetes", 'k8s', 'Kubernetes').text, "[[k8s|Kubernetes'in]] yeni sürümü Kubernetes");
    assert.equal(markFirst('ince ayarla eğitildi', 'ince-ayar', 'ince ayar').text, '[[ince-ayar|ince ayarla]] eğitildi');
    assert.equal(markFirst('[[x|Rust]] ve Rust', 'rust', 'Rust').text, '[[x|Rust]] ve [[rust|Rust]]');
    assert.equal(markFirst('Trust', 'rust', 'Rust').done, false);
  });

  it('eski biçimdeki anlatımı yeni biçime aktarır', () => {
    const content = contentFromStory({
      tldr: ['a', 'b', 'c'],
      why: 'Bu gelişme önemli.',
      simple: { intro: 'Clojure ile yazılmış bir araç.', sections: [{ heading: 'Ne oldu?', body: "Clojure'un yeni sürümü.\n\nİkinci paragraf." }] },
      technical: { intro: 'Teknik giriş: Clojure JVM üzerinde çalışır.', sections: [{ heading: 'JVM', body: 'JVM ayrıntısı.' }] },
      glossary: [{ term: 'Clojure', definition: 'Bir Lisp dili.', analogy: 'Lego gibi.', usage: 'Veri işleme.', origin: '' }],
      basis: 'full',
    })!;
    assert.equal(content.simple.overview, '[[clojure|Clojure]] ile yazılmış bir araç.');
    assert.equal(content.simple.sections[0].heading, '', 'kalıp başlık atılır');
    assert.deepEqual(content.simple.sections[0].paragraphs, ["Clojure'un yeni sürümü.", 'İkinci paragraf.']);
    assert.equal(content.technical!.overview, 'Teknik giriş: [[clojure|Clojure]] JVM üzerinde çalışır.');
    assert.deepEqual(content.terms.clojure, { tag: 'KAVRAM REHBERİ', title: 'Clojure', desc: 'Bir Lisp dili. Lego gibi.', example: 'Veri işleme.' });
    assert.equal(content.background, 'Bu gelişme önemli.');
  });

  it('Türkçe harfleri olmadan yazılmış paragrafı yakalar', () => {
    const turkish = 'Güvenlik araştırmacıları, şirketin sunucularındaki açığın çok uzun süredir istismar edildiğini gösterdi. '.repeat(4);
    const ascii = 'Guvenlik arastirmacilari, sirketin sunucularindaki acigin cok uzun suredir istismar edildigini gosterdi. '.repeat(4);
    assert.equal(lacksTurkishLetters(turkish), false);
    assert.equal(lacksTurkishLetters(ascii), true);
    assert.equal(lacksTurkishLetters(`${turkish}\n${turkish}\n${ascii}`), true, 'tek bir bozuk paragraf yeter');
    assert.equal(lacksTurkishLetters('Kısa metin'), false);
  });

  it('eksik yanıtı uygulamaz', () => {
    const item = { writer: null, writerVersion: 0 } as unknown as NewsItem;
    const ok = applyNews(item, {
      relevant: true,
      area: 'ai',
      subtopic: 'Modeller',
      title: 'Başlık',
      summary: 'Spot',
      overview: 'Özet',
      sections: [],
      background: 'Arka plan',
      terms: [],
      topics: [],
      importance: 3,
    });
    assert.equal(ok, false);
    assert.equal(item.writer, null);
  });
});

describe('yazım sırası', () => {
  it('yoğun alana daha çok pay verir ama küçük alanı bekletmez', () => {
    const at = (id: string, area: NewsItem['area'], hour: number) =>
      ({ id, area, publishedAt: new Date(Date.UTC(2026, 11, 3, 0, 0) - hour * 3_600_000).toISOString() }) as NewsItem;
    const items = [
      ...Array.from({ length: 16 }, (_, i) => at(`ai-${i}`, 'ai', i)),
      ...Array.from({ length: 4 }, (_, i) => at(`data-${i}`, 'data', 40 + i)),
    ];
    const first = editorQueue(items).slice(0, 6).map((n) => n.id);
    assert.deepEqual(first, ['ai-0', 'data-0', 'ai-1', 'ai-2', 'data-1', 'ai-3']);
  });

  it('alanlar arasında sırayla, her alanda en yeniden eskiye ilerler', () => {
    const at = (id: string, area: NewsItem['area'], day: number) =>
      ({ id, area, publishedAt: `2026-11-${String(day).padStart(2, '0')}T10:00:00.000Z` }) as NewsItem;
    const queue = editorQueue([at('ai-1', 'ai', 28), at('ai-2', 'ai', 27), at('ai-3', 'ai', 26), at('data-1', 'data', 20), at('yok-1', null, 25), at('ai-4', 'ai', 25)]);
    assert.deepEqual(
      queue.map((n) => n.id),
      ['ai-1', 'yok-1', 'data-1', 'ai-2', 'ai-3', 'ai-4'],
    );
  });

  it('her alanda haber sitesi ve resmî kaynak, topluluk yazısından önce yazılır', () => {
    const at = (id: string, sourceKind: NewsItem['sourceKind'], hour: number) =>
      ({ id, area: 'ai', sourceKind, publishedAt: new Date(Date.UTC(2026, 11, 3, 0, 0) - hour * 3_600_000).toISOString() }) as NewsItem;
    const queue = editorQueue([at('dev-yeni', 'community', 0), at('haber', 'news', 3), at('medium', 'community', 1), at('resmi', 'official', 5)]);
    assert.deepEqual(
      queue.map((n) => n.id),
      ['haber', 'resmi', 'dev-yeni', 'medium'],
    );
  });
});

describe('editör istemi', () => {
  it('uzman kaynağın alanını ipucu olarak verir, genel kaynakta vermez', () => {
    const item = (sourceId: string, sourceName: string) =>
      ({ sourceId, sourceName, sourceKind: 'official', publishedAt: '2026-12-03T10:00:00.000Z', titleOriginal: 'X', excerptOriginal: '', points: null, comments: null }) as unknown as NewsItem;
    assert.match(newsPrompt(item('clickhouse', 'ClickHouse Blog'), null, undefined), /Kaynağın uzmanlık alanı: data \(Veri Bilimi\)/);
    assert.doesNotMatch(newsPrompt(item('techcrunch', 'TechCrunch'), null, undefined), /uzmanlık alanı/);
  });
});

describe('görseller', () => {
  it('bağlantının türünden bilinen görseli bulur', () => {
    assert.equal(knownImage('https://github.com/godotengine/godot/pull/1'), 'https://opengraph.githubassets.com/1/godotengine/godot');
    assert.equal(knownImage('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg');
    assert.equal(knownImage('https://github.com/orgs/x'), null);
    assert.equal(knownImage('https://example.com/a'), null);
  });

  it('yalnızca haberin kendi görselini kabul eder', () => {
    const at = '2026-12-04T10:00:00Z';
    // Eski sürümlerin Wikipedia aramasıyla bulduğu görseller haberin görseli değildir.
    assert.equal(imageProblem('https://upload.wikimedia.org/wikipedia/commons/d/dc/Arnie.jpg?utm_source=en.wikipedia.org&utm_campaign=api&utm_content=thumbnail_unscaled', at), 'wikipedia');
    assert.equal(imageProblem('https://thumb.wikimedia.org/wikipedia/commons/thumb/3/35/Tux.svg/960px-Tux.svg.png?utm_source=en.wikipedia.org&utm_campaign=api', at), 'wikipedia');
    // Site geneli görseller: logo klasörü, profil fotoğrafı, sponsor logosu, varsayılan paylaşım görseli, bülten kapağı.
    assert.equal(imageProblem('https://pbs.twimg.com/profile_images/1/abc_400x400.jpg', at), 'profil ya da izleme görseli');
    assert.equal(imageProblem('https://avatars.githubusercontent.com/u/1?v=4', at), 'profil ya da izleme görseli');
    assert.equal(imageProblem('https://isc.sans.edu/images/logos/isc/large.png', at), 'site görseli');
    assert.equal(imageProblem('https://media.datacenterdynamics.com/media/images/Profile-Photo.5fbcb16a.fill-750x500.png', at), 'site görseli');
    assert.equal(imageProblem('https://androidweekly.net/system/images/6b/square_BitDrift_LogoMark_2in.png', at), 'site görseli');
    assert.equal(imageProblem('https://media2.dev.to/dynamic/image/width=1200/https%3A%2F%2Faplusgamesstudio.com%2Fog-share.png', at), 'site görseli');
    assert.equal(imageProblem('https://securityaffairs.com/wp-content/uploads/2026/09/Security-Affairs-NewsLetter-AI-Cyber.jpg', at), 'site görseli');
    // Haberden yıllar önce yüklenmiş stok görsel.
    assert.equal(imageProblem('https://hackaday.com/wp-content/uploads/2014/11/had-links-banner.jpg', at), 'stok görsel');
    assert.equal(imageProblem('https://www.securityweek.com/wp-content/uploads/2023/01/Cybersecurity_News-SecurityWeek.jpg', at), 'stok görsel');
    // Haberin kendi görselleri.
    assert.equal(imageProblem('https://breakingdefense.com/wp-content/uploads/sites/13/2026/02/Caudle-scaled-1024x577.jpg', at), null);
    assert.equal(imageProblem('https://9to5google.com/wp-content/uploads/sites/4/2026/12/pixel-11-pro.jpg?quality=82', at), null);
    assert.equal(imageProblem('https://techcrunch.com/wp-content/uploads/2026/12/yo-logo-phone.jpg?resize=1200,800', at), null);
    assert.equal(imageProblem('https://cdn-images-1.medium.com/max/1344/1*B0SP2bYmldA6NIwYrOnghw.png', at), null);
    assert.equal(imageProblem('https://upload.wikimedia.org/wikipedia/commons/a/a1/Photo.jpg', at), null, 'yayıncının kendi kullandığı Wikimedia görseli');
  });

  it('aynı kaynağın farklı haberlerinde tekrar eden görseli ve bülten görsellerini kaldırır', () => {
    const base = { publishedAt: '2026-12-04T10:00:00Z' } as NewsItem;
    const items = [
      { ...base, id: 'a', sourceId: 'securityweek', titleOriginal: 'Breach A', imageUrl: 'https://cdn.example.com/generic.jpg' },
      { ...base, id: 'b', sourceId: 'securityweek', titleOriginal: 'Breach B', imageUrl: 'https://cdn.example.com/generic.jpg' },
      { ...base, id: 'c', sourceId: 'bleepingcomputer', titleOriginal: 'Breach C', imageUrl: 'https://cdn.example.com/c.jpg' },
      { ...base, id: 'd', sourceId: 'android-weekly', titleOriginal: 'Android Weekly #757', imageUrl: 'https://androidweekly.net/sponsor.png' },
    ] as NewsItem[];
    assert.equal(cleanNewsImages(items), 3);
    assert.deepEqual(items.map((n) => n.imageUrl), [null, null, 'https://cdn.example.com/c.jpg', null]);
  });
});

describe('yapay zekâ editörü', () => {
  it('haberleri Temel ve Teknik anlatımla, kavram kartlarıyla yazar', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    const { client, requests } = fakeEditor();
    const { meta } = await runPipeline({ outDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: client });

    const news = await readEnvelope<NewsItem>(out, 'news');
    assert.equal(news.items.length, 6);
    assert.ok(news.items.every((n) => n.writer === 'ai' && n.writerVersion === NEWS_WRITER_VERSION && n.content !== null && n.story === null));
    assert.ok(news.items.every((n) => danglingMarks(n.content!).length === 0));
    const phi = news.items.find((n) => n.titleOriginal.startsWith('Introducing Phi-5'))!;
    assert.equal(phi.titleTr, 'Türkçe: Introducing Phi-5: a small model that reasons & codes');
    assert.equal(phi.summaryTr, 'Kısa ve anlaşılır bir spot cümlesi.');
    assert.equal(phi.imageUrl, 'https://cdn.example.com/images/phi-5-cover.jpg');
    assert.equal(phi.area, 'ai');
    assert.equal(phi.subtopic, 'Modeller');
    assert.equal(phi.category, 'ai');
    const c = phi.content!;
    assert.equal(c.basis, 'full');
    assert.equal(c.simple.overview, 'Özet paragrafı yapay zeka ile yazıldı ve [[phi5|Phi-5]] modelinden söz ediyor.');
    // Kavram modda yalnızca ilk geçtiği yerde işaretlenir; tanımsız anahtar düz metne döner.
    assert.deepEqual(c.simple.sections[0].paragraphs, ['Birinci paragraf Phi-5 adını yeniden anıyor.', 'İkinci paragraf [[parametre|parametre]] sayısını anlatıyor.']);
    assert.equal(c.simple.sections[1].heading, '', 'kalıp başlık atılır');
    assert.deepEqual(c.simple.sections[1].paragraphs, ['Madde işaretli satır temizlenmeli; tanımsız kavram düz metne döner.']);
    assert.equal(c.simple.sections.length, 2, 'boş bölüm atılır');
    assert.equal(c.background, "Microsoft küçük modelleri 2023'ten beri geliştiriyor.");
    // Teknik anlatım kendi modunda kavramları yeniden işaretler; yeni kavram eklenir, tekrar eden atılır.
    assert.equal(c.technical!.overview, 'Teknik özet [[transformer|transformer]] mimarisini ve [[phi5|Phi-5]] modelini anlatıyor.');
    assert.deepEqual(c.technical!.sections[0].paragraphs, ['Yedi milyar [[parametre|parametreli]] model.', 'İkinci teknik paragraf.']);
    assert.deepEqual(Object.keys(c.terms).sort(), ['parametre', 'phi5', 'transformer']);
    assert.deepEqual(c.terms.phi5, { tag: 'DİL MODELİ', title: 'Phi-5', desc: "Microsoft'un küçük dil modeli.", example: 'Telefonda çalışan asistanlarda kullanılır.' });
    assert.equal(c.terms.parametre.tag, 'KAVRAM REHBERİ');
    assert.equal(c.terms.transformer.tag, 'DERİN ÖĞRENME');
    assert.deepEqual(phi.topics, ['Dil modelleri', 'Açık kaynak', 'Phi-5', 'Fazla etiket']);
    assert.equal(phi.importance, 5);
    assert.equal(phi.readingMinutes, 1);

    // Sayfası okunamayan haber kısa yazılır, teknik anlatım içermez; kendi görseli yoksa görselsiz kalır (uygulama
    // alanın kapağını gösterir; konu adıyla Wikipedia'da görsel aranmaz).
    const hn = news.items.find((n) => n.sourceId === 'hacker-news' && !n.url.includes('github.com'))!;
    assert.equal(hn.content!.basis, 'excerpt');
    assert.equal(hn.content!.technical, null);
    assert.equal(hn.imageUrl, null);

    // İstekler: sayfa metni, kısa yazma talimatı, Teknik istekte Temel'in özeti ve kavram anahtarları.
    const phiRequest = requests.find((r) => r.schema === NEWS_SCHEMA && r.user.includes('Introducing Phi-5'))!;
    assert.match(phiRequest.user, /seven billion parameter/);
    assert.match(phiRequest.system, /Kavram işaretleme/);
    assert.match(phiRequest.system, /Mağaza Kuralları \(App Store ve Google Play kuralları/);
    assert.match(phiRequest.system, /promotional: Reklam ve tanıtım denetimi/);
    assert.doesNotMatch(phiRequest.system, /imageQuery|Wikipedia/);
    const hnRequest = requests.find((r) => r.schema === NEWS_SCHEMA && r.user.includes('Hacker News:'))!;
    assert.match(hnRequest.user, /Haber metnine ulaşılamadı/);
    const deepRequest = requests.find((r) => r.schema === DEEP_SCHEMA && r.user.includes('seven billion'))!;
    assert.match(deepRequest.user, /phi5 = Phi-5; parametre = Parametre/);
    assert.match(deepRequest.user, /Temel anlatımın bölüm başlıkları: "Küçük model nasıl akıl yürütüyor\?"/);
    assert.match(deepRequest.user, /toplam 1\.000-1\.500 kelime/, 'önemli haberde teknik yazı daha uzun istenir');
    // Kısa kalan yanıt bir kez daha istenir.
    assert.ok(requests.some((r) => r.schema === NEWS_SCHEMA && /Önceki denemende Temel anlatım \d+ kelimeydi/.test(r.user)));

    assert.equal(meta.editor.model, 'test/editor');
    assert.equal(meta.editor.written, 6);
    assert.equal(meta.editor.pending, 0);
    assert.equal(meta.editor.inputTokens, requests.length * 1000);

    // İlk çalışmada yazılmış haber yokken haftalık özet haber başlıklarından kurulur.
    const weekly1: Weekly = JSON.parse(await readFile(join(out, 'v1', 'weekly.json'), 'utf8'));
    assert.equal(weekly1.writer, 'auto');

    // İkinci çalışmada yazılmış haberler tekrar yazılmaz; haftalık özet yapay zekâyla yazılır.
    const second = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    const again = fakeEditor();
    await runPipeline({ outDir: second, previousDir: out, now: new Date(NOW.getTime() + 3_600_000), fetchers: fetchers(), extrasMaxRequests: 0, llm: again.client });
    assert.deepEqual(again.requests.map((r) => r.schema), [WEEKLY_SCHEMA]);
    assert.match(again.requests[0].user, /## ai \(Yapay Zeka\): 6 haber/);
    const weekly: Weekly = JSON.parse(await readFile(join(second, 'v1', 'weekly.json'), 'utf8'));
    assert.equal(weekly.writer, 'ai');
    assert.deepEqual(weekly.areas.ai, { badge: '1 yeni küçük model', detail: 'Microsoft Phi-5 modelini yayımladı.' });
    assert.equal(weekly.areas.gamedev, undefined);
    assert.deepEqual(weekly.topics, { 'ai/Modeller': 'Küçük modeller ve yerel çalıştırma' });

    // Üçüncü çalışmada (özet yeni) hiç istek yapılmaz.
    const third = fakeEditor();
    await runPipeline({ outDir: await mkdtemp(join(tmpdir(), 'tp-ai-')), previousDir: second, now: new Date(NOW.getTime() + 7_200_000), fetchers: fetchers(), extrasMaxRequests: 0, llm: third.client });
    assert.equal(third.requests.length, 0);

    // Akıştan düşmüş ama arşivde duran yazılmış haber akışa geri alınır ve yeniden yazılmaz.
    const pruned = await readEnvelope<NewsItem>(second, 'news');
    const dropped = pruned.items.find((n) => n.content !== null && !n.hidden)!;
    pruned.items = pruned.items.filter((n) => n.id !== dropped.id);
    await writeFile(join(second, 'v1', 'news.json'), JSON.stringify(pruned));
    const fourthOut = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    const fourth = fakeEditor();
    await runPipeline({ outDir: fourthOut, previousDir: second, now: new Date(NOW.getTime() + 7_200_000), fetchers: fetchers(), extrasMaxRequests: 0, llm: fourth.client });
    const restored = (await readEnvelope<NewsItem>(fourthOut, 'news')).items.find((n) => n.id === dropped.id);
    assert.ok(restored, 'arşivdeki haber akışa döner');
    assert.deepEqual(restored!.content, dropped.content);
    assert.equal(fourth.requests.length, 0, 'geri alınan haber yeniden yazılmaz');
  });

  it('Türkçe harfleri olmadan yazılan yanıtı bir kez daha ister', async () => {
    const { client, requests } = fakeEditor();
    const ascii = 'Bu metin turkce harfler olmadan yazildi ve guvenlik acigini anlatiyor. '.repeat(12);
    let first = true;
    const wrapped: LlmClient = {
      model: client.model,
      async complete<T>(request: LlmRequest) {
        const res = await client.complete<T>(request);
        if (request.schema === NEWS_SCHEMA && first && request.user.includes('Introducing Phi-5')) {
          first = false;
          const data = { ...(res.data as Record<string, unknown>), overview: ascii, title: 'Kucuk model', sections: [{ heading: 'Baslik', paragraphs: [ascii] }] };
          return { ...res, data: data as T };
        }
        return res;
      },
    };
    const out = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    await runPipeline({ outDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: wrapped, aiConcurrency: 1 });
    const retry = requests.find((r) => r.user.includes('Türkçe harfler (ç, ğ, ı, İ, ö, ş, ü) olmadan yazdın'));
    assert.ok(retry, 'Türkçe harf uyarısıyla yeniden istenmeli');
    const news = await readEnvelope<NewsItem>(out, 'news');
    const phi = news.items.find((n) => n.titleOriginal.startsWith('Introducing Phi-5'))!;
    assert.match(phi.content!.simple.overview, /Özet paragrafı/);
  });

  it('başlığı Türkçe harfsiz yazılan yanıtı bir kez daha ister (canlı veride "acigi yayilmaya basladi")', async () => {
    const { client, requests } = fakeEditor();
    let first = true;
    let firstTitle = '';
    const wrapped: LlmClient = {
      model: client.model,
      async complete<T>(request: LlmRequest) {
        const res = await client.complete<T>(request);
        if (request.schema === NEWS_SCHEMA && first && request.user.includes('Introducing Phi-5')) {
          first = false;
          const data = res.data as Record<string, unknown>;
          firstTitle = 'Kucuk model acigi kapatti';
          const overview = `${String(data.overview)} Küçük model açığı kapattı ve küçük cihazlarda çalışıyor.`;
          return { ...res, data: { ...data, title: firstTitle, overview } as T };
        }
        return res;
      },
    };
    const out = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    await runPipeline({ outDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: wrapped, aiConcurrency: 1 });
    assert.ok(requests.some((r) => r.user.includes('başlığı ya da spotu Türkçe harfler')), 'başlık uyarısıyla yeniden istenmeli');
    const news = await readEnvelope<NewsItem>(out, 'news');
    const phi = news.items.find((n) => n.titleOriginal.startsWith('Introducing Phi-5'))!;
    assert.notEqual(phi.titleTr, firstTitle);
    assert.doesNotMatch(phi.titleTr!, /Kucuk|acigi/);
  });

  it('teknolojiyle ilgisiz haberi gizler ve bir daha yazmaz', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    const { client } = fakeEditor({ irrelevant: (user) => user.includes('Show HN') });
    await runPipeline({ outDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: client });
    const news = await readEnvelope<NewsItem>(out, 'news');
    const hidden = news.items.filter((n) => n.hidden);
    assert.equal(hidden.length, 1);
    assert.equal(hidden[0].writer, 'ai');
    assert.equal(hidden[0].content, null);

    const again = fakeEditor();
    await runPipeline({ outDir: await mkdtemp(join(tmpdir(), 'tp-ai-')), previousDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: again.client });
    assert.ok(again.requests.every((r) => !r.user.includes('Show HN')));
  });

  it('bütçe ve ölümcül hatada durur, kalanları bekleyen bırakır', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    const budget = fakeEditor();
    const { meta } = await runPipeline({ outDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: budget.client, aiMaxItems: 3, aiConcurrency: 1 });
    assert.equal(budget.requests.filter((r) => r.schema === NEWS_SCHEMA && !r.user.includes('Önceki denemende')).length, 3);
    assert.equal(meta.editor.written, 3);
    assert.ok(meta.editor.pending > 0);
    const news = await readEnvelope<NewsItem>(out, 'news');
    // Yazım sırası (editorQueue) ayrı sınanıyor; burada yalnızca sınırda durulduğu denetlenir.
    assert.equal(news.items.filter((n) => n.writer === 'ai').length, 3);
    // Kota önce yeni haberlere gider: üçünün Temel anlatımı yazıldı, Teknik anlatımları sonraki çalışmaya kaldı.
    assert.ok(news.items.filter((n) => n.writer === 'ai').every((n) => n.writerVersion === NEWS_WRITER_VERSION - 1 && n.content !== null));
    assert.ok(budget.requests.every((r) => r.schema !== DEEP_SCHEMA));
    assert.equal(meta.editor.pending, news.items.length);

    // Sonraki çalışmada önce kalan yeni haberler yazılır; Temel anlatımı yayımlanmış haberlere yalnızca Teknik istenir.
    const writtenTitles = news.items.filter((n) => n.writer === 'ai').map((n) => n.titleOriginal);
    const next = fakeEditor();
    const nextOut = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    const second = await runPipeline({ outDir: nextOut, previousDir: out, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: next.client, aiConcurrency: 1 });
    const newsRequests = next.requests.filter((r) => r.schema === NEWS_SCHEMA);
    assert.ok(writtenTitles.every((t) => newsRequests.every((r) => !r.user.includes(t))), 'yayımlanmış Temel anlatım yeniden yazılmamalı');
    const firstDeep = next.requests.findIndex((r) => r.schema === DEEP_SCHEMA);
    const lastNews = next.requests.findLastIndex((r) => r.schema === NEWS_SCHEMA);
    assert.ok(firstDeep > lastNews, 'Teknik anlatımlar yeni haberlerden sonra');
    assert.equal(second.meta.editor.pending, 0);
    const done = await readEnvelope<NewsItem>(nextOut, 'news');
    assert.ok(done.items.every((n) => n.writerVersion === NEWS_WRITER_VERSION));

    const fatal = fakeEditor({ fatalAfter: 1 });
    const result = await runPipeline({
      outDir: await mkdtemp(join(tmpdir(), 'tp-ai-')),
      now: NOW,
      fetchers: fetchers(),
      extrasMaxRequests: 0,
      llm: fatal.client,
      aiConcurrency: 1,
    });
    // İlk haberin Temel anlatımı yazıldı ve yayına girdi; ikinci istek ölümcül hataya takıldı. Teknik anlatım sonraki
    // çalışmada yazılır.
    assert.equal(result.meta.editor.written, 1);
    assert.match(result.meta.editor.note ?? '', /kota/);
    assert.equal(fatal.requests.length, 2, 'ölümcül hatadan sonra yeni istek gönderilmemeli');
    const first = result.state.news.find((n) => n.writer === 'ai')!;
    assert.equal(first.writerVersion, NEWS_WRITER_VERSION - 1);
    assert.ok(first.content !== null);
  });

  it('editörden önceki işler istek sınırının yarısından fazlasını kullanamaz', async () => {
    // 2026-12-09 çalışması: yoğunluktaki (HTTP 503) yeniden denemeler de istek sayıldığı için haftalık özet, güvenlik
    // uyarıları ve alt başlık istekleri 35 isteğin tamamını tüketti; editör hiç istek gönderemedi (0 yazıldı, 0 belirteç).
    const inner = fakeEditor();
    let left = 20;
    const early: string[] = [];
    let atEditor: number | null = null;
    const client: LlmClient = {
      model: 'test/gemini',
      get requestsLeft() {
        return left;
      },
      async complete<T>(request: LlmRequest) {
        if (left <= 0) throw new LlmFatalError('istek sınırı');
        if (request.schema !== NEWS_SCHEMA && request.schema !== DEEP_SCHEMA) {
          // Ön işin isteği yeniden denemelerle 12 istek harcar ve yine de yoğunluğa takılır.
          early.push(request.system.slice(0, 40));
          left -= Math.min(12, left);
          throw new Error('HTTP 503 This model is currently experiencing high demand.');
        }
        atEditor ??= left;
        left--;
        return inner.client.complete<T>(request);
      },
    };
    // İlk çalışma haberleri yazar; alt başlık denetimi sıfırlanınca ikinci çalışmada haftalık özetten sonra alt başlık
    // isteği de sıraya girer.
    const first = await mkdtemp(join(tmpdir(), 'tp-ai-'));
    await runPipeline({ outDir: first, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: fakeEditor().client, aiMaxItems: 4, aiConcurrency: 1 });
    const newsFile = join(first, 'v1', 'news.json');
    const envelope = JSON.parse(await readFile(newsFile, 'utf8')) as Envelope<NewsItem>;
    for (const n of envelope.items) n.subtopicVersion = 0;
    await writeFile(newsFile, JSON.stringify(envelope));
    await rm(join(first, 'v1', 'weekly.json'), { force: true });
    const { meta } = await runPipeline({ outDir: await mkdtemp(join(tmpdir(), 'tp-ai-')), previousDir: first, now: NOW, fetchers: fetchers(), llm: client, aiConcurrency: 1 });
    // İlk ön iş bütçenin yarısından fazlasını harcadı; ikincisi istek göndermeden durur, kalan 8 istek editöre kalır.
    assert.equal(early.length, 1, `yalnızca bir ön iş istek göndermeli: ${early.join(' | ')}`);
    assert.equal(atEditor, 8);
    assert.ok(meta.editor.written > 0, 'editöre istek kalmalı');
    assert.match(meta.extras?.note ?? '', /editörüne ayrıldı/);
    assert.equal(meta.editor.failed, 0, 'istek sınırı yüzünden yazılamayan haber başarısız sayılmaz');
  });

  describe('Teknik anlatım payı', () => {
    // 2026-12-09: ~400 yeni haber beklerken 25 isteklik bütçenin tamamı Temel anlatıma gidiyordu; gün boyu yazılan
    // haberlerin hiçbirinde Teknik anlatım yoktu.
    const pending = (count: number): NewsItem[] =>
      Array.from({ length: count }, (_, i) => ({
        id: `n${i}`,
        url: `https://example.com/n${i}`,
        sourceId: 'bleepingcomputer',
        sourceName: 'BleepingComputer',
        sourceKind: 'news',
        // n0 en yeni haber.
        publishedAt: new Date(NOW.getTime() - i * 60_000).toISOString(),
        firstSeenAt: NOW.toISOString(),
        titleOriginal: `Haber ${i}`,
        excerptOriginal: 'Kısa açıklama.',
        titleTr: null,
        summaryTr: null,
        category: 'ai',
        area: 'ai',
        subtopic: null,
        subtopicVersion: 0,
        format: 'news',
        tags: [],
        translated: false,
        points: null,
        comments: null,
        discussionUrl: null,
        imageUrl: null,
        article: null,
        story: null,
        content: null,
        topics: [],
        importance: null,
        readingMinutes: null,
        writer: 'mt',
        writerVersion: 0,
        hidden: false,
      }) as NewsItem);
    const page = async () => ({ imageUrl: null, text: 'Uzun kaynak metni. '.repeat(40), description: '' });
    function budgetClient(limit: number) {
      const inner = fakeEditor();
      let left = limit;
      const client: LlmClient = {
        model: 'test/gemini',
        get requestsLeft() {
          return left;
        },
        async complete<T>(request: LlmRequest) {
          if (left <= 0) throw new LlmFatalError('Bu çalışmanın Gemini istek sınırına ulaşıldı.', { runLimit: true });
          left--;
          return inner.client.complete<T>(request);
        },
      };
      return { client, requests: inner.requests };
    }

    for (const concurrency of [1, 4]) {
      it(`istek sınırında en yeni haberlere Teknik anlatım da yazar (eşzamanlılık ${concurrency})`, async () => {
        const state: State = { news: pending(50), models: [], papers: [], repos: [], security: [] };
        const budget = budgetClient(12);
        // pipeline.ts'deki gibi: editör bülten çevirisine 2 istek bırakan görünümle çalışır.
        const summary = await runEditor(state, reserveRequests(budget.client, 2), { concurrency, fetchPage: page });

        const deep = state.news.filter((n) => n.content?.technical);
        assert.ok(deep.length >= 2, `en az iki Teknik anlatım: ${deep.length}`);
        const simple = state.news.filter((n) => n.writer === 'ai' && n.content !== null);
        assert.ok(simple.length > deep.length, 'Temel anlatımlar da yazılmalı');
        // Teknik anlatım, Temel anlatımı yazılmış haberlerin en yenilerine gider.
        const newest = [...simple].sort((a, b) => Date.parse(b.publishedAt) - Date.parse(a.publishedAt)).slice(0, deep.length);
        assert.deepEqual(deep.map((n) => n.id).sort(), newest.map((n) => n.id).sort());
        assert.ok(deep.every((n) => n.writerVersion === NEWS_WRITER_VERSION));
        // Bülten çevirisinin 2 isteği korunur; Teknik pay yüzünden duran aşama sağlayıcı durması ya da başarısızlık değil.
        assert.equal(budget.client.requestsLeft, 2);
        assert.equal(summary.providerStop, false);
        assert.equal(summary.failed, 0);
        assert.equal(summary.fatal, true);
        assert.match(summary.note ?? '', /istek sınırına/);
        assert.equal(summary.written, simple.length);
      });
    }

    it('Teknik anlatımı bekleyen haber yoksa artan pay yeni haberlere döner', async () => {
      const state: State = { news: pending(50), models: [], papers: [], repos: [], security: [] };
      // Temel anlatımı başarısız olan haber Teknik anlatıma sayılmaz: hiçbir yanıt uygulanamaz.
      const budget = budgetClient(12);
      const broken: LlmClient = {
        model: 'test/gemini',
        get requestsLeft() {
          return budget.client.requestsLeft;
        },
        async complete<T>(request: LlmRequest) {
          await budget.client.complete(request);
          return { data: {} as T, usage: { inputTokens: 0, outputTokens: 0 } };
        },
      };
      const summary = await runEditor(state, reserveRequests(broken, 2), { concurrency: 1, fetchPage: page });
      assert.ok(budget.requests.every((r) => r.schema === NEWS_SCHEMA), 'Teknik istek gönderilmemeli');
      // Payın tamamı (10 istek) Temel anlatım denemelerine gitti.
      assert.equal(budget.requests.length, 10);
      assert.equal(budget.client.requestsLeft, 2);
      assert.equal(summary.providerStop, false);
    });

    it('sınırsız istemcide sıra değişmez: önce bütün yeni haberler', async () => {
      const state: State = { news: pending(5), models: [], papers: [], repos: [], security: [] };
      const { client, requests } = fakeEditor();
      await runEditor(state, client, { concurrency: 1, fetchPage: page, maxItems: 5 });
      assert.ok(requests.every((r) => r.schema === NEWS_SCHEMA));
      assert.equal(state.news.filter((n) => n.content?.technical).length, 0);
    });
  });

  it('önceki sürümün kayıtlarını yeni alanlarla tamamlar', async () => {
    const previous = await mkdtemp(join(tmpdir(), 'tp-old-'));
    await mkdir(join(previous, 'v1'), { recursive: true });
    const base = {
      url: 'https://example.com/a',
      sourceId: 'github-blog',
      sourceName: 'GitHub Blog',
      sourceKind: 'official',
      publishedAt: '2026-11-25T10:00:00.000Z',
      firstSeenAt: '2026-11-25T10:00:00.000Z',
      excerptOriginal: '',
      summaryTr: null,
      tags: [],
      translated: true,
      points: null,
      comments: null,
      discussionUrl: null,
    };
    const oldNews = { ...base, id: 'abc', titleOriginal: 'Old record', titleTr: 'Eski kayıt', category: 'software' };
    const v3 = {
      ...base,
      id: 'def',
      url: 'https://example.com/b',
      titleOriginal: 'Kubernetes 1.35 released',
      titleTr: 'Kubernetes 1.35 yayımlandı',
      category: 'industry',
      writer: 'ai',
      writerVersion: 3,
      story: {
        tldr: ['a', 'b', 'c'],
        why: 'Konteynerler yaygınlaştı.',
        simple: { intro: 'Kubernetes yeni sürümünü yayımladı.', sections: [{ heading: 'Yenilikler', body: 'Kubernetes ve kubelet değişti.' }] },
        technical: null,
        glossary: [{ term: 'kubelet', definition: 'Düğüm ajanı.', analogy: '', usage: 'Podları çalıştırır.', origin: '' }],
        basis: 'full',
      },
      article: { intro: 'x', primer: [], sections: [{ heading: 'h', body: 'b' }] },
    };
    // Teknik anlatımı Türkçe harfler olmadan yazılmış eski kayıt: teknik anlatım yayımlanmaz.
    const ascii = 'Bu teknik metin turkce harfler olmadan yazildi ve konteyner mimarisini anlatiyor. '.repeat(10);
    (v3.story as Record<string, unknown>).technical = { intro: ascii, sections: [{ heading: 'Mimari', body: ascii }] };
    const general = { ...base, id: 'jkl', url: 'https://example.com/d', sourceId: 'hacker-news', sourceName: 'Hacker News', titleOriginal: 'Warren Buffett has died', titleTr: 'Warren Buffett hayatını kaybetti', category: 'industry' };
    const gone = { ...base, id: 'ghi', url: 'https://example.com/c', sourceId: 'nasa', sourceName: 'NASA', titleOriginal: 'Moon', titleTr: 'Ay', category: 'science' };
    await writeFile(join(previous, 'v1', 'news.json'), JSON.stringify({ schemaVersion: 1, generatedAt: NOW.toISOString(), items: [oldNews, v3, gone, general] }));
    const out = await mkdtemp(join(tmpdir(), 'tp-new-'));
    const none: Fetchers = { ...fetchers(), feed: async () => [], hackerNews: async () => [] };
    await runPipeline({ outDir: out, previousDir: previous, now: NOW, fetchers: none });
    const news = await readEnvelope<NewsItem>(out, 'news');
    assert.deepEqual(news.items.map((n) => n.id).sort(), ['abc', 'def', 'jkl'], 'kaldırılan kaynağın haberi yayımlanmaz');
    assert.equal(news.items.find((n) => n.id === 'jkl')!.area, null, 'alanı belirlenemeyen genel haber gösterilmez');
    const old = news.items.find((n) => n.id === 'abc')!;
    assert.equal(old.category, 'dev');
    assert.equal(old.area, 'software');
    assert.equal(old.subtopic, null);
    assert.equal(old.writer, 'mt');
    assert.equal(old.content, null);
    assert.equal(old.hidden, false);
    const converted = news.items.find((n) => n.id === 'def')!;
    assert.equal(converted.area, 'cloud');
    assert.equal(converted.subtopic, 'Kubernetes');
    assert.equal(converted.category, 'cloud');
    assert.equal(converted.article, null);
    assert.equal(converted.content!.simple.sections[0].paragraphs[0], 'Kubernetes ve [[kubelet|kubelet]] değişti.');
    assert.equal(converted.content!.background, 'Konteynerler yaygınlaştı.');
    assert.equal(converted.writerVersion, 3, 'yeni editör yeniden yazacak');
    assert.equal(converted.content!.technical, null, 'Türkçe harfsiz teknik anlatım yayımlanmaz');
  });
});

describe('Claude API istemcisi', () => {
  function fakeFetch(responses: { status: number; body: unknown; headers?: Record<string, string> }[]) {
    const calls: { url: string; init: RequestInit }[] = [];
    const impl = (async (url: string, init: RequestInit) => {
      calls.push({ url, init });
      const next = responses.shift()!;
      return new Response(JSON.stringify(next.body), { status: next.status, headers: next.headers });
    }) as unknown as typeof fetch;
    return { impl, calls };
  }
  const SCHEMA = { type: 'object', additionalProperties: false, properties: { description: { type: 'string' } }, required: ['description'] };
  const request: LlmRequest = { system: 'Talimat', user: 'Girdi', schema: SCHEMA, maxTokens: 500 };
  const success = {
    content: [{ type: 'text', text: '{"description":"Açıklama"}' }],
    stop_reason: 'end_turn',
    usage: { input_tokens: 10, output_tokens: 5, cache_read_input_tokens: 90 },
  };

  it('yapılandırılmış çıktı ister ve yanıtı çözer', async () => {
    const { impl, calls } = fakeFetch([{ status: 200, body: success }]);
    const client = anthropicClient({ apiKey: 'test-key', fetchImpl: impl });
    const res = await client.complete<{ description: string }>(request);
    assert.equal(res.data.description, 'Açıklama');
    assert.deepEqual(res.usage, { inputTokens: 100, outputTokens: 5 });
    assert.equal(calls[0].url, 'https://api.anthropic.com/v1/messages');
    const headers = calls[0].init.headers as Record<string, string>;
    assert.equal(headers['x-api-key'], 'test-key');
    assert.equal(headers['anthropic-version'], '2023-06-01');
    const body = JSON.parse(String(calls[0].init.body));
    assert.equal(body.model, 'claude-haiku-5-5');
    assert.deepEqual(body.thinking, { type: 'disabled' });
    assert.equal(body.output_config.effort, 'low');
    assert.equal(body.output_config.format.type, 'json_schema');
    assert.deepEqual(body.output_config.format.schema, SCHEMA);
    assert.deepEqual(body.system[0].cache_control, { type: 'ephemeral' });
  });

  it('yoğunlukta bekleyip yeniden dener, kesilen yanıtta sınırı büyütür', async () => {
    const { impl, calls } = fakeFetch([
      { status: 529, body: { error: { message: 'Overloaded' } }, headers: { 'retry-after': '0' } },
      { status: 200, body: { ...success, stop_reason: 'max_tokens' } },
      { status: 200, body: success },
    ]);
    const client = anthropicClient({ apiKey: 'k', fetchImpl: impl });
    const res = await client.complete<{ description: string }>(request);
    assert.equal(res.data.description, 'Açıklama');
    assert.equal(calls.length, 3);
    assert.equal(JSON.parse(String(calls[2].init.body)).max_tokens, 1000);
  });

  it('geçersiz anahtarda ölümcül hata fırlatır', async () => {
    const { impl } = fakeFetch([{ status: 401, body: { error: { message: 'invalid x-api-key' } } }]);
    const client = anthropicClient({ apiKey: 'bad', fetchImpl: impl });
    await assert.rejects(client.complete(request), LlmFatalError);
  });

  describe('Gemini', () => {
    const ok = (text = '{"description":"Açıklama"}', finishReason = 'STOP') => ({
      candidates: [{ content: { parts: [{ text }] }, finishReason }],
      usageMetadata: { promptTokenCount: 40, candidatesTokenCount: 12, thoughtsTokenCount: 3 },
    });
    const quota = (quotaId: string, retryDelay?: string) => ({
      error: {
        code: 429,
        status: 'RESOURCE_EXHAUSTED',
        message: 'Quota exceeded',
        details: [
          { '@type': 'type.googleapis.com/google.rpc.QuotaFailure', violations: [{ quotaId }] },
          ...(retryDelay ? [{ '@type': 'type.googleapis.com/google.rpc.RetryInfo', retryDelay }] : []),
        ],
      },
    });
    const noSleep = async () => {};

    it('JSON şemasıyla ister, yanıtı ve kullanımı çözer', async () => {
      const { impl, calls } = fakeFetch([{ status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'g-key', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep });
      const res = await client.complete<{ description: string }>(request);
      assert.equal(res.data.description, 'Açıklama');
      assert.deepEqual(res.usage, { inputTokens: 40, outputTokens: 15 });
      assert.equal(calls[0].url, 'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent');
      assert.equal((calls[0].init.headers as Record<string, string>)['x-goog-api-key'], 'g-key');
      const body = JSON.parse(String(calls[0].init.body));
      assert.equal(body.systemInstruction.parts[0].text, 'Talimat');
      assert.equal(body.generationConfig.responseMimeType, 'application/json');
      assert.equal(JSON.stringify(body.generationConfig.responseJsonSchema).includes('additionalProperties'), false);
      assert.equal(client.model, 'gemini-3.5-flash-lite');
    });

    it('dakika sınırında bekler, kesilen yanıtta sınırı büyütür', async () => {
      const waits: number[] = [];
      const { impl, calls } = fakeFetch([
        { status: 429, body: quota('GenerateRequestsPerMinutePerProjectPerModel-FreeTier', '7s') },
        { status: 200, body: ok('{"desc', 'MAX_TOKENS') },
        { status: 200, body: ok() },
      ]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: async (ms) => void waits.push(ms) });
      const res = await client.complete<{ description: string }>({ ...request, maxTokens: 9000 });
      assert.equal(res.data.description, 'Açıklama');
      assert.equal(calls.length, 3);
      assert.ok(waits.includes(8000));
      assert.equal(JSON.parse(String(calls[2].init.body)).generationConfig.maxOutputTokens, 18000);
    });

    it('günlük kota dolunca sıradaki modele geçer, hepsi dolunca durur', async () => {
      const { impl, calls } = fakeFetch([
        { status: 429, body: quota('GenerateRequestsPerDayPerProjectPerModel-FreeTier') },
        { status: 200, body: ok() },
        { status: 429, body: quota('GenerateRequestsPerDayPerProjectPerModel-FreeTier') },
      ]);
      const client = geminiClient({
        apiKey: 'k',
        models: ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite'],
        fetchImpl: impl,
        minIntervalMs: 0,
        sleepImpl: noSleep,
      });
      await client.complete(request);
      assert.match(calls[1].url, /gemini-3\.1-flash-lite/);
      assert.equal(client.model, 'gemini-3.1-flash-lite');
      // Günlük kota sağlayıcı tarafında bir durmadır: çalışmanın istek sınırı (runLimit) sayılmaz.
      await assert.rejects(client.complete(request), (e: unknown) => e instanceof LlmFatalError && !e.runLimit);
    });

    it('yoğunlukta (503) diğer modele geçer, yeniden denemeler istek sınırından düşer', async () => {
      const overloaded = { error: { code: 503, status: 'UNAVAILABLE', message: 'This model is currently experiencing high demand.' } };
      const { impl, calls } = fakeFetch([
        { status: 503, body: overloaded },
        { status: 503, body: overloaded },
        { status: 200, body: ok() },
        { status: 200, body: ok() },
      ]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 10 });
      const res = await client.complete<{ description: string }>(request);
      assert.equal(res.data.description, 'Açıklama');
      assert.deepEqual(calls.map((c) => /models\/([^:]+)/.exec(c.url)![1]), ['gemini-3.5-flash-lite', 'gemini-3.5-flash-lite', 'gemini-3.1-flash-lite']);
      assert.equal(client.model, 'gemini-3.1-flash-lite');
      assert.equal(client.requestsLeft, 7);
      // Sonraki istek doğrudan yanıt veren modelle başlar.
      await client.complete(request);
      assert.match(calls[3].url, /gemini-3\.1-flash-lite/);
    });

    it('yoğunlukta günlük kotası dolmuş modele geri dönmez', async () => {
      const overloaded = { error: { code: 503, message: 'high demand' } };
      const { impl, calls } = fakeFetch([
        { status: 429, body: quota('GenerateRequestsPerDayPerProjectPerModel-FreeTier') },
        { status: 503, body: overloaded },
        { status: 503, body: overloaded },
        { status: 200, body: ok() },
      ]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep });
      await client.complete(request);
      assert.ok(calls.slice(1).every((c) => !/gemini-3\.5-flash-lite/.test(c.url)));
    });

    it('Flash-Lite payı bitince Gemma 4 ile sürer, toplam bütçeyi aşmaz', async () => {
      const { impl, calls } = fakeFetch(Array.from({ length: 5 }, () => ({ status: 200, body: ok() })));
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 2, overflowRequests: 2 });
      assert.equal(client.requestsLeft, 4);
      for (let i = 0; i < 4; i++) await client.complete(request);
      assert.deepEqual(calls.map((c) => /models\/([^:]+)/.exec(c.url)![1]), [
        'gemini-3.5-flash-lite',
        'gemini-3.5-flash-lite',
        'gemma-4-31b-it',
        'gemma-4-31b-it',
      ]);
      // Özet, yanıt veren modellerin hepsini sırasıyla gösterir.
      assert.equal(client.model, 'gemini-3.5-flash-lite + gemma-4-31b-it');
      assert.equal(client.requestsLeft, 0);
      const limit = await client.complete(request).catch((e: unknown) => e);
      assert.ok(limit instanceof LlmFatalError && limit.runLimit);
    });

    // Sanal saat: beklemeler zamanlayıcı olarak sıraya girer, saat bir sonraki zamanlayıcıya atlar (eşzamanlı
    // beklemeler gerçekte olduğu gibi üst üste biner). İstekler gönderildikleri anla kaydedilir.
    function clocked(responses: { status: number; body: unknown }[]) {
      const clock = { now: 1_000_000 };
      const timers: { at: number; resolve: () => void }[] = [];
      const waits: number[] = [];
      const sentAt: number[] = [];
      const { impl: inner, calls } = fakeFetch(responses);
      const impl = (async (url: string, init: RequestInit) => {
        sentAt.push(clock.now);
        return inner(url, init);
      }) as unknown as typeof fetch;
      const sleepImpl = (ms: number) =>
        new Promise<void>((resolve) => {
          waits.push(ms);
          timers.push({ at: clock.now + Math.max(0, ms), resolve });
        });
      /** İş bitene kadar saati sıradaki zamanlayıcıya ilerletir. */
      async function settle<T>(work: Promise<T>): Promise<T> {
        let done = false;
        let outcome: { value?: T; error?: unknown; failed: boolean } = { failed: false };
        work.then(
          (value) => {
            done = true;
            outcome = { value, failed: false };
          },
          (error) => {
            done = true;
            outcome = { error, failed: true };
          },
        );
        for (let guard = 0; guard < 5000 && !done; guard++) {
          await new Promise((r) => setImmediate(r));
          if (done || timers.length === 0) continue;
          timers.sort((a, b) => a.at - b.at);
          const next = timers.shift()!;
          clock.now = Math.max(clock.now, next.at);
          next.resolve();
        }
        assert.ok(done, 'sanal saatte iş bitmedi');
        if (outcome.failed) throw outcome.error;
        return outcome.value as T;
      }
      return { clock, waits, sentAt, calls, impl, sleepImpl, nowImpl: () => clock.now, settle };
    }
    const big = (tokens: number) => ({
      candidates: [{ content: { parts: [{ text: '{"description":"Açıklama"}' }] }, finishReason: 'STOP' }],
      usageMetadata: { promptTokenCount: tokens, candidatesTokenCount: 900 },
    });
    // ~6.000 belirteçlik istem (3,2 karakter/belirteç tahminiyle).
    const longRequest: LlmRequest = { ...request, user: 'x'.repeat(19_200) };

    it('Gemma isteklerini dakikalık belirteç sınırına göre aralıklar (canlıda 4,5 sn arayla gidince HTTP 429)', async () => {
      const t = clocked([{ status: 200, body: big(6000) }, { status: 200, body: big(6000) }, { status: 200, body: big(6000) }]);
      const client = geminiClient({
        apiKey: 'k',
        models: ['gemma-4-31b-it'],
        fetchImpl: t.impl,
        minIntervalMs: 4500,
        sleepImpl: t.sleepImpl,
        nowImpl: t.nowImpl,
        maxRequests: 0,
        overflowRequests: 10,
        overflowTokensPerMinute: 10_000,
      });
      await t.settle(Promise.all([client.complete(longRequest), client.complete(longRequest), client.complete(longRequest)]));
      // İki istek (12.000 belirteç) aynı dakikaya sığmaz: her biri bir öncekinden en az bir dakika sonra gider.
      assert.equal(t.sentAt.length, 3);
      assert.ok(t.sentAt[1] - t.sentAt[0] >= 60_000, `ikinci istek ${t.sentAt[1] - t.sentAt[0]} ms sonra gitti`);
      assert.ok(t.sentAt[2] - t.sentAt[1] >= 60_000, `üçüncü istek ${t.sentAt[2] - t.sentAt[1]} ms sonra gitti`);
      assert.ok(t.sentAt[2] - t.sentAt[0] < 125_000);
      assert.equal(client.requestsLeft, 7);
    });

    it('küçük Gemma istekleri aynı dakikada birlikte gider', async () => {
      const t = clocked([{ status: 200, body: big(2000) }, { status: 200, body: big(2000) }]);
      const client = geminiClient({ apiKey: 'k', models: ['gemma-4-31b-it'], fetchImpl: t.impl, minIntervalMs: 0, sleepImpl: t.sleepImpl, nowImpl: t.nowImpl, maxRequests: 0, overflowRequests: 5, overflowTokensPerMinute: 10_000 });
      await t.settle(client.complete({ ...request, user: 'x'.repeat(6000) }));
      await t.settle(client.complete({ ...request, user: 'x'.repeat(6000) }));
      assert.equal(t.sentAt[1] - t.sentAt[0], 0);
    });

    it('Gemma dakika sınırı yanıtı istek payından ve denemelerden düşmez, söylenen süre beklenir', async () => {
      const perMinute = { status: 429, body: quota('GenerateContentInputTokensPerModelPerMinute-FreeTier', '20s') };
      const t = clocked([perMinute, perMinute, perMinute, perMinute, perMinute, perMinute, perMinute, { status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'k', models: ['gemma-4-31b-it'], fetchImpl: t.impl, minIntervalMs: 0, sleepImpl: t.sleepImpl, nowImpl: t.nowImpl, maxRequests: 0, overflowRequests: 3 });
      const res = await t.settle(client.complete<{ description: string }>(request));
      assert.equal(res.data.description, 'Açıklama');
      // 7 dakika sınırı yanıtı + 1 başarılı istek: varsayılan 6 deneme hakkı tükenmedi, paydan yalnızca 1 istek düştü.
      assert.equal(t.calls.length, 8);
      assert.equal(client.requestsLeft, 2);
      for (let i = 1; i < t.sentAt.length; i++) assert.ok(t.sentAt[i] - t.sentAt[i - 1] >= 21_000);
    });

    it('Gemma\'nın bu çalışmadaki süresi dolunca yeni istek göndermez; istek sınırı gibi durur', async () => {
      const t = clocked([{ status: 200, body: big(6000) }, { status: 200, body: big(6000) }]);
      const client = geminiClient({
        apiKey: 'k',
        fetchImpl: t.impl,
        minIntervalMs: 0,
        sleepImpl: t.sleepImpl,
        nowImpl: t.nowImpl,
        maxRequests: 0,
        overflowRequests: 20,
        overflowTokensPerMinute: 10_000,
        overflowUntil: t.clock.now + 30_000,
      });
      await t.settle(client.complete(longRequest));
      // İkinci istek ancak bir dakika sonra sığar; süre 30 sn sonra dolacağı için beklemeden durulur, gönderilmez.
      const stop = await t.settle(client.complete(longRequest).catch((e: unknown) => e));
      assert.ok(stop instanceof LlmFatalError && stop.runLimit, String(stop));
      assert.match((stop as Error).message, /gemma-4-31b-it için bu çalışmaya ayrılan süre doldu/);
      assert.equal(t.calls.length, 1);
      assert.deepEqual(t.waits, []);
      t.clock.now += 31_000;
      assert.equal(client.requestsLeft, 0);
      await assert.rejects(t.settle(client.complete(request)), (e: unknown) => e instanceof LlmFatalError && e.runLimit);
      assert.equal(t.calls.length, 1);
    });

    it('kalan istek, Gemma\'nın kalan süresine sığacak istek sayısını aşmaz', async () => {
      const t = clocked([]);
      const client = geminiClient({
        apiKey: 'k',
        fetchImpl: t.impl,
        minIntervalMs: 0,
        sleepImpl: t.sleepImpl,
        nowImpl: t.nowImpl,
        maxRequests: 25,
        overflowRequests: 35,
        overflowTokensPerMinute: 15_000,
        overflowUntil: t.clock.now + 10 * 60_000,
      });
      // ~9.000 belirteçlik istekle dakikada bir Gemma isteği: 25 Flash-Lite + 10 dakikada 10 Gemma isteği.
      assert.equal(client.requestsLeft, 35);
      t.clock.now += 5 * 60_000;
      assert.equal(client.requestsLeft, 30);
      t.clock.now += 5 * 60_000;
      assert.equal(client.requestsLeft, 25);
    });

    it('Flash-Lite yoğunken yalnızca o istek Gemma\'ya geçer, sonraki istekler Flash-Lite ile başlar', async () => {
      const overloaded = { status: 503, body: { error: { code: 503, message: 'high demand' } } };
      const { impl, calls } = fakeFetch([overloaded, overloaded, overloaded, overloaded, { status: 200, body: ok() }, { status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 10, overflowRequests: 5 });
      await client.complete(request);
      await client.complete(request);
      assert.deepEqual(calls.map((c) => /models\/([^:]+)/.exec(c.url)![1]), [
        'gemini-3.5-flash-lite',
        'gemini-3.5-flash-lite',
        'gemini-3.1-flash-lite',
        'gemini-3.1-flash-lite',
        'gemma-4-31b-it',
        'gemini-3.1-flash-lite',
      ]);
    });

    it('deneme çalışmasında Gemma yoğunken Flash-Lite\'a geçmez, özet Gemma\'yı gösterir', async () => {
      const overloaded = { status: 503, body: { error: { code: 503, message: 'high demand' } } };
      const { impl, calls } = fakeFetch([overloaded, overloaded, overloaded, { status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 0, overflowRequests: 6 });
      await client.complete(request);
      assert.ok(calls.every((c) => /gemma-4-31b-it/.test(c.url)));
      assert.equal(client.model, 'gemma-4-31b-it');
    });

    it('iki Flash-Lite modelinin günlük kotası dolunca Gemma 4 ile sürer', async () => {
      const daily = { status: 429, body: quota('GenerateRequestsPerDayPerProjectPerModel-FreeTier') };
      const { impl, calls } = fakeFetch([daily, daily, { status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 25, overflowRequests: 35 });
      const res = await client.complete<{ description: string }>(request);
      assert.equal(res.data.description, 'Açıklama');
      assert.match(calls[2].url, /gemma-4-31b-it/);
      // Flash-Lite payından kullanılmayan istekler de yedek modele kalır.
      assert.equal(client.requestsLeft, 57);
    });

    it('deneme çalışmasında (Flash-Lite payı 0) doğrudan Gemma 4 ile yazar', async () => {
      const { impl, calls } = fakeFetch([{ status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 0, overflowRequests: 12 });
      await client.complete(request);
      assert.match(calls[0].url, /gemma-4-31b-it/);
      assert.equal(client.requestsLeft, 11);
    });

    it('Gemma şemayı reddederse şemayı talimata ekler, JSON bloğunu metinden çıkarır', async () => {
      const { impl, calls } = fakeFetch([
        { status: 500, body: { error: { code: 500, status: 'INTERNAL', message: 'Internal error encountered.' } } },
        { status: 200, body: ok('Elbette:\n```json\n{"description":"Açıklama"}\n```') },
      ]);
      const client = geminiClient({ apiKey: 'k', models: ['gemma-4-31b-it'], fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 0, overflowRequests: 5 });
      const res = await client.complete<{ description: string }>(request);
      assert.equal(res.data.description, 'Açıklama');
      const first = JSON.parse(String(calls[0].init.body));
      const second = JSON.parse(String(calls[1].init.body));
      assert.ok(first.generationConfig.responseJsonSchema);
      assert.equal(second.generationConfig.responseJsonSchema, undefined);
      assert.match(second.systemInstruction.parts[0].text, /## Yanıt biçimi/);
    });

    it('şema zorlanmayan yanıtta zorunlu alan eksikse yeniden ister', async () => {
      const { impl, calls } = fakeFetch([
        { status: 200, body: ok('{"başka":"alan"}') },
        { status: 200, body: ok() },
      ]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep });
      const res = await client.complete<{ description: string }>(request);
      assert.equal(res.data.description, 'Açıklama');
      assert.equal(calls.length, 2);
    });

    it('bulunamayan modeli atlar', async () => {
      const { impl, calls } = fakeFetch([
        { status: 404, body: { error: { code: 404, message: 'models/gemini-3.5-flash-lite is not found for API version v1beta, or is not supported for generateContent.' } } },
        { status: 200, body: ok() },
      ]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep });
      await client.complete(request);
      assert.match(calls[1].url, /gemini-3\.1-flash-lite/);
    });

    it('yanıttaki JSON nesnesini açıklama ve kod bloğu içinden de okur', () => {
      assert.deepEqual(parseJsonText('{"a":1}'), { a: 1 });
      assert.deepEqual(parseJsonText('```json\n{"a":2}\n```'), { a: 2 });
      assert.deepEqual(parseJsonText('İşte yanıt: {"a":3} umarım yardımcı olur'), { a: 3 });
      assert.throws(() => parseJsonText('yanıt yok'));
    });

    it('ön işler için ayrılan istekleri editöre bırakır', async () => {
      const { impl } = fakeFetch(Array.from({ length: 4 }, () => ({ status: 200, body: ok() })));
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 4 });
      const early = reserveRequests(client, 2);
      assert.equal(early.requestsLeft, 2);
      await early.complete(request);
      await early.complete(request);
      await assert.rejects(early.complete(request), LlmFatalError);
      assert.equal(client.requestsLeft, 2);
      await client.complete(request);
      await client.complete(request);
      await assert.rejects(client.complete(request), LlmFatalError);
    });

    it('ayrılan paya inen görünüm çalışmanın istek sınırındaki hatayı verir', async () => {
      const { impl } = fakeFetch(Array.from({ length: 3 }, () => ({ status: 200, body: ok() })));
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 3 });
      const editor = reserveRequests(client, 2);
      await editor.complete(request);
      const reserved = await editor.complete(request).catch((e: unknown) => e);
      assert.ok(reserved instanceof LlmFatalError && reserved.runLimit);
      assert.match(reserved.message, /^Bu çalışmanın Gemini istek sınırına ulaşıldı; kalan kayıtlar sonraki çalışmada yazılacak\.$/);
      await client.complete(request);
      await client.complete(request);
      const limit = await client.complete(request).catch((e: unknown) => e);
      assert.ok(limit instanceof LlmFatalError && limit.runLimit);
      assert.match(limit.message, /^Bu çalışmanın Gemini istek sınırına \(3\) ulaşıldı;/);
    });

    it('çalışma başına istek sınırını aşmaz', async () => {
      const { impl } = fakeFetch([{ status: 200, body: ok() }, { status: 200, body: ok() }]);
      const client = geminiClient({ apiKey: 'k', fetchImpl: impl, minIntervalMs: 0, sleepImpl: noSleep, maxRequests: 1 });
      await client.complete(request);
      await assert.rejects(client.complete(request), LlmFatalError);
    });

    it('şemadan desteklenmeyen anahtarları çıkarır', () => {
      assert.deepEqual(geminiSchema({ type: 'object', additionalProperties: false, properties: { a: { type: 'array', items: { type: 'object', additionalProperties: false } } } }), {
        type: 'object',
        properties: { a: { type: 'array', items: { type: 'object' } } },
      });
    });
  });
});
