import { fetchArticle, type ArticlePage } from './article.ts';
import { AREA_IDS, AREA_INFO, areaLabel, categoryFromArea, classifyArea, enforceCyberArea, isSubtopicOf, SUBTOPIC_NAMES } from './areas.ts';
import {
  lacksTurkishLetters,
  cleanLine,
  cleanSections,
  cleanTerm,
  finalizeContent,
  markedKeys,
  modeText,
  readingMinutes,
  splitParagraphs,
  stripMarks,
  wordCount,
} from './content.ts';
import { isOwnImage, knownImage } from './images.ts';
import { LlmFatalError, reserveRequests, type LlmClient, type LlmUsage } from './llm.ts';
import { findSource, GENERAL_SOURCE_IDS } from './sources/feeds.ts';
import type { Area, ArticleContent, ModeText, NewsItem, State, Term } from './types.ts';
import { NEWS_WRITER_VERSION, SUBTOPIC_VERSION } from './types.ts';
import { errorMessage, log, mapLimit, PLAIN_TR_RULE, truncate } from './util.ts';
import { droppedTurkish, turkishVocabulary } from './turkish.ts';

/**
 * Yapay zekâ editörü. Her haber için kaynağı okuyup TechPulse okuruna özgün, doğru ve akıcı bir Türkçe
 * metin yazar. Uygulamada her haber iki modda okunur: Temel (konuya yabancı okur için) ve Teknik
 * (yazılımcı ve mühendisler için). İki mod da "Özet" paragrafıyla başlar, ardından haberin ayrıntıları
 * gelir. Kaynak metin yalnızca girdi olarak kullanılır; yayımlanan metin modelin kendi cümleleridir ve her
 * zaman kaynağa bağlantı verilir.
 */

// ---------------------------------------------------------------------------------------------
// Talimatlar

const PERSONA = `Sen TechPulse'un baş editörüsün: bilgisayar mühendisliği mezunu, yıllardır teknoloji dergilerinde yazılar ve hakemli makaleler yayımlamış, kendi teknik blogunu yürüten kıdemli bir mühendis-yazarsın. TechPulse'u yazılımcılar, mühendisler, araştırmacılar ve teknolojiye meraklı okurlar kullanıyor. Okur konuyu kaynağa gitmeden, yalnızca senin yazından eksiksiz ve doğru öğrenmeli; yazıyı bitirdiğinde "havada kalan" bir soru kalmamalı. Yazın dolu ama akıcı olmalı: gereksiz uzatma, tekrar ve dolgu cümlesi okuru sıkar.`;

const STYLE_RULES = `## Doğruluk kuralları (en önemli)
- Habere ait her olgu (rakam, tarih, isim, sürüm, fiyat, alıntı, kimin ne yaptığı veya söylediği) yalnızca verilen kaynak metinden gelir. Kaynakta olmayan olgu uydurma.
- Konuyu anlatmak için mühendislik bilgini kullan: kavramların ne olduğu, bir teknolojinin nasıl çalıştığı, tarihsel arka plan, bilinen alternatifler. Bunu yalnızca ders kitabı düzeyinde ve emin olduğun bilgiler için yap; genel bilgiyi habere ait yeni bir olgu gibi sunma ("bu tür sistemlerde genellikle", "klasik yaklaşımda" gibi ifadelerle ayır).
- Kaynakta adı geçen ama tanımadığın yeni bir ürün, model, şirket ya da kişi hakkında kaynakta yazmayan ayrıntı verme.
- Yorumu olgudan ayır: çıkarım yaparken bunun bir değerlendirme olduğunu belli et. Dayanağı olmayan kesin öngörüde bulunma.
- İddiaları sahibine dayandır ("Microsoft'a göre", "araştırmacıların ölçümlerine göre"). "Kaynağa göre" deme; bilgiyi sahibine (şirket, kurum, yayın, kişi) bağla.
- Her paragraf okura yeni bir bilgi, açıklama, örnek ya da değerlendirme vermeli. Aynı bilgiyi farklı sözlerle tekrar etme.

## Dil ve üslup
- Doğal, akıcı ve doğru bir Türkçeyle yaz; TDK yazım kurallarına uy. Çeviri kokan cümle yapılarından, gereksiz edilgen yapılardan ve uzun tamlama zincirlerinden kaçın.
- Ton: saygın bir teknoloji dergisinin yazısı. Ciddi, açık, örneklerle anlatan. Birinci tekil şahıs, okura seslenme ve reklam dili yok.
- Kaynağı cümle cümle çevirme, kaynağın paragraf sırasını kopyalama. Konuyu anla, kendi kurgunla anlat. Doğrudan alıntı gerekiyorsa en fazla bir kısa alıntı kullan.
- Özel adları çevirme: şirket, ürün, model, programlama dili, kütüphane, işletim sistemi ve CVE adları aynen kalır (ör. Rust, llama.cpp, Windows 11, GPT-5, CVE-2026-1234).
- Terimlerde Türk yazılımcıların gerçekten kullandığı kelimeyi yaz. Türkçede yerleşmiş karşılığı olanlar Türkçe kalır: güvenlik açığı, veri ihlali, fidye yazılımı, kötü amaçlı yazılım, açık kaynak, sürüm, güncelleme, şifreleme, kimlik doğrulama, veri tabanı, istismar etmek. Yazılımcıların günlük işte İngilizce söylediği terimleri ZORLA ÇEVİRME, İngilizce yaz: hash, sandbox, build, commit, repo, branch, merge, pull request, container, cache, token, prompt, fine-tuning, benchmark, deploy, runner, pipeline, framework, backend, frontend, API, SDK, plugin, firmware, payload, patch, provenance gibi. Okur bilmeyebilecekse terimin ilk geçtiği yerde kısa Türkçe açıklamayı parantez içinde ekle: 'hash (kriptografik özet)', 'sandbox (yalıtılmış çalışma ortamı)'. Tersini YAPMA: 'kriptografik özet (hash)', 'kum havuzu (sandbox)', 'kıyaslama testi (benchmark)', 'veri boru hattı (pipeline)', 'dal (branch)', 'depo (repo)', 'istem (prompt)', 'dağıtım (deploy)' yazma; başlıkta ve kavram kartında da İngilizce terim önce gelir. İngilizce terime ek gerekiyorsa kesme işaretiyle ekle: 'repo'ya', 'prompt'u', 'commit'ler'; fiilde 'deploy etmek', 'merge etmek' yaz. Sözlükten kelime kelime çevrilmiş, Türkçede kullanılmayan karşılıklar (kum havuzu, kaynak kod havuzu, build ajanı gibi) kullanma.
- Metnin içinde çift tırnak (") kullanma; alıntı, ad ya da vurgu için tek tırnak kullan (ör. 'shadow copy', 'bilinen iyi durum'). Bir cümleyi ya da paragrafı asla ortasından bölme: her paragraf tam cümlelerden oluşur.
- Türkçe harfleri (ç, ğ, ı, İ, ö, ş, ü) her zaman doğru kullan; metni asla bu harfler olmadan ("guvenlik", "sifreleme" gibi) yazma.
- ${PLAIN_TR_RULE}
- Yüzdeleri "%40", ondalıkları "1,5", büyük sayıları "2,3 milyar dolar", tarihleri "25 Kasım" biçiminde yaz.
- Markdown, madde işareti, emoji, yıldız veya diyez kullanma; düz metin yaz. Abartı, tık tuzağı, ünlem ve soru biçiminde başlık yok.

## Bölüm başlıkları
Uygulama "Özet" başlığını kendisi koyar; sen "Özet:", "Sade Özet:" ya da "Teknik Analiz:" gibi etiketler yazma. Ayrıntı bölümlerine içeriğe özgü, okura o bölümde ne öğreneceğini söyleyen kısa başlıklar yaz (en fazla 70 karakter). "Ne oldu?", "Neden önemli?", "Arka plan", "Detaylar", "Sonuç", "Giriş", "Kimler etkileniyor?", "Teknik ayrıntılar" gibi her yazıya uyan kalıp başlıkları KULLANMA.
  Kalıp (yasak): "Ne oldu?"   Özgün: "Saldırganlar kaynak koduna nasıl ulaştı?"
  Kalıp (yasak): "Teknik ayrıntılar"   Özgün: "Parola özetleri neden hala risk altında?"`;

