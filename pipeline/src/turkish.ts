import type { ArticleContent, ModeText } from './types.ts';

// Yapay zekâ editörü (Gemini Flash-Lite) ara sıra başlığı ya da spotu Türkçe harfler olmadan yazıyor ("NemesIIS acigi
// yayilmaya basladi"); haberin uzun metni ise doğru yazılıyor. Bu yanlış yazım uygulamada kartta ve telefon
// bildiriminde görünüyordu. Editör böyle bir yanıtı bir kez yeniden ister (writer.ts); kalan kelimeler aynı haberin
// metnindeki doğru yazılışlarıyla düzeltilir (polishState).

const FOLD: Record<string, string> = { ç: 'c', ğ: 'g', ı: 'i', ö: 'o', ş: 's', ü: 'u', â: 'a', î: 'i', û: 'u' };
/** Kelime içinde düzeltmeyi gerektiren küçük Türkçe harfler (yalnızca "İ" farkı sayılmaz: "Intel"/"İntel"). */
const TURKISH_LOWER = /[çğıöşü]/;
/** Kesme işaretli kelimeler (özel ad + ek: "Microsoft'un") ayrı tutulur ve düzeltilmez. */
const WORD = /[\p{L}\p{N}]+(?:['’][\p{L}]+)?/gu;

const lowerTr = (word: string) => word.toLocaleLowerCase('tr');
const fold = (word: string) => lowerTr(word).replace(/[çğıöşüâîû]/g, (c) => FOLD[c] ?? c);

/** Haberin metnindeki kelimeler: Türkçe harfli olanların harfsiz yazılışı → doğru yazılış, ve harfsiz geçenler. */
export interface TurkishVocabulary {
  forms: Map<string, string>;
  /** Doğru yazılışın metinde kaç kez geçtiği. */
  formCounts: Map<string, number>;
  /**
   * Metinde Türkçe harf olmadan geçen kelimeler ve sayıları. Harfsiz yazılış Türkçe harfli yazılış kadar ya da daha
   * sık geçiyorsa ("ile" ↔ "ıle" yazım hatası, "acil" ↔ "açıl") kelime düzeltilmez.
   */
  plain: Map<string, number>;
}

function modeTexts(mode: ModeText | null | undefined): string[] {
  if (!mode) return [];
  return [mode.overview, ...mode.sections.flatMap((s) => [s.heading, ...s.paragraphs])];
}

/** Haberin metninden ([texts] ya da içerik) kelime dağarcığı; bir kelimenin en sık geçen yazılışı alınır. */
export function turkishVocabulary(source: ArticleContent | string[]): TurkishVocabulary {
  const texts = Array.isArray(source)
    ? source
    : [...modeTexts(source.simple), ...modeTexts(source.technical), source.background];
  const counts = new Map<string, Map<string, number>>();
  const plain = new Map<string, number>();
  for (const text of texts) {
    for (const match of (text ?? '').replace(/\[\[[^|\]]+\|([^\]]+)\]\]/g, '$1').matchAll(WORD)) {
      const word = lowerTr(match[0]);
      if (/['’]/.test(word)) continue;
      if (!TURKISH_LOWER.test(word)) {
        plain.set(word, (plain.get(word) ?? 0) + 1);
        continue;
      }
      const key = fold(word);
      const forms = counts.get(key) ?? new Map<string, number>();
      forms.set(word, (forms.get(word) ?? 0) + 1);
      counts.set(key, forms);
    }
  }
  const forms = new Map<string, string>();
  const formCounts = new Map<string, number>();
  for (const [key, list] of counts) {
    const [form, count] = [...list.entries()].sort((a, b) => b[1] - a[1])[0]!;
    forms.set(key, form);
    formCounts.set(key, count);
  }
  return { forms, formCounts, plain };
}

function withCase(original: string, lower: string): string {
  if (original === lowerTr(original)) return lower;
  if (original === original.toLocaleUpperCase('tr') && original.length > 1) return lower.toLocaleUpperCase('tr');
  return lower.charAt(0).toLocaleUpperCase('tr') + lower.slice(1);
}

/** Metinde Türkçe harfleri düşürülmüş kelimeler ve doğru yazılışları. */
export function foldedWords(text: string, vocab: TurkishVocabulary): Map<string, string> {
  const fixes = new Map<string, string>();
  if (!text) return fixes;
  for (const match of text.matchAll(WORD)) {
    const word = match[0];
    const lower = lowerTr(word);
    if (/['’]/.test(word) || TURKISH_LOWER.test(lower) || word.includes('İ')) continue;
    const key = fold(word);
    const right = vocab.forms.get(key);
    if (!right || (vocab.plain.get(lower) ?? 0) >= (vocab.formCounts.get(key) ?? 0)) continue;
    fixes.set(word, withCase(word, right));
  }
  return fixes;
}

/**
 * Türkçe harfleri düşürülmüş kelimeleri ([vocab]'daki doğru yazılışlarıyla) düzeltir. Yalnızca hiç Türkçe harfi
 * olmayan kelimelere dokunulur; özel adlar ve İngilizce kelimeler metinde Türkçe harfle geçmediği için değişmez.
 * Doğru yazılmış bir metindeki tek bir rastlantıyı düzeltmemek için metin ya hiç Türkçe harf içermemeli ya da en az
 * iki kelimesi harfsiz yazılmış olmalı.
 */
export function restoreTurkish(text: string, vocab: TurkishVocabulary): string {
  const fixes = foldedWords(text, vocab);
  if (fixes.size === 0) return text;
  if (fixes.size < 2 && TURKISH_LOWER.test(lowerTr(text))) return text;
  return text.replace(WORD, (word) => fixes.get(word) ?? word);
}

/** Başlık ya da spot Türkçe harfler düşürülerek yazılmış mı? (Editör yanıtı yeniden ister.) */
export function droppedTurkish(texts: string[], vocab: TurkishVocabulary): boolean {
  return texts.some((text) => restoreTurkish(text, vocab) !== text);
}
