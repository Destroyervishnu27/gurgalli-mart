final RegExp _separators = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

/// The distinct words of what a shopper typed, lower-cased, at most 15
/// characters each, ignoring one-letter words.
///
/// This must split text exactly as `searchWords` in
/// `firebase/functions/src/lib/search.ts` does: the server stores the
/// prefixes of each product name's words as `keywords`, and a search looks
/// these words up among them.
List<String> searchWords(String text) => text
    .toLowerCase()
    .split(_separators)
    .where((word) => word.length >= 2)
    .map((word) => word.length > 15 ? word.substring(0, 15) : word)
    .toSet()
    .toList();
