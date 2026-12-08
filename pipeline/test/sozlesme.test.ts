import assert from 'node:assert/strict';
import { mkdtemp, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { writeContractData } from './contract.ts';

// Uygulamanın sözleşme testi (app/test/contract_test.dart) bu üreticinin çıktısını okur; burada çıktının eksiksiz
// olduğu denetlenir, böylece üretici bozulursa veri hattı testleri de kırılır.
describe('uygulama sözleşmesi için örnek yayın', () => {
  it('uygulamanın okuduğu bütün dosyaları, yazılmış haberlerle üretir', async () => {
    const out = await mkdtemp(join(tmpdir(), 'tp-sozlesme-test-'));
    await writeContractData(out);
    const read = async (path: string) => JSON.parse(await readFile(join(out, 'v1', path), 'utf8'));
    const news = await read('news.json');
    assert.ok(news.items.length > 0);
    assert.ok(news.items.every((n: { content: unknown }) => n.content !== null), 'akıştaki haberler yazılmış olmalı');
    const weekly = await read('weekly.json');
    assert.equal(typeof weekly.generatedAt, 'string');
    const cards = await read('archive/cards.json');
    assert.ok(Array.isArray(cards.items));
    const index = await read('archive/index.json');
    for (const day of new Set(Object.values(index.ids) as string[])) assert.ok((await read(`archive/${day}.json`)).items.length > 0);
    const months = await read('archive/months/index.json');
    assert.ok(Object.keys(months.months).length > 0);
    for (const month of Object.keys(months.months)) assert.equal((await read(`archive/months/${month}.json`)).hash, months.months[month]);
  });
});
