import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_buyer/gurgalli_buyer.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

// The app's screens and flows are tested in shared/gurgalli_buyer. This only
// guards the one thing this app decides: that it is the retail app.
void main() {
  test('the Customer App runs as a retail customer app', () {
    expect(BuyerAppConfig.customer.accountType, AccountType.customer);
    expect(BuyerAppConfig.customer.appTitle, 'Gurgalli Mart');
  });
}
