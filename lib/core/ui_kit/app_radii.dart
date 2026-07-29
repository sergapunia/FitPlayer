import 'package:flutter/material.dart';

abstract final class AppRadii {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 28;
  static const double art = 24;
  static const double pill = 999;

  static final BorderRadius card = BorderRadius.circular(lg);
  static final BorderRadius cardXl = BorderRadius.circular(xl);
  static final BorderRadius artRadius = BorderRadius.circular(art);
  static final BorderRadius pillRadius = BorderRadius.circular(pill);
  static final BorderRadius input = BorderRadius.circular(md);
  static final BorderRadius sheetTop = const BorderRadius.vertical(
    top: Radius.circular(lg),
  );
}
