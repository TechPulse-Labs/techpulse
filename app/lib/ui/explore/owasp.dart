import 'package:flutter/material.dart';

import '../../core/areas.dart';
import '../../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'hub_panels.dart';

/// OWASP Top 10: web uygulamalarındaki en kritik on güvenlik riskini sıralayan farkındalık belgesi. İlk sürümü
/// 2003'te yayımlandı; en güncel (sekizinci) sürümü 2025'tir. Liste ve adlar OWASP'ın resmi sürümlerinden alınmıştır.
class OwaspRisk {
  const OwaspRisk(this.code, this.en, this.tr, this.desc, {this.change});

  final String code;
  final String en;
  final String tr;
  final String desc;

  /// Bir önceki sürüme göre değişim (yalnızca 2025 ve 2021'de).
  final String? change;
}

class OwaspEdition {
  const OwaspEdition(this.year, this.url, this.risks);

  final int year;
  final String url;
  final List<OwaspRisk> risks;
}

const _injection = 'Kullanıcıdan gelen güvenilmeyen verinin bir sorgunun ya da komutun parçası olarak yorumlanması.';
const _xss = 'Doğrulanmamış verinin sayfaya eklenmesiyle kurbanın tarayıcısında saldırganın betiğinin çalıştırılması.';
const _authSession =
    'Parola, oturum anahtarı ve jetonların yeterince korunmaması nedeniyle başka kullanıcıların kimliğine bürünülmesi.';
const _idor = 'Dosya, kayıt ya da anahtar gibi iç nesnelere yetki denetimi yapılmadan doğrudan erişilebilmesi.';
const _csrf = 'Oturumu açık kullanıcının tarayıcısına, onun haberi olmadan sahte bir istek gönderttirilmesi.';
const _misconfig =
    'Güvensiz varsayılan ayarlar, açık bırakılan servisler ve ayrıntılı hata mesajları gibi kurulum hataları.';
const _cryptoStorage = 'Hassas verinin uygun şifreleme ya da özetleme yapılmadan saklanması.';
const _urlAccess = 'Korunan sayfaların, adresi bilindiğinde yetki denetimi yapılmadan açılabilmesi.';
const _redirects =
    'Kullanıcıların doğrulanmamış parametrelerle zararlı sitelere ya da yetkisiz sayfalara yönlendirilmesi.';
const _knownVulns = 'Bilinen açıkları olan kütüphane, çatı ve modüllerin uygulamada çalıştırılması.';
const _accessControl =
    'Kullanıcılara konulan yetki kısıtlamalarının uygulanmaması; başkasının verisine ya da işlevine erişilmesi.';
const _bufferOverflow = 'Girdinin bellek sınırlarını aşmasıyla programın çökmesi ya da saldırganın kodunun çalışması.';
const _errorHandling =
    'Hata durumlarının saldırgana bilgi verecek ya da sistemi güvensiz bırakacak biçimde ele alınması.';