const MARKUP_RULES = `## Kavram işaretleme (çok önemli)
Uygulamada okur işaretli bir kavrama dokununca açıklama kartı açılır. İşaretleyeceğin kavramları özenle seç: okurun gerçekten takılacağı ve haberi anlamak için bilmesi gereken kavramlar.
- Biçim: [[anahtar|metindeki hali]]. "anahtar" küçük harfli, Türkçe karakter ve boşluk içermeyen kısa bir kimliktir (ör. lean4, bicimsel-dogrulama, sifir-gun-acigi, cvss, kv-onbellegi). "metindeki hali" kavramın o cümlede geçtiği biçimdir ve ekleriyle birlikte olabilir (ör. [[kubernetes|Kubernetes'in]], [[sifir-gun-acigi|sıfır gün açığını]]). İşaretler kaldırıldığında cümle kusursuz okunmalı.
- Neyi işaretle: HABERE ÖZGÜ ve teknolojiye uzak bir okurun büyük olasılıkla bilmediği kavramlar: teknoloji, protokol, standart, mimari, algoritma, yöntem, saldırı tekniği, araç, kütüphane, dosya biçimi, ölçüt adları ve kısaltmalar (ör. RCE, CVSS, KV önbelleği, eBPF, WebGPU, sıfır gün açığı, teorem ispatlayıcı).
- Neyi işaretleme: herkesin bildiği kelimeler (yapay zeka, internet, uygulama, yazılım, veri, şirket, kullanıcı, telefon, bulut, model, güncelleme, sunucu); kişi, kurum, şirket, ülke ve şehir adları (AMD, DigitalOcean, Sensor Tower gibi); oyun, film ve ürün markaları (bir teknoloji olarak anlaşılması gerekmiyorsa); cümlede zaten açıkladığın gündelik ifadeler.
- Aynı kavramı iki farklı anahtarla işaretleme (ör. "verim" ve "throughput" aynı kavramsa tek anahtar). Her kavramı bu metinde yalnızca İLK geçtiği yerde işaretle. Bir paragrafta en fazla 5 işaret. title, summary, background ve terms alanlarında işaret kullanma.
- İsabetli seç: haberi anlamak için bilinmesi gereken teknik kavramların hiçbirini atlama; herkesin bildiği kelimeleri ve cümlede zaten açıklanan ifadeleri işaretleme.
- terms listesinde metinde işaretlediğin HER anahtar için bir kayıt olmalı (anahtarlar birebir aynı):
  - key: metindeki anahtar.
  - tag: kavramın ait olduğu alt alan, BÜYÜK HARFLE, 1-3 kelime (ör. KRİPTOGRAFİ, BİÇİMSEL MANTIK, DERLEYİCİ, AĞ PROTOKOLÜ, BELLEK YÖNETİMİ, MAKİNE ÖĞRENMESİ, SALDIRI TEKNİĞİ, VERİ TABANI).
  - title: kavramın doğru ve tam adı; kısaltmaysa açılımıyla (ör. "RCE (Uzaktan Kod Yürütme)", "Lean 4 Teorem İspatlayıcı"). Sektörde İngilizce kullanılan ve Türkçesi yerleşmemiş ya da kulağa kötü gelen kavramları (hardening, sandbox, fine-tuning gibi) çevirmeye zorlama; özgün adıyla bırak.
  - tr: kavram İngilizce adıyla kullanılıyorsa yerleşik ya da en yakın Türkçe karşılığı, kısaca (ör. hardening → "sıkılaştırma", throughput → "işlem hacmi", RCE → "uzaktan kod yürütme"); kavram zaten Türkçe ise ya da karşılığı title'da açıkça yazıyorsa boş metin.
  - desc: 2-3 cümle: kavram nedir, nasıl çalışır ve bu haberdeki rolü ne? Doğru, sade ve somut ol; kavramı kendisiyle tanımlama.
  - example: "Pratikte Ne İşe Yarar?" sorusunun cevabı: 1-2 cümlelik somut bir kullanım örneği (ör. "Örneğin bir banka, kripto algoritmasının hiçbir girdide hata vermeyeceğini kanıtlamak için kullanır.").`;

const AREA_LIST = AREA_INFO.map(
  (a) => `- ${a.id} (${a.label}): ${a.scope}\n  Alt başlıklar: ${a.subtopics.map((s) => `${s.name} (${s.desc})`).join('; ')}`,
).join('\n');

