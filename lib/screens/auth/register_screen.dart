import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/auth_navigation.dart';
import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _googleLoading = false;

  @override
  void initState() {
    super.initState();
    // If the user arrived here already authenticated (Google Sign-In for new
    // user), pre-fill email and name from the Firebase user.
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _email.text = user.email ?? '';
      _name.text = user.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _required(String? v, String message) =>
      (v == null || v.trim().isEmpty) ? message : null;

  String? _validatePhone(String? v) {
    final value = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (value.isEmpty) return 'Enter your mobile number';
    return RegExp(r'^(09|\+639)\d{9}$').hasMatch(value)
        ? null
        : 'Enter a valid mobile number, like 0917 123 4567';
  }

  String? _validateEmail(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Enter your email address';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
        ? null
        : 'Enter a valid email address';
  }

  String? _validatePassword(String? v) {
    // Skip password validation if already authenticated via Google.
    if (FirebaseAuth.instance.currentUser != null) return null;
    if (v == null || v.isEmpty) return 'Create a password';
    return v.length < 8 ? 'Use at least 8 characters' : null;
  }

  String? _validateConfirm(String? v) {
    if (FirebaseAuth.instance.currentUser != null) return null;
    if (v == null || v.isEmpty) return 'Confirm your password';
    return v == _password.text ? null : "Passwords don't match";
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final existingUser = FirebaseAuth.instance.currentUser;
      if (existingUser != null) {
        final existingProfile = await UserService.instance.getUserProfile(
          existingUser.uid,
        );
        if (existingProfile != null) {
          if (!mounted) return;
          await openProfileSession(context, existingProfile, clearStack: true);
          return;
        }
      }

      final user =
          existingUser ??
          await AuthService.instance.createUserWithEmail(
            _email.text,
            _password.text,
          );

      await UserService.instance.createUserProfile(
        uid: user.uid,
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        address: '',
        role: UserRole.customer, // default role
      );

      final profile = await UserService.instance.getUserProfile(user.uid);
      if (profile == null) {
        throw const AuthException('Could not load your account profile.');
      }
      if (!mounted) return;
      await openProfileSession(context, profile, clearStack: true);
    } catch (error) {
      _showMessage(AuthException.messageFor(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_loading || _googleLoading) return;
    setState(() => _googleLoading = true);
    try {
      final profile = await AuthService.instance.signInWithGoogle();
      if (profile == null || !mounted) return;
      await openProfileSession(context, profile, clearStack: true);
    } catch (error) {
      _showMessage(AuthException.messageFor(error));
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _isGoogleUser => FirebaseAuth.instance.currentUser != null;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.sm,
            AppSpacing.screenPadding,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Create your account', style: textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Order water refills and track deliveries in one place.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xl),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    CustomTextField(
                      label: 'Full name',
                      hint: 'Juan Dela Cruz',
                      controller: _name,
                      prefixIcon: Icons.person_outline_rounded,
                      keyboardType: TextInputType.name,
                      textInputAction: TextInputAction.next,
                      validator: (v) => _required(v, 'Enter your full name'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CustomTextField(
                      label: 'Phone number',
                      hint: '0917 123 4567',
                      controller: _phone,
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      validator: _validatePhone,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CustomTextField(
                      label: 'Email address',
                      hint: 'name@email.com',
                      controller: _email,
                      prefixIcon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: _isGoogleUser
                          ? TextInputAction.done
                          : TextInputAction.next,
                      readOnly: _isGoogleUser,
                      validator: _validateEmail,
                    ),
                    if (!_isGoogleUser) ...[
                      const SizedBox(height: AppSpacing.md),
                      CustomTextField(
                        label: 'Password',
                        hint: 'At least 8 characters',
                        controller: _password,
                        prefixIcon: Icons.lock_outline_rounded,
                        isPassword: true,
                        textInputAction: TextInputAction.next,
                        validator: _validatePassword,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      CustomTextField(
                        label: 'Confirm password',
                        hint: 'Re-enter your password',
                        controller: _confirm,
                        prefixIcon: Icons.lock_outline_rounded,
                        isPassword: true,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: _validateConfirm,
                      ),
                    ],
                  ],
                ),
              ),
              if (_isGoogleUser) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: AppColors.success,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Signed in with Google',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.success,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              CustomButton(
                label: 'Create account',
                isLoading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'or',
                      style: textTheme.bodyMedium?.copyWith(fontSize: 12),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              CustomButton(
                label: 'Continue with Google',
                isOutlined: true,
                isLoading: _googleLoading,
                onPressed: _signInWithGoogle,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Already have an account?', style: textTheme.bodyMedium),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Log in'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
