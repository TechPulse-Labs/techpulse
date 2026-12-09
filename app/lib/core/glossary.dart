import 'format.dart';

/// Temel kavramlar sözlüğü. Haber metninde geçen ve teknolojiye uzak bir okurun bilmeyebileceği yerleşik kavramlar
/// (AES, TLS, VPN, API, ML-KEM, hardening …) yapay zeka editörü işaretlemese de tanınır: metinde yalnızca koyu
/// renkle gösterilir, dokununca kısa açıklaması ve Türkçe karşılığı açılır. Sektörde İngilizce adıyla kullanılan
/// kavramlar (hardening gibi) zorla çevrilmez; Türkçesi açıklama kartında küçük olarak yazılır.
class GlossaryEntry {
  const GlossaryEntry(
    this.term, {
    required this.title,
    required this.tag,
    required this.desc,
    this.tr,
    this.example = '',
    this.forms = const [],
  });

  /// Metinde aranan ana yazım (ör. "TLS").
  final String term;

  /// Kartın başlığı: kavramın tam adı ve açılımı.
  final String title;

  /// Türkçe karşılığı (kavram zaten Türkçeyse null).
  final String? tr;

  /// Alt alan etiketi (büyük harfle).
  final String tag;
  final String desc;

  /// "Pratikte Ne İşe Yarar?"
  final String example;

  /// Ana yazım dışında tanınan yazımlar (ör. "Hardening", "zero-day").
  final List<String> forms;

  List<String> get allForms => [term, ...forms];
}

/// Bir haber içinde temel kavram işaretlemesinin durumu: her kavram yalnızca ilk geçtiği yerde işaretlenir; yapay
/// zeka editörünün zaten açıkladığı kavramlar ([excluded]) işaretlenmez.
class GlossaryScope {
  GlossaryScope({Set<String> excluded = const {}}) : _excluded = excluded;

  final Set<String> _excluded;
  final Set<String> _seen = {};

  /// Kavram bu haberde ilk kez mi geçiyor? (true dönerse artık görülmüş sayılır.)
  bool claim(GlossaryEntry entry) {
    if (_excluded.contains(entry.term) || _seen.contains(entry.term)) return false;
    _seen.add(entry.term);
    return true;
  }
}

abstract final class Glossary {
  static final Map<String, GlossaryEntry> _byForm = {
    for (final e in kGlossary)
      for (final f in e.allForms) f: e,
  };

  /// Bütün yazımlar, uzundan kısaya (ör. "ML-KEM", "ML"den önce denenir). Kavram bir harf ya da rakamla bitişikse
  /// (ör. "APT28") ya da ardından "-rakam" geliyorsa (ör. "CVE-2026-1234", "GPT-5") eşleşmez.
  static final RegExp _pattern = () {
    final forms = _byForm.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    return RegExp(
      '(?<![\\p{L}\\p{N}_])(${forms.map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}_])(?!-\\d)',
      unicode: true,
    );
  }();

  /// Metni parçalara böler: kavram parçalarında [entry] dolu, düz metinde null. Kavram yalnızca [scope] izin
  /// veriyorsa (haberde ilk geçişi ve editör açıklamamışsa) işaretlenir.
  static List<(String text, GlossaryEntry? entry)> split(String text, GlossaryScope scope) {
    final out = <(String, GlossaryEntry?)>[];
    var last = 0;
    for (final m in _pattern.allMatches(text)) {
      final entry = _byForm[m.group(1)];
      if (entry == null || !scope.claim(entry)) continue;
      if (m.start > last) out.add((text.substring(last, m.start), null));
      out.add((m.group(1)!, entry));
      last = m.end;
    }
    if (last < text.length) out.add((text.substring(last), null));
    return out;
  }

  /// Yapay zeka editörünün açıkladığı kavramlarla örtüşen sözlük kavramları (kart başlığında ya da anahtarında
  /// geçenler): bunlar metinde ikinci kez işaretlenmez.
  static Set<String> excludedBy(Iterable<(String key, String title)> terms) {
    final out = <String>{};
    for (final (key, title) in terms) {
      final haystack = Fmt.lower('$key $title');
      for (final e in kGlossary) {
        if (e.allForms.any((f) => _containsWord(haystack, Fmt.lower(f)))) out.add(e.term);
      }
    }
    return out;
  }

  static bool _containsWord(String haystack, String word) =>
      RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(word)}(?![\\p{L}\\p{N}])', unicode: true).hasMatch(haystack);

  /// Kart başlığına göre Türkçe karşılık (editörün açıkladığı kavramın Türkçesi yazılmamışsa sözlükten).
  static String? trFor(String title) {
    final lower = Fmt.lower(title);
    for (final e in kGlossary) {
      if (e.tr != null && e.allForms.any((f) => _containsWord(lower, Fmt.lower(f)))) return e.tr;
    }
    return null;
  }

  static GlossaryEntry? lookup(String form) => _byForm[form];
}

