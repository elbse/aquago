import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/user_settings_service.dart';
import '../../widgets/choice_tile.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _initialized = false;
  NotificationPreferences _preferences = const NotificationPreferences();

  Future<void> _toggle(bool orderUpdates, bool promotions) async {
    final old = _preferences;
    final next = NotificationPreferences(
      orderUpdates: orderUpdates,
      promotions: promotions,
    );
    setState(() => _preferences = next);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await UserSettingsService.instance.updatePreferences(uid, next);
    } catch (_) {
      if (!mounted) return;
      setState(() => _preferences = old);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save notification settings')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: AnimatedBuilder(
        animation: UserSettingsService.instance,
        builder: (context, _) {
          final profile = UserSettingsService.instance.profile;
          if (profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_initialized) {
            _preferences = NotificationPreferences.fromJson(
              profile.preferences,
            );
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              ChoiceTile(
                title: 'Order updates',
                subtitle: 'Status and delivery notifications',
                selected: _preferences.orderUpdates,
                onTap: () => _toggle(
                  !_preferences.orderUpdates,
                  _preferences.promotions,
                ),
              ),
              ChoiceTile(
                title: 'Promotions',
                subtitle: 'Offers and station announcements',
                selected: _preferences.promotions,
                onTap: () => _toggle(
                  _preferences.orderUpdates,
                  !_preferences.promotions,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
