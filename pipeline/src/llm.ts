import { errorMessage, log, sleep } from './util.ts';

/**
 * Yapay zekâ editörünün dil modeli istemcisi. Varsayılan sağlayıcı Anthropic'in Claude API'sidir
 * (model: claude-haiku-5-5). Yanıt, JSON şemasına uyan yapılandırılmış çıktı olarak istenir.
 */
export interface LlmRequest {
  /** Görev talimatı; aynı türdeki isteklerde aynıdır ve önbelleğe alınır. */
  system: string;
  /** Tek bir kayda ait girdi (kaynak haber metni vb.). */
  user: string;
  /** Yanıtın uyması gereken JSON şeması. */
  schema: Record<string, unknown>;
  maxTokens: number;
}

export interface LlmUsage {
  inputTokens: number;
  outputTokens: number;
}

export interface LlmResponse<T> {
  data: T;
  usage: LlmUsage;
}

export interface LlmClient {
  readonly model: string;
  /** Bu çalışmada gönderilebilecek kalan istek sayısı (sınırsız istemcide tanımsız). */
  readonly requestsLeft?: number;
  complete<T>(request: LlmRequest): Promise<LlmResponse<T>>;
}

/**
 * Anahtar geçersizse veya hesapta bakiye yoksa tekrar denemenin anlamı yoktur; bütün iş durur.
 * `runLimit`: yalnızca bu çalışmanın istek bütçesi (istek sınırı ya da başka bir işe ayrılmış istekler) bitti;
 * sağlayıcı tarafında sorun yoktur, ayrılmış isteklerle sonraki işler sürebilir. Günlük kota, anahtar ve bakiye
 * hatalarında `false`'tur: o çalışmada başka istek gönderilmez.
 */
export class LlmFatalError extends Error {
  readonly runLimit: boolean;
  constructor(message: string, options: { runLimit?: boolean } = {}) {
    super(message);
    this.name = 'LlmFatalError';
    this.runLimit = options.runLimit ?? false;
  }
}

/** Çalışmanın istek sınırına ulaşıldı (sağlayıcının istek sayacı ya da reserveRequests'in ayırdığı pay). */
export function runLimitError(limit?: number): LlmFatalError {
  return new LlmFatalError(
    `Bu çalışmanın Gemini istek sınırına${limit === undefined ? '' : ` (${limit})`} ulaşıldı; kalan kayıtlar sonraki çalışmada yazılacak.`,
    { runLimit: true },
  );
}

/** Yedek modele (Gemma) bu çalışmada ayrılan süre doldu: çalışmanın istek sınırı gibi sayılır (runLimit). */
export function overflowTimeError(model: string): LlmFatalError {
  return new LlmFatalError(`${model} için bu çalışmaya ayrılan süre doldu; kalan kayıtlar sonraki çalışmada yazılacak.`, {
    runLimit: true,
  });
}

/**
 * Sonraki işlere istek ayıran istemci görünümü: asıl istemcinin kalan istekleri `keep` sayısına inince yeni istek
 * göndermez, `runLimit` işaretli LlmFatalError fırlatır; asıl istemci ayrılan istekleri kullanmaya devam eder.
 * Editörden önceki işler (haftalık özet, güvenlik uyarıları, alt başlıklar) bütçenin yarısını editöre bırakır:
 * yoğunlukta (HTTP 503) yeniden denemeler de istek sayıldığı için ön işler bütün bütçeyi tüketip editörü hiç
 * çalıştırmamaya varabiliyordu. Editör de bülten çevirisine birkaç istek bırakır.
 * `message` verilmezse hata metni çalışmanın istek sınırıyla aynıdır (ör. editörün notu için).
 * Not: denetim istek gönderilmeden önce yapılır; eşzamanlı istekler ya da bir isteğin yeniden denemeleri payın
 * birkaç istek altına inebilir.
 */
export function reserveRequests(llm: LlmClient, keep: number, message?: (left: number) => string): LlmClient {
  return {
    get model() {
      return llm.model;
    },
    get requestsLeft() {
      return llm.requestsLeft === undefined ? undefined : Math.max(0, llm.requestsLeft - keep);
    },
    async complete<T>(request: LlmRequest): Promise<LlmResponse<T>> {
      if (llm.requestsLeft !== undefined && llm.requestsLeft <= keep) {
        throw message ? new LlmFatalError(message(llm.requestsLeft), { runLimit: true }) : runLimitError();
      }
      return llm.complete<T>(request);
    },
  };
}

