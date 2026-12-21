import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Throws if the certificate is missing or malformed: the app wouldn't start.
  test('trusts the certificate authority', trustCertificateAuthority);
}
