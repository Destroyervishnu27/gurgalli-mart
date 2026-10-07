// Product search without a search engine: every product stores the prefixes
// of the words in its name ("atta" -> "at", "att", "atta"), and a search is a
// Firestore array-contains query on one of them. The buyer apps split what
// the shopper typed the same way (see searchWords in the shared package).

const MIN_LENGTH = 2;
const MAX_LENGTH = 15;

/** The distinct words of a text, lower-cased, at most 15 characters each. */
export function searchWords(text: string): string[] {
  const words = text
    .toLowerCase()
    // Marks (\p{M}) are kept so scripts such as Devanagari, whose vowel
    // signs are combining marks, are not broken apart mid-word.
    .split(/[^\p{L}\p{M}\p{N}]+/u)
    .filter((word) => word.length >= MIN_LENGTH)
    .map((word) => word.slice(0, MAX_LENGTH));
  return [...new Set(words)];
}

/** Every searchable prefix of every word in the given texts, sorted. */
export function buildKeywords(...texts: string[]): string[] {
  const keywords = new Set<string>();
  for (const word of searchWords(texts.join(" "))) {
    for (let length = MIN_LENGTH; length <= word.length; length++) {
      keywords.add(word.slice(0, length));
    }
  }
  return [...keywords].sort();
}