export interface AnthropicOptions {
  apiKey: string;
  model?: string;
  effort?: 'low' | 'medium' | 'high';
  baseUrl?: string;
  fetchImpl?: typeof fetch;
  maxAttempts?: number;
  timeoutMs?: number;
}

interface AnthropicContentBlock {
  type: string;
  text?: string;
}

interface AnthropicResponse {
  content?: AnthropicContentBlock[];
  stop_reason?: string;
  usage?: { input_tokens?: number; output_tokens?: number; cache_read_input_tokens?: number; cache_creation_input_tokens?: number };
  error?: { type?: string; message?: string };
}

export function anthropicClient(options: AnthropicOptions): LlmClient {
  const model = options.model ?? 'claude-haiku-5-5';
  const effort = options.effort ?? 'low';
  const baseUrl = (options.baseUrl ?? 'https://api.anthropic.com').replace(/\/+$/, '');
  const doFetch = options.fetchImpl ?? fetch;
  const maxAttempts = options.maxAttempts ?? 5;
  const timeoutMs = options.timeoutMs ?? 300_000;

  async function call(request: LlmRequest, maxTokens: number): Promise<{ response: AnthropicResponse; status: number; retryAfter: number | null }> {
    const body = {
      model,
      max_tokens: maxTokens,
      // Haber yazımı muhakeme gerektirmez; düşünmeyi kapatmak maliyeti ve süreyi öngörülebilir kılar.
      thinking: { type: 'disabled' },
      system: [{ type: 'text', text: request.system, cache_control: { type: 'ephemeral' } }],
      messages: [{ role: 'user', content: request.user }],
      output_config: { effort, format: { type: 'json_schema', schema: request.schema } },
    };
    const res = await doFetch(`${baseUrl}/v1/messages`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': options.apiKey,
        'anthropic-version': '2023-06-01',
      },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(timeoutMs),
    });
    const retryHeader = res.headers.get('retry-after');
    const retryAfter = retryHeader && /^\d+(\.\d+)?$/.test(retryHeader) ? Number(retryHeader) * 1000 : null;
    let json: AnthropicResponse = {};
    try {
      json = (await res.json()) as AnthropicResponse;
    } catch {
      json = {};
    }
    return { response: json, status: res.status, retryAfter };
  }

  return {
    model,
    async complete<T>(request: LlmRequest): Promise<LlmResponse<T>> {
      let maxTokens = request.maxTokens;
      let lastError = '';
      for (let attempt = 1; attempt <= maxAttempts; attempt++) {
        let result;
        try {
          result = await call(request, maxTokens);
        } catch (error) {
          lastError = `Bağlantı hatası: ${errorMessage(error)}`;
          await sleep(2000 * attempt);
          continue;
        }
        const { response, status, retryAfter } = result;
        const apiMessage = response.error?.message ?? '';
        if (status === 401 || status === 403) {
          throw new LlmFatalError(`Claude API anahtarı reddedildi (HTTP ${status}): ${apiMessage}`);
        }
        if (status === 400 && /credit|balance|billing/i.test(apiMessage)) {
          throw new LlmFatalError(`Claude API hesabında bakiye yok: ${apiMessage}`);
        }
        if (status === 429 || status === 529 || status >= 500) {
          lastError = `HTTP ${status} ${apiMessage}`.trim();
          const wait = retryAfter ?? Math.min(60_000, 3000 * 2 ** (attempt - 1));
          log.warn(`Claude API meşgul (${lastError}); ${Math.round(wait / 1000)} sn sonra yeniden denenecek.`);
          await sleep(wait);
          continue;
        }
        if (status !== 200) throw new Error(`Claude API hatası (HTTP ${status}): ${apiMessage}`);

        if (response.stop_reason === 'max_tokens') {
          lastError = 'Yanıt yarıda kesildi (max_tokens)';
          maxTokens = Math.min(maxTokens * 2, 32_000);
          continue;
        }
        if (response.stop_reason === 'refusal') throw new Error('Model bu içeriği yazmayı reddetti');
        const text = (response.content ?? []).filter((b) => b.type === 'text').map((b) => b.text ?? '').join('');
        let data: T;
        try {
          data = JSON.parse(text) as T;
        } catch {
          lastError = 'Yanıt JSON olarak okunamadı';
          continue;
        }
        const usage = response.usage ?? {};
        return {
          data,
          usage: {
            inputTokens: (usage.input_tokens ?? 0) + (usage.cache_read_input_tokens ?? 0) + (usage.cache_creation_input_tokens ?? 0),
            outputTokens: usage.output_tokens ?? 0,
          },
        };
      }
      throw new Error(lastError || 'Claude API yanıt vermedi');
    },
  };
}

