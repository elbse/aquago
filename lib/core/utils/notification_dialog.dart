import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/app_dialog.dart';

/// Shows a message popup. The tone (success, error, warning, info) is read
/// from the wording unless [tone] is given; the generic default title is
/// replaced by one that fits the tone.
void showNotification(
  BuildContext context,
  String message, {
  String title = 'Notification',
  String? actionLabel,
  VoidCallback? onAction,
  DialogTone? tone,
}) {
  if (!context.mounted) return;
  final resolved = tone ?? inferDialogTone(title, message);
  final heading = title == 'Notification' ? resolved.defaultTitle : title;
  final hasAction = actionLabel != null && onAction != null;
  unawaited(
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppMessageDialog(
        tone: resolved,
        title: heading,
        message: message,
        primaryLabel: hasAction ? actionLabel : 'OK',
        onPrimary: hasAction
            ? () {
                Navigator.of(dialogContext).pop();
                onAction();
              }
            : null,
        secondaryLabel: hasAction ? 'Close' : null,
      ),
    ),
  );
}
