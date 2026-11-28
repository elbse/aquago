import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/services/auth_service.dart';

void main() {
  group('AuthException.fromCode', () {
    test('maps user-not-found to friendly message', () {
      final e = AuthException.fromCode('user-not-found');
      expect(e.message, 'No account found with this email address.');
    });

    test('maps wrong-password to friendly message', () {
      final e = AuthException.fromCode('wrong-password');
      expect(e.message, 'Incorrect password. Please try again.');
    });

    test('maps invalid-credential to friendly message', () {
      final e = AuthException.fromCode('invalid-credential');
      expect(e.message, 'Incorrect email or password.');
    });

    test('maps email-already-in-use to friendly message', () {
      final e = AuthException.fromCode('email-already-in-use');
      expect(e.message, 'This email address is already registered.');
    });

    test('maps weak-password to friendly message', () {
      final e = AuthException.fromCode('weak-password');
      expect(e.message, 'Password is too weak. Use at least 8 characters.');
    });

    test('maps network-request-failed to friendly message', () {
      final e = AuthException.fromCode('network-request-failed');
      expect(e.message, 'No internet connection.');
    });

    test(
      'maps account-exists-with-different-credential to friendly message',
      () {
        final e = AuthException.fromCode(
          'account-exists-with-different-credential',
        );
        expect(
          e.message,
          'An account already exists with this email. '
          'Log in with your password instead.',
        );
      },
    );

    test('unknown code falls back to generic message', () {
      final e = AuthException.fromCode('something-weird');
      expect(e.message, 'An unexpected error occurred. Please try again.');
    });
  });

  group('Login form validation logic', () {
    String? validateEmail(String? v) {
      final value = (v ?? '').trim();
      if (value.isEmpty) return 'Enter your email address';
      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
          ? null
          : 'Enter a valid email address';
    }

    String? validatePassword(String? v) {
      if (v == null || v.isEmpty) return 'Enter your password';
      return v.length < 8 ? 'Use at least 8 characters' : null;
    }

    test('empty email is rejected', () {
      expect(validateEmail(null), 'Enter your email address');
      expect(validateEmail(''), 'Enter your email address');
      expect(validateEmail('   '), 'Enter your email address');
    });

    test('malformed email is rejected', () {
      expect(validateEmail('not-an-email'), 'Enter a valid email address');
      expect(validateEmail('a@b'), 'Enter a valid email address');
      expect(validateEmail('a b@c.com'), 'Enter a valid email address');
    });

    test('valid email passes', () {
      expect(validateEmail('maria@example.com'), isNull);
      expect(validateEmail('pedro.delacruz@aquago.ph'), isNull);
    });

    test('empty password is rejected', () {
      expect(validatePassword(null), 'Enter your password');
      expect(validatePassword(''), 'Enter your password');
    });

    test('short password is rejected', () {
      expect(validatePassword('short'), 'Use at least 8 characters');
      expect(validatePassword('1234567'), 'Use at least 8 characters');
    });

    test('valid password passes', () {
      expect(validatePassword('secure123'), isNull);
      expect(validatePassword('12345678'), isNull);
    });
  });

  group('Register form validation logic', () {
    String? validatePhone(String? v) {
      final value = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
      if (value.isEmpty) return 'Enter your mobile number';
      return RegExp(r'^(09|\+639)\d{9}$').hasMatch(value)
          ? null
          : 'Enter a valid mobile number, like 0917 123 4567';
    }

    test('valid PH mobile numbers pass', () {
      expect(validatePhone('0917 123 4567'), isNull);
      expect(validatePhone('09171234567'), isNull);
      expect(validatePhone('+639171234567'), isNull);
      expect(validatePhone('0928-555-0182'), isNull);
    });

    test('invalid mobile numbers are rejected', () {
      expect(validatePhone('12345'), isNotNull);
      expect(validatePhone('08171234567'), isNotNull);
      expect(validatePhone('091712345'), isNotNull);
      expect(validatePhone(''), isNotNull);
    });
  });
}