// ---------------------------------------------------------------------------------------------
// Google Gemini (Google AI Studio). Ücretsiz katmanda dakikalık ve günlük istek sınırı vardır; istemci
// istekleri aralıklı gönderir, dakika sınırında bekler, bir modelin günlük kotası dolunca listedeki
// sıradaki modele geçer, hepsi dolunca editörü o çalışma için durdurur. Model yoğunluktan (HTTP 503) art arda
// yanıt vermezse istek listedeki diğer modelle sürdürülür.
//
// Modeller (ücretsiz katman, AI Studio'da Ekim 2026'da okunan sınırlar; kesin değer projenin AI Studio sayfasında):
//   gemini-3.5-flash-lite  dakikada 15, günde 500 istek
//   gemini-3.1-flash-lite  dakikada 15, günde 500 istek
//   gemma-4-31b-it         dakikada 30, günde 14.400 istek ve dakikada 16.000 girdi belirteci (Google'ın açık
//                          modeli; yalnızca ücretsiz katmanı var)
// İki Flash-Lite modelinin toplam 1000 isteği günde ~32 çalışmaya yetsin diye her çalışma bunlara en fazla
// `maxRequests` istek gönderir; bu pay bitince (ya da ikisinin de günlük kotası dolunca) çalışma Gemma 4 ile
// `overflowRequests` istek daha sürer. Böylece her çalışmada önce en yeni ve önemli haberler Flash-Lite ile yazılır,
// kalan kuyruk Gemma 4'e kalır.
// Gemma'nın asıl sınırı dakikalık belirteçtir: editörün bir isteği ~9.000-13.000 girdi belirteci olduğundan dakikada
// ancak bir istek sığar. İlk denemede istekler 4,5 sn arayla gidince çoğu HTTP 429 aldı ve yeniden denemeler payı
// tüketti (35 istekte 1 haber). Bu yüzden Gemma istekleri son bir dakikada gönderilen belirteçlere göre aralıklanır,
// dakika sınırı yanıtı paydan düşmez ve `overflowUntil` anından sonra Gemma'ya yeni istek gönderilmez (çalışma
// GitHub Actions'ın süre sınırına takılmasın).

export interface GeminiOptions {
  apiKey: string;
  /** Sırayla denenecek modeller; her modelin günlük kotası ayrıdır. */
  models?: string[];
  baseUrl?: string;
  fetchImpl?: typeof fetch;
  maxAttempts?: number;
  timeoutMs?: number;
  /** İki istek arasındaki en kısa süre (ücretsiz katmanda dakikada 15 istek sınırı için ~4,5 sn). */
  minIntervalMs?: number;
  /** Bir çalışmada günlük kotası dar modellere (Flash-Lite) gönderilecek en fazla istek. */
  maxRequests?: number;
  /** Günlük kotası geniş yedek modele (Gemma) bu çalışmada ayrıca gönderilebilecek en fazla istek. */
  overflowRequests?: number;
  /** Yedek modelin dakikalık girdi belirteci sınırı; istekler buna göre aralıklanır (ücretsiz katman: 16.000). */
  overflowTokensPerMinute?: number;
  /** Bu andan (ms, Date.now) sonra yedek modele yeni istek gönderilmez; tanımsızsa süre sınırı yoktur. */
  overflowUntil?: number;
  sleepImpl?: (ms: number) => Promise<void>;
  /** Saat (testler için). */
  nowImpl?: () => number;
}

