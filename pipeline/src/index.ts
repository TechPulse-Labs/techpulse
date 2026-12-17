import { anthropicClient, GEMINI_DEFAULT_MODELS, geminiClient, isOverflowModel, type LlmClient } from './llm.ts';
import { pythonTranslator } from './mt.ts';
import { runPipeline } from './pipeline.ts';
import { log } from './util.ts';

/**
 * Komut satırı girişi. GitHub Actions bu dosyayı saatte bir çalıştırır.
 * Ortam değişkenleri:
 *   GITHUB_TOKEN          GitHub arama API'si için (Actions'ta hazır gelir)
 *   PAGES_URL             Önceki yayının adresi, ör. https://kullanici.github.io/techpulse
 *   OUT_DIR               Çıktı klasörü (varsayılan: dist)
 *   MAX_TRANSLATION_TEXTS Bir çalışmada çevrilecek en fazla metin (varsayılan: 600)
 *   MT_DISABLED=1         Çeviriyi kapatır (ör. Python kurulu olmayan bir bilgisayarda deneme)
 *   MT_PYTHON, MT_MODEL   Python yorumlayıcısı ve çeviri modeli
 *   GEMINI_API_KEY        Varsa Türkçe metinleri Google Gemini yazar (Google AI Studio ücretsiz katmanı)
 *   GEMINI_MODELS         Sırayla kullanılacak modeller, virgülle (varsayılan: gemini-3.5-flash-lite,gemini-3.1-flash-lite,
 *                         gemma-4-31b-it)
 *   AI_MAX_REQUESTS       Bir çalışmada günlük kotası dar Gemini modellerine (Flash-Lite) gönderilecek en fazla istek
 *                         (varsayılan: 150)
 *   AI_OVERFLOW_REQUESTS  Flash-Lite payı bitince yedek modele (Gemma 4, günde 14.400 istek) ayrıca gönderilebilecek
 *                         en fazla istek (varsayılan: 35)
 *   AI_OVERFLOW_MINUTES   Çalışma başladıktan bu kadar dakika sonra yedek modele yeni istek gönderilmez (varsayılan: 22;
 *                         Gemma dakikada ~1 istek yazabildiği için asıl sınır budur, iş 40 dakikalık süre sınırına takılmaz)
 *   AI_OVERFLOW_TPM       Yedek modelin dakikalık girdi belirteci sınırı (varsayılan: 15000; ücretsiz katman 16.000)
 *   ANTHROPIC_API_KEY     Gemini anahtarı yoksa Türkçe metinleri Claude yazar; ikisi de yoksa OPUS-MT çevirir
 *   AI_PROVIDER           İkisi de tanımlıysa hangisi kullanılsın: gemini (varsayılan) veya anthropic
 *   AI_MODEL              Claude modeli (varsayılan: claude-haiku-5-5)
 *   AI_MAX_ITEMS          Bir çalışmada yazılacak en fazla kayıt (varsayılan: 150)
 *   AI_CONCURRENCY        Aynı anda yapılan istek sayısı (varsayılan: 4)
 */
/** Editörün dil modeli: Gemini anahtarı varsa Gemini (ücretsiz katman), yoksa Claude, ikisi de yoksa editör kapalı. */
function editorClient(): LlmClient | null {
  const gemini = process.env.GEMINI_API_KEY?.trim();
  const anthropic = process.env.ANTHROPIC_API_KEY?.trim();
  const preferAnthropic = process.env.AI_PROVIDER === 'anthropic';
  if (gemini && !(preferAnthropic && anthropic)) {
    const listed = (process.env.GEMINI_MODELS ?? '').split(',').map((m) => m.trim()).filter(Boolean);
    const models = listed.length > 0 ? listed : GEMINI_DEFAULT_MODELS;
    // Kod değişikliğiyle (push) başlayan deneme çalışmaları yalnızca yedek modelle (Gemma) yazar: Flash-Lite'ın günlük
    // kotasından yemez ve yedek modelin bu projede çalıştığı her kod değişikliğinde denenmiş olur. Denemenin yazdığı
    // haberler yayımlanmaz, yalnızca ci-data dalına gider.
    const trial = process.env.GITHUB_EVENT_NAME === 'push' && models.some(isOverflowModel);
    if (trial) log.info('Deneme çalışması: haberler yedek modelle (Gemma) yazılıyor.');
    const overflowMinutes = Number.parseFloat(process.env.AI_OVERFLOW_MINUTES || '22');
    return geminiClient({
      apiKey: gemini,
      models,
      maxRequests: trial ? 0 : Number.parseInt(process.env.AI_MAX_REQUESTS || '150', 10),
      overflowRequests: Number.parseInt(process.env.AI_OVERFLOW_REQUESTS || '35', 10),
      overflowTokensPerMinute: Number.parseInt(process.env.AI_OVERFLOW_TPM || '15000', 10),
      overflowUntil: Date.now() + (Number.isFinite(overflowMinutes) ? overflowMinutes : 22) * 60_000,
    });
  }
  return anthropic ? anthropicClient({ apiKey: anthropic, model: process.env.AI_MODEL || undefined }) : null;
}

async function main(): Promise<void> {
  const started = Date.now();
  const llm = editorClient();
  const useMt = !llm && process.env.MT_DISABLED !== '1';
  const { meta } = await runPipeline({
    outDir: process.env.OUT_DIR ?? 'dist',
    previousBaseUrl: process.env.PAGES_URL || undefined,
    previousDir: process.env.PREVIOUS_DIR || undefined,
    token: process.env.GITHUB_TOKEN || undefined,
    translate: useMt ? pythonTranslator() : null,
    maxTranslationTexts: Number.parseInt(process.env.MAX_TRANSLATION_TEXTS ?? '600', 10),
    llm,
    aiMaxItems: Number.parseInt(process.env.AI_MAX_ITEMS || '150', 10),
    aiConcurrency: Number.parseInt(process.env.AI_CONCURRENCY || '6', 10),
    siteUrl: process.env.PAGES_URL || undefined,
    apkUrl: process.env.GITHUB_REPOSITORY
      ? `https://github.com/${process.env.GITHUB_REPOSITORY}/releases/latest/download/TechPulse.apk`
      : undefined,
  });

  const failed = meta.sources.filter((s) => !s.ok);
  log.info(`Tamamlandı (${((Date.now() - started) / 1000).toFixed(1)} sn).`);
  log.info(`Kayıtlar: ${JSON.stringify(meta.counts)}`);
  log.info(
    `Çeviri: model=${meta.translator.model ?? '-'}, metin=${meta.translator.requests}, ` +
      `çevrilen=${meta.translator.translatedItems}, bekleyen=${meta.translator.pendingItems}`,
  );
  log.info(
    `Editör: model=${meta.editor.model ?? '-'}, yazılan=${meta.editor.written}, başarısız=${meta.editor.failed}, ` +
      `bekleyen=${meta.editor.pending}, belirteç=${meta.editor.inputTokens}/${meta.editor.outputTokens}` +
      (meta.editor.note ? ` (${meta.editor.note})` : ''),
  );
  log.info(`Kaynaklar: ${meta.sources.length - failed.length}/${meta.sources.length} başarılı.`);
  for (const source of failed) log.warn(`  ${source.name}: ${source.error}`);

  if (meta.counts.news === 0 && meta.counts.security === 0) {
    // Hiç veri yoksa boş bir siteyi yayımlamaktansa iş akışını hatalı bitir.
    log.error('Hiç kayıt üretilemedi; yayın yapılmayacak.');
    process.exitCode = 1;
  }
}

main().catch((error) => {
  log.error(error);
  process.exitCode = 1;
});
