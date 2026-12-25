import { numberMarks } from '../utils/numberMarks';
import { tableAnchors, type TableCellAnchor, type TablePayload } from './storyPlainText';
import { readTableNumber, writtenOtherwise, type TableNumber } from './tableNumber';

/**
 * Word's table formulas (`=SUM(ABOVE) \# "0.00"`), read with the separators of a language: where
 * the decimal mark is a comma, arguments are separated by `;` or by a comma not between digits.
 */

/** Errors that a cell can show; {@link FormulaErrorCode} has the others, which are only returned. */
export const FORMULA_ERRORS = {
  'missing-cell': 'Not In Table', 'no-cells': 'No Cells', cycle: 'Circular Reference',
  'divide-by-zero': 'Zero Divide', 'not-a-number': 'Not a Number', 'too-large': 'Number Too Large',
} as const;
export type FormulaCellError = keyof typeof FORMULA_ERRORS;

export type FormulaErrorCode =
  | FormulaCellError
  | 'syntax' | 'unknown-function' | 'argument-count' | 'picture' | 'unsupported' | 'ambiguous-number';

export class FormulaError extends Error {
  constructor(readonly code: FormulaErrorCode, private readonly detail = '') {
    super(detail ? `${code}: ${detail}` : code);
  }

  /** It comes from the values in the table, which can be corrected without touching the formula. */
  get dependsOnValues(): boolean {
    return this.code === 'divide-by-zero' || this.code === 'not-a-number' || this.code === 'too-large';
  }

  /** What the cell shows, or `null` when the formula or a number it needs could not be read. */
  text(errors: Partial<Record<FormulaCellError, string>> = {}): string | null {
    if (!Object.hasOwn(FORMULA_ERRORS, this.code)) return null;
    const code = this.code as FormulaCellError;
    return `!${errors[code] ?? FORMULA_ERRORS[code]}${this.detail && `: ${this.detail}`}`;
  }
}

type Side = 'LEFT' | 'RIGHT' | 'ABOVE' | 'BELOW';

/** What a formula reads from its table; a cell is `null` past the end of a row. */
interface FormulaScope {
  number(cell: FormulaCell): number | null;
  /** The number of a cell named alone: nothing is 0, and text is an error. */
  only(cell: FormulaCell): number;
  cellAt(row: number, column: number): FormulaCell;
  area(top: number, left: number, bottom: number, right: number): FormulaCell[];
  side(side: Side): FormulaCell[];
  digits(count: number): void;
}

interface FormulaCell {
  name: string;
  /** Absent where a cell merged from above continues. */
  story: string | null;
}

type Evaluate = (scope: FormulaScope) => number;
interface Operand {
  value: Evaluate;
  /** The numbers of a cell reference, for the functions that take a list. */
  list?: (scope: FormulaScope) => number[];
}

interface TableFormula {
  evaluate: Evaluate;
  picture: string | null;
}

const LISTS: Record<string, (values: number[]) => number> = {
  SUM: (values) => values.reduce((sum, value) => sum + value, 0),
  PRODUCT: (values) => values.length ? values.reduce((product, value) => product * value, 1) : 0,
  COUNT: (values) => values.length,
  AVERAGE: (values) => divide(LISTS.SUM!(values), values.length),
  MIN: (values) => values.length ? values.reduce((least, value) => Math.min(least, value)) : 0,
  MAX: (values) => values.length ? values.reduce((most, value) => Math.max(most, value)) : 0,
};

const FUNCTIONS: Record<string, { count: number; run: (args: (() => number)[]) => number }> = {
  ABS: { count: 1, run: ([x]) => Math.abs(x!()) },
  INT: { count: 1, run: ([x]) => Math.trunc(x!()) },
  SIGN: { count: 1, run: ([x]) => Math.sign(x!()) },
  NOT: { count: 1, run: ([x]) => Number(x!() === 0) },
  MOD: { count: 2, run: ([x, y]) => {
    const by = y!();
    if (by === 0) throw new FormulaError('divide-by-zero');
    return x!() % by;
  } },
  ROUND: { count: 2, run: ([x, digits]) => roundTo(x!(), Math.trunc(digits!())) },
  AND: { count: 2, run: ([x, y]) => Number(x!() !== 0 && y!() !== 0) },
  OR: { count: 2, run: ([x, y]) => Number(x!() !== 0 || y!() !== 0) },
  IF: { count: 3, run: ([test, then, otherwise]) => test!() !== 0 ? then!() : otherwise!() },
  DEFINED: { count: 1, run: ([x]) => {
    try {
      x!();
      return 1;
    } catch (error) {
      if (error instanceof FormulaError && error.text() !== null) return 0;
      throw error;
    }
  } },
};

