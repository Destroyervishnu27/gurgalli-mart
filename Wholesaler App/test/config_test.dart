import 'package:flutter_test/flutter_test.dart';
import 'package:theMart_buyer/the_mart_buyer.dart';
import 'package:theMart_shared/the_mart_shared.dart';

// The app's screens and flows are tested in shared/theMart_buyer. This only
// guards the one thing this app decides: that it is the wholesale app.
void main() {
  test('the Wholesaler App runs as a wholesaler app', () {
    expect(BuyerAppConfig.wholesaler.accountType, AccountType.wholesaler);
    expect(BuyerAppConfig.wholesaler.isWholesale, isTrue);
    expect(BuyerAppConfig.wholesaler.appTitle, 'The Mart Wholesaler');
  });
}
