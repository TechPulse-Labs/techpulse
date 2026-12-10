import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { restoreTurkish, turkishVocabulary } from '../src/turkish.ts';
import type { ArticleContent } from '../src/types.ts';

const content = (overview: string, paragraphs: string[] = []): ArticleContent => ({
  basis: 'full',
  simple: { overview, sections: [{ heading: 'Ayrıntılar', paragraphs }] },
  technical: null,
  background: '',
  terms: {},
});

describe('Türkçe harfsiz başlık ve spot', () => {
  it('haberin metnindeki yazılışlarla düzeltilir (canlı veriden örnek)', () => {
    const vocab = turkishVocabulary(
      content('Microsoft’un duyurduğu NemesIIS açığı, yamadan bir günden kısa süre sonra yayılmaya başladı.', [
        'Saldırganlar internete açık sunucuları hedef aldı; [[anahtar|anahtarlar]] çalınınca erişim riski sürüyor.',
        'Aralık ayının Salı güncellemesi yayınlandı. Intel ve İntel yazımı da geçiyor.',
      ]),
    );
    assert.equal(
      restoreTurkish('NemesIIS acigi yayilmaya basladi: Yamalardan sonra bile erisim riski', vocab),
      'NemesIIS açığı yayılmaya başladı: Yamalardan sonra bile erişim riski',
    );
    assert.equal(
      restoreTurkish("Microsoft'un kritik acigini kapatmasindan bir gunden kisa süre sonra saldirganlar internete acik sunuculari hedef aldi.", vocab),
      "Microsoft'un kritik acigini kapatmasindan bir günden kısa süre sonra saldırganlar internete açık sunucuları hedef aldı.",
    );
    assert.equal(restoreTurkish('Aralik Sali Guncellemesi Yayinlandi', vocab), 'Aralık Salı Güncellemesi Yayınlandı');
    assert.equal(restoreTurkish('ARALIK SALI', vocab), 'ARALIK SALI', 'büyük harfle yazılmış kelimede ı/i farkı görünmez');
    assert.equal(restoreTurkish('Intel yeni işlemcisini tanıttı', vocab), 'Intel yeni işlemcisini tanıttı', '"İ" farkı düzeltilmez');
  });

  it('metinde harfsiz yazılışı daha sık geçen kelime düzeltilmez (metindeki yazım hatası yayılmaz)', () => {
    const vocab = turkishVocabulary(content('Model ile veri, ile birlikte ile çalışır; bir yerde ıle yazılmış. Açığı kapattı, acigi de.', ['Açığı yamadı.']));
    assert.equal(restoreTurkish('Yama ile acigi kapatti', vocab), 'Yama ile açığı kapattı');
  });

  it('doğru yazılmış metindeki tek rastlantı düzeltilmez', () => {
    const vocab = turkishVocabulary(content('Kapı açıl dedi.'));
    assert.equal(restoreTurkish('Acil güncelleme çıktı', vocab), 'Acil güncelleme çıktı');
  });
});
