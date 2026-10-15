import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_admin_web/firebase_options_dev.dart';

// The panel's screens and flows are tested in shared/gurgalli_admin. This
// only guards what this folder decides: which Firebase project it talks to.
void main() {
  test('the Admin Web panel is configured for the dev project', () {
    expect(DefaultFirebaseOptions.web.projectId, 'gurgalli-mart-dev');
    expect(DefaultFirebaseOptions.web.appId, contains(':web:'));
  });
}
