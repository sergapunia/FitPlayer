import 'package:flutter/material.dart';

/// Единые SnackBar с короткой длительностью.
abstract final class AppSnack {
  static const duration = Duration(seconds: 2);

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
    ScaffoldMessenger.of(context).showSnackBar(bar(message, action: action));
  }

  static void showOn(ScaffoldMessengerState messenger, String message) {
    messenger.showSnackBar(bar(message));
  }
}
