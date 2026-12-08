// Veri hattı testlerinin ortak sahteleri: örnek kaynaklar (fixtures) ve şemaya uygun Türkçe yanıt veren sahte editör.
// editor.test.ts ile uygulamanın sözleşme testine veri üreten contract.ts bunları birlikte kullanır.
import { readFileSync } from 'node:fs';
import { extractArticle } from '../src/article.ts';
import { LlmFatalError, type LlmClient, type LlmRequest } from '../src/llm.ts';
import type { Fetchers } from '../src/pipeline.ts';
import { parseRepos } from '../src/sources/github.ts';
import { parseHackerNews } from '../src/sources/hackernews.ts';
import { parseDailyPapers, parseTrendingModels } from '../src/sources/huggingface.ts';
import { parseKev } from '../src/sources/kev.ts';
import { parseFeed } from '../src/sources/rss.ts';
import { WEEKLY_SCHEMA } from '../src/weekly.ts';
import { DEEP_SCHEMA, NEWS_SCHEMA } from '../src/writer.ts';

export const fixture = (name: string) => readFileSync(new URL(`./fixtures/${name}`, import.meta.url), 'utf8');
export const NOW = new Date('2026-11-25T12:00:00Z');

export function fetchers(): Fetchers {
  return {
    feed: async (source) =>
      source.id === 'microsoft-research'
        ? parseFeed(fixture('wordpress-rss.xml'), source, { now: NOW.getTime() })
        : source.id === 'android-developers'
          ? parseFeed(fixture('blogger-atom.xml'), source, { now: NOW.getTime() })
          : [],
    hackerNews: async () => parseHackerNews(JSON.parse(fixture('hn.json'))),
    trendingModels: async () => parseTrendingModels(JSON.parse(fixture('hf-models.json'))),
    enrichModel: async (model) => ({ ...model, cardExcerpt: 'Vision-Seg is a promptable segmentation model trained on images and masks.' }),
    dailyPapers: async () => parseDailyPapers(JSON.parse(fixture('hf-papers.json'))),
    repos: async () => parseRepos(JSON.parse(fixture('github-search.json'))),
    kev: async () => parseKev(JSON.parse(fixture('kev.json'))),
    page: async (url) => {
      if (url.includes('phi-5')) return extractArticle(fixture('article.html'), url);
      if (url.startsWith('https://arxiv.org/html/')) {
        return { imageUrl: null, description: '', text: 'We introduce a promptable segmentation method. '.repeat(60) };
      }
      throw new Error('HTTP 403');
    },
  };
}

/** Sahte editör: şemaya göre tutarlı Türkçe yanıtlar üretir, istekleri kaydeder. */
export function fakeEditor(options: { irrelevant?: (user: string) => boolean; fatalAfter?: number } = {}) {
  const requests: LlmRequest[] = [];
  const client: LlmClient = {
    model: 'test/editor',
    async complete<T>(request: LlmRequest) {
      requests.push(request);
      if (options.fatalAfter !== undefined && requests.length > options.fatalAfter) {
        throw new LlmFatalError('Gemini API kotası doldu');
      }
      const title = /Orijinal başlık: (.*)/.exec(request.user)?.[1] ?? 'kayıt';
      let data: unknown;
      if (request.schema === NEWS_SCHEMA) {
        data = {
          relevant: !(options.irrelevant?.(request.user) ?? false),
          area: 'ai',
          subtopic: 'Modeller',
          title: `**Türkçe:** ${title}`,
          summary: 'Kısa ve anlaşılır bir spot [[phi5|cümlesi]].',
          overview: 'Özet paragrafı yapay zeka ile yazıldı ve [[phi5|Phi-5]] modelinden söz ediyor.',
          sections: [
            {
              heading: 'Küçük model nasıl akıl yürütüyor?',
              paragraphs: ['Birinci paragraf [[phi5|Phi-5]] adını yeniden anıyor.', 'İkinci paragraf [[parametre|parametre]] sayısını anlatıyor.'],
            },
            { heading: 'Detaylar:', paragraphs: ['- Madde işaretli satır temizlenmeli; [[bilinmeyen|tanımsız kavram]] düz metne döner.', ''] },
            { heading: 'Boş bölüm', paragraphs: [] },
          ],
          background: 'Microsoft küçük modelleri 2023\'ten beri [[phi5|geliştiriyor]].',
          terms: [
            { key: 'Phi5', tag: 'dil modeli', title: 'Phi-5', desc: 'Microsoft\'un küçük dil modeli.', example: 'Telefonda çalışan asistanlarda kullanılır.' },
            { key: 'parametre', tag: '', title: 'Parametre', desc: 'Modelin öğrendiği sayısal değerler.', example: '' },
            { key: 'kuantum', tag: 'FİZİK', title: 'Kuantum dolanıklık', desc: 'Metinde işaretlenmeyen kavram atılmalı.', example: '' },
            { key: '', tag: 'BOŞ', title: 'Boş anahtar', desc: 'Atılmalı.', example: '' },
          ],
          topics: ['dil modelleri', 'Dil Modelleri', 'Açık kaynak', 'Phi-5', 'Fazla etiket'],
          importance: 9,
          promotional: false,
        };
      } else if (request.schema === DEEP_SCHEMA) {
        // Yalnızca kısa açıklaması olan kayıtta teknik boyut yok sayılır.
        data = request.user.includes('yalnızca kısa açıklama var')
          ? { overview: '', sections: [], terms: [] }
          : {
              overview: 'Teknik özet [[transformer|transformer]] mimarisini ve [[phi5|Phi-5]] modelini anlatıyor.',
              sections: [{ heading: 'Mimari ve eğitim verisi', paragraphs: ['Yedi milyar [[parametre|parametreli]] model.', 'İkinci teknik paragraf.'] }],
              terms: [
                { key: 'transformer', tag: 'derin öğrenme', title: 'Transformer', desc: 'Dikkat mekanizmasına dayanan mimari.', example: 'Dil modellerinin temelidir.' },
                { key: 'phi5', tag: 'X', title: 'Tekrar', desc: 'Tekrarlanan kavram atılmalı.', example: '' },
              ],
            };
      } else if (request.schema === WEEKLY_SCHEMA) {
        data = {
          areas: [
            { area: 'ai', badge: '1 Yeni küçük model.', detail: 'Microsoft Phi-5 modelini yayımladı.' },
            { area: 'gamedev', badge: 'listede olmayan alan', detail: 'Atılmalı.' },
          ],
          topics: [
            { area: 'ai', name: 'Modeller', summary: 'Küçük modeller ve yerel çalıştırma.' },
            { area: 'security', name: 'Modeller', summary: 'Alanında olmayan alt başlık atılmalı.' },
          ],
        };
      }
      return { data: data as T, usage: { inputTokens: 1000, outputTokens: 300 } };
    },
  };
  return { client, requests };
}
