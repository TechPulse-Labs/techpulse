import { polishTurkish } from './translate.ts';
import type { ArticleContent, ContentSection, GlossaryEntry, ModeText, Story, StoryVersion, Term } from './types.ts';
import { truncate } from './util.ts';

/**
 * Haber metnindeki kavram işaretleri: [[anahtar|metindeki hâli]]. Uygulama işaretli kelimeyi vurgular;
 * dokununca `terms[anahtar]` kartı açılır. Bu dosya editörün yazdığı işaretleri doğrular, açıklaması
 * olmayan ya da tekrar eden işaretleri düz metne çevirir ve eski biçimdeki yazıları yeni biçime aktarır.
 */

export const MARK = /\[\[([^\[\]|\n]{1,80})\|([^\[\]|\n]{1,120})\]\]/g;

/** Varsayılan etiket (prototipteki "KAVRAM REHBERİ"). */
export const DEFAULT_TAG = 'KAVRAM REHBERİ';

const TR_ASCII: Record<string, string> = { ç: 'c', ğ: 'g', ı: 'i', İ: 'i', ö: 'o', ş: 's', ü: 'u', â: 'a', î: 'i', û: 'u' };

/** Anahtarı sadeleştirir: küçük harf, Türkçe harfler ASCII, boşluklar tire. */
export function termKey(raw: string): string {
  return raw
    .toLocaleLowerCase('tr')
    .replace(/[çğıİöşüâîû]/g, (ch) => TR_ASCII[ch] ?? ch)
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 40);
}

/**
 * Herkesin bildiği, işaretlenmesi okura bir şey kazandırmayan kelimeler. Editör talimatına rağmen
 * bunlardan biri işaretlenirse işaret kaldırılır.
 */
const COMMON = new Set(
  [
    'yapay zekâ', 'yapay zeka', 'internet', 'uygulama', 'uygulamalar', 'şirket', 'şirketler', 'veri', 'veriler', 'yazılım',
    'yazılımlar', 'kullanıcı', 'kullanıcılar', 'telefon', 'akıllı telefon', 'bilgisayar', 'sistem', 'sistemler', 'teknoloji',
    'model', 'modeller', 'güncelleme', 'sürüm', 'platform', 'hizmet', 'site', 'web sitesi', 'e-posta', 'parola', 'şifre',
    'geliştirici', 'geliştiriciler', 'sunucu', 'program', 'kod', 'ekran', 'cihaz', 'cihazlar', 'ağ', 'bulut', 'oyun',
  ].map((w) => w.toLocaleLowerCase('tr')),
);

