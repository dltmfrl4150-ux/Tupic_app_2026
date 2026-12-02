/**
 * Format a Date as YYYY-MM in the given IANA timezone (billing month).
 */
export function monthKeyInTimezone(date: Date, timeZone: string): string {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
  }).formatToParts(date);
  const year = parts.find((p) => p.type === 'year')?.value;
  const month = parts.find((p) => p.type === 'month')?.value;
  if (!year || !month) {
    throw new Error('Failed to format month key');
  }
  return `${year}-${month}`;
}

/**
 * Format a Date as YYYY-MM-DD in the given IANA timezone (YouTube quota day).
 */
export function dayKeyInTimezone(date: Date, timeZone: string): string {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const year = parts.find((p) => p.type === 'year')?.value;
  const month = parts.find((p) => p.type === 'month')?.value;
  const day = parts.find((p) => p.type === 'day')?.value;
  if (!year || !month || !day) {
    throw new Error('Failed to format day key');
  }
  return `${year}-${month}-${day}`;
}

export function minuteWindowKey(date: Date): string {
  const iso = date.toISOString();
  return iso.slice(0, 16); // YYYY-MM-DDTHH:MM
}

export function nowIso(date = new Date()): string {
  return date.toISOString();
}
