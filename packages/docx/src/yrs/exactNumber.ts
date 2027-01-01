/** A fraction of whole numbers, `below` above zero and not always in lowest terms: amounts such as 0.29 have no exact binary number. */
export interface Exact {
  readonly above: bigint;
  readonly below: bigint;
}

/** The numbers went beyond what is calculated exactly. */
export class ExactSizeError extends Error {
  constructor(readonly large: boolean) {
    super(large ? 'number too large' : 'number too long');
  }
}

const MAX_BITS = 20_000;
const LIMIT = 1n << BigInt(MAX_BITS);
/** What has no exact result is rounded to this many digits, fewer than a binary number holds. */
const ROOT_DIGITS = 14;

export const ZERO: Exact = { above: 0n, below: 1n };
export const ONE: Exact = { above: 1n, below: 1n };

const size = (value: bigint) => value < 0n ? -value : value;

function exact(above: bigint, below: bigint): Exact {
  if (size(above) >= LIMIT || below >= LIMIT) throw new ExactSizeError(size(above) / below >= 10n ** 15n);
  return { above, below };
}

/** Reads `-12.50` and `1.5e+21`. */
export function exactNumber(text: string | number): Exact {
  const [, sign, whole, fraction = '', power = '0'] = /^(-?)(\d+)(?:\.(\d+))?(?:e([-+]\d+))?$/.exec(String(text)) ?? [];
  if (whole === undefined) throw new ExactSizeError(true);
  const shift = Number(power) - fraction.length;
  const digits = BigInt(`${sign}${whole}${fraction}`);
  return shift < 0 ? exact(digits, 10n ** BigInt(-shift)) : exact(digits * 10n ** BigInt(shift), 1n);
}

/** The closest binary number, or nearly. */
export function approximate({ above, below }: Exact): number {
  const length = (size(above) > below ? size(above) : below).toString(16).length * 4;
  const excess = BigInt(Math.max(0, length - 1000));
  return Number(above >> excess) / Number(below >> excess);
}

export const signOf = ({ above }: Exact) => above > 0n ? 1 : above < 0n ? -1 : 0;
export const negated = ({ above, below }: Exact): Exact => ({ above: -above, below });
export const absolute = ({ above, below }: Exact): Exact => ({ above: size(above), below });
export const compareExact = (a: Exact, b: Exact) => signOf({ above: a.above * b.below - b.above * a.below, below: 1n });

export function add(a: Exact, b: Exact): Exact {
  if (a.below === b.below) return exact(a.above + b.above, a.below);
  if (a.below % b.below === 0n) return exact(a.above + b.above * (a.below / b.below), a.below);
  if (b.below % a.below === 0n) return exact(a.above * (b.below / a.below) + b.above, b.below);
  return exact(a.above * b.below + b.above * a.below, a.below * b.below);
}

export const multiply = (a: Exact, b: Exact) => exact(a.above * b.above, a.below * b.below);

/** `by` cannot be zero. */
export const divide = (a: Exact, by: Exact) =>
  by.above < 0n ? exact(-a.above * by.below, a.below * -by.above) : exact(a.above * by.below, a.below * by.above);

/** What is left of `a` after whole times `by`, with the sign of `a`. `by` cannot be zero. */
export const remainder = (a: Exact, by: Exact) => exact((a.above * by.below) % (by.above * a.below), a.below * by.below);

export const truncated = ({ above, below }: Exact): Exact => ({ above: above / below, below: 1n });

/** `value` times ten to the power `digits`, as a whole number with halves away from zero. */
export function scaledTo({ above, below }: Exact, digits: number): bigint {
  const scale = 10n ** BigInt(Math.abs(digits));
  const [top, bottom] = digits < 0 ? [above, below * scale] : [above * scale, below];
  const rounded = (size(top) * 2n + bottom) / (bottom * 2n);
  return top < 0n ? -rounded : rounded;
}

/** Halves go away from zero; `digits` below zero round tens and hundreds. */
export function roundedTo(value: Exact, digits: number): Exact {
  const scale = 10n ** BigInt(Math.abs(digits));
  const rounded = scaledTo(value, digits);
  return digits < 0 ? exact(rounded * scale, 1n) : exact(rounded, scale);
}

/** Exact for a whole `by`, unless it makes too many digits. `a` cannot be zero where `by` is below it. */
export function power(a: Exact, by: Exact): Exact {
  if (by.above % by.below === 0n) {
    const times = by.above / by.below;
    const length = (size(a.above) > a.below ? size(a.above) : a.below).toString(16).length * 4;
    if (size(times) * BigInt(length) <= BigInt(MAX_BITS)) {
      const raised = exact(a.above ** size(times), a.below ** size(times));
      return times < 0n ? divide(ONE, raised) : raised;
    }
  }
  const result = approximate(a) ** approximate(by);
  if (!Number.isFinite(result)) throw new ExactSizeError(true);
  return exactNumber(result.toPrecision(ROOT_DIGITS));
}
