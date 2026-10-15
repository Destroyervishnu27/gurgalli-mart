import 'package:flutter_test/flutter_test.dart';
import 'package:theMart_buyer/the_mart_buyer.dart';
import 'package:theMart_shared/the_mart_shared.dart';

// The app's screens and flows are tested in shared/theMart_buyer. This only
// guards the one thing this app decides: that it is the retail app.
void main() {
  test('the Customer App runs as a retail customer app', () {
    expect(BuyerAppConfig.customer.accountType, AccountType.customer);
    expect(BuyerAppConfig.customer.appTitle, 'Gurgalli Mart');
  });
}
