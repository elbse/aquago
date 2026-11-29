import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../models/user_profile.dart';
import '../../models/user_role.dart';
import '../../screens/customer/customer_shell.dart';
import '../../screens/owner/owner_shell.dart';
import '../../screens/rider/rider_shell.dart';
import '../../screens/shared/profile_completion_screen.dart';
import '../../services/station_settings_service.dart';
import '../../services/user_settings_service.dart';

void openProfileSession(
  BuildContext context,
  UserProfile profile, {
  bool clearStack = false,
}) {
  AppStore.instance.setCurrentUserProfile(profile);
  UserSettingsService.instance.start(profile.uid);
  StationSettingsService.instance.start();

  final Widget destination;
  if (profile.role == UserRole.customer &&
      (profile.phone.trim().isEmpty || profile.address.trim().isEmpty)) {
    destination = ProfileCompletionScreen(profile: profile);
  } else {
    destination = switch (profile.role) {
      UserRole.customer => const CustomerShell(),
      UserRole.owner => const OwnerShell(),
      UserRole.rider => const RiderShell(),
    };
  }

  final route = MaterialPageRoute<void>(builder: (_) => destination);
  if (clearStack) {
    Navigator.of(context).pushAndRemoveUntil(route, (_) => false);
  } else {
    Navigator.of(context).pushReplacement(route);
  }
}
