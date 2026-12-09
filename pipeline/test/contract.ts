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
  // Güvenlik açığı bülteni: uygulama bülten kaydını (CVE.org bilgileri ve Türkçe bülten metni) okuyabilmeli.
  cves: async () => [
    {
      id: 'CVE-2026-142748',
      publishedAt: '2026-11-25T08:00:00.000Z',
      score: 9.8,
      severity: 'CRITICAL',
      vector: 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H',
      cwes: ['CWE-502'],
      vendor: 'Microsoft',
      product: '.NET Framework',
      descriptionOriginal: 'Deserialization of untrusted data in .NET Framework allows an unauthorized attacker to execute code over a network.',
      titleTr: null,
      summaryTr: null,
      actionsTr: [],
      url: 'https://nvd.nist.gov/vuln/detail/CVE-2026-142748',
      kev: false,
      kevDueDate: null,
      ransomware: false,
      source: 'secure@microsoft.com',
      title: '.NET Framework Remote Code Execution Vulnerability',
      versions: ['4.8 – 4.8.1 öncesi'],
      fixedVersion: null,
      advisoryUrl: 'https://msrc.microsoft.com/update-guide/vulnerability/CVE-2026-142748',
      patch: true,
      enriched: true,
    },
  ],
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
