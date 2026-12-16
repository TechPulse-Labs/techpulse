/**
 * Reklam ve tanıtım içeriklerini haber akışından ayıklar. TechPulse'ta reklam asla haber olarak gösterilmez:
 *
 *  1. Bu dosyadaki kurallar her çalışmada BÜTÜN haberlere (yeni ve önceden yazılmış) uygulanır; tutan kayıt yayından
 *     tamamen çıkarılır. Kurallar açık işaretlere dayanır: "Sponsored:" etiketi, indirim ve fiyat ifadeleri, satın
 *     alma rehberleri, kurs/etkinlik duyuruları, ajans pazarlaması, kumar ve topluluk bloglarında kendi ürününü
 *     tanıtan yazılar.
 *  2. Kuralların yakalayamadığı tanıtımları yapay zekâ editörü ayırır: haberi yazarken `promotional` alanıyla, eski
 *     haberleri ise toplu alt başlık denetiminde "REKLAM" işaretiyle (bkz. writer.ts ve hub.ts). İşaretlenen haber
 *     gizlenir (hidden).
 *
 * Kurallar bilerek dar tutuldu: "kampanya" (oltalama kampanyası), "fırsat" (iş fırsatı) ya da tek başına "Black
 * Friday" (Black Friday dolandırıcılıkları) gibi haberlerde de geçen kelimeler yalnızca alışveriş bağlamında sayılır.
 */

export interface PromoCandidate {
  titleOriginal: string;
  excerptOriginal?: string | null;
  url?: string | null;
  titleTr?: string | null;
  summaryTr?: string | null;
  sourceKind?: string | null;
}

type Rule = [reason: string, pattern: RegExp];

// Harf sınırı: JavaScript'in \b'si Türkçe harfleri tanımaz.
const L = '\\p{L}\\p{N}';
const word = (body: string, flags = 'iu') => new RegExp(`(?<![${L}])(?:${body})(?![${L}])`, flags);

/** Başlıkta açıkça reklam olduğunu söyleyen etiketler. */
const SPONSOR_RULES: Rule[] = [
  ['sponsorlu içerik', new RegExp(`^[^${L}]*(?:sponsored|sponsor(?:lu)?|promoted|advertorial|advertisement|paid post|partner content|reklam)\\s*[:|\\]\\)–—-]`, 'iu')],
  ['sponsorlu içerik', word('sponsored (?:post|content|article|feature|story|by)|sponsor content|partner content|paid (?:post|content|partnership)|advertorial|brand ?voice|in partnership with')],
  ['sponsorlu içerik', /[[(](?:sponsored|sponsor|ad|ads|promoted|reklam|sponsorlu)[\])]/iu],
  ['sponsorlu içerik', word('sponsorlu içerik|reklam içeriği|ücretli içerik|tanıtım içeriği|iş birliği içeriği|reklamdır')],
];

/**
 * İndirim, fiyat ve alışveriş. "deal" iş anlaşması da olabildiği için ("Nvidia'nın 5 milyar dolarlık anlaşması")
 * yalnızca alışveriş ifadesiyle birlikte sayılır; "fiyat indirimi" gibi bulut fiyat haberleri kurala takılmaz.
 */
