import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../core/utils/notification_dialog.dart';
import '../../core/constants/app_constants.dart';
import '../../data/app_store.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../customer/customer_shell.dart';

class ProfileCompletionScreen extends StatefulWidget {
  const ProfileCompletionScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ProfileCompletionScreen> createState() =>
      _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.profile.phone);
  late final _address = TextEditingController(text: widget.profile.address);
  bool _loading = false;

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (phone.isEmpty) return 'Enter your mobile number';
    return RegExp(r'^(09|\+639)\d{9}$').hasMatch(phone)
        ? null
        : 'Enter a valid mobile number, like 0917 123 4567';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final phone = _phone.text.trim();
      final address = _address.text.trim();
      await UserService.instance.updateCustomerContact(
        uid: widget.profile.uid,
        name: widget.profile.name,
        phone: phone,
        address: address,
      );
      final profile = widget.profile.copyWith(phone: phone, address: address);
      await AppStore.instance.start(profile);

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const CustomerShell()),
        (_) => false,
      );
    } catch (error) {
      if (!mounted) return;
      showNotification(
        context,
        AuthException.messageFor(error),
        title: 'Could not save profile',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Complete your profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.lg,
            AppSpacing.screenPadding,
            AppSpacing.lg,
          ),
          children: [
            Text('Complete your profile', style: textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Add your contact details so we can deliver your order.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  CustomTextField(
                    label: 'Phone number',
                    hint: '0917 123 4567',
                    controller: _phone,
                    prefixIcon: LucideIcons.phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    validator: _validatePhone,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  CustomTextField(
                    label: 'Delivery address',
                    hint: 'House number, street, barangay',
                    controller: _address,
                    prefixIcon: LucideIcons.mapPin,
                    keyboardType: TextInputType.streetAddress,
                    textInputAction: TextInputAction.done,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter your delivery address'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            CustomButton(
              label: 'Save and continue',
              isLoading: _loading,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
