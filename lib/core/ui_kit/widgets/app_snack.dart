import 'dart:async';

import 'package:fitplayer_flutter/core/ui_kit/app_radii.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:flutter/material.dart';

/// Единые уведомления сверху экрана.
abstract final class AppSnack {
  static const duration = Duration(seconds: 2);

  static OverlayEntry? _entry;
  static Timer? _timer;

  static SnackBar bar(String message, {SnackBarAction? action}) {
    return SnackBar(
      content: Text(message),
      duration: duration,
      action: action,
    );
  }

  static void show(
    BuildContext context,
    String message, {
    SnackBarAction? action,
  }) {
    _present(context, message, action: action);
  }

  static void showOn(ScaffoldMessengerState messenger, String message) {
    _present(messenger.context, message);
  }

  static void _present(
    BuildContext context,
    String message, {
    SnackBarAction? action,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        bar(message, action: action),
      );
      return;
    }

    _hide();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _TopSnackBanner(
        message: message,
        action: action,
        onAction: () {
          action?.onPressed();
          _hide();
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(duration, _hide);
  }

  static void _hide() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _TopSnackBanner extends StatelessWidget {
  const _TopSnackBanner({
    required this.message,
    required this.onAction,
    this.action,
  });

  final String message;
  final SnackBarAction? action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snackTheme = theme.snackBarTheme;
    final bg = snackTheme.backgroundColor ?? theme.colorScheme.inverseSurface;
    final textStyle = snackTheme.contentTextStyle ??
        theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onInverseSurface,
        );
    final top = MediaQuery.paddingOf(context).top + AppSpacing.md;

    return Positioned(
      top: top,
      left: AppSpacing.page,
      right: AppSpacing.page,
      child: Material(
        color: bg,
        elevation: 6,
        borderRadius: AppRadii.input,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(message, style: textStyle),
              ),
              if (action != null)
                TextButton(
                  onPressed: onAction,
                  child: Text(action!.label),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
