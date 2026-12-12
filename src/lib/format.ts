/**
 * es-MX formatting helpers. All user-visible numbers and dates go through here
 * so locale and currency are decided in exactly one place.
 */
export const DEFAULT_LOCALE = "es-MX";
export const DEFAULT_CURRENCY = "MXN";

export function formatCurrency(
  value: number,
  currency: string = DEFAULT_CURRENCY,
  locale: string = DEFAULT_LOCALE,
): string {
  return new Intl.NumberFormat(locale, { style: "currency", currency }).format(value);
}

/** Stock quantities: up to 3 decimals (matches numeric(14,3) in the database). */
export function formatQuantity(value: number, locale: string = DEFAULT_LOCALE): string {
  return new Intl.NumberFormat(locale, {
    minimumFractionDigits: 0,
    maximumFractionDigits: 3,
  }).format(value);
}

export function formatDateTime(value: Date | string, locale: string = DEFAULT_LOCALE): string {
  const date = typeof value === "string" ? new Date(value) : value;
  return new Intl.DateTimeFormat(locale, { dateStyle: "medium", timeStyle: "short" }).format(date);
}