/** Metni sadeleştirir: tek satır, fazla boşluk yok, Türkçe yazım düzeltmeleri uygulanmış. İşaretlere dokunmaz. */
export function cleanLine(value: unknown, max: number): string {
  if (typeof value !== 'string') return '';
  let text = value.replace(/\*\*|__|`/g, '').replace(/^\s*(#+|[-*•])\s+/gm, '');
  text = text.replace(/\s+/g, ' ').trim().replace(/^["“”']+|["“”']+$/g, '').trim();
  return polishTurkish(truncateKeepingMarks(text, max));
}

/** Kısaltırken yarım kalan işaret bırakmaz. */
function truncateKeepingMarks(text: string, max: number): string {
  if (text.length <= max) return text;
  let cut = truncate(text, max);
  const open = cut.lastIndexOf('[[');
  if (open >= 0 && cut.indexOf(']]', open) < 0) cut = cut.slice(0, open).trimEnd();
  return cut;
}

/** Bütün işaretleri kaldırır (başlık, spot ve arka plan gibi işaret almayan alanlar için). */
export function stripMarks(text: string): string {
  return text
    .replace(MARK, (_m, _key: string, label: string) => label.trim())
    .replace(/\[\[([^\[\]\n]{1,120})\]\]/g, '$1')
    .replace(/\[\[|\]\]/g, '');
}

/**
 * Bir okuma modunun işaretlerini doğrular: açıklaması olmayan anahtar, herkesin bildiği kelime ve aynı
 * kavramın ikinci işareti düz metne çevrilir. `seen` modun tamamı boyunca paylaşılır (her kavram modda
 * yalnızca ilk geçtiği yerde işaretlenir).
 */
export function cleanMarks(text: string, terms: Record<string, Term>, seen: Set<string>): string {
  const marked = text.replace(MARK, (_m, rawKey: string, rawLabel: string) => {
    const label = rawLabel.trim();
    const key = termKey(rawKey);
    if (!label) return '';
    if (!key || !terms[key] || seen.has(key) || COMMON.has(label.toLocaleLowerCase('tr'))) return label;
    seen.add(key);
    return `[[${key}|${label}]]`;
  });
  // Biçimi bozuk işaret kalıntıları ([[kelime]], tek başına [[ veya ]]) düz metne çevrilir.
  const protectedMarks: string[] = [];
  const masked = marked.replace(MARK, (m) => {
    protectedMarks.push(m);
    return `\u0000${protectedMarks.length - 1}\u0000`;
  });
  const cleaned = masked.replace(/\[\[([^\[\]\n]{1,120})\]\]/g, '$1').replace(/\[\[|\]\]/g, '');
  return cleaned.replace(/\u0000(\d+)\u0000/g, (_m, i: string) => protectedMarks[Number(i)]);
}

/** Metindeki işaretlerin anahtarları. */
export function markedKeys(text: string): string[] {
  return [...text.matchAll(MARK)].map((m) => m[1]);
}

export function cleanTerm(raw: unknown): { key: string; term: Term } | null {
  const t = (raw ?? {}) as Partial<Term> & { key?: unknown };
  const key = termKey(typeof t.key === 'string' ? t.key : '');
  const title = stripMarks(cleanLine(t.title, 90));
  const desc = stripMarks(cleanLine(t.desc, 600));
  if (!key || !title || !desc) return null;
  let tag = stripMarks(cleanLine(t.tag, 32)).replace(/[.:]+$/, '');
  tag = tag ? tag.toLocaleUpperCase('tr') : DEFAULT_TAG;
  const term: Term = { tag, title, desc, example: stripMarks(cleanLine(t.example, 420)) };
  // Türkçe karşılık yalnızca kavramın kendisinden farklıysa saklanır.
  const tr = stripMarks(cleanLine(t.tr, 80)).replace(/[.]+$/, '');
  if (tr && tr.toLocaleLowerCase('tr') !== title.toLocaleLowerCase('tr')) term.tr = tr;
  return { key, term };
}

/** Paragraflı metni paragraflara böler; boş paragrafları atar. */
export function splitParagraphs(value: unknown, max = 2400): string[] {
  if (typeof value !== 'string') return [];
  return value
    .replace(/\r/g, '')
    .split(/\n\s*\n|\n/)
    .map((p) => cleanLine(p, max))
    .filter((p) => p.length > 0);
}

/** Paragraf cümle ortasında bitiyor mu? Liste satırları ("• ...", "Risk Seviyesi: Yüksek") bitmiş sayılır. */
function endsMidSentence(paragraph: string): boolean {
  const text = paragraph.trim();
  if (!text || text.startsWith('•') || /^[^:]{2,40}: /u.test(text)) return false;
  return !/[.!?…:;"”’')\]]$/u.test(text);
}

/** En fazla altı kelimelik, cümle sonu noktalaması olmayan kısa parça (ör. "shadow copy"). */
function isFragment(paragraph: string): boolean {
  const text = paragraph.trim();
  return text.length > 0 && text.split(/\s+/u).length <= 6 && !/[.!?…]$/u.test(text);
}

function startsLower(paragraph: string): boolean {
  return /^['"‘“(]?\p{Ll}/u.test(paragraph.trim());
}

/**
 * Editör ara sıra bir cümleyi, içindeki tırnaklı bir ifadenin çevresinden bölüp ayrı paragraflar yazıyor: "... bilinen
 * bir açık kaynak projesinin", "shadow copy", "türeviyse, otomatik güvenlik kapıları bunu yakalamalıydı." (ifadenin
 * çift tırnakları yanıtta paragraf sınırı sanılıyor). Uygulamada cümle üç ayrı paragraf olarak görünüyordu. Cümle
 * ortasında biten paragraf sonrakiyle birleştirilir, aradaki kısa parça tek tırnak içine alınır. Kelimenin ortasında
 * kesilmiş ve sonraki paragrafı büyük harfle yeni bir cümleyle başlayan metne dokunulmaz (birleştirmek yanlış olur).
 * Yanıta sızan şema adları ("heading_alt") atılır.
 */
export function repairParagraphs(paragraphs: string[]): string[] {
  const list = paragraphs.filter((p) => !/^[a-z]+(?:_[a-z]+)+$/u.test(p.trim()));
  const out: string[] = [];
  let i = 0;
  while (i < list.length) {
    let current = list[i];
    i++;
    while (i < list.length && endsMidSentence(current)) {
      const next = list[i];
      const after = list[i + 1];
      if (isFragment(next) && after !== undefined && startsLower(after)) {
        current = `${current.trimEnd()} '${next.trim()}' ${after.trimStart()}`;
        i += 2;
      } else if (startsLower(next) || (isFragment(next) && i === list.length - 1)) {
        current = `${current.trimEnd()} ${next.trimStart()}`;
        i += 1;
      } else {
        break;
      }
    }
    out.push(current);
  }
  return out;
}

/** Bir haber metninin bütün bölümlerinde [repairParagraphs] uygular (önceden yayımlanmış haberler için). */
export function repairContent(content: ArticleContent): ArticleContent {
  const fixMode = (mode: ModeText | null): ModeText | null =>
    mode ? { ...mode, sections: mode.sections.map((s) => ({ ...s, paragraphs: repairParagraphs(s.paragraphs) })) } : mode;
  return { ...content, simple: fixMode(content.simple)!, technical: fixMode(content.technical) };
}

const GENERIC_HEADINGS = new Set(
  ['ne oldu', 'neden önemli', 'bu neden önemli', 'arka plan', 'detaylar', 'ayrıntılar', 'sonuç', 'özet', 'giriş', 'teknik ayrıntılar', 'kimler etkileniyor', 'teknik analiz', 'teknik özet']
);

export function isGenericHeading(heading: string): boolean {
  return GENERIC_HEADINGS.has(heading.toLocaleLowerCase('tr').replace(/[?!.:]/g, '').trim());
}

interface SectionOut {
  heading?: unknown;
  paragraphs?: unknown;
}

/** Editörün yazdığı bölümleri temizler: başlık tek satır, paragraflar ayrı ayrı; boş bölümler atılır. */
export function cleanSections(list: unknown, maxSections = 8): ContentSection[] {
  if (!Array.isArray(list)) return [];
  const out: ContentSection[] = [];
  for (const raw of list) {
    const s = (raw ?? {}) as SectionOut;
    const heading = stripMarks(cleanLine(s.heading, 90)).replace(/[.:]$/, '');
    const paras = (Array.isArray(s.paragraphs) ? s.paragraphs : typeof s.paragraphs === 'string' ? [s.paragraphs] : [])
      .flatMap((p) => splitParagraphs(p));
    const repaired = repairParagraphs(paras).slice(0, 8);
    if (repaired.length === 0) continue;
    out.push({ heading: heading && !isGenericHeading(heading) ? heading : '', paragraphs: repaired });
    if (out.length === maxSections) break;
  }
  return out;
}

/** Bir modun bütün metni (kelime sayımı ve kavram denetimi için). */
export function modeText(mode: ModeText | null): string {
  if (!mode) return '';
  return [mode.overview, ...mode.sections.flatMap((s) => [s.heading, ...s.paragraphs])].join('\n');
}

/**
 * Türkçe metinde ç, ğ, ı, İ, ö, ş, ü harflerinin oranı normalde %7-10'dur. Küçük modeller zaman zaman metnin
 * tamamını ya da bir kısmını bu harfler olmadan ("guvenlik", "sifreleme") yazıyor. Paragraflar ayrı ayrı denetlenir:
 * 200 harften uzun bir paragrafta oran %2'nin altındaysa metin bozuk sayılır.
 */
export function lacksTurkishLetters(text: string): boolean {
  return text.split(/\n+/).some((paragraph) => {
    const letters = paragraph.match(/\p{L}/gu)?.length ?? 0;
    if (letters < 200) return false;
    const turkish = paragraph.match(/[çğıöşüÇĞİÖŞÜ]/g)?.length ?? 0;
    return turkish / letters < 0.02;
  });
}

export function wordCount(text: string): number {
  return stripMarks(text).split(/\s+/).filter(Boolean).length;
}

/** Okuma süresi (dakika); Türkçe için dakikada ~180 kelime. */
export function readingMinutes(mode: ModeText | null): number {
  return Math.max(1, Math.round(wordCount(modeText(mode)) / 180));
}

/** Modun işaretlerini doğrular (her kavram modda bir kez). */
export function cleanMode(mode: ModeText, terms: Record<string, Term>): ModeText {
  const seen = new Set<string>();
  const overview = cleanMarks(mode.overview, terms, seen);
  const sections = mode.sections.map((s) => ({ heading: s.heading, paragraphs: s.paragraphs.map((p) => cleanMarks(p, terms, seen)) }));
  return { overview, sections };
}

/** Metinde işaretlenmemiş kavramları atar, işaretleri doğrular. */
export function finalizeContent(content: ArticleContent): ArticleContent {
  const simple = cleanMode(content.simple, content.terms);
  const technical = content.technical ? cleanMode(content.technical, content.terms) : null;
  const used = new Set([...markedKeys(modeText(simple)), ...markedKeys(modeText(technical))]);
  const terms: Record<string, Term> = {};
  for (const [key, term] of Object.entries(content.terms)) if (used.has(key)) terms[key] = term;
  return { ...content, simple, technical, terms };
}

// ---------------------------------------------------------------------------------------------
// Eski biçimden (sürüm 2-3) aktarım: yeni editör yeniden yazana kadar uygulama bu metni gösterir.

function escapeRegExp(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

/** Kavramın metinde ilk geçtiği yeri, Türkçe ekleriyle birlikte işaretler (ör. "Clojure'un"). */
export function markFirst(text: string, key: string, term: string): { text: string; done: boolean } {
  const pattern = new RegExp(`(?<![\\p{L}\\p{N}\\[|])(${escapeRegExp(term)}[\\p{L}\\p{N}]*(?:['’][\\p{L}]+)?)`, 'iu');
  // Var olan işaretlerin içine işaret konmaz.
  const parts = text.split(/(\[\[[^\]]*\]\])/g);
  for (let i = 0; i < parts.length; i++) {
    if (parts[i].startsWith('[[')) continue;
    const match = pattern.exec(parts[i]);
    if (!match) continue;
    parts[i] = parts[i].slice(0, match.index) + `[[${key}|${match[1]}]]` + parts[i].slice(match.index + match[1].length);
    return { text: parts.join(''), done: true };
  }
  return { text, done: false };
}

function legacyMode(version: StoryVersion | null): ModeText | null {
  if (!version || (!version.intro && version.sections.length === 0)) return null;
  return {
    overview: version.intro,
    sections: version.sections.map((s) => ({
      heading: isGenericHeading(s.heading) ? '' : s.heading,
      paragraphs: s.body.split(/\n\s*\n/).map((p) => p.trim()).filter(Boolean),
    })),
  };
}

function autoMark(mode: ModeText | null, glossary: { key: string; term: string }[]): ModeText | null {
  if (!mode) return null;
  const paragraphs = [mode.overview, ...mode.sections.flatMap((s) => s.paragraphs)];
  for (const g of [...glossary].sort((a, b) => b.term.length - a.term.length)) {
    for (let i = 0; i < paragraphs.length; i++) {
      const r = markFirst(paragraphs[i], g.key, g.term);
      if (r.done) {
        paragraphs[i] = r.text;
        break;
      }
    }
  }
  let index = 1;
  return {
    overview: paragraphs[0],
    sections: mode.sections.map((s) => ({ heading: s.heading, paragraphs: s.paragraphs.map(() => paragraphs[index++]) })),
  };
}

function legacyTerm(g: GlossaryEntry): Term {
  const desc = [g.definition, g.analogy].filter(Boolean).join(' ');
  return { tag: DEFAULT_TAG, title: g.term, desc, example: g.usage || g.origin || '' };
}

/** Sürüm 2-3 anlatımını (story) sürüm 4 metnine aktarır; kavramlar metinde ilk geçtikleri yerde işaretlenir. */
export function contentFromStory(story: Story): ArticleContent | null {
  const simple = legacyMode(story.simple);
  if (!simple) return null;
  const glossary = story.glossary.map((g) => ({ key: termKey(g.term), term: g.term, entry: g })).filter((g) => g.key);
  const terms: Record<string, Term> = {};
  for (const g of glossary) if (!terms[g.key]) terms[g.key] = legacyTerm(g.entry);
  const content: ArticleContent = {
    basis: story.basis,
    simple: autoMark(simple, glossary)!,
    technical: autoMark(legacyMode(story.technical), glossary),
    background: story.why,
    terms,
  };
  return finalizeContent(content);
}