const DEAL = /\bdeals?\b/i;
const DEAL_STRONG = /^\W*deals?\b|\bdeal (?:alert|of the day)\b|\bdeals? (?:roundup|guide|of the week|live)\b/i;
const DEAL_CUE = /\b(?:save|savings|discount(?:s|ed)?|lowest|cheapest|cheap|bargains?|black friday|cyber monday|prime day|holidays?|today only|limited[- ]time|shopping|best|coupons?|on sale)\b/i;
const SALE_EVENT = /\b(?:black friday|cyber monday|prime day|singles'? day|boxing day)\b/i;
const SALE_CUE = /\b(?:deals?|sale|discount(?:s|ed)?|save|savings|bargains?|offers?|cheap|cheapest|lowest|% off)\b/i;
const SHOPPING_RULES: Rule[] = [
  ['indirim', /\b\d{1,3} ?% off\b|[$€£]\s?\d[\d,.]*\s?off\b|\bsave (?:up to )?[$€£]\d|\bsave up to \d|\bfor as low as\b|\bas low as [$€£]|\blowest[- ](?:ever )?price\b|\ball[- ]time low (?:price)?\b|\bon sale (?:now|today)\b|\bnow on sale\b/i],
  ['indirim', /\b(?:coupons?|promo codes?|discount codes?|voucher codes?)\b/i],
  ['satın alma rehberi', /\b(?:gift guide|gift ideas|best gifts|holiday gifts?|stocking stuffers?|buying guide|buyer'?s guide|where to buy)\b|\bbest .{1,50} (?:to buy|for the money|you can buy)\b|\bbest .{1,40} under [$€£]\d/i],
  ['indirim', word('indirime girdi|indirimde|indirimli|indirim kodu|indirim fırsatı|büyük indirim|dev indirim|fiyatı düştü|kampanya kodu|kampanyalı fiyat|kupon kodu|promosyon kodu|kara cuma|efsane cuma|şahane cuma|harika cuma|bombastik cuma')],
  ['fiyat listesi', word('fiyat listesi|fiyatı belli oldu|fiyatları belli oldu|fiyatı açıklandı|fiyatları açıklandı|türkiye fiyatı|türkiye fiyatları|kaç tl|fiyatı ne kadar')],
  ['satın alma rehberi', word('satın alma rehberi|alınabilecek en iyi|alınacak en iyi|hediye önerileri|hediye rehberi|(?:telefon|bilgisayar|laptop|dizüstü|tablet|kulaklık|ekran kartı|monitör|televizyon|tv|kamera|akıllı saat|konsol) (?:tavsiyeleri|önerileri)|satın alma tavsiyeleri')],
  ['çekiliş', word('giveaway|sweepstakes|çekiliş|hediye ediyoruz')],
];

/** Kurs, eğitim programı, webinar ve etkinlik duyuruları. */
const EVENT_RULES: Rule[] = [
  ['kurs/etkinlik', /\b(?:webinar|webinars|register now|sign up (?:now|today)|enroll now|early[- ]bird|who will you meet at|meet us at|visit us at|join us (?:at|for))\b/i],
  ['kurs/etkinlik', /\bfree\b.{0,25}\b(?:course|courses|program|programme|bootcamp|training|certification|masterclass|workshop|ebook|e-book)\b/i],
  ['kurs/etkinlik', word('ücretsiz (?:eğitim|kurs|sertifika|webinar)|kayıtlar başladı|eğitim programına başvuru')],
];

/** Ajans, yazılım firması ve satıcı pazarlaması. */
const VENDOR_RULES: Rule[] = [
  ['firma tanıtımı', /\b(?:hiring|hire|choosing|choose|selecting|select|finding|find)\b.{0,30}\b(?:development (?:partner|company|agency|team|studio)|app development (?:company|agency|partner)|software (?:development )?(?:company|agency|partner|vendor)|game (?:development )?studio|outsourcing)\b/i],
  ['firma tanıtımı', /\b(?:app|application|game|software|website|mobile app) development cost\b|\bhow much does it cost to (?:build|develop|make|create) an?\b|\bcost to (?:build|develop) an? (?:app|game|website)\b/i],
  ['firma tanıtımı', /\bchoos(?:e|ing) (?:the right |the best |an? )?[\w\s/&-]{0,50}\bsoftware(?: (?:vendor|provider|partner))?\s*$/i],
  ['firma tanıtımı', /\bno sign-?ups?\b|\bno (?:registration|login|account) (?:required|needed)\b|\bfree\b.{0,30}\btools? every\b/i],
];

/** Kumar ve bahis. "casino scams" gibi güvenlik haberleri tanıtım kelimesi içermediği için tutmaz. */
const GAMBLING_RULES: Rule[] = [
  ['kumar', /\bigaming\b|\b(?:slot|slots|casino|betting|sportsbook)\b.{0,60}\b(?:deposit|bonus|gacor|maxwin|jackpot|free spins|daftar|link alternatif)\b/i],
  ['kumar', /\b(?:deposit|bonus) .{0,30}\bslot\b|\bslot gacor\b|\bjudi\b/i],
];

/**
 * Topluluk bloglarında (DEV, Medium) yazarın kendi ürününü tanıttığı yazılar: "X'ten bıktım, Y'yi yaptım",
 * "Bir uygulama/araç geliştirdim" gibi. Bu kural yalnızca topluluk kaynaklarına uygulanır.
 */
const SELF_PROMO_RULES: Rule[] = [
  ['kendi ürününü tanıtma', /\bso i (?:built|made|created|wrote|launched|shipped)\b/i],
  [
    'kendi ürününü tanıtma',
    /\bi (?:built|made|created|launched|shipped|developed) (?:a|an|my|our)\b(?:\s+[\w'.$/-]+){0,6}?\s+(?:app|apps|tool|tools|site|website|saas|extension|plugin|library|platform|game|calculator|generator|service|bot|template|templates|starter|kit|api)\b/i,
  ],
  ['kendi ürününü tanıtma', /\bmy (?:app|saas|startup|side project|product)\b|\b(?:app|ai app|saas) templates? for launching\b/i],
];

/** Bağlantı adresinden anlaşılan reklam ve alışveriş sayfaları ile konu dışı film ve dizi bölümleri. */
const URL_RULES: Rule[] = [
  ['sponsorlu içerik', /\/(?:sponsored|sponsor-content|sponsored-content|partner-content|brandvoice|paid-post|paid-content|advertorial|promoted)(?:[/.?-]|$)/i],
  ['indirim', /\/(?:deals?|coupons?|promo-codes?|shopping|gift-guides?|buying-guides?|best-picks)(?:[/.?]|$)/i],
  ['fiyat listesi', /-fiyat-listesi(?:[-/.?]|$)|\/indirim(?:ler)?\/|-indirim-kodu/i],
  // Oyun sitelerinin film ve dizi bölümleri (GamesRadar+'ta /entertainment/, PC Gamer'da /movies-tv/). Bu akışlardan
  // gelen film haberleri editörün alan seçiminde "Oyun Geliştirme"ye düşüyordu (ör. "Avengers: Doomsday oyuncularına
  // sahte senaryo verildi"). The Verge'ün /entertainment/ bölümünde oyun haberleri de (The Game Awards) bulunduğu için
  // oradaki film ve dizi haberlerini editörün konu kuralı ayırır.
  ['film ve dizi', /^https?:\/\/(?:www\.)?(?:gamesradar\.com\/entertainment|pcgamer\.com\/(?:movies-tv|entertainment))\//i],
];

/** Özette geçen açık sponsorluk bildirimi. */
const DISCLOSURE_RULES: Rule[] = [
  ['sponsorlu içerik', /\b(?:this (?:post|article|content|story|episode) (?:is|was) (?:sponsored|brought to you|paid for)|sponsored by|paid partnership|partner content|advertorial)\b/i],
  ['sponsorlu içerik', word('bu içerik .{0,20}sponsorlu|reklam içeriğidir|sponsorluğunda hazırlanmıştır|iş birliğiyle hazırlanmıştır')],
];

function firstMatch(rules: Rule[], ...texts: Array<string | null | undefined>): string | null {
  for (const text of texts) {
    if (!text) continue;
    for (const [reason, pattern] of rules) if (pattern.test(text)) return reason;
  }
  return null;
}

function shopping(title: string | null | undefined): string | null {
  if (!title) return null;
  if (DEAL_STRONG.test(title)) return 'indirim';
  if (DEAL.test(title) && DEAL_CUE.test(title)) return 'indirim';
  // Black Friday ve benzerleri ancak alışveriş ifadesiyle reklamdır ("Black Friday dolandırıcılıkları" haberdir).
  if (SALE_EVENT.test(title) && SALE_CUE.test(title)) return 'indirim';
  return firstMatch(SHOPPING_RULES, title);
}

/**
 * Kayıt reklam ya da tanıtımsa nedenini (kısa Türkçe etiket), değilse null döndürür. Özgün başlık, yapay zekânın
 * yazdığı Türkçe başlık, bağlantı ve kaynaktaki özet birlikte değerlendirilir.
 */
export function promoReason(item: PromoCandidate): string | null {
  const titles = [item.titleOriginal, item.titleTr ?? null];
  for (const title of titles) {
    const reason = firstMatch(SPONSOR_RULES, title) ?? shopping(title) ?? firstMatch(EVENT_RULES, title) ?? firstMatch(VENDOR_RULES, title) ?? firstMatch(GAMBLING_RULES, title);
    if (reason) return reason;
  }
  if (item.sourceKind === 'community') {
    const reason = firstMatch(SELF_PROMO_RULES, item.titleOriginal);
    if (reason) return reason;
  }
  return firstMatch(URL_RULES, item.url ?? null) ?? firstMatch(DISCLOSURE_RULES, item.excerptOriginal ?? null, item.summaryTr ?? null) ?? firstMatch(GAMBLING_RULES, item.excerptOriginal ?? null);
}

export function isPromo(item: PromoCandidate): boolean {
  return promoReason(item) !== null;
}
