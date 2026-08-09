import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/services/update_checker.dart';

void main() {
  group('UpdateChecker.isNewer', () {
    test('true when the remote patch version is higher', () {
      expect(UpdateChecker.isNewer('1.0.1', '1.0.2'), isTrue);
    });

    test('true when the remote minor/major version is higher', () {
      expect(UpdateChecker.isNewer('1.0.9', '1.1.0'), isTrue);
      expect(UpdateChecker.isNewer('1.9.9', '2.0.0'), isTrue);
    });

    test('false when versions are equal', () {
      expect(UpdateChecker.isNewer('1.0.1', '1.0.1'), isFalse);
    });

    test('false when the remote version is older', () {
      expect(UpdateChecker.isNewer('1.2.0', '1.1.9'), isFalse);
    });

    test('ignores the build-number suffix on the local version', () {
      expect(UpdateChecker.isNewer('1.0.1+2', '1.0.1'), isFalse);
      expect(UpdateChecker.isNewer('1.0.1+2', '1.0.2'), isTrue);
    });
  });
}