export const NEWS_SYSTEM = `${PERSONA}

TechPulse uygulamasında her haber iki modda okunur: Temel ve Teknik. Bu istekte haberin TEMEL anlatımını ve künye bilgilerini hazırlıyorsun; Teknik anlatım ayrı bir istekte yazılacak.

Temel anlatımın amacı: konuya yabancı ama meraklı bir okur haberi baştan sona, eksiksiz ve doğru anlasın. Sade ve somut yaz, kaçınılmaz teknik terimleri işaretle (kartında açıklanır) ya da cümle içinde kısaca açıkla. Hiçbir önemli olguyu atlama ama gereksiz uzatma: okur sıkılmadan, merakla okumalı.

${STYLE_RULES}

${MARKUP_RULES}
- Bu metinde (overview ve sections) 4-10 kavram işaretle.

## Alanlar
- relevant: Haber aşağıdaki on alandan birine giriyorsa true. Teknolojiyle ilgili olsa bile bu alanların hiçbirine girmiyorsa false: uzay bilimi (gökbilim, keşif görevleri), biyoloji, sağlık, enerji (füzyon, batarya, güneş enerjisi), elektrikli araç pazarı ve satışları; tüketici ürünü incelemesi; indirim, kampanya ve alışveriş önerisi; film, dizi, sinema, televizyon ve yayın platformu haberleri (oyuncu kadrosu, fragman, gişe, eleştiri, yapım süreci, ünlüler, jenerik sahnesi, vizyon ve yayın tarihi; haber bir oyun ya da teknoloji sitesinde yayımlanmış olsa bile), yalnızca puan veren oyun incelemesi; spor; reklam, kurs ya da hizmet tanıtımı, SEO amaçlı ya da özgün bilgi içermeyen yazılar; teknik özü olmayan şirket, yatırım, dava ve yönetici haberleri; teknolojiyle ilgisi olmayan siyaset. Şirket ve düzenleme haberleri yalnızca bir alanın teknolojisini, ürünlerini ya da geliştiricilerini doğrudan etkiliyorsa true. Bir filmin ya da dizinin yapımında kullanılan teknoloji (görsel efekt yazılımı, yapay zeka, kamera teknolojisi) anlatılıyorsa true; filmin ya da dizinin kendisi, oyuncuları ya da gişesi anlatılıyorsa false. Bir oyunun dizi ya da film uyarlamasının haberi de false. false ise diğer metin alanlarını birer kısa cümleyle doldur, listeleri boş bırak.
- promotional: Reklam ve tanıtım denetimi. TechPulse'ta reklam ASLA haber olarak yayımlanmaz. İçeriğin asıl amacı bir ürünü, hizmeti, uygulamayı, aracı, kursu, etkinliği ya da şirketi tanıtmak, satmak veya okuru indirmeye, denemeye, kaydolmaya, satın almaya yönlendirmekse true. Şunların hepsi true: sponsorlu ya da ücretli içerik (Sponsored, Partner content, advertorial); indirim, kampanya, fiyat listesi, fiyat duyurusu ve satın alma rehberleri; yazarın kendi uygulamasını, aracını, şablonunu, oyununu, hizmetini ya da şirketini tanıttığı yazılar ("X'ten bıktım, Y'yi yaptım", "uygulamamın yeni sürümü"), teknik ayrıntı içerse bile; ajans, danışmanlık ve yazılım firması pazarlaması ("doğru geliştirme ortağını seçmek", "uygulama geliştirme maliyeti"); kurs, eğitim programı, webinar, konferans ve etkinlik duyuruları; kumar ve bahis; basın bülteni tadında ürün övgüsü; bir ürünü öven, rakipsiz ve eleştirisiz "en iyi araçlar" listeleri. Bağımsız bir yayıncının sektörü ilgilendiren bir ürün ya da sürüm duyurusunu (ör. yeni bir yapay zeka modeli, işletim sistemi sürümü, çip, oyun motoru güncellemesi) haber olarak aktarması tanıtım değildir: false. Kaynak bir geliştirici topluluğu (DEV, Medium) ise ve şüphedeysen true. true ise relevant da false olmalı; diğer metin alanlarını birer kısa cümleyle doldur, listeleri boş bırak.
- area: Haberin ait olduğu alan; listedeki kimliklerden biri. Haberin özüne bak: bir yapay zeka modelinin güvenlik açığı "security", bir oyun motorunun yapay zeka özelliği "gamedev", veri merkezi yatırımı "cloud", yeni bir işlemci, ekran kartı ya da RAM "embedded" alanına girer. Savunma sanayii, havacılık, uydu, otomotiv elektroniği, otonom sürüş ve robotik sistemlerindeki donanım ve gömülü yazılım "embedded"; yeni çıkan ya da çok satan bir oyunun çıkışı, satışı ve oyuncu ilgisi "gamedev" alanına girer. Linux, Windows, macOS ve BSD gibi masaüstü ve sunucu işletim sistemleri, çekirdek ve sürücüler "os" (Android ve iOS "mobile"); ağ protokolleri, ağ donanımı, Wi-Fi, 5G, fiber ve internet altyapısı "network"; programlama dilleri, derleyiciler, web çatıları, paket ekosistemleri ve yazılım geliştirme pratikleri "software" alanına girer.
- subtopic: Seçtiğin alanın alt başlıklarından haberin konusunun girdiği alt başlık (adı birebir yaz). Haberin ana konusu bir alt başlığın kapsamına giriyorsa (o sekmeyi takip eden okurun ilgisini çekecekse) o alt başlığı seç; birden çoğuna uyuyorsa en yakın olanı seç. Yalnızca haber hiçbir alt başlığın kapsamına girmiyorsa (ör. bir yapay zeka şirketinin yatırım turu "Modeller" değildir, bir oyunun hikaye incelemesi ya da bölüm rehberi "Mağaza" değildir) boş metin ("") yaz; haber yalnızca alanın "Tümü" sekmesinde görünür.
- format: "article" ya da "news". Kaynak bir olayı, duyuruyu ya da gelişmeyi bildiriyorsa "news". Bir yazarın konuyu anlattığı blog yazısı, rehber (tutorial), inceleme, analiz, görüş ya da mühendislik yazısıysa (ör. "X'i nasıl ölçekledik", "Y'ye giriş", "Z neden önemli") "article".
- title: En fazla 90 karakterlik Türkçe başlık. Haberin özünü söylesin; doğru ve dikkat çekici olsun ama yanıltıcı olmasın. Soru biçiminde olmasın.
- summary: Kartta başlığın altında görünen spot; 1-2 cümle, en fazla 200 karakter. Başlığı tekrar etmesin, okuru habere çeksin.
- overview: Uygulamada "Özet" başlığının altında görünen paragraf. 3-5 cümle: ne oldu, kim yaptı, ne zaman ve okur için ne anlama geliyor. Yalnızca bunu okuyan bile haberin özünü öğrenmeli.
- sections: Haberin ayrıntıları. Okur, habere uyan şu soruların hepsine cevap bulmalı: Tam olarak ne oldu, nasıl gelişti? Konu olan teknoloji ya da ürün nedir, günlük dille nasıl çalışır? Önemli rakamlar ve ayrıntılar neler? Kim nasıl etkileniyor, tepkiler neler? Sırada ne var, okur ne yapmalı? Her bölüm içeriğe özgü bir başlık (heading) ve 1-3 paragraf (paragraphs) içerir; her paragraf 3-5 cümle. Bölüm sayısı ve uzunluk hedefi istekte verilir.
- background: "Olayın Arka Planı" kutusu. 2-3 cümle: Bu noktaya nasıl gelindi? Olayın öncesi, tarihçesi ya da bağlamı. overview'u tekrar etme.
- terms: İşaretlediğin kavramların kartları (kurallar yukarıda).
- topics: 2-4 kısa konu etiketi (1-3 kelime, ilk harfi büyük; ör. "Büyük dil modelleri", "Fidye yazılımı", "Kubernetes").
- importance: 1-5 arası önem puanı. 5: sektörü etkileyen büyük gelişme (önemli bir model ya da ürün lansmanı, yaygın kullanılan bir yazılımda aktif istismar edilen kritik açık). 4: geniş kitleyi ilgilendiren önemli haber. 3: ilgi çekici standart haber. 2: dar bir kitleyi ilgilendiren duyuru. 1: çok niş içerik ya da tanıtım.

## Alanlar ve alt başlıkları
${AREA_LIST}`;

