import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';

class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.prefixIcon,
    this.isPassword = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onFieldSubmitted,
    this.maxLength,
    this.readOnly = false,
    this.suffixIcon,
    this.textColor,
    this.labelColor,
    this.hintColor,
    this.iconColor,
  
  });

  final String label;
  final String? hint;
  final TextEditingController? controller;
  final IconData? prefixIcon;
  final bool isPassword;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final int? maxLength;
  final bool readOnly;
  final Widget? suffixIcon;
  final Color? textColor;
  final Color? labelColor;
  final Color? hintColor;
  final Color? iconColor;


  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: (textTheme.labelLarge ?? const TextStyle()).copyWith(
            fontSize: 13,
            color: widget.labelColor ?? AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: widget.controller,
          obscureText: widget.isPassword && _obscure,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          validator: widget.validator,
          onFieldSubmitted: widget.onFieldSubmitted,
          maxLength: widget.maxLength,
          readOnly: widget.readOnly,
          style: (textTheme.bodyLarge ?? const TextStyle()).copyWith(
            color:
                widget.textColor ??
                (widget.readOnly
                    ? AppColors.textSecondary
                    : AppColors.textPrimary),
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
            filled: true,
            fillColor: widget.readOnly
                ? AppColors.background
                : AppColors.surface,
            hintStyle:
                (Theme.of(context).inputDecorationTheme.hintStyle ??
                        const TextStyle())
                    .copyWith(
                      color: widget.hintColor ?? AppColors.textSecondary,
                    ),
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(
                    widget.prefixIcon,
                    size: 20,
                    color: widget.iconColor ?? AppColors.textSecondary,
                  ),
            suffixIcon:
                widget.suffixIcon ??
                (widget.isPassword
                    ? IconButton(
                        tooltip: _obscure ? 'Show password' : 'Hide password',
                        icon: Icon(
                          _obscure
                              ? LucideIcons.eye
                              : LucideIcons.eyeOff,
                          size: 20,
                          color: widget.iconColor ?? AppColors.textSecondary,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      )
                    : null),
          ),
        ),
      ],
    );
  }
}
