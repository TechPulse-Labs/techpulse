import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readFile, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { runPipeline } from '../src/pipeline.ts';
import { loadArchive, writeCardPages } from '../src/share.ts';
import { SCHEMA_VERSION } from '../src/types.ts';
import { HttpError, isNotFound, previousReadFailed } from '../src/util.ts';
import { loadMonthCards } from '../src/yearcards.ts';

const NOW = new Date('2026-12-08T10:00:00.000Z');
const SHARE = { siteUrl: 'https://example.github.io/techpulse', apkUrl: 'https://example.com/TechPulse.apk' };

async function previousDir(files: Record<string, string>): Promise<string> {
  const dir = await mkdtemp(join(tmpdir(), 'tp-onceki-'));
  for (const [path, body] of Object.entries(files)) {
    await mkdir(join(dir, path, '..'), { recursive: true });
    await writeFile(join(dir, path), body);
  }
  return dir;
}

describe('önceki yayın okunamazsa', () => {
  it('dosya yoksa (404, ENOENT) ilk çalışma sayılır; başka hata çalışmayı durdurur', () => {
    assert.equal(isNotFound(new HttpError(404, 'HTTP 404')), true);
    assert.equal(isNotFound(Object.assign(new Error('yok'), { code: 'ENOENT' })), true);
    assert.equal(isNotFound(new HttpError(503, 'HTTP 503')), false);
    assert.equal(isNotFound(new SyntaxError('Unexpected end of JSON input')), false);
    assert.doesNotThrow(() => previousReadFailed('news.json', new HttpError(404, 'HTTP 404')));
    assert.throws(() => previousReadFailed('news.json', new HttpError(502, 'HTTP 502')), /yayımlanmayacak/);
    assert.throws(() => previousReadFailed('news.json', new Error('The operation was aborted due to timeout')), /yayımlanmayacak/);
  });

  it('bozuk news.json varken veri hattı yayın üretmeden durur', async () => {
    const dir = await previousDir({ 'v1/news.json': '{"schemaVersion": ' });
    const out = await mkdtemp(join(tmpdir(), 'tp-onceki-out-'));
    await assert.rejects(runPipeline({ outDir: out, previousDir: dir, now: NOW }), /news\.json okunamadı/);
    await assert.rejects(readFile(join(out, 'v1', 'news.json')), { code: 'ENOENT' });
  });

  it('30 günlük arşivde okunamayan bir gün dosyası sessizce atlanmaz', async () => {
    const dir = await previousDir({
      'v1/archive/index.json': JSON.stringify({ schemaVersion: SCHEMA_VERSION, generatedAt: NOW.toISOString(), ids: { a: '2026-12-07' } }),
      'v1/archive/2026-12-07.json': '<html>502 Bad Gateway</html>',
    });
    await assert.rejects(loadArchive({ previousDir: dir }, NOW), /2026-12-07\.json okunamadı/);
  });

  it('arşivin gün dosyası hiç yoksa (404) çalışma sürer', async () => {
    const dir = await previousDir({
      'v1/archive/index.json': JSON.stringify({ schemaVersion: SCHEMA_VERSION, generatedAt: NOW.toISOString(), ids: { a: '2026-12-07' } }),
    });
    assert.equal((await loadArchive({ previousDir: dir }, NOW)).size, 0);
  });

  it('bir yıllık kartlarda okunamayan ay dosyası çalışmayı durdurur; hiç arşiv yoksa boş başlar', async () => {
    const broken = await previousDir({
      'v1/archive/months/index.json': JSON.stringify({ schemaVersion: SCHEMA_VERSION, generatedAt: NOW.toISOString(), months: { '2026-11': 'x' } }),
      'v1/archive/months/2026-11.json': '{"items": [',
    });
    await assert.rejects(loadMonthCards({ previousDir: broken }), /2026-11\.json okunamadı/);
    const empty = await previousDir({});
    assert.equal((await loadMonthCards({ previousDir: empty })).size, 0);
  });
});

describe('arşivden düşen haberlerin paylaşım sayfaları', () => {
  it('bir yıllık kartlardan metinsiz sayfa yazılır; arşivdekiler ve geçersiz kimlikler atlanır', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-kart-sayfa-'));
    const card = (id: string) => ({
      id,
      url: `https://example.com/${id}`,
      sourceName: 'Örnek Kaynak',
      publishedAt: '2026-10-01T08:00:00.000Z',
      titleOriginal: 'Original title',
      titleTr: 'Eski <haber> başlığı',
      summaryTr: 'Kısa özet.',
      area: 'security',
      imageUrl: null,
      archived: true,
      content: null,
    });
    const written = await writeCardPages(
      out,
      [card('0123456789abcdef'), card('fedcba9876543210'), card('../../kotu')],
      new Set(['fedcba9876543210']),
      SHARE,
    );
    assert.equal(written, 1);
    const html = await readFile(join(out, 'h', '0123456789abcdef.html'), 'utf8');
    assert.match(html, /Eski &lt;haber&gt; başlığı/);
    assert.match(html, /Kısa özet\./);
    assert.match(html, /https:\/\/example\.com\/0123456789abcdef/);
    await assert.rejects(readFile(join(out, 'h', 'fedcba9876543210.html')), { code: 'ENOENT' });
  });
});
