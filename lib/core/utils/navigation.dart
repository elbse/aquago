import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../services/auth_service.dart';
import '../../screens/auth/login_screen.dart';

/// Clears the navigation stack and returns to the login screen.
Future<void> logout(BuildContext context) async {
  Object? signOutError;
  try {
    await AuthService.instance.signOut();
  } catch (error) {
    signOutError = error;
  }
  AppStore.instance.setCurrentUserProfile(null);
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    (route) => false,
  );
  if (signOutError != null) {
    showToast(context, AuthException.messageFor(signOutError));
  }
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
