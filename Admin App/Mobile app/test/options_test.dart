import 'package:flutter_test/flutter_test.dart';
import 'package:the_mart_admin_mobile/firebase_options_dev.dart';

// The panel's screens and flows are tested in shared/theMart_admin, at a
// phone size too. This only guards what this folder decides: which Firebase
// project and apps it talks to.
void main() {
  test('the Admin Mobile app is configured for the dev project', () {
    expect(DefaultFirebaseOptions.android.projectId, 'the-mart-app-dev');
    expect(DefaultFirebaseOptions.android.appId, contains(':android:'));
    expect(DefaultFirebaseOptions.ios.iosBundleId, 'com.themart.admin');
  });
}
