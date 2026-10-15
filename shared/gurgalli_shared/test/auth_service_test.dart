import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

void main() {
  group('AuthService.toIndianE164', () {
    test('accepts the common ways of typing a mobile number', () {
      expect(AuthService.toIndianE164('9876543210'), '+919876543210');
      expect(AuthService.toIndianE164('98765 43210'), '+919876543210');
      expect(AuthService.toIndianE164('09876543210'), '+919876543210');
      expect(AuthService.toIndianE164('+91 98765-43210'), '+919876543210');
      expect(AuthService.toIndianE164('919876543210'), '+919876543210');
    });

    test('rejects numbers that are not 10-digit Indian mobiles', () {
      expect(AuthService.toIndianE164(''), isNull);
      expect(AuthService.toIndianE164('98765'), isNull);
      expect(AuthService.toIndianE164('98765432101'), isNull);
      expect(AuthService.toIndianE164('1234567890'), isNull);
      expect(AuthService.toIndianE164('abcdefghij'), isNull);
    });
  });
}
