import 'package:flutter/widgets.dart';

enum ScreenClass { mobile, tablet, desktop }

class Responsive {
  Responsive._();
  static ScreenClass classify(double width) => width < 600 ? ScreenClass.mobile : width < 1024 ? ScreenClass.tablet : ScreenClass.desktop;
  static int columns(double width) => width < 600 ? 1 : width < 1024 ? 2 : 3;
  static double pagePadding(double width) => width < 600 ? 20 : width < 1024 ? 32 : 56;
  static bool isTv(BuildContext context) => MediaQuery.sizeOf(context).shortestSide >= 600;
}
