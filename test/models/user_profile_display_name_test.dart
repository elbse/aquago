import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';

void main() {
  UserProfile profile({String name = '', String email = ''}) => UserProfile(
    uid: 'uid',
    name: name,
    email: email,
    phone: '',
    address: '',
    role: UserRole.customer,
    createdAt: DateTime(2026),
  );

  test('displayName and firstName use the profile name', () {
    final user = profile(name: '  Cha Santos  ', email: 'other@example.com');

    expect(user.displayName, 'Cha Santos');
    expect(user.firstName, 'Cha');
  });

  test('displayName and firstName fall back to the email name', () {
    final user = profile(email: 'cha.santos@example.com');

    expect(user.displayName, 'cha.santos');
    expect(user.firstName, 'cha.santos');
  });

  test('empty and role names fall back to there', () {
    expect(profile().displayName, 'there');
    expect(
      profile(name: 'Customer', email: 'rider@example.com').displayName,
      'there',
    );
    expect(
      profile(name: 'Rider', email: 'customer@example.com').displayName,
      'there',
    );
  });
}