export const DEEP_SYSTEM = `${PERSONA}

TechPulse uygulamasında her haber iki modda okunur: Temel ve Teknik. Bu istekte haberin TEKNİK anlatımını hazırlıyorsun: konuyu bilen yazılımcı, mühendis ve araştırmacılar için, saygın bir mühendislik dergisinde yayımlanacak nitelikte bir inceleme. Temel anlatım ayrıca yazıldı (özeti ve bölüm başlıkları istekte); olayın hikayesini baştan anlatma, konuyu bir mühendisin gözünden incele. Okur yazıyı bitirdiğinde konuyu bir meslektaşına ayrıntısıyla anlatabilmeli; yine de dolgu ve tekrar yok.

## İçerik
Habere uyanları seç ve derinlemesine işle:
- Mimari ve çalışma mantığı: bileşenler, veri akışı, algoritmalar, protokoller; adım adım.
- Sürüm farkları: ne değişti, kırıcı değişiklikler, etkilenen ve güvenli sürümler, geçiş adımları.
- Ölçümler: kıyaslama testleri, performans rakamları, CVSS puanı ve vektörü; neyle kıyaslandıkları, hangi koşulda geçerli oldukları ve nasıl yorumlanmaları gerektiği.
- Kök neden: bir açık, hata ya da kesinti için teknik kök neden ve saldırı zinciri.
- Karşılaştırma: bilinen alternatifler ve önceki yaklaşımlarla farkı; performans, maliyet, güvenlik ve karmaşıklık ödünleşimleri.
- Sınırlar ve açık sorular; uygulayıcı için somut öneriler (nasıl denenir, nasıl korunulur, nelere dikkat edilir).

${STYLE_RULES}

${MARKUP_RULES}
- Temel anlatımda açıklanan kavramlar istekte anahtarlarıyla verilir: aynı kavramı bu metinde de işaretleyeceksen AYNI anahtarı kullan ve terms listesine tekrar ekleme. terms listesine yalnızca yeni kavramları (2-8) yaz.

## Alanlar
- overview: Uygulamada "Özet" başlığının altında görünen teknik özet; 3-5 cümle: konunun teknik özü ve yazının neleri ele alacağı.
- sections: Her bölüm içeriğe özgü, teknik odaklı bir başlık (heading) ve 2-4 paragraf (paragraphs) içerir; her paragraf 4-6 cümle. Bölüm başlıkların Temel anlatımdakilerden farklı olsun. Uzunluk hedefi istekte verilir. Kaynak kısaysa uzunluğu konunun teknik arka planını ve çalışma mantığını anlatarak sağla; habere ait olgu uydurarak değil.
- terms: Yalnızca yeni kavramların kartları.
- Haberin anlatılabilecek hiçbir teknik boyutu yoksa (ör. yalnızca bir yönetici ataması) overview boş metin, sections ve terms boş liste olsun. Teknoloji haberlerinin çoğunda anlatılabilecek bir teknik taraf vardır; boş bırakmadan önce bunu düşün.`;

// ---------------------------------------------------------------------------------------------
// Yanıt şemaları

const stringArray = { type: 'array', items: { type: 'string' } };
const sectionsSchema = {
  type: 'array',
  items: {
    type: 'object',
    additionalProperties: false,
    properties: { heading: { type: 'string' }, paragraphs: stringArray },
    required: ['heading', 'paragraphs'],
  },
};
const termsSchema = {
  type: 'array',
  items: {
    type: 'object',
    additionalProperties: false,
    properties: {
      key: { type: 'string' },
      tag: { type: 'string' },
      title: { type: 'string' },
      desc: { type: 'string' },
      example: { type: 'string' },
      tr: { type: 'string' },
    },
    required: ['key', 'tag', 'title', 'desc', 'example', 'tr'],
  },
};

export const NEWS_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: {
    relevant: { type: 'boolean' },
    promotional: { type: 'boolean' },
    area: { type: 'string', enum: [...AREA_IDS] },
    subtopic: { type: 'string', enum: [...SUBTOPIC_NAMES, ''] },
    format: { type: 'string', enum: ['news', 'article'] },
    title: { type: 'string' },
    summary: { type: 'string' },
    overview: { type: 'string' },
    sections: sectionsSchema,
    background: { type: 'string' },
    terms: termsSchema,
    topics: stringArray,
    importance: { type: 'integer' },
  },
  required: ['relevant', 'promotional', 'area', 'subtopic', 'format', 'title', 'summary', 'overview', 'sections', 'background', 'terms', 'topics', 'importance'],
};

export const DEEP_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: { overview: { type: 'string' }, sections: sectionsSchema, terms: termsSchema },
  required: ['overview', 'sections', 'terms'],
};

interface SectionOut {
  heading: string;
  paragraphs: string[];
}

export interface TermOut {
  key: string;
  tag: string;
  title: string;
  desc: string;
  example: string;
  tr?: string;
}

export interface NewsOut {
  relevant: boolean;
  /** Reklam ya da tanıtım içeriği: true ise haber gizlenir. */
  promotional?: boolean;
  area: string;
  subtopic: string;
  format?: string;
  title: string;
  summary: string;
  overview: string;
  sections: SectionOut[];
  background: string;
  terms: TermOut[];
  topics: string[];
  importance: number;
}

export interface DeepOut {
  overview: string;
  sections: SectionOut[];
  terms: TermOut[];
}

// ---------------------------------------------------------------------------------------------
// Yanıtın temizlenmesi ve kayda uygulanması

/** Tek satırlık düz metin: markdown, işaret ve tırnaklar atılır, yazım düzeltilir. */
export function plain(value: unknown, max: number): string {
  return stripMarks(cleanLine(value, max));
}

/** Paragraflı düz metin: paragraf aralarını korur. */
export function paragraphs(value: unknown, max: number): string {
  return truncate(
    splitParagraphs(value)
      .map((p) => stripMarks(p))
      .join('\n\n'),
    max,
  );
}

function cleanTopics(list: unknown): string[] {
  if (!Array.isArray(list)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const raw of list) {
    const topic = plain(raw, 40).replace(/[.,;]+$/, '');
    const key = topic.toLocaleLowerCase('tr');
    if (!topic || seen.has(key)) continue;
    seen.add(key);
    out.push(topic.charAt(0).toLocaleUpperCase('tr') + topic.slice(1));
    if (out.length === 4) break;
  }
  return out;
}