/// Sürümler yeniden eskiye.
const List<OwaspEdition> kOwaspEditions = [
  OwaspEdition(2025, 'https://owasp.org/Top10/2025/', [
    OwaspRisk(
      'A01',
      'Broken Access Control',
      'Erişim Kontrolü Zafiyetleri',
      'Kullanıcının yetkisi olmayan verilere ya da işlemlere ulaşabilmesi: kimliği değiştirerek başka hesabın kaydını açmak (IDOR), yönetici sayfalarına doğrudan erişmek gibi. Sunucu taraflı istek sahteciliği (SSRF) de bu kategoriye katıldı.',
      change: '2021’de de 1. sıradaydı',
    ),
    OwaspRisk(
      'A02',
      'Security Misconfiguration',
      'Güvenlik Yapılandırma Hataları',
      'Varsayılan parolaların bırakılması, gereksiz servislerin açık kalması, ayrıntılı hata mesajları ve yanlış ayarlanmış bulut izinleri gibi kurulum hataları.',
      change: '2021’de A05’ti, 3 sıra yükseldi',
    ),
    OwaspRisk(
      'A03',
      'Software Supply Chain Failures',
      'Yazılım Tedarik Zinciri Hataları',
      'Kullanılan kütüphane, paket, derleme ve dağıtım altyapısındaki zayıflıklar: güncellenmeyen bileşenler, zararlı paketler, ele geçirilmiş CI/CD süreçleri.',
      change: 'Yeni; 2021’deki A06 “Zafiyetli ve Güncel Olmayan Bileşenler”i genişletiyor',
    ),
    OwaspRisk(
      'A04',
      'Cryptographic Failures',
      'Kriptografik Hatalar',
      'Hassas verinin şifrelenmeden iletilmesi ya da saklanması, MD5 ve SHA-1 gibi zayıf algoritmalar, kötü anahtar yönetimi ve yetersiz rastgelelik.',
      change: '2021’de A02’ydi, 2 sıra düştü',
    ),
    OwaspRisk(
      'A05',
      'Injection',
      'Enjeksiyon',
      'Kullanıcı girdisinin sorgu ya da komut olarak yorumlanması: SQL, NoSQL, işletim sistemi komutu ve LDAP enjeksiyonu ile siteler arası betik çalıştırma (XSS).',
      change: '2021’de A03’tü, 2 sıra düştü',
    ),
    OwaspRisk(
      'A06',
      'Insecure Design',
      'Güvensiz Tasarım',
      'Kodlama hatasından değil tasarımdan kaynaklanan eksikler: tehdit modellemesi yapılmaması, iş kurallarının kötüye kullanıma açık bırakılması.',
      change: '2021’de A04’tü, 2 sıra düştü',
    ),
    OwaspRisk(
      'A07',
      'Authentication Failures',
      'Kimlik Doğrulama Hataları',
      'Zayıf parolalara ve kaba kuvvet denemelerine izin verilmesi, çok faktörlü doğrulamanın olmaması, oturum kimliklerinin güvensiz yönetilmesi.',
      change: '2021’de de 7. sıradaydı',
    ),
    OwaspRisk(
      'A08',
      'Software or Data Integrity Failures',
      'Yazılım veya Veri Bütünlüğü Hataları',
      'Güncellemelerin, eklentilerin ya da serileştirilmiş verinin bütünlüğü doğrulanmadan kullanılması; güvenilmeyen kaynaktan gelen kodun çalıştırılması.',
      change: '2021’de de 8. sıradaydı',
    ),
    OwaspRisk(
      'A09',
      'Security Logging & Alerting Failures',
      'Güvenlik Kaydı ve Uyarı Hataları',
      'Saldırıları fark etmeye yetecek kaydın tutulmaması, kayıtların izlenmemesi ve şüpheli durumlarda uyarı üretilmemesi; ihlaller aylarca fark edilmeden kalabilir.',
      change: '2021’de de 9. sıradaydı',
    ),
    OwaspRisk(
      'A10',
      'Mishandling of Exceptional Conditions',
      'İstisnai Durumların Yanlış Ele Alınması',
      'Hataların, beklenmedik girdilerin ve uç durumların yanlış işlenmesi: hata anında güvensiz duruma geçmek (fail-open), mantık hataları, kaynakların serbest bırakılmaması.',
      change: 'Yeni kategori',
    ),
  ]),
  OwaspEdition(2021, 'https://owasp.org/Top10/2021/', [
    OwaspRisk(
      'A01',
      'Broken Access Control',
      'Erişim Kontrolü Zafiyetleri',
      'Kullanıcıların yetkileri dışındaki verilere ve işlevlere erişebilmesi; test edilen uygulamalarda en sık görülen risk oldu.',
      change: '2017’de A05’ti, 4 sıra yükseldi',
    ),
    OwaspRisk(
      'A02',
      'Cryptographic Failures',
      'Kriptografik Hatalar',
      'Hassas verinin yetersiz şifrelenmesi ya da hiç şifrelenmemesi; 2017’deki “Hassas Veri İfşası” kök nedene odaklanacak şekilde yeniden adlandırıldı.',
      change: '2017’de A03’tü, 1 sıra yükseldi',
    ),
    OwaspRisk(
      'A03',
      'Injection',
      'Enjeksiyon',
      'Güvenilmeyen girdinin sorgu ya da komut olarak yorumlanması; siteler arası betik çalıştırma (XSS) da bu kategoriye katıldı.',
      change: '2017’de A01’di, 2 sıra düştü',
    ),
    OwaspRisk(
      'A04',
      'Insecure Design',
      'Güvensiz Tasarım',
      'Tasarım aşamasındaki eksik güvenlik kontrollerini ve tehdit modellemesini hedef alan kategori.',
      change: 'Yeni kategori',
    ),
    OwaspRisk(
      'A05',
      'Security Misconfiguration',
      'Güvenlik Yapılandırma Hataları',
      'Varsayılan ayarlar, açık bırakılan servisler ve yanlış izinler; 2017’deki XML Dış Varlıkları (XXE) riski de buraya katıldı.',
      change: '2017’de A06’ydı, 1 sıra yükseldi',
    ),
    OwaspRisk(
      'A06',
      'Vulnerable and Outdated Components',
      'Zafiyetli ve Güncel Olmayan Bileşenler',
      'Bilinen açıkları olan, desteği biten ya da güncellenmeyen kütüphane, çatı ve bileşenlerin kullanılması.',
      change: '2017’de A09’du, 3 sıra yükseldi',
    ),
    OwaspRisk(
      'A07',
      'Identification and Authentication Failures',
      'Kimlik Tanımlama ve Doğrulama Hataları',
      'Zayıf parola politikaları, kaba kuvvete açık giriş, hatalı oturum yönetimi ve eksik çok faktörlü doğrulama.',
      change: '2017’de A02’ydi, 5 sıra düştü',
    ),
    OwaspRisk(
      'A08',
      'Software and Data Integrity Failures',
      'Yazılım ve Veri Bütünlüğü Hataları',
      'Doğrulanmamış güncellemeler, CI/CD süreçleri ve serileştirilmiş veri; 2017’deki “Güvensiz Seriden Çıkarma” bu kategoriye katıldı.',
      change: 'Yeni kategori',
    ),
    OwaspRisk(
      'A09',
      'Security Logging and Monitoring Failures',
      'Güvenlik Kaydı ve İzleme Hataları',
      'Saldırıların tespit edilmesini ve müdahaleyi sağlayacak kayıt ve izlemenin yetersiz olması.',
      change: '2017’de A10’du, 1 sıra yükseldi',
    ),
    OwaspRisk(
      'A10',
      'Server-Side Request Forgery (SSRF)',
      'Sunucu Taraflı İstek Sahteciliği (SSRF)',
      'Sunucunun, saldırganın verdiği adrese istek göndermeye zorlanması; iç ağdaki servislere ve bulut meta veri uç noktalarına erişim sağlar.',
      change: 'Yeni kategori',
    ),
  ]),
  OwaspEdition(2017, 'https://owasp.org/www-project-top-ten/2017/', [
    OwaspRisk('A1', 'Injection', 'Enjeksiyon', _injection),
    OwaspRisk('A2', 'Broken Authentication', 'Kırık Kimlik Doğrulama', _authSession),
    OwaspRisk(
      'A3',
      'Sensitive Data Exposure',
      'Hassas Veri İfşası',
      'Kişisel, finansal ya da sağlık verisinin iletimde veya depoda yeterince korunmaması.',
    ),
    OwaspRisk(
      'A4',
      'XML External Entities (XXE)',
      'XML Dış Varlıkları (XXE)',
      'Yanlış yapılandırılmış XML işleyicilerin dış varlık başvurularını çözmesiyle dosya okuma, iç ağ taraması ve hizmet dışı bırakma.',
    ),
    OwaspRisk('A5', 'Broken Access Control', 'Kırık Erişim Kontrolü', _accessControl),
    OwaspRisk('A6', 'Security Misconfiguration', 'Güvenlik Yapılandırma Hataları', _misconfig),
    OwaspRisk('A7', 'Cross-Site Scripting (XSS)', 'Siteler Arası Betik Çalıştırma (XSS)', _xss),
    OwaspRisk(
      'A8',
      'Insecure Deserialization',
      'Güvensiz Seriden Çıkarma',
      'Güvenilmeyen serileştirilmiş verinin işlenmesiyle uzaktan kod çalıştırma ve yetki yükseltme.',
    ),
    OwaspRisk(
      'A9',
      'Using Components with Known Vulnerabilities',
      'Bilinen Açıkları Olan Bileşenlerin Kullanımı',
      _knownVulns,
    ),
    OwaspRisk(
      'A10',
      'Insufficient Logging & Monitoring',
      'Yetersiz Kayıt ve İzleme',
      'Saldırıların fark edilmesini geciktiren eksik kayıt, izleme ve müdahale.',
    ),
  ]),
  OwaspEdition(2013, 'https://owasp.org/www-project-top-ten/', [
    OwaspRisk('A1', 'Injection', 'Enjeksiyon', _injection),
    OwaspRisk(
      'A2',
      'Broken Authentication and Session Management',
      'Kırık Kimlik Doğrulama ve Oturum Yönetimi',
      _authSession,
    ),
    OwaspRisk('A3', 'Cross-Site Scripting (XSS)', 'Siteler Arası Betik Çalıştırma (XSS)', _xss),
    OwaspRisk('A4', 'Insecure Direct Object References', 'Güvensiz Doğrudan Nesne Başvuruları', _idor),
    OwaspRisk('A5', 'Security Misconfiguration', 'Güvenlik Yapılandırma Hataları', _misconfig),
    OwaspRisk(
      'A6',
      'Sensitive Data Exposure',
      'Hassas Veri İfşası',
      'Kredi kartı, kimlik ve parola gibi verilerin şifrelenmeden saklanması ya da iletilmesi.',
    ),
    OwaspRisk(
      'A7',
      'Missing Function Level Access Control',
      'Eksik İşlev Düzeyi Erişim Kontrolü',
      'Arayüzde gizlenen işlevlerin sunucuda yetki denetimi yapılmadan çağrılabilmesi.',
    ),
    OwaspRisk('A8', 'Cross-Site Request Forgery (CSRF)', 'Siteler Arası İstek Sahteciliği (CSRF)', _csrf),
    OwaspRisk(
      'A9',
      'Using Components with Known Vulnerabilities',
      'Bilinen Açıkları Olan Bileşenlerin Kullanımı',
      _knownVulns,
    ),
    OwaspRisk('A10', 'Unvalidated Redirects and Forwards', 'Doğrulanmamış Yönlendirmeler', _redirects),
  ]),
  OwaspEdition(2010, 'https://owasp.org/www-project-top-ten/', [
    OwaspRisk('A1', 'Injection', 'Enjeksiyon', _injection),
    OwaspRisk('A2', 'Cross-Site Scripting (XSS)', 'Siteler Arası Betik Çalıştırma (XSS)', _xss),
    OwaspRisk(
      'A3',
      'Broken Authentication and Session Management',
      'Kırık Kimlik Doğrulama ve Oturum Yönetimi',
      _authSession,
    ),
    OwaspRisk('A4', 'Insecure Direct Object References', 'Güvensiz Doğrudan Nesne Başvuruları', _idor),
    OwaspRisk('A5', 'Cross-Site Request Forgery (CSRF)', 'Siteler Arası İstek Sahteciliği (CSRF)', _csrf),
    OwaspRisk('A6', 'Security Misconfiguration', 'Güvenlik Yapılandırma Hataları', _misconfig),
    OwaspRisk('A7', 'Insecure Cryptographic Storage', 'Güvensiz Kriptografik Depolama', _cryptoStorage),
    OwaspRisk('A8', 'Failure to Restrict URL Access', 'URL Erişiminin Kısıtlanmaması', _urlAccess),
    OwaspRisk(
      'A9',
      'Insufficient Transport Layer Protection',
      'Yetersiz Aktarım Katmanı Koruması',
      'Trafiğin şifrelenmemesi, zayıf şifreleme ya da geçersiz sertifikaların kullanılması.',
    ),
    OwaspRisk('A10', 'Unvalidated Redirects and Forwards', 'Doğrulanmamış Yönlendirmeler', _redirects),
  ]),
  OwaspEdition(2007, 'https://owasp.org/www-project-top-ten/', [
    OwaspRisk('A1', 'Cross Site Scripting (XSS)', 'Siteler Arası Betik Çalıştırma (XSS)', _xss),
    OwaspRisk('A2', 'Injection Flaws', 'Enjeksiyon Hataları', _injection),
    OwaspRisk(
      'A3',
      'Malicious File Execution',
      'Zararlı Dosya Çalıştırma',
      'Uzaktan dosya ekleme (RFI) gibi açıklarla saldırganın kodunun sunucuda çalıştırılması.',
    ),
    OwaspRisk('A4', 'Insecure Direct Object Reference', 'Güvensiz Doğrudan Nesne Başvurusu', _idor),
    OwaspRisk('A5', 'Cross Site Request Forgery (CSRF)', 'Siteler Arası İstek Sahteciliği (CSRF)', _csrf),
    OwaspRisk(
      'A6',
      'Information Leakage and Improper Error Handling',
      'Bilgi Sızıntısı ve Hatalı Hata Yönetimi',
      'Hata mesajlarıyla yapılandırma ve iç işleyişe dair bilgilerin istemeden açığa çıkması.',
    ),
    OwaspRisk(
      'A7',
      'Broken Authentication and Session Management',
      'Kırık Kimlik Doğrulama ve Oturum Yönetimi',
      _authSession,
    ),
    OwaspRisk('A8', 'Insecure Cryptographic Storage', 'Güvensiz Kriptografik Depolama', _cryptoStorage),
    OwaspRisk('A9', 'Insecure Communications', 'Güvensiz İletişim', 'Hassas iletişimin şifrelenmeden yapılması.'),
    OwaspRisk('A10', 'Failure to Restrict URL Access', 'URL Erişiminin Kısıtlanmaması', _urlAccess),
  ]),
  OwaspEdition(2004, 'https://owasp.org/www-project-top-ten/', [
    OwaspRisk(
      'A1',
      'Unvalidated Input',
      'Doğrulanmamış Girdi',
      'İstekten gelen bilginin kullanılmadan önce doğrulanmaması.',
    ),
    OwaspRisk('A2', 'Broken Access Control', 'Kırık Erişim Kontrolü', _accessControl),
    OwaspRisk(
      'A3',
      'Broken Authentication and Session Management',
      'Kırık Kimlik Doğrulama ve Oturum Yönetimi',
      _authSession,
    ),
    OwaspRisk('A4', 'Cross Site Scripting', 'Siteler Arası Betik Çalıştırma (XSS)', _xss),
    OwaspRisk('A5', 'Buffer Overflow', 'Arabellek Taşması', _bufferOverflow),
    OwaspRisk('A6', 'Injection Flaws', 'Enjeksiyon Hataları', _injection),
    OwaspRisk('A7', 'Improper Error Handling', 'Hatalı Hata Yönetimi', _errorHandling),
    OwaspRisk(
      'A8',
      'Insecure Storage',
      'Güvensiz Depolama',
      'Kriptografinin yanlış kullanılmasıyla saklanan verinin korunamaması.',
    ),
    OwaspRisk(
      'A9',
      'Application Denial of Service',
      'Uygulama Düzeyinde Hizmet Dışı Bırakma',
      'Kaynakları tüketen isteklerle uygulamanın meşru kullanıcılara kapanması.',
    ),
    OwaspRisk(
      'A10',
      'Insecure Configuration Management',
      'Güvensiz Yapılandırma Yönetimi',
      'Sunucu ve uygulama yapılandırmasının güvenli standartlara göre yönetilmemesi.',
    ),
  ]),
  OwaspEdition(2003, 'https://owasp.org/www-project-top-ten/', [
    OwaspRisk(
      'A1',
      'Unvalidated Parameters',
      'Doğrulanmamış Parametreler',
      'Web isteklerindeki parametrelerin doğrulanmadan kullanılması.',
    ),
    OwaspRisk('A2', 'Broken Access Control', 'Kırık Erişim Kontrolü', _accessControl),
    OwaspRisk(
      'A3',
      'Broken Account and Session Management',
      'Kırık Hesap ve Oturum Yönetimi',
      'Hesap bilgileri ve oturum jetonlarının yeterince korunmaması.',
    ),
    OwaspRisk('A4', 'Cross-Site Scripting (XSS) Flaws', 'Siteler Arası Betik Çalıştırma Hataları', _xss),
    OwaspRisk('A5', 'Buffer Overflows', 'Arabellek Taşmaları', _bufferOverflow),
    OwaspRisk(
      'A6',
      'Command Injection Flaws',
      'Komut Enjeksiyonu Hataları',
      'Dış sistemlere ve işletim sistemine aktarılan parametrelere zararlı komut eklenmesi.',
    ),
    OwaspRisk('A7', 'Error Handling Problems', 'Hata Yönetimi Sorunları', _errorHandling),
    OwaspRisk(
      'A8',
      'Insecure Use of Cryptography',
      'Kriptografinin Güvensiz Kullanımı',
      'Uygulamada şifrelemenin yanlış ya da zayıf biçimde kullanılması.',
    ),
    OwaspRisk(
      'A9',
      'Remote Administration Flaws',
      'Uzaktan Yönetim Hataları',
      'Uzaktan yönetim araçlarının yeterli kimlik doğrulama ve şifreleme olmadan açık bırakılması.',
    ),
    OwaspRisk(
      'A10',
      'Web and Application Server Misconfiguration',
      'Web ve Uygulama Sunucusu Yapılandırma Hataları',
      'Sunucu kurulumunda güvenli ayarların yapılmaması.',
    ),
  ]),
];

