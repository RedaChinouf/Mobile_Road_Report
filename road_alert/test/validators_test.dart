import 'package:flutter_test/flutter_test.dart';
import 'package:roadalert/core/utils/validators.dart';

void main() {
  group('Validators.email', () {
    test('accepts a valid address', () => expect(Validators.email('jean@exemple.com'), isNull));
    test('rejects empty', () => expect(Validators.email(''), isNotNull));
    test('rejects malformed', () => expect(Validators.email('jean@'), isNotNull));
  });

  group('Validators.newPassword', () {
    test('rejects short', () => expect(Validators.newPassword('a1'), isNotNull));
    test('rejects digits only', () => expect(Validators.newPassword('12345678'), isNotNull));
    test('accepts letters+digits', () => expect(Validators.newPassword('Route2026ok'), isNull));
  });

  group('Validators.confirmPassword', () {
    test('mismatch', () => expect(Validators.confirmPassword('a', 'b'), isNotNull));
    test('match', () => expect(Validators.confirmPassword('abc12345', 'abc12345'), isNull));
  });

  group('report fields', () {
    test('title too short', () => expect(Validators.title('abc'), isNotNull));
    test('title ok', () => expect(Validators.title('Nid-de-poule rue X'), isNull));
    test('description too short', () => expect(Validators.description('court'), isNotNull));
    test('description ok', () => expect(Validators.description('Trou profond au milieu de la voie'), isNull));
  });
}
