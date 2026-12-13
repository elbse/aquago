import 'package:aquago/widgets/app_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('inferDialogTone', () {
    DialogTone tone(String message, [String title = 'Notification']) =>
        inferDialogTone(title, message);

    test('failures are errors', () {
      expect(tone('x', 'Could not save'), DialogTone.error);
      expect(tone('Could not get your location. Check GPS and try again.'),
          DialogTone.error);
      expect(tone('This account has been deactivated. Contact the station owner.'),
          DialogTone.error);
    });

    test('things to fix are warnings', () {
      expect(tone('Enter a delivery address.'), DialogTone.warning);
      expect(tone('Choose a date and time when the station is open.'),
          DialogTone.warning);
      expect(tone('Delivery fee must be from 0 to 1000', 'Check delivery fee'),
          DialogTone.warning);
      expect(tone('Cannot go off duty while you have active deliveries.'),
          DialogTone.warning);
    });

    test('completed actions are success', () {
      expect(tone('Address added'), DialogTone.success);
      expect(tone('Delivery settings saved', 'Saved'), DialogTone.success);
      expect(tone('Setup email sent to a@b.c.', 'Rider added'),
          DialogTone.success);
    });

    test('everything else is information', () {
      expect(tone('Calling Ana…'), DialogTone.info);
      expect(tone('Issue reporting arrives with the backend.'), DialogTone.info);
    });
  });
}
