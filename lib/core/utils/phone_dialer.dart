import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/user_service.dart';
import 'navigation.dart';

/// Opens the phone's dialer with [phone] filled in. The user still taps
/// Call there, so the app needs no call permission.
Future<void> openDialer(BuildContext context, String? phone) async {
  final number = (phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
  if (number.isEmpty) {
    showToast(context, 'No phone number saved.');
    return;
  }
  var opened = false;
  try {
    opened = await launchUrl(Uri(scheme: 'tel', path: number));
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    showToast(context, 'Could not open the dialer. Call $number instead.');
  }
}

/// Looks up a user's phone (e.g. the assigned rider) and opens the dialer.
Future<void> dialUser(BuildContext context, String? uid) async {
  if (uid == null || uid.isEmpty) {
    showToast(context, 'No phone number saved.');
    return;
  }
  String? phone;
  try {
    phone = (await UserService.instance.getUserProfile(uid))?.phone;
  } catch (_) {
    if (context.mounted) {
      showToast(context, 'Could not load the phone number. Try again.');
    }
    return;
  }
  if (context.mounted) await openDialer(context, phone);
}
