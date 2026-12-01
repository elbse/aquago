import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import 'aquago_mark.dart';

/// Shared layout for the login and register screens: a soft tinted header
/// with the logo, and a rounded white sheet that holds the form.
///
/// All colors come from the existing theme, so nothing changes in the palette.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
    this.headerHeight = 220,
    this.logoSize = 128,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;
  final double headerHeight;
  final double logoSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;

    final tintStrong = Color.alphaBlend(primary.withAlpha(80), Colors.white);
    final tintSoft = Color.alphaBlend(primary.withAlpha(22), Colors.white);

    return Scaffold(
      backgroundColor: tintStrong,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tintStrong, tintSoft],
          ),
        ),
        child: Column(
          children: [
            SafeArea(
              bottom: false,
              child: SizedBox(
                height: headerHeight,
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: -40,
                      right: -30,
                      child: _Ring(size: 170, color: Colors.white),
                    ),
                    Positioned(
                      top: 40,
                      left: -50,
                      child: _Ring(size: 130, color: Colors.white),
                    ),
                    if (showBack && Navigator.of(context).canPop())
                      Positioned(
                        left: 8,
                        top: 4,
                        child: IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(LucideIcons.arrowLeft),
                          iconSize: 20,
                        ),
                      ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AquaGoMark(size: logoSize),
                          const SizedBox(height: 8),
                          Image.asset(
                            'assets/images/name.png',
                            width: 150,
                            height: 36,
                            fit: BoxFit.contain,
                            semanticLabel: AppStrings.appName,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(36),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(18),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(36),
                  ),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding + 4,
                      32,
                      AppSpacing.screenPadding + 4,
                      AppSpacing.lg,
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(subtitle, style: textTheme.bodyMedium),
                          const SizedBox(height: 24),
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color.withAlpha(110), width: 1.5),
        ),
      ),
    );
  }
}

/// Minimal underline text field with the label sitting above it.
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.prefixIcon,
    this.isPassword = false,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onFieldSubmitted,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final IconData prefixIcon;
  final bool isPassword;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late bool _obscure = widget.isPassword;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final muted = theme.hintColor;
    final line = theme.dividerColor;

    UnderlineInputBorder border(Color color, [double width = 1]) =>
        UnderlineInputBorder(
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        TextFormField(
          controller: widget.controller,
          obscureText: _obscure,
          readOnly: widget.readOnly,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          validator: widget.validator,
          onFieldSubmitted: widget.onFieldSubmitted,
          style: theme.textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: muted,
              fontSize: 14,
            ),
            filled: false,
            isDense: false,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(widget.prefixIcon, size: 20, color: muted),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 32),
            suffixIcon: widget.isPassword
                ? IconButton(
                    splashRadius: 20,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? LucideIcons.eyeOff
                          : LucideIcons.eye,
                      size: 20,
                      color: muted,
                    ),
                  )
                : null,
            border: border(line),
            enabledBorder: border(line),
            disabledBorder: border(line),
            focusedBorder: border(primary, 1.8),
            errorBorder: border(theme.colorScheme.error),
            focusedErrorBorder: border(theme.colorScheme.error, 1.8),
          ),
        ),
      ],
    );
  }
}

/// Thin line, centered label, thin line.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, this.label = 'OR'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
