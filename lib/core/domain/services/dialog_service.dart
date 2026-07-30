import 'package:flutter/material.dart';

class DialogService {
  static Future<T?> showMyDialog<T>(
    BuildContext context,
    Widget Function(BuildContext) dialog,
  ) {
    return showDialog<T>(
      context: context,
      builder: (dContext) => dialog(dContext),
    );
  }
}