const _securityArea = Area.security;

/// Sürüm seçilebilen OWASP Top 10 listesi.
class OwaspPanel extends StatefulWidget {
  const OwaspPanel({super.key});

  @override
  State<OwaspPanel> createState() => _OwaspPanelState();
}

class _OwaspPanelState extends State<OwaspPanel> {
  int _year = kOwaspEditions.first.year;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final edition = kOwaspEditions.firstWhere((e) => e.year == _year);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelTitle(
          title: 'OWASP Top 10 · $_year',
          caption: _year == kOwaspEditions.first.year
              ? 'En güncel sürüm. OWASP listeyi yaklaşık dört yılda bir, gerçek uygulama verisi ve uzman anketiyle günceller.'
              : 'OWASP Top 10’un $_year sürümü. Riskler, o yılın verisine göre sıralanmıştır.',
        ),
        SizedBox(height: t.rem(0.625)),
        // Yıllar yan yana değil, açılır listeden seçilir: yeni sürümler eklendikçe de aranan yıl kolay bulunur.
        _YearSelector(
          year: _year,
          latest: _year == kOwaspEditions.first.year,
          onTap: () async {
            final picked = await showTpSheet<int>(
              context,
              shadow: true,
              maxHeightFactor: 0.7,
              builder: (_) => _YearSheet(selected: _year),
            );
            if (picked != null && mounted) setState(() => _year = picked);
          },
        ),
        for (final risk in edition.risks) ...[SizedBox(height: t.rem(0.625)), _RiskCard(risk: risk)],
        SizedBox(height: t.rem(0.75)),
        LinkRow(label: 'OWASP Top 10 $_year resmi sayfası', url: edition.url),
      ],
    );
  }
}