function divide(value: number, by: number): number {
  if (by === 0) throw new FormulaError('divide-by-zero');
  return value / by;
}

/** Rounds halves away from zero, as decimal digits read; `digits` below zero round tens and hundreds. */
function roundTo(value: number, digits: number): number {
  const scale = 10 ** Math.abs(digits);
  const scaled = Math.abs(digits < 0 ? value / scale : value * scale);
  const rounded = Math.round(scaled * (1 + Number.EPSILON));
  return Math.sign(value) * (digits < 0 ? rounded * scale : rounded / scale);
}

/** Sums of decimal fractions compare as they read: 0,1 + 0,2 equals 0,3. */
const compared = (value: number) => Number(value.toPrecision(14));

const COMPARISONS: Record<string, (a: number, b: number) => boolean> = {
  '=': (a, b) => a === b, '<>': (a, b) => a !== b, '<': (a, b) => a < b,
  '<=': (a, b) => a <= b, '>': (a, b) => a > b, '>=': (a, b) => a >= b,
};

const tokenAfter = (fraction: string) =>
  new RegExp(String.raw`\s*(?:\d+(?:${fraction}\d+)?|[\p{L}_][\p{L}\p{N}_]*|<=|>=|<>|[-+*/%^=<>():;,])`, 'uy');
const TOKEN = { '.': tokenAfter(String.raw`\.`), ',': tokenAfter('[.,]') };

function tokenize(source: string, language: string): string[] {
  const { decimal, group } = numberMarks(language);
  const token = TOKEN[decimal];
  const tokens: string[] = [];
  const text = source.trim();
  token.lastIndex = 0;
  while (token.lastIndex < text.length) {
    const from = token.lastIndex;
    const match = token.exec(text);
    if (!match) throw new FormulaError('syntax', text.slice(from).trim().slice(0, 20));
    tokens.push(match[0].trim());
  }
  const digit = (at: number) => /^\d/.test(tokens[at] ?? '');
  // `1,5;2` and `1,2,3` were not written with the separators of one language, so any reading is a guess.
  const mixed = decimal === '.'
    ? tokens.includes(';') && tokens.some((entry, at) => entry === ',' && digit(at - 1) && digit(at + 1))
    : tokens.includes(',') && tokens.some((entry) => /^\d+,/.test(entry));
  const thousand = group === '.' && tokens.find((entry) => /^\d{1,3}\.\d{3}$/.test(entry));
  if (mixed || thousand) throw new FormulaError('syntax', thousand || ',');
  return tokens;
}

/** Zero-based column of `A`, `Z`, `AA`. */
function columnIndex(letters: string): number {
  return [...letters.toUpperCase()].reduce((index, letter) => index * 26 + letter.charCodeAt(0) - 64, 0) - 1;
}

function columnName(column: number): string {
  let name = '';
  for (let rest = column + 1; rest > 0; rest = Math.floor((rest - 1) / 26)) name = String.fromCharCode(65 + (rest - 1) % 26) + name;
  return name;
}

/** `3:3` or `C:C`. */
const wholeRange = (name: string | number) => `${name}:${name}`;

