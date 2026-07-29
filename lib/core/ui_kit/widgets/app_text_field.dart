import 'package:fitplayer_flutter/core/ui_kit/app_typography.dart';
import 'package:flutter/material.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.autofillHints,
    this.enabled = true,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      enabled: enabled,
      maxLines: maxLines,
      style: AppTypography.body,
      textCapitalization: TextCapitalization.none,
      enableSuggestions: !obscureText,
      autocorrect: false,
      decoration: InputDecoration(hintText: hint),
    );
  }
}