class _RiskCard extends StatelessWidget {
  const _RiskCard({required this.risk});

  final OwaspRisk risk;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final change = risk.change;
    final isNew = change != null && change.startsWith('Yeni');
    return Container(
      padding: EdgeInsets.all(t.rem(0.875)),
      decoration: BoxDecoration(
        color: t.c.bgCard,
        borderRadius: BorderRadius.circular(t.rem(1)),
        border: Border.all(color: t.c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: t.rem(2.25),
            padding: EdgeInsets.symmetric(vertical: t.rem(0.25)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.c.area(_securityArea).bg,
              borderRadius: BorderRadius.circular(t.rem(0.5)),
            ),
            child: Text(
              risk.code,
              style: t.mono(11, weight: FontWeight.w700, color: t.c.area(_securityArea).text, height: 1.4),
            ),
          ),
          SizedBox(width: t.rem(0.75)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(risk.tr, style: t.text(t.rem(0.875), weight: FontWeight.w700, height: 1.35)),
                SizedBox(height: t.rem(0.125)),
                Text(risk.en, style: t.mono(10, color: t.c.textMuted, italic: true)),
                SizedBox(height: t.rem(0.375)),
                Text(risk.desc, style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6)),
                if (change != null) ...[
                  SizedBox(height: t.rem(0.375)),
                  Text(
                    change,
                    style: t.mono(10, weight: FontWeight.w600, color: isNew ? t.c.danger : t.c.accent),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Sürüm: 2025 (en güncel) ⌄" seçicisi.
class _YearSelector extends StatelessWidget {
  const _YearSelector({required this.year, required this.latest, required this.onTap});

  final int year;
  final bool latest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      semanticLabel: 'OWASP Top 10 sürümü: $year. Başka bir yıl seçmek için dokunun.',
      builder: (context, pressed, _) => Container(
        padding: EdgeInsets.symmetric(horizontal: t.rem(0.875), vertical: t.rem(0.625)),
        decoration: BoxDecoration(
          color: pressed ? t.c.bgSubtle : t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.border),
        ),
        child: Row(
          children: [
            TpIcon(TpGlyphs.clock, size: 14, color: t.c.accent),
            SizedBox(width: t.rem(0.5)),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Sürüm  ',
                      style: t.text(t.rem(0.75), color: t.c.textMuted),
                    ),
                    TextSpan(
                      text: '$year',
                      style: t.mono(t.rem(0.8125), weight: FontWeight.w700),
                    ),
                    if (latest)
                      TextSpan(
                        text: '  en güncel',
                        style: t.mono(10, color: t.c.accent, weight: FontWeight.w600),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: t.rem(0.5)),
            Text(
              'Yıl seç',
              style: t.text(11, weight: FontWeight.w600, color: t.c.accent),
            ),
            SizedBox(width: t.rem(0.25)),
            TpIcon(TpGlyphs.chevronDown, size: 12, color: t.c.accent, strokeWidth: 2.4),
          ],
        ),
      ),
      child: const SizedBox.shrink(),
    );
  }
}

/// Bütün OWASP Top 10 sürümlerinin listesi (en yeni üstte); seçilen yıl döner.
class _YearSheet extends StatelessWidget {
  const _YearSheet({required this.selected});

