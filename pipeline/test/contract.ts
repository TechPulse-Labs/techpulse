// Uygulamanın sözleşme testi için örnek yayın üretir: veri hattı, sahte kaynaklar ve sahte editörle (ağa çıkmadan)
// iki kez çalıştırılır. İkinci çalışma on gün sonrasıdır; böylece akıştan düşen haberler arşive, arşiv kartlarına ve
// aylık kartlara da girer. Uygulama (app/test/contract_test.dart) bu dosyaların hepsini kayıpsız okuyabilmelidir.
//
// Kullanım: node test/contract.ts <çıktı klasörü>   (çıktı: <klasör>/v1/…)
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import type { HubFetchers } from '../src/hub.ts';
import { runPipeline } from '../src/pipeline.ts';
import { fakeEditor, fetchers, NOW } from './support.ts';

const offlineHub: HubFetchers = {
  release: async () => null,
  cves: async () => [],
  datasets: async () => [],
  incidents: async () => ({ items: [], failed: [] }),
  games: async () => [],
};

export const CONTRACT_LATER = new Date(NOW.getTime() + 10 * 86_400_000);

export async function writeContractData(outDir: string): Promise<void> {
  const first = await mkdtemp(join(tmpdir(), 'tp-sozlesme-'));
  try {
    const common = { hubFetchers: offlineHub, extrasMaxRequests: 0 };
    await runPipeline({ ...common, fetchers: fetchers(), outDir: first, now: NOW, llm: fakeEditor().client });
    // İkinci çalışmada kaynaklar yeni bir şey getirmez: önceki haberler akıştan düşüp arşiv kartlarına geçer.
    const quiet = { ...fetchers(), feed: async () => [], hackerNews: async () => [] };
    await runPipeline({ ...common, fetchers: quiet, outDir, previousDir: first, now: CONTRACT_LATER, llm: fakeEditor().client });
  } finally {
    await rm(first, { recursive: true, force: true });
  }
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const out = process.argv[2];
  if (!out) {
    console.error('Kullanım: node test/contract.ts <çıktı klasörü>');
    process.exit(2);
  }
  await writeContractData(resolve(out));
  console.log(`Sözleşme verisi yazıldı: ${resolve(out)}`);
}
