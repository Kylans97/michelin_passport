// The app's UsernameRules (lib/core/utils/username_rules.dart), for the
// welcome on the website. A hint only: the database's own constraints
// decide at save time, and their refusals are shown as the app shows them.

const PATTERN = /^[a-z0-9]([a-z0-9]|[_.][a-z0-9])*$/;

export const normalizeUsername = (input: string) => input.trim().toLowerCase();

export function usernameProblem(normalized: string): string | null {
  if (!normalized) return 'Choose a username';
  if (normalized.length < 3 || normalized.length > 30) return 'Usernames are 3 to 30 characters';
  if (!PATTERN.test(normalized)) return 'Lowercase letters, numbers, "_" and "." only, starting and ending with a letter or number';
  return null;
}

const PLAIN: Record<string, string> = {
  à: 'a', á: 'a', â: 'a', ã: 'a', ä: 'a', å: 'a', ç: 'c', è: 'e', é: 'e', ê: 'e', ë: 'e', ì: 'i',
  í: 'i', î: 'i', ï: 'i', ñ: 'n', ò: 'o', ó: 'o', ô: 'o', õ: 'o', ö: 'o', ø: 'o', ù: 'u', ú: 'u',
  û: 'u', ü: 'u', ý: 'y', ÿ: 'y', ß: 'ss', æ: 'ae', œ: 'oe',
};

/** Usernames made from a name, best first, as UsernameRules.suggestionsFor. */
export function usernameSuggestions(name: string): string[] {
  const words = [...name.toLowerCase()].map((c) => PLAIN[c] ?? c).join('').split(/[^a-z0-9]+/).filter(Boolean);
  if (!words.length) return [];
  const first = words[0];
  const last = words.slice(1).join('');
  const candidates = last ? [`${first}.${last}`, `${first}${last}`, `${first}.${last[0]}`, `${first[0]}${last}`] : [first];
  return [...new Set(candidates)].filter((c) => usernameProblem(c) === null);
}
