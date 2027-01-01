// @betteroffice/docx declaration yrs/exactNumber.d.ts
// Regenerate: bun scripts/api-surface.ts --write docx
/** A fraction of whole numbers, `below` above zero and not always in lowest terms: amounts such as 0.29 have no exact binary number. */
export interface Exact {
    readonly above: bigint;
    readonly below: bigint;
}
/** The numbers went beyond what is calculated exactly. */
export declare class ExactSizeError extends Error {
    readonly large: boolean;
    constructor(large: boolean);
}
export declare const ZERO: Exact;
export declare const ONE: Exact;
/** Reads `-12.50` and `1.5e+21`. */
export declare function exactNumber(text: string | number): Exact;
/** The closest binary number, or nearly. */
export declare function approximate({ above, below }: Exact): number;
export declare const signOf: ({ above }: Exact) => 0 | 1 | -1;
export declare const negated: ({ above, below }: Exact) => Exact;
export declare const absolute: ({ above, below }: Exact) => Exact;
export declare const compareExact: (a: Exact, b: Exact) => 0 | 1 | -1;
export declare function add(a: Exact, b: Exact): Exact;
export declare const multiply: (a: Exact, b: Exact) => Exact;
/** `by` cannot be zero. */
export declare const divide: (a: Exact, by: Exact) => Exact;
/** What is left of `a` after whole times `by`, with the sign of `a`. `by` cannot be zero. */
export declare const remainder: (a: Exact, by: Exact) => Exact;
export declare const truncated: ({ above, below }: Exact) => Exact;
/** `value` times ten to the power `digits`, as a whole number with halves away from zero. */
export declare function scaledTo({ above, below }: Exact, digits: number): bigint;
/** Halves go away from zero; `digits` below zero round tens and hundreds. */
export declare function roundedTo(value: Exact, digits: number): Exact;
/** Exact for a whole `by`, unless it makes too many digits. `a` cannot be zero where `by` is below it. */
export declare function power(a: Exact, by: Exact): Exact;