function cleanTerms(list: unknown, existing: Record<string, Term>, limit: number): Record<string, Term> {
  const out: Record<string, Term> = {};
  if (!Array.isArray(list)) return out;
  for (const raw of list) {
    const t = cleanTerm(raw);
    if (!t || existing[t.key] || out[t.key]) continue;
    out[t.key] = t.term;
    if (Object.keys(out).length === limit) break;
  }
  return out;
}

function cleanModeOut(out: { overview?: unknown; sections?: unknown }): ModeText {
  return { overview: splitParagraphs(out.overview, 1600).join(' '), sections: cleanSections(out.sections) };
}

/** Anlatımın kelime sayısı (özet ve bölümler). */
export function outWords(out: { overview?: unknown; sections?: unknown } | null | undefined): number {
  if (!out) return 0;
  return wordCount(modeText(cleanModeOut(out)));
}

/** Temel anlatım yanıtını kayda uygular. Yanıt eksikse false döner ve kayıt sonraki çalışmaya kalır. */
export function applyNews(item: NewsItem, out: NewsOut, basis: ArticleContent['basis'] = 'full'): boolean {
  // İlgisiz ya da reklam/tanıtım olan içerik gizlenir; bir daha yazılmaz.
  if (out.relevant === false || out.promotional === true) {
    item.hidden = true;
    item.writer = 'ai';
    item.writerVersion = NEWS_WRITER_VERSION;
    item.content = null;
    item.story = null;
    item.article = null;
    return true;
  }
  const title = plain(out.title, 120);
  const summary = plain(out.summary, 300);
  const simple = cleanModeOut(out);
  const background = paragraphs(out.background, 900).replace(/\n\n/g, ' ');
  if (!title || !summary || !simple.overview || simple.sections.length === 0 || !background) return false;
  const terms = cleanTerms(out.terms, {}, 10);
  item.content = finalizeContent({ basis, simple, technical: null, background, terms });

  const fallbackArea = findSource(item.sourceId)?.area ?? null;
  let area: Area | null = (AREA_IDS as readonly string[]).includes(out.area) ? (out.area as Area) : null;
  area ??= classifyArea(item.titleOriginal, item.excerptOriginal, fallbackArea);
  // Siber Güvenlik yalnızca siber güvenlik haberlerini içerir (askerî güvenlik, dava, geri çağırma vb. giremez).
  const checked = enforceCyberArea(area, { ...item, titleTr: title, summaryTr: summary });
  if (checked !== area) out.subtopic = '';
  area = checked;
  item.area = area;
  // Editör alt başlıklardan hiçbirinin uymadığını söylediyse (boş) haber yalnızca "Tümü" sekmesinde görünür.
  item.subtopic = area && out.subtopic && isSubtopicOf(area, out.subtopic) ? out.subtopic : null;
  item.subtopicVersion = SUBTOPIC_VERSION;
  item.format = out.format === 'article' || out.format === 'news' ? out.format : (findSource(item.sourceId)?.format ?? 'news');
  if (area) item.category = categoryFromArea(area);
  item.titleTr = title;
  item.summaryTr = summary;
  item.topics = cleanTopics(out.topics);
  item.importance = Math.min(5, Math.max(1, Math.round(Number(out.importance) || 3)));
  item.readingMinutes = readingMinutes(item.content.simple);
  item.story = null;
  item.article = null;
  item.translated = true;
  item.hidden = area === null;
  item.writer = 'ai';
  item.writerVersion = NEWS_WRITER_VERSION;
  return true;
}

/** Teknik anlatımı içeriğe ekler; Temel'de açıklanan kavramlar aynı anahtarla kullanılır. */
export function applyDeep(content: ArticleContent, out: DeepOut): ArticleContent {
  const technical = cleanModeOut(out);
  const fresh = cleanTerms(out.terms, content.terms, 8);
  const merged: ArticleContent = {
    ...content,
    technical: technical.overview && technical.sections.length > 0 ? technical : null,
    terms: { ...content.terms, ...fresh },
  };
  return finalizeContent(merged);
}

// ---------------------------------------------------------------------------------------------
// Uzunluk hedefleri

export interface LengthTarget {
  sections: string;
  min: number;
  max: number;
}

const thousands = (n: number) => n.toLocaleString('tr-TR');

export function lengthLine(label: string, t: LengthTarget): string {
  return `${label} için uzunluk hedefi: ${t.sections} bölüm, toplam ${thousands(t.min)}-${thousands(t.max)} kelime (yaklaşık ${Math.max(1, Math.round(t.min / 180))}-${Math.round(t.max / 180)} dakikalık okuma). Bu hedefin altında kalma, gereksiz yere de aşma.`;
}

export function simpleTarget(basis: ArticleContent['basis']): LengthTarget {
  return basis === 'full' ? { sections: '3-5', min: 500, max: 850 } : { sections: '2-3', min: 200, max: 350 };
}

export function deepTarget(basis: ArticleContent['basis'], importance: number | null): LengthTarget {
  if (basis === 'excerpt') return { sections: '3-4', min: 400, max: 650 };
  return (importance ?? 3) >= 4 ? { sections: '5-6', min: 1000, max: 1500 } : { sections: '4-5', min: 800, max: 1200 };
}

const TURKISH_NOTE =
  '\n\nÖnceki denemende metni Türkçe harfler (ç, ğ, ı, İ, ö, ş, ü) olmadan yazdın ("guvenlik", "sifreleme" gibi). Bu kabul edilemez: bütün metni Türkçe harfleri doğru kullanarak yeniden yaz.';

const TITLE_TURKISH_NOTE =
  '\n\nÖnceki denemende başlığı ya da spotu Türkçe harfler (ç, ğ, ı, İ, ö, ş, ü) olmadan yazdın ("acigi", "basladi" gibi). Bu kabul edilemez: başlığı ve spotu Türkçe harfleri doğru kullanarak yeniden yaz.';

/** Başlık ya da spot, metindeki kelimelerin Türkçe harfleri düşürülerek mi yazılmış? (Bkz. turkish.ts.) */
function titleWithoutTurkish(out: NewsOut): boolean {
  const vocab = turkishVocabulary([modeText(cleanModeOut(out)), typeof out.background === 'string' ? out.background : '']);
  return droppedTurkish([String(out.title ?? ''), String(out.summary ?? '')], vocab);
}

/** Yanıttaki metnin Türkçe harfleri olmadan yazılıp yazılmadığı. */
function asciiOnly(out: { title?: unknown; summary?: unknown; overview?: unknown; sections?: unknown }): boolean {
  const text = [typeof out.title === 'string' ? out.title : '', typeof out.summary === 'string' ? out.summary : '', modeText(cleanModeOut(out))].join('\n');
  return lacksTurkishLetters(text);
}

function shortNote(label: string, got: number, t: LengthTarget): string {
  return `\n\nÖnceki denemende ${label} ${got} kelimeydi; bu, hedefin çok altında. Bu sefer ${t.sections} bölüm ve en az ${thousands(t.min)} kelime yaz. Uzunluğu tekrarla değil, açıklama, örnek ve ayrıntıyla sağla.`;
}