const kGlossary = <GlossaryEntry>[
  // Kriptografi ve kimlik doğrulama
  GlossaryEntry(
    'AES',
    title: 'AES (Advanced Encryption Standard)',
    tr: 'Gelişmiş Şifreleme Standardı',
    tag: 'KRİPTOGRAFİ',
    desc:
        'Veriyi aynı anahtarla şifreleyip çözen (simetrik) blok şifreleme algoritması. 2001’de NIST tarafından standartlaştırıldı; 128, 192 ya da 256 bitlik anahtarlarla çalışır ve bugün en yaygın şifreleme yöntemidir.',
    example: 'Telefonunuzun depolaması, Wi-Fi bağlantınız ve parola yöneticiniz verileri AES ile şifreler.',
  ),
  GlossaryEntry(
    'RSA',
    title: 'RSA (Rivest-Shamir-Adleman)',
    tag: 'KRİPTOGRAFİ',
    desc:
        'Açık ve gizli anahtar çiftiyle çalışan (asimetrik) şifreleme ve dijital imza algoritması. Güvenliği çok büyük sayıları asal çarpanlarına ayırmanın zorluğuna dayanır; güçlü kuantum bilgisayarlar bu varsayımı kırabileceği için yerini kuantum sonrası algoritmalara bırakmaya başlıyor.',
    example:
        'Bir web sitesinin sertifikası RSA ile imzalanabilir; tarayıcınız bu imzayla sitenin gerçekten o site olduğunu doğrular.',
  ),
  GlossaryEntry(
    'TLS',
    title: 'TLS (Transport Layer Security)',
    tr: 'Taşıma Katmanı Güvenliği',
    tag: 'AĞ GÜVENLİĞİ',
    desc:
        'İnternetteki bağlantıyı şifreleyen ve karşı tarafın kimliğini sertifikayla doğrulayan protokol. Adres çubuğundaki “https” ve kilit simgesi bağlantının TLS ile korunduğunu gösterir; SSL’in güncel ve güvenli halefidir.',
    example: 'İnternet bankacılığına girdiğinizde parolanız ve hesap bilgileriniz TLS sayesinde yolda okunamaz.',
  ),
  GlossaryEntry(
    'SSL',
    title: 'SSL (Secure Sockets Layer)',
    tr: 'Güvenli Yuva Katmanı',
    tag: 'AĞ GÜVENLİĞİ',
    desc:
        'TLS’in eski ve artık güvensiz kabul edilen öncülü. Günlük dilde hala “SSL sertifikası” denir ama bugünkü bağlantılarda kullanılan protokol TLS’tir.',
  ),
  GlossaryEntry(
    'VPN',
    title: 'VPN (Virtual Private Network)',
    tr: 'Sanal Özel Ağ',
    tag: 'AĞ GÜVENLİĞİ',
    desc:
        'Cihazınızla bir sunucu arasında şifreli bir tünel kurup internet trafiğinizi bu tünelden geçiren teknoloji. Şirket ağına uzaktan güvenle bağlanmak ya da herkese açık Wi-Fi’da trafiği korumak için kullanılır.',
    example: 'Evden çalışan bir mühendis şirketin iç sistemlerine VPN üzerinden bağlanır.',
  ),
  GlossaryEntry(
    'NIST',
    title: 'NIST (National Institute of Standards and Technology)',
    tr: 'ABD Ulusal Standartlar ve Teknoloji Enstitüsü',
    tag: 'STANDART KURULUŞU',
    desc:
        'ABD’nin ölçüm ve teknoloji standartlarını belirleyen devlet kurumu. AES ve ML-KEM gibi şifreleme standartları, siber güvenlik çerçeveleri ve güvenlik açığı veritabanı NVD bu kurumun çatısı altında yayımlanır; standartları dünya genelinde benimsenir.',
    example: 'Kuantum sonrası şifrelemeye geçen bir şirket, NIST’in standartlaştırdığı algoritmaları seçer.',
  ),
  GlossaryEntry(
    'ML-KEM',
    title: 'ML-KEM (Module-Lattice-Based Key-Encapsulation Mechanism)',
    tr: 'Modül kafes tabanlı anahtar kapsülleme',
    tag: 'KUANTUM SONRASI KRİPTOGRAFİ',
    desc:
        'NIST’in 2024’te FIPS 203 adıyla standartlaştırdığı, kuantum bilgisayarlara dayanıklı anahtar paylaşım yöntemi (eski adıyla CRYSTALS-Kyber). İki tarafın, saldırgan kuantum bilgisayara sahip olsa bile çözemeyeceği ortak bir gizli anahtar üretmesini sağlar.',
    example:
        'Tarayıcılar bağlantı anahtarını klasik yöntemle birlikte ML-KEM ile de üreterek trafiği “şimdi topla, sonra çöz” saldırılarına karşı korur.',
  ),
  GlossaryEntry(
    'ML-DSA',
    title: 'ML-DSA (Module-Lattice-Based Digital Signature Algorithm)',
    tr: 'Modül kafes tabanlı dijital imza',
    tag: 'KUANTUM SONRASI KRİPTOGRAFİ',
    desc:
        'NIST’in 2024’te FIPS 204 adıyla standartlaştırdığı, kuantum bilgisayarlara dayanıklı dijital imza algoritması (eski adıyla CRYSTALS-Dilithium). Bir yazılımın, belgenin ya da sertifikanın gerçekten iddia edilen kaynaktan geldiğini ve değiştirilmediğini kanıtlar.',
    example:
        'ML-DSA ile imzalanan bir yazılım güncellemesinin imzası, ileride kuantum bilgisayarlarla da taklit edilemez.',
  ),
  GlossaryEntry(
    'SLH-DSA',
    title: 'SLH-DSA (Stateless Hash-Based Digital Signature Algorithm)',
    tr: 'Durumsuz özet tabanlı dijital imza',
    tag: 'KUANTUM SONRASI KRİPTOGRAFİ',
    desc:
        'NIST’in FIPS 205 adıyla standartlaştırdığı, güvenliği yalnızca özet (hash) fonksiyonlarına dayanan kuantum sonrası imza algoritması (eski adıyla SPHINCS+). İmzaları büyük ve yavaştır ama çok sağlam varsayımlara dayandığı için güvenli bir yedek seçenek sayılır.',
  ),
  GlossaryEntry(
    'FN-DSA',
    title: 'FN-DSA (Falcon tabanlı dijital imza)',
    tr: 'NTRU kafes tabanlı dijital imza',
    tag: 'KUANTUM SONRASI KRİPTOGRAFİ',
    desc:
        'Falcon algoritmasına dayanan ve NIST’in standartlaştırma sürecindeki kuantum sonrası imza algoritması. ML-DSA’ya göre çok daha kısa imzalar ürettiği için bant genişliğinin kısıtlı olduğu yerlere uygundur.',
  ),
  GlossaryEntry(
    'HAWK',
    title: 'HAWK (kuantum sonrası imza algoritması)',
    tag: 'KUANTUM SONRASI KRİPTOGRAFİ',
    desc:
        'Kafes (lattice) matematiğine dayanan, kısa imzalar üreten ve hızlı doğrulanan bir kuantum sonrası dijital imza algoritması. NIST’in, mevcut standartlara alternatif ek imza algoritmaları arayışında değerlendirilen adaylardandır.',
    example:
        'Kısa imzası sayesinde akıllı kart ve IoT cihazı gibi bellek ve bant genişliği kısıtlı ortamlarda avantaj sağlar.',
  ),
  GlossaryEntry(
    'PQC',
    title: 'PQC (Post-Quantum Cryptography)',
    tr: 'Kuantum sonrası kriptografi',
    tag: 'KRİPTOGRAFİ',
    desc:
        'Gelecekteki güçlü kuantum bilgisayarların kıramayacağı düşünülen şifreleme ve imza algoritmalarının genel adı. Bugünkü RSA ve eliptik eğri yöntemleri kuantum bilgisayarlar karşısında zayıf kalacağı için kurumlar bu algoritmalara geçiş planlıyor.',
  ),
  GlossaryEntry(
    'hash',
    title: 'Hash (özet fonksiyonu)',
    tr: 'Özet (karma) fonksiyonu',
    tag: 'KRİPTOGRAFİ',
    desc:
        'Herhangi bir veriden sabit uzunlukta ve geri çevrilemeyen bir “parmak izi” üreten fonksiyon (ör. SHA-256). Veride tek bir harf değişse özet tamamen değişir; parolaları saklamada ve dosya bütünlüğünü doğrulamada kullanılır.',
    forms: ['Hash'],
  ),
  GlossaryEntry(
    'SHA-256',
    title: 'SHA-256',
    tag: 'KRİPTOGRAFİ',
    desc:
        'SHA-2 ailesinden, 256 bit uzunluğunda özet üreten yaygın özet (hash) fonksiyonu; dijital imzalarda, sertifikalarda ve Bitcoin’de kullanılır.',
  ),
  GlossaryEntry(
    'PKI',
    title: 'PKI (Public Key Infrastructure)',
    tr: 'Açık anahtar altyapısı',
    tag: 'KRİPTOGRAFİ',
    desc:
        'Dijital sertifikaların üretilmesi, dağıtılması ve iptal edilmesi için kullanılan kurumlar, kurallar ve teknolojilerin bütünü; internetteki “güven zinciri” buna dayanır.',
  ),
  GlossaryEntry(
    'MFA',
    title: 'MFA (Multi-Factor Authentication)',
    tr: 'Çok faktörlü kimlik doğrulama',
    tag: 'KİMLİK DOĞRULAMA',
    desc:
        'Girişte paroladan başka en az bir kanıt daha istenmesi: telefona gelen kod, doğrulama uygulaması, parmak izi ya da donanım anahtarı gibi. Parola çalınsa bile hesabın ele geçirilmesini büyük ölçüde zorlaştırır.',
  ),
  GlossaryEntry(
    '2FA',
    title: '2FA (Two-Factor Authentication)',
    tr: 'İki faktörlü kimlik doğrulama',
    tag: 'KİMLİK DOĞRULAMA',
    desc: 'Girişte parolaya ek olarak ikinci bir kanıt (SMS kodu, doğrulama uygulaması, donanım anahtarı) istenmesi.',
  ),
  GlossaryEntry(
    'SSO',
    title: 'SSO (Single Sign-On)',
    tr: 'Tek oturum açma',
    tag: 'KİMLİK DOĞRULAMA',
    desc: 'Tek bir hesapla birden çok uygulamaya ayrı ayrı parola girmeden giriş yapılmasını sağlayan yöntem.',
  ),
  GlossaryEntry(
    'OAuth',
    title: 'OAuth',
    tr: 'Açık yetkilendirme standardı',
    tag: 'KİMLİK DOĞRULAMA',
    desc:
        'Bir uygulamaya, parolanızı vermeden başka bir hizmetteki verilerinize sınırlı erişim izni vermenizi sağlayan yetkilendirme standardı. “Google ile giriş yap” düğmelerinin arkasında genellikle OAuth vardır.',
  ),
  GlossaryEntry(
    'JWT',
    title: 'JWT (JSON Web Token)',
    tr: 'JSON web jetonu',
    tag: 'KİMLİK DOĞRULAMA',
    desc:
        'Kullanıcının kim olduğunu ve yetkilerini taşıyan, imzalı ve kısa bir veri parçası; web uygulamalarında oturum bilgisini taşımak için yaygın kullanılır.',
  ),
  GlossaryEntry(
    'passkey',
    title: 'Passkey',
    tr: 'Geçiş anahtarı',
    tag: 'KİMLİK DOĞRULAMA',
    desc:
        'Parola yerine cihazınızda saklanan kriptografik bir anahtarla, parmak izi ya da yüz tanımayla giriş yapmayı sağlayan yöntem. Sahte sitelere karşı oltalamaya çok dayanıklıdır.',
    forms: ['passkeys', 'Passkey', 'Passkeys'],
  ),
  GlossaryEntry(
    'Zero Trust',
    title: 'Zero Trust',
    tr: 'Sıfır güven',
    tag: 'SAVUNMA',
    desc:
        '“Ağın içinden gelse bile hiçbir isteğe varsayılan olarak güvenme” ilkesine dayanan güvenlik yaklaşımı; her erişim kimlik, cihaz ve bağlam açısından ayrıca doğrulanır.',
    forms: ['zero trust'],
  ),

  // Güvenlik açıkları, saldırılar ve savunma
  GlossaryEntry(
    'CVE',
    title: 'CVE (Common Vulnerabilities and Exposures)',
    tr: 'Ortak güvenlik açıkları kataloğu',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'Kamuya açıklanan her güvenlik açığına verilen benzersiz kimlik numarası (ör. CVE-2026-12345). Böylece aynı açık; üreticiler, güvenlik firmaları ve kullanıcılar arasında tek bir adla takip edilir.',
  ),
  GlossaryEntry(
    'CVSS',
    title: 'CVSS (Common Vulnerability Scoring System)',
    tr: 'Ortak güvenlik açığı puanlama sistemi',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'Bir güvenlik açığının ciddiyetini 0 ile 10 arasında puanlayan standart: 9-10 kritik, 7-8,9 yüksek, 4-6,9 orta, 0,1-3,9 düşük. Puan; açığın uzaktan sömürülüp sömürülemeyeceği, yetki gerektirip gerektirmediği ve verdiği zarar gibi ölçütlerden hesaplanır.',
    example:
        'Bir şirket önce CVSS puanı yüksek açıkları yamalar; ama kendi sistemini doğrudan etkileyen 7 puanlık bir açık da öncelikli olabilir.',
  ),
  GlossaryEntry(
    'CWE',
    title: 'CWE (Common Weakness Enumeration)',
    tr: 'Ortak zayıflık sınıflandırması',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'Yazılım ve donanımdaki güvenlik zayıflığı türlerinin numaralı kataloğu (ör. CWE-79: siteler arası betik çalıştırma).',
  ),
  GlossaryEntry(
    'NVD',
    title: 'NVD (National Vulnerability Database)',
    tr: 'ABD Ulusal Güvenlik Açığı Veritabanı',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'NIST’in yönettiği, CVE kayıtlarını CVSS puanı ve etkilenen ürün bilgileriyle zenginleştirerek yayımlayan veritabanı.',
  ),
  GlossaryEntry(
    'KEV',
    title: 'KEV (Known Exploited Vulnerabilities)',
    tr: 'Aktif olarak sömürülen açıklar kataloğu',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'ABD siber güvenlik ajansı CISA’nın, saldırılarda gerçekten kullanıldığını doğruladığı açıkları topladığı katalog. Listeye giren açıkların öncelikle kapatılması gerekir.',
  ),
  GlossaryEntry(
    'CISA',
    title: 'CISA (Cybersecurity and Infrastructure Security Agency)',
    tr: 'ABD Siber Güvenlik ve Altyapı Güvenliği Ajansı',
    tag: 'KURUM',
    desc:
        'ABD’nin siber güvenlikten ve kritik altyapıların korunmasından sorumlu federal ajansı. Güvenlik uyarıları ve aktif olarak sömürülen açıklar kataloğu (KEV) yayımlar.',
  ),
  GlossaryEntry(
    'OWASP',
    title: 'OWASP (Open Worldwide Application Security Project)',
    tag: 'KURULUŞ',
    desc:
        'Web ve yazılım güvenliği üzerine ücretsiz rehberler ve araçlar hazırlayan kar amacı gütmeyen topluluk. En bilinen çalışması, web uygulamalarındaki en kritik on riski sıralayan OWASP Top 10’dur.',
  ),
  GlossaryEntry(
    'RCE',
    title: 'RCE (Remote Code Execution)',
    tr: 'Uzaktan kod yürütme',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'Saldırganın internet üzerinden, hedef sistemde kendi seçtiği kodu çalıştırabilmesine izin veren açık türü. Sistemin tamamen ele geçirilmesine yol açabildiği için en tehlikeli açıklardandır.',
  ),
  GlossaryEntry(
    'zero-day',
    title: 'Zero-day',
    tr: 'Sıfır gün açığı',
    tag: 'GÜVENLİK AÇIĞI',
    desc:
        'Üreticinin henüz bilmediği ya da yamasını yayımlamadığı güvenlik açığı. Savunmacıların hazırlanmak için “sıfır günü” olduğu için bu adı alır; saldırganlar için çok değerlidir.',
    forms: ['Zero-day', '0-day'],
  ),
  GlossaryEntry(
    'exploit',
    title: 'Exploit',
    tr: 'İstismar kodu',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Bir güvenlik açığını kullanarak sistemde yetkisiz bir işlem yaptırmak için yazılan kod ya da yöntem. Bir açık için çalışan exploit yayımlanması saldırı riskini hızla artırır.',
    forms: ['Exploit'],
  ),
  GlossaryEntry(
    'PoC',
    title: 'PoC (Proof of Concept)',
    tr: 'Kavram kanıtı',
    tag: 'GÜVENLİK',
    desc: 'Bir açığın gerçekten sömürülebildiğini ya da bir fikrin çalıştığını gösteren basit örnek kod.',
  ),
  GlossaryEntry(
    'phishing',
    title: 'Phishing',
    tr: 'Oltalama',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Saldırganın kendini güvenilir bir kurum ya da kişi gibi göstererek sahte e-posta, mesaj veya sitelerle parola ve kart bilgisi gibi verileri çalmaya çalışması.',
    forms: ['Phishing'],
  ),
  GlossaryEntry(
    'ransomware',
    title: 'Ransomware',
    tr: 'Fidye yazılımı',
    tag: 'ZARARLI YAZILIM',
    desc:
        'Bilgisayar ve sunuculardaki dosyaları şifreleyip açmak için fidye isteyen zararlı yazılım. Saldırganlar artık verileri ayrıca çalıp “ödemezseniz yayımlarız” diye de tehdit ediyor.',
    forms: ['Ransomware'],
  ),
  GlossaryEntry(
    'malware',
    title: 'Malware',
    tr: 'Zararlı yazılım',
    tag: 'ZARARLI YAZILIM',
    desc:
        'Cihaza zarar vermek, veri çalmak ya da cihazı ele geçirmek için yazılmış her türlü yazılımın genel adı: virüs, solucan, truva atı, casus yazılım ve fidye yazılımı bunlardandır.',
    forms: ['Malware'],
  ),
  GlossaryEntry(
    'infostealer',
    title: 'Infostealer',
    tr: 'Bilgi çalan zararlı yazılım',
    tag: 'ZARARLI YAZILIM',
    desc:
        'Tarayıcıdaki kayıtlı parolaları, oturum çerezlerini ve kripto cüzdanlarını toplayıp saldırgana gönderen zararlı yazılım.',
    forms: ['Infostealer'],
  ),
  GlossaryEntry(
    'backdoor',
    title: 'Backdoor',
    tr: 'Arka kapı',
    tag: 'ZARARLI YAZILIM',
    desc: 'Normal kimlik doğrulamayı atlayarak sisteme gizlice erişim sağlayan kod ya da yöntem.',
    forms: ['Backdoor'],
  ),
  GlossaryEntry(
    'botnet',
    title: 'Botnet',
    tr: 'Bot ağı',
    tag: 'ZARARLI YAZILIM',
    desc:
        'Zararlı yazılımla ele geçirilip tek merkezden yönetilen bilgisayar, modem ve IoT cihazlarından oluşan ağ; DDoS saldırıları ve spam için kullanılır.',
    forms: ['Botnet'],
  ),
  GlossaryEntry(
    'APT',
    title: 'APT (Advanced Persistent Threat)',
    tr: 'Gelişmiş kalıcı tehdit',
    tag: 'SALDIRI',
    desc:
        'Genellikle devlet destekli, iyi finanse edilen ve hedef sistemde uzun süre fark edilmeden kalmayı amaçlayan saldırgan grupları ve kampanyaları; “APT28” gibi numaralarla adlandırılırlar.',
  ),
  GlossaryEntry(
    'DDoS',
    title: 'DDoS (Distributed Denial of Service)',
    tr: 'Dağıtık hizmet engelleme saldırısı',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Binlerce ele geçirilmiş cihazdan aynı anda istek göndererek bir siteyi ya da servisi aşırı yükle erişilemez hale getirme saldırısı.',
  ),
  GlossaryEntry(
    'XSS',
    title: 'XSS (Cross-Site Scripting)',
    tr: 'Siteler arası betik çalıştırma',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Saldırganın bir web sayfasına kendi betiğini yerleştirip sayfayı ziyaret edenlerin tarayıcısında çalıştırmasına dayanan açık türü; oturum çalmada ve sahte içerik göstermede kullanılır.',
  ),
  GlossaryEntry(
    'SQL injection',
    title: 'SQL injection',
    tr: 'SQL enjeksiyonu',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Uygulamanın kullanıcıdan aldığı veriyi denetlemeden veritabanı sorgusuna eklemesinden yararlanıp saldırganın kendi SQL komutlarını çalıştırması; verilerin çalınmasına ya da silinmesine yol açabilir.',
  ),
  GlossaryEntry(
    'CSRF',
    title: 'CSRF (Cross-Site Request Forgery)',
    tr: 'Siteler arası istek sahteciliği',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Oturumu açık bir kullanıcının tarayıcısına, haberi olmadan başka bir siteye istek gönderttiren saldırı (ör. kullanıcı adına parola değiştirmek).',
  ),
  GlossaryEntry(
    'SSRF',
    title: 'SSRF (Server-Side Request Forgery)',
    tr: 'Sunucu taraflı istek sahteciliği',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Saldırganın sunucuyu kendi adına iç ağdaki ya da dışarıdaki başka adreslere istek göndermeye zorlaması; iç sistemlere ve bulut anahtarlarına ulaşmak için kullanılır.',
  ),
  GlossaryEntry(
    'typosquatting',
    title: 'Typosquatting',
    tr: 'Yazım hatası tuzağı',
    tag: 'SALDIRI TEKNİĞİ',
    desc:
        'Popüler bir paketin ya da sitenin adına çok benzeyen adlarla zararlı paket veya site yayımlayıp yanlış yazan kullanıcıları tuzağa düşürme yöntemi.',
    forms: ['Typosquatting'],
  ),
  GlossaryEntry(
    'firewall',
    title: 'Firewall',
    tr: 'Güvenlik duvarı',
    tag: 'AĞ GÜVENLİĞİ',
    desc: 'Ağ trafiğini önceden belirlenen kurallara göre inceleyip izin veren ya da engelleyen yazılım veya cihaz.',
    forms: ['Firewall'],
  ),
  GlossaryEntry(
    'hardening',
    title: 'Hardening',
    tr: 'Sıkılaştırma',
    tag: 'SİSTEM GÜVENLİĞİ',
    desc:
        'Bir sistemin saldırı yüzeyini küçültmek için gereksiz servisleri kapatma, varsayılan parolaları değiştirme, izinleri kısıtlama ve güvenli ayarları açma işlemlerinin bütünü. Sektörde çoğunlukla İngilizce adıyla anılır.',
    example:
        'Yeni kurulan bir sunucuda kullanılmayan portların kapatılması ve yönetici girişinin yalnızca anahtarla yapılması bir hardening adımıdır.',
    forms: ['Hardening'],
  ),
  GlossaryEntry(
    'sandbox',
    title: 'Sandbox',
    tr: 'Korumalı alan',
    tag: 'SİSTEM GÜVENLİĞİ',
    desc:
        'Bir programı sistemin geri kalanından yalıtılmış, kısıtlı bir ortamda çalıştırma yöntemi; program zararlı olsa bile korumalı alanın dışına çıkamaz.',
    forms: ['Sandbox'],
  ),
  GlossaryEntry(
    'SIEM',
    title: 'SIEM (Security Information and Event Management)',
    tr: 'Güvenlik bilgi ve olay yönetimi',
    tag: 'SAVUNMA',
    desc:
        'Sunucu, ağ cihazı ve uygulamalardan gelen güvenlik kayıtlarını tek yerde toplayıp şüpheli olayları tespit eden ve alarm üreten sistem.',
  ),
  GlossaryEntry(
    'EDR',
    title: 'EDR (Endpoint Detection and Response)',
    tr: 'Uç nokta tespit ve müdahale',
    tag: 'SAVUNMA',
    desc:
        'Bilgisayar ve sunuculardaki şüpheli davranışları sürekli izleyen, saldırıyı tespit edip cihazı ağdan ayırmak gibi müdahaleler yapabilen güvenlik yazılımı.',
  ),
  GlossaryEntry(
    'XDR',
    title: 'XDR (Extended Detection and Response)',
    tr: 'Genişletilmiş tespit ve müdahale',
    tag: 'SAVUNMA',
    desc:
        'EDR’nin kapsamını e-posta, ağ, bulut ve kimlik sistemlerine genişletip bu kaynaklardaki sinyalleri birlikte değerlendiren güvenlik yaklaşımı.',
  ),
  GlossaryEntry(
    'SOC',
    title: 'SOC (Security Operations Center)',
    tr: 'Güvenlik operasyon merkezi',
    tag: 'SAVUNMA',
    desc: 'Bir kurumun sistemlerini 7/24 izleyip güvenlik olaylarını tespit eden ve müdahale eden ekip ve merkez.',
  ),
  GlossaryEntry(
    'SCADA',
    title: 'SCADA (Supervisory Control and Data Acquisition)',
    tr: 'Denetleyici kontrol ve veri toplama',
    tag: 'ENDÜSTRİYEL SİSTEMLER',
    desc:
        'Fabrika, enerji santrali ve su şebekesi gibi tesislerdeki makineleri uzaktan izleyip kontrol eden sistemler.',
  ),
  GlossaryEntry(
    'ICS',
    title: 'ICS (Industrial Control Systems)',
    tr: 'Endüstriyel kontrol sistemleri',
    tag: 'ENDÜSTRİYEL SİSTEMLER',
    desc:
        'Üretim hatlarını, enerji ve su altyapılarını yöneten donanım ve yazılımların genel adı; SCADA ve PLC’ler bu sistemlerin parçasıdır.',
  ),
  GlossaryEntry(
    'PLC',
    title: 'PLC (Programmable Logic Controller)',
    tr: 'Programlanabilir mantık denetleyicisi',
    tag: 'ENDÜSTRİYEL SİSTEMLER',
    desc: 'Fabrikalarda makineleri ve üretim hatlarını yöneten, zorlu koşullara dayanıklı endüstriyel bilgisayar.',
  ),
  GlossaryEntry(
    'OT',
    title: 'OT (Operational Technology)',
    tr: 'Operasyonel teknoloji',
    tag: 'ENDÜSTRİYEL SİSTEMLER',
    desc:
        'Fiziksel süreçleri (üretim, enerji dağıtımı, trafik) izleyip kontrol eden donanım ve yazılımlar; bilgi teknolojilerinden (IT) farklı olarak bir aksaklık doğrudan fiziksel dünyayı etkiler.',
  ),

  // Yazılım, web ve bulut
  GlossaryEntry(
    'API',
    title: 'API (Application Programming Interface)',
    tr: 'Uygulama programlama arayüzü',
    tag: 'YAZILIM',
    desc:
        'Yazılımların birbiriyle konuşmasını sağlayan kurallar ve uç noktalar bütünü. Bir uygulama, başka bir hizmetin verisini ya da özelliğini onun API’si üzerinden ister.',
    example: 'Bir hava durumu uygulaması verileri bir meteoroloji servisinin API’sinden çeker.',
  ),
  GlossaryEntry(
    'SDK',
    title: 'SDK (Software Development Kit)',
    tr: 'Yazılım geliştirme kiti',
    tag: 'YAZILIM',
    desc:
        'Belirli bir platform ya da hizmet için uygulama geliştirmeyi kolaylaştıran kütüphaneler, araçlar ve belgeler paketi (ör. Android SDK).',
  ),
  GlossaryEntry(
    'IDE',
    title: 'IDE (Integrated Development Environment)',
    tr: 'Tümleşik geliştirme ortamı',
    tag: 'GELİŞTİRİCİ ARAÇLARI',
    desc:
        'Kod yazma, derleme, hata ayıklama ve test etme araçlarını tek uygulamada toplayan program (ör. VS Code, IntelliJ IDEA, Android Studio).',
  ),
  GlossaryEntry(
    'CLI',
    title: 'CLI (Command-Line Interface)',
    tr: 'Komut satırı arayüzü',
    tag: 'GELİŞTİRİCİ ARAÇLARI',
    desc: 'Bir programın düğmeler yerine terminale yazılan komutlarla kullanıldığı arayüz.',
  ),
  GlossaryEntry(
    'HTTP',
    title: 'HTTP (Hypertext Transfer Protocol)',
    tr: 'Köprü metni aktarım protokolü',
    tag: 'AĞ PROTOKOLÜ',
    desc:
        'Tarayıcıların ve uygulamaların web sunucularıyla veri alışverişi yaptığı temel protokol; şifreli sürümü HTTPS’tir.',
  ),
  GlossaryEntry(
    'HTTPS',
    title: 'HTTPS (HTTP Secure)',
    tr: 'Güvenli HTTP',
    tag: 'AĞ PROTOKOLÜ',
    desc: 'TLS ile şifrelenmiş HTTP; aradakilerin trafiği okumasını ve değiştirmesini engeller.',
  ),
  GlossaryEntry(
    'SSH',
    title: 'SSH (Secure Shell)',
    tr: 'Güvenli kabuk',
    tag: 'AĞ PROTOKOLÜ',
    desc: 'Uzaktaki bir sunucuya şifreli bağlantıyla komut satırından erişmeyi sağlayan protokol.',
  ),
  GlossaryEntry(
    'DNS',
    title: 'DNS (Domain Name System)',
    tr: 'Alan adı sistemi',
    tag: 'AĞ',
    desc:
        '“ornek.com” gibi alan adlarını, bilgisayarların kullandığı IP adreslerine çeviren internetin “telefon rehberi”.',
  ),
  GlossaryEntry(
    'CDN',
    title: 'CDN (Content Delivery Network)',
    tr: 'İçerik dağıtım ağı',
    tag: 'AĞ',
    desc:
        'İçeriği dünyanın dört bir yanındaki sunuculara kopyalayıp kullanıcıya en yakın sunucudan sunarak siteleri hızlandıran ağ (ör. Cloudflare).',
  ),
  GlossaryEntry(
    'REST',
    title: 'REST (Representational State Transfer)',
    tag: 'YAZILIM MİMARİSİ',
    desc:
        'Web API’lerini HTTP yöntemleri (GET, POST gibi) ve adresler üzerinden kaynaklara erişecek şekilde tasarlama yaklaşımı; bugünkü web API’lerinin çoğu REST tarzındadır.',
  ),
  GlossaryEntry(
    'GraphQL',
    title: 'GraphQL',
    tag: 'YAZILIM MİMARİSİ',
    desc:
        'İstemcinin tek bir istekle tam olarak ihtiyaç duyduğu veriyi tanımlayıp alabildiği, Meta’nın geliştirdiği sorgu dili ve API yaklaşımı.',
  ),
  GlossaryEntry(
    'JSON',
    title: 'JSON (JavaScript Object Notation)',
    tag: 'VERİ BİÇİMİ',
    desc:
        'Verileri insanların da okuyabileceği anahtar-değer çiftleriyle tutan hafif metin biçimi; uygulamalar ve API’ler arasında veri taşımanın en yaygın yolu.',
  ),
  GlossaryEntry(
    'HTML',
    title: 'HTML (HyperText Markup Language)',
    tr: 'Köprü metni işaretleme dili',
    tag: 'WEB',
    desc: 'Web sayfalarının yapısını (başlıklar, paragraflar, bağlantılar, görseller) tanımlayan işaretleme dili.',
  ),
  GlossaryEntry(
    'CSS',
    title: 'CSS (Cascading Style Sheets)',
    tr: 'Basamaklı stil sayfaları',
    tag: 'WEB',
    desc: 'Web sayfalarının renk, yazı tipi, yerleşim ve animasyon gibi görünüşünü tanımlayan dil.',
  ),
  GlossaryEntry(
    'WebAssembly',
    title: 'WebAssembly (Wasm)',
    tag: 'WEB',
    desc:
        'C, C++ ve Rust gibi dillerde yazılmış kodun tarayıcıda neredeyse yerel hızda çalışmasını sağlayan düşük seviyeli kod biçimi.',
  ),
  GlossaryEntry(
    'CI/CD',
    title: 'CI/CD (Continuous Integration / Continuous Delivery)',
    tr: 'Sürekli entegrasyon / sürekli teslimat',
    tag: 'DEVOPS',
    desc:
        'Kodda yapılan her değişikliğin otomatik olarak derlenip test edilmesi (CI) ve sorunsuzsa otomatik olarak kullanıma alınması (CD) yaklaşımı.',
  ),
  GlossaryEntry(
    'DevOps',
    title: 'DevOps',
    tag: 'DEVOPS',
    desc:
        'Yazılım geliştirme ile sistem işletimini aynı ekip ve süreçlerde birleştirerek yazılımı daha sık ve güvenilir yayımlamayı amaçlayan kültür ve uygulamalar.',
  ),
  GlossaryEntry(
    'Kubernetes',
    title: 'Kubernetes (K8s)',
    tag: 'KONTEYNER',
    desc:
        'Konteynerleri çok sayıda sunucuya dağıtan, ölçekleyen ve çöktüklerinde yeniden başlatan açık kaynak orkestrasyon platformu.',
  ),
  GlossaryEntry(
    'Docker',
    title: 'Docker',
    tag: 'KONTEYNER',
    desc:
        'Bir uygulamayı bütün bağımlılıklarıyla birlikte “konteyner” adı verilen taşınabilir bir pakete koyup her ortamda aynı şekilde çalıştırmayı sağlayan araç.',
  ),
  GlossaryEntry(
    'serverless',
    title: 'Serverless',
    tr: 'Sunucusuz',
    tag: 'BULUT',
    desc:
        'Geliştiricinin sunucu yönetmediği, kodun yalnızca çağrıldığında çalıştırılıp kullanım kadar ücretlendirildiği bulut modeli (ör. AWS Lambda).',
    forms: ['Serverless'],
  ),
  GlossaryEntry(
    'SaaS',
    title: 'SaaS (Software as a Service)',
    tr: 'Hizmet olarak yazılım',
    tag: 'BULUT',
    desc: 'Yazılımın kurulum gerektirmeden internet üzerinden abonelikle kullanıldığı model (ör. Gmail, Slack).',
  ),
  GlossaryEntry(
    'PaaS',
    title: 'PaaS (Platform as a Service)',
    tr: 'Hizmet olarak platform',
    tag: 'BULUT',
    desc: 'Geliştiricilerin altyapıyla uğraşmadan uygulamalarını çalıştırabildiği hazır platform (ör. Heroku, Vercel).',
  ),
  GlossaryEntry(
    'IaaS',
    title: 'IaaS (Infrastructure as a Service)',
    tr: 'Hizmet olarak altyapı',
    tag: 'BULUT',
    desc: 'Sanal sunucu, depolama ve ağ gibi temel altyapının internet üzerinden kiralandığı model (ör. AWS EC2).',
  ),
  GlossaryEntry(
    'SLA',
    title: 'SLA (Service Level Agreement)',
    tr: 'Hizmet düzeyi sözleşmesi',
    tag: 'BULUT',
    desc:
        'Hizmet sağlayıcının erişilebilirlik (ör. %99,9) ve destek gibi konularda verdiği, ihlalinde tazminat öngören taahhüt.',
  ),
  GlossaryEntry(
    'VM',
    title: 'VM (Virtual Machine)',
    tr: 'Sanal makine',
    tag: 'BULUT',
    desc:
        'Fiziksel bir bilgisayarın üzerinde yazılımla oluşturulmuş ve kendi işletim sistemini çalıştıran sanal bilgisayar.',
  ),
  GlossaryEntry(
    'eBPF',
    title: 'eBPF',
    tag: 'İŞLETİM SİSTEMİ',
    desc:
        'Linux çekirdeğinin içinde, çekirdeği değiştirmeden küçük ve güvenli programlar çalıştırmayı sağlayan teknoloji; ağ, izleme ve güvenlik araçlarında yaygın kullanılır.',
  ),

  // Yapay zeka ve veri
  GlossaryEntry(
    'LLM',
    title: 'LLM (Large Language Model)',
    tr: 'Büyük dil modeli',
    tag: 'YAPAY ZEKA',
    desc:
        'Çok büyük metin verileriyle eğitilip insan dilini anlayan ve üreten yapay zeka modeli (ör. GPT, Claude, Gemini).',
  ),
  GlossaryEntry(
    'GPT',
    title: 'GPT (Generative Pre-trained Transformer)',
    tr: 'Üretken ön eğitimli dönüştürücü',
    tag: 'YAPAY ZEKA',
    desc:
        'Büyük metin verileriyle önceden eğitilen ve transformer mimarisine dayanan üretken dil modelleri; OpenAI’ın model ailesinin adı da buradan gelir.',
  ),
  GlossaryEntry(
    'RAG',
    title: 'RAG (Retrieval-Augmented Generation)',
    tr: 'Erişimle zenginleştirilmiş üretim',
    tag: 'YAPAY ZEKA',
    desc:
        'Dil modelinin yanıt vermeden önce bir belge ya da veritabanından ilgili bilgileri bulup bunlara dayanarak yanıt üretmesi; modelin güncel ve kuruma özel bilgiyle daha doğru cevap vermesini sağlar.',
  ),
  GlossaryEntry(
    'MCP',
    title: 'MCP (Model Context Protocol)',
    tr: 'Model bağlam protokolü',
    tag: 'YAPAY ZEKA',
    desc:
        'Yapay zeka asistanlarının dosyalar, veritabanları ve uygulamalar gibi dış araçlara standart bir yolla bağlanmasını sağlayan açık protokol.',
  ),
  GlossaryEntry(
    'AGI',
    title: 'AGI (Artificial General Intelligence)',
    tr: 'Yapay genel zeka',
    tag: 'YAPAY ZEKA',
    desc:
        'İnsanların yapabildiği çok çeşitli bilişsel görevlerin çoğunu insan düzeyinde yapabilecek varsayımsal yapay zeka.',
  ),
  GlossaryEntry(
    'ML',
    title: 'ML (Machine Learning)',
    tr: 'Makine öğrenmesi',
    tag: 'YAPAY ZEKA',
    desc:
        'Bilgisayarların açıkça programlanmadan, verilerden örüntü öğrenerek tahmin ve karar üretmesini sağlayan yapay zeka dalı.',
  ),
  GlossaryEntry(
    'MLOps',
    title: 'MLOps',
    tag: 'YAPAY ZEKA',
    desc:
        'Makine öğrenmesi modellerinin geliştirilmesini, dağıtımını ve canlıdaki takibini DevOps ilkeleriyle otomatikleştiren uygulamalar.',
  ),
  GlossaryEntry(
    'fine-tuning',
    title: 'Fine-tuning',
    tr: 'İnce ayar',
    tag: 'YAPAY ZEKA',
    desc:
        'Önceden eğitilmiş bir modeli belirli bir görev ya da alan için daha küçük ve özel bir veri setiyle yeniden eğitme.',
    forms: ['Fine-tuning'],
  ),
  GlossaryEntry(
    'inference',
    title: 'Inference',
    tr: 'Çıkarım',
    tag: 'YAPAY ZEKA',
    desc:
        'Eğitilmiş bir modelin yeni bir girdi için tahmin ya da yanıt üretmesi; modele her soru sorulduğunda yapılan işlem.',
    forms: ['Inference'],
  ),
  GlossaryEntry(
    'benchmark',
    title: 'Benchmark',
    tr: 'Kıyaslama testi',
    tag: 'ÖLÇÜM',
    desc:
        'Modellerin, donanımların ya da yazılımların performansını aynı koşullarda ölçüp karşılaştırmak için kullanılan standart test.',
    forms: ['Benchmark'],
  ),
  GlossaryEntry(
    'prompt',
    title: 'Prompt',
    tr: 'İstem',
    tag: 'YAPAY ZEKA',
    desc: 'Bir yapay zeka modeline verilen talimat, soru ya da girdi metni.',
    forms: ['Prompt'],
  ),
  GlossaryEntry(
    'ETL',
    title: 'ETL (Extract, Transform, Load)',
    tr: 'Çıkar, dönüştür, yükle',
    tag: 'VERİ MÜHENDİSLİĞİ',
    desc:
        'Veriyi kaynaklardan çekip (extract) temizleyen ve dönüştüren (transform), ardından veri ambarına yükleyen (load) süreç.',
  ),
  GlossaryEntry(
    'SQL',
    title: 'SQL (Structured Query Language)',
    tr: 'Yapılandırılmış sorgu dili',
    tag: 'VERİ TABANI',
    desc: 'İlişkisel veritabanlarında veriyi sorgulamak, eklemek ve güncellemek için kullanılan standart dil.',
  ),
  GlossaryEntry(
    'NoSQL',
    title: 'NoSQL',
    tag: 'VERİ TABANI',
    desc:
        'Veriyi tablo yerine belge, anahtar-değer ya da graf gibi biçimlerde saklayan veritabanlarının genel adı (ör. MongoDB, Redis).',
  ),
  GlossaryEntry(
    'BI',
    title: 'BI (Business Intelligence)',
    tr: 'İş zekası',
    tag: 'ANALİTİK',
    desc:
        'Şirket verilerini raporlar ve panolarla analiz ederek karar almayı destekleyen yöntem ve araçlar (ör. Power BI, Tableau).',
  ),
  GlossaryEntry(
    'lakehouse',
    title: 'Lakehouse',
    tr: 'Veri gölü ve ambarı birleşimi',
    tag: 'VERİ MİMARİSİ',
    desc:
        'Veri gölünün düşük maliyetli esnek depolamasını, veri ambarının yönetim ve sorgu yetenekleriyle birleştiren veri mimarisi.',
    forms: ['Lakehouse'],
  ),

  // Donanım ve gömülü sistemler
  GlossaryEntry(
    'CPU',
    title: 'CPU (Central Processing Unit)',
    tr: 'Merkezi işlem birimi',
    tag: 'DONANIM',
    desc: 'Bilgisayarın talimatları yürüten ana işlemcisi; programların çoğu adım adım CPU üzerinde çalışır.',
  ),
  GlossaryEntry(
    'GPU',
    title: 'GPU (Graphics Processing Unit)',
    tr: 'Grafik işlem birimi',
    tag: 'DONANIM',
    desc:
        'Binlerce küçük çekirdekle aynı anda çok sayıda hesap yapan işlemci. Ekran kartının ana çipidir; görüntü oluşturmanın yanında yapay zeka modellerini eğitmek ve çalıştırmak için de kullanılır.',
  ),
  GlossaryEntry(
    'NPU',
    title: 'NPU (Neural Processing Unit)',
    tr: 'Sinir ağı işlem birimi',
    tag: 'DONANIM',
    desc:
        'Yapay zeka işlemlerini düşük enerjiyle hızlandırmak için tasarlanmış işlemci; yeni telefon ve dizüstü bilgisayarlarda bulunur.',
  ),
  GlossaryEntry(
    'TPU',
    title: 'TPU (Tensor Processing Unit)',
    tr: 'Tensör işlem birimi',
    tag: 'DONANIM',
    desc: 'Google’ın yapay zeka modellerini eğitmek ve çalıştırmak için tasarladığı özel işlemci.',
  ),
  GlossaryEntry(
    'RAM',
    title: 'RAM (Random Access Memory)',
    tr: 'Rastgele erişimli bellek',
    tag: 'DONANIM',
    desc:
        'Bilgisayarın o an çalışan programları ve verileri tuttuğu hızlı, geçici bellek; güç kesilince içeriği silinir.',
  ),
  GlossaryEntry(
    'DRAM',
    title: 'DRAM (Dynamic RAM)',
    tr: 'Dinamik rastgele erişimli bellek',
    tag: 'DONANIM',
    desc:
        'Bilgisayar ve telefonlarda ana bellek olarak kullanılan, verisini korumak için sürekli tazelenmesi gereken bellek türü.',
  ),
  GlossaryEntry(
    'HBM',
    title: 'HBM (High Bandwidth Memory)',
    tr: 'Yüksek bant genişlikli bellek',
    tag: 'DONANIM',
    desc:
        'Bellek yongalarının üst üste dizilip işlemcinin hemen yanına yerleştirildiği çok hızlı bellek türü; yapay zeka GPU’larında kullanılır.',
  ),
  GlossaryEntry(
    'SSD',
    title: 'SSD (Solid State Drive)',
    tr: 'Katı hal sürücüsü',
    tag: 'DONANIM',
    desc: 'Verileri hareketli parça olmadan flaş bellekte saklayan, sabit disklerden çok daha hızlı depolama birimi.',
  ),
  GlossaryEntry(
    'NVMe',
    title: 'NVMe (Non-Volatile Memory Express)',
    tag: 'DONANIM',
    desc: 'SSD’lerin PCIe hattı üzerinden işlemciyle çok hızlı haberleşmesini sağlayan bağlantı protokolü.',
  ),
  GlossaryEntry(
    'SoC',
    title: 'SoC (System on a Chip)',
    tr: 'Tek çipte sistem',
    tag: 'DONANIM',
    desc:
        'İşlemci, grafik birimi, bellek denetleyicisi ve modem gibi bileşenleri tek çipte birleştiren tasarım; telefonlar ve Apple M serisi bilgisayarlar SoC kullanır.',
  ),
  GlossaryEntry(
    'MCU',
    title: 'MCU (Microcontroller Unit)',
    tr: 'Mikrodenetleyici',
    tag: 'GÖMÜLÜ SİSTEMLER',
    desc:
        'İşlemci, bellek ve giriş/çıkış birimlerini tek çipte barındıran, tek bir işe adanmış küçük bilgisayar (ör. ESP32, STM32).',
  ),
  GlossaryEntry(
    'FPGA',
    title: 'FPGA (Field-Programmable Gate Array)',
    tr: 'Sahada programlanabilir kapı dizisi',
    tag: 'DONANIM',
    desc:
        'Üretildikten sonra içindeki devreler yeniden yapılandırılabilen çip; özel donanımı denemek ve hızlandırmak için kullanılır.',
  ),
  GlossaryEntry(
    'ASIC',
    title: 'ASIC (Application-Specific Integrated Circuit)',
    tr: 'Uygulamaya özel tümleşik devre',
    tag: 'DONANIM',
    desc:
        'Yalnızca belirli bir iş için tasarlanıp üretilen çip; o işte genel amaçlı işlemcilerden çok daha hızlı ve verimlidir.',
  ),
  GlossaryEntry(
    'RISC-V',
    title: 'RISC-V',
    tag: 'İŞLEMCİ MİMARİSİ',
    desc:
        'Herkesin lisans ücreti ödemeden kullanabildiği açık bir işlemci komut seti mimarisi; ARM ve x86’ya alternatif olarak hızla yayılıyor.',
  ),
  GlossaryEntry(
    'x86',
    title: 'x86',
    tag: 'İŞLEMCİ MİMARİSİ',
    desc: 'Intel ve AMD işlemcilerinin kullandığı, masaüstü ve sunucu bilgisayarlarda yaygın komut seti mimarisi.',
  ),
  GlossaryEntry(
    'firmware',
    title: 'Firmware',
    tr: 'Donanım yazılımı (bellenim)',
    tag: 'GÖMÜLÜ SİSTEMLER',
    desc:
        'Bir cihazın donanımını doğrudan yöneten, cihaza gömülü kalıcı yazılım (ör. modemin, SSD’nin ya da anakartın yazılımı).',
    forms: ['Firmware'],
  ),
  GlossaryEntry(
    'RTOS',
    title: 'RTOS (Real-Time Operating System)',
    tr: 'Gerçek zamanlı işletim sistemi',
    tag: 'GÖMÜLÜ SİSTEMLER',
    desc:
        'Görevleri kesin zaman sınırları içinde yürütmeyi garanti eden işletim sistemi; tıbbi cihazlarda, otomobillerde ve endüstriyel kontrolcülerde kullanılır (ör. Zephyr, FreeRTOS).',
  ),
  GlossaryEntry(
    'OTA',
    title: 'OTA (Over-the-Air)',
    tr: 'Kablosuz güncelleme',
    tag: 'GÖMÜLÜ SİSTEMLER',
    desc: 'Cihazın yazılımının kabloya bağlanmadan, internet üzerinden uzaktan güncellenmesi.',
  ),
  GlossaryEntry(
    'IoT',
    title: 'IoT (Internet of Things)',
    tr: 'Nesnelerin interneti',
    tag: 'GÖMÜLÜ SİSTEMLER',
    desc: 'Sensör, akıllı ev cihazı ve endüstriyel makine gibi nesnelerin internete bağlanıp veri alışverişi yapması.',
  ),
  GlossaryEntry(
    'BLE',
    title: 'BLE (Bluetooth Low Energy)',
    tr: 'Düşük enerjili Bluetooth',
    tag: 'KABLOSUZ İLETİŞİM',
    desc:
        'Akıllı saat, sensör ve kulaklık gibi cihazların çok az pil harcayarak veri alışverişi yapmasını sağlayan Bluetooth türü.',
  ),
  GlossaryEntry(
    'MQTT',
    title: 'MQTT',
    tag: 'AĞ PROTOKOLÜ',
    desc:
        'IoT cihazlarının az bant genişliğiyle, aracı bir sunucu üzerinden mesaj yayımlayıp almasını sağlayan hafif mesajlaşma protokolü.',
  ),
  GlossaryEntry(
    '5G',
    title: '5G',
    tr: 'Beşinci nesil mobil iletişim',
    tag: 'KABLOSUZ İLETİŞİM',
    desc:
        'Mobil şebekelerin beşinci nesli; 4G’ye göre çok daha yüksek hız, düşük gecikme ve aynı anda çok sayıda cihaz bağlantısı sunar.',
  ),
  GlossaryEntry(
    'İHA',
    title: 'İHA (İnsansız Hava Aracı)',
    tag: 'SAVUNMA SANAYİİ',
    desc:
        'Pilotsuz, uzaktan kumandayla ya da otonom olarak uçan hava aracı; keşif, gözetleme ve taarruz görevlerinde kullanılır.',
  ),
  GlossaryEntry(
    'SİHA',
    title: 'SİHA (Silahlı İnsansız Hava Aracı)',
    tag: 'SAVUNMA SANAYİİ',
    desc: 'Mühimmat taşıyıp hedefe atış yapabilen insansız hava aracı (ör. Bayraktar TB2).',
  ),
  GlossaryEntry(
    'ADAS',
    title: 'ADAS (Advanced Driver Assistance Systems)',
    tr: 'Gelişmiş sürüş destek sistemleri',
    tag: 'OTOMOTİV',
    desc: 'Şeritte tutma, uyarlanabilir hız sabitleyici ve otomatik acil fren gibi sürücüye yardım eden sistemler.',
  ),
  GlossaryEntry(
    'LiDAR',
    title: 'LiDAR (Light Detection and Ranging)',
    tr: 'Işıkla algılama ve uzaklık ölçme',
    tag: 'SENSÖR',
    desc:
        'Lazer ışınları gönderip yansıma süresini ölçerek çevrenin üç boyutlu haritasını çıkaran sensör; otonom araçlarda ve robotlarda kullanılır.',
    forms: ['lidar', 'Lidar', 'LIDAR'],
  ),
  GlossaryEntry(
    'ROS',
    title: 'ROS (Robot Operating System)',
    tr: 'Robot işletim sistemi',
    tag: 'ROBOTİK',
    desc:
        'Robot yazılımı geliştirmek için kullanılan açık kaynak araç ve kütüphaneler bütünü; adına rağmen bir işletim sistemi değil, bir geliştirme çatısıdır.',
  ),

  // Mobil, tasarım ve oyun
  GlossaryEntry(
    'APK',
    title: 'APK (Android Package Kit)',
    tr: 'Android uygulama paketi',
    tag: 'MOBİL',
    desc: 'Android uygulamalarının kurulum dosyası biçimi.',
  ),
  GlossaryEntry(
    'UX',
    title: 'UX (User Experience)',
    tr: 'Kullanıcı deneyimi',
    tag: 'TASARIM',
    desc: 'Bir ürünü kullanırken yaşanan deneyimin bütünü: ne kadar kolay, anlaşılır ve keyifli olduğu.',
  ),
  GlossaryEntry(
    'UI',
    title: 'UI (User Interface)',
    tr: 'Kullanıcı arayüzü',
    tag: 'TASARIM',
    desc: 'Kullanıcının bir uygulamayla etkileşime girdiği ekranlar, düğmeler ve menüler.',
  ),
  GlossaryEntry(
    'Matter',
    title: 'Matter',
    tag: 'AKILLI EV',
    desc:
        'Farklı markaların akıllı ev cihazlarının birlikte çalışabilmesi için Apple, Google, Amazon ve Samsung’un desteklediği ortak bağlantı standardı.',
  ),
  GlossaryEntry(
    'ray tracing',
    title: 'Ray tracing',
    tr: 'Işın izleme',
    tag: 'GRAFİK',
    desc:
        'Işığın sahnedeki nesnelere çarpıp yansımasını tek tek ışınlar hesaplayarak taklit eden, gerçekçi gölge ve yansımalar üreten görüntü oluşturma tekniği.',
    forms: ['Ray tracing'],
  ),
  GlossaryEntry(
    'DLSS',
    title: 'DLSS (Deep Learning Super Sampling)',
    tr: 'Derin öğrenmeyle süper örnekleme',
    tag: 'GRAFİK',
    desc:
        'NVIDIA’nın, oyunu düşük çözünürlükte işleyip yapay zekayla yüksek çözünürlüğe yükselterek kare hızını artıran teknolojisi.',
  ),
  GlossaryEntry(
    'FSR',
    title: 'FSR (FidelityFX Super Resolution)',
    tag: 'GRAFİK',
    desc:
        'AMD’nin, oyunları düşük çözünürlükte işleyip yükselterek kare hızını artıran ölçekleme teknolojisi; farklı marka ekran kartlarında da çalışır.',
  ),
  GlossaryEntry(
    'shader',
    title: 'Shader',
    tr: 'Gölgelendirici',
    tag: 'GRAFİK',
    desc:
        'Ekran kartında çalışan ve her pikselin ya da köşenin rengini, ışığını ve görünümünü hesaplayan küçük program.',
    forms: ['Shader', 'shaders'],
  ),
  GlossaryEntry(
    'Vulkan',
    title: 'Vulkan',
    tag: 'GRAFİK API',
    desc:
        'Oyun ve uygulamaların ekran kartına düşük seviyede, verimli komut göndermesini sağlayan açık ve çok platformlu grafik arayüzü.',
  ),
  GlossaryEntry(
    'DirectX',
    title: 'DirectX',
    tag: 'GRAFİK API',
    desc:
        'Microsoft’un Windows ve Xbox’ta oyunların grafik, ses ve girdi donanımına erişmesini sağlayan arayüz ailesi.',
  ),
  GlossaryEntry(
    'LiveOps',
    title: 'LiveOps',
    tr: 'Canlı operasyonlar',
    tag: 'OYUN SEKTÖRÜ',
    desc:
        'Bir oyunu çıkıştan sonra etkinlikler, güncellemeler ve kampanyalarla sürekli canlı tutup oyuncuları elde tutma yaklaşımı.',
  ),
];