interface GeminiPart {
  text?: string;
  thought?: boolean;
}

interface GeminiResponse {
  candidates?: { content?: { parts?: GeminiPart[] }; finishReason?: string }[];
  usageMetadata?: { promptTokenCount?: number; candidatesTokenCount?: number; thoughtsTokenCount?: number };
  promptFeedback?: { blockReason?: string };
  error?: { code?: number; message?: string; status?: string; details?: { '@type'?: string; retryDelay?: string; violations?: { quotaId?: string }[] }[] };
}

export const GEMINI_DEFAULT_MODELS = ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite', 'gemma-4-31b-it'];

/** Günlük kotası geniş açık model (Gemma): Flash-Lite payı bitince kullanılır. */
export function isOverflowModel(model: string): boolean {
  return model.startsWith('gemma-');
}

/**
 * Yanıt metnindeki JSON nesnesi. Şema zorlanmadan istenen yanıtlarda (Gemma) model JSON'u ```json bloğu içinde
 * ya da önüne kısa bir açıklama ekleyerek yazabiliyor.
 */
export function parseJsonText<T>(text: string): T {
  const trimmed = text.trim();
  try {
    return JSON.parse(trimmed) as T;
  } catch {
    // aşağıda
  }
  const fenced = /```(?:json)?\s*([\s\S]*?)```/i.exec(trimmed)?.[1];
  if (fenced) {
    try {
      return JSON.parse(fenced) as T;
    } catch {
      // aşağıda
    }
  }
  const start = trimmed.indexOf('{');
  const end = trimmed.lastIndexOf('}');
  if (start >= 0 && end > start) return JSON.parse(trimmed.slice(start, end + 1)) as T;
  throw new SyntaxError('Yanıtta JSON nesnesi yok');
}

/** Gemini'nin JSON şeması desteği OpenAPI alt kümesine dayanır; desteklemediği anahtarları çıkarır. */
export function geminiSchema(schema: unknown): unknown {
  if (Array.isArray(schema)) return schema.map(geminiSchema);
  if (!schema || typeof schema !== 'object') return schema;
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(schema as Record<string, unknown>)) {
    if (key === 'additionalProperties') continue;
    out[key] = geminiSchema(value);
  }
  return out;
}

function parseDelay(value: string | undefined): number | null {
  const match = value ? /^(\d+(?:\.\d+)?)s$/.exec(value) : null;
  return match ? Math.ceil(Number(match[1]) * 1000) : null;
}

