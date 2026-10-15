import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_buyer/gurgalli_buyer.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

// The app's screens and flows are tested in shared/gurgalli_buyer. This only
// guards the one thing this app decides: that it is the wholesale app.
void main() {
  test('the Wholesaler App runs as a wholesaler app', () {
    expect(BuyerAppConfig.wholesaler.accountType, AccountType.wholesaler);
    expect(BuyerAppConfig.wholesaler.isWholesale, isTrue);
    expect(BuyerAppConfig.wholesaler.appTitle, 'Gurgalli Wholesale');
  });
}
