import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/settings_validators.dart';
import '../../core/utils/notification_dialog.dart';
import '../../services/user_settings_service.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/section_header.dart';

class PaymentPreferencesScreen extends StatefulWidget {
  const PaymentPreferencesScreen({super.key});
  @override
  State<PaymentPreferencesScreen> createState() =>
      _PaymentPreferencesScreenState();
}

class _PaymentPreferencesScreenState extends State<PaymentPreferencesScreen> {
  String _method = 'cash';
  final _gcash = TextEditingController();
  bool _saving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _gcash.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    if (_method == 'gcash' && validatePhone(_gcash.text) != null) {
      showNotification(
        context,
        'Enter a valid GCash mobile number',
        title: 'Check GCash number',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await UserSettingsService.instance.updatePayment(
        uid: uid,
        method: _method,
        gcashNumber: _method == 'gcash' ? _gcash.text : null,
      );
      if (!mounted) return;
      showNotification(context, 'Payment preference saved', title: 'Saved');
    } catch (error) {
      if (!mounted) return;
      showNotification(context, error.toString(), title: 'Could not save');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment preferences')),
      body: AnimatedBuilder(
        animation: UserSettingsService.instance,
        builder: (context, _) {
          final profile = UserSettingsService.instance.profile;
          if (profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_initialized) {
            _method = profile.defaultPayment;
            _gcash.text = profile.gcashNumber ?? '';
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SectionHeader('Default payment method'),
              ChoiceTile(
                title: 'Cash on delivery',
                selected: _method == 'cash',
                onTap: () => setState(() => _method = 'cash'),
              ),
              ChoiceTile(
                title: 'GCash',
                selected: _method == 'gcash',
                onTap: () => setState(() => _method = 'gcash'),
              ),
              if (_method == 'gcash') ...[
                const SectionHeader('GCash details'),
                CustomTextField(
                  label: 'GCash number',
                  controller: _gcash,
                  keyboardType: TextInputType.phone,
                ),
              ],
              const SizedBox(height: 20),
              CustomButton(label: 'Save', isLoading: _saving, onPressed: _save),
            ],
          );
        },
      ),
    );
  }
}