export function geminiClient(options: GeminiOptions): LlmClient {
  const models = options.models && options.models.length > 0 ? [...options.models] : [...GEMINI_DEFAULT_MODELS];
  const baseUrl = (options.baseUrl ?? 'https://generativelanguage.googleapis.com').replace(/\/+$/, '');
  const doFetch = options.fetchImpl ?? fetch;
  const maxAttempts = options.maxAttempts ?? 6;
  const timeoutMs = options.timeoutMs ?? 300_000;
  const minInterval = options.minIntervalMs ?? 4500;
  const maxRequests = options.maxRequests ?? 150;
  const hasOverflow = models.some(isOverflowModel);
  /** Çalışmanın toplam istek bütçesi: Flash-Lite payı ve (varsa) yedek modelin ek payı. */
  const totalRequests = maxRequests + (hasOverflow ? Math.max(0, options.overflowRequests ?? 0) : 0);
  /** Yedek modelin dakikalık girdi belirteci sınırı (Google'ın 16.000 sınırının biraz altı: tahmin payı). */
  const overflowTpm = Math.max(1000, options.overflowTokensPerMinute ?? 15_000);
  const overflowUntil = options.overflowUntil;
  const wait = options.sleepImpl ?? sleep;
  const now = options.nowImpl ?? Date.now;
  /** Yeni isteklerin başladığı model; Flash-Lite payı bitince ya da günlük kota dolunca değişir. */
  let current = 0;
  /** Günlük kotası bu çalışmada dolan (ya da bu projede bulunmayan) modeller. */
  const exhausted = new Set<number>();
  /** Şemayı ve sistem talimatını desteklemediği görülen modeller (Gemma için yedek yol; bkz. call). */
  const schemaInPrompt = new Set<number>();
  const systemInUser = new Set<number>();
  const tokenCap = new Map<number, number>();
  /** Yanıt veren modeller, ilk yanıt sırasıyla (özet ve günlük için). */
  const answered = new Set<string>();
  let sent = 0;
  let sentPrimary = 0;
  let nextSlot = 0;
  let overflowAnnounced = false;
  /** Yedek modele son bir dakikada gönderilen isteklerin girdi belirteçleri (gönderim sırasıyla). */
  const ledger: { at: number; tokens: number }[] = [];
  /** Yedek modelin dakika sınırı yanıtından sonra bu ana kadar ona istek gönderilmez. */
  let blockedUntil = 0;
  /** Belirteç başına karakter: ilk tahmin temkinlidir (belirteci fazla sayar), yanıttaki gerçek sayıyla güncellenir. */
  let charsPerToken = 3.2;
  /** Yedek modele giden bir isteğin ortalama girdi belirteci (editör istemi ~9.000; yanıtlarla güncellenir). */
  let avgTokens = 9000;

  const overflowOpen = (): boolean => overflowUntil === undefined || now() < overflowUntil;
  const overflowIndex = (): number => models.findIndex((m, i) => isOverflowModel(m) && !exhausted.has(i));
  /** Model bu istek için kullanılabilir mi: günlük kotası dolmamış ve Flash-Lite payı ya da yedek modelin süresi var. */
  const usable = (i: number): boolean => !exhausted.has(i) && (isOverflowModel(models[i]) ? overflowOpen() : sentPrimary < maxRequests);

  /** Yedek modelin bu çalışmada kalan süresine sığacak istek sayısı (dakikalık belirteç sınırına göre tahmin). */
  function overflowFit(): number {
    if (overflowUntil === undefined) return Number.POSITIVE_INFINITY;
    const left = overflowUntil - now();
    if (left <= 0) return 0;
    const perMinute = Math.max(1, Math.floor(overflowTpm / Math.max(1, avgTokens)));
    return Math.ceil(left / (60_000 / perMinute));
  }

  /**
   * İsteğin gönderileceği model: Flash-Lite payı bittiyse yedek modele geçilir; yedek model yoksa, süresi dolduysa ya
   * da toplam bütçe bittiyse çalışmanın istek sınırı hatası fırlatılır.
   */
  function pick(index: number): number {
    if (sent >= totalRequests) throw runLimitError(totalRequests);
    if (!isOverflowModel(models[index]) && sentPrimary < maxRequests) return index;
    const overflow = isOverflowModel(models[index]) && !exhausted.has(index) ? index : overflowIndex();
    if (overflow === -1) throw runLimitError(maxRequests);
    if (!overflowOpen()) throw overflowTimeError(models[overflow]);
    if (!isOverflowModel(models[index])) {
      // Flash-Lite payı bitti: bundan sonraki istekler yedek modelle başlar.
      if (!overflowAnnounced) {
        overflowAnnounced = true;
        if (maxRequests > 0) {
          log.info(`Flash-Lite modellerinin bu çalışmadaki payı (${maxRequests} istek) bitti; ${models[overflow]} ile sürdürülüyor.`);
        }
      }
      current = overflow;
    }
    return overflow;
  }

  /** İstekleri en az minInterval aralıkla başlatır (eşzamanlı işler sıraya girer). */
  async function slot(index: number): Promise<void> {
    sent++;
    if (!isOverflowModel(models[index])) sentPrimary++;
    const t = now();
    const at = Math.max(t, nextSlot);
    nextSlot = at + minInterval;
    if (at > t) await wait(at - t);
  }

  /**
   * Yedek modele istek göndermeden önce son bir dakikada gönderilen belirteçlere bakılır; isteğin tahmini belirteci
   * dakikalık sınıra sığana kadar beklenir. Bekleme yedek modelin süresini aşacaksa beklemeden durulur. Tek başına
   * sınırdan büyük görünen istek (tahmin yanılabilir) boş bir dakikada gönderilir.
   */
  async function overflowGate(model: string, tokens: number): Promise<{ at: number; tokens: number }> {
    const need = Math.min(tokens, overflowTpm);
    for (;;) {
      const t = now();
      while (ledger.length > 0 && ledger[0].at <= t - 60_000) ledger.shift();
      let until = blockedUntil;
      let used = 0;
      for (const entry of ledger) used += entry.tokens;
      if (used + need > overflowTpm) {
        // En eski istekler dakikanın dışına çıktıkça yer açılır.
        let free = overflowTpm - used;
        for (const entry of ledger) {
          free += entry.tokens;
          if (free >= need) {
            until = Math.max(until, entry.at + 60_250);
            break;
          }
        }
      }
      if (until <= t) {
        const entry = { at: t, tokens: need };
        ledger.push(entry);
        return entry;
      }
      if (overflowUntil !== undefined && until >= overflowUntil) throw overflowTimeError(model);
      await wait(until - t);
    }
  }

  async function call(
    index: number,
    request: LlmRequest,
    maxTokens: number,
  ): Promise<{ response: GeminiResponse; status: number; entry: { at: number; tokens: number } | null; chars: number }> {
    const model = models[index];
    // Gemma yanıt şemasını ya da sistem talimatını reddederse şema ve talimat metne eklenir; yanıt yine JSON olarak
    // okunur ve zorunlu alanları denetlenir (bkz. complete).
    let system = request.system;
    if (schemaInPrompt.has(index)) {
      system += `\n\n## Yanıt biçimi\nYanıtın yalnızca şu JSON şemasına uyan tek bir JSON nesnesi olsun; öncesinde ya da sonrasında başka metin yazma:\n${JSON.stringify(geminiSchema(request.schema))}`;
    }
    const generationConfig: Record<string, unknown> = {
      responseMimeType: 'application/json',
      maxOutputTokens: Math.min(maxTokens, tokenCap.get(index) ?? Number.MAX_SAFE_INTEGER),
      temperature: 0.7,
    };
    if (!schemaInPrompt.has(index)) generationConfig['responseJsonSchema'] = geminiSchema(request.schema);
    const body = systemInUser.has(index)
      ? { contents: [{ role: 'user', parts: [{ text: `${system}\n\n---\n\n${request.user}` }] }], generationConfig }
      : { systemInstruction: { parts: [{ text: system }] }, contents: [{ role: 'user', parts: [{ text: request.user }] }], generationConfig };
    const chars = system.length + request.user.length;
    await slot(index);
    let entry: { at: number; tokens: number } | null = null;
    if (isOverflowModel(model)) {
      try {
        entry = await overflowGate(model, Math.ceil(chars / charsPerToken));
      } catch (error) {
        sent--; // gönderilmeyen istek paydan düşmez
        throw error;
      }
    }
    const res = await doFetch(`${baseUrl}/v1beta/models/${model}:generateContent`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-goog-api-key': options.apiKey },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(timeoutMs),
    });
    let json: GeminiResponse = {};
    try {
      json = (await res.json()) as GeminiResponse;
    } catch {
      json = {};
    }
    return { response: json, status: res.status, entry, chars };
  }

  /** `from` sonrasındaki (döngüsel) ilk kullanılabilir model; yoksa -1. */
  function nextModel(from: number): number {
    for (let step = 1; step < models.length; step++) {
      const i = (from + step) % models.length;
      if (usable(i)) return i;
    }
    return -1;
  }

  return {
    get model() {
      return answered.size > 0 ? [...answered].join(' + ') : models[current];
    },
    get requestsLeft() {
      const total = Math.max(0, totalRequests - sent);
      const primaryAvailable = models.some((m, i) => !isOverflowModel(m) && !exhausted.has(i));
      const primaryLeft = primaryAvailable ? Math.max(0, maxRequests - sentPrimary) : 0;
      if (overflowIndex() === -1 || !overflowOpen()) return Math.min(total, primaryLeft);
      return Math.min(total, primaryLeft + overflowFit());
    },
    async complete<T>(request: LlmRequest): Promise<LlmResponse<T>> {
      let maxTokens = Math.max(request.maxTokens, 8000);
      let lastError = '';
      let index = current;
      let overloaded = 0;
      /** Bu istekte yedek modelin dakika sınırı yüzünden yapılan, deneme sayılmayan beklemeler. */
      let rateWaits = 0;
      for (let attempt = 1; attempt <= maxAttempts; attempt++) {
        // Eşzamanlı başka bir istek bu modelin günlük kotasının dolduğunu gördüyse geçerli modele dönülür.
        if (exhausted.has(index)) index = current;
        index = pick(index);
        const model = models[index];
        let result;
        try {
          result = await call(index, request, maxTokens);
        } catch (error) {
          if (error instanceof LlmFatalError) throw error;
          lastError = `Bağlantı hatası: ${errorMessage(error)}`;
          await wait(2000 * attempt);
          continue;
        }
        const { response, status, entry, chars } = result;
        const apiMessage = response.error?.message ?? '';
        if (status === 401 || status === 403 || (status === 400 && /API key/i.test(apiMessage))) {
          throw new LlmFatalError(`Gemini API anahtarı reddedildi (HTTP ${status}): ${apiMessage}`);
        }
        if (status === 404 && /not found|is not supported/i.test(apiMessage)) {
          // Model adı bu projede yok (ör. kaldırılmış bir model): o model bu çalışmada atlanır.
          exhausted.add(index);
          const next = nextModel(index);
          if (next === -1) throw new LlmFatalError(`Gemini modeli bulunamadı (${model}): ${apiMessage}`);
          log.warn(`${model} modeli bulunamadı; ${models[next]} modeline geçiliyor.`);
          if (index === current) current = next;
          index = next;
          attempt--;
          continue;
        }
        if (isOverflowModel(model) && (status === 400 || status === 500)) {
          // Gemma'nın desteklemediği bir ayar: önce şema, sonra sistem talimatı metne taşınır; çıktı sınırı küçültülür.
          if (/max_?output_?tokens|output token/i.test(apiMessage) && (tokenCap.get(index) ?? Infinity) > 8192) {
            tokenCap.set(index, 8192);
            lastError = `HTTP ${status} ${apiMessage}`.trim();
            attempt--;
            continue;
          }
          if (!schemaInPrompt.has(index)) {
            schemaInPrompt.add(index);
            log.warn(`${model} yanıt şemasını kabul etmedi (HTTP ${status}${apiMessage ? `: ${apiMessage}` : ''}); şema talimata eklenerek deneniyor.`);
            lastError = `HTTP ${status} ${apiMessage}`.trim();
            continue;
          }
          if (status === 400 && !systemInUser.has(index) && /instruction|system/i.test(apiMessage)) {
            systemInUser.add(index);
            lastError = `HTTP ${status} ${apiMessage}`.trim();
            continue;
          }
        }
        if (status === 429) {
          const details = response.error?.details ?? [];
          const quotaIds = details.flatMap((d) => d.violations ?? []).map((v) => v.quotaId ?? '');
          const daily = quotaIds.some((q) => /PerDay/i.test(q)) || /per day|daily/i.test(apiMessage);
          if (daily) {
            exhausted.add(index);
            const next = nextModel(index);
            if (next === -1) {
              // Kotası dolmamış yedek model var ama bu çalışmadaki süresi bitti: istek sınırı gibi durulur.
              const overflow = overflowIndex();
              if (overflow !== -1 && !overflowOpen()) throw overflowTimeError(models[overflow]);
              throw new LlmFatalError('Gemini ücretsiz günlük kotası doldu; kalan kayıtlar yarın yazılacak.');
            }
            if (exhausted.has(current)) {
              log.warn(`${model} modelinin ücretsiz günlük kotası doldu; ${models[next]} modeline geçiliyor.`);
              current = next;
            }
            index = next;
            attempt--; // model değişimi bir deneme sayılmaz
            continue;
          }
          const delay = details.map((d) => parseDelay(d.retryDelay)).find((d) => d !== null) ?? 20_000;
          lastError = `HTTP 429 ${apiMessage}`.trim();
          if (isOverflowModel(model)) {
            // Yedek modelin dakika sınırı: beklemeyi kapı (overflowGate) yapar. Yanıt paydan ve denemelerden düşmez
            // (bir istekte en fazla 8 kez); belirteç sınırıysa tahmin büyütülür.
            blockedUntil = Math.max(blockedUntil, now() + delay + 1000);
            if (quotaIds.some((q) => /token/i.test(q))) charsPerToken = Math.max(2, charsPerToken * 0.85);
            if (rateWaits < 8) {
              rateWaits++;
              sent--;
              attempt--;
            }
            log.warn(`${model} dakikalık sınırı; ${Math.round((delay + 1000) / 1000)} sn sonra yeniden deneniyor.`);
            continue;
          }
          log.warn(`Gemini dakikalık sınırı (${model}); ${Math.round(delay / 1000)} sn bekleniyor.`);
          await wait(delay + 1000);
          continue;
        }
        if (status === 503 || status === 500 || status === 504) {
          lastError = `HTTP ${status} ${apiMessage}`.trim();
          // Yoğunluk modele özgüdür: iki denemeden sonra (kullanılabilir) diğer modelle sürdürülür. Sonraki istekler
          // yanıt veren Flash-Lite modeliyle başlar; yedek modele yalnızca bu istek geçer (Flash-Lite payı sürerken
          // bütün istekler yavaş yedek modele kaymasın). Her deneme çalışmanın istek sınırından düşer (Google'ın
          // 503'leri günlük kotadan saydığına dair kullanıcı bildirimleri var), bu yüzden aynı modelde uzun süre beklenmez.
          overloaded++;
          const next = nextModel(index);
          if (overloaded >= 2 && next !== -1) {
            log.warn(`${model} yoğun (HTTP ${status}); ${models[next]} modeliyle deneniyor.`);
            if (index === current && !isOverflowModel(models[next])) current = next;
            index = next;
            overloaded = 0;
            continue;
          }
          await wait(Math.min(60_000, 4000 * 2 ** (attempt - 1)));
          continue;
        }
        if (status !== 200) throw new Error(`Gemini API hatası (HTTP ${status}): ${apiMessage}`);

        const usage = response.usageMetadata ?? {};
        if (entry && usage.promptTokenCount && usage.promptTokenCount > 0) {
          // Yedek modelin kapısı gerçek belirteç sayısıyla güncellenir.
          entry.tokens = usage.promptTokenCount;
          charsPerToken = Math.min(8, Math.max(2, (charsPerToken + chars / usage.promptTokenCount) / 2));
          avgTokens = avgTokens * 0.7 + usage.promptTokenCount * 0.3;
        }
        const candidate = response.candidates?.[0];
        const reason = candidate?.finishReason ?? response.promptFeedback?.blockReason ?? '';
        if (reason === 'MAX_TOKENS') {
          lastError = 'Yanıt yarıda kesildi (MAX_TOKENS)';
          maxTokens = Math.min(maxTokens * 2, 65_536);
          continue;
        }
        if (reason === 'RECITATION') {
          // Kaynak metne fazla benzeyen yanıt engellenir; yeni bir deneme genellikle özgün yazar.
          lastError = 'Yanıt kaynak metne fazla benzediği için engellendi';
          continue;
        }
        if (reason && reason !== 'STOP') throw new Error(`Gemini yanıtı engelledi (${reason})`);
        const text = (candidate?.content?.parts ?? []).filter((p) => !p.thought).map((p) => p.text ?? '').join('');
        let data: T;
        try {
          data = parseJsonText<T>(text);
        } catch {
          lastError = 'Yanıt JSON olarak okunamadı';
          continue;
        }
        // Şema zorlanmadan alınan yanıtta zorunlu alanların hepsi olmalı.
        const required = Array.isArray(request.schema['required']) ? (request.schema['required'] as string[]) : [];
        const missing = required.filter((key) => !data || typeof data !== 'object' || !(key in (data as Record<string, unknown>)));
        if (missing.length > 0) {
          lastError = `Yanıtta zorunlu alanlar eksik: ${missing.join(', ')}`;
          continue;
        }
        answered.add(model);
        return {
          data,
          usage: {
            inputTokens: usage.promptTokenCount ?? 0,
            outputTokens: (usage.candidatesTokenCount ?? 0) + (usage.thoughtsTokenCount ?? 0),
          },
        };
      }
      throw new Error(lastError || 'Gemini API yanıt vermedi');
    },
  };
}
