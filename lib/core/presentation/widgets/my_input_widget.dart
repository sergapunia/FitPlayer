import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MyInputWidget extends ConsumerStatefulWidget {
  const MyInputWidget({
    super.key,
    required this.controller,
    required this.title,
  });
  final TextEditingController controller;
  final String title;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _MyInputWidgetState();
}

class _MyInputWidgetState extends ConsumerState<MyInputWidget> {
  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      style: AppTypography.body,
      decoration: InputDecoration(
        labelText: widget.title,
        labelStyle: AppTypography.caption,
        border: OutlineInputBorder(borderRadius: AppRadii.input),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.input,
          borderSide: BorderSide(color: AppColors.ink, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.input,
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: AppColors.softFill,
      ),
    );
  }
}
