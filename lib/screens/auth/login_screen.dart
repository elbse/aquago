import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/auth_navigation.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/aquago_mark.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../core/theme/app_colors.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = false;
  bool _loading = false;
  bool _googleLoading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final user = await AuthService.instance.signInWithEmail(
        _email.text,
        _password.text,
      );
      await _routeByRole(user.uid);
    } on AuthException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_googleLoading || _loading) return;
    setState(() => _googleLoading = true);
    try {
      final profile = await AuthService.instance.signInWithGoogle();
      if (profile == null || !mounted) return;
      openProfileSession(context, profile);
    } catch (error) {
      _showMessage(AuthException.messageFor(error));
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  /// Looks up the user's role in Firestore and routes to the correct shell.
  Future<void> _routeByRole(String uid) async {
    if (!mounted) return;

    final profile = await UserService.instance.getUserProfile(uid);
    if (!mounted) return;

    if (profile == null) {
      // Google sign-in for a brand new user: send to registration so a
      // profile can be created. Email users always have a profile.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
      );
      return;
    }

    if (!mounted) return;
    openProfileSession(context, profile);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _forgotPassword() async {
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset password'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'name@email.com',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (email == null || email.isEmpty || !mounted) return;
    try {
      await AuthService.instance.sendPasswordResetEmail(email);
      _showMessage('Password reset email sent to $email');
    } on AuthException catch (e) {
      _showMessage(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.xl,
            AppSpacing.screenPadding,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AquaGoMark(size: 44),
                  const SizedBox(width: 12),
                  Text(AppStrings.appName, style: textTheme.titleLarge),
                ],
              ),
              const SizedBox(height: 32),
              Text('Welcome back', style: textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Log in to order water and track your deliveries.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    CustomTextField(
                      label: 'Email address',
                      hint: 'name@email.com',
                      textColor: Colors.black,
                      labelColor: AppColors.primaryDark,
                      hintColor: Colors.grey,
                      iconColor: AppColors.primary,
                      controller: _email,
                      prefixIcon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter your email address'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CustomTextField(
                      label: 'Password',
                      hint: 'Your password',
                      textColor: Colors.black,
                      labelColor: AppColors.primaryDark,
                      hintColor: Colors.grey,
                      iconColor: AppColors.primary,
                      controller: _password,
                      prefixIcon: Icons.lock_outline_rounded,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Enter your password'
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Checkbox(
                    value: _remember,
                    onChanged: (v) => setState(() => _remember = v ?? false),
                  ),
                  Text('Remember me', style: textTheme.bodyMedium),
                  const Spacer(),
                  TextButton(
                    onPressed: _forgotPassword,
                    child: const Text('Forgot password?'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              CustomButton(
                label: 'Log in',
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
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('New to AquaGo?', style: textTheme.bodyMedium),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RegisterScreen(),
                      ),
                    ),
                    child: const Text('Create account'),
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
