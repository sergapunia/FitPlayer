import 'package:flutter/material.dart';

class DialogService {
  static void showMyDialog(BuildContext context, Function(BuildContext) dialog) {
    showDialog(context: context, builder: (dContext) => dialog(dContext));
  }
}
