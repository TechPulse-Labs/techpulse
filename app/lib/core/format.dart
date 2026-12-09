final RegExp _plainTrNeeded = RegExp('[\u00e2\u00c2\u00ee\u00ce\u00fb\u00db\u2013\u2014]');
final RegExp _dashBetweenDigits = RegExp(r'(\d)[ \t]*[\u2013\u2014][ \t]*(?=\d)');
final RegExp _enDashInWord = RegExp(r'(?<=[^\s\d\p{P}])\u2013(?=[^\s\d\p{P}])', unicode: true);
final RegExp _leadingDash = RegExp(r'^[ \t]*[\u2013\u2014][ \t]*', multiLine: true);
final RegExp _otherDash = RegExp(r'[ \t]*[\u2013\u2014][ \t]*');
final RegExp _commaBeforePunct = RegExp(r',[ \t]*(?=[,.;:!?)\]])');
final RegExp _commaAfterPunct = RegExp(r'([.;:!?(\[])[ \t]*,[ \t]*');
final RegExp _trailingComma = RegExp(r',[ \t]*$', multiLine: true);

/// Sunucudan gelen Türkçe metni uygulamanın yazım biçimine getirir: düzeltme işaretli harfler (â, î, û) düz harfe,
/// uzun tireler (—, –) virgüle döner; iki sayı arasındaki tire "-" olur ("2020–2024" → "2020-2024"), kelime içindeki
/// kısa tire de "-" olur ("Rivest–Shamir" → "Rivest-Shamir"). Satır başındaki tire silinir, çift noktalama oluşmaz.
/// Değiştirilecek karakter yoksa metin olduğu gibi döner (kopyalanmaz). Adres, kimlik ve özgün İngilizce metne
/// uygulanmaz.
String plainTr(String text) {
  if (!_plainTrNeeded.hasMatch(text)) return text;
  var s = text
      .replaceAll('\u00e2', 'a')
      .replaceAll('\u00c2', 'A')
      .replaceAll('\u00ee', 'i')
      .replaceAll('\u00ce', '\u0130')
      .replaceAll('\u00fb', 'u')
      .replaceAll('\u00db', 'U');
  if (!s.contains('\u2013') && !s.contains('\u2014')) return s;
  s = s
      .replaceAllMapped(_dashBetweenDigits, (m) => '${m[1]}-')
      .replaceAll(_enDashInWord, '-')
      .replaceAll(_leadingDash, '')
      .replaceAll(_otherDash, ', ')
      .replaceAll(_commaBeforePunct, '')
      .replaceAllMapped(_commaAfterPunct, (m) => m[1] == '(' || m[1] == '[' ? m[1]! : '${m[1]} ')
      .replaceAll(_trailingComma, '');
  return s;
}

/// [plainTr]'ın boş olabilen sürümü.
String? plainTrOrNull(String? text) => text == null ? null : plainTr(text);

/// Türkçe zaman, boyut ve selam biçimleri (prototipteki metinlerle aynı).
abstract final class Fmt {
  /// Göreli zamanların hesaplandığı saat; testler sabit bir "şimdi" verir.
  static DateTime Function() now = DateTime.now;

  /// Kart ve bildirimlerdeki kısa göreli zaman: "18 dk önce", "2 sa önce", "1 gün önce".
  static String ago(DateTime time, {DateTime? now}) {
    final diff = (now ?? Fmt.now()).difference(time);
    if (diff.inMinutes < 1) return 'az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} sa önce';
    if (diff.inDays < 30) return '${diff.inDays} gün önce';
    if (diff.inDays < 365) return '${diff.inDays ~/ 30} ay önce';
    return '${diff.inDays ~/ 365} yıl önce';
  }

  /// Kaydedilenlerdeki zaman: "AZ ÖNCE", "2 SAAT ÖNCE", "1 GÜN ÖNCE".
  static String savedAgo(DateTime time, {DateTime? now}) {
    final diff = (now ?? Fmt.now()).difference(time);
    if (diff.inHours < 1) return 'AZ ÖNCE';
    if (diff.inHours < 24) return '${diff.inHours} SAAT ÖNCE';
    if (diff.inDays < 30) return '${diff.inDays} GÜN ÖNCE';
    if (diff.inDays < 365) return '${diff.inDays ~/ 30} AY ÖNCE';
    return '${diff.inDays ~/ 365} YIL ÖNCE';
  }

  /// Saate göre selam: 06-12 Günaydın, 12-18 İyi günler, 18-23 İyi akşamlar, diğer saatler İyi geceler.
  static String greeting(DateTime time) {
    final hour = time.hour;
    if (hour >= 6 && hour < 12) return 'Günaydın';
    if (hour >= 12 && hour < 18) return 'İyi günler';
    if (hour >= 18 && hour < 23) return 'İyi akşamlar';
    return 'İyi geceler';
  }

  /// "2,4 MB" (bir ondalık, virgülle).
  static String mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');

  /// "2026-12-03" (yedek dosyası adları).
  static String isoDay(DateTime time) =>
      '${time.year.toString().padLeft(4, '0')}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')}';

  static const _months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  /// "3 Aralık 2026"
  static String longDate(DateTime time) => '${time.day} ${_months[time.month - 1]} ${time.year}';

  /// Türkçe büyük harfe çevirme (i → İ, ı → I).
  static String upper(String text) => text.replaceAll('i', 'İ').toUpperCase();

  /// Türkçe küçük harfe çevirme (İ → i, I → ı); arama için.
  static String lower(String text) => text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  /// Kelime sayısı (not sınırı: 100 kelime).
  static int words(String text) => text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
}
