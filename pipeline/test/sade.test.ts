import assert from 'node:assert/strict';
import { mkdtemp, readdir, readFile, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { runPipeline } from '../src/pipeline.ts';
import { plainCve, plainWeekly } from '../src/plaintext.ts';
import type { Cve } from '../src/sources/trackers.ts';
import type { Envelope, NewsItem } from '../src/types.ts';
import { plainTr } from '../src/util.ts';
import type { Weekly } from '../src/weekly.ts';
import { fakeEditor, fetchers, NOW } from './support.ts';

const BAD = /[âÂîÎûÛ—–]/;

describe('plainTr: şapkalı harf ve uzun çizgi', () => {
  it('şapkalı harfleri şapkasız yazar', () => {
    assert.equal(plainTr('Yapay zekâ, kâr, hâlâ, resmî, Kâğıt'), 'Yapay zeka, kar, hala, resmi, Kağıt');
    assert.equal(plainTr('YAPAY ZEKÂ ÎÛ ûî'), 'YAPAY ZEKA IU ui');
  });

  it('cümle arasındaki uzun çizgi virgül olur', () => {
    assert.equal(plainTr('Model yayımlandı — ancak erişim sınırlı.'), 'Model yayımlandı, ancak erişim sınırlı.');
    assert.equal(plainTr('Model yayımlandı—ancak erişim sınırlı.'), 'Model yayımlandı, ancak erişim sınırlı.');
    assert.equal(plainTr('Rust – Go karşılaştırması'), 'Rust, Go karşılaştırması');
    assert.equal(plainTr('Üç şirket — Google, Meta ve OpenAI — açıklama yaptı.'), 'Üç şirket, Google, Meta ve OpenAI, açıklama yaptı.');
  });

  it('çift noktalama işareti üretmez', () => {
    assert.equal(plainTr('Birinci, — ikinci'), 'Birinci, ikinci');
    assert.equal(plainTr('Bitti. — Yeni cümle'), 'Bitti. Yeni cümle');
    assert.equal(plainTr('Soru mu? — Evet'), 'Soru mu? Evet');
    assert.equal(plainTr('Sonunda —.'), 'Sonunda.');
    assert.equal(plainTr('Sonunda —, devam'), 'Sonunda, devam');
    assert.equal(plainTr('Biter —'), 'Biter');
    assert.equal(plainTr('A —— B'), 'A, B');
    assert.equal(plainTr('(— ara not)'), '(ara not)');
    assert.doesNotMatch(plainTr('a — , b — . c —; d'), /,\s*[,.;]|[,.;]\s*,/);
  });

  it('satır ve madde başındaki çizgiyi siler', () => {
    assert.equal(plainTr('— Yamayı uygulayın'), 'Yamayı uygulayın');
    assert.equal(plainTr('– Yamayı uygulayın'), 'Yamayı uygulayın');
    assert.equal(plainTr('Önlemler:\n— Yamayı uygulayın\n  – Kayıtları inceleyin'), 'Önlemler:\nYamayı uygulayın\n  Kayıtları inceleyin');
  });

  it('sayı ve sürüm aralığındaki kısa çizgi tire olur', () => {
    assert.equal(plainTr('Sürüm 1.2–1.5 etkileniyor'), 'Sürüm 1.2-1.5 etkileniyor');
    assert.equal(plainTr('2024–2026 döneminde'), '2024-2026 döneminde');
    assert.equal(plainTr('2024 – 2026 döneminde'), '2024-2026 döneminde');
    assert.equal(plainTr('v1.2–v1.5 arası'), 'v1.2-v1.5 arası');
    assert.equal(plainTr('15.02.0 – 15.02.1748.039 öncesi'), '15.02.0-15.02.1748.039 öncesi');
  });

  it('kavram işaretinde anahtara dokunmaz, yalnızca etiketi sadeleştirir', () => {
    assert.equal(plainTr('Bu [[yapay-zeka|yapay zekâ]] — ve [[a–b|Kâr—Zarar]] tablosu'), 'Bu [[yapay-zeka|yapay zeka]], ve [[a–b|Kar, Zarar]] tablosu');
    assert.equal(plainTr('[[x|— etiket]] devam'), '[[x|etiket]] devam');
  });

  it('dokunulacak bir şey yoksa metni aynen döndürür ve tekrar uygulanabilir', () => {
    const text = 'Kısa çizgi (e-posta), 1,5 milyar, Node.js 24 - normal tire.';
    assert.equal(plainTr(text), text);
    assert.equal(plainTr(null), null);
    const once = plainTr('Yapay zekâ — 2024–2026: “— alıntı” ve sonu —');
    assert.equal(plainTr(once), once);
    assert.doesNotMatch(once, BAD);
  });
});

describe('yayında Türkçe metinler sadeleşir', () => {
  it('CVE bülteni ve haftalık özet: Türkçe alanlar değişir, özgün metin ve anahtarlar korunur', () => {
    const cve = {
      id: 'CVE-2026-1', descriptionOriginal: 'Original — text', title: 'CNA title — x', url: 'https://nvd.nist.gov/vuln/detail/CVE-2026-1',
      titleTr: 'Kritik açık — yamalayın', summaryTr: 'Yapay zekâ', actionsTr: ['— Güncelleyin'], descriptionTr: 'Kâr — zarar',
      versions: ['4.8 – 4.8.1 öncesi'],
      bulletin: { name: 'Açık — adı', intro: 'Giriş — metni', actions: ['— Önlem'], attackPath: null, weakness: 'Zayıflık — türü' },
    } as unknown as Cve;
    const out = plainCve(cve);
    assert.equal(out.titleTr, 'Kritik açık, yamalayın');
    assert.equal(out.summaryTr, 'Yapay zeka');
    assert.deepEqual(out.actionsTr, ['Güncelleyin']);
    assert.equal(out.descriptionTr, 'Kar, zarar');
    assert.deepEqual(out.versions, ['4.8-4.8.1 öncesi']);
    assert.deepEqual(out.bulletin, { name: 'Açık, adı', intro: 'Giriş, metni', actions: ['Önlem'], attackPath: null, weakness: 'Zayıflık, türü' });
    assert.equal(out.descriptionOriginal, 'Original — text');
    assert.equal(out.title, 'CNA title — x');

    const weekly = { schemaVersion: 1, generatedAt: '', writer: 'ai', areas: { ai: { badge: '1 model — yeni', detail: 'Yapay zekâ' } }, topics: { 'ai/Modeller': 'Modeller — yerel' } } as Weekly;
    assert.deepEqual(plainWeekly(weekly).areas, { ai: { badge: '1 model, yeni', detail: 'Yapay zeka' } });
    assert.deepEqual(plainWeekly(weekly).topics, { 'ai/Modeller': 'Modeller, yerel' });
  });

  it('önceki yayından taşınan haberler de temizlenir (akış, arşiv, aylık kartlar, paylaşım sayfası)', async () => {
    const first = await mkdtemp(join(tmpdir(), 'tp-sade-'));
    await runPipeline({ outDir: first, now: NOW, fetchers: fetchers(), extrasMaxRequests: 0, llm: fakeEditor().client });
    const newsPath = join(first, 'v1', 'news.json');
    const feed: Envelope<NewsItem> = JSON.parse(await readFile(newsPath, 'utf8'));
    const item = feed.items.find((n) => n.content !== null && !n.hidden && n.area !== null)!;
    assert.ok(item, 'okunabilir haber var');
    item.titleOriginal = 'AI — a new era';
    item.titleTr = 'Yapay zekâ — yeni dönem';
    item.summaryTr = '— Kârlılık 2024–2026 arasında arttı';
    item.topics = ['Yapay zekâ'];
    item.content!.simple.overview = `Özet — ${item.content!.simple.overview} [[phi5|Zekâ—Phi]]`;
    item.content!.simple.sections[0].heading = 'Başlık — alt başlık';
    item.content!.background = 'Arka plan – hikâye.';
    const [key] = Object.keys(item.content!.terms);
    item.content!.terms[key] = { ...item.content!.terms[key], tag: 'YAPAY ZEKÂ', title: 'Başlık — x', desc: 'Tanım — y', example: '— Örnek' };
    await writeFile(newsPath, JSON.stringify(feed));
    const weeklyPath = join(first, 'v1', 'weekly.json');
    const weekly: Weekly = JSON.parse(await readFile(weeklyPath, 'utf8'));
    weekly.areas.ai = { badge: '1 model — yeni', detail: 'Yapay zekâ haberi' };
    await writeFile(weeklyPath, JSON.stringify(weekly));

    const second = await mkdtemp(join(tmpdir(), 'tp-sade-'));
    const quiet = { ...fetchers(), feed: async () => [], hackerNews: async () => [] };
    await runPipeline({ outDir: second, previousDir: first, now: new Date(NOW.getTime() + 3_600_000), fetchers: quiet, extrasMaxRequests: 0 });

    const after: Envelope<NewsItem> = JSON.parse(await readFile(join(second, 'v1', 'news.json'), 'utf8'));
    const same = after.items.find((n) => n.id === item.id)!;
    assert.equal(same.titleOriginal, 'AI — a new era', 'özgün başlık değişmez');
    assert.equal(same.titleTr, 'Yapay zeka, yeni dönem');
    assert.equal(same.summaryTr, 'Karlılık 2024-2026 arasında arttı');
    assert.deepEqual(same.topics, ['Yapay zeka']);
    assert.match(same.content!.simple.overview, /^Özet, .*\[\[phi5\|Zeka, Phi\]\]$/);
    assert.equal(same.content!.simple.sections[0].heading, 'Başlık, alt başlık');
    assert.equal(same.content!.background, 'Arka plan, hikaye.');
    assert.deepEqual(
      { tag: same.content!.terms[key].tag, title: same.content!.terms[key].title, desc: same.content!.terms[key].desc, example: same.content!.terms[key].example },
      { tag: 'YAPAY ZEKA', title: 'Başlık, x', desc: 'Tanım, y', example: 'Örnek' },
    );

    // Yayımlanan dosyalarda özgün dildeki alanlar dışında şapkalı harf ve uzun çizgi kalmaz.
    const offenders: string[] = [];
    const scan = (value: unknown, path: string): void => {
      if (typeof value === 'string') {
        if (BAD.test(value)) offenders.push(`${path}: ${value.slice(0, 60)}`);
      } else if (Array.isArray(value)) value.forEach((v, i) => scan(v, `${path}[${i}]`));
      else if (value && typeof value === 'object') {
        for (const [k, v] of Object.entries(value)) if (!/Original$/.test(k)) scan(v, `${path}.${k}`);
      }
    };
    const archiveDir = join(second, 'v1', 'archive');
    const files = [
      join(second, 'v1', 'news.json'),
      join(second, 'v1', 'weekly.json'),
      ...(await readdir(archiveDir)).filter((f) => f.endsWith('.json')).map((f) => join(archiveDir, f)),
      ...(await readdir(join(archiveDir, 'months'))).map((f) => join(archiveDir, 'months', f)),
    ];
    for (const file of files) scan(JSON.parse(await readFile(file, 'utf8')), file);
    assert.deepEqual(offenders, []);
    const page = await readFile(join(second, 'h', `${item.id}.html`), 'utf8');
    assert.doesNotMatch(page, BAD);
    assert.match(page, /<title>Yapay zeka, yeni dönem \| TechPulse<\/title>/);
  });
});