/** Parses a field code that starts with `=`. Bookmarks and switches other than a number format are `unsupported`. */
function parseTableFormula(instruction: string, language: string): TableFormula {
  const switches = instruction.search(/\\[#*@!]/);
  const code = (switches < 0 ? instruction : instruction.slice(0, switches)).trim();
  if (!code.startsWith('=')) throw new FormulaError('syntax');
  let picture: string | null = null;
  let rest = switches < 0 ? '' : instruction.slice(switches).trim();
  while (rest) {
    const match = /^\\([#*])\s*(?:"([^"]*)"|(\S+))\s*/.exec(rest);
    if (!match) throw new FormulaError('unsupported', rest);
    if (match[1] === '#') picture = match[2] ?? match[3]!;
    else if (!/^(?:MERGEFORMAT|CHARFORMAT)$/i.test(match[2] ?? match[3]!)) throw new FormulaError('unsupported', match[0].trim());
    rest = rest.slice(match[0].length);
  }
  if (picture !== null) formatNumber(0, picture, language);
  return { evaluate: parseExpression(tokenize(code.slice(1), language)), picture };
}

/** The formula of a field code without its switches, and its numeric picture. */
export function describeFormula(instruction: string): { formula: string; format: string | null } {
  const picture = /\\#\s*(?:"([^"]*)"|(\S+))/.exec(instruction);
  return { formula: instruction.split('\\')[0]!.trim(), format: picture?.[1] ?? picture?.[2] ?? null };
}

function parseExpression(tokens: string[]): Evaluate {
  let at = 0;
  const peek = () => tokens[at];
  const take = (...options: string[]) => options.includes(tokens[at]!) ? tokens[at++] : undefined;
  const unexpected = (): never => {
    throw new FormulaError('syntax', tokens[at] ?? 'unexpected end');
  };
  const expect = (token: string) => { if (!take(token)) unexpected(); };

  const reference = (first: string): Operand | null => {
    const cell = /^([A-Z]{1,3})([1-9]\d*)$/i;
    const parse = (token: string | undefined) => {
      const a1 = token === undefined ? null : cell.exec(token);
      if (a1) return { row: Number(a1[2]) - 1, column: columnIndex(a1[1]!) };
      const rc = token === undefined ? null : /^R([1-9]\d*)C([1-9]\d*)$/i.exec(token);
      return rc ? { row: Number(rc[1]) - 1, column: Number(rc[2]) - 1 } : null;
    };
    const numbers = (cells: (scope: FormulaScope) => FormulaCell[]): Operand => ({
      list: (scope) => cells(scope).map((entry) => scope.number(entry)).filter((value) => value !== null),
      value: () => unexpected(),
    });
    if (peek() === ':') {
      const second = tokens[at + 1];
      const from = parse(first);
      const to = parse(second);
      const line = (token: string | undefined) => /^[1-9]\d*$/.test(token ?? '') ? Number(token) - 1 : null;
      const column = (token: string | undefined) => /^[A-Z]{1,3}$/i.test(token ?? '') ? columnIndex(token!) : null;
      let area: [number, number, number, number] | null = null;
      if (from && to) area = [from.row, from.column, to.row, to.column];
      else if (line(first) !== null && line(second) !== null) area = [line(first)!, 0, line(second)!, Infinity];
      else if (column(first) !== null && column(second) !== null) area = [0, column(first)!, Infinity, column(second)!];
      if (!area) return null;
      at += 2;
      const [top, left, bottom, right] = area;
      return numbers((scope) => scope.area(Math.min(top, bottom), Math.min(left, right), Math.max(top, bottom), Math.max(left, right)));
    }
    const single = parse(first);
    if (single) {
      const found = (scope: FormulaScope) => scope.cellAt(single.row, single.column);
      return { ...numbers((scope) => [found(scope)]), value: (scope) => scope.only(found(scope)) };
    }
    const side = first.toUpperCase();
    if (side !== 'LEFT' && side !== 'RIGHT' && side !== 'ABOVE' && side !== 'BELOW') return null;
    return {
      value: () => unexpected(),
      // Word starts beside the formula, looks for the first number, and stops at the first empty
      // cell or text after it.
      list: (scope) => {
        const values: number[] = [];
        for (const entry of scope.side(side)) {
          const value = scope.number(entry);
          if (value !== null) values.push(value);
          else if (values.length) break;
        }
        return values;
      },
    };
  };

  const call = (name: string): Operand => {
    const args: Operand[] = [];
    if (!take(')')) {
      do args.push(expression()); while (take(';', ','));
      expect(')');
    }
    const list = Object.hasOwn(LISTS, name) ? LISTS[name] : undefined;
    if (list) {
      if (!args.length) throw new FormulaError('argument-count', name);
      return { value: (scope) => list(args.flatMap((arg) => arg.list ? arg.list(scope) : [arg.value(scope)])) };
    }
    if (name === 'TRUE' || name === 'FALSE') {
      if (args.length) throw new FormulaError('argument-count', name);
      return { value: () => Number(name === 'TRUE') };
    }
    const called = Object.hasOwn(FUNCTIONS, name) ? FUNCTIONS[name] : undefined;
    if (!called) throw new FormulaError('unknown-function', name);
    if (args.length !== called.count) throw new FormulaError('argument-count', name);
    return { value: (scope) => called.run(args.map((arg) => () => arg.value(scope))) };
  };

  const primary = (): Operand => {
    if (take('(')) {
      const { value } = expression();
      expect(')');
      return { value };
    }
    const token = peek();
    if (token === undefined || !/^[\p{L}\p{N}_]/u.test(token)) return unexpected();
    at += 1;
    const referred = reference(token);
    if (referred) return referred;
    if (/^\d/.test(token)) {
      const fraction = token.split(/[.,]/)[1] ?? '';
      const value = Number(token.replace(',', '.'));
      return { value: (scope) => { scope.digits(fraction.length); return value; } };
    }
    const name = token.toUpperCase();
    if (take('(')) return call(name);
    if (name === 'TRUE' || name === 'FALSE') return { value: () => Number(name === 'TRUE') };
    throw new FormulaError('unsupported', token);
  };

  const unary = (): Operand => {
    const sign = take('-', '+');
    if (sign) {
      const { value } = unary();
      return { value: sign === '-' ? (scope) => -value(scope) : value };
    }
    let operand = primary();
    while (take('%')) {
      const { value } = operand;
      operand = { value: (scope) => { scope.digits(2); return value(scope) / 100; } };
    }
    return operand;
  };

  const binary = (next: () => Operand, operators: Record<string, (a: number, b: number) => number>) => (): Operand => {
    let left = next();
    for (let operator = take(...Object.keys(operators)); operator; operator = take(...Object.keys(operators))) {
      const run = operators[operator]!;
      const [a, b] = [left.value, next().value];
      left = { value: (scope) => run(a(scope), b(scope)) };
    }
    return left;
  };
  const power = binary(unary, { '^': (a, b) => a ** b });
  const product = binary(power, { '*': (a, b) => a * b, '/': divide });
  const sum = binary(product, { '+': (a, b) => a + b, '-': (a, b) => a - b });
  const expression = binary(sum, Object.fromEntries(Object.entries(COMPARISONS)
    .map(([operator, holds]) => [operator, (a: number, b: number) => Number(holds(compared(a), compared(b)))])));

  const { value } = expression();
  if (at < tokens.length) unexpected();
  return value;
}

/** Writes `value` as Word's numeric picture says; a missing `#` digit takes no room. */
export function formatNumber(value: number, picture: string, language: string): string {
  const { decimal } = numberMarks(language);
  const sections = picture.match(/(?:'[^']*'|[^;'])+/g) ?? [''];
  const [positive = '', negative, zero] = sections;
  if (sections.length > 3) throw new FormulaError('picture', picture);
  if (zero !== undefined && value === 0) return section(0, zero, false, decimal);
  return value < 0 && negative !== undefined ? section(-value, negative, false, decimal) : section(value, positive, true, decimal);
}

function section(value: number, picture: string, signed: boolean, decimal: '.' | ','): string {
  const literals: string[] = [];
  const masked = picture.replace(/'([^']*)'/g, (_, text: string) => {
    literals.push(text);
    return '\ue000';
  });
  const shown = (text: string) => text.replace(/\ue000/g, () => literals.shift()!);
  const run = /,?[0#x](?:[0#x., \u00a0\u202f]*[0#x])?/i.exec(masked);
  if (!run) {
    if (/[0#]/.test(masked)) throw new FormulaError('picture', picture);
    return shown(masked);
  }
  const before = masked.slice(0, run.index);
  const after = masked.slice(run.index + run[0].length);
  if (/[0#]/.test(after)) throw new FormulaError('picture', picture);
  const marks = run[0].match(/[.,]/g) ?? [];
  const last = Math.max(run[0].lastIndexOf(','), run[0].lastIndexOf('.'));
  // A lone `,` or `.` is the decimal mark, except where it groups thousands: in `#,##0`, and before
  // any three digits in a language with a decimal point, where a lone `.` never does.
  const grouping = marks.length === 0 || run[0].startsWith(',') && marks.length === 1 ||
    marks.length > 1 && new Set(marks).size === 1 || marks.length === 1 && (decimal === '.' ? /,[0#x]{3}$/i : /^#[.,]##[0#]$/).test(run[0]);
  const whole = grouping ? run[0] : run[0].slice(0, last);
  const fraction = grouping ? '' : run[0].slice(last + 1);
  const group = /[., \u00a0\u202f]/.exec(whole)?.[0];
  const digits = roundTo(Math.abs(value), fraction.length).toFixed(fraction.length).split('.');
  let units = digits[0]!;
  if (/^x/i.test(whole)) units = units.slice(-whole.replace(/[^0#x]/gi, '').length);
  units = units.padStart(whole.replace(/^[^0]*/, '').replace(/[^0]/g, '').length, '0');
  if (units === '0' && !whole.includes('0')) units = '';
  if (group) units = units.replace(/\B(?=(\d{3})+$)/g, /[.,]/.test(group) ? group : '\u00a0');
  let part = digits[1] ?? '';
  while (part.endsWith('0') && fraction[part.length - 1] === '#') part = part.slice(0, -1);
  const isZero = !/[1-9]/.test(digits.join(''));
  const below = value < 0 && !isZero;
  let drawn = false;
  const signs = (text: string) => text.replace(/[-+]/g, (sign) => {
    drawn = true;
    return below ? '-' : sign === '+' && !isZero ? '+' : ' ';
  });
  const [head, tail] = signed ? [signs(before), signs(after)] : [before, after];
  const number = `${units}${part && `${run[0][last]}${part}`}`;
  return shown(`${head}${below && !drawn ? '-' : ''}${number}${tail}`);
}

/** Text of a cell, and its formulas as they stand in it. */
export type FormulaCellPart = string | { instruction: string; result: string };

/** Calculates the formulas of one table; a formula another one reads is calculated first. */
export class TableFormulas {
  private readonly rows: { cell: FormulaCell; anchor: TableCellAnchor }[][];
  private readonly deleted: ReadonlySet<number>;
  private readonly headers: number;
  private readonly shown = new Map<string, { text: string; value?: number }>();
  private readonly reading = new Set<string>();
  private mixed?: boolean;

  constructor(table: TablePayload, private readonly read: (story: string) => readonly FormulaCellPart[], private readonly language: string) {
    const { anchors } = tableAnchors(table);
    this.rows = table.rows.map((_, row) => anchors
      .filter((anchor) => anchor.row <= row && row < anchor.row + anchor.rowspan)
      .sort((a, b) => a.column - b.column)
      .map((anchor, index) => ({
        anchor, cell: { name: `${columnName(index)}${row + 1}`, story: anchor.row === row ? anchor.story : null },
      })));
    this.deleted = new Set(table.rows.flatMap((row, index) => row.trPr?.trDel ? [index] : []));
    const body = table.rows.findIndex((row) => row.trPr?.isHeader !== true);
    this.headers = body < 0 ? table.rows.length : body;
  }

  /** What `instruction` shows in the cell of `story`. Throws a {@link FormulaError}. */
  calculate(story: string, instruction: string): string {
    return this.evaluate(story, instruction).text;
  }

  private evaluate(story: string, instruction: string): { text: string; value: number } {
    const formula = parseTableFormula(instruction, this.language);
    const row = this.rows.findIndex((cells) => cells.some(({ cell }) => cell.story === story));
    const at = this.rows[row]?.find(({ cell }) => cell.story === story);
    if (!at) throw new FormulaError('missing-cell');
    let digits = 2;
    const entries = (cells: FormulaCell[]) => {
      const others = cells.filter((cell) => cell.story !== story);
      if (!others.length) throw new FormulaError('no-cells');
      return others;
    };
    // Its picture shows how the numbers it reads are written, and so do the cells of the table.
    const mixed = this.otherwise() || (formula.picture !== null &&
      writtenOtherwise(formatNumber(1234567.5, formula.picture, this.language), this.language));
    const number = (cell: FormulaCell) => {
      const found = cell.story === null ? null : this.number(cell.story, cell, mixed);
      if (found) digits = Math.max(digits, found.digits);
      return found?.value ?? null;
    };
    const value = formula.evaluate({
      digits: (count) => { digits = Math.max(digits, count); },
      number,
      only: (cell) => {
        const text = cell.story === null ? '' : this.show(cell.story).text.trim();
        if (!text) return 0;
        const found = number(cell);
        if (found === null) throw new FormulaError('not-a-number', `${cell.name} ${text}`);
        return found;
      },
      cellAt: (toRow, column) => {
        const found = this.rows[toRow]?.[column]?.cell;
        if (!found) throw new FormulaError('missing-cell', `${columnName(column)}${toRow + 1}`);
        if (found.story === story) throw new FormulaError('cycle', found.name);
        return found;
      },
      area: (top, left, bottom, right) => {
        if (top >= this.rows.length || (bottom !== Infinity && bottom >= this.rows.length)) {
          throw new FormulaError('missing-cell', wholeRange((top >= this.rows.length ? top : bottom) + 1));
        }
        const width = Math.max(...this.rows.slice(top, bottom + 1).map((cells) => cells.length));
        if (left >= width || (right !== Infinity && right >= width)) {
          throw new FormulaError('missing-cell', wholeRange(columnName(left >= width ? left : right)));
        }
        return entries(this.rows.slice(top, bottom + 1).flatMap((cells) => cells.slice(left, right + 1)).map(({ cell }) => cell));
      },
      side: (side) => {
        if (side === 'LEFT' || side === 'RIGHT') {
          const cells = this.rows[row]!.filter(({ anchor }) => side === 'LEFT'
            ? anchor.column < at.anchor.column : anchor.column > at.anchor.column);
          return entries((side === 'LEFT' ? cells.reverse() : cells).map(({ cell }) => cell));
        }
        const from = side === 'ABOVE' ? this.headers : Math.max(row + at.anchor.rowspan, this.headers);
        const rows = this.rows.map((cells, index) => ({ cells, index })).slice(from, side === 'ABOVE' ? row : undefined)
          .filter(({ index }) => !this.deleted.has(index));
        if (side === 'ABOVE') rows.reverse();
        // A cell merged down counts once, in the row that holds its text.
        return entries(rows.flatMap(({ cells }) => cells.find(({ anchor }) => anchor.column <= at.anchor.column &&
          at.anchor.column < anchor.column + anchor.colspan)?.cell ?? []).filter((cell) => cell.story !== null));
      },
    });
    if (!Number.isFinite(value) || Math.abs(value) >= 1e15) throw new FormulaError('too-large');
    const picture = formula.picture ?? `0${numberMarks(this.language).decimal}${'#'.repeat(Math.min(digits, 10))}`;
    return { text: formatNumber(value, picture, this.language), value };
  }

  private number(story: string, cell: FormulaCell, mixed: boolean): TableNumber | null {
    const { text, value } = this.show(story);
    const number = readTableNumber(text, this.language, mixed, value);
    if (typeof number === 'string') throw new FormulaError(number, `${cell.name} ${text.trim()}`);
    return number;
  }

  /** Whether a cell of the table is {@link writtenOtherwise}, by the results stored in it. */
  private otherwise(): boolean {
    return this.mixed ??= this.rows.flat().some(({ cell: { story } }) => story !== null && writtenOtherwise(
      this.read(story).map((part) => typeof part === 'string' ? part : part.result).join(''), this.language));
  }

  /** The text of a cell, and its value where one formula makes all its digits. */
  private show(story: string): { text: string; value?: number } {
    const known = this.shown.get(story);
    if (known !== undefined) return known;
    if (this.reading.has(story)) throw new FormulaError('cycle');
    this.reading.add(story);
    try {
      const parts = this.read(story).map((part): { text: string; value?: number } => {
        if (typeof part === 'string') return { text: part };
        try {
          return this.evaluate(story, part.instruction);
        } catch (error) {
          if (error instanceof FormulaError && error.text() === null) return { text: part.result };
          throw error;
        }
      });
      const digits = parts.filter(({ text }) => /\d/.test(text));
      const shown = { text: parts.map(({ text }) => text).join(''), ...(digits.length === 1 && { value: digits[0]!.value }) };
      this.shown.set(story, shown);
      return shown;
    } finally {
      this.reading.delete(story);
    }
  }
}
