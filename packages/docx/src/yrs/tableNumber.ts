import { numberMarks } from '../utils/numberMarks';

export interface TableNumber {
  /** A percentage is already a fraction. */
  value: number;
  /** Digits after the decimal mark. */
  digits: number;
}

const UNIT = String.raw`(?:%|zł|pln|eur|usd|gbp|chf|\p{L}{0,3}\p{Sc})`;
const NUMBER = new RegExp(String.raw`^(?<open>\()?(?<sign>[+\-−]?) ?(?:(?<before>${UNIT}) ?(?<inner>[+\-−]?) ?)?` +
  String.raw`(?<whole>\d{1,3}(?<gap>[ .,])\d{3}(?:\k<gap>\d{3})*|\d+)(?:(?<mark>[.,])(?<fraction>\d+))?` +
  String.raw`(?<close>\))?(?: ?(?<after>${UNIT}))?$`, 'iu');
const STARTS_LIKE_A_NUMBER = new RegExp(String.raw`^[(+\-−\s]*(?:${UNIT}[(+\-−\s]*)?[.,]?\p{Nd}`, 'iu');

const numberParts = (text: string) => NUMBER.exec(text.replace(/[\u00a0\u202f\t ]+/g, ' ').trim())?.groups;

/** Whether `text` can only be a number of another convention than that of `language`, as `1,234.56`, `1,234,567` and `12.5` in Polish. */
export function writtenOtherwise(text: string, language: string): boolean {
  const { whole = '', gap, mark } = numberParts(text) ?? {};
  const { decimal } = numberMarks(language);
  return mark === undefined ? whole.length > 7 && gap === decimal : mark !== gap && mark !== decimal;
}

/**
 * The number a cell shows: thousands and fractions as in `language`, `( )` or a minus for a
 * negative one, and `%` or a currency on either side. Separators of another language are read
 * where they cannot be mistaken. `null` for text. What starts like a number and is none, such as
 * `3 pcs` or a date, is `not-a-number`. What may be a thousand or a fraction is `ambiguous-number`:
 * `1.234` in Polish, `$1,234` too, and `1,234` when `mixed` says that a cell beside it is
 * {@link writtenOtherwise}. `near`, the value the text was made from, settles both.
 */
export function readTableNumber(
  text: string, language: string, mixed: boolean, near?: number
): TableNumber | 'not-a-number' | 'ambiguous-number' | null {
  if (!STARTS_LIKE_A_NUMBER.test(text.trim())) return null;
  const found = numberParts(text);
  if (!found) return 'not-a-number';
  const { decimal, group } = numberMarks(language);
  const { open, sign, before, inner, gap, mark, close, after } = found;
  let { whole = '', fraction = '' } = found;
  if (!!open !== !!close || (before && after) || (sign && inner)) return 'not-a-number';
  const grouped = gap !== undefined && gap !== ' ';
  const zero = whole.startsWith('0');
  // English puts the currency first, so `$1,250` may be a thousand where the comma is the decimal mark.
  const doubtful = mixed || (decimal === ',' && before !== undefined && before !== '%');
  if (grouped && whole.length <= 7 && mark === undefined) {
    const [high = '', low = ''] = whole.split(gap);
    const off = (size: string) => Math.abs(Math.abs(near!) - Number(size));
    if (near === undefined ? gap === decimal && (zero || !doubtful) : off(`${high}.${low}`) < off(high + low)) [whole, fraction] = [high, low];
    else if (near === undefined && (gap !== group || zero || mixed)) return 'ambiguous-number';
  } else if ((grouped && zero) || (mark !== undefined && mark === gap)) return 'not-a-number';
  else if (near === undefined && mark !== undefined && mark !== decimal && fraction.length === 3) return 'ambiguous-number';
  const size = Number(`${whole.replace(/[ .,]/g, '')}.${fraction || '0'}`);
  const value = /[-−]/.test(`${sign}${inner ?? ''}`) !== !!open ? -size : size;
  return (before ?? after) === '%' ? { value: value / 100, digits: fraction.length + 2 } : { value, digits: fraction.length };
}
