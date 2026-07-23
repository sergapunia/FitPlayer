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
      decoration: InputDecoration(
        labelText: widget.title,
        labelStyle: TextStyle(color: Colors.grey.withAlpha(200)),
        border: border(),
        focusedBorder: border(),
        enabledBorder: border(),
        disabledBorder: border(),
      ),
    );
  }

  OutlineInputBorder border() {
    return OutlineInputBorder(borderRadius: BorderRadius.circular(24));
  }
}