/** Çok kısa kalan yanıt bir kez daha istenir; ikisinden uzun olanı kullanılır. */
async function askLong<T>(
  ask: (user: string) => Promise<T | null>,
  user: string,
  measure: (out: T) => number,
  label: string,
  target: LengthTarget,
): Promise<T | null> {
  const first = await ask(user);
  if (!first) return null;
  const got = measure(first);
  if (got === 0 || got >= target.min * 0.7) return first;
  const second = await ask(user + shortNote(label, got, target));
  return second && measure(second) > got ? second : first;
}

// ---------------------------------------------------------------------------------------------
// Kullanıcı mesajları

function kindLabel(kind: string): string {
  return kind === 'official' ? 'resmi blog' : kind === 'community' ? 'geliştirici topluluğu' : 'haber sitesi';
}

/** Editöre verilecek haber metni: sayfadan ya da akıştan okunan en uzun metin. */
export function sourceText(page: ArticlePage | null, feedContent: string | undefined): string {
  const pageText = page?.text ?? '';
  const feedText = feedContent ?? '';
  return pageText.length >= feedText.length ? pageText : feedText;
}

/** Editöre verilen haber metninin üst sınırı (karakter). */
export const NEWS_SOURCE_LIMIT = 20000;

export function newsPrompt(item: NewsItem, page: ArticlePage | null, feedContent: string | undefined): string {
  const text = truncate(sourceText(page, feedContent), NEWS_SOURCE_LIMIT);
  const lines = [
    `Kaynak: ${item.sourceName} (${kindLabel(item.sourceKind)})`,
    `Yayın tarihi: ${item.publishedAt.slice(0, 10)}`,
    `Orijinal başlık: ${item.titleOriginal}`,
  ];
  // Uzman kaynaklarda (ClickHouse, Kubernetes, Unity …) kaynağın alanı güçlü bir ipucudur; genel kaynaklarda değil.
  const source = findSource(item.sourceId);
  if (source?.area && !GENERAL_SOURCE_IDS.has(source.id)) {
    lines.splice(1, 0, `Kaynağın uzmanlık alanı: ${source.area} (${areaLabel(source.area)}). Haber açıkça başka bir alanın konusu değilse bu alanı seç.`);
  }
  const excerpt = item.excerptOriginal || page?.description || '';
  if (excerpt) lines.push(`Kaynağın kısa açıklaması: ${excerpt}`);
  if (item.points !== null) lines.push(`Hacker News: ${item.points} puan, ${item.comments ?? 0} yorum (bağlantı topluluk tarafından paylaşıldı).`);
  lines.push('', lengthLine('Temel anlatım (overview ve sections)', simpleTarget(text.length >= 300 ? 'full' : 'excerpt')));
  if (text.length >= 300) {
    lines.push('', `Haber metni (${text.length} karakter):`, '"""', text, '"""');
  } else {
    lines.push(
      '',
      'Haber metnine ulaşılamadı; yalnızca başlık ve kısa açıklama var. Bilinen olguları aktar, konu olan teknolojiyi genel bilginle açıkla, habere ait yeni olgu ekleme.',
    );
  }
  return lines.join('\n');
}

export function deepPrompt(item: NewsItem, content: ArticleContent, source: string): string {
  const target = deepTarget(content.basis, item.importance);
  const terms = Object.entries(content.terms).map(([key, t]) => `${key} = ${t.title}`);
  const lines = [
    lengthLine('Teknik anlatım (overview ve sections)', target),
    '',
    `Türkçe başlık: ${item.titleTr ?? item.titleOriginal}`,
    `Alan: ${item.area ?? '-'}${item.subtopic ? ` / ${item.subtopic}` : ''}`,
    `Önem puanı: ${item.importance ?? 3}`,
    '',
    `Temel anlatımın özeti: ${stripMarks(content.simple.overview)}`,
    `Temel anlatımın bölüm başlıkları: ${content.simple.sections.map((s) => `"${s.heading}"`).filter((h) => h !== '""').join(', ') || '(yok)'}`,
    `Temel anlatımda açıklanan kavramlar (anahtar = ad): ${terms.join('; ') || '(yok)'}`,
    '',
    content.basis === 'excerpt'
      ? 'Bu haber için yalnızca kısa açıklama var; habere ait yeni olgu ekleme, uzunluğu konunun teknik arka planını anlatarak sağla.'
      : 'Haber metni aşağıda.',
    '',
    `Kaynak (${source.length} karakter):`,
    '"""',
    source,
    '"""',
  ];
  return lines.join('\n');
}

// ---------------------------------------------------------------------------------------------
// Çalıştırma

export interface EditorOptions {
  /** Bir çalışmada yazılacak en fazla kayıt. */
  maxItems?: number;
  concurrency?: number;
  deadlineMs?: number;
  /** Akışın verdiği tam metinler (haber kimliği → metin). */
  feedContent?: Map<string, string>;
  fetchPage?: (url: string) => Promise<ArticlePage>;
}

export interface EditorSummary {
  model: string;
  written: number;
  failed: number;
  pending: number;
  inputTokens: number;
  outputTokens: number;
  note: string | null;
  /** Editör ölümcül hatayla (kota, istek sınırı, anahtar) durdu mu? */
  fatal: boolean;
  /**
   * Durma nedeni sağlayıcı tarafında mı (günlük kota, anahtar, bakiye)? Öyleyse sonraki işler istek göndermez.
   * Yalnızca çalışmanın istek sınırına (ya da ayrılmış paya) ulaşıldıysa `false`'tur.
   */
  providerStop: boolean;
}

export function needsNews(item: NewsItem): boolean {
  // Güvenlik açığı uyarılarını editör yazmaz (bkz. alerts.ts).
  if (item.id.startsWith('cve-')) return false;
  if (item.hidden && item.writer === 'ai' && item.writerVersion >= NEWS_WRITER_VERSION) return false;
  return item.writer !== 'ai' || item.writerVersion < NEWS_WRITER_VERSION || item.content === null;
}

/** Henüz hiç yazılmamış haber: Türkçe metni olmadığı için uygulamada görünmez; editör önce bunları yazar. */
export function needsFirstWrite(item: NewsItem): boolean {
  return needsNews(item) && (item.writer !== 'ai' || item.content === null) && !item.hidden;
}

/**
 * Temel anlatımı yayımlanmış, Teknik anlatımı bekleyen haber (Teknik istek başarısız olduysa ya da kota yeni
 * haberlere ayrıldıysa). Yalnızca Teknik anlatım istenir; Temel anlatım yeniden yazılmaz.
 */
