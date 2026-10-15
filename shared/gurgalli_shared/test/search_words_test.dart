import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

// These cases mirror test/unit/search.test.ts in firebase/functions: the app
// and the server must split text the same way for search to find anything.
void main() {
  group('searchWords', () {
    test(
      'lower-cases and splits on anything that is not a letter or digit',
      () {
        expect(searchWords('Whole-Wheat  ATTA (5kg)!'), [
          'whole',
          'wheat',
          'atta',
          '5kg',
        ]);
      },
    );

    test('drops one-letter words and repeats', () {
      expect(searchWords('a Tea & a tea'), ['tea']);
    });

    test('keeps non-Latin letters and their vowel signs together', () {
      expect(searchWords('आटा Atta'), ['आटा', 'atta']);
    });

    test('caps very long words at 15 characters', () {
      expect(searchWords('supercalifragilisticexpialidocious'), [
        'supercalifragil',
      ]);
    });

    test('returns nothing for blank text', () {
      expect(searchWords('  '), isEmpty);
      expect(searchWords(''), isEmpty);
    });
  });
}