  final int selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('OWASP Top 10 sürümü seçin', style: t.text(t.rem(0.9375), weight: FontWeight.w700, height: 1.3)),
        SizedBox(height: t.rem(0.25)),
        Text(
          '${kOwaspEditions.length} sürüm, en yenisi en üstte. OWASP listeyi yaklaşık dört yılda bir günceller.',
          style: t.text(t.rem(0.7), color: t.c.textMuted, height: 1.5),
        ),
        SizedBox(height: t.rem(0.75)),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: kOwaspEditions.length,
            separatorBuilder: (_, _) => SizedBox(height: t.rem(0.375)),
            itemBuilder: (context, i) {
              final e = kOwaspEditions[i];
              final active = e.year == selected;
              return Press(
                onTap: () => Navigator.of(context).pop(e.year),
                semanticLabel: '${e.year}${i == 0 ? ', en güncel' : ''}',
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: t.rem(0.875), vertical: t.rem(0.625)),
                  decoration: BoxDecoration(
                    color: active ? t.c.accentSoft : t.c.bgCard,
                    borderRadius: BorderRadius.circular(t.rem(0.75)),
                    border: Border.all(color: active ? t.c.accent : t.c.border),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${e.year}',
                        style: t.mono(t.rem(0.875), weight: FontWeight.w700, color: active ? t.c.accent : null),
                      ),
                      SizedBox(width: t.rem(0.625)),
                      Expanded(
                        child: Text(
                          i == 0 ? 'En güncel sürüm · ${e.risks.length} risk' : '${e.risks.length} risk',
                          style: t.text(t.rem(0.7), color: t.c.textMuted),
                        ),
                      ),
                      if (active) TpIcon(TpGlyphs.check, size: 14, color: t.c.accent, strokeWidth: 2.4),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