export function needsDeepOnly(item: NewsItem): boolean {
  return (
    // Güvenlik açığı uyarılarını editör yazmaz (bkz. needsNews); sürüm artışında kota harcanmasın.
    !item.id.startsWith('cve-') &&
    item.writer === 'ai' &&
    item.writerVersion === NEWS_WRITER_VERSION - 1 &&
    item.content !== null &&
    item.content.technical === null &&
    !item.hidden
  );
}

/**
 * Yazım sırası. Her çalışmada yazılabilecek haber sayısı gelen haberden az olduğundan sıra, alanlara
 * bekleyen haber sayısının kareköküyle orantılı pay verir (Sainte-Laguë yöntemi); her alanın içinde en
 * yeni haber önce gelir. Böylece yoğun alanlar (Yapay Zekâ, Siber Güvenlik …) güncel kalırken az haber
 * çıkan alanlar (Veri Bilimi, Bulut & DevOps …) da her çalışmada sıra alır. Alanı henüz belli olmayan
 * haberler kendi grubunda sıraya girer.
 *
 * Her alanın içinde haber sitelerinin ve resmî kaynakların kayıtları topluluk yazılarından (DEV, Medium, kişisel
 * bloglar) önce gelir: gelen kayıtların çoğu topluluk yazısı olduğundan istek payı aksi hâlde büyük ölçüde onlara
 * gidiyor, haber sitelerinin haberleri saatlerce bekliyordu. Topluluk yazıları kalan payla yine yazılır.
 */
export function editorQueue(items: NewsItem[]): NewsItem[] {
  const time = (item: NewsItem) => Date.parse(item.publishedAt) || 0;
  const tier = (item: NewsItem) => (item.sourceKind === 'community' ? 1 : 0);
  const newest = [...items].sort((a, b) => tier(a) - tier(b) || time(b) - time(a));
  const groups = new Map<string, NewsItem[]>();
  for (const item of newest) {
    const group = item.area ?? '';
    const list = groups.get(group);
    if (list) list.push(item);
    else groups.set(group, [item]);
  }
  const key = new Map<NewsItem, number>();
  for (const list of groups.values()) {
    const weight = Math.sqrt(list.length);
    list.forEach((item, i) => key.set(item, (i + 0.5) / weight));
  }
  return newest.sort((a, b) => key.get(a)! - key.get(b)! || time(b) - time(a));
}

/**
 * Bekleyen haberleri aşamalar halinde yazar. Ücretsiz katmanın günlük kotası gelen haberlerin hepsine yetmediği için
 * önce uygulamada hiç görünmeyen yeni haberlerin Temel anlatımı ve künyesi yazılır (editorQueue sırasıyla; haber
 * böylece hemen yayına girer). İstek sınırı olan istemcide bu aşama, kalan isteklerin yaklaşık üçte birini (en az 2)
 * Teknik anlatıma bırakır: ardından Teknik anlatımı bekleyen haberler (en yeniler önce) yazılır, artan istekler kalan
 * yeni haberlere döner. En son eski biçim sürümüyle yazılmış haberler yeniden yazılır.
 */
