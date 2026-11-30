// Numbers and words shared by every Studio tab, kept apart from the DOM so
// they can be tested (studio/format.test.js).

const fmt = new Intl.NumberFormat("en-GB");

/** 1,284; a dash for a missing number. */
export const num = (n) => (n == null ? "–" : fmt.format(n));

/** "30 days", or "12 months" for a year. */
export const periodWords = (days) => (days === 365 ? "12 months" : `${days} day${days === 1 ? "" : "s"}`);

/**
 * The change from the period before, as a small badge:
 * { dir: "up" | "down" | "flat", text, title } or null when there is
 * nothing to compare with. Below 10 in the period before, a percentage
 * says more about chance than about members, so the badge shows the
 * difference itself (+3) instead.
 */
export function change(now, before, days) {
  if (now == null || before == null) return null;
  const span = `the ${periodWords(days)} before`;
  const title = `${num(before)} in ${span}`;
  if (now === 0 && before === 0) return null; // nothing either time: no badge
  if (now === before) return { dir: "flat", text: "Same", title };
  if (before < 10) {
    const diff = now - before;
    return { dir: diff > 0 ? "up" : "down", text: `${diff > 0 ? "+" : "−"}${num(Math.abs(diff))}`, title };
  }
  const pct = ((now - before) / before) * 100;
  if (Math.abs(pct) < 3) return { dir: "flat", text: "About the same", title };
  const shown = Math.abs(pct) < 10 ? Math.abs(pct).toFixed(1).replace(/\.0$/, "") : String(Math.round(Math.abs(pct)));
  return { dir: pct > 0 ? "up" : "down", text: `${pct > 0 ? "▲" : "▼"} ${shown}%`, title };
}

/** The top of an axis: the first of 1, 2, 2.5, 5 or 10 times a power of ten at or above max. */
export function niceMax(max) {
  if (!(max > 0)) return 1;
  const p = 10 ** Math.floor(Math.log10(max));
  for (const m of [1, 2, 2.5, 5, 10]) if (m * p >= max) return Math.max(m * p, max < 4 ? 4 : 0);
  return 10 * p;
}

/** Axis ticks from 0 to niceMax(max), whole numbers only. */
export function ticks(max) {
  const top = niceMax(max);
  const round = (step) => {
    if (!Number.isInteger(step)) return false;
    const m = step / 10 ** Math.floor(Math.log10(step));
    return [1, 2, 2.5, 5].includes(m);
  };
  const steps = [5, 4, 2].find((n) => round(top / n)) ?? 1;
  return Array.from({ length: steps + 1 }, (_, i) => (top * i) / steps);
}

/** A share in percent for a ranked list: "35%", "<1%", or "" with no total. */
export function share(value, total) {
  if (value == null || !total) return "";
  const p = (100 * value) / total;
  if (p > 0 && p < 1) return "<1%";
  return `${Math.round(p)}%`;
}

/** Which axis labels to print: about six, always the last. */
export function labelEvery(count, wanted = 6) {
  const every = Math.max(1, Math.ceil(count / wanted));
  return (i) => i === count - 1 || (i % every === 0 && count - 1 - i >= every / 2);
}
