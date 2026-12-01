import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/text_styles.dart';
import '../../models/user_role.dart';
import '../../models/settings_validators.dart';
import '../../services/auth_service.dart';
import '../../services/user_settings_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/section_header.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _profileKey = GlobalKey<FormState>();
  final _passwordKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  void _initialize() {
    final profile = UserSettingsService.instance.profile;
    if (_initialized || profile == null) return;
    _name.text = profile.name;
    _phone.text = profile.phone;
    _initialized = true;
  }

  Future<void> _saveProfile() async {
    if (!_profileKey.currentState!.validate()) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() => _savingProfile = true);
    try {
      await UserSettingsService.instance.updateProfile(
        uid: uid,
        name: _name.text,
        phone: _phone.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthException.messageFor(error))));
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    if (!_passwordKey.currentState!.validate()) return;
    setState(() => _savingPassword = true);
    try {
      await UserSettingsService.instance.changePassword(
        currentPassword: _currentPassword.text,
        newPassword: _newPassword.text,
      );
      if (!mounted) return;
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password changed')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthException.messageFor(error))));
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account settings')),
      body: AnimatedBuilder(
        animation: UserSettingsService.instance,
        builder: (context, _) {
          final service = UserSettingsService.instance;
          _initialize();
          if (service.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (service.profile == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load your account.'),
                  TextButton(
                    onPressed: () {
                      final uid = FirebaseAuth.instance.currentUser?.uid;
                      if (uid != null) service.start(uid);
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final profile = service.profile!;
          final hasPassword = service.hasPasswordProvider;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const SectionHeader('Profile'),
              Form(
                key: _profileKey,
                child: Column(
                  children: [
                    CustomTextField(
                      label: 'Full name',
                      controller: _name,
                      readOnly: profile.role == UserRole.rider,
                      hint: profile.role == UserRole.rider
                          ? 'Contact the station owner to change your name'
                          : null,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter your full name'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      label: 'Phone',
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      validator: validatePhone,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      label: 'Email',
                      controller: TextEditingController(text: profile.email),
                      readOnly: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Save profile',
                isLoading: _savingProfile,
                onPressed: _saveProfile,
              ),
              const SectionHeader('Password'),
              if (!hasPassword)
                const AppCardText(
                  'You signed in with Google. Manage your password in your Google account.',
                )
              else
                Form(
                  key: _passwordKey,
                  child: Column(
                    children: [
                      CustomTextField(
                        label: 'Current password',
                        isPassword: true,
                        controller: _currentPassword,
                        validator: (value) => value == null || value.isEmpty
                            ? 'Enter your current password'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(
                        label: 'New password',
                        isPassword: true,
                        controller: _newPassword,
                        validator: (value) => value == null || value.length < 8
                            ? 'Password must be at least 8 characters'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(
                        label: 'Confirm password',
                        isPassword: true,
                        controller: _confirmPassword,
                        validator: (value) => value != _newPassword.text
                            ? 'Passwords do not match'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      CustomButton(
                        label: 'Change password',
                        isLoading: _savingPassword,
                        onPressed: _changePassword,
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class AppCardText extends StatelessWidget {
  const AppCardText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: context.tBody),
      ),
    );
  }
}
