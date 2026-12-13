import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme/app_colors.dart';

/// The kind of message a popup carries; sets its icon and color.
enum DialogTone {
  success(LucideIcons.circleCheck, AppColors.success, Color(0xFFDCFCE7), 'Done'),
  error(LucideIcons.circleX, AppColors.errorText, Color(0xFFFEE2E2), 'Something went wrong'),
  warning(LucideIcons.triangleAlert, Color(0xFFB45309), Color(0xFFFEF3C7), 'Check this'),
  info(LucideIcons.info, AppColors.primary, AppColors.primaryLight, 'Notice');

  const DialogTone(this.icon, this.color, this.background, this.defaultTitle);

  final IconData icon;
  final Color color;
  final Color background;
  final String defaultTitle;
}

/// Guesses the tone from a popup's wording, so existing calls need no
/// changes: failures read as errors, "Enter…/Choose…/must…" as warnings,
/// "saved/updated/sent…" as success.
DialogTone inferDialogTone(String title, String message) {
  final text = '$title $message'.toLowerCase();
  bool has(List<String> words) => words.any(text.contains);
  if (has([
    'could not',
    "couldn't",
    'failed',
    'error',
    'unable',
    'not allowed',
    'permission denied',
    'deactivated',
    'too large',
    'unavailable',
  ])) {
    return DialogTone.error;
  }
  final lead = message.trim().toLowerCase();
  if (has(['check ', 'must ', 'cannot ', "can't ", 'required', 'invalid']) ||
      [
        'enter ',
        'choose ',
        'select ',
        'add at least',
        'take a photo',
        'confirm that',
        'location is off',
      ].any(lead.startsWith)) {
    return DialogTone.warning;
  }
  if (has([
    'saved',
    'updated',
    'added',
    'deleted',
    'removed',
    'sent',
    'recorded',
    'changed',
    'copied',
    'assigned',
    'notified',
    'activated',
    'success',
    'done',
  ])) {
    return DialogTone.success;
  }
  return DialogTone.info;
}

/// Round tinted icon used at the top of popups.
class DialogBadge extends StatelessWidget {
  const DialogBadge(this.tone, {super.key, this.icon});

  final DialogTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(color: tone.background, shape: BoxShape.circle),
      child: Icon(icon ?? tone.icon, color: tone.color, size: 28),
    );
  }
}

/// A message popup in the app's style: badge, title, message, and one or two
/// full-width buttons. Built on [AlertDialog] for accessibility.
class AppMessageDialog extends StatelessWidget {
  const AppMessageDialog({
    super.key,
    required this.tone,
    required this.title,
    required this.message,
    this.primaryLabel = 'OK',
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.icon,
    this.destructive = false,
  });

  final DialogTone tone;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final IconData? icon;

  /// Primary button in red, for actions that remove or turn something off.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: DialogBadge(tone, icon: icon),
      iconPadding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(message, textAlign: TextAlign.center),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: onPrimary ?? () => Navigator.of(context).pop(),
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                  : null,
              child: Text(primaryLabel),
            ),
            if (secondaryLabel != null) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: onSecondary ?? () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  minimumSize: const Size(0, 44),
                ),
                child: Text(secondaryLabel!),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Asks the user to confirm an action. Resolves to true only when confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  DialogTone tone = DialogTone.warning,
  IconData? icon,
  bool destructive = false,
}) async {
  if (!context.mounted) return false;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AppMessageDialog(
      tone: tone,
      icon: icon,
      title: title,
      message: message,
      primaryLabel: confirmLabel,
      onPrimary: () => Navigator.of(dialogContext).pop(true),
      secondaryLabel: cancelLabel,
      onSecondary: () => Navigator.of(dialogContext).pop(false),
      destructive: destructive,
    ),
  );
  return result ?? false;
}

/// A form in a bottom sheet: title, optional subtitle, scrollable fields,
/// and a sticky action row. Keeps fields above the keyboard.
class FormSheet extends StatelessWidget {
  const FormSheet({
    super.key,
    required this.title,
    required this.children,
    required this.primaryLabel,
    required this.onPrimary,
    this.subtitle,
    this.icon,
    this.busy = false,
    this.cancelLabel = 'Cancel',
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool busy;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: AppColors.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).dialogTheme.titleTextStyle,
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                          side: const BorderSide(color: AppColors.border),
                        ),
                        child: Text(cancelLabel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: busy ? null : onPrimary,
                        child: busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(primaryLabel),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens [FormSheet]-style content as a scroll-controlled bottom sheet.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: builder,
  );
}

/// Small uppercase label for groups of fields inside forms.
class FormSectionLabel extends StatelessWidget {
  const FormSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