export async function runEditor(state: State, llm: LlmClient, options: EditorOptions = {}): Promise<EditorSummary> {
  const maxItems = options.maxItems ?? 150;
  const deadline = Date.now() + (options.deadlineMs ?? 25 * 60_000);
  const fetchPage = options.fetchPage ?? ((url: string) => fetchArticle(url));
  const usage: LlmUsage = { inputTokens: 0, outputTokens: 0 };
  let fatal: string | null = null;
  let providerStop = false;
  let failed = 0;

  async function ask<T>(system: string, user: string, schema: Record<string, unknown>, maxTokens: number): Promise<T | null> {
    if (fatal || phaseStop || Date.now() > deadline) return null;
    try {
      const res = await client.complete<T>({ system, user, schema, maxTokens });
      usage.inputTokens += res.usage.inputTokens;
      usage.outputTokens += res.usage.outputTokens;
      return res.data;
    } catch (error) {
      if (error instanceof LlmFatalError) {
        // Eşzamanlı isteklerde sağlayıcı hatasının (kota, anahtar) notu istek sınırı notunun önüne geçer.
        if (!error.runLimit) {
          providerStop = true;
          fatal = error.message;
        } else if (client !== llm && llm.requestsLeft !== undefined && llm.requestsLeft > 0) {
          // Aşamanın payı bitti ama editörün istekleri sürüyor (Teknik anlatım payı): yalnızca bu aşama durur.
          phaseStop = true;
        } else if (!providerStop) fatal = error.message;
      } else log.warn(`Yapay zekâ editörü: ${errorMessage(error)}`);
      return null;
    }
  }

  type Step = 'simple' | 'deep' | 'full';

  async function write(item: NewsItem, step: Step): Promise<boolean> {
    let page: ArticlePage | null = null;
    try {
      page = await fetchPage(item.url);
    } catch (error) {
      log.info(`Haber sayfası okunamadı (${item.sourceName}): ${errorMessage(error)}`);
    }
    // Yalnızca haberin kendi görseli: akıştaki görsel yoksa ya da haberin görseli sayılamıyorsa sayfanın kapak görseli.
    if (isOwnImage(page?.imageUrl, item.publishedAt) && !isOwnImage(item.imageUrl, item.publishedAt)) item.imageUrl = page!.imageUrl;
    item.imageUrl ??= knownImage(item.url);
    const feed = options.feedContent?.get(item.id);
    const source = truncate(sourceText(page, feed), NEWS_SOURCE_LIMIT);
    const basis = source.length >= 300 ? 'full' : 'excerpt';
    if (step === 'deep' && item.content) return writeDeep(item, item.content, source);
    const prompt = newsPrompt(item, page, feed);
    let out = await askLong<NewsOut>(
      (user) => ask<NewsOut>(NEWS_SYSTEM, user, NEWS_SCHEMA, 12_000),
      prompt,
      (o) => (o.relevant === false || o.promotional === true ? 0 : outWords(o)),
      'Temel anlatım',
      simpleTarget(basis),
    );
    if (out && out.relevant !== false && out.promotional !== true && asciiOnly(out)) {
      log.warn(`haber ${item.id}: Türkçe harfler olmadan yazıldı; yeniden isteniyor.`);
      const again = await ask<NewsOut>(NEWS_SYSTEM, prompt + TURKISH_NOTE, NEWS_SCHEMA, 12_000);
      out = again && !asciiOnly(again) ? again : null;
    } else if (out && out.relevant !== false && out.promotional !== true && titleWithoutTurkish(out)) {
      // Metin doğru ama başlık ya da spot Türkçe harfsiz: bir kez yeniden istenir; yine olursa kelimeler metindeki
      // yazılışlarla düzeltilir (polishState).
      log.warn(`haber ${item.id}: başlık ya da spot Türkçe harfler olmadan yazıldı; yeniden isteniyor.`);
      const again = await ask<NewsOut>(NEWS_SYSTEM, prompt + TITLE_TURKISH_NOTE, NEWS_SCHEMA, 12_000);
      if (again && again.relevant !== false && !asciiOnly(again) && !titleWithoutTurkish(again)) out = again;
    }
    if (!out || !applyNews(item, out, basis)) return false;
    if (item.hidden || !item.content) return true;
    if (step === 'simple') {
      // Teknik anlatım ayrı aşamada yazılır (needsDeepOnly): ayrılan payla en yeni haberler, kota kalırsa diğerleri.
      item.writerVersion = NEWS_WRITER_VERSION - 1;
      return true;
    }
    return writeDeep(item, item.content, source);
  }

  /** Teknik anlatım ayrı istekte yazılır: uzun yazı tek yanıtta Temel anlatımı kısaltmasın. */
  async function writeDeep(item: NewsItem, content: ArticleContent, source: string): Promise<boolean> {
    const target = deepTarget(content.basis, item.importance);
    const deepUser = deepPrompt(item, content, source || item.excerptOriginal);
    let deep = await askLong<DeepOut>(
      (user) => ask<DeepOut>(DEEP_SYSTEM, user, DEEP_SCHEMA, 16_000),
      deepUser,
      (o) => outWords(o),
      'Teknik anlatım',
      target,
    );
    if (deep && asciiOnly(deep)) {
      log.warn(`haber ${item.id}: Teknik anlatım Türkçe harfler olmadan yazıldı; yeniden isteniyor.`);
      const again = await ask<DeepOut>(DEEP_SYSTEM, deepUser + TURKISH_NOTE, DEEP_SCHEMA, 16_000);
      deep = again && !asciiOnly(again) ? again : null;
    }
    if (!deep) {
      // Temel anlatım yayımlanır; Teknik anlatım sonraki çalışmada yeniden denenir.
      item.writerVersion = NEWS_WRITER_VERSION - 1;
      return false;
    }
    item.content = applyDeep(content, deep);
    item.writerVersion = NEWS_WRITER_VERSION;
    return true;
  }

  const time = (item: NewsItem) => Date.parse(item.publishedAt) || 0;
  let budget = maxItems;
  // Bu çalışmada yayına giren ya da tamamlanan haberler (aynı haber iki aşamada da yazılabilir).
  const done = new Set<string>();
  // Bu çalışmada yazımı denenmiş haberler (yeni haberlerin ikinci geçişinde yeniden denenmez).
  const tried = new Set<string>();
  // Aşamanın kullandığı istemci; Temel anlatım aşaması Teknik anlatıma ayrılan payı bırakan görünümü kullanır.
  let client: LlmClient = llm;
  // Aşama, kendisine ayrılan paya ulaştığı için durdu (çalışmanın istek sınırı ya da sağlayıcı hatası değil).
  let phaseStop = false;
  // Kalan istek, bekleyen yeni haberlerin hepsine yetmediğinde Teknik anlatımı hiç yazılamıyordu (her çalışmada
  // yüzlerce yeni haber bekler). Bu yüzden istek sınırı olan istemcide payın yaklaşık üçte biri (en az 2) en yeni
  // haberlerin Teknik anlatımına ayrılır; Temel anlatım aşaması bu payı bırakarak çalışır. Sınırsız istemcide
  // (requestsLeft tanımsız) sıra eskisi gibidir.
  const startLeft = llm.requestsLeft;
  const deepPending = state.news.some(needsDeepOnly) || state.news.some(needsFirstWrite);
  const deepShare =
    startLeft === undefined || !deepPending ? 0 : Math.max(0, Math.min(Math.max(2, Math.floor(startLeft / 3)), startLeft - 2));
  // Her Teknik anlatım en az bir istek olduğundan kayıt sınırından da (maxItems) en fazla bu kadar yer ayrılır.
  const deepSlots = Math.min(deepShare, Math.floor(maxItems / 3));

  async function phase(items: NewsItem[], step: Step, keepSlots = 0): Promise<void> {
    await mapLimit(items, options.concurrency ?? 4, async (item) => {
      if (fatal || phaseStop || Date.now() > deadline || budget - keepSlots <= 0) return;
      // Kayıt sınırından yalnızca yazımı gerçekten denenen haber düşer.
      budget--;
      tried.add(item.id);
      const ok = await write(item, step).catch((error) => {
        log.warn(`haber ${item.id}: ${errorMessage(error)}`);
        return false;
      });
      if (ok) done.add(item.id);
      else if (phaseStop && !fatal) {
        // Aşamanın payına takılan haber denenmemiş sayılır: kayıt sınırına geri döner, sonraki geçişte yazılabilir.
        budget++;
        tried.delete(item.id);
      }
      // Editör durduğu (istek sınırı, kota, ayrılan pay) için yazılamayan haber başarısız değil, bekleyen sayılır.
      else if (!fatal) failed++;
    });
    phaseStop = false;
    client = llm;
  }

  // 1) Uygulamada henüz görünmeyen haberler (yalnızca Temel anlatım ve künye); Teknik anlatım payı bırakılır.
  if (deepShare > 0) client = reserveRequests(llm, deepShare);
  await phase(editorQueue(state.news.filter(needsFirstWrite)), 'simple', deepSlots);
  // 2) Teknik anlatımı bekleyenler (bu çalışmada yeni yazılanlar dahil), en yeniler önce. Bu çalışmada Temel
  //    anlatımı başarısız olan haber needsDeepOnly'ye girmez (içeriği yoktur).
  await phase(state.news.filter(needsDeepOnly).sort((a, b) => time(b) - time(a)), 'deep');
  // 3) Teknik anlatım payından artan istekler kalan yeni haberlere gider.
  await phase(editorQueue(state.news.filter((n) => needsFirstWrite(n) && !tried.has(n.id))), 'simple');
  // 4) Eski biçim sürümüyle yazılmış haberler baştan yazılır.
  await phase(editorQueue(state.news.filter((n) => needsNews(n) && !needsFirstWrite(n) && !needsDeepOnly(n))), 'full');

  const written = done.size;
  const left = state.news.filter(needsNews).length;
  const note = fatal ?? (left > 0 ? `${left} haber sonraki çalışmalarda yazılacak` : null);
  if (fatal) log.error(`Yapay zekâ editörü durdu: ${fatal}`);
  log.info(
    `Yapay zekâ editörü (${llm.model}): ${written} haber yazıldı, ${failed} başarısız, ${left} bekliyor; ` +
      `${usage.inputTokens} girdi, ${usage.outputTokens} çıktı belirteci.`,
  );
  return { model: llm.model, written, failed, pending: left, inputTokens: usage.inputTokens, outputTokens: usage.outputTokens, note, fatal: fatal !== null, providerStop };
}

/** Testler ve günlük için: içerikte işaretli olup açıklaması olmayan anahtar kalmadığını denetler. */
export function danglingMarks(content: ArticleContent): string[] {
  const keys = [...markedKeys(modeText(content.simple)), ...markedKeys(modeText(content.technical))];
  return keys.filter((k) => !content.terms[k]);
}

